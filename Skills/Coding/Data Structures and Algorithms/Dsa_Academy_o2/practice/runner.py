"""
DSA Academy — local test runner.

Runs a candidate's Python solution against a problem's tests, LeetCode style.

Usage:  python runner.py <job.json>

The job file is written by the Shiny app (practice/engine.R). Progress is
streamed on stdout as protocol lines so that the app can still name the test
that was running if the whole process has to be killed for taking too long:

    @@START <index>        a test is about to run
    @@DONE <json>          final result object

Everything the candidate prints is captured per test and returned in the JSON.
"""

import contextlib
import copy
import io
import json
import math
import os
import random
import signal
import sys
import time
import traceback
import tracemalloc

sys.setrecursionlimit(20000)

PREAMBLE = '''
from typing import *
from collections import *
from heapq import *
from bisect import *
from functools import *
from itertools import *
from math import inf, gcd, sqrt, ceil, floor, log2
import collections, heapq, bisect, math, itertools, functools, string, re, random, operator   # after the star imports, so bisect is the module

class ListNode:
    def __init__(self, val=0, next=None):
        self.val = val
        self.next = next
    def __repr__(self):
        return "ListNode(%r)" % (self.val,)

class TreeNode:
    def __init__(self, val=0, left=None, right=None):
        self.val = val
        self.left = left
        self.right = right
    def __repr__(self):
        return "TreeNode(%r)" % (self.val,)

class Node:
    """Generic node used by several problems (left/right, plus parent or next pointers)."""
    def __init__(self, val=0, left=None, right=None, parent=None, next=None):
        self.val = val
        self.left = left
        self.right = right
        self.parent = parent
        self.next = next
    def __repr__(self):
        return "Node(%r)" % (self.val,)

class NestedInteger:
    """LeetCode's NestedInteger interface: holds either a single integer or a list of NestedIntegers."""
    def __init__(self, value=None):
        self._int = value if isinstance(value, int) else None
        self._list = [] if not isinstance(value, int) else None
    def isInteger(self):
        return self._int is not None
    def getInteger(self):
        return self._int
    def getList(self):
        return self._list
    def setInteger(self, value):
        self._int, self._list = value, None
    def add(self, elem):
        if self._list is None:
            self._list, self._int = [], None
        self._list.append(elem)
    def __repr__(self):
        return repr(self._int) if self._int is not None else repr(self._list)
'''
PREAMBLE_LINES = PREAMBLE.count("\n")
OUT = sys.__stdout__

# Helpers available to test generators (problem "gens" code)
GEN_HELPERS = '''
def rand_tree(rng, n, lo=-1000, hi=1000, bst=False, distinct=True):
    """Random binary tree as a LeetCode level-order list. Shape comes from random BST
    insertion (expected depth O(log n)). With bst=True the values form a valid BST."""
    if n <= 0:
        return []
    keys = rng.sample(range(1, 10 * n + 1), n)
    left, right = {}, {}
    root = keys[0]
    for k in keys[1:]:
        cur = root
        while True:
            side = left if k < cur else right
            if cur in side:
                cur = side[cur]
            else:
                side[cur] = k
                break
    if bst:
        val = {k: k for k in keys}
    elif distinct and hi - lo + 1 >= n:
        val = dict(zip(keys, rng.sample(range(lo, hi + 1), n)))
    else:
        val = {k: rng.randint(lo, hi) for k in keys}
    out, q, head = [], [root], 0
    while head < len(q):
        k = q[head]
        head += 1
        if k is None:
            out.append(None)
            continue
        out.append(val[k])
        q.append(left.get(k))
        q.append(right.get(k))
    while out and out[-1] is None:
        out.pop()
    return out


def tree_values(level):
    return [v for v in level if v is not None]
'''


def emit(line):
    OUT.write(line + "\n")
    OUT.flush()


class TimeLimit(Exception):
    pass


HAS_ALARM = hasattr(signal, "SIGALRM") and hasattr(signal, "setitimer")


def _alarm(signum, frame):
    raise TimeLimit()


if HAS_ALARM:
    signal.signal(signal.SIGALRM, _alarm)


