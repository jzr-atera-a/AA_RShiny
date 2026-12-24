"""Detector classes, shared by the Ultralytics lab (aeraguard_yolo.py), the permissive torchvision detector
(aeraguard_detector.py) and the Jetson node.

1.8.0 classes (the application promises airframe class and visible payload):
  0 multirotor   1 fixed_wing   2 hybrid_vtol   3 bird   4 payload
A payload box is the package hanging under (or held by) a drone; the node marks the drone whose box it touches as
carrying a payload. Datasets made before 1.8.0 have 0 drone, 1 bird: they carry no classes.json and are read as
legacy; `migrate-classes` turns them into the new set (drone -> multirotor, bird -> bird).
"""
import json
from pathlib import Path

CLASSES = ["multirotor", "fixed_wing", "hybrid_vtol", "bird", "payload"]
LEGACY = ["drone", "bird"]
LEGACY_TO_V2 = {0: 0, 1: 3}
AIRFRAME_CLASS = {"small": 0, "medium": 0, "large": 0, "quad": 0, "multirotor": 0, "fixed_wing": 1, "hybrid_vtol": 2}
DRONE_CLASSES = {"multirotor", "fixed_wing", "hybrid_vtol", "drone"}


def dataset_names(root):
    """Class names of a dataset folder: classes.json if present, else the pre-1.8.0 two classes."""
    p = Path(root) / "classes.json"
    if p.exists():
        return list(json.loads(p.read_text())["names"])
    return list(LEGACY)


def write_names(root, names=None):
    p = Path(root) / "classes.json"
    p.write_text(json.dumps({"names": list(names or CLASSES), "schema": "aeraguard.classes.v2"}))
    return p


def yaml_names(names):
    return "names:\n" + "".join("  %d: %s\n" % (i, n) for i, n in enumerate(names))
