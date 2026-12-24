"""Safety supervisor: every control tick decides whether the flight may go on.

Rules (each returns an action and a reason):
- geofence: outside the fence or above the ceiling -> return to launch; more than 10 m beyond -> land where it is;
- battery: at or under rtl_pct -> return to launch; at or under land_pct -> land now;
- link: no state for 1.5 s -> hover (rc zero); for 5 s -> the link is lost (the drone lands itself after 15 s);
- manual control: no stick update for 0.5 s -> sticks to zero (the robot's watchdog);
- temperature: temph at or over 90 C -> land;
- path tracking: more than track_err_m off the path for 5 s (wind) -> warn; 15 s -> return to launch.
"""
import math

from .planner import dist


class Limits(object):
    def __init__(self, rtl_pct=25, land_pct=12, link_hover_s=1.5, link_lost_s=5.0, manual_timeout_s=0.5, temp_land_c=90,
                 track_err_m=12.0, beyond_land_m=10.0):
        self.rtl_pct, self.land_pct = rtl_pct, land_pct
        self.link_hover_s, self.link_lost_s = link_hover_s, link_lost_s
        self.manual_timeout_s = manual_timeout_s
        self.temp_land_c = temp_land_c
        self.track_err_m = track_err_m
        self.beyond_land_m = beyond_land_m


class Supervisor(object):
    def __init__(self, air, limits=None):
        self.air = air
        self.lim = limits or Limits()
        self.off_path_since = None
        self.events = []

    def check(self, est, state, state_age, now, mode, cross_track=None, manual_age=None):
        """Returns (action, reason): action in None, 'warn', 'zero_sticks', 'hover', 'rtl', 'land'."""
        L = self.lim
        if mode in ("idle", "landed", "emergency", "disconnected"):
            return None, None
        if state_age > L.link_lost_s:
            return "hover", "No state from the drone for %.1f s: link lost (it lands by itself after 15 s)" % state_age
        if state_age > L.link_hover_s:
            return "hover", "No state from the drone for %.1f s: holding" % state_age
        bat = state.get("bat") if state else None
        if bat is not None and bat <= L.land_pct and mode not in ("landing",):
            return "land", "Battery %d %%: landing now" % bat
        if bat is not None and bat <= L.rtl_pct and mode not in ("rtl", "landing", "taking_off"):
            return "rtl", "Battery %d %%: returning to the launch point" % bat
        temph = state.get("temph") if state else None
        if temph is not None and temph >= L.temp_land_c and mode != "landing":
            return "land", "Drone at %d C: landing" % temph
        p = (est.x, est.y)
        if mode not in ("landing", "taking_off"):
            beyond = 0.0
            if not self.air.inside_fence(p):
                beyond = max(0.0, dist(p, self.air.launch) - self.air.radius)
                if self.air.geofence:
                    from .planner import poly_dist
                    beyond = max(beyond, poly_dist(p, self.air.geofence))
                if beyond > L.beyond_land_m:
                    return "land", "%.0f m outside the geofence: landing where it is" % beyond
                if mode != "rtl":
                    return "rtl", "Outside the geofence: returning to the launch point"
            if est.alt > self.air.ceiling + 1.0 and mode != "rtl":
                return "rtl", "Above the %.0f m ceiling: returning" % self.air.ceiling
        if mode == "manual" and manual_age is not None and manual_age > L.manual_timeout_s:
            return "zero_sticks", None
        if mode == "mission" and cross_track is not None:
            if cross_track > L.track_err_m:
                self.off_path_since = self.off_path_since or now
                if now - self.off_path_since > 15:
                    return "rtl", "%.0f m off the path for 15 s (wind?): returning" % cross_track
                if now - self.off_path_since > 5:
                    return "warn", "%.0f m off the path (wind?): the follower is correcting" % cross_track
            else:
                self.off_path_since = None
        return None, None
