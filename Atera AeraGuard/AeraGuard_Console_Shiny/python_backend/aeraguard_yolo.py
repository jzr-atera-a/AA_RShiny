#!/usr/bin/env python3
"""
aeraguard_yolo.py -- AeraGuard detector lab backend (called by the R Shiny console).

Supervised learning of a drone / bird detector for daylight and thermal cameras,
with every image tagged by its conditions (modality, lighting, view angle,
elevation, distance, position in frame, source) so the model can be evaluated
condition by condition, as the M1 deliverable asks.

Subcommands (all print one JSON object on the last line of stdout):
  check                         Python, OpenCV, Ultralytics, Torch, GPU
  synth    --out DIR ...        synthetic daylight + thermal images with YOLO labels
  import-antiuav --src DIR --out DIR   Anti-UAV (RGB-T) videos + JSON labels -> frames
  import-yolo    --src DIR --out DIR   any YOLO-format dataset (images/ + labels/)
  import-isaac   --src DIR --out DIR   Isaac Sim Replicator output of isaac/aeraguard_isaac_scene.py
  migrate-classes --root DIR           pre-1.8.0 dataset (drone, bird) -> 1.8.0 classes
  frames   --video F --out DIR  extract frames from a video for labelling
  build    --root DIR           manifest -> train/val/test splits + data.yaml
  train    --data YAML ...      Ultralytics training, progress in <project>/<name>/progress.json
  evaluate --model PT --root DIR  metrics overall and per condition -> CSV
  predict  --model PT --source PATH  detections CSV + annotated images
  export   --model PT --format onnx  for the Jetson (TensorRT build happens on the Jetson)

Dataset layout (one folder per dataset, the console's "dataset root"):
  <root>/images/<id>.jpg   <root>/labels/<id>.txt   <root>/manifest.csv
  manifest columns: id,image,source,modality,lighting,angle_deg,elevation_deg,
                    distance_m,position,object,split
Classes (1.8.0, aeraguard_classes.py): 0 multirotor, 1 fixed_wing, 2 hybrid_vtol, 3 bird, 4 payload. A dataset
carries its names in classes.json; one without it is a pre-1.8.0 dataset (0 drone, 1 bird) until migrate-classes.

Licence: Ultralytics YOLO is AGPL-3.0. This lab uses it for research comparisons only; the detector delivered to the
nodes is trained with aeraguard_detector.py (torchvision, BSD-3-Clause) unless an Ultralytics licence is bought.
"""
import argparse, csv, json, math, os, random, shutil, sys, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from aeraguard_classes import AIRFRAME_CLASS, CLASSES, LEGACY, LEGACY_TO_V2, dataset_names, write_names, yaml_names  # noqa: E402
import sys
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass
MANIFEST_FIELDS = ["id", "image", "source", "modality", "lighting", "angle_deg", "elevation_deg",
                   "distance_m", "position", "object", "split"]
LIGHTINGS = ["day", "overcast", "dusk", "backlit", "night"]
MODALITIES = ["rgb", "thermal"]


def out(obj):
    print(json.dumps(obj, default=str))
    sys.stdout.flush()


def need_cv():
    try:
        import cv2, numpy as np  # noqa
        return cv2, np
    except ImportError as e:
        out({"ok": False, "error": f"OpenCV/NumPy missing: {e}. pip install -r python_backend/requirements.txt"})
        sys.exit(1)


# --------------------------------------------------------------------- check
def cmd_check(a):
    info = {"ok": True, "python": sys.version.split()[0], "executable": sys.executable}
    for mod in ["numpy", "cv2", "ultralytics", "torch", "yaml"]:
        try:
            m = __import__(mod)
            info[mod] = getattr(m, "__version__", "installed")
        except Exception:
            info[mod] = None
    try:
        import torch
        info["cuda"] = bool(torch.cuda.is_available())
        info["device"] = torch.cuda.get_device_name(0) if info["cuda"] else "cpu"
    except Exception:
        info["cuda"] = False
        info["device"] = "cpu"
    info["ok"] = info["cv2"] is not None and info["numpy"] is not None
    info["can_train"] = info["ultralytics"] is not None and info["torch"] is not None
    out(info)


# --------------------------------------------------------------------- manifest
def read_manifest(root):
    p = Path(root) / "manifest.csv"
    if not p.exists():
        return []
    with open(p, newline="") as f:
        return list(csv.DictReader(f))


def write_manifest(root, rows):
    p = Path(root) / "manifest.csv"
    with open(p, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=MANIFEST_FIELDS)
        w.writeheader()
        for r in rows:
            w.writerow({k: r.get(k, "") for k in MANIFEST_FIELDS})


def append_manifest(root, new_rows):
    rows = read_manifest(root)
    seen = {r["id"] for r in rows}
    rows += [r for r in new_rows if r["id"] not in seen]
    write_manifest(root, rows)
    return len(rows)


# --------------------------------------------------------------------- synthetic renderer
def _rot(yaw, pitch, roll):
    import numpy as np
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cr, sr = math.cos(roll), math.sin(roll)
    rz = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    rx = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
    ry = np.array([[cr, 0, sr], [0, 1, 0], [-sr, 0, cr]])
    return rx @ ry @ rz