@contextlib.contextmanager
def time_limit(seconds):
    if HAS_ALARM:
        signal.setitimer(signal.ITIMER_REAL, seconds)
    try:
        yield
    finally:
        if HAS_ALARM:
            signal.setitimer(signal.ITIMER_REAL, 0)


# ── Conversions between JSON values and Python objects ─────────────────────────
def build_list(ns, values):
    dummy = ns["ListNode"]()
    tail = dummy
    for v in values or []:
        tail.next = ns["ListNode"](v)
        tail = tail.next
    return dummy.next


def build_tree(ns, values):
    if not values or values[0] is None:
        return None
    T = ns["TreeNode"]
    root = T(values[0])
    queue = [root]
    i, head = 1, 0
    while head < len(queue) and i < len(values):
        node = queue[head]
        head += 1
        if i < len(values) and values[i] is not None:
            node.left = T(values[i])
            queue.append(node.left)
        i += 1
        if i < len(values) and values[i] is not None:
            node.right = T(values[i])
            queue.append(node.right)
        i += 1
    return root


def list_to_json(node):
    out, seen = [], 0
    while node is not None:
        out.append(node.val)
        node = node.next
        seen += 1
        if seen > 2_000_000:
            raise ValueError("The returned linked list appears to contain a cycle.")
    return out


def tree_to_json(root):
    if root is None:
        return []
    out, queue, head = [], [root], 0
    while head < len(queue):
        node = queue[head]
        head += 1
        if node is None:
            out.append(None)
            continue
        out.append(node.val)
        queue.append(node.left)
        queue.append(node.right)
        if len(queue) > 4_000_000:
            raise ValueError("The returned tree is too large or contains a cycle.")
    while out and out[-1] is None:
        out.pop()
    return out


def find_node(root, val):
    stack = [root]
    while stack:
        n = stack.pop()
        if n is None:
            continue
        if n.val == val:
            return n
        stack.append(n.left)
        stack.append(n.right)
    return None


def build_nested(ns, value):
    NI = ns["NestedInteger"]
    if isinstance(value, int):
        return NI(value)
    ni = NI()
    for v in value:
        ni.add(build_nested(ns, v))
    return ni


def build_node_tree(ns, values, parents=False):
    t = build_tree(ns, values)
    N = ns["Node"]
    def conv(x, par):
        if x is None:
            return None
        n = N(x.val)
        if parents:
            n.parent = par
        n.left, n.right = conv(x.left, n), conv(x.right, n)
        return n
    return conv(t, None)


# Nodes built from the test input. A returned structure that reuses them is not a copy (Copy List with Random
# Pointer, Clone Graph): to_json reports that instead of a value.
_INPUT_IDS = set()


def build_random_list(ns, value):
    """[[val, random_index or None], ...] -> head of a list of Node(val) with .next and .random."""
    N = ns["Node"]
    nodes = [N(v[0]) for v in value or []]
    for i, n in enumerate(nodes):
        n.next = nodes[i + 1] if i + 1 < len(nodes) else None
        r = value[i][1]
        n.random = nodes[r] if r is not None else None
        _INPUT_IDS.add(id(n))
    return nodes[0] if nodes else None


def random_list_to_json(head):
    out, idx, cur = [], {}, head
    while cur is not None:
        if id(cur) in _INPUT_IDS:
            return "invalid: the result reuses nodes of the original list (it must be a deep copy)"
        idx[id(cur)] = len(out)
        out.append(cur)
        cur = cur.next
        if len(out) > 2_000_000:
            return "invalid: the returned list has a cycle"
    res = []
    for n in out:
        r = getattr(n, "random", None)
        if r is not None and id(r) not in idx:
            return "invalid: a random pointer points outside the returned list"
        res.append([n.val, idx[id(r)] if r is not None else None])
    return res


def build_graph(ns, adj):
    """Adjacency list (node i+1 has neighbours adj[i]) -> node 1, or None for an empty graph."""
    if not adj:
        return None
    N = ns["Node"]
    nodes = [N(i + 1) for i in range(len(adj))]
    for i, nb in enumerate(adj):
        nodes[i].neighbors = [nodes[j - 1] for j in nb]
        _INPUT_IDS.add(id(nodes[i]))
    return nodes[0]


