"""Build practice/lc150_solutions.json: for every LeetCode 150 problem, the solution set (your idea, standard,
optimal), each checked against every test of the problem, timed and memory-measured, and traced line by line on
example 1 so the app can step through the code.

Usage: python3 build_solutions.py [ids...]
"""
import copy, json, os, re, sys, time, types
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import runner  # noqa: E402
from lc150_solutions import SOL  # noqa: E402

FILE = "sol.py"
MAX_RAW, MAX_FRAMES, MAX_VARS = 4000, 90, 10


def render(v, depth=0):
    """Short readable value for the variables panel."""
    try:
        name = type(v).__name__
        if v is None or isinstance(v, (bool, int, float)):
            s = repr(v) if not isinstance(v, float) else ("%.4g" % v)
        elif isinstance(v, str):
            s = repr(v if len(v) <= 40 else v[:37] + "…")
        elif name == "ListNode":
            vals, n, seen = [], v, set()
            while n is not None and id(n) not in seen and len(vals) < 9:
                seen.add(id(n)); vals.append(str(n.val)); n = n.next
            s = " → ".join(vals) + (" → …" if n is not None else "")
        elif name in ("TreeNode", "Node"):
            s = "%s(%s)" % (name, getattr(v, "val", "?"))
        elif isinstance(v, (list, tuple, deque_type)):
            items = list(v)
            if depth >= 2:
                s = "[…%d]" % len(items)
            else:
                shown = [render(x, depth + 1) for x in items[:10]]
                s = "[" + ", ".join(shown) + (", …%d" % len(items) if len(items) > 10 else "") + "]"
                if isinstance(v, tuple):
                    s = "(" + s[1:-1] + ")"
        elif isinstance(v, dict):
            items = list(v.items())[:6]
            s = "{" + ", ".join("%s: %s" % (render(a, 2), render(b, depth + 1)) for a, b in items) + (", …" if len(v) > 6 else "") + "}"
        elif isinstance(v, (set, frozenset)):
            items = list(v)[:8]
            s = "{" + ", ".join(render(x, 2) for x in items) + (", …" if len(v) > 8 else "") + "}"
        else:
            return None
        return s if len(s) <= 90 else s[:87] + "…"
    except Exception:
        return None


from collections import deque as deque_type  # noqa: E402


def trace_run(code, prob, args):
    """Run once with a line tracer; return (frames, total_lines)."""
    ns = runner.load(code, FILE, prob.get("preamble"))
    raw, total = [], [0]
    fids, last = {}, {}

    def local_tracer(frame, event, arg):
        if frame.f_code.co_filename != FILE:
            return local_tracer
        if event in ("line", "return"):
            total[0] += 1
            if len(raw) < MAX_RAW:
                fid = fids.setdefault(id(frame), len(fids))
                depth, f = 0, frame
                while f is not None:
                    if f.f_code.co_filename == FILE:
                        depth += 1
                    f = f.f_back
                cur = {}
                for k, v in frame.f_locals.items():
                    if k == "self" or k.startswith("__") or isinstance(v, (types.FunctionType, types.ModuleType, type)):
                        continue
                    r = render(v)
                    if r is not None:
                        cur[k] = r
                prev = last.get(fid, {})
                changed = {k: v for k, v in cur.items() if prev.get(k) != v}
                last[fid] = cur
                ev = [frame.f_lineno, fid, depth, frame.f_code.co_name, changed]
                if event == "return":
                    ev.append(render(arg) or "…")
                raw.append(ev)
        return local_tracer

    def global_tracer(frame, event, arg):
        return local_tracer if frame.f_code.co_filename == FILE else None

    sys.settrace(global_tracer)
    try:
        out, _, _ = runner.call(ns, prob, copy.deepcopy(args))
    finally:
        sys.settrace(None)
    return raw, total[0], out


def sample(raw):
    """Keep at most MAX_FRAMES events; merge the variable changes of skipped events into the kept ones."""
    if len(raw) <= MAX_FRAMES:
        return raw
    keep = set(round(i * (len(raw) - 1) / (MAX_FRAMES - 1)) for i in range(MAX_FRAMES))
    out, pending = [], {}
    for i, ev in enumerate(raw):
        acc = pending.setdefault(ev[1], {})
        acc.update(ev[4])
        if i in keep:
            ev = list(ev); ev[4] = dict(acc); pending[ev[1]] = {}
            out.append(ev)
    return out


