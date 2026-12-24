#!/usr/bin/env python3
"""
aeraguard_detector.py -- the detector we can deliver: torchvision (BSD-3-Clause), no AGPL code.

Ultralytics YOLO (aeraguard_yolo.py) is AGPL-3.0: fine for research comparisons, not for the detector shipped on the
nodes unless an Ultralytics Enterprise licence is bought. This backend trains a torchvision detector on the SAME
dataset folders (images/, labels/ in YOLO format, manifest.csv, train.txt / val.txt / test.txt from `build`), evaluates
it with the SAME per-condition CSV layout (plus one row per class), predicts, and exports ONNX for the Jetson.

Models (torchvision.models.detection, BSD-3-Clause):
  fasterrcnn_mobilenet_v3_large_320_fpn   fast, small objects so-so (default)
  fasterrcnn_mobilenet_v3_large_fpn       slower, better on small, far drones
  ssdlite320_mobilenet_v3_large           fastest
Pretrained weights: --pretrained none | backbone (ImageNet MobileNetV3) | coco. Weights are downloaded by torchvision;
check their terms before release (Needs revision in the console).

Subcommands (one JSON object on the last line of stdout, like aeraguard_yolo.py):
  check
  train    --root DIR --arch A --epochs N --imgsz S --batch B --out DIR    progress in <out>/progress.json
  evaluate --model PT --root DIR --split test --out-csv F
  predict  --model PT --source DIR --out DIR
  export   --model PT --out F.onnx
"""
import argparse, csv, json, math, os, sys, time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from aeraguard_classes import CLASSES, dataset_names  # noqa: E402
import sys
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass

ARCHS = ["fasterrcnn_mobilenet_v3_large_320_fpn", "fasterrcnn_mobilenet_v3_large_fpn", "ssdlite320_mobilenet_v3_large"]
LICENCE = {"code": "torchvision, BSD-3-Clause", "weights": "torchvision pretrained weights: check terms before release"}


def out(obj):
    print(json.dumps(obj, default=str), flush=True)


def need():
    try:
        import torch, torchvision  # noqa: F401
    except ImportError as e:
        raise RuntimeError(f"PyTorch / torchvision missing ({e}): pip install torch torchvision (both BSD-3-Clause)")
    import torch, torchvision
    return torch, torchvision


def cmd_check(a):
    try:
        torch, tv = need()
        out({"ok": True, "torch": torch.__version__, "torchvision": tv.__version__, "cuda": bool(torch.cuda.is_available()),
             "archs": ARCHS, "licence": LICENCE})
    except RuntimeError as e:
        out({"ok": False, "error": str(e), "licence": LICENCE})


# --------------------------------------------------------------------- data

def read_manifest(root):
    p = Path(root) / "manifest.csv"
    if not p.exists():
        return []
    with open(p, newline="") as f:
        return list(csv.DictReader(f))


def load_boxes(label_path, w, h):
    boxes, labels = [], []
    if label_path.exists():
        for line in label_path.read_text().splitlines():
            p = line.split()
            if len(p) >= 5:
                c, cx, cy, bw, bh = int(float(p[0])), *[float(v) for v in p[1:5]]
                x0, y0, x1, y1 = (cx - bw / 2) * w, (cy - bh / 2) * h, (cx + bw / 2) * w, (cy + bh / 2) * h
                if x1 - x0 >= 1 and y1 - y0 >= 1:
                    boxes.append([x0, y0, x1, y1]); labels.append(c + 1)      # torchvision: 0 is background
    return boxes, labels


