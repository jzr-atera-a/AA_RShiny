"""SIMULATED hardware data: everything here stands in for a device or a test that does not exist yet. Each result is
marked "simulated": true and the console shows a SIMULATED legend wherever it appears. Replace with the real thing:

  harness       emulation of the Dstl BSI Flex 335 v2.0 test harness (registration first, valid messages, status
                reports on time, tasking answered with TaskAcks, unsupported tasks rejected with a reason)
                -> replace with the real harness log (Windows, .NET 6, github.com/dstl/BSI-Flex-335-v2-Test-Harness)
  selfnode      a simulated SAPIENT camera node (answers tasks), so the harness emulation runs without a Jetson
  radar         a commercial-style SAPIENT radar: its own id scheme, range-bearing detections with radar errors,
                drones crossing and bird clutter -> replace with the chosen radar or acoustic sensor
  footage       synthetic day, night and thermal clips with frame-by-frame truth
                -> replace with the February data-flight recordings (M1: "drones detected in recorded day and night footage")
  footage-check detection rate per clip from a trained model's detections, or a simulated detector
  isaac         Replicator BasicWriter-format output made with the OpenCV generator, so the Isaac import can be tried
                -> replace with a real Isaac Sim render
"""
import json
import math
import os
import socket
import sys
import threading
import time
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.path.insert(0, str(HERE.parent))
import sapient_tools as S  # noqa: E402

SIM = "SIMULATED: replace with hardware data"


# ---------------------------------------------------------------- harness emulation

def harness(port=14100, seconds=20.0, host="127.0.0.1", out=None, ready=None):
    """Listens like the Dstl harness's ASM data agent and grades every node that connects."""
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port)); srv.listen(8); srv.settimeout(0.3)
    if ready is not None:
        ready.append(srv.getsockname()[1])
    nodes, lock, end = {}, threading.Lock(), time.time() + seconds

    def serve(c, peer):
        c.settimeout(0.2); buf = b""; me = {"peer": peer, "first": None, "messages": 0, "invalid": [], "status_t": [],
                                          "detections": 0, "tasks": {}, "acks": {}, "registered": False}
        sent_tasks = False
        while time.time() < end:
            try:
                ch = c.recv(65536)
                if not ch:
                    break
                buf += ch
            except socket.timeout:
                pass
            except OSError:
                break
            msgs, buf = S.unframe(buf)
            for m in msgs:
                w = m.WhichOneof("content"); me["messages"] += 1
                me["first"] = me["first"] or w
                p = S.validate(m)
                if p:
                    me["invalid"] += ["%s: %s" % (w, x) for x in p[:2]]
                if w == "registration":
                    me["node_id"] = m.node_id; me["name"] = m.registration.name; me["registered"] = not p
                    c.sendall(S.frame(S.registration_ack(not p, p or ["Registered"], m.node_id)))
                elif w == "status_report":
                    me["status_t"].append(time.time())
                elif w == "detection_report":
                    me["detections"] += 1
                elif w == "task_ack":
                    k = m.task_ack
                    me["acks"][k.task_id] = (S.pb()["task_ack"].TaskAck.TaskStatus.Name(k.task_status).replace("TASK_STATUS_", "").lower(),
                                             list(k.reason), time.time())
            if me["registered"] and not sent_tasks:
                sent_tasks = True
                for kind, kw in (("get_status", dict(request="Get Status")), ("threshold", dict(detection_threshold="high")),
                                 ("look_at", dict(look_at=(50.8, -1.83))), ("bad_mode", dict(mode="Turbo"))):
                    msg = S.build_task(me["node_id"], **kw); me["tasks"][kind] = (msg.task.task_id, time.time())
                    c.sendall(S.frame(msg))
        with lock:
            nodes[me.get("node_id", peer)] = me
        c.close()

    threads = []
    while time.time() < end:
        try:
            c, a = srv.accept()
        except socket.timeout:
            continue
        th = threading.Thread(target=serve, args=(c, "%s:%d" % a), daemon=True); th.start(); threads.append(th)
    for th in threads:
        th.join(1.0)
    srv.close()
    report = {"simulated": True, "legend": SIM, "harness": "AeraGuard emulation of the Dstl BSI Flex 335 v2.0 test harness",
              "duration_s": seconds, "nodes": []}
    for nid, me in nodes.items():
        gaps = [b - a for a, b in zip(me["status_t"], me["status_t"][1:])]

        def ack(kind, want):
            tid = me["tasks"].get(kind, (None,))[0]
            a = me["acks"].get(tid)
            ok = a is not None and a[0] in want and (a[2] - me["tasks"][kind][1]) < 5 and (a[0] != "rejected" or a[1])
            return {"name": "Task %s answered (%s) within 5 s" % (kind.replace("_", " "), " or ".join(want)), "pass": bool(ok),
                    "detail": "no TaskAck" if a is None else "%s: %s" % (a[0], "; ".join(a[1]))}
        tests = [
            {"name": "First message is a Registration", "pass": me["first"] == "registration", "detail": me["first"]},
            {"name": "Registration accepted (mandatory fields, ICD version, task definition)", "pass": me["registered"], "detail": me.get("name", "")},
            {"name": "Every message passes the field rules", "pass": not me["invalid"], "detail": "; ".join(me["invalid"][:3])},
            {"name": "Status reports keep coming (gap under 15 s)", "pass": bool(me["status_t"]) and (not gaps or max(gaps) < 15),
             "detail": "%d reports" % len(me["status_t"])},
            ack("get_status", ["completed", "accepted"]), ack("threshold", ["accepted"]), ack("look_at", ["rejected", "accepted"]),
            ack("bad_mode", ["rejected"]),
            {"name": "Detection reports received", "pass": me["detections"] > 0, "detail": "%d" % me["detections"]},
        ]
        report["nodes"].append({"node_id": nid, "name": me.get("name", ""), "peer": me["peer"], "messages": me["messages"],
                                "tests": tests, "pass": all(t["pass"] for t in tests)})
    report["pass"] = bool(report["nodes"]) and all(n["pass"] for n in report["nodes"])
    if out:
        Path(out).write_text(json.dumps(report, indent=1))
    return report