def graph_to_json(node):
    if node is None:
        return []
    seen, q, head = {id(node): node}, [node], 0
    while head < len(q):
        n = q[head]; head += 1
        if id(n) in _INPUT_IDS:
            return "invalid: the result reuses nodes of the original graph (it must be a deep copy)"
        for m in getattr(n, "neighbors", None) or []:
            if id(m) not in seen:
                seen[id(m)] = m
                q.append(m)
    by_val = {}
    for n in q:
        if n.val in by_val:
            return "invalid: two different nodes have the value %r" % (n.val,)
        by_val[n.val] = n
    size = max(by_val)
    return [sorted(m.val for m in (by_val[v].neighbors or [])) if v in by_val else [] for v in range(1, size + 1)]


def build_next_tree(ns, values):
    """Level-order list -> tree of Node(val) with .left/.right and .next = None."""
    t = build_tree(ns, values)
    N = ns["Node"]
    def conv(x):
        if x is None:
            return None
        n = N(x.val)
        n.left, n.right, n.next = conv(x.left), conv(x.right), None
        return n
    return conv(t)


def next_tree_to_json(root):
    """LeetCode's format: each level read through the .next pointers, followed by '#'."""
    out, start, guard = [], root, 0
    while start is not None:
        nxt_start, cur = None, start
        while cur is not None:
            out.append(cur.val)
            if nxt_start is None:
                nxt_start = cur.left or cur.right
            cur = cur.next
            guard += 1
            if guard > 2_000_000:
                return "invalid: the next pointers form a cycle"
        out.append("#")
        start = nxt_start
    return out


def build_cycle_list(ns, value):
    """[values, pos] -> head of a list whose tail links back to node pos (pos = -1: no cycle)."""
    vals, pos = value
    head = build_list(ns, vals)
    if pos is not None and pos >= 0 and head is not None:
        nodes, cur = [], head
        while cur is not None:
            nodes.append(cur)
            cur = cur.next
        nodes[-1].next = nodes[pos]
    return head


def quad_to_json(root):
    """LeetCode's quad-tree serialisation: level order of [isLeaf, val], None for the children of a leaf."""
    out, q, head = [], [root], 0
    while head < len(q):
        n = q[head]; head += 1
        if n is None:
            out.append(None)
            continue
        leaf = bool(n.isLeaf)
        out.append([1 if leaf else 0, (1 if n.val else 0) if leaf else 1])
        if leaf:
            q.extend([None] * 4)
        else:
            q.extend([n.topLeft, n.topRight, n.bottomLeft, n.bottomRight])
        if len(q) > 4_000_000:
            return "invalid: the quad tree is too large or has a cycle"
    while out and out[-1] is None:
        out.pop()
    return out


def to_py(ns, typ, value, converted):
    """JSON value -> argument object."""
    if typ == "RandomList":
        return build_random_list(ns, value)
    if typ == "GraphNode":
        return build_graph(ns, value)
    if typ == "NextTree":
        return build_next_tree(ns, value)
    if typ == "CycleList":
        return build_cycle_list(ns, value)
    if typ == "NestedInteger[]":
        return [build_nested(ns, v) for v in value]
    if typ in ("NodeTree", "ParentTree"):
        return build_node_tree(ns, value, parents=(typ == "ParentTree"))
    if typ.startswith("ParentNode@") or typ.startswith("Node@"):
        return find_node(converted[int(typ.split("@")[1])], value)
    if typ == "ListNode":
        return build_list(ns, value)
    if typ == "ListNode[]":
        return [build_list(ns, v) for v in value]
    if typ == "TreeNode":
        return build_tree(ns, value)
    if typ.startswith("TreeNode@"):
        idx = int(typ.split("@")[1])
        return find_node(converted[idx], value)
    return copy.deepcopy(value)


def jsonable(x):
    if isinstance(x, (str, int, float, bool)) or x is None:
        if isinstance(x, float) and (math.isnan(x) or math.isinf(x)):
            return repr(x)
        return x
    if isinstance(x, (list, tuple)):
        return [jsonable(v) for v in x]
    if isinstance(x, (set, frozenset)):
        return sorted((jsonable(v) for v in x), key=lambda v: json.dumps(v))
    if isinstance(x, dict):
        return {str(k): jsonable(v) for k, v in x.items()}
    if hasattr(x, "__iter__") and not hasattr(x, "val"):
        return [jsonable(v) for v in x]
    return repr(x)


