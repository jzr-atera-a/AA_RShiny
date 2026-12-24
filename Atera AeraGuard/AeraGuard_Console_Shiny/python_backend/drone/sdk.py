"""Tello SDK (1.3 for the Tello, 2.0 for the Tello EDU, 3.0 for the RoboMaster TT): commands, limits, state parsing.

Ports: commands and replies on UDP 8889 at the drone; state pushed by the drone to the client on UDP 8890 about ten
times a second; video on 11111 (not used here). The drone lands by itself if it receives no command for 15 s.
"""

CMD_PORT = 8889
STATE_PORT = 8890
DEFAULT_IP = "192.168.10.1"      # the drone's own Wi-Fi access point
AUTO_LAND_S = 15.0

MOVE_MIN_CM, MOVE_MAX_CM = 20, 500
SPEED_MIN, SPEED_MAX = 10, 100   # cm/s for "speed" and "go"
RC_MAX = 100

# Read commands answer with a value, not "ok".
READ_COMMANDS = ("battery?", "speed?", "time?", "wifi?", "sdk?", "sn?", "height?", "temp?", "attitude?", "baro?", "tof?")

FLOATS = {"baro", "agx", "agy", "agz"}


def parse_state(text):
    """'pitch:0;roll:0;yaw:12;vgx:0;...;bat:87;...' -> dict of numbers (mpry kept as a list)."""
    out = {}
    for part in text.strip().strip(";").split(";"):
        if ":" not in part:
            continue
        k, v = part.split(":", 1)
        k = k.strip()
        if k == "mpry":
            try:
                out[k] = [int(x) for x in v.split(",")]
            except ValueError:
                pass
            continue
        try:
            out[k] = float(v) if (k in FLOATS or "." in v) else int(v)
        except ValueError:
            out[k] = v
    return out


def format_state(s):
    """The inverse of parse_state, in the order the EDU sends it (for the simulator)."""
    keys = ["mid", "x", "y", "z", "mpry", "pitch", "roll", "yaw", "vgx", "vgy", "vgz", "templ", "temph", "tof", "h", "bat",
            "baro", "time", "agx", "agy", "agz"]
    parts = []
    for k in keys:
        v = s.get(k, 0)
        if k == "mpry":
            v = ",".join(str(int(x)) for x in (v if isinstance(v, (list, tuple)) else (0, 0, 0)))
        elif k in FLOATS:
            v = "%.2f" % float(v)
        else:
            v = str(int(round(float(v))))
        parts.append("%s:%s" % (k, v))
    return ";".join(parts) + ";\r\n"


def clamp_rc(v):
    return int(max(-RC_MAX, min(RC_MAX, round(v))))


def rc(lr, fb, ud, yaw):
    """lr: right +, fb: forward +, ud: up +, yaw: clockwise +; each -100..100."""
    return "rc %d %d %d %d" % (clamp_rc(lr), clamp_rc(fb), clamp_rc(ud), clamp_rc(yaw))


def move(direction, cm):
    if direction not in ("up", "down", "left", "right", "forward", "back"):
        raise ValueError("unknown direction %s" % direction)
    return "%s %d" % (direction, int(max(MOVE_MIN_CM, min(MOVE_MAX_CM, cm))))


def turn(deg):
    d = int(round(deg))
    if d == 0:
        return None
    return ("cw %d" % min(360, d)) if d > 0 else ("ccw %d" % min(360, -d))


def go(x_cm, y_cm, z_cm, speed):
    """Relative move in the drone's body frame (x forward, y left, z up), 20..500 cm on at least one axis."""
    return "go %d %d %d %d" % (int(max(-500, min(500, x_cm))), int(max(-500, min(500, y_cm))), int(max(-500, min(500, z_cm))),
                               int(max(SPEED_MIN, min(SPEED_MAX, speed))))
