# Tracers: each LeetCode 150 diagram is the algorithm itself, run on one example and recorded step by step.
#
#   @T("lc88", args=[...])            # the example, in the judge's argument format
#   def _(nums1, m, nums2, n):
#       r = Rec("array", rows=[...])  # the picture's base data (same diagram types as lc_viz.js)
#       r("caption ≤ 12 words", "what exactly happens in this step", ptr=..., set=..., ok=...)
#       return r, answer              # build_lc150.py checks `answer` against the reference solution
#
# Every frame is a complete state (not a change), so any frame can be shown on its own.
REG = {}


def T(pid, args):
    def deco(fn):
        if pid in REG:
            raise SystemExit("two tracers for " + pid)
        REG[pid] = (fn, args)
        return fn
    return deco


class Rec:
    def __init__(self, kind, **base):
        self.d = dict(type=kind, **base)
        self.frames = []

    def __call__(self, cap, detail="", **st):
        w = len(cap.split())
        if w > 12:
            raise ValueError("caption over 12 words (%d): %s" % (w, cap))
        if not detail:
            raise ValueError("every step needs a detail line: " + cap)
        fr = dict(cap=cap, detail=detail, note=cap)
        for k, v in st.items():
            if v is not None:
                fr[k] = v
        self.frames.append(fr)

    def out(self):
        self.d["frames"] = self.frames
        return self.d


def row(lst):
    """A whole row as an array frame's `set` entry."""
    return {str(i): v for i, v in enumerate(lst)}


def L(xs):
    return "[" + ", ".join(str(x) for x in xs) + "]"


# ── binary trees (level-order lists, as the judge and the viewer use) ──────────────────────────────────────────
class N:
    __slots__ = ("val", "left", "right", "next")

    def __init__(self, val, left=None, right=None):
        self.val, self.left, self.right, self.next = val, left, right, None


def build(level):
    if not level or level[0] is None:
        return None
    root = N(level[0])
    q, i = [root], 1
    while q and i < len(level):
        node = q.pop(0)
        for side in ("left", "right"):
            if i < len(level):
                v = level[i]
                i += 1
                if v is not None:
                    ch = N(v)
                    setattr(node, side, ch)
                    q.append(ch)
    return root


def ser(root):
    out, q = [], [root]
    while q:
        n = q.pop(0)
        if n is None:
            out.append(None)
            continue
        out.append(n.val)
        q.append(n.left)
        q.append(n.right)
    while out and out[-1] is None:
        out.pop()
    return out


# ── n-ary trees for the "tree of choices" pictures (tries, backtracking) ───────────────────────────────────────
def tnode(name):
    return {"name": name, "children": []}


def tcopy(t):
    d = {"name": t["name"]}
    if t["children"]:
        d["children"] = [tcopy(c) for c in t["children"]]
    return d
