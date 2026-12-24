"""Path following, from the robot project's waypoint controller (acceptance radius, heading proportional control,
10 Hz control loop, watchdog) taken to three dimensions for a multirotor:

- progress: the nearest point of the path ahead of the last one (never goes backwards), so a gust does not make the
  drone skip or repeat a section;
- pure pursuit: aim at the point a lookahead distance ahead (lookahead grows with speed), at the planned speed there,
  plus a cross-track correction towards the path;
- height: PID on the height error; heading: the nose follows the direction of travel (or stays fixed), P control;
- output: Tello rc values (-100..100) in the drone's body frame, rate-limited.
"""
import math

from .frames import Frame
from .planner import speed_at


class PID(object):
    def __init__(self, kp, ki=0.0, kd=0.0, limit=1.0, i_limit=0.5):
        self.kp, self.ki, self.kd, self.limit, self.i_limit = kp, ki, kd, limit, i_limit
        self.i = 0.0
        self.prev = None

    def __call__(self, err, dt):
        self.i = max(-self.i_limit, min(self.i_limit, self.i + err * dt))
        d = 0.0 if self.prev is None or dt <= 0 else (err - self.prev) / dt
        self.prev = err
        return max(-self.limit, min(self.limit, self.kp * err + self.ki * self.i + self.kd * d))

    def reset(self):
        self.i, self.prev = 0.0, None


