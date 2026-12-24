"""AeraGuard prison scenes in NVIDIA Isaac Sim (Omniverse Replicator) -> labelled images for the detector.

Run with Isaac Sim's own Python on a machine with an RTX GPU (Isaac Sim 4.5 or later):
    ./python.sh aeraguard_isaac_scene.py --scene isaac_scene.json --out /data/isaac_hurn --frames 2000
then import the output in the console: AI · Detector > Synthetic data > Isaac Sim scenes > Import.

The scene comes from the console's site twin (isaac_scene.json, made by the console): perimeter wall segments with
their heights, wings and yards as blocks, the cameras at their surveyed positions, headings, tilts and fields of view.
Drones (multirotor, fixed-wing, hybrid VTOL, some carrying a payload on a line) and birds are built from plain
shapes (no NVIDIA asset files, so only the Isaac Sim licence applies), placed at random ranges, heights and headings in
front of each camera, with randomised sun angle, sky light, haze and ground colour. Every frame writes the RGB image,
tight 2D boxes with the class as semantic label (Replicator BasicWriter) and our own aeraguard_meta_<frame>.json
(camera, lighting, distance and elevation of each object), which the console's importer turns into the same
conditions the per-condition evaluation uses.

Status: written against the Replicator API of Isaac Sim 4.5 / 5.x; NOT run in the build environment (no GPU there).
Thermal: Replicator renders visible light only; the thermal look is still made by the console's OpenCV generator.
Licence: Isaac Sim is free for commercial R&D; the images it makes are ours. Do not redistribute Isaac Sim itself.
"""
import argparse
import json
import math
import os
import random

ap = argparse.ArgumentParser()
ap.add_argument("--scene", required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--frames", type=int, default=1000)
ap.add_argument("--width", type=int, default=1280)
ap.add_argument("--height", type=int, default=720)
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--headless", type=int, default=1)
args, _ = ap.parse_known_args()

from isaacsim import SimulationApp  # noqa: E402  (must come before any omni import)
app = SimulationApp({"headless": bool(args.headless), "width": args.width, "height": args.height})

import omni.replicator.core as rep  # noqa: E402
import sys
# 1.9.1: always talk UTF-8 to the console (Windows pipes default to the ANSI code page)
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError):
        pass

with open(args.scene) as f:
    S = json.load(f)
random.seed(args.seed)
rep.set_global_seed(args.seed)
os.makedirs(args.out, exist_ok=True)
Z = S.get("z_up", True)


