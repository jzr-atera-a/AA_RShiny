"""Tests for the test-drone controller: python -m pytest -q python_backend/drone/test_drone.py"""
import json
import math
import os
import sys
import tempfile
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from drone import sdk  # noqa: E402
from drone.frames import Estimator, Frame, to_geo, to_local  # noqa: E402
from drone.link import TelloLink  # noqa: E402
from drone.planner import Airspace, astar, pattern, plan, segment_free  # noqa: E402
from drone.safety import Supervisor  # noqa: E402
from drone.service import DroneService, make_server  # noqa: E402
from drone.sim import TelloSim  # noqa: E402

SITE = {"walls": [{"points": [[-120, -90], [120, -90], [120, 90], [-120, 90], [-120, -90]], "height_m": 5.2}],
        "yards": [{"id": "yard_1", "points": [[-40, -70], [40, -70], [40, -20], [-40, -20], [-40, -70]]}],
        "wings": [{"id": "area_a", "points": [[-90, 20], [-30, 20], [-30, 70], [-90, 70], [-90, 20]]}],
        "origin": {"lat": 50.79972568363214, "lon": -1.831941627669585}}


def test_state_round_trip_and_commands():
    s = sdk.parse_state("mid:-1;x:0;y:0;z:0;mpry:0,0,0;pitch:1;roll:-2;yaw:35;vgx:12;vgy:-3;vgz:0;templ:60;temph:63;tof:120;"
                        "h:110;bat:87;baro:31.52;time:12;agx:-3.00;agy:1.00;agz:-998.00;\r\n")
    assert s["yaw"] == 35 and s["bat"] == 87 and s["h"] == 110 and abs(s["baro"] - 31.52) < 1e-9 and s["mpry"] == [0, 0, 0]
    assert sdk.parse_state(sdk.format_state(s))["vgx"] == 12
    assert sdk.rc(150, -30, 0, 5) == "rc 100 -30 0 5"
    assert sdk.move("forward", 1000) == "forward 500" and sdk.move("up", 5) == "up 20"
    assert sdk.turn(-90) == "ccw 90" and sdk.turn(0) is None


def test_frames():
    f = Frame(10, -100, 90)                   # facing east at takeoff
    x, y = f.to_site(5, 0)                    # 5 m forward = 5 m east
    assert abs(x - 15) < 1e-9 and abs(y + 100) < 1e-9
    x, y = f.to_site(0, 5)                    # 5 m right of an east-facing nose = 5 m south
    assert abs(x - 10) < 1e-9 and abs(y + 105) < 1e-9
    fx, fy = f.to_frame(15, -100)
    assert abs(fx - 5) < 1e-9 and abs(fy) < 1e-9
    fwd, right = f.site_vel_to_body(1.0, 0.0, 90)
    assert abs(fwd - 1) < 1e-9 and abs(right) < 1e-9
    lat, lon = to_geo(SITE["origin"], 100, 50)
    xx, yy = to_local(SITE["origin"], lat, lon)
    assert abs(xx - 100) < 1e-6 and abs(yy - 50) < 1e-6


def test_estimator_dead_reckoning_and_fix():
    e = Estimator(Frame(0, 0, 0), trust_state_velocity=1.0)
    t = 1000.0
    for _ in range(50):                      # 5 s at 2 m/s north (vgx 20 dm/s forward, facing north)
        t += 0.1
        e.update({"yaw": 0, "vgx": 20, "vgy": 0, "h": 1000}, (0, 0), now=t)
    assert abs(e.y - 9.8) < 0.3 and abs(e.x) < 1e-6 and e.alt == 10.0
    assert e.sigma > 0.3
    e.fix(1, 2)
    assert (e.x, e.y, e.fixes) == (1, 2, 1)


