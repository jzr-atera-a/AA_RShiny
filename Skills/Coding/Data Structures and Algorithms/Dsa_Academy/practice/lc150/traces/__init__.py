# Step-by-step worked examples for the LeetCode 150 diagrams (see _tr.py).
import glob
import importlib
import os

from ._tr import REG  # noqa: F401

for _p in sorted(glob.glob(os.path.join(os.path.dirname(__file__), "t_*.py"))):
    importlib.import_module(__name__ + "." + os.path.basename(_p)[:-3])
