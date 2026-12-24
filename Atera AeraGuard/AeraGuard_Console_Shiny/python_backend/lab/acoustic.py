"""Acoustic lab: simulate the miniDSP UMA-16 v2 array (16 MEMS microphones, 4 x 4 uniform rectangular array, 42 mm
pitch) hearing a moving drone, find its bearing, and train / evaluate a drone / no-drone sound classifier.

Open-source tools, all licences allowing commercial use:
  * Acoular (BSD-3): moving point source propagation to every microphone (delays, 1/r, Doppler).
  * pyroomacoustics (MIT): direction-of-arrival algorithms (SRP-PHAT, MUSIC, NormMUSIC) on the array signals.
  * scikit-learn (BSD-3): the classifier.
Real recordings can be added: any folder of WAV files labelled by sub-folder or file-name prefix (for example the
audio of the Svanström et al. multi-sensor drone dataset, CC BY 4.0: DRONE_*, HELICOPTER_*, BACKGROUND_*).

The drone sound model is a physical sketch, not a recording: four rotors, two blades each, blade-pass frequency =
rpm x blades / 60 with harmonics, small rpm differences between rotors (beating), broadband rotor noise. Backgrounds:
wind (low-frequency gusts), road traffic, birdsong (frequency sweeps 2-6 kHz), propeller aircraft (Bournemouth
Airport is about 2 km from the test site).
"""
from __future__ import annotations

import csv
import json
import math
import time
from pathlib import Path

import numpy as np

C = 343.0
FS = 16000


def uma16(pitch=0.042) -> np.ndarray:
    """(3, 16) microphone positions in metres, array horizontal (looking up), centred on the origin."""
    g = (np.arange(4) - 1.5) * pitch
    X, Y = np.meshgrid(g, g)
    return np.vstack([X.ravel(), Y.ravel(), np.zeros(16)])


# ---------------------------------------------------------------- source signals

def drone_signal(n, fs=FS, rng=None, rpm=None, blades=2, rotors=4, size="small"):
    rng = rng or np.random.default_rng()
    t = np.arange(n) / fs
    base_rpm = rpm or {"small": rng.uniform(5500, 8000), "medium": rng.uniform(4000, 6000), "large": rng.uniform(2500, 4200)}[size]
    out = np.zeros(n)
    for _ in range(rotors):
        r = base_rpm * (1 + rng.normal(0, 0.01))
        wobble = 1 + 0.01 * np.sin(2 * np.pi * rng.uniform(0.2, 1.5) * t + rng.uniform(0, 6.28))  # throttle changes
        phase = 2 * np.pi * np.cumsum(r * blades / 60 * wobble) / fs
        for h in range(1, 16):
            out += (0.9 ** h) * np.sin(h * phase + rng.uniform(0, 6.28)) / rotors
    noise = rng.normal(0, 1, n)
    spec = np.fft.rfft(noise); f = np.fft.rfftfreq(n, 1 / fs)
    spec *= 1 / (1 + (f / 3000) ** 2)  # broadband rotor noise, rolling off
    out += 0.35 * np.fft.irfft(spec, n) / (np.std(np.fft.irfft(spec, n)) + 1e-9)
    return out / (np.std(out) + 1e-9)


def _coloured(n, fs, rng, f_lo, f_hi, slope=1.0):
    spec = np.fft.rfft(rng.normal(0, 1, n)); f = np.fft.rfftfreq(n, 1 / fs) + 1
    spec *= ((f >= f_lo) & (f <= f_hi)) / f ** (slope / 2)
    x = np.fft.irfft(spec, n)
    return x / (np.std(x) + 1e-9)


