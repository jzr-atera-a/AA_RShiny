"""Frames and the position estimate.

Site frame: metres east (x) and north (y) of the site origin, as everywhere in AeraGuard. Takeoff frame: the drone's
x forward and y right at takeoff, z up. The launch point (site x, y) and the compass heading the drone faces at
takeoff tie the two together.

A Tello has no GPS. Its position is dead-reckoned: velocity from its state (vgx/vgy, in the takeoff frame) blended
with the velocity the controller asked for, integrated over time. Height comes from the drone (h, cm). This drifts
(roughly 2-5 % of the distance flown in calm air), so the estimate carries a growing uncertainty, reset by a fix:
a mission pad seen by a Tello EDU / RoboMaster TT at a known site position, or a manual "I am over the launch point"
fix. The console shows that uncertainty and the detection check allows for it.
"""
import math
import time


EARTH_R = 6371008.8


def to_geo(origin, x, y):
    lat0, lon0 = origin["lat"], origin["lon"]
    return lat0 + y / (math.radians(1) * EARTH_R), lon0 + x / (math.radians(1) * EARTH_R * math.cos(math.radians(lat0)))


def to_local(origin, lat, lon):
    lat0, lon0 = origin["lat"], origin["lon"]
    return (lon - lon0) * math.radians(1) * EARTH_R * math.cos(math.radians(lat0)), (lat - lat0) * math.radians(1) * EARTH_R


class Frame(object):
    def __init__(self, launch_x=0.0, launch_y=0.0, launch_heading_deg=0.0):
        self.x0, self.y0, self.h0 = float(launch_x), float(launch_y), float(launch_heading_deg)

    def to_site(self, fx, fy):
        """Takeoff frame (forward, right) -> site (east, north)."""
        a = math.radians(self.h0)
        return self.x0 + fx * math.sin(a) + fy * math.cos(a), self.y0 + fx * math.cos(a) - fy * math.sin(a)

    def to_frame(self, sx, sy):
        a = math.radians(self.h0)
        dx, dy = sx - self.x0, sy - self.y0
        return dx * math.sin(a) + dy * math.cos(a), dx * math.cos(a) - dy * math.sin(a)

    def heading(self, yaw_deg):
        return (self.h0 + yaw_deg) % 360.0

    def site_vel_to_body(self, ve, vn, heading_deg):
        """Site velocity (east, north) -> drone body (forward, right) for a drone pointing at heading_deg."""
        a = math.radians(heading_deg)
        return ve * math.sin(a) + vn * math.cos(a), ve * math.cos(a) - vn * math.sin(a)


class Estimator(object):
    """Dead reckoning in the site frame with a growing uncertainty and fixes."""

    def __init__(self, frame, trust_state_velocity=0.7, drift_frac=0.04):
        self.frame = frame
        self.w = float(trust_state_velocity)       # weight of the drone's own velocity against the commanded one
        self.drift = float(drift_frac)
        self.reset()

    def reset(self):
        self.x, self.y = self.frame.x0, self.frame.y0
        self.alt = 0.0
        self.heading = self.frame.h0
        self.ve = self.vn = 0.0
        self.travel = 0.0
        self.sigma = 0.3
        self.t = None
        self.fixes = 0
        self.wind_e = self.wind_n = 0.0

    def update(self, state, cmd_site_vel=(0.0, 0.0), now=None, flying=True):
        now = time.time() if now is None else now
        dt = 0.0 if self.t is None else max(0.0, min(0.5, now - self.t))
        self.t = now
        if state:
            self.heading = self.frame.heading(float(state.get("yaw", 0)))
            if "h" in state:
                self.alt = max(0.0, float(state["h"]) / 100.0)
            vx, vy = float(state.get("vgx", 0)) / 10.0, float(state.get("vgy", 0)) / 10.0   # dm/s -> m/s, takeoff frame
            se, sn = self.frame.to_site(vx, vy)
            mve, mvn = se - self.frame.x0, sn - self.frame.y0
        else:
            mve, mvn = cmd_site_vel
        if not flying:
            mve = mvn = 0.0
            cve = cvn = 0.0
        else:
            cve, cvn = cmd_site_vel
        measured = math.hypot(mve, mvn) >= 0.15
        # wind: the slow difference between what the drone measures over the ground and what the sticks asked for, so the
        # commanded part of the blend carries the drift too (without it, the blend loses (1 - w) of every metre of drift)
        if flying and measured and state:
            k = min(1.0, dt / 6.0)
            self.wind_e += k * (mve - cve - self.wind_e)
            self.wind_n += k * (mvn - cvn - self.wind_n)
        cve += self.wind_e
        cvn += self.wind_n
        # the Tello reports velocity in whole dm/s: below ~0.15 m/s it reads 0, so lean on the commanded velocity then
        w = self.w if measured else min(self.w, 0.3)
        self.ve = w * mve + (1 - w) * cve
        self.vn = w * mvn + (1 - w) * cvn
        step = math.hypot(self.ve, self.vn) * dt
        self.x += self.ve * dt
        self.y += self.vn * dt
        self.travel += step
        self.sigma += self.drift * step
        # a Tello EDU over a mission pad reports its position relative to the pad
        return self

    def fix(self, x, y, sigma=0.3):
        self.x, self.y, self.sigma = float(x), float(y), float(sigma)
        self.fixes += 1

    def pad_fix(self, state, pads):
        """pads: {mid: (site x, site y)}. A Tello EDU reports x/y (cm) relative to the pad it sees."""
        mid = int(state.get("mid", -1)) if state else -1
        if mid <= 0 or mid not in pads:
            return False
        px, py = pads[mid]
        # pad frame: x forward (pad arrow), y left; mission pads laid with their arrow pointing along the launch heading
        fx, fy = float(state.get("x", 0)) / 100.0, -float(state.get("y", 0)) / 100.0
        a = math.radians(self.frame.h0)
        self.fix(px + fx * math.sin(a) + fy * math.cos(a), py + fx * math.cos(a) - fy * math.sin(a), 0.1)
        return True

    @property
    def speed(self):
        return math.hypot(self.ve, self.vn)
