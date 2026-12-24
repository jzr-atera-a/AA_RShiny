"""Flight logs and simulated flights for M3 ground truth.

* PX4 ULog (.ulg) files, from a real PX4 drone or from PX4 software-in-the-loop (PX4 + Gazebo, BSD-3 / Apache-2.0,
  run on your PC), read with pyulog (BSD-3): -> CSV time, lat, lon, alt (what Test drones imports).
* Simulated multirotor flights from the console's flight patterns (inbound crossing, orbit, lawnmower, altitude
  ladder, high-low) with acceleration limits, wind and GPS noise: ground truth before any real flight.
"""
from __future__ import annotations

import csv
import math
from pathlib import Path

import numpy as np

M_PER_DEG_LAT = math.radians(1) * 6371008.8  # same local frame as the console (utils_geo.R) and the phone


def iso(t):
    import datetime as _dt
    return _dt.datetime.fromtimestamp(float(t), _dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def ulog_to_csv(ulg, out_csv, every_s=0.2, start_epoch=None):
    from pyulog import ULog
    u = ULog(str(ulg))
    topics = {d.name: d for d in u.data_list}
    if "vehicle_global_position" in topics:
        d = topics["vehicle_global_position"].data
        t, lat, lon, alt = d["timestamp"] / 1e6, d["lat"], d["lon"], d["alt"]
        src = "vehicle_global_position"
    elif "vehicle_gps_position" in topics:
        d = topics["vehicle_gps_position"].data
        lat = d["latitude_deg"] if "latitude_deg" in d else d["lat"] / 1e7
        lon = d["longitude_deg"] if "longitude_deg" in d else d["lon"] / 1e7
        alt = d["altitude_msl_m"] if "altitude_msl_m" in d else d["alt"] / 1e3
        t = d["timestamp"] / 1e6
        src = "vehicle_gps_position"
    else:
        raise ValueError("The log has no vehicle_global_position or vehicle_gps_position topic")
    start = u.start_timestamp / 1e6
    t0_utc = None
    # Wall-clock start: from the GPS time if logged, else the log start (relative times).
    if "vehicle_gps_position" in topics and "time_utc_usec" in topics["vehicle_gps_position"].data:
        g = topics["vehicle_gps_position"].data
        ok = np.nonzero(g["time_utc_usec"] > 0)[0]
        if len(ok):
            t0_utc = g["time_utc_usec"][ok[0]] / 1e6 - (g["timestamp"][ok[0]] / 1e6 - start)
    alt_ground = float(np.median(alt[: max(5, len(alt) // 50)]))
    rows, last = [], -1e9
    for ti, la, lo, al in zip(t, lat, lon, alt):
        if ti - last < every_s:
            continue
        last = ti
        base = t0_utc if t0_utc else (start_epoch if start_epoch is not None else __import__("time").time())
        stamp = base + (ti - start)
        rows.append([iso(stamp), round(float(la), 7), round(float(lo), 7), round(float(al - alt_ground), 2)])
    with open(out_csv, "w", newline="") as f:
        w = csv.writer(f); w.writerow(["time", "lat", "lon", "alt"]); w.writerows(rows)
    return {"points": len(rows), "topic": src, "utc": bool(t0_utc), "duration_s": round(float(t[-1] - t[0]), 1) if len(t) else 0,
            "max_alt_m": max(r[3] for r in rows) if rows else None, "csv": str(out_csv)}


def _waypoints(pattern, rng, extent=250.0, alt=30.0):
    if pattern == "inbound":
        a = rng.uniform(0, 2 * math.pi)
        return [(extent * math.sin(a), extent * math.cos(a), alt), (0, 0, alt), (-0.4 * extent * math.sin(a), -0.4 * extent * math.cos(a), alt)]
    if pattern == "orbit":
        r = rng.uniform(60, 150)
        return [(r * math.sin(k * math.pi / 8), r * math.cos(k * math.pi / 8), alt) for k in range(17)]
    if pattern == "lawnmower":
        pts = []
        for i, x in enumerate(np.linspace(-extent * 0.6, extent * 0.6, 6)):
            ys = (-extent * 0.6, extent * 0.6) if i % 2 == 0 else (extent * 0.6, -extent * 0.6)
            pts += [(x, ys[0], alt), (x, ys[1], alt)]
        return pts
    if pattern == "ladder":
        return [(0, -extent, h) for h in (10, 10)] + [(0, extent * 0.2, h) for h in (10,)] + \
               [(0, -extent, 30), (0, extent * 0.2, 30), (0, -extent, 60), (0, extent * 0.2, 60), (0, -extent, 90), (0, extent * 0.2, 90)]
    if pattern == "high_low":
        a = rng.uniform(0, 2 * math.pi)
        return [(extent * math.sin(a), extent * math.cos(a), 90), (0.3 * extent * math.sin(a), 0.3 * extent * math.cos(a), 90), (0, 0, 8), (-0.5 * extent * math.sin(a), -0.5 * extent * math.cos(a), 8)]
    raise ValueError(f"unknown pattern {pattern}")


PATTERNS = ["inbound", "orbit", "lawnmower", "ladder", "high_low"]


def simulate_flight(pattern, origin_lat, origin_lon, out_csv, speed=8.0, wind=(2.0, 0.0), alt=30.0, rate_hz=5.0, seed=0,
                    gps_sd_m=1.5, start_time=None, extent=250.0):
    """Multirotor flight through the pattern's waypoints: speed limit, 3 m/s^2 acceleration, wind gusts pushing the
    drone (corrected by its controller), GPS noise on the logged positions."""
    rng = np.random.default_rng(seed)
    start_time = __import__("time").time() if start_time is None else start_time
    wps = _waypoints(pattern, rng, extent, alt)
    dt = 1.0 / rate_hz
    p = np.array(wps[0], dtype=float); v = np.zeros(3)
    rows, t, i = [], 0.0, 1
    acc_max = 3.0
    while i < len(wps) and t < 3600:
        tgt = np.array(wps[i], dtype=float)
        d = tgt - p
        dist = np.linalg.norm(d)
        if dist < 3.0:
            i += 1; continue
        v_des = d / dist * min(speed, math.sqrt(2 * acc_max * dist))
        gust = np.array([wind[0], wind[1], 0.0]) * (1 + 0.3 * rng.normal()) * 0.15
        a = (v_des - v) / 0.8 + gust
        a = a / max(1.0, np.linalg.norm(a) / acc_max)
        v = v + a * dt
        p = p + v * dt
        t += dt
        lat = origin_lat + (p[1] + rng.normal(0, gps_sd_m)) / M_PER_DEG_LAT
        lon = origin_lon + (p[0] + rng.normal(0, gps_sd_m)) / (M_PER_DEG_LAT * math.cos(math.radians(origin_lat)))
        rows.append([iso(start_time + t), round(lat, 7), round(lon, 7), round(max(0.0, p[2] + rng.normal(0, 0.5)), 2)])
    with open(out_csv, "w", newline="") as f:
        w = csv.writer(f); w.writerow(["time", "lat", "lon", "alt"]); w.writerows(rows)
    return {"pattern": pattern, "points": len(rows), "duration_s": round(t, 1), "csv": str(out_csv)}


def make_test_ulog(path, origin_lat, origin_lon, seconds=20):
    """Writes a tiny but valid ULog with vehicle_global_position (for tests), using pyulog's own reader format."""
    import struct
    fmt_name = "vehicle_global_position"
    fields = "uint64_t timestamp;double lat;double lon;float alt;"
    out = bytearray()
    out += b"ULog\x01\x12\x35" + bytes([1]) + struct.pack("<Q", 0)
    # flag bits message ('B'): 8 compat + 8 incompat + 3x uint64 appended offsets
    fb = bytes(8) + bytes(8) + bytes(24)
    out += struct.pack("<HB", len(fb), ord("B")) + fb
    fmt = f"{fmt_name}:{fields}".encode()
    out += struct.pack("<HB", len(fmt), ord("F")) + fmt
    sub = struct.pack("<BH", 0, 0) + fmt_name.encode()
    out += struct.pack("<HB", len(sub), ord("A")) + sub
    for k in range(seconds * 5):
        ts = 1_000_000 + k * 200_000
        lat = origin_lat + (k * 0.6) / M_PER_DEG_LAT
        payload = struct.pack("<H", 0) + struct.pack("<Qddf", ts, lat, origin_lon, 50.0 + (20.0 if k > 5 else 0.0))
        out += struct.pack("<HB", len(payload), ord("D")) + payload
    Path(path).write_bytes(bytes(out))
    return str(path)
