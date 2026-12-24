"""Motion-signature classifier: drone or bird from how the track moves (application Challenge 2: "a classifier using
motion signature and cross-sensor agreement").

Drones: legs at a steady speed, hovering, smooth turns, steady height, a climb or descent at the drop.
Birds:  flapping flight with speed changes and undulation in height, frequent turns, gliding and circling.

Trajectories are SIMULATED here (no labelled real tracks yet), measured with camera-like noise and smoothed by the same
constant-velocity Kalman filter the Jetson node uses, so the features match what the node computes. A logistic model
(numpy, no extra package) is fitted on standardised features and saved as JSON for the node
(aeraguard_jetson models/motion_weights.json). Replace with weights fitted on real tracks from the February flights.

Features (over the last window_s of a track, the node's motion.py computes the same):
  speed_mean, speed_cv, climb_std, turn_rate_std, hover_frac, straightness, accel_std
"""
import json
import math

import numpy as np

FEATURES = ["speed_mean", "speed_cv", "climb_std", "turn_rate_std", "hover_frac", "straightness", "accel_std"]


def features(t, x, y, z, vx, vy):
    """The motion features from a filtered track (arrays over the window). Same code as the node's motion.py."""
    t, x, y, z, vx, vy = [np.asarray(a, float) for a in (t, x, y, z, vx, vy)]
    sp = np.hypot(vx, vy)
    dt = np.diff(t)
    dt[dt <= 0] = 1e-3
    mean = float(sp.mean())
    cv = float(sp.std() / mean) if mean > 0.3 else 0.0
    climb = np.diff(z) / dt
    hd = np.degrees(np.arctan2(vx, vy))
    dh = (np.diff(hd) + 180.0) % 360.0 - 180.0
    moving = sp[1:] > 1.0
    turn = (dh / dt)[moving] if moving.any() else np.zeros(1)
    path = float(np.hypot(np.diff(x), np.diff(y)).sum())
    net = float(math.hypot(x[-1] - x[0], y[-1] - y[0]))
    acc = np.diff(sp) / dt
    return [mean, cv, float(climb.std()), float(np.clip(turn, -180, 180).std()), float((sp < 1.0).mean()),
            net / path if path > 1.0 else 1.0, float(acc.std())]


def kalman_track(t, mx, my, r_sd, accel_sd=4.0, Rs=None):
    """The node's constant-velocity Kalman filter on noisy positions -> filtered x, y, vx, vy. Rs: per-sample 2x2
    covariance (long along the line of sight, as the node's camera measurements); else isotropic r_sd."""
    X = np.array([mx[0], my[0], 0.0, 0.0]); P = np.diag([r_sd[0] ** 2, r_sd[0] ** 2, 225.0, 225.0])
    out = [X.copy()]
    for k in range(1, len(t)):
        dt = t[k] - t[k - 1]
        F = np.eye(4); F[0, 2] = F[1, 3] = dt
        G = np.array([[dt * dt / 2, 0], [0, dt * dt / 2], [dt, 0], [0, dt]])
        X = F @ X; P = F @ P @ F.T + accel_sd ** 2 * G @ G.T
        H = np.zeros((2, 4)); H[0, 0] = H[1, 1] = 1
        R = Rs[k] if Rs is not None else np.eye(2) * r_sd[k] ** 2
        S = H @ P @ H.T + R; K = P @ H.T @ np.linalg.inv(S)
        X = X + K @ (np.array([mx[k], my[k]]) - X[:2]); P = (np.eye(4) - K @ H) @ P
        out.append(X.copy())
    o = np.array(out)
    return o[:, 0], o[:, 1], o[:, 2], o[:, 3]


def sim_drone(rng, dur, rate):
    n = int(dur * rate); t = np.arange(n) / rate
    v = rng.uniform(3, 15); hd = rng.uniform(0, 2 * math.pi); z0 = rng.uniform(10, 60)
    x = np.zeros(n); y = np.zeros(n); z = np.full(n, z0)
    mode, left = "leg", rng.uniform(1, 6)
    for k in range(1, n):
        dt = 1 / rate; left -= dt
        if left <= 0:
            r = rng.random()
            mode, left = ("hover", rng.uniform(1, 5)) if r < 0.3 else ("turn", rng.uniform(1, 3)) if r < 0.6 else ("leg", rng.uniform(2, 8))
            turn_rate = rng.uniform(-30, 30)
        s = 0.2 if mode == "hover" else v
        if mode == "turn":
            hd += math.radians(turn_rate) * dt
        x[k] = x[k - 1] + s * math.sin(hd) * dt + rng.normal(0, 0.05)
        y[k] = y[k - 1] + s * math.cos(hd) * dt + rng.normal(0, 0.05)
        z[k] = z[k - 1] + (rng.normal(0, 0.05) if mode != "hover" else 0) + (-1.0 * dt if mode == "hover" and rng.random() < 0.3 else 0)
    return t, x, y, z