def check_all(code, prob, ref_ns):
    ns = runner.load(code, FILE, prob.get("preamble"))
    passed, secs, peak, fails = 0, 0.0, 0, []
    for t in prob["tests"]:
        try:
            with runner.time_limit(10):
                got, s, _ = runner.call(ns, prob, copy.deepcopy(t["args"]))
            ok = runner.compare(prob.get("compare", "exact"), got, t["expected"], copy.deepcopy(t["args"]), ref_ns)
            if ok:
                passed += 1
                secs += s
                with runner.time_limit(10):
                    _, p, _ = runner.call(ns, prob, copy.deepcopy(t["args"]), mem=True)
                peak = max(peak, p)
            else:
                fails.append("%s: got %s" % (t.get("name", "test"), json.dumps(got)[:120]))
        except Exception as e:
            fails.append("%s: %s" % (t.get("name", "test"), repr(e)[:160]))
    return passed, len(prob["tests"]), secs, peak, fails


def main():
    probs = {p["id"]: p for p in json.load(open(os.path.join(HERE, "lc150.json"), encoding="utf-8"))["problems"]}
    want = sys.argv[1:] or list(probs)
    out_path = os.path.join(HERE, "lc150_solutions.json")
    result = json.load(open(out_path, encoding="utf-8")) if sys.argv[1:] and os.path.exists(out_path) else {}
    bad = 0
    for pid in want:
        p = probs[pid]
        sols = [dict(s) for s in SOL.get(pid, [])]
        if not any(s["label"] == "Optimal" for s in sols):
            ref = p["reference"].split("\ndef check(")[0].rstrip() + "\n"
            cx = p.get("complexity", "")
            t_, _, s_ = cx.partition("·")
            sols.append(dict(label="Optimal", title=p.get("pattern", "Reference solution"), time=re.sub(r"\s*time$", "", t_.strip()) or cx,
                             space=re.sub(r"\s*space$", "", s_.strip()) or "see the complexity", idea=p.get("approach", ""), code=ref))
        order = {"Your idea": 0, "Standard": 1, "Optimal": 2}
        sols.sort(key=lambda s: order[s["label"]])
        ref_ns = runner.load(p["reference"], "reference.py", p.get("preamble"))
        ex_args = p["tests"][0]["args"]
        big = None
        if p.get("gens"):
            import random as _r
            g = {}; exec(runner.GEN_HELPERS, g)          # gens may use helpers such as rand_tree
            exec(p["gens"][0]["code"], g)
            big = g["gen"](_r.Random(1))
        for s in sols:
            if big is not None:
                try:
                    ns2 = runner.load(s["code"], FILE, p.get("preamble"))
                    with runner.time_limit(4):
                        _, bs, _ = runner.call(ns2, p, copy.deepcopy(big))
                    s["big_ms"] = round(bs * 1000, 1)
                except Exception as e:
                    s["big_ms"] = None
                    s["big_note"] = "over 4 s" if "imit" in repr(e) or "Timeout" in repr(e) else repr(e)[:80]
                s["big_name"] = p["gens"][0].get("name", "Large input")
            passed, total, secs, peak, fails = check_all(s["code"], p, ref_ns)
            s.update(passed=passed, total=total, ms=round(secs * 1000, 3), peak_kb=round(peak / 1024, 1))
            if fails:
                s["fails"] = fails[:3]
            try:
                raw, lines, outv = trace_run(s["code"], p, ex_args)
                s["trace"] = sample(raw)
                s["lines_run"] = lines
                s["trace_out"] = json.dumps(outv)[:200]
            except Exception as e:
                s["trace"], s["lines_run"] = [], 0
                s["trace_error"] = repr(e)[:200]
            flag = "ok " if passed == total and s["trace"] else "BAD"
            if flag == "BAD":
                bad += 1
            print("%s %-6s %-10s %2d/%2d tests  %4d lines  %8.2f ms  %8.1f KB  %s" % (
                flag, pid, s["label"], passed, total, s["lines_run"], s["ms"], s["peak_kb"], "; ".join(fails[:1])[:90]))
        result[pid] = {"example": p["tests"][0].get("name", "Example 1"), "example_args": json.dumps(ex_args)[:300],
                       "solutions": sols}
    with open(out_path, "w", encoding="utf-8") as fh:
        json.dump(result, fh, ensure_ascii=False, separators=(",", ":"))
    print("\n%d problems, %d solution sets with problems; wrote %s (%.1f MB)" % (len(want), bad, out_path, os.path.getsize(out_path) / 1e6))


if __name__ == "__main__":
    main()