def seg_box(a, b, h, t=0.6):
    """A wall segment from a to b (site metres, x east, y north), h high, t thick: (position, scale, yaw deg)."""
    mx, my = (a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    return (mx, my, h / 2.0), (L, t, h), yaw


def multirotor(span, payload=False):
    parts = [rep.create.cube(scale=(span * 0.7, span * 0.4, span * 0.15))]
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        parts.append(rep.create.cylinder(position=(sx * span, sy * span, span * 0.08), scale=(span * 0.8, span * 0.8, 0.01)))
        parts.append(rep.create.cube(position=(sx * span / 2, sy * span / 2, 0), scale=(span * 1.4, 0.03, 0.03),
                                     rotation=(0, 0, 45 * sx * sy)))
    if payload:
        drop = random.uniform(0.3, 0.9)
        parts.append(rep.create.cylinder(position=(0, 0, -drop / 2), scale=(0.01, 0.01, drop)))
        sz = random.uniform(0.1, 0.25)
        parts.append(rep.create.cube(position=(0, 0, -drop - sz / 2), scale=(sz, sz, sz * 1.2), semantics=[("class", "payload")]))
    g = rep.create.group(parts)
    with g:
        rep.modify.semantics([("class", "multirotor")])      # one box for the whole airframe; the payload keeps its own label
    return g


def fixed_wing(span=1.8, hybrid=False):
    cls = "hybrid_vtol" if hybrid else "fixed_wing"
    parts = [rep.create.cube(scale=(1.1, 0.12, 0.12)),
             rep.create.cube(position=(0.1, 0, 0.05), scale=(0.18, span, 0.02)),
             rep.create.cube(position=(-0.5, 0, 0.05), scale=(0.1, 0.5, 0.02))]
    if hybrid:
        for side in (-0.45, 0.45):
            parts.append(rep.create.cube(position=(0, side, -0.03), scale=(0.9, 0.03, 0.03)))
            for bx in (-0.45, 0.45):
                parts.append(rep.create.cylinder(position=(bx, side, 0.0), scale=(0.32, 0.32, 0.01)))
    g = rep.create.group(parts)
    with g:
        rep.modify.semantics([("class", cls)])
    return g


def bird():
    g = rep.create.group([rep.create.sphere(scale=(0.25, 0.08, 0.08)),
                          rep.create.cube(position=(0, 0, 0.02), scale=(0.06, 0.6, 0.01), rotation=(10, 0, 0))])
    with g:
        rep.modify.semantics([("class", "bird")])
    return g


with rep.new_layer():
    rep.create.plane(scale=(800, 800, 1), semantics=[("class", "ground")])
    for w in S["walls"]:
        pts = w["points"]
        for a, b in zip(pts[:-1], pts[1:]):
            pos, sc, yaw = seg_box(a, b, w.get("height_m", 5.0))
            rep.create.cube(position=pos, scale=sc, rotation=(0, 0, yaw), semantics=[("class", "wall")])
    for blk in S.get("blocks", []):
        rep.create.cube(position=(blk["x"], blk["y"], blk["height_m"] / 2.0), scale=(blk["w"], blk["d"], blk["height_m"]),
                        rotation=(0, 0, blk.get("yaw_deg", 0)), semantics=[("class", blk.get("kind", "building"))])
    sun = rep.create.light(light_type="distant", intensity=3000)
    dome = rep.create.light(light_type="dome", intensity=800)

    objs = S.get("objects", {})
    n_multi, n_fw, n_hy, n_bird = objs.get("multirotor", 3), objs.get("fixed_wing", 1), objs.get("hybrid_vtol", 1), objs.get("bird", 3)
    pay = float(objs.get("payload_share", 0.3))
    things = [("multirotor", multirotor(random.choice([0.12, 0.22, 0.35]), random.random() < pay)) for _ in range(n_multi)]
    things += [("fixed_wing", fixed_wing()) for _ in range(n_fw)] + [("hybrid_vtol", fixed_wing(2.0, True)) for _ in range(n_hy)]
    things += [("bird", bird()) for _ in range(n_bird)]

    cams = []
    for c in S["cameras"]:
        h = math.radians(c["heading_deg"])
        look = (c["x"] + 100 * math.sin(h), c["y"] + 100 * math.cos(h), c["height_m"] + 100 * math.tan(math.radians(c.get("tilt_deg", 10))))
        cam = rep.create.camera(position=(c["x"], c["y"], c["height_m"]), look_at=look, focal_length=c.get("focal_length_mm", 24.0),
                                horizontal_aperture=c.get("horizontal_aperture_mm", 2 * 24.0 * math.tan(math.radians(c["hfov_deg"]) / 2)))
        cams.append((c, cam, rep.create.render_product(cam, (args.width, args.height))))

    rng_min, rng_max = S.get("range_m", [20, 300])
    alt_min, alt_max = S.get("alt_m", [5, 60])

    def place_in_front(cam_spec):
        """A random point in this camera's field of view: (x, y, z), distance, elevation."""
        h = cam_spec["heading_deg"] + random.uniform(-cam_spec["hfov_deg"] / 2 * 0.85, cam_spec["hfov_deg"] / 2 * 0.85)
        d = math.exp(random.uniform(math.log(rng_min), math.log(rng_max)))
        z = random.uniform(alt_min, alt_max)
        x = cam_spec["x"] + d * math.sin(math.radians(h)); y = cam_spec["y"] + d * math.cos(math.radians(h))
        return (x, y, z), d, math.degrees(math.atan2(z - cam_spec["height_m"], d))

    meta = {"frame": 0}

    def randomise():
        lighting = random.choice(S.get("lightings", ["day", "overcast", "dusk", "backlit"]))
        elev = {"day": (35, 65), "overcast": (30, 60), "dusk": (2, 10), "backlit": (5, 20)}.get(lighting, (20, 60))
        with sun:
            rep.modify.pose(rotation=(0, -random.uniform(*elev), random.uniform(0, 360)))
            rep.modify.attribute("intensity", {"day": 3000, "overcast": 600, "dusk": 300, "backlit": 3500}.get(lighting, 2000))
        with dome:
            rep.modify.attribute("intensity", {"day": 900, "overcast": 1400, "dusk": 200, "backlit": 600}.get(lighting, 800))
        c, _, _ = random.choice(cams)
        placed = []
        for cls, g in things:
            p, d, e = place_in_front(c)
            with g:
                rep.modify.pose(position=p, rotation=(random.uniform(-10, 10), random.uniform(-10, 10), random.uniform(0, 360)))
            placed.append({"class": cls, "distance_m": round(d, 1), "elevation_deg": round(e, 1)})
        meta.update({"camera": c["id"], "lighting": lighting, "objects": placed})

    writer = rep.WriterRegistry.get("BasicWriter")
    writer.initialize(output_dir=args.out, rgb=True, bounding_box_2d_tight=True)
    writer.attach([rp for _, _, rp in cams])

    for k in range(args.frames):
        randomise()
        rep.orchestrator.step(rt_subframes=4)
        with open(os.path.join(args.out, "aeraguard_meta_%04d.json" % k), "w") as f:
            json.dump(dict(meta, frame=k), f)

    rep.orchestrator.wait_until_complete()
app.close()