class Dataset(object):
    def __init__(self, root, image_paths, imgsz, train=False):
        self.root, self.paths, self.imgsz, self.train = Path(root), [Path(p) for p in image_paths], imgsz, train

    def __len__(self):
        return len(self.paths)

    def __getitem__(self, i):
        import cv2
        import torch
        img = cv2.imread(str(self.paths[i]))
        h, w = img.shape[:2]
        lab = Path(str(self.paths[i]).replace(f"{os.sep}images{os.sep}", f"{os.sep}labels{os.sep}")).with_suffix(".txt")
        boxes, labels = load_boxes(lab, w, h)
        if self.train and boxes and (hash((i, time.time() // 60)) & 1):
            img = img[:, ::-1].copy()                                             # horizontal flip
            boxes = [[w - b[2], b[1], w - b[0], b[3]] for b in boxes]
        t = torch.from_numpy(img[:, :, ::-1].copy()).permute(2, 0, 1).float() / 255.0
        tgt = {"boxes": torch.tensor(boxes, dtype=torch.float32).reshape(-1, 4), "labels": torch.tensor(labels, dtype=torch.int64)}
        return t, tgt


def split_paths(root, split):
    f = Path(root) / f"{split}.txt"
    if not f.exists():
        raise RuntimeError(f"No {split}.txt in {root}: build the splits first (AI · Detector > Datasets > Build splits)")
    return [l.strip() for l in f.read_text().splitlines() if l.strip()]


def make_model(arch, n_classes, pretrained="none", imgsz=640):
    torch, tv = need()
    from torchvision.models import detection as D
    kw = {"num_classes": n_classes + 1}
    if arch.startswith("fasterrcnn"):
        fn = getattr(D, arch)
        if pretrained == "coco":
            m = fn(weights="DEFAULT")
            from torchvision.models.detection.faster_rcnn import FastRCNNPredictor
            m.roi_heads.box_predictor = FastRCNNPredictor(m.roi_heads.box_predictor.cls_score.in_features, n_classes + 1)
        else:
            m = fn(weights=None, weights_backbone="DEFAULT" if pretrained == "backbone" else None, **kw)
        m.transform.min_size, m.transform.max_size = (imgsz,), max(imgsz, int(imgsz * 1.34))
        return m
    if arch == "ssdlite320_mobilenet_v3_large":
        return D.ssdlite320_mobilenet_v3_large(weights=None, weights_backbone="DEFAULT" if pretrained == "backbone" else None, **kw)
    raise ValueError(f"unknown arch {arch} (have {', '.join(ARCHS)})")


def collate(b):
    return tuple(zip(*b))


# --------------------------------------------------------------------- train

def cmd_train(a):
    torch, tv = need()
    torch.manual_seed(a.seed)
    root = Path(a.root)
    names = dataset_names(root)
    outdir = Path(a.out); outdir.mkdir(parents=True, exist_ok=True)
    prog = outdir / "progress.json"
    dev = torch.device("cuda" if torch.cuda.is_available() and a.device != "cpu" else "cpu")
    model = make_model(a.arch, len(names), a.pretrained, a.imgsz).to(dev)
    tr = Dataset(root, split_paths(root, "train"), a.imgsz, train=True)
    va = Dataset(root, split_paths(root, "val"), a.imgsz)
    dl = torch.utils.data.DataLoader(tr, batch_size=a.batch, shuffle=True, num_workers=a.workers, collate_fn=collate)
    params = [p for p in model.parameters() if p.requires_grad]
    opt = torch.optim.SGD(params, lr=a.lr, momentum=0.9, weight_decay=1e-4)
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=max(1, a.epochs))
    t0, hist, best = time.time(), [], -1.0
    for ep in range(a.epochs):
        model.train()
        tot, n = 0.0, 0
        for imgs, tgts in dl:
            imgs = [i.to(dev) for i in imgs]
            tgts = [{k: v.to(dev) for k, v in t.items()} for t in tgts]
            loss = sum(model(imgs, tgts).values())
            opt.zero_grad(); loss.backward(); opt.step()
            tot += float(loss); n += 1
        sched.step()
        ev = evaluate(model, va, names, dev, max_images=a.val_images)
        row = {"epoch": ep + 1, "loss": round(tot / max(1, n), 4), "map50": ev["all"]["map50"], "precision": ev["all"]["precision"],
               "recall": ev["all"]["recall"], "seconds": round(time.time() - t0, 1)}
        hist.append(row)
        ckpt = {"arch": a.arch, "names": names, "imgsz": a.imgsz, "state": model.state_dict(), "history": hist, "licence": LICENCE}
        torch.save(ckpt, outdir / "last.pt")
        if row["map50"] >= best:
            best = row["map50"]; torch.save(ckpt, outdir / "best.pt")
        prog.write_text(json.dumps({"epoch": ep + 1, "epochs": a.epochs, "history": hist, "done": ep + 1 == a.epochs}))
        with open(outdir / "results.csv", "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(hist[0])); w.writeheader(); w.writerows(hist)
    out({"ok": True, "weights": str(outdir / "best.pt"), "epochs": a.epochs, "best_map50": best, "seconds": round(time.time() - t0, 1),
         "arch": a.arch, "names": names, "licence": LICENCE})


# --------------------------------------------------------------------- evaluation (AP at IoU 0.5, all-point interpolation)

def iou(a, b):
    ix = max(0.0, min(a[2], b[2]) - max(a[0], b[0])); iy = max(0.0, min(a[3], b[3]) - max(a[1], b[1]))
    inter = ix * iy
    u = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / u if u > 0 else 0.0


def ap_from(dets, n_gt):
    """dets: list of (score, is_true_positive). Returns (AP, precision at the last point, recall)."""
    if n_gt == 0:
        return None, None, None
    dets = sorted(dets, key=lambda d: -d[0])
    tp = fp = 0; prec, rec = [], []
    for s, ok in dets:
        tp += ok; fp += (not ok)
        prec.append(tp / (tp + fp)); rec.append(tp / n_gt)
    if not dets:
        return 0.0, 0.0, 0.0
    mprec = prec[:]
    for i in range(len(mprec) - 2, -1, -1):
        mprec[i] = max(mprec[i], mprec[i + 1])
    ap, prev_r = 0.0, 0.0
    for p, r in zip(mprec, rec):
        ap += p * (r - prev_r); prev_r = r
    return ap, prec[-1], rec[-1]


def match(preds, gts, thr=0.5):
    """preds: [(box, label, score)], gts: [(box, label)] -> per class list of (score, tp) and gt counts."""
    by_c, n = {}, {}
    for _, l in gts:
        n[l] = n.get(l, 0) + 1
    used = set()
    for box, l, s in sorted(preds, key=lambda p: -p[2]):
        best, bi = 0.0, None
        for j, (g, gl) in enumerate(gts):
            if gl != l or j in used:
                continue
            v = iou(box, g)
            if v > best:
                best, bi = v, j
        ok = bi is not None and best >= thr
        if ok:
            used.add(bi)
        by_c.setdefault(l, []).append((s, ok))
    return by_c, n


def summarise(per_img, names, conf=0.25):
    """per_img: list of (by_c, n). Returns {all: {...}, class: {name: {...}}}; precision/recall at score >= conf."""
    allc, alln = {}, {}
    for by_c, n in per_img:
        for c, v in by_c.items():
            allc.setdefault(c, []).extend(v)
        for c, k in n.items():
            alln[c] = alln.get(c, 0) + k
    cls = {}
    for c in sorted(set(alln) | set(allc)):
        ap, _, _ = ap_from(allc.get(c, []), alln.get(c, 0))
        kept = [d for d in allc.get(c, []) if d[0] >= conf]
        tp = sum(1 for d in kept if d[1])
        p = tp / len(kept) if kept else 0.0
        r = tp / alln[c] if alln.get(c) else None
        if ap is not None:
            cls[names[c - 1] if 0 < c <= len(names) else str(c)] = {"map50": round(ap, 4), "precision": round(p, 4), "recall": round(r or 0.0, 4), "objects": alln.get(c, 0)}
    vals = list(cls.values())
    agg = {"map50": round(sum(v["map50"] for v in vals) / len(vals), 4) if vals else 0.0,
           "precision": round(sum(v["precision"] for v in vals) / len(vals), 4) if vals else 0.0,
           "recall": round(sum(v["recall"] for v in vals) / len(vals), 4) if vals else 0.0}
    return {"all": agg, "class": cls}


def predict_image(model, t, dev):
    import torch
    with torch.no_grad():
        o = model([t.to(dev)])[0]
    return [(b.tolist(), int(l), float(s)) for b, l, s in zip(o["boxes"].cpu(), o["labels"].cpu(), o["scores"].cpu())]


def evaluate(model, ds, names, dev, max_images=0):
    model.eval()
    per = []
    idx = range(len(ds)) if not max_images else range(min(len(ds), max_images))
    for i in idx:
        t, tgt = ds[i]
        preds = predict_image(model, t, dev)
        gts = [(b.tolist(), int(l)) for b, l in zip(tgt["boxes"], tgt["labels"])]
        per.append(match(preds, gts))
    return summarise(per, names)


def load(path, dev=None):
    torch, tv = need()
    ck = torch.load(path, map_location="cpu", weights_only=False)
    m = make_model(ck["arch"], len(ck["names"]), "none", ck.get("imgsz", 640))
    m.load_state_dict(ck["state"]); m.eval()
    if dev is not None:
        m.to(dev)
    return m, ck


def _band(v, edges, labels):
    try:
        v = float(v)
    except (TypeError, ValueError):
        return ""
    for e, l in zip(edges, labels):
        if v < e:
            return l
    return labels[-1]


def cmd_evaluate(a):
    torch, tv = need()
    dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    model, ck = load(a.model, dev)
    root = Path(a.root)
    names = ck["names"]
    rows = [r for r in read_manifest(root) if r.get("split") == a.split and r.get("object") != "unlabelled"]
    if not rows:
        out({"ok": False, "error": f"No images in split '{a.split}'. Build the splits first."}); return
    ds = Dataset(root, [str(root / r["image"]) for r in rows], ck.get("imgsz", 640))
    per = []
    for i in range(len(ds)):
        t, tgt = ds[i]
        preds = predict_image(model, t, dev)
        per.append(match(preds, [(b.tolist(), int(l)) for b, l in zip(tgt["boxes"], tgt["labels"])]))
    conds = {"all": lambda r: "all", "modality": lambda r: r["modality"], "lighting": lambda r: r["lighting"],
             "distance": lambda r: _band(r["distance_m"], [50, 100, 200], ["<50 m", "50-100 m", "100-200 m", ">200 m"]),
             "elevation": lambda r: _band(r["elevation_deg"], [0, 15, 35], ["below 0", "0-15", "15-35", ">35"]),
             "position": lambda r: r["position"], "source": lambda r: r["source"].split(":")[0]}
    results = []
    for cname, f in conds.items():
        buckets = {}
        for i, r in enumerate(rows):
            v = f(r)
            if v:
                buckets.setdefault(v, []).append(i)
        for value, ix in sorted(buckets.items()):
            if len(ix) < a.min_images:
                continue
            s = summarise([per[i] for i in ix], names)
            results.append({"condition": cname, "value": value, "images": len(ix), "precision": s["all"]["precision"], "recall": s["all"]["recall"],
                            "map50": s["all"]["map50"], "map50_95": ""})
            if cname == "all":
                for k, v in s["class"].items():
                    results.append({"condition": "class", "value": k, "images": len(ix), "precision": v["precision"], "recall": v["recall"],
                                    "map50": v["map50"], "map50_95": ""})
    csv_path = Path(a.out_csv) if a.out_csv else root / "evaluation_torchvision.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["model", "split", "condition", "value", "images", "precision", "recall", "map50", "map50_95"])
        w.writeheader()
        for r in results:
            w.writerow({"model": Path(a.model).parent.name + "/" + Path(a.model).name, "split": a.split, **r})
    out({"ok": True, "csv": str(csv_path), "rows": len(results), "licence": LICENCE})


def cmd_predict(a):
    torch, tv = need()
    import cv2
    dev = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    model, ck = load(a.model, dev)
    names = ck["names"]
    src = Path(a.source)
    files = sorted(p for p in (src.rglob("*") if src.is_dir() else [src]) if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".bmp"))
    Path(a.out).mkdir(parents=True, exist_ok=True)
    rows = []
    for k, p in enumerate(files):
        img = cv2.imread(str(p))
        t = torch.from_numpy(img[:, :, ::-1].copy()).permute(2, 0, 1).float() / 255.0
        for box, l, s in predict_image(model, t, dev):
            if s < a.conf:
                continue
            rows.append({"frame": k, "source": p.stem, "class": names[l - 1] if 0 < l <= len(names) else str(l), "confidence": round(s, 4),
                         "x0": round(box[0], 1), "y0": round(box[1], 1), "x1": round(box[2], 1), "y1": round(box[3], 1)})
    with open(Path(a.out) / "detections.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["frame", "source", "class", "confidence", "x0", "y0", "x1", "y1"])
        w.writeheader(); w.writerows(rows)
    out({"ok": True, "csv": str(Path(a.out) / "detections.csv"), "detections": len(rows), "images": len(files)})


def cmd_export(a):
    """ONNX for the Jetson node (onnxruntime backend; output_format: torchvision). Input: one float image [3, H, W]
    in 0..1 RGB; outputs boxes [N, 4] in that image's pixels, labels [N] (1 = first class), scores [N]. The class names
    are stored in the ONNX metadata (names) so the node reads them."""
    torch, tv = need()
    model, ck = load(a.model)
    h, w = a.height, a.width
    dummy = [torch.rand(3, h, w)]
    path = Path(a.out)
    torch.onnx.export(model, (dummy,), str(path), opset_version=a.opset, input_names=["images"], output_names=["boxes", "labels", "scores"],
                      dynamic_axes={"images": {1: "height", 2: "width"}, "boxes": {0: "n"}, "labels": {0: "n"}, "scores": {0: "n"}},
                      dynamo=False)
    try:
        import onnx
        m = onnx.load(str(path))
        meta = m.metadata_props.add(); meta.key = "names"; meta.value = json.dumps({str(i + 1): n for i, n in enumerate(ck["names"])})
        meta = m.metadata_props.add(); meta.key = "output_format"; meta.value = "torchvision"
        meta = m.metadata_props.add(); meta.key = "licence"; meta.value = LICENCE["code"]
        onnx.save(m, str(path))
    except ImportError:
        pass
    out({"ok": True, "exported": str(path), "names": ck["names"], "input": [3, h, w],
         "next": "Copy to the Jetson as models/detector.onnx with detector.backend: onnxruntime and output_format: torchvision."})


def main():
    p = argparse.ArgumentParser(description="AeraGuard detector (torchvision, BSD-3-Clause)")
    sp = p.add_subparsers(dest="cmd", required=True)
    sp.add_parser("check")
    s = sp.add_parser("train"); s.add_argument("--root", required=True); s.add_argument("--out", required=True)
    s.add_argument("--arch", default=ARCHS[0], choices=ARCHS); s.add_argument("--epochs", type=int, default=30); s.add_argument("--imgsz", type=int, default=640)
    s.add_argument("--batch", type=int, default=4); s.add_argument("--lr", type=float, default=0.01); s.add_argument("--workers", type=int, default=0)
    s.add_argument("--pretrained", default="backbone", choices=["none", "backbone", "coco"]); s.add_argument("--device", default="")
    s.add_argument("--seed", type=int, default=0); s.add_argument("--val-images", type=int, default=200)
    s = sp.add_parser("evaluate"); s.add_argument("--model", required=True); s.add_argument("--root", required=True)
    s.add_argument("--split", default="test"); s.add_argument("--min-images", type=int, default=5); s.add_argument("--out-csv", default="")
    s = sp.add_parser("predict"); s.add_argument("--model", required=True); s.add_argument("--source", required=True); s.add_argument("--out", required=True)
    s.add_argument("--conf", type=float, default=0.3)
    s = sp.add_parser("export"); s.add_argument("--model", required=True); s.add_argument("--out", required=True)
    s.add_argument("--width", type=int, default=640); s.add_argument("--height", type=int, default=480); s.add_argument("--opset", type=int, default=17)
    a = p.parse_args()
    fn = {"check": cmd_check, "train": cmd_train, "evaluate": cmd_evaluate, "predict": cmd_predict, "export": cmd_export}[a.cmd]
    try:
        fn(a)
    except Exception as e:
        out({"ok": False, "error": f"{type(e).__name__}: {e}"})
        sys.exit(1)


if __name__ == "__main__":
    main()