def to_json(typ, value):
    """Return value -> JSON value."""
    if typ == "RandomList":
        return random_list_to_json(value)
    if typ == "GraphNode":
        return graph_to_json(value)
    if typ == "NextTree":
        return next_tree_to_json(value)
    if typ == "QuadTree":
        return quad_to_json(value)
    if typ == "ListNode":
        return list_to_json(value)
    if typ == "TreeNode":
        return tree_to_json(value)
    if typ in ("TreeNode.val", "Node.val"):
        return None if value is None else getattr(value, "val", repr(value))
    if typ == "CircularDLL":
        return circular_to_json(value)
    return jsonable(value)


def circular_to_json(head):
    """Values of a circular doubly linked list (via .right), checking every .left link is consistent."""
    if head is None:
        return []
    out, cur, seen = [], head, 0
    while True:
        out.append(cur.val)
        nxt = cur.right
        if nxt is None:
            return "invalid: the list is not circular (a right pointer is None)"
        if nxt.left is not cur:
            return "invalid: node %r.right.left does not point back to it" % (cur.val,)
        cur = nxt
        seen += 1
        if cur is head:
            return out
        if seen > 2_000_000:
            return "invalid: never returned to the head"


# ── Comparison ─────────────────────────────────────────────────────────────────
def key(v):
    return json.dumps(v, sort_keys=True)


def approx(a, b, tol=1e-5):
    if isinstance(a, bool) or isinstance(b, bool):
        return a is b or a == b and type(a) == type(b)
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return abs(a - b) <= tol * max(1.0, abs(b))
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(approx(x, y, tol) for x, y in zip(a, b))
    return a == b


def strict_equal(a, b):
    if isinstance(b, bool) or isinstance(a, bool):
        return type(a) == type(b) and a == b
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(strict_equal(x, y) for x, y in zip(a, b))
    if isinstance(a, float) or isinstance(b, float):
        return approx(a, b)
    return a == b


def compare(mode, got, exp, args, ref_ns):
    if mode == "custom":
        return bool(ref_ns["check"](copy.deepcopy(args), got, exp))
    if mode == "float":
        return approx(got, exp)
    if mode == "unordered":
        if not isinstance(got, list):
            return False
        return sorted(map(key, got)) == sorted(map(key, exp))
    if mode == "unordered_nested":
        if not isinstance(got, list) or not all(isinstance(g, list) for g in got):
            return False
        norm = lambda xs: sorted(key(sorted(map(key, inner))) for inner in xs)
        return norm(got) == norm(exp)
    return strict_equal(got, exp)


# ── Loading code ───────────────────────────────────────────────────────────────
def load(code, filename, extra=None):
    ns = {"__name__": "__solution__"}
    exec(compile(PREAMBLE, "<preamble>", "exec"), ns)
    if extra:                                   # problem-specific classes (e.g. the Node of Clone Graph)
        exec(compile(extra, "<preamble>", "exec"), ns)
    exec(compile(code, filename, "exec"), ns)
    return ns


def short_traceback(exc, filename="solution.py"):
    tb = traceback.extract_tb(exc.__traceback__)
    frames = [f for f in tb if f.filename == filename]
    line = frames[-1].lineno if frames else None
    lines = []
    for f in frames[-4:]:
        lines.append('  line %d, in %s\n    %s' % (f.lineno, f.name, (f.line or "").strip()))
    name = type(exc).__name__
    msg = str(exc)
    if isinstance(exc, RecursionError):
        msg = "maximum recursion depth exceeded — is a base case missing, or is the recursion too deep for this input?"
    text = ("Traceback (most recent call last):\n" + "\n".join(lines) + "\n" if lines else "") + "%s: %s" % (name, msg)
    return text, line


def display_args(params, args):
    out = []
    for p, a in zip(params, args):
        s = json.dumps(a)
        if len(s) > 240:
            n = len(a) if isinstance(a, (list, str)) else None
            s = s[:220] + " …" + (" (length %d)" % n if n is not None else "")
        out.append("%s = %s" % (p["name"], s))
    return out


