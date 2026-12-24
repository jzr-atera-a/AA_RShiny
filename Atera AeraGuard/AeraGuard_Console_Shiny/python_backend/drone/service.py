"""The drone service: one drone, one control loop, one local HTTP API for the console.

Modes: disconnected -> connected (on the ground) -> taking_off -> hover -> mission / manual / rtl -> landing ->
connected; emergency (motors off) from anywhere. The control loop runs at 20 Hz: reads the drone's state, updates
the position estimate, asks the safety supervisor, then sends one rc command (mission: the path follower; manual:
the operator's sticks with a 0.5 s watchdog; hover and rtl: hold or fly home). Every tick is logged (site x/y,
lat/lon, height, heading, speed, battery, mode, cross-track); a finished flight is saved as CSV in the console's
ground-truth format (time ISO UTC, lat, lon, alt) plus the extra columns, and as JSON with the plan and events.

The API listens on 127.0.0.1 only and every request carries X-Drone-Token (a random token the console makes at start).
"""
import csv
import hmac
import json
import logging
import os
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from . import VERSION, sdk
from .control import PathFollower, go_to
from .frames import Estimator, Frame, to_geo
from .link import LinkError, TelloLink
from .planner import PATTERNS, Airspace, dist, pattern, plan
from .safety import Limits, Supervisor
from .sim import TelloSim

log = logging.getLogger("drone.service")


def iso(t):
    return datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.") + "%03dZ" % int((t % 1) * 1000)