def selfnode(host, port, seconds=15.0, site_id="hurn_test_range", sensor=None):
    """A simulated camera node: registers, sends status every 2 s and a detection a second, answers tasks."""
    sensor = sensor or {"id": "cam1", "type": "camera", "name": "Simulated camera node", "lat": 50.79902, "lon": -1.83194, "height_m": 6}
    s = socket.create_connection((host, port), timeout=5); s.settimeout(0.2)
    nid = S.node_uuid(site_id, sensor["id"])
    s.sendall(S.frame(S.build_registration(sensor, site_id)))
    end, buf, last_st, last_det, first = time.time() + seconds, b"", 0.0, 0.0, True
    while time.time() < end:
        now = time.time()
        if now - last_st > 2:
            s.sendall(S.frame(S.build_status(sensor, site_id, first=first))); first = False; last_st = now
        if now - last_det > 1:
            s.sendall(S.frame(S.build_detection({"time": now, "track": "T1", "sensor": sensor["id"], "class": "multirotor", "confidence": 0.8,
                                                 "lat": 50.7985, "lon": -1.8320, "alt_m": 25}, site_id))); last_det = now
        try:
            ch = s.recv(65536)
            if not ch:
                break
            buf += ch
        except socket.timeout:
            pass
        msgs, buf = S.unframe(buf)
        for m in msgs:
            if m.WhichOneof("content") == "task":
                k = m.task; c = k.command.WhichOneof("command") if k.HasField("command") else None
                if c == "request" and k.command.request.lower() == "get status":
                    s.sendall(S.frame(S.build_task_ack(k.task_id, "completed", ["Status sent"], nid)))
                    s.sendall(S.frame(S.build_status(sensor, site_id)))
                elif c in ("look_at", "move_to", "patrol", "follow"):
                    s.sendall(S.frame(S.build_task_ack(k.task_id, "rejected", ["Fixed sensor: %s not possible" % c], nid)))
                elif c == "mode_change" and k.command.mode_change.lower() != "default":
                    s.sendall(S.frame(S.build_task_ack(k.task_id, "rejected", ["No mode %s" % k.command.mode_change], nid)))
                else:
                    s.sendall(S.frame(S.build_task_ack(k.task_id, "accepted", ["Accepted"], nid)))
    s.close()