def background(kind, n, fs=FS, rng=None):
    rng = rng or np.random.default_rng()
    t = np.arange(n) / fs
    if kind == "wind":
        gust = 0.5 + 0.5 * np.abs(np.sin(2 * np.pi * rng.uniform(0.05, 0.3) * t + rng.uniform(0, 6)))
        return _coloured(n, fs, rng, 5, 400, 2.0) * gust
    if kind == "traffic":
        return _coloured(n, fs, rng, 30, 2000, 1.2)
    if kind == "bird":
        x = 0.2 * _coloured(n, fs, rng, 50, 8000, 1.0)
        for _ in range(rng.integers(3, 10)):
            s = rng.integers(0, max(1, n - fs // 3)); L = int(rng.uniform(0.05, 0.3) * fs)
            f0, f1 = rng.uniform(2000, 6000), rng.uniform(2000, 6000)
            tt = np.arange(L) / fs
            ph = 2 * np.pi * (f0 * tt + (f1 - f0) * tt ** 2 / (2 * tt[-1] + 1e-9))
            x[s:s + L] += np.sin(ph) * np.hanning(L) * rng.uniform(1, 3)
        return x / (np.std(x) + 1e-9)
    if kind == "aircraft":
        f0 = rng.uniform(70, 120)
        x = sum((0.85 ** h) * np.sin(2 * np.pi * f0 * h * t + rng.uniform(0, 6)) for h in range(1, 12))
        x = x / (np.std(x) + 1e-9) + 1.5 * _coloured(n, fs, rng, 20, 3000, 1.5)
        return x / (np.std(x) + 1e-9)
    return _coloured(n, fs, rng, 20, 7000, 0.5)  # "quiet": ambient


BACKGROUNDS = ["wind", "traffic", "bird", "aircraft", "quiet"]


# ---------------------------------------------------------------- array simulation (Acoular)

def propagate(signal, fs, path_fn, duration, mics, engine="acoular"):
    """Signals at each microphone for a source moving along path_fn(t) -> (x, y, z) metres (array at origin)."""
    n = len(signal)
    if engine == "acoular":
        import acoular as ac
        pts = {float(t): tuple(map(float, path_fn(t))) for t in np.linspace(0, duration + 0.5, 12)}
        src = ac.MovingPointSource(signal=ac.GenericSignalGenerator(source=ac.TimeSamples(data=signal[:, None], sample_freq=fs)),
                                   trajectory=ac.Trajectory(points=pts), mics=ac.MicGeom(pos_total=mics), env=ac.Environment(c=C))
        out = np.concatenate([b for b in src.result(4096)])[:n]
        if out.shape[0] < n:
            out = np.vstack([out, np.zeros((n - out.shape[0], mics.shape[1]))])
        return out
    # Plain free-field model (cross-check): fractional delays by interpolation, 1/r.
    t = np.arange(n) / fs
    out = np.zeros((n, mics.shape[1]))
    P = np.array([path_fn(tt) for tt in t]).T
    for m in range(mics.shape[1]):
        r = np.linalg.norm(P - mics[:, m:m + 1], axis=0)
        out[:, m] = np.interp(t - r / C, t, signal, left=0, right=0) / r  # 1/r, as Acoular
    return out


def _absorb(x, fs, range_m):
    """Air absorption, roughly: high frequencies fade with distance (about 0.005 dB/m at 4 kHz)."""
    spec = np.fft.rfft(x, axis=0); f = np.fft.rfftfreq(x.shape[0], 1 / fs)
    db = 0.005 * range_m * (f / 4000) ** 1.5
    spec *= (10 ** (-db / 20))[:, None]
    return np.fft.irfft(spec, x.shape[0], axis=0)


P_REF = 20e-6
# Source levels at 1 m (dB SPL, broadband) by drone size: small consumer quads are roughly 70-80 dB at 1 m.
SOURCE_DB = {"small": (68, 78), "medium": (74, 84), "large": (80, 90)}
BACKGROUND_DB = {"quiet": (30, 40), "bird": (38, 52), "wind": (40, 58), "traffic": (45, 62), "aircraft": (50, 68)}


def band_power(x, fs, lo=200, hi=4000):
    S = np.abs(np.fft.rfft(x, axis=0)) ** 2
    f = np.fft.rfftfreq(x.shape[0], 1 / fs)
    return float(S[(f >= lo) & (f <= hi)].sum() / x.shape[0] ** 2)


def simulate_pass(rng, duration=4.0, fs=FS, range_m=100.0, alt_m=30.0, speed=8.0, heading=None, bg="wind",
                  size="small", mics=None, engine="acoular", drone=True, source_db=None, background_db=None,
                  second_bg=None, snr_db=None):
    """One clip: a drone flying a straight line whose closest ground distance is range_m, heard over a background.
    Levels are physical: the drone at source_db (dB SPL at 1 m), the background at background_db (dB SPL), with
    spherical spreading and air absorption, so the signal-to-noise ratio follows from the range. snr_db, when given,
    overrides the background level to reach that in-band SNR (used by the bearing study).
    Returns (array signals in Pa (n, 16), truth dict with the in-band SNR)."""
    mics = uma16() if mics is None else mics
    n = int(duration * fs)
    az0 = rng.uniform(0, 360) if heading is None else heading
    a = math.radians(az0)
    cx, cy = range_m * math.sin(a), range_m * math.cos(a)          # closest point (east, north)
    vx, vy = speed * math.cos(a), -speed * math.sin(a)             # flying across the line of sight
    t0 = duration / 2

    def path(t):
        return (cx + vx * (t - t0), cy + vy * (t - t0), alt_m)

    def bg_array(kind, level_db):
        b = background(kind, n, fs, rng) * P_REF * 10 ** (level_db / 20)
        # Diffuse-ish field: each microphone a little different (shifted copies plus independent noise).
        return np.stack([np.roll(b, rng.integers(0, 400)) * rng.uniform(0.9, 1.1) + 0.3 * np.std(b) * rng.normal(0, 1, n)
                         for _ in range(mics.shape[1])], axis=1)

    bdb = background_db if background_db is not None else float(rng.uniform(*BACKGROUND_DB.get(bg, (35, 55))))
    noise = bg_array(bg, bdb)
    if second_bg:
        noise += bg_array(second_bg, float(rng.uniform(*BACKGROUND_DB.get(second_bg, (35, 55)))) - 6)
    sdb = None
    if drone:
        sdb = source_db if source_db is not None else float(rng.uniform(*SOURCE_DB[size]))
        sig = drone_signal(n, fs, rng, size=size) * P_REF * 10 ** (sdb / 20)
        arr = _absorb(propagate(sig, fs, path, duration, mics, engine), fs, math.hypot(range_m, alt_m))
        mid = slice(n // 4, 3 * n // 4)
        if snr_db is not None:
            noise *= math.sqrt(band_power(arr[mid, 0], fs) / (band_power(noise[mid, 0], fs) * 10 ** (snr_db / 10)))
        snr = 10 * math.log10(band_power(arr[mid, 0], fs) / (band_power(noise[mid, 0], fs) + 1e-30) + 1e-30)
        x = arr + noise
    else:
        snr = None
        x = noise
    x = x + rng.normal(0, P_REF * 10 ** (29 / 20), x.shape)  # MEMS self-noise: 29 dB SPL equivalent (SPH1668LM4H, SNR 65 dB)
    truth = {"az_deg": [], "el_deg": [], "range_m": []}
    for k in range(int(duration / 0.25)):
        px, py, pz = path((k + 0.5) * 0.25)
        truth["az_deg"].append(math.degrees(math.atan2(px, py)) % 360)
        truth["el_deg"].append(math.degrees(math.atan2(pz, math.hypot(px, py))))
        truth["range_m"].append(math.sqrt(px * px + py * py + pz * pz))
    return x, dict(truth, drone=drone, background=bg, background_db=round(bdb, 1), source_db=sdb, snr_db=snr, size=size,
                   range_closest_m=range_m, alt_m=alt_m)


# ---------------------------------------------------------------- direction finding (pyroomacoustics)

def doa_frames(x, fs=FS, mics=None, method="NormMUSIC", frame_s=0.25, f_lo=500, f_hi=3800, nfft=512):
    """Azimuth (deg, clockwise from north) and elevation (deg) per frame; array plane horizontal."""
    import pyroomacoustics as pra
    mics = uma16() if mics is None else mics
    # pyroomacoustics azimuth is counter-clockwise from +x (east); we convert to compass bearing.
    L = mics.copy()
    az_grid = np.radians(np.arange(0, 360, 2.0))
    col_grid = np.radians(np.arange(2, 89, 3.0))  # colatitude 2..88 deg: sources above the horizon
    algo = pra.doa.algorithms[method](L, fs, nfft, c=C, num_src=1, dim=3, azimuth=az_grid, colatitude=col_grid)
    hop = nfft // 2
    step = int(frame_s * fs)
    res = []
    for k in range(x.shape[0] // step):
        seg = x[k * step:(k + 1) * step].T
        X = np.array([pra.transform.stft.analysis(ch, nfft, hop, win=pra.hann(nfft)) for ch in seg])  # (M, frames, F)
        X = np.transpose(X, (0, 2, 1))  # (M, F, frames)
        algo.locate_sources(X, freq_range=[f_lo, f_hi])
        az_math = float(np.degrees(algo.azimuth_recon[0]))
        col = float(np.degrees(algo.colatitude_recon[0])) if getattr(algo, "colatitude_recon", None) is not None else float("nan")
        res.append({"az_deg": (90 - az_math) % 360, "el_deg": 90 - col})
    return res


def ang_err(a, b):
    return abs((a - b + 180) % 360 - 180)


# ---------------------------------------------------------------- features and classifier

def _mel_fb(n_fft, fs, n_mels=40, fmin=50, fmax=7500):
    def hz2mel(h): return 2595 * np.log10(1 + h / 700)
    def mel2hz(m): return 700 * (10 ** (m / 2595) - 1)
    mel = np.linspace(hz2mel(fmin), hz2mel(fmax), n_mels + 2)
    bins = np.floor((n_fft + 1) * mel2hz(mel) / fs).astype(int)
    fb = np.zeros((n_mels, n_fft // 2 + 1))
    for i in range(n_mels):
        a, b, c = bins[i], bins[i + 1], bins[i + 2]
        if b > a:
            fb[i, a:b] = (np.arange(a, b) - a) / (b - a)
        if c > b:
            fb[i, b:c] = (c - np.arange(b, c)) / (c - b)
    return fb


_FB = {}


def features(x, fs=FS):
    """Log-mel statistics + spectral flatness + harmonicity of a mono clip (any length >= 0.5 s)."""
    if x.ndim > 1:
        x = x.mean(axis=1)
    if fs != FS:  # resample by interpolation (adequate for features)
        t_new = np.arange(int(len(x) * FS / fs)) / FS
        x = np.interp(t_new, np.arange(len(x)) / fs, x); fs = FS
    x = x / (np.std(x) + 1e-12)
    nfft, hop = 1024, 512
    if (nfft, fs) not in _FB:
        _FB[(nfft, fs)] = _mel_fb(nfft, fs)
    fb = _FB[(nfft, fs)]
    frames = np.lib.stride_tricks.sliding_window_view(x, nfft)[::hop] * np.hanning(nfft)
    P = np.abs(np.fft.rfft(frames, axis=1)) ** 2 + 1e-12
    M = np.log(P @ fb.T + 1e-12)
    flat = np.exp(np.mean(np.log(P), axis=1)) / np.mean(P, axis=1)
    # Harmonicity: peak of the spectrum's autocorrelation between 80 and 600 Hz spacing.
    spec = P.mean(axis=0); spec = (spec - spec.mean()) / (spec.std() + 1e-12)
    ac = np.correlate(spec, spec, "full")[len(spec) - 1:]; ac /= ac[0] + 1e-12
    df = fs / nfft
    lo, hi = int(80 / df), int(600 / df)
    harm = float(ac[lo:hi].max()) if hi > lo else 0.0
    dM = np.diff(M, axis=0) if len(M) > 1 else np.zeros_like(M)
    return np.concatenate([M.mean(0), M.std(0), np.abs(dM).mean(0), [flat.mean(), flat.std(), harm]])


def make_dataset(out_dir, n=200, seed=0, engine="acoular", progress=None):
    """Simulated clips (mono = microphone 0 plus array-average) with labels and conditions, as WAV + CSV."""
    from scipy.io import wavfile
    rng = np.random.default_rng(seed)
    out = Path(out_dir); (out / "wav").mkdir(parents=True, exist_ok=True)
    rows = []
    t0 = time.time()
    for i in range(n):
        drone = rng.random() < 0.55
        rng_m = float(np.exp(rng.uniform(np.log(30), np.log(400))))
        bg = str(rng.choice(BACKGROUNDS))
        bg2 = str(rng.choice(BACKGROUNDS)) if rng.random() < 0.4 else None
        size = str(rng.choice(["small", "medium", "large"], p=[0.5, 0.35, 0.15]))
        x, truth = simulate_pass(rng, duration=2.0, range_m=rng_m, alt_m=float(rng.uniform(10, 80)), bg=bg,
                                 second_bg=bg2, size=size, engine=engine, drone=drone)
        snr = truth["snr_db"]
        mono = x.mean(axis=1)  # array sum: what the node's detector listens to (about 12 dB gain at low frequency)
        name = f"sim_{i:05d}.wav"
        wavfile.write(out / "wav" / name, FS, (mono / (np.abs(mono).max() + 1e-12) * 0.9 * 32767).astype(np.int16))
        rows.append({"file": f"wav/{name}", "label": "drone" if drone else "no_drone", "source": "simulated",
                     "background": bg, "range_m": round(rng_m, 1) if drone else "", "snr_db": round(snr, 1) if drone else "",
                     "background_db": truth["background_db"], "source_db": round(truth["source_db"], 1) if drone else "",
                     "size": size if drone else ""})
        if progress and (i + 1) % 10 == 0:
            Path(progress).write_text(json.dumps({"done": i + 1, "total": n, "seconds": round(time.time() - t0, 1)}))
    with open(out / "labels.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    return {"clips": n, "drone": sum(r["label"] == "drone" for r in rows), "folder": str(out)}


def import_folder(src, out_dir):
    """Adds labelled WAV files from a folder to labels.csv. Label from the sub-folder name or the file-name prefix:
    drone / DRONE_ -> drone; anything else (background, helicopter, airplane, bird, BACKGROUND_ ...) -> no_drone."""
    import shutil
    out = Path(out_dir); (out / "wav").mkdir(parents=True, exist_ok=True)
    lab = out / "labels.csv"
    rows = list(csv.DictReader(open(lab))) if lab.exists() else []
    added = 0
    for p in sorted(Path(src).rglob("*.wav")):
        tag = (p.parent.name + " " + p.stem).lower()
        label = "drone" if ("drone" in tag or "uav" in tag) else "no_drone"
        kind = next((k for k in ("helicopter", "airplane", "aircraft", "bird", "background", "wind", "traffic") if k in tag), "")
        dest = out / "wav" / f"imp_{added:05d}_{p.name}"
        shutil.copy(p, dest)
        rows.append({"file": f"wav/{dest.name}", "label": label, "source": f"imported:{Path(src).name}", "background": kind,
                     "range_m": "", "snr_db": "", "size": ""})
        added += 1
    if rows:
        keys = ["file", "label", "source", "background", "range_m", "snr_db", "background_db", "source_db", "size"]
        with open(lab, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=keys); w.writeheader(); w.writerows([{k: r.get(k, "") for k in keys} for r in rows])
    return {"imported": added, "total": len(rows)}


def _read_wav(path):
    from scipy.io import wavfile
    fs, x = wavfile.read(path)
    x = x.astype(np.float64)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return fs, x


def _band(v, edges, labels):
    if v == "" or v is None:
        return ""
    v = float(v)
    for e, l in zip(edges, labels):
        if v < e:
            return l
    return labels[-1]


def train(data_dir, model_out, test_share=0.25, seed=0):
    from sklearn.ensemble import HistGradientBoostingClassifier
    from sklearn.metrics import precision_recall_fscore_support
    import joblib
    rows = list(csv.DictReader(open(Path(data_dir) / "labels.csv")))
    X, y = [], []
    for r in rows:
        fs, x = _read_wav(Path(data_dir) / r["file"])
        X.append(features(x, fs)); y.append(1 if r["label"] == "drone" else 0)
    X, y = np.array(X), np.array(y)
    rng = np.random.default_rng(seed)
    idx = rng.permutation(len(y)); nt = int(len(y) * test_share)
    te, tr = idx[:nt], idx[nt:]
    clf = HistGradientBoostingClassifier(max_iter=300, learning_rate=0.08, random_state=seed).fit(X[tr], y[tr])
    prob = clf.predict_proba(X[te])[:, 1]; pred = (prob >= 0.5).astype(int)
    p, r, f, _ = precision_recall_fscore_support(y[te], pred, average="binary", zero_division=0)
    cond = []
    groups = {}
    for k, i in enumerate(te):
        row = rows[i]
        keys = [("all", "all"), ("background", row["background"] or "-"), ("source", row["source"].split(":")[0])]
        if row["label"] == "drone":
            keys += [("range", _band(row["range_m"], [75, 150, 250], ["<75 m", "75-150 m", "150-250 m", ">250 m"])),
                     ("snr", _band(row["snr_db"], [-10, 0, 10], ["below -10 dB", "-10 to 0 dB", "0 to 10 dB", "above 10 dB"]))]
        for g in keys:
            groups.setdefault(g, []).append((y[i], pred[k]))
    for (kind, val), lst in sorted(groups.items()):
        yy = np.array([a for a, _ in lst]); pp = np.array([b for _, b in lst])
        tp = int(((yy == 1) & (pp == 1)).sum()); fn = int(((yy == 1) & (pp == 0)).sum()); fp = int(((yy == 0) & (pp == 1)).sum()); tn = int(((yy == 0) & (pp == 0)).sum())
        cond.append({"group": kind, "value": val, "clips": len(lst), "recall": round(tp / (tp + fn), 3) if tp + fn else None,
                     "false_alarm_rate": round(fp / (fp + tn), 3) if fp + tn else None, "accuracy": round((tp + tn) / len(lst), 3)})
    Path(model_out).parent.mkdir(parents=True, exist_ok=True)
    joblib.dump({"model": clf, "fs": FS, "features": "logmel40-stats+flatness+harmonicity", "trained": time.strftime("%Y-%m-%d %H:%M")}, model_out)
    ev = {"model": str(model_out), "clips": int(len(y)), "train": int(len(tr)), "test": int(len(te)),
          "precision": round(float(p), 3), "recall": round(float(r), 3), "f1": round(float(f), 3), "by_condition": cond}
    Path(str(model_out) + ".eval.json").write_text(json.dumps(ev, indent=2))
    return ev


def classify(model_path, wav, window_s=1.0):
    import joblib
    m = joblib.load(model_path)
    fs, x = _read_wav(wav)
    step = int(window_s * fs)
    out = []
    for k in range(max(1, len(x) // step)):
        seg = x[k * step:(k + 1) * step]
        if len(seg) < fs // 2:
            break
        out.append({"t_s": round(k * window_s, 2), "p_drone": round(float(m["model"].predict_proba([features(seg, fs)])[0, 1]), 3)})
    return {"file": str(wav), "windows": out, "max_p_drone": max((w["p_drone"] for w in out), default=None)}


def bearing_eval(n=12, seed=1, method="NormMUSIC", engine="acoular", progress=None):
    """Bearing accuracy of the UMA-16 against range and SNR, from simulated passes."""
    rng = np.random.default_rng(seed)
    rows = []
    t0 = time.time()
    for i in range(n):
        rng_m = float([40, 80, 150, 250][i % 4]); snr = float([15, 5, -5][(i // 4) % 3])
        x, truth = simulate_pass(rng, duration=2.0, range_m=rng_m, alt_m=30, snr_db=snr, bg=str(rng.choice(BACKGROUNDS[:3])), engine=engine)
        # (here the background is set to reach the SNR, to separate range from SNR effects)
        est = doa_frames(x, method=method)
        for e, ta, te in zip(est, truth["az_deg"], truth["el_deg"]):
            rows.append({"range_m": rng_m, "snr_db": snr, "az_true": round(ta, 1), "az_est": round(e["az_deg"], 1),
                         "az_err": round(ang_err(e["az_deg"], ta), 1), "el_true": round(te, 1), "el_est": round(e["el_deg"], 1)})
        if progress:
            Path(progress).write_text(json.dumps({"done": i + 1, "total": n, "seconds": round(time.time() - t0, 1)}))
    summary = []
    for r in sorted({(x["range_m"], x["snr_db"]) for x in rows}):
        errs = np.array([x["az_err"] for x in rows if (x["range_m"], x["snr_db"]) == r])
        summary.append({"range_m": r[0], "snr_db": r[1], "frames": int(len(errs)), "median_err_deg": round(float(np.median(errs)), 1),
                        "within_10deg": round(float(np.mean(errs <= 10)), 3)})
    return {"method": method, "frames": len(rows), "summary": summary, "rows": rows}
