"""AeraGuard test-drone controller (Tello / Tello EDU / RoboMaster TT, or the built-in simulator).

  python aeraguard_drone.py serve --port 8770 --site site.json --data DIR      (token in AERAGUARD_DRONE_TOKEN)
  python aeraguard_drone.py plan --site site.json --kind orbit --alt 15 ...    (prints the plan as JSON)
  python aeraguard_drone.py selftest [--wind 1.5]                             (simulator: take off, fly an orbit, land)
Standard library only (Python 3.8+).
"""
import argparse
import json
import logging
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from drone.planner import Airspace, pattern, plan  # noqa: E402
from drone.fleet import Fleet  # noqa: E402
from drone.service import DroneService, make_server  # noqa: E402
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass


def load_site(path):
    if not path:
        return {}
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def cmd_serve(a):
    token = os.environ.get("AERAGUARD_DRONE_TOKEN", "")
    if len(token) < 16:
        print(json.dumps({"ok": False, "error": "AERAGUARD_DRONE_TOKEN must be set (16+ characters)"}))
        return 2
    logging.basicConfig(level=logging.INFO, format="[%(asctime)s] %(levelname)s %(name)s: %(message)s",
                        handlers=[logging.FileHandler(os.path.join(a.data, "drone.log")), logging.StreamHandler()])
    svc = Fleet(a.data, load_site(a.site))     # d1 at once; d2.. added from the console (two-drone flights)
    if a.config:
        svc.get("d1").configure(**json.loads(a.config))
    srv = make_server(svc, a.port, token)
    print(json.dumps({"ok": True, "port": srv.server_address[1], "pid": os.getpid()}), flush=True)
    try:
        srv.serve_forever(poll_interval=0.2)
    except KeyboardInterrupt:
        pass
    finally:
        svc.close()
    return 0


def cmd_plan(a):
    site = load_site(a.site)
    cfg = json.loads(a.config) if a.config else {}
    launch = (float(cfg.get("launch_x", 0)), float(cfg.get("launch_y", -120)))
    air = Airspace(launch, cfg.get("geofence"), cfg.get("radius_m", 120), cfg.get("ceiling_m", 30), cfg.get("floor_m", 2), cfg.get("no_fly"),
                   cfg.get("margin_m", 4))
    kw = json.loads(a.params) if a.params else {}
    p = plan(pattern(a.kind, site, launch, a.alt, **kw), air, speed_ms=a.speed, battery_pct=a.battery, reserve_pct=cfg.get("reserve_pct", 30))
    print(json.dumps(p))
    return 0 if p["ok"] else 1


def cmd_selftest(a):
    """Simulator flight with the real controller: connect, preflight, take off, orbit plan, mission, land."""
    import tempfile
    d = tempfile.mkdtemp(prefix="agdrone_")
    site = load_site(a.site) if a.site else {"walls": [{"points": [[-120, -90], [120, -90], [120, 90], [-120, 90], [-120, -90]], "height_m": 5.2}],
                                              "yards": [{"id": "yard_1", "points": [[-40, -70], [40, -70], [40, -20], [-40, -20], [-40, -70]]}],
                                              "origin": {"lat": 50.79972568363214, "lon": -1.831941627669585}}
    svc = DroneService(d, site)
    svc.configure(launch_x=0.0, launch_y=-125.0, launch_heading_deg=0.0, radius_m=300.0, speed_ms=a.speed)
    svc.connect("sim", sim_opts={"wind_ms": [a.wind, 0.0], "gust_ms": a.gust})
    p = svc.make_plan(a.kind, alt=a.alt, offset_m=15, points=16, radius_m=12)
    if not p["ok"]:
        print(json.dumps({"pass": False, "problems": p["problems"]}))
        return 1
    svc.takeoff("selftest")
    t0 = time.time()
    while svc.mode != "hover" and time.time() - t0 < 20:
        time.sleep(0.1)
    svc.start_mission("selftest")
    errs, est_err = [], []
    limit = p["summary"]["duration_s"] * 2.5 + 30
    while svc.mode == "mission" and time.time() - t0 < limit:
        time.sleep(0.2)
        s = svc.status()
        if s["mission"]["cross_track"] is not None:
            errs.append(s["mission"]["cross_track"])
        tr, pos = s["sim_truth"], s["position"]
        est_err.append(((tr["x"] - pos["x"]) ** 2 + (tr["y"] - pos["y"]) ** 2) ** 0.5)
    completed = svc.follower is not None and svc.follower.done
    svc.land("selftest")
    t1 = time.time()
    while svc.mode != "connected" and time.time() - t1 < 30:
        time.sleep(0.1)
    errs.sort()
    est_err.sort()
    res = {"pass": bool(completed and svc.mode == "connected" and errs and errs[int(len(errs) * 0.95) - 1] < 6.0),
           "completed": completed, "mode": svc.mode, "flight_s": round(time.time() - t0, 1), "planned_s": p["summary"]["duration_s"],
           "cross_track_p50_m": errs[len(errs) // 2] if errs else None, "cross_track_p95_m": errs[int(len(errs) * 0.95) - 1] if errs else None,
           "estimate_error_p95_m": round(est_err[int(len(est_err) * 0.95) - 1], 2) if est_err else None,
           "points_logged": len(svc.rows), "saved": svc.saved, "events": [e["text"] for e in svc.events][-8:]}
    svc.close()
    print(json.dumps(res))
    return 0 if res["pass"] else 1


def main(argv=None):
    ap = argparse.ArgumentParser(prog="aeraguard_drone")
    sub = ap.add_subparsers(dest="cmd")
    s = sub.add_parser("serve")
    s.add_argument("--port", type=int, default=8770)
    s.add_argument("--site")
    s.add_argument("--data", required=True)
    s.add_argument("--config")
    p = sub.add_parser("plan")
    p.add_argument("--site", required=True)
    p.add_argument("--kind", default="orbit")
    p.add_argument("--alt", type=float, default=15)
    p.add_argument("--speed", type=float, default=3)
    p.add_argument("--battery", type=float, default=100)
    p.add_argument("--config")
    p.add_argument("--params")
    t = sub.add_parser("selftest")
    t.add_argument("--site")
    t.add_argument("--kind", default="figure8")
    t.add_argument("--alt", type=float, default=12)
    t.add_argument("--speed", type=float, default=3)
    t.add_argument("--wind", type=float, default=0.0)
    t.add_argument("--gust", type=float, default=0.0)
    a = ap.parse_args(argv)
    fn = {"serve": cmd_serve, "plan": cmd_plan, "selftest": cmd_selftest}.get(a.cmd)
    if fn is None:
        ap.print_help()
        return 2
    return fn(a)


if __name__ == "__main__":
    sys.exit(main())