class PathFollower(object):
    def __init__(self, samples, frame, rc_full_ms=1.5, lookahead_m=3.0, k_cross=0.6, yaw_mode="travel", accept_m=2.0):
        self.s = samples                      # from planner.time_profile: t, x, y, alt, v, wp
        self.frame = frame if isinstance(frame, Frame) else Frame(*frame)
        self.rc_full = float(rc_full_ms)
        self.look = float(lookahead_m)
        self.kc = float(k_cross)
        self.yaw_mode = yaw_mode
        self.accept = float(accept_m)
        self.idx = 0
        self.alt_pid = PID(0.9, 0.1, 0.25, limit=1.0)
        self.yaw_kp = 1.2
        self.last_rc = (0, 0, 0, 0)
        self.cross_track = 0.0
        self.done = False
        self.reached_wp = []
        self._scan = 0
        self.t_on = 0.0
        self.vmax = max([x["v"] for x in samples] or [1.0])
        self.accel = 1.0
        self.cum = [0.0]
        for i in range(1, len(samples)):
            self.cum.append(self.cum[-1] + math.hypot(samples[i]["x"] - samples[i - 1]["x"], samples[i]["y"] - samples[i - 1]["y"]))
        self.hold_until = None
        self.fixed_heading = None

    def _project(self, x, y):
        """Nearest point on the path ahead, searching only a short arc length beyond the current segment (so a path
        that crosses itself, like a figure of eight or a return leg, is never skipped): (segment j, fraction t, point,
        distance)."""
        seg0 = self.cum[min(self.idx + 1, len(self.cum) - 1)] - self.cum[self.idx]
        reach = self.cum[self.idx] + self.t_on * seg0 + max(15.0, 4.0 * self.look)
        best = None
        for j in range(self.idx, len(self.s) - 1):
            if self.cum[j] > reach and j > self.idx + 1:
                break
            a, b = self.s[j], self.s[j + 1]
            vx, vy = b["x"] - a["x"], b["y"] - a["y"]
            L = vx * vx + vy * vy
            t = 0.0 if L == 0 else max(0.0, min(1.0, ((x - a["x"]) * vx + (y - a["y"]) * vy) / L))
            if j == self.idx:
                t = max(t, self.t_on)
            px, py = a["x"] + t * vx, a["y"] + t * vy
            d = math.hypot(x - px, y - py)
            if best is None or d < best[3] - 1e-9:
                best = (j, t, (px, py), d)
        if best is None:
            j = min(self.idx, len(self.s) - 1)
            best = (j, 0.0, (self.s[j]["x"], self.s[j]["y"]), math.hypot(x - self.s[j]["x"], y - self.s[j]["y"]))
        return best

    def _target(self, j, t, look):
        """The point `look` metres along the path from segment j at fraction t."""
        a, b = self.s[j], self.s[min(j + 1, len(self.s) - 1)]
        seg = math.hypot(b["x"] - a["x"], b["y"] - a["y"])
        remaining = seg * (1 - t)
        pos = (a["x"] + (b["x"] - a["x"]) * t, a["y"] + (b["y"] - a["y"]) * t, a["alt"] + (b["alt"] - a["alt"]) * t)
        if look <= remaining and seg > 0:
            f = t + look / seg
            return (a["x"] + (b["x"] - a["x"]) * f, a["y"] + (b["y"] - a["y"]) * f, a["alt"] + (b["alt"] - a["alt"]) * f)
        acc = remaining
        i = j + 1
        while i < len(self.s) - 1:
            a, b = self.s[i], self.s[i + 1]
            d = math.hypot(b["x"] - a["x"], b["y"] - a["y"])
            if acc + d >= look and d > 0:
                f = (look - acc) / d
                return (a["x"] + (b["x"] - a["x"]) * f, a["y"] + (b["y"] - a["y"]) * f, a["alt"] + (b["alt"] - a["alt"]) * f)
            acc += d
            i += 1
        last = self.s[-1]
        return (last["x"], last["y"], last["alt"]) if pos else pos

    def step(self, est, dt, now):
        """est: Estimator. Returns (lr, fb, ud, yaw) rc values and the commanded site velocity (ve, vn)."""
        if self.done or not self.s:
            return (0, 0, 0, 0), (0.0, 0.0)
        if self.hold_until is not None:
            if now < self.hold_until:
                return self._rc_hold(est, dt)
            self.hold_until = None
        j, t, proj, d = self._project(est.x, est.y)
        self.t_on = t if j == self.idx else t
        self.idx = j
        self.cross_track = d
        # waypoints passed (the robot's acceptance idea): a waypoint counts once the drone is past its path point
        passed = j if t < 0.999 else j + 1
        for k in range(self._scan, passed + 1):
            sk = self.s[k]
            if sk.get("wp") is not None and sk["wp"] not in self.reached_wp and (k < passed or math.hypot(sk["x"] - est.x, sk["y"] - est.y) <= self.accept):
                self.reached_wp.append(sk["wp"])
                if k + 1 < len(self.s) and self.s[k + 1].get("hover"):
                    self.hold_until = now + (self.s[k + 1]["t"] - sk["t"])
                    self._scan = k + 1
                    return self._rc_hold(est, dt)
        self._scan = max(self._scan, passed)
        last = self.s[-1]
        if j >= len(self.s) - 2 and math.hypot(last["x"] - est.x, last["y"] - est.y) < self.accept:
            self.done = True
            if last.get("wp") is not None and last["wp"] not in self.reached_wp:
                self.reached_wp.append(last["wp"])
            return (0, 0, 0, 0), (0.0, 0.0)
        v_plan = max(0.8, speed_at(self.s, self.cum, j, t, self.vmax, self.accel))
        look = max(self.look, 1.2 * v_plan)
        tx, ty, talt = self._target(j, t, look)
        dx, dy = tx - est.x, ty - est.y
        dd = math.hypot(dx, dy)
        to_end = math.hypot(last["x"] - est.x, last["y"] - est.y)
        sp = min(v_plan, max(0.4, 0.7 * to_end))       # slow down approaching the end
        ve, vn = (dx / dd * sp, dy / dd * sp) if dd > 1e-6 else (0.0, 0.0)
        # cross-track correction: perpendicular pull towards the path
        ve += self.kc * (proj[0] - est.x) * 0.3
        vn += self.kc * (proj[1] - est.y) * 0.3
        # fly into the wind: the sticks set the drone's air velocity, so take the estimated wind off the ground velocity
        fwd, right = self.frame.site_vel_to_body(ve - getattr(est, "wind_e", 0.0), vn - getattr(est, "wind_n", 0.0), est.heading)
        ud = self.alt_pid(talt - est.alt, dt)
        if self.yaw_mode == "travel" and dd > 1.0:
            want = math.degrees(math.atan2(dx, dy)) % 360
        else:
            if self.fixed_heading is None:
                self.fixed_heading = est.heading
            want = self.fixed_heading
        herr = (want - est.heading + 540) % 360 - 180
        yaw = max(-1.0, min(1.0, self.yaw_kp * herr / 90.0))
        rc = (right / self.rc_full * 100, fwd / self.rc_full * 100, ud * 100, yaw * 100)
        return self._limit(rc), (ve, vn)

    def _rc_hold(self, est, dt):
        i = max(0, min(self.idx, len(self.s) - 1))
        ud = self.alt_pid(self.s[i]["alt"] - est.alt, dt)
        return self._limit((0, 0, ud * 100, 0)), (0.0, 0.0)

    def _limit(self, rc, max_step=25):
        out = []
        for new, old in zip(rc, self.last_rc):
            new = max(-100, min(100, new))
            out.append(int(round(max(old - max_step, min(old + max_step, new)))))
        self.last_rc = tuple(out)
        return self.last_rc

    @property
    def progress(self):
        if not self.s:
            return 0.0
        if self.done:
            return 100.0
        i = max(0, min(self.idx, len(self.cum) - 1))
        seg = (self.cum[i + 1] - self.cum[i]) if i + 1 < len(self.cum) else 0.0
        return round(100.0 * (self.cum[i] + self.t_on * seg) / max(1e-6, self.cum[-1]), 1)


def go_to(frame, est, target, alt, speed=2.0, rc_full_ms=1.5):
    """Simple direct flight to a point (return to launch): body-frame rc toward target, height hold."""
    dx, dy = target[0] - est.x, target[1] - est.y
    d = math.hypot(dx, dy)
    sp = min(speed, max(0.3, d * 0.6))
    ve, vn = (dx / d * sp, dy / d * sp) if d > 0.3 else (0.0, 0.0)
    # into the wind: commanded air velocity = wanted ground velocity - estimated wind (otherwise the last metres stall)
    fwd, right = frame.site_vel_to_body(ve - getattr(est, "wind_e", 0.0), vn - getattr(est, "wind_n", 0.0), est.heading)
    ud = max(-1.0, min(1.0, 0.8 * (alt - est.alt)))
    return (int(right / rc_full_ms * 100), int(fwd / rc_full_ms * 100), int(ud * 100), 0), (ve, vn), d
