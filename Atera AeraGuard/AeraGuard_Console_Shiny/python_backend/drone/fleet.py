"""Two (or more) test drones at once: the self-verification flights need two drones tracked at the same time.

Each drone is its own DroneService (own link, estimator, plan, safety supervisor, flight log), with its own launch
point. The fleet adds what only matters with several drones:

- Separation. A 10 Hz monitor compares every pair of flying drones. Closer than sep_warn_m horizontally (and within
  vsep_m in height) gives a warning; closer than sep_min_m pauses both (hover, missions can resume). Each drone's
  position estimate has an uncertainty (sigma), so the distance used is the estimate minus both sigmas.
- Two-drone patterns (pair_plan): two plans made to be flown together, at different heights, and checked BEFORE take
  off: the two timed paths are compared sample by sample (with the start delay) and the closest approach is reported.
  A pair whose closest approach is under sep_min_m is refused.
- Start together (start_all) with an optional delay for the second drone; land all; emergency all.

Real drones: two Tello EDU / RoboMaster TT in station mode on the site router, each at its own fixed IP (DHCP
reservation). Both push state to this computer's UDP 8890; link.StatePort routes each packet by its sender.
"""
import logging
import math
import threading
import time

from .service import DroneService, iso

log = logging.getLogger("drone.fleet")

PAIR_PATTERNS = {
    "pair_crossing": "Two drones cross the wall at the same time into two different yards (a coordinated drop)",
    "pair_orbit": "Two drones circle over the wall together, inner and outer ring, at different heights (two tracks at once)",
    "pair_trail": "The same path (figure of eight by default) flown twice, the second drone some seconds behind (two close tracks)",
    "pair_opposed": "Two drones fly the same ring over the wall in opposite directions, passing each other at different heights",
}