def sim_bird(rng, dur, rate):
    n = int(dur * rate); t = np.arange(n) / rate
    kind = rng.choice(["flap", "glide", "circle"], p=[0.6, 0.2, 0.2])
    v = rng.uniform(6, 16); hd = rng.uniform(0, 2 * math.pi); z0 = rng.uniform(5, 60)
    und_a, und_f = rng.uniform(0.3, 1.5), rng.uniform(0.4, 2.5)
    x = np.zeros(n); y = np.zeros(n); z = np.full(n, z0)
    for k in range(1, n):
        dt = 1 / rate
        if kind == "circle":
            hd += math.radians(rng.uniform(15, 45)) * dt
        else:
            hd += math.radians(rng.normal(0, 60 if kind == "flap" else 20)) * dt
        s = max(1.5, v * (1 + 0.35 * math.sin(2 * math.pi * und_f * t[k] * 0.7) + rng.normal(0, 0.15)))
        x[k] = x[k - 1] + s * math.sin(hd) * dt
        y[k] = y[k - 1] + s * math.cos(hd) * dt
        z[k] = z0 + und_a * math.sin(2 * math.pi * und_f * t[k]) + (0.5 * t[k] if kind == "circle" else 0) + rng.normal(0, 0.1)
    return t, x, y, z


def dataset(n_each=600, seed=0, window_s=6.0, rate=10.0, noise="fused"):
    """noise: "fused" (two cameras crossing, or a radar range: 1-5 m) or "camera" (one camera, range from apparent
    size)."""
    rng = np.random.default_rng(seed)
    X, Y = [], []
    for label, fn in ((1, sim_drone), (0, sim_bird)):
        for _ in range(n_each):
            t, x, y, z = fn(rng, window_s, rate)
            if noise == "fused":
                sd = rng.uniform(1.0, 5.0) * np.ones(len(t))
                mx = x + rng.normal(0, 1, len(t)) * sd; my = y + rng.normal(0, 1, len(t)) * sd
                mz = z + rng.normal(0, 0.3, len(t))
                fx, fy, fvx, fvy = kalman_track(t, mx, my, sd)
                X.append(features(t, fx, fy, mz, fvx, fvy)); Y.append(label)
                continue
            # one camera: bearing and elevation are sharp (0.5 deg); range from apparent size is off by a slowly
            # drifting factor (sd 30 %), as in the node's camera_measurement
            rng_m = rng.uniform(40, 300); cam_b = rng.uniform(0, 2 * math.pi)
            cx, cy, ch = x.mean() - rng_m * math.sin(cam_b), y.mean() - rng_m * math.cos(cam_b), 6.0
            e = np.zeros(len(t)); e[0] = rng.normal(0, 0.3)
            for k in range(1, len(t)):
                e[k] = 0.98 * e[k - 1] + rng.normal(0, 0.3 * math.sqrt(1 - 0.98 ** 2))
            dx, dy = x - cx, y - cy; r = np.hypot(dx, dy); ux, uy = dx / r, dy / r
            lat = rng.normal(0, 1, len(t)) * np.maximum(1.0, r * math.radians(0.5))
            mx = cx + dx * (1 + e) - uy * lat; my = cy + dy * (1 + e) + ux * lat
            mz = ch + (z - ch) * (1 + e) + rng.normal(0, 0.1, len(t))
            Rs = []
            for k in range(len(t)):
                a, c = max(3.0, 0.3 * r[k]), max(1.0, r[k] * math.radians(0.5))
                Rot = np.array([[ux[k], -uy[k]], [uy[k], ux[k]]])
                Rs.append(Rot @ np.diag([a * a, c * c]) @ Rot.T)
            sd = np.full(len(t), 3.0)
            fx, fy, fvx, fvy = kalman_track(t, mx, my, sd, Rs=Rs)
            zs = mz
            X.append(features(t, fx, fy, zs, fvx, fvy)); Y.append(label)
    return np.array(X), np.array(Y)


def fit(X, Y, l2=1e-2, lr=0.2, iters=3000):
    mu, sd = X.mean(0), X.std(0) + 1e-9
    Z = (X - mu) / sd
    w = np.zeros(Z.shape[1]); b = 0.0
    for _ in range(iters):
        p = 1 / (1 + np.exp(-(Z @ w + b)))
        g = p - Y
        w -= lr * (Z.T @ g / len(Y) + l2 * w); b -= lr * g.mean()
    return {"features": FEATURES, "mean": mu.tolist(), "std": sd.tolist(), "w": w.tolist(), "b": float(b)}