def clip(v, n=600):
    s = json.dumps(v)
    return s if len(s) <= n else s[: n - 20] + " … (truncated)"


# ── Executing one test ─────────────────────────────────────────────────────────
def call(ns, prob, args, mem=False):
    """Run one test against the solution namespace ns. Returns (json_output, seconds, stdout).
    With mem=True the peak memory (bytes) allocated by the solution while it runs is returned instead of the
    seconds. Inputs are built before measuring starts, so only what the solution itself allocates is counted."""
    _INPUT_IDS.clear()                          # ids from earlier tests may be reused by new objects
    buf = io.StringIO()
    if prob["kind"] == "design":
        if mem:
            tracemalloc.start()
        ops, opargs = args["ops"], args["args"]
        cls = ns[prob["cls"]]
        out = []
        start = time.perf_counter()
        with contextlib.redirect_stdout(buf):
            obj = None
            for op, a in zip(ops, opargs):
                if obj is None:
                    ctor = prob.get("ctor_types")
                    if ctor:
                        conv = []
                        for t, v in zip(ctor, a):
                            conv.append(to_py(ns, t, v, conv))
                        obj = cls(*conv)
                    else:
                        obj = cls(*copy.deepcopy(a))
                    out.append(None)
                else:
                    out.append(jsonable(getattr(obj, op)(*copy.deepcopy(a))))
        if mem:
            peak = tracemalloc.get_traced_memory()[1]
            tracemalloc.stop()
            return out, peak, buf.getvalue()
        return out, time.perf_counter() - start, buf.getvalue()
    params = prob["params"]
    converted = []
    for p, a in zip(params, args):
        converted.append(to_py(ns, p["type"], a, converted))
    method = getattr(ns[prob["cls"]](), prob["method"])
    passed = [c for p, c in zip(params, converted) if p.get("pass", True)]
    if mem:
        tracemalloc.start()
    start = time.perf_counter()
    try:
        with contextlib.redirect_stdout(buf):
            ret = method(*passed)
    finally:
        elapsed = time.perf_counter() - start
        if mem:
            elapsed = tracemalloc.get_traced_memory()[1]
            tracemalloc.stop()
    if prob.get("ret_inplace") is not None:      # e.g. Remove Element: the returned k AND the array after the call
        i = prob["ret_inplace"]
        result = [to_json(prob["returns"], ret), to_json(params[i]["type"], converted[i])]
    elif prob.get("inplace") is not None:
        i = prob["inplace"]
        result = to_json(params[i]["type"], converted[i])
    else:
        result = to_json(prob["returns"], ret)
    return result, elapsed, buf.getvalue()


def parse_custom(prob, text):
    lines = [ln for ln in (text or "").splitlines() if ln.strip()]
    per = 2 if prob["kind"] == "design" else len(prob["params"])
    if not lines:
        return [], None
    if len(lines) % per:
        return None, "Each custom test needs %d line(s) — one JSON value per %s. Got %d line(s)." % (
            per, "line: the operations list, then the arguments list" if prob["kind"] == "design" else "parameter", len(lines))
    cases = []
    for i in range(0, len(lines), per):
        try:
            vals = [json.loads(ln) for ln in lines[i:i + per]]
        except Exception as e:
            return None, "Custom input line %d is not valid JSON (%s). Strings need double quotes; use true/false/null." % (i + 1, e)
        cases.append({"ops": vals[0], "args": vals[1]} if prob["kind"] == "design" else vals)
    return cases, None