class DroneService(object):
    def __init__(self, data_dir, site=None, drone_id="d1"):
        self.drone_id = drone_id
        self.data_dir = data_dir
        os.makedirs(os.path.join(data_dir, "flights"), exist_ok=True)
        self.site = site or {}
        self.origin = self.site.get("origin", {"lat": 50.79972568363214, "lon": -1.831941627669585})
        self.cfg = {"launch_x": 0.0, "launch_y": -120.0, "launch_heading_deg": 0.0, "radius_m": 120.0, "ceiling_m": 30.0,
                    "floor_m": 2.0, "geofence": None, "no_fly": [], "margin_m": 4.0, "rc_full_ms": 2.0, "speed_ms": 3.0,
                    "rtl_alt_m": 15.0, "rtl_pct": 25, "land_pct": 12, "reserve_pct": 30, "yaw_mode": "travel", "pads": {},
                    "trust_state_velocity": 0.7}
        self.mode = "disconnected"
        self.kind = None
        self.link = None
        self.sim = None
        self.est = None
        self.follower = None
        self.plan = None
        self.sup = None
        self.events = []
        self.rows = []
        self.flight_id = None
        self.flight_start = None
        self.manual = (0, 0, 0, 0)
        self.manual_t = 0.0
        self.cmd_vel = (0.0, 0.0)
        self.last_rc = (0, 0, 0, 0)
        self.rtl_target = None
        self.hold_point = None
        self.saved = []
        self._lock = threading.RLock()
        self._stop = threading.Event()
        self._busy = None
        self._apply_cfg()
        threading.Thread(target=self._loop, daemon=True, name="drone-loop-" + drone_id).start()

    # ---- set-up ----------------------------------------------------------------------------------

    def _apply_cfg(self):
        c = self.cfg
        self.frame = Frame(c["launch_x"], c["launch_y"], c["launch_heading_deg"])
        self.air = Airspace((c["launch_x"], c["launch_y"]), c["geofence"], c["radius_m"], c["ceiling_m"], c["floor_m"], c["no_fly"],
                            c["margin_m"])
        self.sup = Supervisor(self.air, Limits(rtl_pct=c["rtl_pct"], land_pct=c["land_pct"]))
        if self.est is None or self.mode in ("disconnected", "connected"):
            self.est = Estimator(self.frame, c["trust_state_velocity"])

    def configure(self, **kw):
        with self._lock:
            if self.mode not in ("disconnected", "connected") and any(k in kw for k in ("launch_x", "launch_y", "launch_heading_deg")):
                raise ValueError("Change the launch point on the ground only")
            for k, v in kw.items():
                if k in self.cfg:
                    self.cfg[k] = v
            if "site" in kw and kw["site"]:
                self.site = kw["site"]
                self.origin = self.site.get("origin", self.origin)
            self._apply_cfg()
        self.event("Settings changed: %s" % ", ".join(sorted(k for k in kw if k != "site")))
        return self.cfg

    def event(self, text, level="info"):
        e = {"time": iso(time.time()), "level": level, "text": text}
        self.events.append(e)
        self.events = self.events[-500:]
        getattr(log, "warning" if level != "info" else "info")("[%s] %s", self.drone_id, text)

    def connect(self, kind="sim", ip=None, cmd_port=None, state_port=None, sim_opts=None):
        with self._lock:
            self.disconnect()
            if kind == "sim":
                sp = int(state_port or 0) or _free_udp_port()
                o = dict(sim_opts or {})
                self.sim = TelloSim(state_port=sp, rc_full_ms=self.cfg["rc_full_ms"], wind_ms=tuple(o.get("wind_ms", (0.0, 0.0))),
                                    gust_ms=float(o.get("gust_ms", 0.0)), battery=float(o.get("battery", 100)))
                self.link = TelloLink("127.0.0.1", self.sim.port, sp, bind_ip="127.0.0.1")
            else:
                self.link = TelloLink(ip or sdk.DEFAULT_IP, int(cmd_port or sdk.CMD_PORT), int(state_port or sdk.STATE_PORT))
            self.kind = kind
        try:
            ver = self.link.enter_sdk()
        except LinkError as e:
            self.disconnect()
            raise LinkError("The drone did not answer 'command': %s. Is this computer on the drone's Wi-Fi (TELLO-xxxxxx), "
                            "or on the same network as a Tello EDU in station mode?" % e)
        t0 = time.time()
        while self.link.state_age() > 1.0 and time.time() - t0 < 3:
            time.sleep(0.05)
        with self._lock:
            self.mode = "connected"
            self.est = Estimator(self.frame, self.cfg["trust_state_velocity"])
        self.event("Connected to %s (SDK %s)%s" % ("the simulator" if kind == "sim" else (ip or sdk.DEFAULT_IP), ver,
                                                   "" if self.link.state_age() < 1.5 else "; no state yet on UDP 8890: check the firewall"))
        return self.status()

    def disconnect(self):
        with self._lock:
            if self.mode in ("hover", "mission", "manual", "rtl", "taking_off"):
                raise RuntimeError("Land before disconnecting")
            if self.link:
                self.link.close()
            if self.sim:
                self.sim.close()
            self.link = self.sim = None
            self.mode = "disconnected"

    # ---- preflight and flight commands ------------------------------------------------------------

    def preflight(self):
        """Checks before takeoff; returns {ok, checks: [{item, ok, detail}]}."""
        st = self.link.state if self.link else {}
        bat = st.get("bat")
        checks = [
            ("Link", self.link is not None and self.mode != "disconnected", "connected" if self.link else "not connected"),
            ("State on UDP 8890", self.link is not None and self.link.state_age() < 1.5,
             "%.1f s old" % self.link.state_age() if self.link else "-"),
            ("Battery at least 50 %", bat is not None and bat >= 50, "%s %%" % bat),
            ("Temperature under 80 C", st.get("temph", 0) < 80, "%s C" % st.get("temph", "-")),
            ("On the ground", self.mode == "connected", self.mode),
            ("Launch point inside the geofence", self.air.inside_fence((self.cfg["launch_x"], self.cfg["launch_y"])),
             "%.0f E, %.0f N" % (self.cfg["launch_x"], self.cfg["launch_y"])),
            ("Flight plan checked", self.plan is not None and self.plan.get("ok"), "loaded" if self.plan else "none (manual only)"),
        ]
        out = [{"item": a, "ok": bool(b), "detail": c} for a, b, c in checks]
        must = [c for c in out if c["item"] != "Flight plan checked"]
        return {"ok": all(c["ok"] for c in must), "checks": out}

    def _cmd(self, text, timeout=None):
        if not self.link:
            raise RuntimeError("Not connected")
        return self.link.send(text, timeout_s=timeout, retries=0)

    def takeoff(self, who=""):
        pf = self.preflight()
        if not pf["ok"]:
            raise RuntimeError("Preflight not passed: " + "; ".join(c["item"] for c in pf["checks"] if not c["ok"] and c["item"] != "Flight plan checked"))
        with self._lock:
            self.est.reset()
            self.mode = "taking_off"
            self.flight_id = time.strftime("flight_%Y%m%d_%H%M%S") + ("" if self.drone_id == "d1" else "_" + self.drone_id)
            self.flight_start = time.time()
            self.rows = []
            self.sup.off_path_since = None
        self.event("Takeoff%s" % (" by " + who if who else ""))

        def run():
            try:
                self._cmd("takeoff", timeout=20)
                with self._lock:
                    if self.mode == "taking_off":
                        self.mode = "hover"
                self.event("Airborne, holding")
            except Exception as e:
                self.event("Takeoff failed: %s" % e, "error")
                with self._lock:
                    self.mode = "connected"
        threading.Thread(target=run, daemon=True).start()
        return self.status()

    def land(self, reason="operator"):
        with self._lock:
            if self.mode in ("landing", "connected", "disconnected", "emergency"):
                return self.status()
            self.mode = "landing"
            self.follower = None
        self.event("Landing (%s)" % reason)

        def run():
            try:
                self.link.send_rc(0, 0, 0, 0)
                # the Tello descends at about 0.5 m/s: allow for the height it lands from
                alt = self.est.alt if self.est else 2.0
                self._cmd("land", timeout=max(25.0, 10.0 + alt / 0.4))
            except Exception as e:
                self.event("Land command: %s" % e, "warn")
            with self._lock:
                self.mode = "connected"
            self._save_flight()
        threading.Thread(target=run, daemon=True).start()
        return self.status()

    def emergency(self, who=""):
        """Motors off at once: the drone falls. Only for a real emergency (a person in the way, fly-away)."""
        if self.link:
            for _ in range(3):
                try:
                    self.link._raw("emergency")
                except OSError:
                    pass
        with self._lock:
            self.mode = "emergency"
            self.follower = None
        self.event("EMERGENCY STOP%s: motors off" % (" by " + who if who else ""), "error")
        self._save_flight()
        return self.status()

    def reset_after_emergency(self):
        with self._lock:
            if self.mode == "emergency":
                self.mode = "connected"
        return self.status()

    def hover(self, reason="operator"):
        with self._lock:
            if self.mode in ("mission", "manual", "rtl"):
                self.mode = "hover"
        self.event("Holding (%s)" % reason)
        return self.status()

    def rtl(self, reason="operator"):
        with self._lock:
            if self.mode not in ("hover", "mission", "manual"):
                return self.status()
            self.mode = "rtl"
            self.rtl_target = (self.cfg["launch_x"], self.cfg["launch_y"])
            self.follower = None
        self.event("Return to the launch point (%s)" % reason)
        return self.status()

    def set_manual(self, lr, fb, ud, yaw):
        with self._lock:
            if self.mode in ("hover", "manual"):
                self.mode = "manual"
            if self.mode != "manual":
                return False
            self.manual = tuple(sdk.clamp_rc(v) for v in (lr, fb, ud, yaw))
            self.manual_t = time.time()
            return True

    def jog(self, direction, cm):
        """A Tello move command (up/down/left/right/forward/back 20-500 cm, cw/ccw degrees) while holding."""
        with self._lock:
            if self.mode not in ("hover", "manual"):
                raise RuntimeError("Hold first (mode is %s)" % self.mode)
            self.mode = "hover"
            self._busy = direction
        try:
            cmd = sdk.turn(cm if direction == "cw" else -cm) if direction in ("cw", "ccw") else sdk.move(direction, cm)
            self._cmd(cmd, timeout=15)
            self.event("Moved: %s" % cmd)
        finally:
            self._busy = None
        return self.status()

    # ---- planning and missions ---------------------------------------------------------------------

    def make_plan(self, kind="orbit", alt=15.0, speed_ms=None, hover_s=None, **kw):
        launch = (self.cfg["launch_x"], self.cfg["launch_y"])
        wps = pattern(kind, self.site, launch, float(alt), **kw)
        top = 0.9 * float(self.cfg["rc_full_ms"])
        want = float(speed_ms or self.cfg["speed_ms"])
        speed_ms = min(want, top)
        bat = (self.link.state.get("bat") if self.link and self.link.state else None) or 100
        p = plan(wps, self.air, speed_ms=float(speed_ms or self.cfg["speed_ms"]), hover_s=hover_s or {}, battery_pct=float(bat),
                 reserve_pct=float(self.cfg["reserve_pct"]))
        p["pattern"] = kind
        if want > top:
            p["warnings"].append("Speed limited to %.1f m/s: at full stick this drone flies about %.1f m/s (rc_full_ms)" % (top, top / 0.9))
        p["geo"] = [list(to_geo(self.origin, s["x"], s["y"])) for s in p.get("samples", [])]
        with self._lock:
            self.plan = p
        self.event("Plan: %s, %s" % (kind, "OK" if p["ok"] else "; ".join(p["problems"])))
        return p

    def start_mission(self, who=""):
        with self._lock:
            if self.mode not in ("hover", "manual"):
                raise RuntimeError("Take off first (mode is %s)" % self.mode)
            if not self.plan or not self.plan.get("ok"):
                raise RuntimeError("No checked plan: make one first")
            self.follower = PathFollower(self.plan["samples"], self.frame, rc_full_ms=self.cfg["rc_full_ms"], yaw_mode=self.cfg["yaw_mode"])
            self.mode = "mission"
        self.event("Mission started: %s%s" % (self.plan.get("pattern"), (" by " + who) if who else ""))
        return self.status()

    def pause(self):
        return self.hover("pause")

    def resume(self):
        with self._lock:
            if self.mode == "hover" and self.follower is not None and not self.follower.done:
                self.mode = "mission"
        self.event("Mission resumed")
        return self.status()

    # ---- the loop ------------------------------------------------------------------------------------

    def _loop(self):
        period, last = 0.05, time.time()
        while not self._stop.is_set():
            t0 = time.time()
            dt, last = t0 - last, t0
            try:
                self._tick(t0, dt)
            except Exception:
                log.exception("drone loop")
            time.sleep(max(0.0, period - (time.time() - t0)))

    def _tick(self, now, dt):
        with self._lock:
            link, mode = self.link, self.mode
            if link is None:
                return
            st = link.state
            flying = mode in ("taking_off", "hover", "mission", "manual", "rtl", "landing")
            self.est.update(st, self.cmd_vel, now, flying=flying and (st.get("h", 0) or 0) > 10)
            if self.cfg["pads"] and st:
                self.est.pad_fix(st, {int(k): tuple(v) for k, v in self.cfg["pads"].items()})
            action, reason = self.sup.check(self.est, st, link.state_age(), now, mode,
                                            cross_track=self.follower.cross_track if self.follower else None,
                                            manual_age=(now - self.manual_t) if mode == "manual" else None)
            if action == "land":
                self.event(reason, "warn")
                threading.Thread(target=self.land, args=(reason,), daemon=True).start()
                return
            if action == "rtl" and mode != "rtl":
                self.event(reason, "warn")
                self.mode = "rtl"
                self.rtl_target = (self.cfg["launch_x"], self.cfg["launch_y"])
                self.follower = None
                mode = "rtl"
            if mode != "hover":
                self.hold_point = None
            if action == "warn" and (not self.events or self.events[-1]["text"] != reason):
                self.event(reason, "warn")
            rc, vel = (0, 0, 0, 0), (0.0, 0.0)
            if action == "hover":
                if not self.events or self.events[-1]["text"] != reason:
                    self.event(reason, "warn")
            elif mode == "hover" and self._busy is None:
                # hold position: a Tello's vision positioning only works low over textured ground, so outdoors the
                # controller holds the point where it stopped (and its height) against the wind
                if self.hold_point is None:
                    self.hold_point = (self.est.x, self.est.y, max(self.est.alt, 0.8))
                rc, vel, _ = go_to(self.frame, self.est, self.hold_point[:2], self.hold_point[2], speed=1.5, rc_full_ms=self.cfg["rc_full_ms"])
            elif mode == "mission" and self.follower:
                rc, vel = self.follower.step(self.est, dt, now)
                if self.follower.done:
                    self.mode = "hover"
                    self.event("Mission complete: holding at the last point")
            elif mode == "manual":
                rc = self.manual if now - self.manual_t <= self.sup.lim.manual_timeout_s else (0, 0, 0, 0)
                fwd, right = rc[1] / 100.0 * self.cfg["rc_full_ms"], rc[0] / 100.0 * self.cfg["rc_full_ms"]
                import math
                a = math.radians(self.est.heading)
                vel = (fwd * math.sin(a) + right * math.cos(a), fwd * math.cos(a) - right * math.sin(a))
            elif mode == "rtl":
                rc, vel, d = go_to(self.frame, self.est, self.rtl_target, max(self.cfg["rtl_alt_m"], 3.0), speed=2.0,
                                   rc_full_ms=self.cfg["rc_full_ms"])
                if d < 1.5:
                    self.event("Back over the launch point")
                    threading.Thread(target=self.land, args=("return to launch",), daemon=True).start()
            # what the estimator integrates is what was actually sent (rc saturates at 100), not what was wanted
            import math
            fwd, right = rc[1] / 100.0 * self.cfg["rc_full_ms"], rc[0] / 100.0 * self.cfg["rc_full_ms"]
            a = math.radians(self.est.heading)
            self.cmd_vel = (fwd * math.sin(a) + right * math.cos(a), fwd * math.cos(a) - right * math.sin(a))
            if mode in ("hover", "mission", "manual", "rtl") and self._busy is None:
                link.send_rc(*rc)
                self.last_rc = rc
            if flying or mode == "emergency":
                self._log_row(now, st, mode)

    def _log_row(self, now, st, mode):
        if self.rows and now - self.rows[-1]["_t"] < 0.2:
            return
        lat, lon = to_geo(self.origin, self.est.x, self.est.y)
        self.rows.append({"_t": now, "time": iso(now), "lat": round(lat, 7), "lon": round(lon, 7), "alt": round(self.est.alt, 2),
                          "x": round(self.est.x, 2), "y": round(self.est.y, 2), "heading": round(self.est.heading, 1),
                          "speed": round(self.est.speed, 2), "battery": st.get("bat"), "mode": mode,
                          "cross_track": round(self.follower.cross_track, 2) if self.follower else None,
                          "sigma_m": round(self.est.sigma, 2), "rc": "%d %d %d %d" % self.last_rc})
        if len(self.rows) > 100000:
            self.rows = self.rows[-100000:]

    def _save_flight(self):
        if not self.rows or not self.flight_id:
            return None
        base = os.path.join(self.data_dir, "flights", self.flight_id)
        cols = ["time", "lat", "lon", "alt", "x", "y", "heading", "speed", "battery", "mode", "cross_track", "sigma_m", "rc"]
        with open(base + ".csv", "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=cols, extrasaction="ignore")
            w.writeheader()
            for r in self.rows:
                w.writerow(r)
        with open(base + ".json", "w") as f:
            json.dump({"flight": self.flight_id, "drone": self.kind, "version": VERSION, "config": {k: v for k, v in self.cfg.items()},
                       "plan": {k: v for k, v in (self.plan or {}).items() if k != "geo"}, "events": self.events[-200:],
                       "rows": len(self.rows), "started": iso(self.flight_start or time.time())}, f)
        self.saved.append(base + ".csv")
        self.event("Flight saved: %s.csv (%d points)" % (self.flight_id, len(self.rows)))
        return base + ".csv"

    # ---- status ------------------------------------------------------------------------------------

    def status(self, since=0):
        with self._lock:
            st = dict(self.link.state) if self.link else {}
            lat, lon = to_geo(self.origin, self.est.x, self.est.y) if self.est else (None, None)
            f = self.follower
            return {
                "version": VERSION, "drone": self.drone_id, "mode": self.mode, "kind": self.kind,
                "ip": self.link.ip if self.link and self.kind != "sim" else None, "sdk": self.link.sdk_version if self.link else None,
                "state_age_s": round(self.link.state_age(), 2) if self.link else None, "state": st,
                "position": {"x": round(self.est.x, 2), "y": round(self.est.y, 2), "alt": round(self.est.alt, 2), "lat": lat, "lon": lon,
                             "heading": round(self.est.heading, 1), "speed": round(self.est.speed, 2), "sigma_m": round(self.est.sigma, 2),
                             "fixes": self.est.fixes} if self.est else None,
                "sim_truth": self.sim_truth(),
                "mission": {"progress": f.progress if f else None, "cross_track": round(f.cross_track, 2) if f else None,
                            "reached": [w for w in (f.reached_wp if f else []) if w is not None], "done": f.done if f else None,
                            "pattern": (self.plan or {}).get("pattern")},
                "rc": self.last_rc, "flight": self.flight_id, "points": len(self.rows), "saved": self.saved[-5:],
                "events": self.events[since:] if since else self.events[-30:], "event_count": len(self.events),
                "config": {k: v for k, v in self.cfg.items() if k not in ("no_fly",)}, "busy": self._busy,
            }

    def sim_truth(self):
        """The simulator's true position in the site frame (only in simulation), to show the estimate's drift."""
        if not self.sim:
            return None
        t = self.sim.truth()
        x, y = self.frame.to_site(t["x"], t["y"])
        return {"x": round(x, 2), "y": round(y, 2), "alt": round(t["z"], 2), "heading": round(self.frame.heading(t["yaw"]), 1)}

    def track(self, since_s=120):
        cut = time.time() - since_s
        return [{k: v for k, v in r.items() if k != "_t"} for r in self.rows if r["_t"] >= cut]

    def close(self):
        self._stop.set()
        try:
            self.disconnect()
        except RuntimeError:
            if self.link:
                self.link._raw("land")


def _free_udp_port():
    import socket
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


# ---------------------------------------------------------------- local HTTP API


def make_server(service, port, token):
    """service: a Fleet (several drones) or one DroneService. Every route takes an optional drone id (?drone=d2, or
    "drone" in the JSON body); without one it is d1, so the one-drone console keeps working unchanged."""
    from .fleet import Fleet
    fleet = service if isinstance(service, Fleet) else None

    def pick(drone_id):
        if fleet is None:
            return service
        return fleet.get(drone_id)

    class H(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass

        def _auth(self):
            if not hmac.compare_digest(self.headers.get("X-Drone-Token", ""), token):
                self._send(401, {"error": "missing or wrong X-Drone-Token"})
                return False
            return True

        def _send(self, code, obj):
            b = json.dumps(obj, default=str).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)

        def do_GET(self):
            if not self._auth():
                return
            path, _, q = self.path.partition("?")
            args = dict(p.split("=", 1) for p in q.split("&") if "=" in p)
            if path == "/fleet":
                if fleet is None:
                    return self._send(404, {"error": "one-drone service"})
                return self._send(200, fleet.status())
            try:
                service = pick(args.get("drone"))
            except KeyError as e:
                return self._send(404, {"error": str(e)})
            if path == "/status":
                return self._send(200, service.status(int(args.get("since", 0))))
            if path == "/track":
                return self._send(200, {"rows": service.track(float(args.get("seconds", 120)))})
            if path == "/plan":
                return self._send(200, service.plan or {})
            if path == "/patterns":
                return self._send(200, PATTERNS)
            if path == "/config":
                return self._send(200, dict(service.cfg))
            return self._send(404, {"error": "not found"})

        def do_POST(self):
            if not self._auth():
                return
            n = int(self.headers.get("Content-Length", 0) or 0)
            try:
                body = json.loads(self.rfile.read(n).decode() or "{}") if n else {}
            except ValueError:
                return self._send(400, {"error": "bad JSON"})
            if not isinstance(body, dict):
                body = {}
            who = body.pop("who", "")
            if self.path.startswith("/fleet/"):
                if fleet is None:
                    return self._send(404, {"error": "one-drone service"})
                froutes = {
                    "/fleet/add": lambda: (fleet.add(body.get("id")), fleet.status())[1],
                    "/fleet/remove": lambda: (fleet.remove(body.get("id")), fleet.status())[1],
                    "/fleet/config": lambda: fleet.configure(**body),
                    "/fleet/pair_plan": lambda: fleet.pair_plan(**body),
                    "/fleet/takeoff_all": lambda: fleet.takeoff_all(who),
                    "/fleet/start_all": lambda: fleet.start_all(who, body.get("delay_s")),
                    "/fleet/resume_all": fleet.resume_all,
                    "/fleet/land_all": lambda: fleet.land_all(who),
                    "/fleet/emergency_all": lambda: fleet.emergency_all(who),
                }
                fn = froutes.get(self.path)
                if fn is None:
                    return self._send(404, {"error": "not found"})
                try:
                    return self._send(200, fn())
                except (RuntimeError, ValueError, KeyError) as e:
                    return self._send(409, {"error": str(e)})
            try:
                service = pick(body.pop("drone", None))
            except KeyError as e:
                return self._send(404, {"error": str(e)})
            routes = {
                "/connect": lambda: service.connect(body.get("kind", "sim"), body.get("ip"), body.get("cmd_port"), body.get("state_port"),
                                                    body.get("sim_opts", body.get("sim"))),
                "/disconnect": lambda: (service.disconnect(), service.status())[1],
                "/config": lambda: service.configure(**body),
                "/preflight": service.preflight,
                "/takeoff": lambda: service.takeoff(who),
                "/land": lambda: service.land(who or "operator"),
                "/emergency": lambda: service.emergency(who),
                "/reset": service.reset_after_emergency,
                "/hover": lambda: service.hover(who or "operator"),
                "/rtl": lambda: service.rtl(who or "operator"),
                "/manual": lambda: {"ok": service.set_manual(*[body.get(k, 0) for k in ("lr", "fb", "ud", "yaw")])},
                "/jog": lambda: service.jog(body.get("direction"), float(body.get("cm", 50))),
                "/plan": lambda: service.make_plan(**body),
                "/mission/start": lambda: service.start_mission(who),
                "/mission/pause": service.pause,
                "/mission/resume": service.resume,
                "/fix": lambda: (service.est.fix(float(body["x"]), float(body["y"])), service.event("Position fix at %.0f E %.0f N" % (float(body["x"]), float(body["y"]))), service.status())[2],
            }
            fn = routes.get(self.path)
            if fn is None:
                return self._send(404, {"error": "not found"})
            try:
                return self._send(200, fn())
            except (LinkError, RuntimeError, ValueError, KeyError) as e:
                return self._send(409, {"error": str(e)})

    srv = ThreadingHTTPServer(("127.0.0.1", int(port)), H)
    srv.daemon_threads = True
    return srv
