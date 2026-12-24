"""Fusion lab: simulate the AeraGuard sensors seeing drones and birds over a site, run a multi-sensor tracker built
from Stone Soup (Dstl's open-source tracking framework, MIT licence) and score it the way a trial would: track
probability of detection by range, time to first track, false tracks, position error, and GOSPA over time.

Ground plane, metres east (x) / north (y) of the site origin (the console's site frame). State [x, vx, y, vy].
Sensors (from the site file): camera (bearing + coarse range from apparent size), acoustic array (bearing only),
radar (range + bearing). Each has a field of view, a range at which detection chance is 50 %, a false-alarm rate.
Tracks start from camera or radar detections (bearing-only detections cannot start a track) and are updated by all.
"""
from __future__ import annotations

import datetime as dt
import json
import math
import time
from pathlib import Path

import numpy as np


DEFAULTS = {
    "camera": {"bearing_sd_deg": 0.3, "range_sd_frac": 0.15, "r50_m": 220, "fa_per_scan": 0.02, "fov_deg": 110},
    "acoustic": {"bearing_sd_deg": 4.0, "r50_m": 120, "fa_per_scan": 0.05, "fov_deg": 360},
    "radar": {"bearing_sd_deg": 1.0, "range_sd_m": 3.0, "r50_m": 600, "fa_per_scan": 0.2, "fov_deg": 90},
}


def pdetect(r, r50, sharp=4.0):
    return 1.0 / (1.0 + (r / r50) ** sharp)


def _bearing(dx, dy):
    return math.degrees(math.atan2(dx, dy)) % 360


def _in_fov(sensor, dx, dy):
    fov = sensor.get("fov_deg", 360)
    if fov >= 359:
        return True
    d = (_bearing(dx, dy) - sensor.get("heading_deg", 0) + 180) % 360 - 180
    return abs(d) <= fov / 2


# ---------------------------------------------------------------- scenario