class Fleet(object):
    def __init__(self, data_dir, site=None, max_drones=4):
        self.data_dir = data_dir
        self.site = site or {}
        self.max_drones = int(max_drones)
        self.drones = {}
        self.cfg = {"sep_min_m": 8.0, "sep_warn_m": 15.0, "vsep_m": 4.0, "monitor_hz": 10.0}
        self.events = []
        self.pair = None             # the last pair plan
        self.closest = None          # closest approach seen in flight: {d, time, drones}
        self._lock = threading.RLock()
        self._stop = threading.Event()
        self._paused_by_sep = set()
        self.add("d1")
        threading.Thread(target=self._monitor, daemon=True, name="fleet-sep").start()

    # ---- drones ------------------------------------------------------------------------------

    def add(self, drone_id=None):
        with self._lock:
            if drone_id is None:
                k = 1
                while "d%d" % k in self.drones:
                    k += 1
                drone_id = "d%d" % k
            drone_id = str(drone_id)
            if drone_id in self.drones:
                return self.drones[drone_id]
            if len(self.drones) >= self.max_drones:
                raise ValueError("At most %d drones" % self.max_drones)
            svc = DroneService(self.data_dir, self.site, drone_id=drone_id)
            if self.drones:
                # a new drone starts 15 m east of the last one's launch point: clear of the separation rule on the ground
                last = list(self.drones.values())[-1].cfg
                svc.configure(**{k: last[k] for k in ("radius_m", "ceiling_m", "floor_m", "geofence", "no_fly", "margin_m", "rc_full_ms",
                                                      "speed_ms", "rtl_pct", "land_pct", "reserve_pct")})
                svc.configure(launch_x=last["launch_x"] + 15.0, launch_y=last["launch_y"], launch_heading_deg=last["launch_heading_deg"])
            self.drones[drone_id] = svc
            self.event("Drone %s added" % drone_id)
            return svc

    def remove(self, drone_id):
        with self._lock:
            svc = self.drones.get(drone_id)
            if svc is None:
                return
            if drone_id == "d1":
                raise ValueError("d1 stays")
            if svc.mode not in ("disconnected", "connected"):
                raise RuntimeError("Land %s before removing it" % drone_id)
            svc.close()
            del self.drones[drone_id]
            self.event("Drone %s removed" % drone_id)

    def get(self, drone_id=None):
        drone_id = str(drone_id or "d1")
        svc = self.drones.get(drone_id)
        if svc is None:
            raise KeyError("No drone %s (have %s)" % (drone_id, ", ".join(self.drones)))
        return svc

    def configure(self, **kw):
        for k, v in kw.items():
            if k in self.cfg:
                self.cfg[k] = float(v)
        self.event("Separation: pause under %.0f m, warn under %.0f m, unless %.0f m apart in height"
                   % (self.cfg["sep_min_m"], self.cfg["sep_warn_m"], self.cfg["vsep_m"]))
        return dict(self.cfg)

    def event(self, text, level="info"):
        self.events.append({"time": iso(time.time()), "level": level, "text": text})
        self.events = self.events[-300:]
        getattr(log, "warning" if level != "info" else "info")(text)

    # ---- separation ----------------------------------------------------------------------------

    @staticmethod
    def flying(svc):
        return svc.mode in ("taking_off", "hover", "mission", "manual", "rtl", "landing")

    def separation(self, a, b):
        """(horizontal gap after both sigmas, vertical gap) between two drones' estimates."""
        ea, eb = a.est, b.est
        d = math.hypot(ea.x - eb.x, ea.y - eb.y) - (ea.sigma + eb.sigma)
        return max(0.0, d), abs(ea.alt - eb.alt)

    def check_separation(self, now=None):
        """One pass of the monitor (public for tests). Returns the list of conflicts."""
        now = time.time() if now is None else now
        with self._lock:
            ids = [k for k, s in self.drones.items() if self.flying(s)]
            out = []
            for i in range(len(ids)):
                for j in range(i + 1, len(ids)):
                    a, b = self.drones[ids[i]], self.drones[ids[j]]
                    d, dv = self.separation(a, b)
                    if self.closest is None or d < self.closest["d"]:
                        self.closest = {"d": round(d, 1), "dv": round(dv, 1), "time": iso(now), "drones": [ids[i], ids[j]]}
                    if dv >= self.cfg["vsep_m"]:
                        continue
                    if d < self.cfg["sep_min_m"]:
                        out.append(("pause", ids[i], ids[j], d, dv))
                        for svc in (a, b):
                            if svc.mode in ("mission", "manual"):
                                svc.hover("separation %.0f m from %s" % (d, (b if svc is a else a).drone_id))
                                self._paused_by_sep.add(svc.drone_id)
                        key = "pause %s %s" % (ids[i], ids[j])
                        if not self.events or not self.events[-1]["text"].startswith(key):
                            self.event("%s: %.1f m apart (%.1f m in height). Both hold; resume when clear." % (key, d, dv), "warn")
                    elif d < self.cfg["sep_warn_m"]:
                        out.append(("warn", ids[i], ids[j], d, dv))
            return out

    def _monitor(self):
        while not self._stop.is_set():
            try:
                self.check_separation()
            except Exception:
                log.exception("separation monitor")
            self._stop.wait(1.0 / max(1.0, self.cfg["monitor_hz"]))

    # ---- two-drone plans -----------------------------------------------------------------------

    def pair_plan(self, kind="pair_orbit", alt=12.0, alt_step_m=8.0, delay_s=None, speed_ms=None, drones=("d1", "d2"), **kw):
        """Makes a plan on each of two drones for a two-drone pattern and checks the pair for separation."""
        if kind not in PAIR_PATTERNS:
            raise ValueError("Unknown pair pattern %s (have %s)" % (kind, ", ".join(PAIR_PATTERNS)))
        a, b = self.get(drones[0]), self.get(drones[1]) if drones[1] in self.drones else self.add(drones[1])
        alt_a, alt_b = float(alt), float(alt) + float(alt_step_m)
        delay = 0.0
        if kind == "pair_crossing":
            yards = list(self.site.get("yards") or []) + list(self.site.get("wings") or [])
            if len(yards) < 2:
                raise ValueError("pair_crossing needs two yards or wings in the site file")
            from .planner import centroid, ring
            ta, tb = centroid(ring(yards[0]["points"])), centroid(ring(yards[1]["points"]))
            pa = a.make_plan("crossing", alt=alt_a, speed_ms=speed_ms, target=ta, **kw)
            pb = b.make_plan("crossing", alt=alt_b, speed_ms=speed_ms, target=tb, **kw)
        elif kind == "pair_orbit":
            ctr = self._ring_centre(a, kw.pop("centre", None))
            r = float(kw.pop("radius_m", 30))
            gap = float(kw.pop("ring_gap_m", 15))
            n = int(kw.pop("points", 16))
            pa = a.make_plan("waypoints", alt=alt_a, speed_ms=speed_ms, waypoints=self._ring(ctr, r, alt_a, n, (a.cfg["launch_x"], a.cfg["launch_y"])), **kw)
            pb = b.make_plan("waypoints", alt=alt_b, speed_ms=speed_ms, waypoints=self._ring(ctr, r + gap, alt_b, n, (b.cfg["launch_x"], b.cfg["launch_y"])), **kw)
        elif kind == "pair_trail":
            base = kw.pop("pattern", "figure8")
            delay = float(delay_s if delay_s is not None else 12.0)
            pa = a.make_plan(base, alt=alt_a, speed_ms=speed_ms, **kw)
            # the same path as a: d2 flies a's waypoints from its own pad
            pb = b.make_plan("waypoints", alt=alt_b, speed_ms=speed_ms,
                             waypoints=[[w[0], w[1], w[2] + (alt_b - alt_a)] for w in pa["waypoints"][1:-1]])
        else:  # pair_opposed
            ctr = self._ring_centre(a, kw.pop("centre", None))
            r = float(kw.pop("radius_m", 30))
            n = int(kw.pop("points", 16))
            ring_a = self._ring(ctr, r, alt_a, n, (a.cfg["launch_x"], a.cfg["launch_y"]))
            pa = a.make_plan("waypoints", alt=alt_a, speed_ms=speed_ms, waypoints=ring_a, **kw)
            ring_b = [[w[0], w[1], alt_b] for w in reversed(self._ring(ctr, r, alt_b, n, (b.cfg["launch_x"], b.cfg["launch_y"])))]
            pb = b.make_plan("waypoints", alt=alt_b, speed_ms=speed_ms, waypoints=ring_b, **kw)
        for p_, name in ((pa, kind), (pb, kind)):
            p_["pattern"] = name
        if delay_s is not None:
            delay = float(delay_s)
        sep = self.pair_separation(pa, pb, delay)
        pads = self.pad_gap(a, b)
        ok = bool(pa.get("ok") and pb.get("ok") and sep["min_3d_m"] >= self.cfg["sep_min_m"] and pads >= self.cfg["sep_min_m"])
        problems = []
        if pads < self.cfg["sep_min_m"]:
            problems.append("The two launch points are %.1f m apart (minimum %.0f m): both drones would take off and land on top of each other. "
                            "Give %s its own launch point." % (pads, self.cfg["sep_min_m"], b.drone_id))
        if not pa.get("ok"):
            problems.append("%s: %s" % (a.drone_id, "; ".join(pa.get("problems", []))))
        if not pb.get("ok"):
            problems.append("%s: %s" % (b.drone_id, "; ".join(pb.get("problems", []))))
        if sep["min_3d_m"] < self.cfg["sep_min_m"]:
            problems.append("The two paths come within %.1f m of each other (minimum %.0f m) at %.0f s: raise alt_step_m or change the delay"
                            % (sep["min_3d_m"], self.cfg["sep_min_m"], sep["at_s"]))
        self.pair = {"kind": kind, "drones": [a.drone_id, b.drone_id], "alts": [alt_a, alt_b], "delay_s": delay, "ok": ok,
                     "problems": problems, "separation": sep, "description": PAIR_PATTERNS[kind],
                     "duration_s": max(pa.get("summary", {}).get("duration_s", 0) or 0, (pb.get("summary", {}).get("duration_s", 0) or 0) + delay)}
        self.event("Pair plan %s: %s" % (kind, "OK, closest %.0f m" % sep["min_3d_m"] if ok else "; ".join(problems)),
                   "info" if ok else "warn")
        return self.pair

    @staticmethod
    def pad_gap(a, b):
        return math.hypot(a.cfg["launch_x"] - b.cfg["launch_x"], a.cfg["launch_y"] - b.cfg["launch_y"])

    def _ring_centre(self, svc, centre=None):
        """Default ring centre: the point of the wall nearest the launch, so both drones circle across the wall."""
        if centre is not None:
            return (float(centre[0]), float(centre[1]))
        walls = self.site.get("walls") or []
        launch = (svc.cfg["launch_x"], svc.cfg["launch_y"])
        if not walls:
            return (launch[0], launch[1] + 40.0)
        pts = [tuple(map(float, p[:2])) for p in walls[0]["points"]]
        best, bd = pts[0], float("inf")
        for i in range(len(pts) - 1):
            (x1, y1), (x2, y2) = pts[i], pts[i + 1]
            dx, dy = x2 - x1, y2 - y1
            L = dx * dx + dy * dy
            u = 0.0 if L == 0 else max(0.0, min(1.0, ((launch[0] - x1) * dx + (launch[1] - y1) * dy) / L))
            q = (x1 + u * dx, y1 + u * dy)
            d = math.hypot(q[0] - launch[0], q[1] - launch[1])
            if d < bd:
                best, bd = q, d
        return best

    @staticmethod
    def _ring(ctr, r, alt, n=16, start=None):
        """A ring of n points (closed) starting at the point facing `start` (the drone's pad), so the transit is short."""
        a0 = math.atan2(start[0] - ctr[0], start[1] - ctr[1]) if start is not None else 0.0
        return [[ctr[0] + r * math.sin(a0 + 2 * math.pi * k / n), ctr[1] + r * math.cos(a0 + 2 * math.pi * k / n), alt] for k in range(n + 1)]

    @staticmethod
    def pair_separation(pa, pb, delay_s=0.0):
        """Closest approach of two timed plans: plan b starts delay_s after plan a. Both drones wait at their launch
        point (at the first sample) before their start and hover at their last sample after their end."""
        sa, sb = pa.get("samples") or [], pb.get("samples") or []
        if not sa or not sb:
            return {"min_3d_m": float("inf"), "min_h_m": float("inf"), "at_s": None}

        def at(samples, t):
            if t <= samples[0]["t"]:
                return samples[0]
            if t >= samples[-1]["t"]:
                return samples[-1]
            lo, hi = 0, len(samples) - 1
            while hi - lo > 1:
                mid = (lo + hi) // 2
                if samples[mid]["t"] <= t:
                    lo = mid
                else:
                    hi = mid
            s0, s1 = samples[lo], samples[hi]
            f = (t - s0["t"]) / max(1e-9, s1["t"] - s0["t"])
            return {k: s0[k] + f * (s1[k] - s0[k]) for k in ("x", "y", "alt")}

        end = max(sa[-1]["t"], sb[-1]["t"] + delay_s)
        best = (float("inf"), float("inf"), 0.0)
        t = 0.0
        while t <= end:
            p, q = at(sa, t), at(sb, t - delay_s)
            h = math.hypot(p["x"] - q["x"], p["y"] - q["y"])
            d3 = math.sqrt(h * h + (p["alt"] - q["alt"]) ** 2)
            if d3 < best[0]:
                best = (d3, h, t)
            t += 0.5
        return {"min_3d_m": round(best[0], 1), "min_h_m": round(best[1], 1), "at_s": round(best[2], 1)}

    def start_all(self, who="", delay_s=None):
        """Starts every drone that has a checked plan and is hovering; the second waits delay_s (the pair's delay)."""
        if self.pair and not self.pair["ok"]:
            raise RuntimeError("The pair plan did not pass: %s" % "; ".join(self.pair["problems"]))
        ids = self.pair["drones"] if self.pair else [k for k in self.drones]
        delay = float(delay_s if delay_s is not None else (self.pair or {}).get("delay_s", 0.0))
        for k in ids:
            s = self.get(k)
            if s.mode not in ("hover", "manual"):
                raise RuntimeError("%s is %s: take off both drones first" % (k, s.mode))
        self.get(ids[0]).start_mission(who)
        if len(ids) > 1:
            if delay > 0:
                t = threading.Timer(delay, lambda: self._start_later(ids[1], who))
                t.daemon = True
                t.start()
            else:
                self.get(ids[1]).start_mission(who)
        self._paused_by_sep.clear()
        self.event("Two-drone mission started%s" % (" (%s %.0f s later)" % (ids[1], delay) if len(ids) > 1 and delay else ""))
        return self.status()

    def _start_later(self, k, who):
        try:
            self.get(k).start_mission(who)
        except Exception as e:
            self.event("%s did not start: %s" % (k, e), "warn")

    def resume_all(self):
        for k in list(self._paused_by_sep) or list(self.drones):
            try:
                self.get(k).resume()
            except Exception:
                pass
        self._paused_by_sep.clear()
        return self.status()

    def takeoff_all(self, who=""):
        ids = [k for k, s in self.drones.items() if s.mode == "connected"]
        for i in range(len(ids)):
            for j in range(i + 1, len(ids)):
                g = self.pad_gap(self.drones[ids[i]], self.drones[ids[j]])
                if g < self.cfg["sep_min_m"]:
                    raise RuntimeError("%s and %s have launch points %.1f m apart (minimum %.0f m): set separate launch points first"
                                       % (ids[i], ids[j], g, self.cfg["sep_min_m"]))
        for s in self.drones.values():
            if s.mode == "connected":
                s.takeoff(who)
        return self.status()

    def land_all(self, who=""):
        for s in self.drones.values():
            if self.flying(s):
                s.land(who or "land all")
        return self.status()

    def emergency_all(self, who=""):
        for s in self.drones.values():
            if s.link is not None:
                s.emergency(who)
        self.event("EMERGENCY: motors off on every drone", "warn")
        return self.status()

    def status(self):
        with self._lock:
            ds = {k: {"mode": s.mode, "kind": s.kind, "position": (s.status() or {}).get("position"),
                      "battery": (s.link.state.get("bat") if s.link and s.link.state else None), "flight": s.flight_id,
                      "launch": [s.cfg["launch_x"], s.cfg["launch_y"]], "pattern": (s.plan or {}).get("pattern"),
                      "plan_ok": bool((s.plan or {}).get("ok")), "sim_truth": s.sim_truth()}
                  for k, s in self.drones.items()}
            pairs = []
            ids = list(self.drones)
            for i in range(len(ids)):
                for j in range(i + 1, len(ids)):
                    a, b = self.drones[ids[i]], self.drones[ids[j]]
                    if a.est and b.est and (self.flying(a) or self.flying(b)):
                        d, dv = self.separation(a, b)
                        pairs.append({"drones": [ids[i], ids[j]], "h_m": round(d, 1), "v_m": round(dv, 1)})
            return {"drones": ds, "pairs": pairs, "config": dict(self.cfg), "pair_plan": self.pair, "closest": self.closest,
                    "events": self.events[-30:], "patterns": PAIR_PATTERNS,
                    "flying": sum(1 for s in self.drones.values() if self.flying(s))}

    def close(self):
        self._stop.set()
        for s in self.drones.values():
            s.close()
