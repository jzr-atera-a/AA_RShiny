"""Quick check of the LeetCode 150 tracers against the reference solutions (no full build). Usage: python3 trace_check.py [ids…]"""
import copy, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "lc150"))
import runner  # noqa: E402
import traces  # noqa: E402
B = {p["id"]: p for p in json.load(open(os.path.join(HERE, "lc150.json"), encoding="utf-8"))["problems"]}
want = sys.argv[1:] or sorted(traces.REG)
bad = 0
for pid in want:
    fn, args = traces.REG[pid]
    q = B[pid]
    try:
        rec, ans = fn(*copy.deepcopy(args)) if isinstance(args, list) else fn(copy.deepcopy(args))
        ns = runner.load(q["reference"], "reference.py", q.get("preamble"))
        got, _, _ = runner.call(ns, q, copy.deepcopy(args))
        ans = json.loads(json.dumps(ans))
        ok = runner.compare(q.get("compare", "exact"), ans, got, copy.deepcopy(args), ns) or ans == got
        n = len(rec.frames)
        if not ok or n < 3 or n > 60:
            bad += 1; print("FAIL %-6s %s: answer %r vs reference %r, %d steps" % (pid, q["title"], ans, got, n))
        else:
            print("ok   %-6s %-45s %2d steps" % (pid, q["title"][:45], n))
    except Exception as e:
        bad += 1; print("FAIL %-6s %s: %r" % (pid, q["title"], e))
print("\n%d tracers, %d failed" % (len(want), bad))
