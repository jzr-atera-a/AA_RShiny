"""Radar and RF labs (only needed if the kit takes the radar or RF-detector option).

Radar: micro-Doppler simulation of drones (body + spinning rotor blades) and birds (body + flapping wings) for a
continuous-wave / FMCW radar, spectrograms, and a drone / bird classifier. Real data can be added: the KTH 77 GHz
FMCW measurements of drones, birds and humans (Zenodo 5511912, CC BY 4.0, MATLAB .mat) or any folder of labelled
.npy / .csv slow-time (I/Q) recordings.

RF: simulated 2.4 GHz scenes (frequency-hopping drone control bursts, a wide drone video downlink, Wi-Fi bursts, idle)
as spectrograms and a drone / no-drone classifier; importer for the DroneRF dataset (Mendeley f4c2b4n755, CC BY 4.0)
or any folder of labelled sample files. Only energy patterns are used: nothing is demodulated or decoded.

numpy, scipy (BSD-3), scikit-learn (BSD-3).
"""
from __future__ import annotations

import csv
import json
import math
import time
from pathlib import Path

import numpy as np

C0 = 3e8


# ---------------------------------------------------------------- radar micro-Doppler

def radar_return(kind, rng, f_c=24e9, prf=8000, dur=1.0, snr_db=15.0, rpm=None, blade_len=0.12, n_rotors=4, flap_hz=None,
                 wing_len=0.3, v_radial=None):
    """Complex slow-time samples of one target: point scatterers' phase exp(j 4 pi R(t) / lambda)."""
    lam = C0 / f_c
    t = np.arange(int(prf * dur)) / prf
    v = rng.uniform(-8, 8) if v_radial is None else v_radial
    R0 = 0.0
    sig = 1.0 * np.exp(1j * 4 * np.pi * (R0 + v * t) / lam)  # body
    if kind == "drone":
        rpm = rpm or rng.uniform(4000, 9000)
        w = 2 * np.pi * rpm / 60
        aspect = rng.uniform(0.2, 1.0)  # how much of the rotor plane faces the radar
        for r in range(n_rotors):
            ph0 = rng.uniform(0, 2 * np.pi)
            for b in range(2):
                for frac in (0.5, 0.8, 1.0):  # scatterers along the blade
                    rad = blade_len * frac
                    rr = rad * aspect * np.cos(w * (1 + 0.01 * r) * t + ph0 + b * np.pi)
                    sig += 0.08 * np.exp(1j * 4 * np.pi * (R0 + v * t + rr) / lam)
    elif kind == "bird":
        f = flap_hz or rng.uniform(3, 12)
        amp = wing_len * rng.uniform(0.3, 0.8)
        for side in (1, -1):
            for frac in (0.5, 1.0):
                rr = amp * frac * np.sin(2 * np.pi * f * t + (0 if side > 0 else 0.1))
                sig += 0.25 * np.exp(1j * 4 * np.pi * (R0 + v * t + rr) / lam)
    p = np.mean(np.abs(sig) ** 2)
    noise = (rng.normal(0, 1, len(t)) + 1j * rng.normal(0, 1, len(t))) * math.sqrt(p / (2 * 10 ** (snr_db / 10)))
    return sig + noise


def spectrogram(iq, prf, nfft=256, hop=64):
    win = np.hanning(nfft)
    frames = np.lib.stride_tricks.sliding_window_view(iq, nfft)[::hop] * win
    S = np.fft.fftshift(np.abs(np.fft.fft(frames, axis=1)) ** 2, axes=1)
    return 10 * np.log10(S + 1e-12)  # (time, doppler)


