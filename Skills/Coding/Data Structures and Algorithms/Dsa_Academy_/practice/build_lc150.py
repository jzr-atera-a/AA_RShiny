"""
Build and validate the LeetCode Top Interview 150 bank.

    python build_lc150.py            (all groups)
    python build_lc150.py a_array    (only the files whose name starts with a_array, for quick checks)

Reads practice/lc150/plan.py (the list from the study-plan PDF), families.py (the general approach per group) and
every practice/lc150/*.py problem file, checks each problem and writes practice/lc150.json, which the app loads.

Checks for every problem:
  * it is one of the 150 in the plan (by title), and every one of the 150 has a problem;
  * the starter code compiles; the reference reproduces every example's expected output;
  * hidden tests get their expected output from the reference; generated large tests run and are timed;
  * the diagram has a known type and at least one frame; the principles are filled in.
Problems marked reuse="lcN" are taken from practice/problems.json (already validated by build_bank.py).
"""

import glob
import importlib.util
import copy
import json
import os
import random
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "lc150"))
import runner  # noqa: E402
from plan import PLAN  # noqa: E402
from families import FAMILIES  # noqa: E402
from story import CAPTIONS  # noqa: E402

DIAGRAMS = {"array", "grid", "tree", "ntree", "list", "graph", "stack", "map", "intervals", "bits"}
PY_TYPES = {"int": "int", "float": "float", "str": "str", "bool": "bool", "int[]": "List[int]", "int[][]": "List[List[int]]",
            "str[]": "List[str]", "str[][]": "List[List[str]]", "float[]": "List[float]", "bool[]": "List[bool]",
            "ListNode": "Optional[ListNode]", "ListNode[]": "List[Optional[ListNode]]", "TreeNode": "Optional[TreeNode]",
            "CycleList": "Optional[ListNode]", "RandomList": "Optional[Node]", "GraphNode": "Optional[Node]",
            "NextTree": "Optional[Node]", "QuadTree": "Optional[Node]", "void": "None", "TreeNode.val": "TreeNode"}


def norm(s):
    return re.sub(r"[^a-z0-9]", "", s.lower())


def fail(title, msg):
    raise SystemExit("\n[%s] %s" % (title, msg))


def py_type(t):
    if t.startswith("TreeNode@"):
        return "TreeNode"
    return PY_TYPES.get(t, "Any")


def design_starter(p):
    """Class and method signatures of the reference's design class, with empty bodies."""
    import ast
    tree = ast.parse(p["reference"])
    cls = next(n for n in tree.body if isinstance(n, ast.ClassDef) and n.name == p["cls"])
    lines = ["class %s:" % cls.name]
    for fn in [n for n in cls.body if isinstance(n, ast.FunctionDef)]:
        args = ", ".join(a.arg for a in fn.args.args)
        lines.append("    def %s(%s):" % (fn.name, args))
        lines.append("        pass")
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def starter_for(p):
    if p.get("kind") == "design":
        return p.get("starter") or design_starter(p)
    args = ", ".join("%s: %s" % (a["name"], py_type(a["type"])) for a in p["params"] if a.get("pass", True))
    ret = p.get("returns", "void")
    ret_t = "None" if p.get("inplace") is not None and p.get("ret_inplace") is None else py_type(ret)
    note = ""
    if p.get("ret_inplace") is not None:
        note = "        # change %s in place and return the count\n" % p["params"][p["ret_inplace"]]["name"]
    elif p.get("inplace") is not None:
        note = "        # change %s in place; nothing is returned\n" % p["params"][p["inplace"]]["name"]
    return "class Solution:\n    def %s(self, %s) -> %s:\n%s        pass\n" % (p["method"], args, ret_t, note)


def node_doc(p):
    """Comment block describing LeetCode's node classes used by this problem, shown above the starter."""
    pre = p.get("preamble") or ""
    if pre:
        lines = ["# Definition used by the judge (already defined - do not paste it into your code):"]
        lines += ["# " + ln for ln in pre.strip("\n").splitlines()]
        return "\n".join(lines) + "\n\n"
    types = {a["type"] for a in p.get("params", [])} | {p.get("returns", "")}
    if types & {"ListNode", "ListNode[]", "CycleList"}:
        return ("# Definition for singly-linked list (provided by the judge):\n# class ListNode:\n"
                "#     def __init__(self, val=0, next=None):\n#         self.val = val\n#         self.next = next\n\n")
    if any(t.startswith("TreeNode") for t in types):
        return ("# Definition for a binary tree node (provided by the judge):\n# class TreeNode:\n"
                "#     def __init__(self, val=0, left=None, right=None):\n#         self.val = val\n"
                "#         self.left = left\n#         self.right = right\n\n")
    return ""