def main():
    job = json.load(open(sys.argv[1], encoding="utf-8"))
    mode = job.get("mode", "run")
    if "problem_id" in job:
        # The app only sends the problem id; tests come straight from the bank file.
        bank_path = job.get("bank") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "problems.json")
        data = json.load(open(bank_path, encoding="utf-8"))
        if isinstance(data, dict):            # lc150.json: {"families": [...], "problems": [...]}
            data = data["problems"]
        bank = {p["id"]: p for p in data}
        prob = bank[job["problem_id"]]
        job["tests"] = [t for t in prob["tests"] if mode == "submit" or not t["hidden"]]
        job["gens"] = prob.get("gens", []) if mode == "submit" else []
    else:
        prob = job["problem"]
    result = {"status": "ok", "cases": [], "mode": mode}

    # 1. Compile the candidate's code
    try:
        compile(job["code"], "solution.py", "exec")
    except SyntaxError as e:
        hint = ""
        if isinstance(e, (IndentationError, TabError)):
            hint = ("Python uses indentation as syntax. Inside class Solution the method line is indented 4 spaces "
                    "and its body 8 spaces; each nested block adds 4 more. Do not mix tabs and spaces.")
        result.update(status="compile_error", verdict="Compile Error",
                      error={"type": type(e).__name__, "msg": e.msg, "line": e.lineno, "offset": e.offset,
                             "text": (e.text or "").rstrip("\n"), "hint": hint})
        emit("@@DONE " + json.dumps(result))
        return

    try:
        ref_ns = load(prob["reference"], "reference.py", prob.get("preamble"))
    except Exception as e:
        result.update(status="setup_error", verdict="Internal Error", error={"msg": "Reference solution failed to load: %r" % e})
        emit("@@DONE " + json.dumps(result))
        return

    try:
        with contextlib.redirect_stdout(io.StringIO()):
            user_ns = load(job["code"], "solution.py", prob.get("preamble"))
    except Exception as e:
        text, line = short_traceback(e)
        result.update(status="compile_error", verdict="Runtime Error",
                      error={"type": type(e).__name__, "msg": text, "line": line, "hint": "The error happened while defining your code, before any test ran."})
        emit("@@DONE " + json.dumps(result))
        return

    need = prob["cls"]
    if need not in user_ns or not isinstance(user_ns[need], type):
        result.update(status="compile_error", verdict="Compile Error",
                      error={"type": "NameError", "msg": "Your code must define class %s." % need, "line": None,
                             "hint": "Keep the class and method names from the starter code."})
        emit("@@DONE " + json.dumps(result))
        return
    if prob["kind"] != "design" and not hasattr(user_ns[need], prob["method"]):
        result.update(status="compile_error", verdict="Compile Error",
                      error={"type": "AttributeError", "msg": "class %s has no method %s()." % (need, prob["method"]), "line": None,
                             "hint": "Check the method name and that it is indented inside the class (4 spaces)."})
        emit("@@DONE " + json.dumps(result))
        return

    # 2. Assemble the test list
    tests = []
    for t in job.get("tests", []):
        tests.append({"name": t.get("name", "Test"), "hidden": bool(t.get("hidden")), "args": t["args"],
                      "expected": t.get("expected"), "has_expected": "expected" in t, "gen": False})
    if mode == "run":
        custom, err = parse_custom(prob, job.get("custom", ""))
        if err:
            result.update(status="input_error", verdict="Invalid Input", error={"msg": err})
            emit("@@DONE " + json.dumps(result))
            return
        for i, c in enumerate(custom):
            tests.append({"name": "Custom %d" % (i + 1), "hidden": False, "args": c, "expected": None, "has_expected": False, "gen": False, "custom": True})
    else:
        for g in job.get("gens", []):
            gns = {}
            exec(GEN_HELPERS, gns)
            exec(g["code"], gns)
            for k in range(g.get("count", 1)):
                rng = random.Random(g.get("seed", 7) * 1000 + k)
                tests.append({"name": g.get("name", "Generated") + ("" if g.get("count", 1) == 1 else " %d" % (k + 1)),
                              "hidden": True, "args": gns["gen"](rng), "expected": None, "has_expected": False, "gen": True})

    total = len(tests)
    result["total"] = total
    passed = 0
    user_ms = ref_ms = 0.0
    verdict = "Accepted"

    for idx, t in enumerate(tests):
        case = {"name": t["name"], "hidden": t["hidden"], "index": idx}
        if prob["kind"] == "design":
            case["input"] = ["operations = " + clip(t["args"]["ops"], 300), "arguments = " + clip(t["args"]["args"], 300)]
        else:
            case["input"] = display_args(prob["params"], t["args"])

        # expected value (and reference timing) from the reference solution when not given
        ref_time = None
        if not t["has_expected"]:
            try:
                exp, ref_time, _ = call(ref_ns, prob, t["args"])
                t["expected"] = exp
            except Exception as e:
                if t.get("custom"):
                    case["expected"] = None
                    case["note"] = "The reference solution rejected this input (%s). Check that it satisfies the constraints." % type(e).__name__
                    t["expected"] = None
                else:
                    raise
        case["expected"] = clip(t["expected"]) if t["expected"] is not None else None

        limit = 2.0
        if ref_time is not None and t["gen"]:
            limit = max(prob.get("min_limit", 1.0), prob.get("time_factor", 8) * ref_time + 0.3)
        case["limit_ms"] = round(limit * 1000)

        emit("@@START %d" % idx)
        got = None
        try:
            with time_limit(limit + 0.05):
                got, secs, out = call(user_ns, prob, t["args"])
            case["ms"] = round(secs * 1000, 2)
            case["stdout"] = out[-2000:]
            case["output"] = clip(got)
            if secs > limit:
                case["verdict"] = "TLE"
            elif t["expected"] is None:
                case["verdict"] = "NA"
            else:
                case["verdict"] = "AC" if compare(prob.get("compare", "exact"), got, t["expected"], t["args"], ref_ns) else "WA"
        except TimeLimit:
            case["verdict"] = "TLE"
            case["ms"] = round(limit * 1000)
        except MemoryError:
            case["verdict"] = "MLE"
        except Exception as e:
            text, line = short_traceback(e)
            case["verdict"] = "RE"
            case["error"] = text
            case["line"] = line

        # Speed and memory: the solution's peak memory, and the reference's time and memory on the same input
        if job.get("metrics") and case["verdict"] in ("AC", "NA") and case.get("ms") is not None and case["ms"] < 1500:
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    case["kb"] = round(call(user_ns, prob, t["args"], mem=True)[1] / 1024, 1)
                    if ref_time is None:
                        ref_time = call(ref_ns, prob, t["args"])[1]
                    case["ref_kb"] = round(call(ref_ns, prob, t["args"], mem=True)[1] / 1024, 1)
            except Exception:
                pass
        if ref_time is not None:
            case["ref_ms"] = round(ref_time * 1000, 2)
            if t["gen"] and case.get("ms") is not None:
                user_ms += case["ms"]
                ref_ms += case["ref_ms"]
        result["cases"].append(case)

        if case["verdict"] in ("AC", "NA"):
            passed += 1
        elif mode == "submit":
            verdict = {"WA": "Wrong Answer", "RE": "Runtime Error", "TLE": "Time Limit Exceeded", "MLE": "Memory Limit Exceeded"}[case["verdict"]]
            break
        else:
            verdict = "Wrong Answer" if verdict == "Accepted" else verdict

    if mode == "run":
        bad = [c for c in result["cases"] if c["verdict"] not in ("AC", "NA")]
        verdict = "Accepted" if not bad else {"WA": "Wrong Answer", "RE": "Runtime Error", "TLE": "Time Limit Exceeded", "MLE": "Memory Limit Exceeded"}[bad[0]["verdict"]]
    result.update(verdict=verdict, passed=passed, user_ms=round(user_ms, 1), ref_ms=round(ref_ms, 1))
    if job.get("metrics"):
        cs = [c for c in result["cases"] if c.get("ms") is not None and c["verdict"] in ("AC", "NA")]
        if cs:
            big = max(cs, key=lambda c: c["ms"])           # the slowest test says most about speed
            result["metrics"] = {
                "runtime_ms": round(sum(c["ms"] for c in cs), 3),
                "ref_runtime_ms": round(sum(c.get("ref_ms") or 0 for c in cs), 3),
                "memory_kb": max((c.get("kb") or 0) for c in cs),
                "ref_memory_kb": max((c.get("ref_kb") or 0) for c in cs),
                "slowest_test": big["name"], "slowest_ms": big["ms"], "slowest_ref_ms": big.get("ref_ms"),
                "tests_measured": len(cs)}
    emit("@@DONE " + json.dumps(result))


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # never leave the app without an answer
        emit("@@DONE " + json.dumps({"status": "setup_error", "verdict": "Internal Error",
                                     "error": {"msg": "".join(traceback.format_exception(type(e), e, e.__traceback__))[-1500:]}}))