def _quad_parts(kind):
    """3D parts of an airframe in metres: list of (name, points Nx3, heat 0..1)."""
    import numpy as np
    parts = []
    if kind == "fixed_wing":
        body = np.array([[-0.5, 0, 0], [0.6, 0, 0]])
        wing = np.array([[0.05, -0.9, 0], [0.15, -0.9, 0], [0.2, 0.9, 0], [0.05, 0.9, 0]])
        tail = np.array([[-0.5, -0.25, 0], [-0.4, -0.25, 0], [-0.4, 0.25, 0], [-0.5, 0.25, 0]])
        parts += [("body", body, 0.55), ("wing", wing, 0.35), ("tail", tail, 0.3), ("motor", np.array([[0.62, 0, 0]]), 1.0)]
        return parts
    if kind == "hybrid_vtol":
        # fixed wing plus four lift rotors on two booms under the wing (quad-plane), pusher motor at the tail
        body = np.array([[-0.55, 0, 0], [0.55, 0, 0]])
        wing = np.array([[0.0, -1.0, 0], [0.12, -1.0, 0], [0.18, 1.0, 0], [0.0, 1.0, 0]])
        tail = np.array([[-0.55, -0.25, 0], [-0.45, -0.25, 0], [-0.45, 0.25, 0], [-0.55, 0.25, 0]])
        parts += [("body", body, 0.55), ("wing", wing, 0.35), ("tail", tail, 0.3), ("motor", np.array([[-0.58, 0, 0]]), 1.0)]
        for side in (-0.45, 0.45):
            boom = np.array([[-0.45, side, -0.02], [0.45, side, -0.02]])
            parts.append(("arm", boom, 0.45))
            for bx in (-0.45, 0.45):
                tip = np.array([bx, side, -0.02])
                circ = np.array([[bx + 0.16 * math.cos(t), side + 0.16 * math.sin(t), 0.0] for t in np.linspace(0, 2 * math.pi, 16)])
                parts += [("rotor", circ, 0.25), ("motor", np.array([tip]), 1.0)]
        return parts
    span = {"small": 0.12, "medium": 0.22, "large": 0.35}.get(kind, 0.22)
    body = np.array([[-span * 0.35, -span * 0.2, 0], [span * 0.35, -span * 0.2, 0], [span * 0.35, span * 0.2, 0], [-span * 0.35, span * 0.2, 0]])
    parts.append(("body", body, 0.6))
    for sx, sy_ in [(1, 1), (1, -1), (-1, 1), (-1, -1)]:
        tip = np.array([sx * span, sy_ * span, 0.0])
        parts.append(("arm", np.array([[0, 0, 0], tip]), 0.45))
        circ = np.array([[tip[0] + span * 0.42 * math.cos(t), tip[1] + span * 0.42 * math.sin(t), 0.02] for t in np.linspace(0, 2 * math.pi, 16)])
        parts.append(("rotor", circ, 0.25))
        parts.append(("motor", np.array([tip]), 1.0))
    parts.append(("battery", body * 0.6 + np.array([0, 0, -0.03]), 0.8))
    return parts


def _project(pts, R, dist_m, focal_px, cx, cy):
    import numpy as np
    p = (R @ pts.T).T
    z = dist_m + p[:, 0]  # weak perspective: depth along the line of sight
    u = cx + focal_px * p[:, 1] / z
    v = cy - focal_px * p[:, 2] / z
    return np.stack([u, v], 1)