def load_files(prefix=""):
    out = []
    for path in sorted(glob.glob(os.path.join(HERE, "lc150", "*.py"))):
        base = os.path.basename(path)
        if base.startswith("_") or base in ("plan.py", "families.py", "story.py") or not base.startswith(prefix):
            continue
        spec = importlib.util.spec_from_file_location(base[:-3], path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        out.extend(mod.PROBLEMS)
    return out


def load_traces():
    """The tracers in practice/lc150/traces (a package): {problem id: (function, args)}."""
    sys.path.insert(0, os.path.join(HERE, "lc150"))
    import traces  # noqa: E402
    return traces.REG


def validate(p):
    t = p["title"]
    pre = p.get("preamble")
    try:
        compile(p["starter"], "starter.py", "exec")
    except SyntaxError as e:
        fail(t, "starter does not compile: %s" % e)
    ref_ns = runner.load(p["reference"], "reference.py", pre)
    if p.get("compare") == "custom" and "check" not in ref_ns:
        fail(t, "compare=custom needs def check(args, got, expected)")
    for i, ex in enumerate(p["examples"]):
        try:
            got, _, _ = runner.call(ref_ns, p, ex["args"])
        except Exception as e:
            fail(t, "example %d: reference raised %r" % (i + 1, e))
        if not runner.compare(p.get("compare", "exact"), got, ex["expected"], ex["args"], ref_ns):
            fail(t, "example %d: reference returned %r, expected %r" % (i + 1, got, ex["expected"]))
    hidden = []
    for h in p.get("hidden", []):
        args = h["args"] if isinstance(h, dict) and "args" in h and p.get("kind") != "design" else h
        if p.get("kind") == "design" and isinstance(h, dict) and "ops" not in h:
            args = h["args"]
        try:
            got, _, _ = runner.call(ref_ns, p, args)
        except Exception as e:
            fail(t, "hidden test %s: reference raised %r" % (json.dumps(args)[:200], e))
        hidden.append({"args": args, "expected": got})
    timings = []
    for g in p.get("gens", []):
        gns = {}
        exec(runner.GEN_HELPERS, gns)
        exec(g["code"], gns)
        args = gns["gen"](random.Random(g.get("seed", 7) * 1000))
        t0 = time.perf_counter()
        runner.call(ref_ns, p, args)
        timings.append(time.perf_counter() - t0)
    d = p.get("diagram") or {}
    if d.get("type") not in DIAGRAMS or not d.get("frames"):
        fail(t, "diagram missing or of unknown type %r" % d.get("type"))
    if len(p.get("principles") or []) < 3:
        fail(t, "needs at least 3 guiding principles")
    return hidden, timings


def main():
    prefix = sys.argv[1] if len(sys.argv) > 1 else ""
    bank = {q["id"]: q for q in json.load(open(os.path.join(HERE, "problems.json"), encoding="utf-8"))}
    plan = {norm(name): (fam, name, diff, done, i) for i, (fam, name, diff, done) in enumerate(PLAN)}
    for fam in {f for f, _, _, _ in PLAN}:
        if fam not in FAMILIES:
            raise SystemExit("family without a general explanation: %s" % fam)

    problems = load_files(prefix)
    seen, out = set(), []
    for p in problems:
        key = norm(p["title"])
        if key not in plan:
            fail(p["title"], "not in the Top Interview 150 plan")
        if key in seen:
            fail(p["title"], "defined twice")
        seen.add(key)
        fam, name, diff, done, order = plan[key]
        if p.get("reuse"):
            base = dict(bank[p["reuse"]])
            extra = {k: v for k, v in p.items() if k not in ("reuse", "title")}
            base.update(extra)
            base["tests"] = bank[p["reuse"]]["tests"]
            q = base
            q["examples"] = [{"args": t["args"], "expected": t["expected"]} for t in q["tests"] if not t["hidden"]][:3] \
                if not q.get("examples") else q["examples"]
            q["examples_full"] = bank[p["reuse"]]["examples"]
        else:
            q = dict(p)
            q["id"] = "lc%d" % q["num"]
            q["slug"] = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
            q.setdefault("kind", "function")
            q.setdefault("cls", "Solution")
            if q["kind"] == "function":
                q["params"] = __import__("_h").sig(q["sig"]) if isinstance(q.get("sig"), str) else q["params"]
                q.pop("sig", None)
            if q.get("gen"):
                q["gens"] = [{"name": "Large input", "code": q.pop("gen")}]
            if "starter" not in q:
                q["starter"] = starter_for(q)
            q["starter"] = node_doc(q) + q["starter"]
            hidden, timings = validate(q)
            q["tests"] = [{"name": "Example %d" % (i + 1), "hidden": False, "args": ex["args"], "expected": ex["expected"]}
                          for i, ex in enumerate(q["examples"])]
            q["tests"] += [{"name": "Hidden test %d" % (i + 1), "hidden": True, "args": h["args"], "expected": h["expected"]}
                           for i, h in enumerate(hidden)]
            q.pop("hidden", None)
            print("  ok  %-7s %-52s tests %2d  large: %s" % (q["id"], name[:52], len(q["tests"]),
                                                             ", ".join("%.0f ms" % (x * 1000) for x in timings) or "-"))
        q["title"] = name
        q["family"], q["difficulty"], q["done_pdf"], q["order"] = fam, diff, done, order
        q.setdefault("compare", "exact")
        q.setdefault("inplace", None)
        q.setdefault("gens", [])
        q.setdefault("time_factor", 8)
        q.setdefault("min_limit", 1.0)
        q["hints"] = q.get("principles", [])
        for k in ("brute", "small_gen", "small_n", "companies", "followups"):
            q.pop(k, None)
        d = q.get("diagram") or {}
        if d.get("type") not in DIAGRAMS or not d.get("frames"):
            fail(name, "diagram missing")
        out.append(q)

    # Full worked examples: each diagram is replaced by its tracer's recording (practice/lc150/traces), and the
    # tracer's answer must equal the reference solution's answer on the same input.
    REG = load_traces()
    for q in out:
        if q["id"] not in REG:
            continue
        fn, args = REG[q["id"]]
        try:
            rec, ans = fn(*copy.deepcopy(args)) if isinstance(args, list) else fn(copy.deepcopy(args))
        except Exception as e:
            fail(q["title"], "tracer failed: %r" % e)
        ref_ns = runner.load(q["reference"], "reference.py", q.get("preamble"))
        try:
            got, _, _ = runner.call(ref_ns, q, copy.deepcopy(args))
        except Exception as e:
            fail(q["title"], "reference failed on the tracer's input: %r" % e)
        ans = json.loads(json.dumps(ans))
        if not runner.compare(q.get("compare", "exact"), ans, got, copy.deepcopy(args), ref_ns) and ans != got:
            fail(q["title"], "tracer's answer %r differs from the reference's %r" % (ans, got))
        d = rec.out()
        if len(d["frames"]) < 3 or len(d["frames"]) > 60:
            fail(q["title"], "a worked example needs 3–60 steps, got %d" % len(d["frames"]))
        d["traced"] = True
        q["diagram"] = d
    traced = sum(1 for q in out if q["diagram"].get("traced"))
    print("\nWorked examples traced step by step: %d / %d (%d steps in all)" % (
        traced, len(out), sum(len(q["diagram"]["frames"]) for q in out if q["diagram"].get("traced"))))

    missing = [name for (fam, name, diff, done) in PLAN if norm(name) not in seen]
    if missing and not prefix:
        raise SystemExit("\nNo problem written yet for %d of the 150: %s" % (len(missing), ", ".join(missing)))
    if prefix:
        print("\n%d problems checked (partial run: nothing written)" % len(out))
        return
    # Storyboard captions (animated diagrams): ≤ 12 words each; longer notes are split into caption + detail in story.py
    used = set()
    for q in out:
        d = q["diagram"]
        d["meta"] = {"title": q["title"], "pattern": q.get("pattern") or "", "complexity": q.get("complexity") or ""}
        for i, f in enumerate(d["frames"]):
            key = (q["title"], i)
            if d.get("traced"):
                continue
            if key in CAPTIONS:
                f["cap"], f["detail"] = CAPTIONS[key]
                used.add(key)
            elif len(f["note"].split()) > 12:
                fail(q["title"], "frame %d: caption over 12 words and no split in story.py: %s" % (i, f["note"]))
            else:
                f["cap"] = f["note"]
            if len(f["cap"].split()) > 12:
                fail(q["title"], "frame %d: caption over 12 words: %s" % (i, f["cap"]))
    if not prefix:
        stale = {k for k in set(CAPTIONS) - used if not any(q["title"] == k[0] and q["diagram"].get("traced") for q in out)}
        if stale:
            raise SystemExit("story.py refers to frames that do not exist: %s" % sorted(stale))
    out.sort(key=lambda q: q["order"])
    fams = []
    for fam, _, _, _ in PLAN:
        if fam not in [f["name"] for f in fams]:
            f = dict(FAMILIES[fam])
            f["name"] = fam
            f["problems"] = [q["id"] for q in out if q["family"] == fam]
            fams.append(f)
    with open(os.path.join(HERE, "lc150.json"), "w", encoding="utf-8") as fh:
        json.dump({"families": fams, "problems": out}, fh, ensure_ascii=False, indent=1)
    print("\nWrote %d problems in %d groups to lc150.json" % (len(out), len(fams)))


if __name__ == "__main__":
    main()
