#!/usr/bin/env python3
"""AeraGuard open-tools lab: one command-line entry for the console (R) to call. Every command prints one JSON line
(the answer) as its last line; long commands write a progress file the console polls.

Open-source pieces, all with licences that allow commercial use:
  SAPIENT proto files (Dstl, Apache-2.0) + protobuf (BSD-3)  -> sapient-*
  Acoular (BSD-3), pyroomacoustics (MIT), scikit-learn (BSD-3) -> acoustic-*
  Stone Soup (Dstl, MIT)                                       -> fusion
  rasterio (BSD-3) + Environment Agency LiDAR (OGL v3)         -> terrain-*
  pyulog (BSD-3), PX4 logs                                     -> flight-*
  numpy / scipy (BSD-3)                                        -> radar-*, rf-*

Commands
  check
  sapient-run      --input J --out DIR [--host H --port P] [--selftest]
  sapient-validate --file BIN
  acoustic-dataset --out DIR [--n 300] [--seed 0] [--progress F]
  acoustic-import  --src DIR --out DIR
  acoustic-train   --data DIR --model F
  acoustic-classify --model F --wav F
  acoustic-bearing --out J [--n 12] [--method NormMUSIC] [--progress F]
  acoustic-example --out J
  fusion           --site J --out J [--duration 300] [--runs 3] [--drones 3] [--birds 4] [--overrides J] [--progress F]
  terrain-grid     --dsm F [F ...] [--dtm F ...] --lat L --lon L --site ID --out J [--extent 500] [--cell 2]
  terrain-viewshed --grid J --sensors J --out J [--alt 30] [--cell 10]
  terrain-test-tile --out F --lat L --lon L
  flight-ulog      --ulg F --out CSV
  flight-sim       --pattern P --lat L --lon L --out CSV [--speed 8] [--alt 30] [--wind 2] [--seed 0]
  radar-train      --out MODEL [--source sim|folder|kth] [--src PATH] [--n 300] [--fc 24e9]
  rf-train         --out MODEL [--source sim|dronerf] [--src PATH] [--n 300]
  radar-example    --out J
  harness-sim      [--port P --seconds S] [--out J]   SIMULATED Dstl harness: grade a simulated node or a real one
  radar-sim        --host H [--port 14000] [--seconds 60]  SIMULATED commercial radar to a fusion hub
  footage          --out DIR [--seconds 6]           SIMULATED day / dusk / night / thermal clips with truth
  footage-check    --folder DIR [--detections CSV]   detection rate per clip
  isaac-sim-output --out DIR [--frames 12]           SIMULATED Isaac Sim (BasicWriter) output
  motion-train     --out J [--n 600] [--csv TRACKS]  motion classifier weights for the node
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
import traceback
from pathlib import Path
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "lab"))


def out(obj):
    print(json.dumps(obj, default=lambda o: o.item() if hasattr(o, "item") else str(o)), flush=True)


def _prog(path, **kw):
    if path:
        Path(path).write_text(json.dumps({"pid": os.getpid(), **kw}))


def cmd_check(a):
    import importlib
    res = {"ok": True, "python": sys.version.split()[0], "packages": {}}
    for name, mod in [("acoular", "acoular"), ("pyroomacoustics", "pyroomacoustics"), ("stonesoup", "stonesoup"),
                      ("rasterio", "rasterio"), ("pyulog", "pyulog"), ("scikit-learn", "sklearn"), ("protobuf", "google.protobuf"),
                      ("grpcio-tools", "grpc_tools"), ("scipy", "scipy"), ("numpy", "numpy")]:
        try:
            m = importlib.import_module(mod)
            res["packages"][name] = getattr(m, "__version__", "installed")
        except Exception as e:
            res["packages"][name] = None
    try:
        import sapient_tools as S
        S.pb(); res["sapient_proto"] = "BSI Flex 335 v2.0 generated"
    except Exception as e:
        res["sapient_proto"] = f"not available: {e}"
    res["missing"] = [k for k, v in res["packages"].items() if v is None]
    return res


# ---------------------------------------------------------------- SAPIENT

def cmd_sapient_run(a):
    import sapient_tools as S
    j = json.loads(Path(a.input).read_text())
    site = j.get("site_id", "site")
    sensors = j.get("sensors", [])
    msgs = []
    for s in sensors:
        msgs.append(("registration", s["id"], S.build_registration(s, site)))
        msgs.append(("status_report", s["id"], S.build_status(s, site, first=True)))
    for d in j.get("detections", []):
        sensor = next((s for s in sensors if s["id"] == d.get("sensor")), None)
        msgs.append(("detection_report", d.get("sensor", "hub"), S.build_detection(d, site, sensor)))
    if j.get("alerts"):
        hub = {"id": "hub", "name": "AeraGuard hub", "type": "fusion", "lat": j.get("origin", {}).get("lat", 0), "lon": j.get("origin", {}).get("lon", 0),
               "model": "AeraGuard fusion hub"}
        msgs.append(("registration", "hub", S.build_registration(hub, site)))
        for al in j["alerts"]:
            msgs.append(("alert", "hub", S.build_alert(al, site)))
    od = Path(a.out); od.mkdir(parents=True, exist_ok=True)
    rows, problems = [], 0
    with open(od / "sapient_messages.bin", "wb") as f:
        for kind, sid, m in msgs:
            p = S.validate(m); problems += len(p)
            rows.append({"kind": kind, "sensor": sid, "node_id": m.node_id, "bytes": len(m.SerializeToString()), "problems": p})
            f.write(S.frame(m))
    (od / "sapient_messages.json").write_text(json.dumps([S.to_dict(m) for _, _, m in msgs], indent=1))
    res = {"ok": True, "messages": len(msgs), "problems": problems, "rows": rows, "files": [str(od / "sapient_messages.bin"), str(od / "sapient_messages.json")],
           "framing": "4-byte little-endian length + protobuf (as the Dstl test harness)"}
    by_node = {}
    for kind, sid, m in msgs:
        by_node.setdefault(sid, []).append(m)
    if a.selftest or a.host:
        mock = None
        try:
            if a.selftest:
                mock = S.MockFusionNode(); host, port = "127.0.0.1", mock.port
            else:
                host, port = a.host, int(a.port)
            sends = []
            for sid, lst in by_node.items():  # one connection per node, registration first (as a real node)
                r = S.send(host, port, lst, wait_s=a.wait)
                sends.append({"sensor": sid, **r})
            res["sent"] = sends
            res["target"] = f"{host}:{port}" + (" (local test node)" if a.selftest else "")
            if mock:
                time.sleep(0.3); res["test_node_log"] = mock.log[-50:]
        except Exception as e:
            res["send_error"] = f"{type(e).__name__}: {e}"
        finally:
            if mock:
                mock.close()
    return res


def cmd_sapient_validate(a):
    import sapient_tools as S
    data = Path(a.file).read_bytes()
    msgs, rest = S.unframe(data)
    rows = [{"kind": m.WhichOneof("content"), "node_id": m.node_id, "problems": S.validate(m)} for m in msgs]
    return {"ok": True, "messages": len(msgs), "trailing_bytes": len(rest), "problems": sum(len(r["problems"]) for r in rows), "rows": rows}


# ---------------------------------------------------------------- acoustic

def cmd_acoustic_dataset(a):
    import acoustic as A
    _prog(a.progress, done=0, total=a.n)
    r = A.make_dataset(a.out, n=a.n, seed=a.seed, progress=a.progress)
    return {"ok": True, **r}


def cmd_acoustic_import(a):
    import acoustic as A
    return {"ok": True, **A.import_folder(a.src, a.out)}


def cmd_acoustic_train(a):
    import acoustic as A
    return {"ok": True, **A.train(a.data, a.model)}


def cmd_acoustic_classify(a):
    import acoustic as A
    return {"ok": True, **A.classify(a.model, a.wav)}


def cmd_acoustic_bearing(a):
    import acoustic as A
    r = A.bearing_eval(n=a.n, method=a.method, progress=a.progress)
    Path(a.out).write_text(json.dumps(r))
    return {"ok": True, "method": r["method"], "frames": r["frames"], "summary": r["summary"], "file": a.out}


def cmd_acoustic_example(a):
    import numpy as np
    import acoustic as A
    rng = np.random.default_rng(4)
    res = {}
    for name, drone in (("drone_150m", True), ("background_only", False)):
        x, tr = A.simulate_pass(rng, duration=2.0, range_m=150, alt_m=30, bg="wind", drone=drone)
        mono = x.mean(axis=1)
        nfft, hop = 1024, 256
        fr = np.lib.stride_tricks.sliding_window_view(mono, nfft)[::hop] * np.hanning(nfft)
        S = 10 * np.log10(np.abs(np.fft.rfft(fr, axis=1)) ** 2 + 1e-20)
        S = S[:, : int(5000 / (A.FS / nfft))]
        res[name] = {"db": np.round(S - S.max(), 1)[::2].tolist(), "freq_hz": [round(i * A.FS / nfft) for i in range(S.shape[1])],
                     "snr_db": tr["snr_db"], "background_db": tr["background_db"], "source_db": tr["source_db"]}
    x, tr = A.simulate_pass(rng, duration=4.0, range_m=100, alt_m=30, bg="wind", source_db=76)
    est = A.doa_frames(x)
    res["bearing"] = {"true": [round(v, 1) for v in tr["az_deg"]], "estimated": [round(e["az_deg"], 1) for e in est],
                      "snr_db": tr["snr_db"], "mics": A.uma16().T.round(4).tolist()}
    Path(a.out).write_text(json.dumps(res))
    return {"ok": True, "file": a.out}


# ---------------------------------------------------------------- fusion, terrain, flights

def cmd_fusion(a):
    import fusion as F
    site = json.loads(Path(a.site).read_text())
    ov = json.loads(Path(a.overrides).read_text()) if a.overrides else None
    _prog(a.progress, done=0, total=a.runs)
    r = F.run(site["sensors"], duration_s=a.duration, dt_s=1.0, n_drones=a.drones, n_birds=a.birds, seed=a.seed,
              runs=a.runs, progress=a.progress, sensor_overrides=ov, extent_m=a.extent)
    Path(a.out).write_text(json.dumps(r))
    return {"ok": True, "summary": r["summary"], "pd_by_range": r["pd_by_range"], "gospa_mean": r["gospa_mean"], "file": a.out}


def cmd_terrain_grid(a):
    import terrain as T
    g = T.build_grid(a.dsm, a.lat, a.lon, extent_m=a.extent, cell_m=a.cell, dtm_files=a.dtm or None, site_id=a.site)
    Path(a.out).write_text(json.dumps(g))
    return {"ok": True, "file": a.out, "cells": g["nx"] * g["ny"], "coverage": g["coverage"], "attribution": g["attribution"],
            "surface_min": float(min(min(r) for r in g["surface"])), "surface_max": float(max(max(r) for r in g["surface"]))}


def cmd_terrain_viewshed(a):
    import terrain as T
    g = json.loads(Path(a.grid).read_text())
    sensors = json.loads(Path(a.sensors).read_text())
    _prog(a.progress, done=0, total=len(sensors))
    vs = {}
    for i, s in enumerate(sensors):
        vs.update(T.viewsheds(g, [s], alt_m=a.alt, cell_m=a.cell))
        _prog(a.progress, done=i + 1, total=len(sensors))
    Path(a.out).write_text(json.dumps({"alt_m": a.alt, "viewsheds": vs}))
    return {"ok": True, "file": a.out, "blocked_share": {k: v["blocked_share"] for k, v in vs.items()}}


def cmd_terrain_test_tile(a):
    import terrain as T
    return {"ok": True, "file": T.make_test_tile(a.out, a.lat, a.lon, blocks=((60, 0, 30, 30, 15.0), (-40, 80, 60, 15, 12.0)))}


def cmd_flight_ulog(a):
    import flightlogs as FL
    return {"ok": True, **FL.ulog_to_csv(a.ulg, a.out)}


def cmd_flight_sim(a):
    import flightlogs as FL
    return {"ok": True, **FL.simulate_flight(a.pattern, a.lat, a.lon, a.out, speed=a.speed, alt=a.alt, wind=(a.wind, 0.0), seed=a.seed)}


# ---------------------------------------------------------------- radar and RF

def cmd_radar_train(a):
    import radar_rf as R
    if a.source == "sim":
        X, y, m = R.radar_dataset(a.n, seed=a.seed, f_c=a.fc)
    elif a.source == "kth":
        X, y, m = R.load_kth_mat(a.src)
    else:
        X, y, m = R.load_iq_folder(a.src, prf=a.prf)
    return {"ok": True, **R.train_eval(X, y, m, a.out, "radar")}


def cmd_rf_train(a):
    import radar_rf as R
    X, y, m = R.rf_dataset(a.n, seed=a.seed) if a.source == "sim" else R.load_dronerf(a.src)
    return {"ok": True, **R.train_eval(X, y, m, a.out, "rf")}


def cmd_radar_example(a):
    import radar_rf as R
    Path(a.out).write_text(json.dumps(R.example_spectrograms()))
    return {"ok": True, "file": a.out}


# ---- 1.9.0: SIMULATED hardware data and the motion classifier -------------------------------------------------

def cmd_harness_sim(a):
    import sim_hardware as H
    if a.port:
        return H.harness(port=a.port, seconds=a.seconds, host=a.host, out=a.out or None)
    r = H.harness_selftest(seconds=a.seconds)
    if a.out:
        Path(a.out).write_text(json.dumps(r, indent=1))
    return r


def cmd_radar_sim(a):
    import sim_hardware as H
    site = json.loads(Path(a.site).read_text()) if a.site else None
    return H.radar(a.host, a.port, seconds=a.seconds, site=site)


def cmd_footage(a):
    import sim_hardware as H
    return H.footage(a.out, seconds=a.seconds)


def cmd_footage_check(a):
    import sim_hardware as H
    return H.footage_check(a.folder, a.detections or None)


def cmd_isaac_sim_output(a):
    import sim_hardware as H
    return H.isaac(a.out, frames=a.frames)


def cmd_motion_train(a):
    import motion as M
    m = M.train_from_csv(a.csv, a.out, seed=a.seed) if a.csv else M.train(a.out, n_each=a.n, seed=a.seed)
    r = {k: m.get(k) for k in ("test_accuracy", "drone_recall", "bird_rejection", "precision", "single_camera_accuracy", "importance",
                              "trained_on", "use_when_sigma_below_m", "n_train", "n_test")}
    r["weights"] = a.out; r["simulated"] = not a.csv
    return r


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = p.add_subparsers(dest="cmd", required=True)
    sp.add_parser("check")
    s = sp.add_parser("harness-sim"); s.add_argument("--port", type=int, default=0); s.add_argument("--host", default="0.0.0.0")
    s.add_argument("--seconds", type=float, default=14.0); s.add_argument("--out", default="")
    s = sp.add_parser("radar-sim"); s.add_argument("--host", required=True); s.add_argument("--port", type=int, default=14000)
    s.add_argument("--seconds", type=float, default=60.0); s.add_argument("--site", default="")
    s = sp.add_parser("footage"); s.add_argument("--out", required=True); s.add_argument("--seconds", type=float, default=6.0)
    s = sp.add_parser("footage-check"); s.add_argument("--folder", required=True); s.add_argument("--detections", default="")
    s = sp.add_parser("isaac-sim-output"); s.add_argument("--out", required=True); s.add_argument("--frames", type=int, default=12)
    s = sp.add_parser("motion-train"); s.add_argument("--out", required=True); s.add_argument("--n", type=int, default=600); s.add_argument("--seed", type=int, default=0)
    s.add_argument("--csv", default="")
    s = sp.add_parser("sapient-run"); s.add_argument("--input", required=True); s.add_argument("--out", required=True)
    s.add_argument("--host", default=""); s.add_argument("--port", default="0"); s.add_argument("--selftest", action="store_true"); s.add_argument("--wait", type=float, default=2.0)
    s = sp.add_parser("sapient-validate"); s.add_argument("--file", required=True)
    s = sp.add_parser("acoustic-dataset"); s.add_argument("--out", required=True); s.add_argument("--n", type=int, default=300); s.add_argument("--seed", type=int, default=0); s.add_argument("--progress", default="")
    s = sp.add_parser("acoustic-import"); s.add_argument("--src", required=True); s.add_argument("--out", required=True)
    s = sp.add_parser("acoustic-train"); s.add_argument("--data", required=True); s.add_argument("--model", required=True)
    s = sp.add_parser("acoustic-classify"); s.add_argument("--model", required=True); s.add_argument("--wav", required=True)
    s = sp.add_parser("acoustic-bearing"); s.add_argument("--out", required=True); s.add_argument("--n", type=int, default=12); s.add_argument("--method", default="NormMUSIC"); s.add_argument("--progress", default="")
    s = sp.add_parser("acoustic-example"); s.add_argument("--out", required=True)
    s = sp.add_parser("fusion"); s.add_argument("--site", required=True); s.add_argument("--out", required=True)
    s.add_argument("--duration", type=float, default=300); s.add_argument("--runs", type=int, default=3); s.add_argument("--drones", type=int, default=3)
    s.add_argument("--birds", type=int, default=4); s.add_argument("--seed", type=int, default=0); s.add_argument("--extent", type=float, default=500)
    s.add_argument("--overrides", default=""); s.add_argument("--progress", default="")
    s = sp.add_parser("terrain-grid"); s.add_argument("--dsm", nargs="+", required=True); s.add_argument("--dtm", nargs="*", default=[])
    s.add_argument("--lat", type=float, required=True); s.add_argument("--lon", type=float, required=True); s.add_argument("--site", default="")
    s.add_argument("--out", required=True); s.add_argument("--extent", type=float, default=500); s.add_argument("--cell", type=float, default=2)
    s = sp.add_parser("terrain-viewshed"); s.add_argument("--grid", required=True); s.add_argument("--sensors", required=True); s.add_argument("--out", required=True)
    s.add_argument("--alt", type=float, default=30); s.add_argument("--cell", type=float, default=10); s.add_argument("--progress", default="")
    s = sp.add_parser("terrain-test-tile"); s.add_argument("--out", required=True); s.add_argument("--lat", type=float, required=True); s.add_argument("--lon", type=float, required=True)
    s = sp.add_parser("flight-ulog"); s.add_argument("--ulg", required=True); s.add_argument("--out", required=True)
    s = sp.add_parser("flight-sim"); s.add_argument("--pattern", required=True); s.add_argument("--lat", type=float, required=True); s.add_argument("--lon", type=float, required=True)
    s.add_argument("--out", required=True); s.add_argument("--speed", type=float, default=8); s.add_argument("--alt", type=float, default=30); s.add_argument("--wind", type=float, default=2); s.add_argument("--seed", type=int, default=0)
    s = sp.add_parser("radar-train"); s.add_argument("--out", required=True); s.add_argument("--source", default="sim"); s.add_argument("--src", default="")
    s.add_argument("--n", type=int, default=300); s.add_argument("--seed", type=int, default=0); s.add_argument("--fc", type=float, default=24e9); s.add_argument("--prf", type=float, default=8000)
    s = sp.add_parser("rf-train"); s.add_argument("--out", required=True); s.add_argument("--source", default="sim"); s.add_argument("--src", default="")
    s.add_argument("--n", type=int, default=300); s.add_argument("--seed", type=int, default=0)
    s = sp.add_parser("radar-example"); s.add_argument("--out", required=True)
    a = p.parse_args()
    fn = globals()["cmd_" + a.cmd.replace("-", "_")]
    try:
        res = fn(a)
        if isinstance(res, dict) and "ok" not in res:
            res = dict(res, ok=True)
    except Exception as e:
        res = {"ok": False, "error": f"{type(e).__name__}: {e}", "trace": traceback.format_exc()[-1500:]}
    out(res)
    sys.exit(0 if res.get("ok") else 1)


if __name__ == "__main__":
    main()