def radar_features(iq, prf):
    S = spectrogram(iq, prf)
    S = S - S.max()
    prof = (10 ** (S / 10)).mean(axis=0); prof /= prof.sum() + 1e-12
    n = len(prof); f = (np.arange(n) - n / 2) / n * prf
    centre = float((f * prof).sum())
    spread = float(np.sqrt(((f - centre) ** 2 * prof).sum()))
    entropy = float(-(prof * np.log(prof + 1e-12)).sum())
    above = (S > -25).mean(axis=1)              # occupied Doppler share per frame
    tv = above - above.mean()
    ac = np.correlate(tv, tv, "full")[len(tv) - 1:]; ac /= ac[0] + 1e-12
    period_peak = float(ac[2:len(ac) // 2].max()) if len(ac) > 6 else 0.0
    hi = float((10 ** (S / 10))[:, np.abs(f) > 0.25 * prf / 2].mean() / ((10 ** (S / 10)).mean() + 1e-12))
    return np.array([spread / prf, entropy, above.mean(), above.std(), period_peak, hi])


def radar_dataset(n=300, seed=0, f_c=24e9, prf=8000):
    rng = np.random.default_rng(seed)
    X, y, meta = [], [], []
    for i in range(n):
        kind = "drone" if rng.random() < 0.5 else "bird"
        snr = float(rng.uniform(-5, 25))
        iq = radar_return(kind, rng, f_c=f_c, prf=prf, snr_db=snr)
        X.append(radar_features(iq, prf)); y.append(1 if kind == "drone" else 0); meta.append({"kind": kind, "snr_db": snr})
    return np.array(X), np.array(y), meta


def load_iq_folder(src, prf):
    """Labelled slow-time recordings: sub-folders or file-name prefixes containing 'drone' or 'bird' (or 'human'),
    files .npy (complex) or .csv (two columns I, Q)."""
    X, y, meta = [], [], []
    for p in sorted(Path(src).rglob("*")):
        if p.suffix.lower() not in (".npy", ".csv"):
            continue
        tag = (p.parent.name + " " + p.stem).lower()
        if "drone" in tag or "uav" in tag:
            lab = 1
        elif "bird" in tag or "human" in tag or "person" in tag:
            lab = 0
        else:
            continue
        iq = np.load(p) if p.suffix == ".npy" else (lambda a: a[:, 0] + 1j * a[:, 1])(np.loadtxt(p, delimiter=","))
        X.append(radar_features(np.asarray(iq).ravel(), prf)); y.append(lab); meta.append({"kind": "drone" if lab else "bird/human", "snr_db": None, "file": p.name})
    return np.array(X), np.array(y), meta


def load_kth_mat(path, max_items=400):
    """Best-effort reader for the KTH 77 GHz dataset (.mat, 130 x 6 cell of range-azimuth-time cubes per class
    D1..D6 drones, birds, humans). The exact layout is documented with the dataset; this reader looks for complex
    arrays and labels them by the cell column name. Not verified against the 1.5 GB file in this workspace."""
    from scipy.io import loadmat
    m = loadmat(path, squeeze_me=False)
    X, y, meta = [], [], []
    for k, v in m.items():
        if k.startswith("__") or not isinstance(v, np.ndarray) or v.dtype != object:
            continue
        for idx in np.ndindex(v.shape):
            arr = v[idx]
            if not isinstance(arr, np.ndarray) or arr.size < 512:
                continue
            col = idx[-1] if len(idx) > 1 else 0
            label = 1 if (col < 6 and "bird" not in k.lower() and "human" not in k.lower()) else 0
            flat = np.asarray(arr).astype(complex).reshape(-1, arr.shape[-1]).mean(axis=0) if arr.ndim > 1 else np.asarray(arr).astype(complex)
            X.append(radar_features(flat, 17000)); y.append(label); meta.append({"kind": f"{k}{idx}", "snr_db": None})
            if len(X) >= max_items:
                return np.array(X), np.array(y), meta
    if not X:
        raise ValueError("No complex recordings found in the .mat file: check the layout in the dataset's README.")
    return np.array(X), np.array(y), meta


# ---------------------------------------------------------------- RF (2.4 GHz energy patterns)

def rf_scene(kind, rng, fs=40e6, dur=0.02, snr_db=10.0, nfft=256):
    """Spectrogram (time x frequency, dB) of a 40 MHz slice of the 2.4 GHz band."""
    n_t = int(dur * fs / nfft)
    S = rng.normal(0, 1, (n_t, nfft)) ** 2 + rng.normal(0, 1, (n_t, nfft)) ** 2  # thermal noise (power)
    lvl = 10 ** (snr_db / 10)
    if kind in ("drone", "drone_video"):
        hop_every = rng.integers(2, 6)          # control link: narrow bursts hopping across the band
        width = rng.integers(3, 8)
        for t in range(0, n_t, hop_every):
            f0 = rng.integers(0, nfft - width)
            S[t:t + 1, f0:f0 + width] += lvl * rng.uniform(0.6, 1.4)
        if kind == "drone_video" or rng.random() < 0.6:  # wide continuous video downlink
            w = rng.integers(nfft // 5, nfft // 2); f0 = rng.integers(0, nfft - w)
            S[:, f0:f0 + w] += lvl * 0.5 * rng.uniform(0.5, 1.5, (n_t, 1))
    if kind in ("wifi", "drone", "drone_video") and rng.random() < (1.0 if kind == "wifi" else 0.5):
        w = nfft // 2; f0 = rng.integers(0, nfft - w)
        busy = rng.random(n_t) < rng.uniform(0.1, 0.5)  # Wi-Fi: wide bursts, irregular duty cycle
        S[busy, f0:f0 + w] += lvl * rng.uniform(0.3, 1.2)
    if kind == "bluetooth":
        for t in range(n_t):
            if rng.random() < 0.3:
                f0 = rng.integers(0, nfft - 2); S[t, f0:f0 + 2] += lvl * 0.3
    return 10 * np.log10(S + 1e-12)


def rf_features(S):
    S = S - np.median(S)
    occ = S > 6
    per_t = occ.mean(axis=1); per_f = occ.mean(axis=0)
    # hopping: how much the occupied centre frequency jumps between frames
    centres = np.array([np.mean(np.nonzero(r)[0]) if r.any() else np.nan for r in occ])
    jumps = np.abs(np.diff(centres)); jumps = jumps[~np.isnan(jumps)]
    narrow = np.mean([(r.sum() > 0) and (r.sum() < 12) for r in occ])
    wide_cont = float((per_f > 0.8).mean())
    return np.array([per_t.mean(), per_t.std(), per_f.std(), float(np.mean(jumps)) / S.shape[1] if len(jumps) else 0.0,
                     narrow, wide_cont, float(np.percentile(S, 99))])


def rf_dataset(n=300, seed=0):
    rng = np.random.default_rng(seed)
    X, y, meta = [], [], []
    kinds = ["drone", "drone_video", "wifi", "bluetooth", "idle"]
    for i in range(n):
        k = str(rng.choice(kinds, p=[0.3, 0.2, 0.25, 0.1, 0.15]))
        snr = float(rng.uniform(-3, 20))
        S = rf_scene(k, rng, snr_db=snr)
        X.append(rf_features(S)); y.append(1 if k.startswith("drone") else 0); meta.append({"kind": k, "snr_db": snr})
    return np.array(X), np.array(y), meta


def load_dronerf(src, fs=40e6, nfft=256, max_files=200):
    """DroneRF folder: CSV files of raw samples named by the dataset's code (first digit 0 = no drone, 1 = drone;
    for example 00000L_1.csv background, 10000H_3.csv, 11000L_5.csv). Also accepts .npy. Labels by the code."""
    X, y, meta = [], [], []
    for p in sorted(Path(src).rglob("*"))[: max_files * 4]:
        if p.suffix.lower() not in (".csv", ".npy"):
            continue
        code = p.stem[:5]
        if not code.isdigit():
            continue
        x = np.load(p) if p.suffix == ".npy" else np.loadtxt(p, delimiter=",")
        x = np.asarray(x, dtype=float).ravel()
        frames = np.lib.stride_tricks.sliding_window_view(x[: (len(x) // nfft) * nfft], nfft)[::nfft]
        S = 10 * np.log10(np.abs(np.fft.rfft(frames * np.hanning(nfft), axis=1)) ** 2 + 1e-12)
        X.append(rf_features(S)); y.append(0 if code[0] == "0" else 1); meta.append({"kind": code, "snr_db": None, "file": p.name})
        if len(X) >= max_files:
            break
    if not X:
        raise ValueError("No DroneRF-style files (5-digit code names, .csv or .npy) found")
    return np.array(X), np.array(y), meta


# ---------------------------------------------------------------- shared train / evaluate

def train_eval(X, y, meta, model_out, label="radar", test_share=0.3, seed=0):
    from sklearn.ensemble import HistGradientBoostingClassifier
    from sklearn.metrics import precision_recall_fscore_support
    import joblib
    rng = np.random.default_rng(seed)
    idx = rng.permutation(len(y)); nt = max(1, int(len(y) * test_share))
    te, tr = idx[:nt], idx[nt:]
    if len(set(y[tr])) < 2:
        raise ValueError("training data needs both classes")
    clf = HistGradientBoostingClassifier(max_iter=200, random_state=seed).fit(X[tr], y[tr])
    pred = clf.predict(X[te])
    p, r, f, _ = precision_recall_fscore_support(y[te], pred, average="binary", zero_division=0)
    groups = {}
    for k, i in enumerate(te):
        m = meta[i]
        keys = [("all", "all"), ("kind", m["kind"])]
        if m.get("snr_db") is not None:
            keys.append(("snr", "below 5 dB" if m["snr_db"] < 5 else ("5-15 dB" if m["snr_db"] < 15 else "above 15 dB")))
        for g in keys:
            groups.setdefault(g, []).append((y[i], pred[k]))
    cond = []
    for (g, v), lst in sorted(groups.items()):
        a = np.array(lst)
        cond.append({"group": g, "value": v, "samples": len(lst), "accuracy": round(float((a[:, 0] == a[:, 1]).mean()), 3)})
    Path(model_out).parent.mkdir(parents=True, exist_ok=True)
    joblib.dump({"model": clf, "kind": label}, model_out)
    ev = {"kind": label, "samples": int(len(y)), "precision": round(float(p), 3), "recall": round(float(r), 3), "f1": round(float(f), 3),
          "by_condition": cond, "model": str(model_out)}
    Path(str(model_out) + ".eval.json").write_text(json.dumps(ev, indent=2))
    return ev


def example_spectrograms(f_c=24e9, prf=8000, seed=3):
    """One drone and one bird micro-Doppler spectrogram (downsampled), for the console's plots."""
    rng = np.random.default_rng(seed)
    out = {}
    for k in ("drone", "bird"):
        S = spectrogram(radar_return(k, rng, f_c=f_c, prf=prf, snr_db=20), prf)
        S = S[::2, ::2]
        out[k] = {"db": np.round(S - S.max(), 1).tolist(), "doppler_hz": [round(x, 1) for x in ((np.arange(S.shape[1]) - S.shape[1] / 2) / S.shape[1] * prf)],
                  "time_s": [round(i * 128 / prf, 3) for i in range(S.shape[0])]}
    return out
