"""AgentForge Academy - Python lab runner.

Usage: python runner.py <job.json>
Job: {"code": user code, "reference": reference solution, "setup": shared helper code,
      "tests": [{"name":..., "expr": python expression, "tol": 1e-6, "kind": "eq" | "true"}], "timeout": seconds per test}
Each test expression is evaluated twice: against the reference solution (the expected value) and against the
learner's code (the value got). Values are compared with a tolerance, recursively. The result is printed as one line
"@@RESULT <json>". Code runs on this computer with your permissions: run the app locally only.
"""
import contextlib, io, json, math, os, sys, threading, time, traceback

def norm(v):
    if isinstance(v, tuple): return [norm(x) for x in v]
    if isinstance(v, list): return [norm(x) for x in v]
    if isinstance(v, set): return sorted([norm(x) for x in v], key=repr)
    if isinstance(v, dict): return {str(k): norm(x) for k, x in v.items()}
    return v

def close(a, b, tol):
    if isinstance(a, bool) or isinstance(b, bool): return a == b
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        if isinstance(a, float) and math.isnan(a): return isinstance(b, float) and math.isnan(b)
        return abs(a - b) <= tol * max(1.0, abs(a), abs(b))
    if isinstance(a, list) and isinstance(b, list): return len(a) == len(b) and all(close(x, y, tol) for x, y in zip(a, b))
    if isinstance(a, dict) and isinstance(b, dict): return set(a) == set(b) and all(close(a[k], b[k], tol) for k in a)
    return a == b

def short(v, n=300):
    s = repr(v)
    return s if len(s) <= n else s[:n] + "..."

def run_with_timeout(fn, seconds):
    box = {}
    def target():
        try: box["v"] = fn()
        except BaseException as e: box["e"] = e; box["tb"] = traceback.format_exc(limit=3)
    t = threading.Thread(target=target, daemon=True); t.start(); t.join(seconds)
    if t.is_alive(): return None, TimeoutError("took longer than %s s (infinite loop or too slow?)" % seconds), ""
    return box.get("v"), box.get("e"), box.get("tb", "")

def main():
    job = json.load(open(sys.argv[1], encoding="utf-8"))
    out = {"status": "ok", "tests": [], "stdout": "", "passed": 0, "total": len(job.get("tests", []))}
    setup = job.get("setup") or ""
    ref_ns, user_ns = {"__name__": "reference"}, {"__name__": "solution"}
    try:
        exec(compile(setup + "\n" + job.get("reference", ""), "<reference>", "exec"), ref_ns)
    except Exception as e:
        out.update(status="internal_error", error="The reference solution failed: %s" % e); print("@@RESULT " + json.dumps(out)); return
    buf = io.StringIO()
    try:
        code = compile(job.get("code", ""), "solution.py", "exec")
    except SyntaxError as e:
        out.update(status="compile_error", error="SyntaxError on line %s: %s" % (e.lineno, e.msg), line=e.lineno, text=(e.text or "").rstrip())
        print("@@RESULT " + json.dumps(out)); return
    with contextlib.redirect_stdout(buf):
        _, err, tb = run_with_timeout(lambda: exec(compile(setup, "<setup>", "exec"), user_ns) or exec(code, user_ns), job.get("timeout", 5))
    if err is not None:
        out.update(status="runtime_error", error="%s: %s" % (type(err).__name__, err), trace=tb, stdout=buf.getvalue()[-4000:])
        print("@@RESULT " + json.dumps(out)); return
    for t in job.get("tests", []):
        tol = float(t.get("tol", 1e-6)); kind = t.get("kind", "eq"); rec = {"name": t["name"], "expr": t["expr"]}
        if kind == "true": exp, e1 = True, None
        else:
            exp, e1, _ = run_with_timeout(lambda: eval(t["expr"], ref_ns), 10)
        if e1 is not None:
            rec.update(passed=False, error="reference failed: %s" % e1); out["tests"].append(rec); continue
        t0 = time.perf_counter()
        with contextlib.redirect_stdout(buf):
            got, e2, tb2 = run_with_timeout(lambda: eval(t["expr"], user_ns), job.get("timeout", 5))
        rec["ms"] = round((time.perf_counter() - t0) * 1000, 2)
        if e2 is not None:
            rec.update(passed=False, error="%s: %s" % (type(e2).__name__, e2), expected=short(exp))
        else:
            ok = bool(got) if kind == "true" else close(norm(got), norm(exp), tol)
            rec.update(passed=ok, got=short(got), expected=short(exp))
        out["passed"] += 1 if rec.get("passed") else 0
        out["tests"].append(rec)
    out["stdout"] = buf.getvalue()[-4000:]
    print("@@RESULT " + json.dumps(out)); sys.stdout.flush()

if __name__ == "__main__":
    main()
    os._exit(0)   # end even if a timed-out test thread is still spinning