def predict(model, f):
    z = (np.asarray(f, float) - np.asarray(model["mean"])) / np.asarray(model["std"])
    return float(1 / (1 + math.exp(-(z @ np.asarray(model["w"]) + model["b"]))))


def train(out_path=None, n_each=600, seed=0):
    Xtr, Ytr = dataset(n_each, seed, noise="fused")
    Xte, Yte = dataset(max(100, n_each // 3), seed + 1, noise="fused")
    Xc, Yc = dataset(max(100, n_each // 3), seed + 2, noise="camera")
    m = fit(Xtr, Ytr)
    pc = np.array([predict(m, f) for f in Xc])
    p = np.array([predict(m, f) for f in Xte])
    acc = float(((p >= 0.5) == Yte).mean())
    tp = float(((p >= 0.5) & (Yte == 1)).sum()); fp = float(((p >= 0.5) & (Yte == 0)).sum()); fn = float(((p < 0.5) & (Yte == 1)).sum())
    m.update({"schema": "aeraguard.motion.v1", "trained_on": "SIMULATED trajectories (replace with real tracks)", "window_s": 6.0,
              "test_accuracy": round(acc, 4), "drone_recall": round(tp / max(1, tp + fn), 4),
              "bird_rejection": round(float(((p < 0.5) & (Yte == 0)).sum() / max(1, (Yte == 0).sum())), 4),
              "precision": round(tp / max(1, tp + fp), 4), "n_train": int(len(Ytr)), "n_test": int(len(Yte)),
              "single_camera_accuracy": round(float(((pc >= 0.5) == Yc).mean()), 4),
              "use_when_sigma_below_m": 10.0,
              "note": "Motion separates drones from birds only with good positions (two cameras or radar range); "
                      "the node ignores it on single-camera tracks (position error over use_when_sigma_below_m).",
              "importance": dict(zip(FEATURES, [round(abs(v), 3) for v in m["w"]]))})
    if out_path:
        with open(out_path, "w") as f:
            json.dump(m, f, indent=1)
    return m


def train_from_csv(csv_path, out_path=None, window_s=6.0, seed=0):
    """Retrain on REAL labelled tracks: a CSV with columns track, label (drone|bird), t, x, y, alt, vx, vy (metres, local
    frame; as the node logs a track's history). Each track is cut into window_s windows; 25 % of tracks are held out."""
    import csv
    rows = {}
    for r in csv.DictReader(open(csv_path)):
        rows.setdefault((r["track"], r["label"].strip().lower()), []).append([float(r[k]) for k in ("t", "x", "y", "alt", "vx", "vy")])
    rng = np.random.default_rng(seed)
    keys = list(rows); rng.shuffle(keys)
    test_keys = set(keys[: max(1, len(keys) // 4)])
    Xtr, Ytr, Xte, Yte = [], [], [], []
    for k in keys:
        a = np.array(sorted(rows[k])); lab = 1 if k[1].startswith("drone") else 0
        t0 = a[0, 0]
        while t0 + window_s <= a[-1, 0]:
            w = a[(a[:, 0] >= t0) & (a[:, 0] < t0 + window_s)]
            if len(w) >= 10:
                f = features(w[:, 0], w[:, 1], w[:, 2], w[:, 3], w[:, 4], w[:, 5])
                (Xte if k in test_keys else Xtr).append(f); (Yte if k in test_keys else Ytr).append(lab)
            t0 += window_s / 2
    if len(set(Ytr)) < 2:
        raise ValueError("need drone and bird tracks in the training part (found %d windows)" % len(Ytr))
    Xtr, Ytr, Xte, Yte = np.array(Xtr), np.array(Ytr), np.array(Xte), np.array(Yte)
    m = fit(Xtr, Ytr)
    p = np.array([predict(m, f) for f in Xte]) if len(Xte) else np.zeros(0)
    tp = float(((p >= 0.5) & (Yte == 1)).sum()); fn = float(((p < 0.5) & (Yte == 1)).sum())
    m.update({"schema": "aeraguard.motion.v1", "trained_on": "REAL tracks from %s" % csv_path.split("/")[-1], "window_s": window_s,
              "test_accuracy": round(float(((p >= 0.5) == Yte).mean()), 4) if len(p) else None,
              "drone_recall": round(tp / max(1, tp + fn), 4),
              "bird_rejection": round(float(((p < 0.5) & (Yte == 0)).sum() / max(1, (Yte == 0).sum())), 4),
              "n_train": int(len(Ytr)), "n_test": int(len(Yte)), "use_when_sigma_below_m": 10.0,
              "importance": dict(zip(FEATURES, [round(abs(v), 3) for v in m["w"]]))})
    if out_path:
        with open(out_path, "w") as f:
            json.dump(m, f, indent=1)
    return m