def harness_selftest(seconds=12.0):
    """The harness emulation graded against the simulated node (no Jetson needed)."""
    ready = []
    th = threading.Thread(target=lambda: ready.append(harness(port=0, seconds=seconds, ready=ready)), daemon=True)
    th.start()
    t0 = time.time()
    while not ready and time.time() - t0 < 5:
        time.sleep(0.05)
    selfnode("127.0.0.1", ready[0], seconds=seconds - 2)
    th.join(seconds + 5)
    return ready[-1]


# ---------------------------------------------------------------- commercial radar emulator

def radar(host, port, seconds=60.0, site=None, seed=3):
    """A commercial-style SAPIENT radar: its own node id (not our uuid5 scheme), NODE_TYPE_RADAR, a StatusReport with
    its location, range-bearing detections (range error 2 m, bearing error 1 deg) of drones crossing the site and of
    birds (clutter), 4 detections a second. Stands in for the radar or acoustic sensor not yet chosen."""
    import random
    rnd = random.Random(seed)
    site = site or {"origin": {"lat": 50.79972568363214, "lon": -1.831941627669585}}
    o = site["origin"]
    mpdl = 111320.0; mpdo = 111320.0 * math.cos(math.radians(o["lat"]))
    rx, ry = 140.0, -140.0                             # the radar stands south-east of the wall
    rl = {"lat": o["lat"] + ry / mpdl, "lon": o["lon"] + rx / mpdo}
    sensor = {"id": "RADAR-A1", "type": "radar", "name": "Simulated commercial radar", "lat": rl["lat"], "lon": rl["lon"], "height_m": 4,
              "manufacturer": "SIMULATED", "model": "Generic FMCW drone radar (simulated)", "range_m": 1000, "fov_deg": 120}
    reg = S.build_registration(sensor, "vendor-radar-site")       # vendor id scheme: not uuid5(our site)
    reg.registration.name = sensor["name"]                         # a vendor's name, not "AeraGuard ..."
    nid = reg.node_id
    s = socket.create_connection((host, port), timeout=5); s.settimeout(0.1)
    s.sendall(S.frame(reg))
    targets = [{"cls": "multirotor", "x": -300.0, "y": -250.0, "vx": 6.0, "vy": 5.0, "alt": 25.0},
               {"cls": "bird", "x": 200.0, "y": -300.0, "vx": -4.0, "vy": 3.0, "alt": 15.0}]
    end, t_last, st_last, sent, first = time.time() + seconds, time.time(), 0.0, 0, True
    while time.time() < end:
        now = time.time(); dt = now - t_last; t_last = now
        if now - st_last > 2:
            s.sendall(S.frame(S.build_status(sensor, "vendor-radar-site", first=first))); first = False; st_last = now
        for i, tg in enumerate(targets):
            if tg["cls"] == "bird":
                tg["vx"] += rnd.gauss(0, 1.5) * dt; tg["vy"] += rnd.gauss(0, 1.5) * dt
            tg["x"] += tg["vx"] * dt; tg["y"] += tg["vy"] * dt
            dx, dy = tg["x"] - rx, tg["y"] - ry
            rng_m = math.hypot(dx, dy); az = math.degrees(math.atan2(dx, dy)) % 360
            el = math.degrees(math.atan2(tg["alt"] - 4, rng_m))
            if rng_m < 1000 and rnd.random() < 0.9:
                d = {"time": now, "track": "R%d" % i, "sensor": sensor["id"], "class": tg["cls"], "confidence": 0.7 if tg["cls"] == "bird" else 0.85,
                     "azimuth_deg": (az + rnd.gauss(0, 1.0)) % 360, "elevation_deg": el + rnd.gauss(0, 1.0), "range_m": max(1.0, rng_m + rnd.gauss(0, 2.0)),
                     "azimuth_error_deg": 1.0}
                m = S.build_detection(d, "vendor-radar-site", sensor)
                m.detection_report.range_bearing.range_error = 2.0
                s.sendall(S.frame(m)); sent += 1
        try:
            s.recv(65536)
        except socket.timeout:
            pass
        except OSError:
            break
        time.sleep(0.25)
    s.close()
    return {"simulated": True, "legend": SIM, "node_id": nid, "detections_sent": sent}