def test_planner_patterns_astar_and_battery():
    air = Airspace((0, -125), radius_m=300, ceiling_m=30)
    for k in ["orbit", "crossing", "radial", "lawnmower", "ladder", "figure8"]:
        wps = pattern(k, SITE, (0, -125), 15)
        assert len(wps) >= 3, k
    # A* goes round a no-fly box below its top, straight over it above
    nf = [{"name": "block", "points": [[-20, -40], [20, -40], [20, 40], [-20, 40]], "top_m": 20}]
    air2 = Airspace((0, -125), radius_m=300, no_fly=nf, margin_m=3)
    low = astar(air2, (0, -80), (0, 80), 10)
    assert low is not None and len(low) > 2
    assert all(not air2.blocked(p, 10, 0.0) for p in low)
    high = astar(air2, (0, -80), (0, 80), 30)
    assert high == [(0, -80), (0, 80)]
    p = plan([(0, -80, 10), (0, 80, 10)], air2, speed_ms=3)
    assert p["ok"] and p["summary"]["length_m"] > 160
    for i in range(len(p["path"]) - 1):
        assert segment_free(air2, p["path"][i][:2], p["path"][i + 1][:2], 10)
    # geofence and battery problems are reported, not flown
    bad = plan([(0, -125, 10), (0, 400, 10)], air, speed_ms=3)
    assert not bad["ok"] and "geofence" in bad["problems"][0]
    long = plan(pattern("lawnmower", SITE, (0, -125), 15, spacing_m=10), Airspace((0, -125), radius_m=400), speed_ms=2, battery_pct=60)
    assert not long["ok"] and "Battery" in long["problems"][0]
    # the time profile starts and ends at rest and respects the top speed
    s = p["samples"]
    assert s[0]["v"] == 0 and s[-1]["v"] == 0 and max(x["v"] for x in s) <= 3.0 + 1e-9


def test_safety_rules():
    air = Airspace((0, 0), radius_m=50, ceiling_m=20)
    sup = Supervisor(air)
    e = Estimator(Frame(0, 0, 0))
    e.alt = 10
    ok = {"bat": 80, "temph": 60}
    assert sup.check(e, ok, 0.1, 0, "mission")[0] is None
    assert sup.check(e, dict(ok, bat=20), 0.1, 0, "mission")[0] == "rtl"
    assert sup.check(e, dict(ok, bat=10), 0.1, 0, "mission")[0] == "land"
    assert sup.check(e, ok, 2.0, 0, "mission")[0] == "hover"
    e.x = 55
    assert sup.check(e, ok, 0.1, 0, "mission")[0] == "rtl"
    e.x = 70
    assert sup.check(e, ok, 0.1, 0, "mission")[0] == "land"
    e.x, e.alt = 0, 25
    assert sup.check(e, ok, 0.1, 0, "mission")[0] == "rtl"
    e.alt = 10
    assert sup.check(e, ok, 0.1, 0, "manual", manual_age=0.8)[0] == "zero_sticks"
    assert sup.check(e, dict(ok, temph=92), 0.1, 0, "hover")[0] == "land"


def test_link_against_the_simulator():
    sim = TelloSim(state_port=_port())
    link = TelloLink("127.0.0.1", sim.port, sim.state_port, bind_ip="127.0.0.1")
    try:
        assert link.enter_sdk() == "20"
        assert link.send("battery?") == "100"
        t = time.time()
        while link.state_age() > 0.5 and time.time() - t < 3:
            time.sleep(0.05)
        assert link.state_age() < 0.5 and link.state["bat"] == 100
        assert link.send("takeoff", timeout_s=10) == "ok"
        assert sim.truth()["z"] > 0.8
        assert link.send("up 100", timeout_s=10) == "ok"
        assert abs(sim.truth()["z"] - 1.9) < 0.1
        assert link.send("land", timeout_s=15) == "ok"
        assert not sim.truth()["flying"]
    finally:
        link.close()
        sim.close()


