"""A Tello simulator that speaks the Tello SDK over UDP, so the whole chain (link, controller, console, the Jetson's
detection) runs with no drone. Kinematics: first-order response to rc velocity set-points, wind drift and gusts,
battery drain, the 15 s auto-land, takeoff to about 0.9 m, and the move commands (up/down/left/right/forward/back,
cw/ccw, go, stop) answering "ok" when the move is done, as the real drone does.

Frame: the takeoff frame (x forward and y right of the nose at takeoff, z up), yaw clockwise from the takeoff
heading. State: vgx/vgy/vgz in dm/s along the takeoff frame's x / y / z, h and tof in cm, bat in %.
"""
import math
import random
import socket
import threading
import time

from . import sdk


class TelloSim(object):
    def __init__(self, host="127.0.0.1", cmd_port=0, state_port=sdk.STATE_PORT, rc_full_ms=1.5, wind_ms=(0.0, 0.0),
                 gust_ms=0.0, battery=100.0, drain_pct_s=0.11, max_alt_m=30.0, seed=1, sdk_version="20"):
        self.rc_full = float(rc_full_ms)          # m/s at rc 100
        self.wind = list(wind_ms)                 # (east-ish x, y) in the takeoff frame, m/s
        self.gust = float(gust_ms)
        self.bat = float(battery)
        self.drain = float(drain_pct_s)           # % per second flying (~13 min on a charge)
        self.max_alt = float(max_alt_m)
        self.sdk_version = sdk_version
        self.rng = random.Random(seed)
        self.state_port = int(state_port)
        self.x = self.y = self.z = 0.0            # m, takeoff frame
        self.vx = self.vy = self.vz = 0.0         # m/s, the drone's own (air) velocity
        self.gvx = self.gvy = 0.0                 # m/s over the ground (state vgx / vgy)
        self.yaw = 0.0                            # deg, clockwise from takeoff heading
        self.rc_cmd = (0, 0, 0, 0)
        self.rc_time = 0.0
        self.flying = False
        self.motors = False
        self.sdk_mode = False
        self.last_cmd = time.time()
        self.client = None
        self.target = None                        # (x, y, z, yaw, speed) for move commands
        self.pending_reply = None
        self.flight_s = 0.0
        self.temp = 55.0
        self.commands = []
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind((host, cmd_port))
        self.sock.settimeout(0.05)
        self.port = self.sock.getsockname()[1]
        self.st = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._lock = threading.Lock()
        self._stop = threading.Event()
        threading.Thread(target=self._serve, daemon=True, name="telloSim-cmd").start()
        threading.Thread(target=self._physics, daemon=True, name="telloSim-phys").start()

    # ---- commands ------------------------------------------------------------------------------

    def _reply(self, text):
        if self.client:
            self.sock.sendto(text.encode(), self.client)

    def _serve(self):
        while not self._stop.is_set():
            try:
                data, addr = self.sock.recvfrom(2048)
            except socket.timeout:
                continue
            except OSError:
                return
            self.client = addr
            cmd = data.decode("utf-8", "replace").strip()
            self.last_cmd = time.time()
            with self._lock:
                self.commands.append(cmd)
                self.commands = self.commands[-200:]
                r = self._handle(cmd)
            if r is not None:
                self._reply(r)

    def _handle(self, cmd):
        p = cmd.split()
        if not p:
            return "error"
        c = p[0]
        if c == "command":
            self.sdk_mode = True
            return "ok"
        if not self.sdk_mode:
            return None
        if c == "rc":
            try:
                self.rc_cmd = tuple(int(v) for v in p[1:5])
                self.rc_time = time.time()
                self.target = None
            except ValueError:
                pass
            return None
        reads = {"battery?": "%d" % self.bat, "speed?": "100.0", "time?": "%ds" % self.flight_s, "sdk?": self.sdk_version,
                 "sn?": "0TQSIMULATOR01", "height?": "%ddm" % round(self.z * 10), "tof?": "%dmm" % round(max(self.z, 0.1) * 1000),
                 "wifi?": "%d" % self.rng.randint(70, 90), "temp?": "%d~%dC" % (self.temp - 2, self.temp)}
        if c in reads:
            return reads[c]
        if c == "emergency":
            self.motors = self.flying = False
            self.target = None
            return "ok"
        if c in ("streamon", "streamoff", "mon", "moff", "mdirection", "speed", "wifi", "ap"):
            return "ok"
        if c == "takeoff":
            if self.bat < 10:
                return "error Not joystick"
            self.motors = self.flying = True
            self.target = (None, None, 0.9, self.yaw, 0.8)
            self.pending_reply = "ok"
            return None
        if c == "land":
            if not self.flying:
                return "ok"
            self.target = (None, None, 0.0, self.yaw, 0.6)
            self.pending_reply = "ok-land"
            return None
        if not self.flying:
            return "error Motor stop"
        if c == "stop":
            self.target = None
            self.rc_cmd = (0, 0, 0, 0)
            return "ok"
        try:
            if c in ("up", "down", "left", "right", "forward", "back"):
                d = int(p[1]) / 100.0
                fwd = {"forward": d, "back": -d}.get(c, 0.0)
                right = {"right": d, "left": -d}.get(c, 0.0)
                up = {"up": d, "down": -d}.get(c, 0.0)
                tx, ty = self._body_to_frame(fwd, right)
                self.target = (self.x + tx, self.y + ty, max(0.2, self.z + up), self.yaw, 1.0)
                self.pending_reply = "ok"
                return None
            if c in ("cw", "ccw"):
                d = float(p[1]) * (1 if c == "cw" else -1)
                self.target = (self.x, self.y, self.z, self.yaw + d, 1.0)
                self.pending_reply = "ok"
                return None
            if c == "go":
                fwd, left, up, spd = [float(v) for v in p[1:5]]
                tx, ty = self._body_to_frame(fwd / 100.0, -left / 100.0)
                self.target = (self.x + tx, self.y + ty, max(0.2, self.z + up / 100.0), self.yaw, spd / 100.0)
                self.pending_reply = "ok"
                return None
        except (IndexError, ValueError):
            return "error"
        return "error Not supported"

    def _body_to_frame(self, fwd, right):
        a = math.radians(self.yaw)
        return fwd * math.cos(a) - right * math.sin(a), fwd * math.sin(a) + right * math.cos(a)

    # ---- physics -------------------------------------------------------------------------------

    def _physics(self):
        dt, last_state, tau = 0.02, 0.0, 0.35
        while not self._stop.is_set():
            time.sleep(dt)
            with self._lock:
                now = time.time()
                if self.flying and now - self.last_cmd > sdk.AUTO_LAND_S and self.target is None:
                    self.target = (None, None, 0.0, self.yaw, 0.6)       # auto-land, no reply
                if self.motors:
                    self._step(dt, tau, now)
                if self.motors and self.flying:
                    self.flight_s += dt
                    self.bat = max(0.0, self.bat - self.drain * dt)
                    if self.bat <= 0.0:
                        self.target = (None, None, 0.0, self.yaw, 1.0)
                if now - last_state >= 0.1 and self.client:
                    last_state = now
                    self._send_state()

    def _step(self, dt, tau, now):
        if self.target is not None:
            tx, ty, tz, tyaw, spd = self.target
            vert = tx is None
            dx, dy = (0.0, 0.0) if vert else (tx - self.x, ty - self.y)
            dz = tz - self.z
            d = math.sqrt(dx * dx + dy * dy + dz * dz)
            dyaw = (tyaw - self.yaw + 540) % 360 - 180
            self._move_t = getattr(self, "_move_t", 0.0) + dt
            # done when there, or (moves pushed off by wind) after twice the time they should take
            close = d < 0.05
            timed_out = (not vert) and self._move_t > 2 * (d / max(spd, 0.1)) + 6
            if (close or timed_out) and abs(dyaw) < 1.0:
                self.vx = self.vy = self.vz = self.gvx = self.gvy = 0.0
                self.yaw = tyaw
                self.target = None
                self._move_t = 0.0
                if tz <= 0.01:
                    self.flying = self.motors = False
                    self.z = 0.0
                    if self.pending_reply == "ok-land":
                        self._reply("ok")
                elif self.pending_reply:
                    self._reply("ok")
                self.pending_reply = None
                return
            s = min(spd, d / max(dt, 0.25)) if d > 0 else 0
            tvx, tvy, tvz = (dx / d * s, dy / d * s, dz / d * s) if d > 0 else (0, 0, 0)
            self.yaw += max(-90 * dt, min(90 * dt, dyaw))
        else:
            if self.flying and now - self.rc_time > 0.5 and self.rc_cmd != (0, 0, 0, 0):
                pass  # the real drone keeps the last rc; the controller sends zeros itself
            lr, fb, ud, yw = self.rc_cmd
            tvx, tvy = self._body_to_frame(fb / 100.0 * self.rc_full, lr / 100.0 * self.rc_full)
            tvz = ud / 100.0 * self.rc_full
            self.yaw += yw / 100.0 * 100.0 * dt                 # 100 deg/s at full stick
        a = dt / tau
        gx = self.gust * self.rng.gauss(0, 1) * 0.3
        self.vx += (tvx - self.vx) * a
        self.vy += (tvy - self.vy) * a
        self.vz += (tvz - self.vz) * a
        # ground velocity: what the drone's own downward camera measures, wind drift included (state vgx / vgy)
        if self.flying and self.z > 0.3:
            self.gvx, self.gvy = self.vx + self.wind[0] + gx, self.vy + self.wind[1] + gx
        else:
            self.gvx, self.gvy = self.vx, self.vy
        self.x += self.gvx * dt
        self.y += self.gvy * dt
        self.z = max(0.0, min(self.max_alt, self.z + self.vz * dt))
        self.yaw = (self.yaw + 180) % 360 - 180

    def _send_state(self):
        s = {"mid": -1, "x": 0, "y": 0, "z": 0, "mpry": (0, 0, 0), "pitch": round(-self.vx * 3), "roll": round(self.vy * 3),
             "yaw": round(self.yaw), "vgx": round(self.gvx * 10), "vgy": round(self.gvy * 10), "vgz": round(self.vz * 10),
             "templ": self.temp - 2, "temph": self.temp, "tof": round(max(self.z, 0.1) * 100), "h": round(self.z * 100),
             "bat": int(self.bat), "baro": 30.0 + self.z, "time": int(self.flight_s), "agx": 0.0, "agy": 0.0, "agz": -1000.0}
        try:
            self.st.sendto(sdk.format_state(s).encode(), (self.client[0], self.state_port))
        except OSError:
            pass

    def truth(self):
        with self._lock:
            return {"x": self.x, "y": self.y, "z": self.z, "yaw": self.yaw, "flying": self.flying, "bat": self.bat}

    def close(self):
        self._stop.set()
        for s in (self.sock, self.st):
            try:
                s.close()
            except OSError:
                pass