# ---------------------------------------------------------------- footage

def footage(out, seconds=6.0, fps=10, seed=5):
    """Day, night and thermal clips of a drone crossing the frame, with truth per frame (labels like the dataset)."""
    import cv2
    import numpy as np
    import aeraguard_yolo as Y
    rng = np.random.default_rng(seed)
    out = Path(out); out.mkdir(parents=True, exist_ok=True)
    clips = []
    for name, modality, lighting in (("day_rgb", "rgb", "day"), ("dusk_rgb", "rgb", "dusk"), ("night_rgb", "rgb", "night"), ("night_thermal", "thermal", "night")):
        w, h = 640, 480
        vw = cv2.VideoWriter(str(out / f"{name}.mp4"), cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))
        truth = []
        n = int(seconds * fps)
        for k in range(n):
            # the drone moves across the frame at 60-140 m: render one frame with the generator, then shift it
            dist = 140 - 80 * k / n
            img, boxes = Y.render_sample(rng, w, h, modality, lighting, "drone", "medium", 30.0 + 4 * k, 10.0, dist, "centre", "trees", 1400.0)
            shift = int((k / n - 0.5) * w * 0.6)
            M = np.float32([[1, 0, shift], [0, 1, 0]])
            img = cv2.warpAffine(img, M, (w, h), borderMode=cv2.BORDER_REFLECT)
            bx = [(b[0], b[1] + shift / w, b[2], b[3], b[4]) for b in boxes]
            vw.write(img); truth.append({"frame": k, "boxes": bx})
        vw.release()
        (out / f"{name}.truth.json").write_text(json.dumps({"clip": name, "modality": modality, "lighting": lighting, "fps": fps, "frames": truth}))
        clips.append(name)
    (out / "FOOTAGE_IS_SIMULATED.txt").write_text(SIM + ": synthetic clips standing in for the February data-flight recordings.\n")
    return {"simulated": True, "legend": SIM, "clips": clips, "folder": str(out)}