def test_api_needs_the_token_and_flies_in_wind():
    d = tempfile.mkdtemp()
    svc = DroneService(d, SITE)
    srv = make_server(svc, 0, "t" * 24)
    import threading
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    port = srv.server_address[1]

    def call(path, body=None, token="t" * 24):
        req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path), data=None if body is None else json.dumps(body).encode(),
                                     headers={"X-Drone-Token": token, "Content-Type": "application/json"}, method="GET" if body is None else "POST")
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return r.status, json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            return e.code, json.loads(e.read().decode())
    try:
        assert call("/status", token="wrong")[0] == 401
        assert call("/config", {"launch_x": 0, "launch_y": -125, "radius_m": 200, "speed_ms": 3})[0] == 200
        code, st = call("/connect", {"kind": "sim", "sim_opts": {"wind_ms": [1.0, 0.5], "gust_ms": 0.3}})   # sim_opts: the key the service reads
        assert code == 200 and st["mode"] == "connected"
        assert call("/mission/start", {})[0] == 409            # not airborne, no plan
        code, p = call("/plan", {"kind": "figure8", "alt": 10, "radius_m": 10})
        assert code == 200 and p["ok"]
        assert call("/takeoff", {"who": "test"})[0] == 200
        t = time.time()
        while call("/status")[1]["mode"] != "hover" and time.time() - t < 15:
            time.sleep(0.2)
        r = call("/mission/start", {"who": "test"}); assert r[0] == 200, (r, call("/status")[1]["events"][-6:])
        errs, est_err = [], []
        while call("/status")[1]["mode"] == "mission" and time.time() - t < p["summary"]["duration_s"] * 3 + 30:
            s = call("/status")[1]
            if s["mission"]["cross_track"] is not None:
                errs.append(s["mission"]["cross_track"])
            tr = s.get("sim_truth")
            if tr:   # the estimate against where the simulated drone really is (site frame)
                est_err.append(((tr["x"] - s["position"]["x"]) ** 2 + (tr["y"] - s["position"]["y"]) ** 2) ** 0.5)
            time.sleep(0.3)
        s = call("/status")[1]
        assert s["mission"]["done"], s["events"][-5:]
        errs.sort()
        assert errs and errs[int(len(errs) * 0.95) - 1] < 6, errs[-5:]
        est_err.sort()
        assert est_err and est_err[int(len(est_err) * 0.95) - 1] < 6, ("estimate drifts in wind", est_err[-5:])
        assert call("/rtl", {"who": "test"})[0] == 200
        while call("/status")[1]["mode"] not in ("connected",) and time.time() - t < 400:
            time.sleep(0.3)
        s = call("/status")[1]
        assert s["mode"] == "connected" and s["saved"] and os.path.exists(s["saved"][-1])
        with open(s["saved"][-1]) as f:
            head = f.readline().strip().split(",")
        assert head[:4] == ["time", "lat", "lon", "alt"]
    finally:
        srv.shutdown()
        svc.close()