def _sky(np, cv2, w, h, lighting, modality, rng):
    if modality == "thermal":
        base = {"day": 40, "overcast": 55, "dusk": 45, "backlit": 50, "night": 25}[lighting]
        img = np.full((h, w), base, np.float32)
        img += np.linspace(8, -8, h, dtype=np.float32)[:, None]
        return img
    top = {"day": (235, 190, 130), "overcast": (200, 200, 195), "dusk": (150, 110, 160), "backlit": (245, 225, 200), "night": (35, 22, 15)}[lighting]
    bot = {"day": (250, 225, 190), "overcast": (215, 215, 212), "dusk": (110, 140, 235), "backlit": (250, 245, 235), "night": (60, 40, 25)}[lighting]
    t = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    img = (np.array(top, np.float32) * (1 - t) + np.array(bot, np.float32) * t) * np.ones((1, w, 1), np.float32)
    if lighting in ("overcast", "day"):
        clouds = cv2.GaussianBlur(rng.random((h // 8, w // 8)).astype(np.float32), (0, 0), 2)
        clouds = cv2.resize(clouds, (w, h))
        img += ((clouds - 0.5) * (60 if lighting == "overcast" else 35))[:, :, None]
    if lighting == "backlit":
        sx, sy = int(w * rng.uniform(0.2, 0.8)), int(h * rng.uniform(0.05, 0.3))
        yy, xx = np.mgrid[0:h, 0:w]
        glare = np.exp(-((xx - sx) ** 2 + (yy - sy) ** 2) / (2 * (w * 0.12) ** 2)).astype(np.float32)
        img += glare[:, :, None] * 90
    return img


def _ground(np, cv2, img, lighting, modality, rng, kind):
    """Tree line, buildings or a prison wall along the bottom."""
    h, w = img.shape[:2]
    top = int(h * rng.uniform(0.72, 0.9))
    mask = np.zeros((h, w), np.uint8)
    if kind == "wall":
        cv2.rectangle(mask, (0, top), (w, h), 255, -1)
        for x in range(0, w, int(w * 0.18)):
            cv2.rectangle(mask, (x, top - int(h * 0.06)), (x + int(w * 0.05), top), 255, -1)
    elif kind == "buildings":
        x = 0
        while x < w:
            bw = int(w * rng.uniform(0.06, 0.18)); bh = int(h * rng.uniform(0.05, 0.22))
            cv2.rectangle(mask, (x, top - bh), (x + bw, h), 255, -1); x += bw
    else:
        pts = [(0, h)] + [(x, top - int(h * 0.08 * abs(math.sin(x / (w * 0.05)) + rng.uniform(0, 0.6)))) for x in range(0, w + 20, 20)] + [(w, h)]
        cv2.fillPoly(mask, [np.array(pts, np.int32)], 255)
    m = mask > 0
    if modality == "thermal":
        val = {"day": 120, "overcast": 95, "dusk": 105, "backlit": 115, "night": 70}[lighting]
        img[m] = val + rng.normal(0, 6, m.sum())
    else:
        col = {"day": (60, 85, 55), "overcast": (70, 80, 70), "dusk": (40, 40, 50), "backlit": (25, 25, 25), "night": (10, 10, 12)}[lighting]
        if kind != "trees":
            col = tuple(c + 40 for c in col)
        img[m] = np.array(col, np.float32) + rng.normal(0, 8, (m.sum(), 3))
    return img


def _draw_bird(np, cv2, layer, centre, size, angle, flap):
    x, y = centre
    s = size
    pts = np.array([[x - s, y - s * flap], [x - s * 0.3, y], [x, y + s * 0.12], [x + s * 0.3, y], [x + s, y - s * flap]], np.float32)
    rot = cv2.getRotationMatrix2D((float(x), float(y)), angle, 1.0)
    pts = (np.hstack([pts, np.ones((5, 1))]) @ rot.T).astype(np.int32)
    cv2.polylines(layer, [pts], False, 1.0, max(1, int(s * 0.18)), cv2.LINE_AA)
    cv2.ellipse(layer, (int(x), int(y)), (max(1, int(s * 0.28)), max(1, int(s * 0.12))), angle, 0, 360, 1.0, -1, cv2.LINE_AA)


def render_sample(rng, w, h, modality, lighting, obj, airframe, angle_deg, elev_deg, dist_m, position, ground, focal_px, payload=False):
    """Returns (image uint8, list of YOLO boxes (cls, cx, cy, bw, bh) normalised). Classes: aeraguard_classes.
    payload: a package hangs under the drone on a line (its own box, class payload)."""
    cv2, np = need_cv()
    img = _sky(np, cv2, w, h, lighting, modality, rng)
    if ground != "none":
        img = _ground(np, cv2, img, lighting, modality, rng, ground)
    if modality == "rgb" and img.ndim == 2:
        img = np.repeat(img[:, :, None], 3, 2)
    # position in frame (centre, edge, corner, low near the skyline)
    px = {"centre": 0.5, "edge": rng.choice([0.12, 0.88]), "corner": rng.choice([0.1, 0.9]), "low": rng.uniform(0.3, 0.7)}[position]
    py = {"centre": 0.45, "edge": rng.uniform(0.3, 0.6), "corner": rng.choice([0.12, 0.7]), "low": 0.68}[position]
    cx, cy = px * w + rng.normal(0, w * 0.02), py * h + rng.normal(0, h * 0.02)
    layer = np.zeros((h, w), np.float32)
    heat = np.zeros((h, w), np.float32)
    if obj == "drone":
        # yaw about the vertical, a little bank, then tilt by the camera's elevation
        # (a camera looking up at 30 deg sees the underside at 30 deg)
        R = _rot(math.radians(angle_deg), math.radians(rng.uniform(-12, 12)), math.radians(elev_deg))
        allpts = []
        for name, pts, hv in _quad_parts(airframe):
            uv = _project(pts, R, dist_m, focal_px, cx, cy)
            allpts.append(uv)
            th = max(1, int(round(focal_px * 0.012 / dist_m)))
            ip = uv.astype(np.int32)
            if name in ("body", "battery", "wing", "tail") and len(ip) >= 3:
                cv2.fillPoly(layer, [ip], 1.0, cv2.LINE_AA); cv2.fillPoly(heat, [ip], hv, cv2.LINE_AA)
            elif name == "rotor":
                cv2.polylines(layer, [ip], True, 0.35, 1, cv2.LINE_AA)
            elif name == "motor":
                r = max(1, int(round(focal_px * 0.025 / dist_m)))
                for p in ip:
                    cv2.circle(layer, tuple(int(v) for v in p), r, 1.0, -1, cv2.LINE_AA); cv2.circle(heat, tuple(int(v) for v in p), r, 1.0, -1, cv2.LINE_AA)
            else:
                cv2.polylines(layer, [ip], False, 1.0, th, cv2.LINE_AA); cv2.polylines(heat, [ip], False, hv, th, cv2.LINE_AA)
        allp = np.vstack(allpts)
        x0, y0 = allp.min(0); x1, y1 = allp.max(0)
        cls = AIRFRAME_CLASS.get(airframe, 0)
        pbox = None
        if payload:
            # a package on a line 0.3 to 0.9 m under the drone (in the drone's own frame, then the same view)
            drop = rng.uniform(0.3, 0.9); sz = rng.uniform(0.08, 0.22)
            line = np.array([[0, 0, -0.03], [0, 0, -drop]])
            box3 = np.array([[-sz, -sz, -drop], [sz, -sz, -drop], [sz, sz, -drop - 1.2 * sz], [-sz, sz, -drop - 1.2 * sz]])
            Rp = _rot(math.radians(angle_deg), 0.0, math.radians(elev_deg))
            luv = _project(line, Rp, dist_m, focal_px, cx, cy).astype(np.int32)
            buv = _project(box3, Rp, dist_m, focal_px, cx, cy)
            cv2.polylines(layer, [luv], False, 0.8, 1, cv2.LINE_AA)
            cv2.fillPoly(layer, [buv.astype(np.int32)], 1.0, cv2.LINE_AA); cv2.fillPoly(heat, [buv.astype(np.int32)], 0.4, cv2.LINE_AA)
            px0, py0 = buv.min(0); px1, py1 = buv.max(0)
            pbox = (px0, py0, px1, py1)
    else:
        size = focal_px * rng.uniform(0.25, 0.5) / dist_m
        _draw_bird(np, cv2, layer, (cx, cy), size, rng.uniform(-30, 30), rng.uniform(-0.5, 0.6))
        heat = layer * 0.55  # birds are warm but have no hot motors
        x0, y0, x1, y1 = cx - size, cy - size * 0.7, cx + size, cy + size * 0.5
        cls = CLASSES.index("bird")
        pbox = None
    if modality == "thermal":
        crossover = lighting in ("day", "backlit") and rng.random() < 0.15  # thermal crossover: object close to background
        gain = 25 if crossover else 140
        img = np.clip(img + heat * gain + layer * 15, 0, 255)
        # Boson / Lepton-like: low resolution, blur, fixed-pattern and temporal noise, white-hot
        lw, lh = 256, 192
        small = cv2.resize(img, (lw, lh), interpolation=cv2.INTER_AREA)
        small = cv2.GaussianBlur(small, (0, 0), 0.7) + rng.normal(0, 2.5, small.shape) + np.tile(rng.normal(0, 1.2, (1, lw)), (lh, 1))
        img = cv2.resize(np.clip(small, 0, 255), (w, h), interpolation=cv2.INTER_LINEAR)
        img = np.repeat(img[:, :, None], 3, 2)
    else:
        dark = {"day": (35, 35, 35), "overcast": (55, 55, 55), "dusk": (25, 25, 30), "backlit": (15, 15, 15), "night": (8, 8, 8)}[lighting]
        alpha = np.clip(layer, 0, 1)[:, :, None]
        img = img * (1 - alpha) + np.array(dark, np.float32) * alpha
        if lighting == "night":
            # navigation LEDs are often the only cue at night
            if obj == "drone" and rng.random() < 0.7:
                for _ in range(2):
                    p = (int(rng.uniform(x0, x1)), int(rng.uniform(y0, y1)))
                    cv2.circle(img, p, 2, (60, 60, 255) if rng.random() < 0.5 else (60, 255, 60), -1, cv2.LINE_AA)
            img += rng.normal(0, 9, img.shape)
        else:
            img += rng.normal(0, 3, img.shape)
        if rng.random() < 0.25:  # motion blur
            k = int(rng.integers(3, 8)); ker = np.zeros((k, k), np.float32); ker[k // 2, :] = 1.0 / k
            img = cv2.filter2D(img, -1, ker)
    img = np.clip(img, 0, 255).astype(np.uint8)
    x0, x1 = max(0, x0 - 1), min(w - 1, x1 + 1)
    y0, y1 = max(0, y0 - 1), min(h - 1, y1 + 1)
    boxes = []
    if x1 - x0 >= 2 and y1 - y0 >= 2:
        boxes.append((cls, (x0 + x1) / 2 / w, (y0 + y1) / 2 / h, (x1 - x0) / w, (y1 - y0) / h))
    if pbox is not None:
        a0, b0 = max(0, pbox[0] - 1), max(0, pbox[1] - 1)
        a1, b1 = min(w - 1, pbox[2] + 1), min(h - 1, pbox[3] + 1)
        if a1 - a0 >= 2 and b1 - b0 >= 2:      # too small to see = not labelled (the detector cannot be asked to find it)
            boxes.append((CLASSES.index("payload"), (a0 + a1) / 2 / w, (b0 + b1) / 2 / h, (a1 - a0) / w, (b1 - b0) / h))
    return img, boxes


def cmd_synth(a):
    cv2, np = need_cv()
    rng = np.random.default_rng(a.seed)
    root = Path(a.out); (root / "images").mkdir(parents=True, exist_ok=True); (root / "labels").mkdir(parents=True, exist_ok=True)
    if dataset_names(root) != CLASSES:
        if (root / "manifest.csv").exists() and not (root / "classes.json").exists():
            out({"ok": False, "error": "This folder holds a pre-1.8.0 dataset (drone, bird): run migrate-classes on it first, or choose a new folder."}); return
        write_names(root)
    modalities = a.modalities.split(","); lightings = a.lightings.split(",")
    airframes = a.airframes.split(","); positions = a.positions.split(","); grounds = ["trees", "buildings", "wall", "none"]
    rows = []
    t0 = time.time()
    for i in range(a.n):
        modality = modalities[i % len(modalities)]
        lighting = lightings[(i // len(modalities)) % len(lightings)]
        obj = "bird" if rng.random() < a.bird_share else "drone"
        airframe = str(rng.choice(airframes))
        angle = float(rng.uniform(0, 360)); elev = float(rng.uniform(a.elev_min, a.elev_max))
        dist = float(math.exp(rng.uniform(math.log(a.dist_min), math.log(a.dist_max))))
        position = str(rng.choice(positions)); ground = str(rng.choice(grounds))
        payload = obj == "drone" and AIRFRAME_CLASS.get(airframe, 0) in (0, 2) and rng.random() < a.payload_share
        img, boxes = render_sample(rng, a.width, a.height, modality, lighting, obj, airframe, angle, elev, dist, position, ground, a.focal_px,
                                   payload=payload)
        sid = f"syn_{a.seed}_{i:06d}"
        cv2.imwrite(str(root / "images" / f"{sid}.jpg"), img, [cv2.IMWRITE_JPEG_QUALITY, 92])
        with open(root / "labels" / f"{sid}.txt", "w") as f:
            for b in boxes:
                f.write(f"{b[0]} {b[1]:.6f} {b[2]:.6f} {b[3]:.6f} {b[4]:.6f}\n")
        rows.append({"id": sid, "image": f"images/{sid}.jpg", "source": "synthetic", "modality": modality, "lighting": lighting,
                     "angle_deg": round(angle, 1), "elevation_deg": round(elev, 1), "distance_m": round(dist, 1),
                     "position": position, "object": "+".join(sorted(set(CLASSES[b[0]] for b in boxes))) or "none", "split": ""})
        if a.progress and (i + 1) % 25 == 0:
            Path(a.progress).write_text(json.dumps({"done": i + 1, "total": a.n, "seconds": round(time.time() - t0, 1)}))
    total = append_manifest(root, rows)
    out({"ok": True, "made": len(rows), "manifest_rows": total, "root": str(root), "seconds": round(time.time() - t0, 1)})


# --------------------------------------------------------------------- importers
def cmd_import_antiuav(a):
    """Anti-UAV (Jiang et al.): <seq>/visible.mp4 + visible.json, infrared.mp4 + infrared.json,
    JSON {"exist":[0/1...], "gt_rect":[[x,y,w,h]...]}. Takes every --step-th frame."""
    cv2, np = need_cv()
    src, root = Path(a.src), Path(a.out)
    (root / "images").mkdir(parents=True, exist_ok=True); (root / "labels").mkdir(parents=True, exist_ok=True)
    if not (root / "classes.json").exists():
        write_names(root)
    rows = []
    for seq in sorted(p for p in src.iterdir() if p.is_dir()):
        for stem, modality in [("visible", "rgb"), ("infrared", "thermal")]:
            vid, lab = seq / f"{stem}.mp4", seq / f"{stem}.json"
            if not (vid.exists() and lab.exists()):
                continue
            meta = json.loads(lab.read_text())
            exist, rects = meta.get("exist", []), meta.get("gt_rect", [])
            cap = cv2.VideoCapture(str(vid)); k = 0
            while True:
                ok, frame = cap.read()
                if not ok:
                    break
                if k % a.step == 0 and k < len(rects):
                    h, w = frame.shape[:2]
                    sid = f"auv_{seq.name}_{stem}_{k:05d}"
                    cv2.imwrite(str(root / "images" / f"{sid}.jpg"), frame)
                    r = rects[k] if isinstance(rects[k], list) else []
                    has = bool(exist[k]) if k < len(exist) else len(r) == 4
                    with open(root / "labels" / f"{sid}.txt", "w") as f:
                        if has and len(r) == 4 and r[2] > 0 and r[3] > 0:
                            f.write(f"0 {(r[0] + r[2] / 2) / w:.6f} {(r[1] + r[3] / 2) / h:.6f} {r[2] / w:.6f} {r[3] / h:.6f}\n")
                    rows.append({"id": sid, "image": f"images/{sid}.jpg", "source": f"anti-uav:{seq.name}", "modality": modality,
                                 "lighting": a.lighting, "angle_deg": "", "elevation_deg": "", "distance_m": "", "position": "",
                                 "object": "multirotor" if has else "none", "split": ""})
                k += 1
            cap.release()
    total = append_manifest(root, rows)
    out({"ok": True, "made": len(rows), "manifest_rows": total})


def cmd_import_yolo(a):
    """Any YOLO-format dataset: images and labels side by side (images/x.jpg + labels/x.txt),
    searched recursively. --class-map 'src:dst,...' maps source classes to ours (0 multirotor, 1 fixed_wing,
    2 hybrid_vtol, 3 bird, 4 payload); unmapped classes are dropped. A dataset labelled only "drone" maps to 0 and
    must be relabelled where it shows fixed-wing drones (Needs revision in the console)."""
    cv2, np = need_cv()
    src, root = Path(a.src), Path(a.out)
    (root / "images").mkdir(parents=True, exist_ok=True); (root / "labels").mkdir(parents=True, exist_ok=True)
    if not (root / "classes.json").exists():
        write_names(root)
    names = dataset_names(root)
    cmap = {int(k): int(v) for k, v in (p.split(":") for p in a.class_map.split(","))} if a.class_map else {0: 0}
    rows = []
    for img in sorted(src.rglob("*")):
        if img.suffix.lower() not in (".jpg", ".jpeg", ".png", ".bmp"):
            continue
        lab = Path(str(img.with_suffix(".txt")).replace(f"{os.sep}images{os.sep}", f"{os.sep}labels{os.sep}"))
        if not lab.exists():
            continue
        sid = f"{a.prefix}_{len(rows):06d}"
        shutil.copy(img, root / "images" / f"{sid}{img.suffix.lower()}")
        kept, objs = [], set()
        for line in lab.read_text().splitlines():
            parts = line.split()
            if len(parts) >= 5 and int(float(parts[0])) in cmap:
                c = cmap[int(float(parts[0]))]; kept.append(" ".join([str(c)] + parts[1:5])); objs.add(names[c])
        (root / "labels" / f"{sid}.txt").write_text("\n".join(kept) + ("\n" if kept else ""))
        rows.append({"id": sid, "image": f"images/{sid}{img.suffix.lower()}", "source": a.prefix, "modality": a.modality,
                     "lighting": a.lighting, "angle_deg": "", "elevation_deg": "", "distance_m": "", "position": "",
                     "object": "+".join(sorted(objs)) or "none", "split": ""})
    total = append_manifest(root, rows)
    out({"ok": True, "made": len(rows), "manifest_rows": total})


def cmd_import_isaac(a):
    """Isaac Sim / Replicator BasicWriter output (aeraguard_isaac_scene.py): rgb_<n>.png with
    bounding_box_2d_tight_<n>.npy (fields semanticId, x_min, y_min, x_max, y_max, occlusionRatio) and
    bounding_box_2d_tight_labels_<n>.json ({id: {"class": name}}), one folder per camera, plus our
    aeraguard_meta_<n>.json (camera, lighting, object distances) at the top. Walls, ground and lines are not objects;
    boxes more than --max-occlusion hidden are dropped."""
    cv2, np = need_cv()
    src, root = Path(a.src), Path(a.out)
    (root / "images").mkdir(parents=True, exist_ok=True); (root / "labels").mkdir(parents=True, exist_ok=True)
    if not (root / "classes.json").exists():
        write_names(root)
    names = dataset_names(root)
    if names != CLASSES:
        out({"ok": False, "error": "The target dataset uses the pre-1.8.0 classes: migrate it first or choose another."}); return
    rows, dropped = [], 0
    for rgb in sorted(src.rglob("rgb_*.png")):
        n = rgb.stem.split("_")[-1]
        npy = rgb.with_name(f"bounding_box_2d_tight_{n}.npy")
        labf = rgb.with_name(f"bounding_box_2d_tight_labels_{n}.json")
        img = cv2.imread(str(rgb))
        if img is None:
            continue
        h, w = img.shape[:2]
        lines, objs = [], set()
        if npy.exists() and labf.exists():
            arr = np.load(npy, allow_pickle=True)
            lab = json.loads(labf.read_text())
            for b in arr:
                cls = (lab.get(str(int(b["semanticId"]))) or {}).get("class", "")
                cls = cls.split(",")[0].strip().lower()
                if cls not in names:
                    continue
                if "occlusionRatio" in arr.dtype.names and float(b["occlusionRatio"]) > a.max_occlusion:
                    dropped += 1; continue
                x0, y0, x1, y1 = (max(0.0, float(b["x_min"])), max(0.0, float(b["y_min"])), min(w - 1.0, float(b["x_max"])), min(h - 1.0, float(b["y_max"])))
                if x1 - x0 < 2 or y1 - y0 < 2:
                    dropped += 1; continue
                c = names.index(cls)
                lines.append(f"{c} {(x0 + x1) / 2 / w:.6f} {(y0 + y1) / 2 / h:.6f} {(x1 - x0) / w:.6f} {(y1 - y0) / h:.6f}")
                objs.add(cls)
        meta_p = src / f"aeraguard_meta_{n}.json"
        meta = json.loads(meta_p.read_text()) if meta_p.exists() else {}
        drones = [o for o in meta.get("objects", []) if o.get("class") in ("multirotor", "fixed_wing", "hybrid_vtol")]
        near = min(drones, key=lambda o: o["distance_m"]) if drones else {}
        cam = rgb.parent.name if rgb.parent != src else meta.get("camera", "")
        sid = f"isaac_{a.prefix}_{cam}_{n}".replace(" ", "_")
        cv2.imwrite(str(root / "images" / f"{sid}.jpg"), img, [cv2.IMWRITE_JPEG_QUALITY, 92])
        (root / "labels" / f"{sid}.txt").write_text("\n".join(lines) + ("\n" if lines else ""))
        rows.append({"id": sid, "image": f"images/{sid}.jpg", "source": f"isaac:{a.prefix}", "modality": "rgb",
                     "lighting": meta.get("lighting", a.lighting), "angle_deg": "", "elevation_deg": near.get("elevation_deg", ""),
                     "distance_m": near.get("distance_m", ""), "position": "", "object": "+".join(sorted(objs)) or "none", "split": ""})
    total = append_manifest(root, rows)
    out({"ok": True, "made": len(rows), "manifest_rows": total, "boxes_dropped": dropped})


def cmd_migrate_classes(a):
    """Pre-1.8.0 dataset (0 drone, 1 bird) -> 1.8.0 classes: drone -> multirotor, bird -> bird. Labels are rewritten in
    place (a copy of each old label file is kept as .txt.v1); classes.json is written."""
    root = Path(a.root)
    if (root / "classes.json").exists():
        out({"ok": True, "migrated": 0, "note": "already on the 1.8.0 classes"}); return
    n = 0
    for lab in (root / "labels").glob("*.txt"):
        lines = lab.read_text().splitlines()
        new = []
        for line in lines:
            parts = line.split()
            if len(parts) >= 5:
                new.append(" ".join([str(LEGACY_TO_V2.get(int(float(parts[0])), 0))] + parts[1:5]))
        shutil.copy(lab, str(lab) + ".v1")
        lab.write_text("\n".join(new) + ("\n" if new else ""))
        n += 1
    rows = read_manifest(root)
    for r in rows:
        r["object"] = "+".join("multirotor" if o == "drone" else o for o in (r.get("object") or "").split("+"))
    if rows:
        write_manifest(root, rows)
    write_names(root)
    out({"ok": True, "migrated": n, "note": "drone -> multirotor: relabel any fixed-wing or hybrid VTOL drones and payloads by hand"})


def cmd_frames(a):
    cv2, np = need_cv()
    root = Path(a.out); (root / "images").mkdir(parents=True, exist_ok=True); (root / "labels").mkdir(parents=True, exist_ok=True)
    cap = cv2.VideoCapture(a.video)
    fps = cap.get(cv2.CAP_PROP_FPS) or 25
    step = max(1, int(round(fps * a.every_s)))
    rows, k = [], 0
    stem = Path(a.video).stem
    while True:
        ok, frame = cap.read()
        if not ok:
            break
        if k % step == 0:
            sid = f"vid_{stem}_{k:06d}"
            cv2.imwrite(str(root / "images" / f"{sid}.jpg"), frame)
            (root / "labels" / f"{sid}.txt").touch()
            rows.append({"id": sid, "image": f"images/{sid}.jpg", "source": f"video:{stem}", "modality": a.modality, "lighting": a.lighting,
                         "angle_deg": "", "elevation_deg": "", "distance_m": "", "position": "", "object": "unlabelled", "split": ""})
        k += 1
    total = append_manifest(root, rows)
    out({"ok": True, "made": len(rows), "manifest_rows": total})


# --------------------------------------------------------------------- build splits
def cmd_build(a):
    root = Path(a.root).resolve()
    rows = [r for r in read_manifest(root) if r.get("object") != "unlabelled"]
    rnd = random.Random(a.seed)
    # Stratify by modality x lighting so every condition appears in every split.
    groups = {}
    for r in rows:
        groups.setdefault((r["modality"], r["lighting"]), []).append(r)
    for g in groups.values():
        rnd.shuffle(g)
        n = len(g); nv = max(1, int(n * a.val)) if n >= 3 else 0; nt = max(1, int(n * a.test)) if n >= 5 else 0
        for i, r in enumerate(g):
            r["split"] = "val" if i < nv else "test" if i < nv + nt else "train"
    by_id = {r["id"]: r for r in rows}
    allrows = read_manifest(root)
    for r in allrows:
        if r["id"] in by_id:
            r["split"] = by_id[r["id"]]["split"]
    write_manifest(root, allrows)
    for s in ("train", "val", "test"):
        with open(root / f"{s}.txt", "w") as f:
            for r in rows:
                if r["split"] == s:
                    f.write(str(root / r["image"]) + "\n")
    yaml_txt = f"path: {root}\ntrain: {root / 'train.txt'}\nval: {root / 'val.txt'}\ntest: {root / 'test.txt'}\n" + yaml_names(dataset_names(root))
    (root / "data.yaml").write_text(yaml_txt)
    counts = {s: sum(1 for r in rows if r["split"] == s) for s in ("train", "val", "test")}
    out({"ok": True, "data_yaml": str(root / "data.yaml"), "counts": counts, "conditions": len(groups)})


# --------------------------------------------------------------------- train
def cmd_train(a):
    try:
        from ultralytics import YOLO
    except ImportError as e:
        out({"ok": False, "error": f"Ultralytics missing: {e}. pip install -r python_backend/requirements.txt"}); return
    run_dir = Path(a.project) / a.name
    run_dir.mkdir(parents=True, exist_ok=True)
    prog = run_dir / "progress.json"
    prog.write_text(json.dumps({"state": "starting", "epoch": 0, "epochs": a.epochs, "pid": os.getpid()}))
    model = YOLO(a.model)

    def on_epoch_end(trainer):
        m = {k: float(v) for k, v in (trainer.metrics or {}).items() if isinstance(v, (int, float))}
        prog.write_text(json.dumps({"state": "training", "epoch": trainer.epoch + 1, "epochs": a.epochs, "metrics": m, "pid": os.getpid()}))

    model.add_callback("on_fit_epoch_end", on_epoch_end)
    # Augmentation covers angle and lighting variation on top of what the data holds.
    res = model.train(data=a.data, epochs=a.epochs, imgsz=a.imgsz, batch=a.batch, device=a.device or None,
                      project=str(Path(a.project).resolve()), name=a.name, exist_ok=True, workers=a.workers, patience=a.patience,
                      hsv_h=0.015, hsv_s=0.6, hsv_v=0.5, degrees=a.degrees, perspective=0.0005, fliplr=0.5, flipud=0.0,
                      mosaic=1.0 if a.mosaic else 0.0, scale=0.6, plots=True, verbose=False, seed=a.seed)
    best = run_dir / "weights" / "best.pt"
    prog.write_text(json.dumps({"state": "done", "epoch": a.epochs, "epochs": a.epochs, "best": str(best) if best.exists() else None}))
    out({"ok": True, "run_dir": str(run_dir), "best": str(best) if best.exists() else None})


# --------------------------------------------------------------------- evaluate
def _distance_band(d):
    try:
        d = float(d)
    except (TypeError, ValueError):
        return ""
    return "<100 m" if d < 100 else "100-200 m" if d < 200 else "200-300 m" if d < 300 else "300+ m"


def _angle_band(a):
    try:
        a = float(a) % 360
    except (TypeError, ValueError):
        return ""
    return ["front", "side", "rear", "side"][int(((a + 45) % 360) // 90)]


def _elev_band(e):
    try:
        e = float(e)
    except (TypeError, ValueError):
        return ""
    return "looking up (>15 deg)" if e > 15 else "level (-15..15 deg)" if e >= -15 else "looking down (<-15 deg)"


def cmd_evaluate(a):
    try:
        from ultralytics import YOLO
    except ImportError as e:
        out({"ok": False, "error": f"Ultralytics missing: {e}"}); return
    root = Path(a.root).resolve()
    rows = [r for r in read_manifest(root) if r.get("split") == a.split and r.get("object") != "unlabelled"]
    if not rows:
        out({"ok": False, "error": f"No images in split '{a.split}'. Build the splits first."}); return
    conds = {"all": lambda r: "all", "modality": lambda r: r["modality"], "lighting": lambda r: r["lighting"],
             "distance": lambda r: _distance_band(r["distance_m"]), "angle": lambda r: _angle_band(r["angle_deg"]),
             "elevation": lambda r: _elev_band(r["elevation_deg"]), "position": lambda r: r["position"], "source": lambda r: r["source"].split(":")[0]}
    model = YOLO(a.model)
    names = dataset_names(root)
    tmp = root / "_eval"; tmp.mkdir(exist_ok=True)
    results = []
    for cname, f in conds.items():
        buckets = {}
        for r in rows:
            v = f(r)
            if v:
                buckets.setdefault(v, []).append(r)
        for value, rs in sorted(buckets.items()):
            if len(rs) < a.min_images:
                continue
            lst = tmp / f"{cname}_{value}.txt".replace(" ", "_").replace("/", "-").replace(">", "gt").replace("<", "lt")
            lst.write_text("\n".join(str(root / r["image"]) for r in rs) + "\n")
            y = tmp / (lst.stem + ".yaml")
            y.write_text(f"path: {root}\ntrain: {lst}\nval: {lst}\n" + yaml_names(names))
            m = model.val(data=str(y), imgsz=a.imgsz, batch=a.batch, split="val", plots=False, verbose=False, project=str(tmp), name="val", exist_ok=True)
            rd = m.results_dict
            results.append({"condition": cname, "value": value, "images": len(rs),
                            "precision": round(float(rd.get("metrics/precision(B)", 0)), 4), "recall": round(float(rd.get("metrics/recall(B)", 0)), 4),
                            "map50": round(float(rd.get("metrics/mAP50(B)", 0)), 4), "map50_95": round(float(rd.get("metrics/mAP50-95(B)", 0)), 4)})
            if cname == "all":       # per class: airframe and payload results (the application's identification claims)
                try:
                    for k, ci in enumerate(list(m.box.ap_class_index)):
                        results.append({"condition": "class", "value": names[int(ci)], "images": len(rs),
                                        "precision": round(float(m.box.p[k]), 4), "recall": round(float(m.box.r[k]), 4),
                                        "map50": round(float(m.box.ap50[k]), 4), "map50_95": round(float(m.box.ap[k]), 4)})
                except Exception:
                    pass
    csv_path = Path(a.out_csv) if a.out_csv else root / "evaluation.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["model", "split", "condition", "value", "images", "precision", "recall", "map50", "map50_95"])
        w.writeheader()
        for r in results:
            w.writerow({"model": Path(a.model).name, "split": a.split, **r})
    out({"ok": True, "csv": str(csv_path), "rows": len(results)})


# --------------------------------------------------------------------- predict / export
def cmd_predict(a):
    try:
        from ultralytics import YOLO
        import cv2
    except ImportError as e:
        out({"ok": False, "error": f"Ultralytics/OpenCV missing: {e}"}); return
    model = YOLO(a.model)
    Path(a.out).mkdir(parents=True, exist_ok=True)
    rows = []
    for k, r in enumerate(model.predict(source=a.source, conf=a.conf, imgsz=a.imgsz, stream=True, verbose=False)):
        name = Path(r.path).stem if r.path else f"frame_{k:06d}"
        if a.save_every and k % a.save_every == 0:
            cv2.imwrite(str(Path(a.out) / f"{name}_{k:06d}.jpg"), r.plot())
        for b in r.boxes:
            x0, y0, x1, y1 = [float(v) for v in b.xyxy[0]]
            rows.append({"frame": k, "source": name, "class": str(model.names.get(int(b.cls), int(b.cls))) if hasattr(model, "names") else str(int(b.cls)),
                         "confidence": round(float(b.conf), 4), "x0": round(x0, 1), "y0": round(y0, 1), "x1": round(x1, 1), "y1": round(y1, 1)})
    csv_path = Path(a.out) / "detections.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["frame", "source", "class", "confidence", "x0", "y0", "x1", "y1"])
        w.writeheader(); w.writerows(rows)
    out({"ok": True, "csv": str(csv_path), "detections": len(rows)})


def cmd_export(a):
    try:
        from ultralytics import YOLO
    except ImportError as e:
        out({"ok": False, "error": f"Ultralytics missing: {e}"}); return
    path = YOLO(a.model).export(format=a.format, imgsz=a.imgsz, half=False, dynamic=False)
    out({"ok": True, "exported": str(path),
         "next": "Copy the ONNX file to the Jetson and build a TensorRT engine there (trtexec --onnx=... --fp16), or export format=engine on the Jetson itself."})


def main():
    p = argparse.ArgumentParser(description="AeraGuard detector lab backend")
    sp = p.add_subparsers(dest="cmd", required=True)
    sp.add_parser("check")
    s = sp.add_parser("synth")
    s.add_argument("--out", required=True); s.add_argument("--n", type=int, default=400); s.add_argument("--seed", type=int, default=1)
    s.add_argument("--width", type=int, default=640); s.add_argument("--height", type=int, default=480); s.add_argument("--focal-px", type=float, default=1400)
    s.add_argument("--modalities", default="rgb,thermal"); s.add_argument("--lightings", default=",".join(LIGHTINGS))
    s.add_argument("--airframes", default="small,medium,large,fixed_wing,hybrid_vtol"); s.add_argument("--positions", default="centre,edge,corner,low")
    s.add_argument("--payload-share", type=float, default=0.3)
    s.add_argument("--dist-min", type=float, default=20); s.add_argument("--dist-max", type=float, default=300)
    s.add_argument("--elev-min", type=float, default=-10); s.add_argument("--elev-max", type=float, default=60)
    s.add_argument("--bird-share", type=float, default=0.25); s.add_argument("--progress", default="")
    s = sp.add_parser("import-antiuav"); s.add_argument("--src", required=True); s.add_argument("--out", required=True)
    s.add_argument("--step", type=int, default=25); s.add_argument("--lighting", default="day")
    s = sp.add_parser("import-yolo"); s.add_argument("--src", required=True); s.add_argument("--out", required=True)
    s.add_argument("--prefix", default="ext"); s.add_argument("--modality", default="rgb"); s.add_argument("--lighting", default="day"); s.add_argument("--class-map", default="0:0")
    s = sp.add_parser("import-isaac"); s.add_argument("--src", required=True); s.add_argument("--out", required=True)
    s.add_argument("--prefix", default="hurn"); s.add_argument("--lighting", default="day"); s.add_argument("--max-occlusion", type=float, default=0.9)
    s = sp.add_parser("migrate-classes"); s.add_argument("--root", required=True)
    s = sp.add_parser("frames"); s.add_argument("--video", required=True); s.add_argument("--out", required=True)
    s.add_argument("--every-s", type=float, default=1.0); s.add_argument("--modality", default="rgb"); s.add_argument("--lighting", default="day")
    s = sp.add_parser("build"); s.add_argument("--root", required=True); s.add_argument("--val", type=float, default=0.15)
    s.add_argument("--test", type=float, default=0.15); s.add_argument("--seed", type=int, default=7)
    s = sp.add_parser("train"); s.add_argument("--data", required=True); s.add_argument("--model", default="yolo11n.pt")
    s.add_argument("--epochs", type=int, default=50); s.add_argument("--imgsz", type=int, default=640); s.add_argument("--batch", type=int, default=16)
    s.add_argument("--device", default=""); s.add_argument("--project", default="runs"); s.add_argument("--name", default="aeraguard")
    s.add_argument("--workers", type=int, default=2); s.add_argument("--patience", type=int, default=20); s.add_argument("--degrees", type=float, default=10)
    s.add_argument("--mosaic", type=int, default=1); s.add_argument("--seed", type=int, default=0)
    s = sp.add_parser("evaluate"); s.add_argument("--model", required=True); s.add_argument("--root", required=True)
    s.add_argument("--split", default="test"); s.add_argument("--imgsz", type=int, default=640); s.add_argument("--batch", type=int, default=16)
    s.add_argument("--min-images", type=int, default=5); s.add_argument("--out-csv", default="")
    s = sp.add_parser("predict"); s.add_argument("--model", required=True); s.add_argument("--source", required=True); s.add_argument("--out", required=True)
    s.add_argument("--conf", type=float, default=0.25); s.add_argument("--imgsz", type=int, default=640); s.add_argument("--save-every", type=int, default=1)
    s = sp.add_parser("export"); s.add_argument("--model", required=True); s.add_argument("--format", default="onnx"); s.add_argument("--imgsz", type=int, default=640)
    a = p.parse_args()
    fn = {"check": cmd_check, "synth": cmd_synth, "import-antiuav": cmd_import_antiuav, "import-yolo": cmd_import_yolo, "frames": cmd_frames, "migrate-classes": cmd_migrate_classes, "import-isaac": cmd_import_isaac,
          "build": cmd_build, "train": cmd_train, "evaluate": cmd_evaluate, "predict": cmd_predict, "export": cmd_export}[a.cmd]
    try:
        fn(a)
    except Exception as e:  # report, do not crash the console
        out({"ok": False, "error": f"{type(e).__name__}: {e}"})
        sys.exit(1)


if __name__ == "__main__":
    main()