def make_truths(rng, duration_s, dt_s, n_drones=3, n_birds=4, extent_m=500.0, patterns=None):
    """Drones: inbound crossings from outside, a loiter, a fast low run. Birds: slow wandering, some in a flock."""
    steps = int(duration_s / dt_s)
    truths = []
    patterns = patterns or ["inbound", "loiter", "fast_low", "inbound", "zigzag"]
    for i in range(n_drones):
        kind = patterns[i % len(patterns)]
        a = rng.uniform(0, 2 * math.pi)
        start = np.array([extent_m * math.sin(a), extent_m * math.cos(a)])
        speed = {"inbound": rng.uniform(5, 12), "loiter": rng.uniform(3, 6), "fast_low": rng.uniform(15, 22), "zigzag": rng.uniform(6, 10)}[kind]
        t_on = int(rng.uniform(0, 0.3) * steps)
        pts = []
        p = start.copy(); v = -p / np.linalg.norm(p) * speed
        for k in range(steps):
            if k < t_on:
                pts.append(None); continue
            if kind == "loiter" and np.linalg.norm(p) < 120:
                ang = math.atan2(v[1], v[0]) + 0.15 * dt_s
                v = speed * np.array([math.cos(ang), math.sin(ang)])
            if kind == "zigzag" and k % int(8 / dt_s) == 0:
                ang = math.atan2(v[1], v[0]) + rng.choice([-0.6, 0.6])
                v = speed * np.array([math.cos(ang), math.sin(ang)])
            p = p + v * dt_s
            if np.linalg.norm(p) > extent_m * 1.3:
                pts.append(None); continue
            pts.append((float(p[0]), float(p[1]), float(v[0]), float(v[1])))
        truths.append({"id": f"D{i + 1}", "cls": "drone", "pattern": kind, "points": pts})
    flock_centre = rng.uniform(-200, 200, 2)
    for j in range(n_birds):
        p = (flock_centre + rng.normal(0, 20, 2)) if j < n_birds // 2 else rng.uniform(-extent_m, extent_m, 2)
        v = rng.normal(0, 4, 2)
        pts = []
        for k in range(steps):
            v = 0.95 * v + rng.normal(0, 1.2, 2)
            v = v / max(1.0, np.linalg.norm(v) / 12)
            p = p + v * dt_s
            pts.append((float(p[0]), float(p[1]), float(v[0]), float(v[1])))
        truths.append({"id": f"B{j + 1}", "cls": "bird", "pattern": "flock" if j < n_birds // 2 else "wander", "points": pts})
    return truths


def simulate_detections(rng, truths, sensors, steps, dt_s, extent_m=500.0, bird_pd_factor=0.8):
    """Per step, per sensor: a list of detections {sensor, kind, z (measurement), truth id or None}."""
    scans = []
    for k in range(steps):
        dets = []
        for s in sensors:
            prm = {**DEFAULTS.get(s["type"], DEFAULTS["camera"]), **s}
            for tr in truths:
                pt = tr["points"][k]
                if pt is None:
                    continue
                dx, dy = pt[0] - s["x"], pt[1] - s["y"]
                r = math.hypot(dx, dy)
                if r < 1 or not _in_fov(prm, dx, dy):
                    continue
                pd = pdetect(r, prm["r50_m"]) * (bird_pd_factor if tr["cls"] == "bird" else 1.0)
                if s["type"] == "acoustic" and tr["cls"] == "bird":
                    pd *= 0.15  # birds are mostly silent to a drone-tuned acoustic detector
                if rng.random() > pd:
                    continue
                b = math.radians(_bearing(dx, dy)) + rng.normal(0, math.radians(prm["bearing_sd_deg"]))
                if s["type"] == "acoustic":
                    z = [b]
                else:
                    rsd = prm.get("range_sd_m", prm.get("range_sd_frac", 0.1) * r)
                    z = [b, max(1.0, r + rng.normal(0, rsd))]
                dets.append({"sensor": s["id"], "type": s["type"], "z": z, "truth": tr["id"], "cls": tr["cls"]})
            for _ in range(rng.poisson(prm["fa_per_scan"])):  # clutter
                rr = rng.uniform(20, min(extent_m, prm["r50_m"] * 1.5))
                bb = math.radians(rng.uniform(0, 360)) if prm.get("fov_deg", 360) >= 359 else math.radians(prm.get("heading_deg", 0) + rng.uniform(-prm["fov_deg"] / 2, prm["fov_deg"] / 2))
                z = [bb] if s["type"] == "acoustic" else [bb, rr]
                dets.append({"sensor": s["id"], "type": s["type"], "z": z, "truth": None, "cls": "clutter"})
        scans.append(dets)
    return scans


# ---------------------------------------------------------------- tracker (Stone Soup)

def run_tracker(scans, sensors, dt_s, q=1.5, gate=12.0, min_points=2, delete_after=6):
    from stonesoup.dataassociator.neighbour import GNNWith2DAssignment
    from stonesoup.deleter.time import UpdateTimeStepsDeleter
    from stonesoup.hypothesiser.distance import DistanceHypothesiser
    from stonesoup.initiator.simple import MultiMeasurementInitiator
    from stonesoup.measures import Mahalanobis
    from stonesoup.models.measurement.nonlinear import Cartesian2DToBearing, CartesianToBearingRange
    from stonesoup.models.transition.linear import CombinedLinearGaussianTransitionModel, ConstantVelocity
    from stonesoup.predictor.kalman import ExtendedKalmanPredictor
    from stonesoup.types.array import StateVector
    from stonesoup.types.detection import Detection
    from stonesoup.types.state import GaussianState
    from stonesoup.updater.kalman import ExtendedKalmanUpdater

    # Stone Soup bearings are counter-clockwise from +x; ours are clockwise from north: convert at the edge.
    def to_ss(b):
        return math.pi / 2 - b

    trans = CombinedLinearGaussianTransitionModel([ConstantVelocity(q), ConstantVelocity(q)])
    predictor = ExtendedKalmanPredictor(trans)
    models = {}
    for s in sensors:
        prm = {**DEFAULTS.get(s["type"], DEFAULTS["camera"]), **s}
        off = StateVector([[s["x"]], [s["y"]]])
        bsd = math.radians(prm["bearing_sd_deg"])
        if s["type"] == "acoustic":
            models[s["id"]] = Cartesian2DToBearing(ndim_state=4, mapping=(0, 2), noise_covar=np.array([[bsd ** 2]]), translation_offset=off)
        else:
            models[s["id"]] = (prm, off, bsd)
    updater = ExtendedKalmanUpdater(measurement_model=None)
    hyp = DistanceHypothesiser(predictor, updater, measure=Mahalanobis(), missed_distance=gate)
    assoc = GNNWith2DAssignment(hyp)
    prior = GaussianState(StateVector([[0], [0], [0], [0]]), np.diag([50.0, 15.0, 50.0, 15.0]) ** 2)
    init_upd = ExtendedKalmanUpdater(measurement_model=None)
    initiator = MultiMeasurementInitiator(prior_state=prior, measurement_model=None, deleter=UpdateTimeStepsDeleter(3),
                                          data_associator=GNNWith2DAssignment(DistanceHypothesiser(predictor, init_upd, Mahalanobis(), missed_distance=gate)),
                                          updater=init_upd, min_points=min_points)
    deleter = UpdateTimeStepsDeleter(delete_after)

    t0 = dt.datetime(2027, 3, 1, 10, 0, 0)
    tracks = set()
    history = []  # per step: list of (track id, x, y)
    track_ids = {}
    for k, dets in enumerate(scans):
        ts = t0 + dt.timedelta(seconds=k * dt_s)
        detset = set()
        for d in dets:
            m = models[d["sensor"]]
            if d["type"] == "acoustic":
                det = Detection(StateVector([[to_ss(d["z"][0])]]), timestamp=ts, measurement_model=m)
            else:
                prm, off, bsd = m
                rsd = prm.get("range_sd_m", prm.get("range_sd_frac", 0.1) * d["z"][1])
                mm = CartesianToBearingRange(ndim_state=4, mapping=(0, 2), noise_covar=np.diag([bsd ** 2, rsd ** 2]), translation_offset=off)
                det = Detection(StateVector([[to_ss(d["z"][0])], [d["z"][1]]]), timestamp=ts, measurement_model=mm)
            det.metadata = {"truth": d["truth"], "sensor": d["sensor"], "type": d["type"]}
            detset.add(det)
        hyps = assoc.associate(tracks, detset, ts)
        used = set()
        for track, h in hyps.items():
            if h:
                track.append(updater.update(h)); used.add(h.measurement)
            else:
                track.append(h.prediction)
        tracks -= deleter.delete_tracks(tracks)
        free = {d for d in detset - used if d.metadata["type"] != "acoustic"}
        tracks |= initiator.initiate(free, ts)
        row = []
        for t in tracks:
            if id(t) not in track_ids:
                track_ids[id(t)] = f"T{len(track_ids) + 1}"
            sv = t.state_vector
            row.append((track_ids[id(t)], float(sv[0]), float(sv[2])))
        history.append(row)
    return history


# ---------------------------------------------------------------- scoring

def score(truths, history, sensors, dt_s, match_m=30.0, perimeter_m=None):
    steps = len(history)
    out = {"truths": []}
    pd_bins = {}
    track_owner = {}
    for k in range(steps):
        for (tid, x, y) in history[k]:
            best, bd = None, match_m
            for tr in truths:
                pt = tr["points"][k]
                if pt is None:
                    continue
                d = math.hypot(pt[0] - x, pt[1] - y)
                if d < bd:
                    best, bd = tr["id"], d
            track_owner.setdefault(tid, []).append(best)
    false_tracks = [tid for tid, own in track_owner.items() if sum(o is None for o in own) > 0.8 * len(own)]
    errs = []
    for tr in truths:
        seen, first, n_on = 0, None, 0
        for k in range(steps):
            pt = tr["points"][k]
            if pt is None:
                continue
            n_on += 1
            rng_near = min(math.hypot(pt[0] - s["x"], pt[1] - s["y"]) for s in sensors)
            band = int(rng_near // 100) * 100
            hit = None
            for (tid, x, y) in history[k]:
                d = math.hypot(pt[0] - x, pt[1] - y)
                if d < match_m and (hit is None or d < hit):
                    hit = d
            if tr["cls"] == "drone":
                b = pd_bins.setdefault(band, [0, 0]); b[1] += 1
                if hit is not None:
                    b[0] += 1
            if hit is not None:
                seen += 1; errs.append(hit) if tr["cls"] == "drone" else None
                if first is None:
                    first = k
        first_range = None
        if first is not None:
            pt = tr["points"][first]
            first_range = round(min(math.hypot(pt[0] - s["x"], pt[1] - s["y"]) for s in sensors), 1)
        on = next((k for k in range(steps) if tr["points"][k] is not None), None)
        out["truths"].append({"id": tr["id"], "cls": tr["cls"], "pattern": tr["pattern"], "steps": n_on,
                              "tracked_share": round(seen / n_on, 3) if n_on else None,
                              "time_to_track_s": None if first is None or on is None else round((first - on) * dt_s, 1),
                              "first_track_range_m": first_range})
    drones = [t for t in out["truths"] if t["cls"] == "drone"]
    out["summary"] = {
        "drones": len(drones),
        "drone_track_share": round(float(np.mean([t["tracked_share"] or 0 for t in drones])), 3) if drones else None,
        "median_time_to_track_s": (round(float(np.median([t["time_to_track_s"] for t in drones if t["time_to_track_s"] is not None])), 1)
                                   if any(t["time_to_track_s"] is not None for t in drones) else None),
        "false_tracks": len(false_tracks),
        "false_tracks_per_hour": round(len(false_tracks) / (steps * dt_s / 3600), 2),
        "position_rmse_m": round(float(np.sqrt(np.mean(np.square(errs)))), 1) if errs else None,
        "tracks_started": len(track_owner),
    }
    out["pd_by_range"] = [{"range_m": f"{b}-{b + 100}", "track_pd": round(v[0] / v[1], 3), "samples": v[1]} for b, v in sorted(pd_bins.items())]
    return out


def gospa_series(truths, history, c=40.0, p=1):
    """GOSPA per step (alpha = 2): localisation + missed + false parts, computed directly (Rahmathullah et al.)."""
    from scipy.optimize import linear_sum_assignment
    series = []
    for k, row in enumerate(history):
        X = [(pt[0], pt[1]) for tr in truths for pt in [tr["points"][k]] if pt is not None and tr["cls"] == "drone"]
        Y = [(x, y) for (_, x, y) in row]
        if not X and not Y:
            series.append(0.0); continue
        if X and Y:
            D = np.minimum(np.array([[math.hypot(a[0] - b[0], a[1] - b[1]) for b in Y] for a in X]), c) ** p
            r, col = linear_sum_assignment(D)
            loc = D[r, col]
            assigned = int(np.sum(loc < c ** p))
            cost = float(np.sum(loc[loc < c ** p])) + (c ** p / 2) * (len(X) + len(Y) - 2 * assigned)
        else:
            cost = (c ** p / 2) * (len(X) + len(Y))
        series.append(round(cost ** (1 / p), 2))
    return series


def run(site_sensors, duration_s=300.0, dt_s=1.0, n_drones=3, n_birds=4, seed=0, extent_m=500.0, runs=1, progress=None,
        sensor_overrides=None):
    """Monte Carlo over `runs` scenarios; returns summary, Pd by range and one example run for plotting."""
    sensors = []
    for s in site_sensors:
        t = s.get("type", "camera")
        if t not in DEFAULTS:
            continue
        d = {"id": s["id"], "type": t, "x": float(s["x"]), "y": float(s["y"]), "heading_deg": float(s.get("heading_deg", 0)),
             "fov_deg": float(s.get("fov_deg", DEFAULTS[t]["fov_deg"]))}
        if s.get("range_m"):
            d["r50_m"] = float(s["range_m"]) * 0.8
        d.update((sensor_overrides or {}).get(t, {}))
        sensors.append(d)
    if not sensors:
        raise ValueError("no camera, acoustic or radar sensors in the site")
    if not any(s["type"] in ("camera", "radar") for s in sensors):
        raise ValueError("tracks need a camera or radar: acoustic bearings alone cannot start a track")
    steps = int(duration_s / dt_s)
    all_scores, example = [], None
    t0 = time.time()
    for r in range(runs):
        rng = np.random.default_rng(seed + r)
        truths = make_truths(rng, duration_s, dt_s, n_drones, n_birds, extent_m)
        scans = simulate_detections(rng, truths, sensors, steps, dt_s, extent_m)
        hist = run_tracker(scans, sensors, dt_s)
        sc = score(truths, hist, sensors, dt_s)
        sc["gospa"] = gospa_series(truths, hist)
        all_scores.append(sc)
        if example is None:
            example = {"truths": [{"id": t["id"], "cls": t["cls"], "xy": [[round(p[0], 1), round(p[1], 1)] if p else None for p in t["points"]]} for t in truths],
                       "tracks": [[[tid, round(x, 1), round(y, 1)] for (tid, x, y) in row] for row in hist],
                       "detections_per_scan": [len(sd) for sd in scans]}
        if progress:
            Path(progress).write_text(json.dumps({"done": r + 1, "total": runs, "seconds": round(time.time() - t0, 1)}))
    keys = all_scores[0]["summary"].keys()
    summ = {}
    for k in keys:
        vals = [s["summary"][k] for s in all_scores if s["summary"][k] is not None]
        summ[k] = round(float(np.mean(vals)), 3) if vals else None
    bins = {}
    for s in all_scores:
        for b in s["pd_by_range"]:
            v = bins.setdefault(b["range_m"], [0.0, 0]); v[0] += b["track_pd"] * b["samples"]; v[1] += b["samples"]
    pd = [{"range_m": k, "track_pd": round(v[0] / v[1], 3), "samples": v[1]} for k, v in sorted(bins.items(), key=lambda kv: int(kv[0].split("-")[0]))]
    return {"runs": runs, "duration_s": duration_s, "sensors": sensors, "summary": summ, "pd_by_range": pd,
            "truths": all_scores[0]["truths"], "gospa_mean": round(float(np.mean([np.mean(s["gospa"]) for s in all_scores])), 2),
            "gospa_example": all_scores[0]["gospa"], "example": example}