def _port():
    import socket
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def test_wind_reaches_the_simulator():
    """The console sends the wind as sim_opts; the service must pass it to the simulator (it did not before 1.8.0)."""
    d = tempfile.mkdtemp()
    svc = DroneService(d, SITE)
    srv = make_server(svc, 0, "w" * 24)
    import threading
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        req = urllib.request.Request("http://127.0.0.1:%d/connect" % srv.server_address[1],
                                     data=json.dumps({"kind": "sim", "sim_opts": {"wind_ms": [2.0, -1.0], "gust_ms": 0.4}}).encode(),
                                     headers={"X-Drone-Token": "w" * 24, "Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(req, timeout=20) as r:
            assert r.status == 200
        assert tuple(svc.sim.wind) == (2.0, -1.0) and svc.sim.gust == 0.4
    finally:
        srv.shutdown()
        svc.close()


def test_fleet_two_drones_pair_plans_separation_and_shared_state_port():
    """Two drones: a pair plan is checked for separation before take-off (a pair flown at the same height on the same
    path is refused), the monitor pauses two drones that come too close, and one state port serves two drones."""
    import socket
    from drone.fleet import Fleet
    from drone.link import StatePort
    d = tempfile.mkdtemp()
    fl = Fleet(d, SITE)
    try:
        fl.get("d1").configure(launch_x=0, launch_y=-125, radius_m=330, speed_ms=3)
        fl.add("d2")
        assert fl.get("d2").cfg["launch_x"] == 15.0 and fl.get("d2").cfg["radius_m"] == 330
        p = fl.pair_plan("pair_orbit", alt=12, alt_step_m=8)
        assert p["ok"], p["problems"]
        assert p["separation"]["min_3d_m"] >= 8
        bad = fl.pair_plan("pair_trail", alt=12, alt_step_m=0, delay_s=0)
        assert not bad["ok"] and "come within" in " ".join(bad["problems"])
        good = fl.pair_plan("pair_trail", alt=12, alt_step_m=8, delay_s=15)
        assert good["ok"], good["problems"]
        cr = fl.pair_plan("pair_crossing", alt=15, alt_step_m=8)
        assert cr["drones"] == ["d1", "d2"]
        op = fl.pair_plan("pair_opposed", alt=12, alt_step_m=8)
        assert op["ok"], op["problems"]
        # both drones on one pad: refused, whatever the height step
        fl.get("d2").configure(launch_x=0, launch_y=-125)
        same = fl.pair_plan("pair_orbit", alt=12, alt_step_m=10)
        assert not same["ok"] and "launch points" in " ".join(same["problems"])
        fl.get("d2").configure(launch_x=15, launch_y=-125)
        # separation monitor: two flying drones 3 m apart at the same height both hold
        for k, (x, y) in (("d1", (0.0, -125.0)), ("d2", (3.0, -125.0))):
            s = fl.get(k)
            s.mode = "mission"
            s.est.x, s.est.y, s.est.alt, s.est.sigma = x, y, 12.0, 0.5
            s.hover = (lambda kk: (lambda reason="": setattr(fl.get(kk), "mode", "hover")))(k)
        out = fl.check_separation()
        assert out and out[0][0] == "pause"
        assert fl.get("d1").mode == "hover" and fl.get("d2").mode == "hover"
        assert fl.closest["d"] < 8
        # 6 m apart in height: no conflict
        fl.get("d1").mode = fl.get("d2").mode = "mission"
        fl.get("d2").est.alt = 18.0
        assert fl.check_separation() == []
        for k in ("d1", "d2"):
            fl.get(k).mode = "connected"
    finally:
        fl.close()
    # one UDP state port, two drones at two IPs: packets go to the right one
    port = _port()
    got = {"a": [], "b": []}
    sp = StatePort.get("127.0.0.1", port)
    sp.subscribe("127.0.0.1", lambda t: got["a"].append(t))
    sp.subscribe("127.0.0.2", lambda t: got["b"].append(t))
    tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    tx.sendto(b"bat:80;h:0;", ("127.0.0.1", port))
    time.sleep(0.5)
    assert got["a"] == ["bat:80;h:0;"] and got["b"] == []
    sp.unsubscribe("127.0.0.1")
    sp.unsubscribe("127.0.0.2")


def test_two_simulated_drones_fly_a_pair_mission_through_the_api():
    """End to end through the HTTP API: add d2, connect both simulators, plan pair_orbit, take off both, start both,
    both log a flight; no separation pause on a good pair plan."""
    from drone.fleet import Fleet
    d = tempfile.mkdtemp()
    fl = Fleet(d, SITE)
    srv = make_server(fl, 0, "f" * 24)
    import threading
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    port = srv.server_address[1]

    def call(path, body=None):
        req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path), data=None if body is None else json.dumps(body).encode(),
                                     headers={"X-Drone-Token": "f" * 24, "Content-Type": "application/json"}, method="GET" if body is None else "POST")
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return r.status, json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            return e.code, json.loads(e.read().decode())
    try:
        assert call("/config", {"launch_x": 0, "launch_y": -125, "radius_m": 330, "speed_ms": 3})[0] == 200
        assert call("/fleet/add", {"id": "d2"})[0] == 200
        for k in ("d1", "d2"):
            code, st = call("/connect", {"drone": k, "kind": "sim"})
            assert code == 200 and st["drone"] == k and st["mode"] == "connected", st
        code, p = call("/fleet/pair_plan", {"kind": "pair_orbit", "alt": 10, "alt_step_m": 8, "radius_m": 20, "points": 12})
        assert code == 200 and p["ok"], p
        assert call("/fleet/takeoff_all", {"who": "test"})[0] == 200
        t = time.time()
        while time.time() - t < 20:
            f = call("/fleet")[1]
            if all(v["mode"] == "hover" for v in f["drones"].values()):
                break
            time.sleep(0.3)
        assert call("/fleet/start_all", {"who": "test"})[0] == 200
        time.sleep(8)
        f = call("/fleet")[1]
        assert f["flying"] == 2 and all(v["mode"] == "mission" for v in f["drones"].values()), f["events"][-5:]
        assert f["pairs"] and f["pairs"][0]["v_m"] > 3
        assert not any("pause" in e["text"] for e in f["events"])
        assert call("/status?drone=d2")[1]["drone"] == "d2"
        assert call("/fleet/land_all", {"who": "test"})[0] == 200
        while time.time() - t < 120 and call("/fleet")[1]["flying"]:
            time.sleep(0.3)
        saved = [call("/status?drone=%s" % k)[1]["saved"] for k in ("d1", "d2")]
        assert all(saved) and saved[1][-1].endswith("_d2.csv")
    finally:
        srv.shutdown()
        fl.close()