def footage_check(folder, detections_csv=None, iou_min=0.3, seed=1):
    """Per clip: share of frames with the drone where a drone box was found. From a model's detections CSV
    (aeraguard_yolo / aeraguard_detector predict on the clip frames) or, without one, a SIMULATED detector whose
    hit rate falls with distance and darkness."""
    import csv
    import random
    rnd = random.Random(seed)
    folder = Path(folder)
    dets = {}
    if detections_csv and Path(detections_csv).exists():
        for r in csv.DictReader(open(detections_csv)):
            dets.setdefault((r["source"], int(r["frame"])), []).append(r)
    rows = []
    for tf in sorted(folder.glob("*.truth.json")):
        t = json.loads(tf.read_text())
        with_drone = [f for f in t["frames"] if f["boxes"]]
        hit = 0
        for f in with_drone:
            if dets:
                hit += 1 if any(d["class"] in ("multirotor", "fixed_wing", "hybrid_vtol", "drone") for d in dets.get((t["clip"], f["frame"]), [])) else 0
            else:
                bw = max(b[3] for b in f["boxes"])
                p = min(0.97, 0.35 + 6 * bw) * {"day": 1.0, "dusk": 0.9, "night": 0.6}.get(t["lighting"], 0.8) * (1.25 if t["modality"] == "thermal" else 1.0)
                hit += 1 if rnd.random() < min(0.98, p) else 0
        rows.append({"clip": t["clip"], "modality": t["modality"], "lighting": t["lighting"], "frames_with_drone": len(with_drone),
                     "detected": hit, "rate": round(hit / max(1, len(with_drone)), 3)})
    day = [r for r in rows if r["lighting"] != "night"]; night = [r for r in rows if r["lighting"] == "night"]
    return {"simulated": not dets, "detector": "model detections" if dets else "SIMULATED detector", "legend": SIM, "clips": rows,
            "day_rate": round(sum(r["detected"] for r in day) / max(1, sum(r["frames_with_drone"] for r in day)), 3),
            "night_rate": round(sum(r["detected"] for r in night) / max(1, sum(r["frames_with_drone"] for r in night)), 3)}


# ---------------------------------------------------------------- Isaac-format output

def isaac(out, frames=12, seed=7):
    """Replicator BasicWriter-format files (rgb_<n>.png, bounding_box_2d_tight_<n>.npy + labels JSON) and our meta JSON,
    drawn with the OpenCV generator: lets the Isaac import be tried before Isaac Sim has run."""
    import cv2
    import numpy as np
    import aeraguard_yolo as Y
    from aeraguard_classes import CLASSES
    rng = np.random.default_rng(seed)
    out = Path(out); cam = out / "RenderProduct_cam1"; cam.mkdir(parents=True, exist_ok=True)
    dt = np.dtype([("semanticId", "<u4"), ("x_min", "<i4"), ("y_min", "<i4"), ("x_max", "<i4"), ("y_max", "<i4"), ("occlusionRatio", "<f4")])
    airframes = ["medium", "fixed_wing", "hybrid_vtol", "small"]
    for n in range(frames):
        af = airframes[n % len(airframes)]; obj = "bird" if n % 5 == 4 else "drone"
        d = float(rng.uniform(25, 120)); el = float(rng.uniform(0, 30)); lighting = ["day", "overcast", "dusk", "backlit"][n % 4]
        img, boxes = Y.render_sample(rng, 640, 360, "rgb", lighting, obj, af, float(rng.uniform(0, 360)), el, d, "centre", "trees", 1400.0,
                                     payload=(obj == "drone" and af in ("medium", "small") and n % 3 == 0))
        cv2.imwrite(str(cam / f"rgb_{n:04d}.png"), img)
        arr = np.array([(i, int((b[1] - b[3] / 2) * 640), int((b[2] - b[4] / 2) * 360), int((b[1] + b[3] / 2) * 640), int((b[2] + b[4] / 2) * 360), 0.0)
                        for i, b in enumerate(boxes)], dtype=dt)
        np.save(cam / f"bounding_box_2d_tight_{n:04d}.npy", arr)
        (cam / f"bounding_box_2d_tight_labels_{n:04d}.json").write_text(json.dumps({str(i): {"class": CLASSES[b[0]]} for i, b in enumerate(boxes)}))
        (out / f"aeraguard_meta_{n:04d}.json").write_text(json.dumps({"camera": "cam1", "lighting": lighting, "simulated": True,
                                                                     "objects": [{"class": CLASSES[boxes[0][0]] if boxes else "none", "distance_m": round(d, 1), "elevation_deg": round(el, 1)}]}))
    (out / "ISAAC_OUTPUT_IS_SIMULATED.txt").write_text(SIM + ": drawn with the OpenCV generator in Isaac Sim's file format, not rendered by Isaac Sim.\n")
    return {"simulated": True, "legend": SIM, "frames": frames, "folder": str(out)}
