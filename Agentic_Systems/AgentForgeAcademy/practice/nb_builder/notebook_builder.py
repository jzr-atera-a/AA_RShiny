"""
AgentForge Notebook Builder worker (adapted from the Notebook Builder Dashboard).

Planner -> Writer agent -> (static risk guard) -> Jupyter kernel -> Verifier agent, one cell at a time.
Talks to the Shiny app only through files in the run folder:
  reads   launch_config.json, control.json
  writes  progress.json, run.log, session.json, notebook.ipynb, cell_NN_slug/{code.py,output.txt}

Changes from the original:
  * The Anthropic key is read from the ANTHROPIC_API_KEY environment variable only. It is never stored in any file.
  * Token prices come from the launch config (no hard-coded model prices).
  * A static risk guard forces a human checkpoint for installs, subprocesses, deletes, network calls and file writes.
  * JSON replies are parsed by brace matching, not by stripping code fences.
  * mock=true runs a scripted writer and verifier (no API calls) so the whole loop can be demonstrated offline.
  * Falls back to an in-process executor if jupyter_client is not installed (clearly logged).
"""

import argparse, contextlib, io, json, os, queue, re, sys, time, traceback
from datetime import datetime
from pathlib import Path

LOG_FILE = None


def log(msg, level="INFO"):
    tag = {"INFO": "INFO", "SUCCESS": "OK", "WARNING": "WARN", "ERROR": "ERROR", "WRITER": "WRITER", "VERIFIER": "VERIFIER", "KERNEL": "KERNEL", "PLANNER": "PLANNER"}.get(level, level)
    line = f"[{datetime.now().strftime('%H:%M:%S')}] {tag:<8} {msg}"
    print(line, flush=True)
    if LOG_FILE:
        with open(LOG_FILE, "a", encoding="utf-8") as f:
            f.write(line + "\n")


def write_json(path, data):
    tmp = Path(str(path) + ".tmp")
    tmp.write_text(json.dumps(data, indent=2), encoding="utf-8")
    os.replace(tmp, path)


def write_progress(run_dir, cell, total, status, message, agent="idle", stats=None, checkpoint=None):
    write_json(Path(run_dir) / "progress.json", {"cell_current": cell, "plan_total": total, "status": status, "message": message,
                                                 "current_agent": agent, "timestamp": datetime.now().isoformat(), "stats": stats or {}, "checkpoint": checkpoint})


def read_control(run_dir):
    p = Path(run_dir) / "control.json"
    try:
        return json.loads(p.read_text(encoding="utf-8")).get("command", "run")
    except Exception:
        return "run"


def set_control(run_dir, command):
    write_json(Path(run_dir) / "control.json", {"command": command, "timestamp": datetime.now().isoformat()})


# ---------------------------------------------------------------- robust JSON + static risk guard
def parse_json(text):
    start = text.find("{")
    while start != -1:
        depth, in_str, esc = 0, False, False
        for i in range(start, len(text)):
            ch = text[i]
            if in_str:
                if esc: esc = False
                elif ch == "\\": esc = True
                elif ch == '"': in_str = False
                continue
            if ch == '"': in_str = True
            elif ch == "{": depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    try:
                        return json.loads(text[start:i + 1])
                    except ValueError:
                        break
        start = text.find("{", start + 1)
    raise ValueError("no JSON object found in reply")


RISK_RULES = {"install": r"(pip install|conda install|%pip)", "subprocess": r"(subprocess\.|os\.system)", "delete": r"(os\.remove|shutil\.rmtree|unlink)",
              "network": r"(requests\.|urllib|https?://)", "write": r"(open\([^)]*['\"][wa]b?['\"]|to_csv\(|to_parquet\()"}


def risky(code):
    return sorted(k for k, p in RISK_RULES.items() if re.search(p, code or ""))


# ---------------------------------------------------------------- stats and breakers
class Stats:
    def __init__(self, p_in, p_out):
        self.p_in, self.p_out = p_in, p_out
        self.input_tokens = self.output_tokens = 0
        self.cells_approved = self.cells_skipped = self.retries_total = self.consecutive_fails = self.checkpoints = 0

    def add(self, inp, out):
        self.input_tokens += int(inp or 0); self.output_tokens += int(out or 0)

    def cost(self):
        return self.input_tokens / 1e6 * self.p_in + self.output_tokens / 1e6 * self.p_out

    def to_dict(self):
        return {"input_tokens": self.input_tokens, "output_tokens": self.output_tokens, "cost_usd": round(self.cost(), 4), "cells_approved": self.cells_approved,
                "cells_skipped": self.cells_skipped, "retries_total": self.retries_total, "consecutive_fails": self.consecutive_fails, "checkpoints": self.checkpoints}

    def load(self, d):
        for k in ("input_tokens", "output_tokens", "cells_approved", "cells_skipped", "retries_total", "consecutive_fails", "checkpoints"):
            if k in (d or {}): setattr(self, k, d[k])

    def check(self, max_cost, max_tokens, max_consec):
        if self.cost() >= max_cost: return "cost cap $%.2f reached" % max_cost
        if self.input_tokens + self.output_tokens >= max_tokens: return "token cap %d reached" % max_tokens
        if self.consecutive_fails >= max_consec: return "%d consecutive failures" % self.consecutive_fails
        return None


# ---------------------------------------------------------------- execution back ends
class JupyterKernel:
    name = "jupyter"

    def __init__(self, kernel_name="python3", cwd=None):
        import jupyter_client
        self.km = jupyter_client.KernelManager(kernel_name=kernel_name)
        self.km.start_kernel(cwd=cwd)
        self.kc = self.km.client(); self.kc.start_channels(); self.kc.wait_for_ready(timeout=60)

    def execute(self, code, timeout=120):
        msg_id = self.kc.execute(code)
        outputs, error = [], None
        deadline = time.time() + timeout
        while time.time() < deadline:
            try:
                msg = self.kc.get_iopub_msg(timeout=max(1, deadline - time.time()))
            except queue.Empty:
                error = "TimeoutError: cell exceeded %ds" % timeout; break
            if msg.get("parent_header", {}).get("msg_id") != msg_id: continue
            mt, ct = msg["msg_type"], msg["content"]
            if mt == "stream": outputs.append(ct["text"])
            elif mt == "execute_result": outputs.append(str(ct["data"].get("text/plain", "")))
            elif mt == "display_data": outputs.append("[display output]")
            elif mt == "error": error = f"{ct['ename']}: {ct['evalue']}"
            elif mt == "status" and ct["execution_state"] == "idle": break
        return {"success": error is None, "output": "".join(outputs)[-4000:], "error": error}

    def shutdown(self):
        try: self.kc.stop_channels(); self.km.shutdown_kernel(now=True)
        except Exception: pass


class InProcessKernel:
    """Fallback when jupyter_client is missing: one shared namespace, stdout captured. Not isolated."""
    name = "in-process (fallback)"

    def __init__(self, *a, **k):
        self.ns = {"__name__": "__main__"}

    def execute(self, code, timeout=120):
        buf = io.StringIO()
        try:
            with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
                tree = compile(code, "<cell>", "exec")
                exec(tree, self.ns)
            return {"success": True, "output": buf.getvalue()[-4000:], "error": None}
        except Exception as e:
            return {"success": False, "output": buf.getvalue()[-4000:], "error": f"{type(e).__name__}: {e}"}

    def shutdown(self):
        pass


def make_kernel(kernel_name, cwd):
    try:
        k = JupyterKernel(kernel_name, cwd)
        log(f"Jupyter kernel started ({kernel_name})", "KERNEL"); return k
    except Exception as e:
        log(f"jupyter_client unavailable ({type(e).__name__}); using in-process fallback executor", "WARNING")
        return InProcessKernel()


# ---------------------------------------------------------------- agents (Claude or scripted mock)
PLANNER_SYSTEM = """You are an expert Python data scientist. Given a notebook specification and reference files, produce a task plan.
{ctx}
Respond ONLY with JSON: {{"total_cells_estimate": <int>, "outline": [{{"cell": 1, "title": "...", "packages": ["..."], "complexity": "low|medium|high"}}], "context_notes": "..."}}"""

WRITER_SYSTEM = """You are an expert Python data scientist building a Jupyter notebook one cell at a time.
{ctx}
Task plan:
{plan}
Respond ONLY with JSON: {{"explanation": "...", "code": "..."}}
Rules: exactly one cell per reply; when given error or reviewer feedback, fix the same cell; never install packages or write files unless the plan requires it."""

VERIFIER_SYSTEM = """You are a senior code reviewer for Jupyter notebooks. You see the code AND its real execution result.
Respond ONLY with JSON: {"approved": true|false, "feedback": "...", "risk": "low|medium|high"}
Reject if execution failed or the output does not satisfy the cell's goal. risk=high if the cell installs packages, makes network requests, writes or deletes files, or has other irreversible side effects."""


class ClaudeAgents:
    def __init__(self, model):
        import anthropic
        key = os.environ.get("ANTHROPIC_API_KEY", "")
        if not key:
            raise RuntimeError("ANTHROPIC_API_KEY is not set for the worker process")
        self.client, self.model = anthropic.Anthropic(api_key=key), model

    def _call(self, system, messages, max_tokens, stats):
        r = self.client.messages.create(model=self.model, max_tokens=max_tokens, system=system, messages=messages)
        stats.add(r.usage.input_tokens, r.usage.output_tokens)
        return "".join(b.text for b in r.content if getattr(b, "type", "") == "text")

    def plan(self, spec, ctx, stats):
        return parse_json(self._call(PLANNER_SYSTEM.format(ctx=ctx or "(no reference files)"), [{"role": "user", "content": f"Spec:\n{spec}"}], 1500, stats))

    def write(self, history, prompt, ctx, plan, stats):
        history.append({"role": "user", "content": prompt})
        raw = self._call(WRITER_SYSTEM.format(ctx=ctx or "(context already provided)", plan=json.dumps(plan, indent=2)), history, 3000, stats)
        history.append({"role": "assistant", "content": raw})
        return parse_json(raw)

    def verify(self, history, cell, result, stats):
        msg = (f"Cell goal: {cell.get('title', '')}\nExplanation: {cell['explanation']}\n\nCode:\n```python\n{cell['code']}\n```\n\n"
               f"Success: {result['success']}\nOutput: {result['output'][:1500] or '(none)'}\nError: {result['error'] or '(none)'}")
        history.append({"role": "user", "content": msg})
        raw = self._call(VERIFIER_SYSTEM, history, 600, stats)
        history.append({"role": "assistant", "content": raw})
        return parse_json(raw)


class MockAgents:
    """Scripted agents for demo mode: realistic flow, a deliberate bug on cell 2 to show a retry, and a risky cell to show a checkpoint."""
    def __init__(self, model):
        self.attempts = {}

    def plan(self, spec, ctx, stats):
        stats.add(900, 250)
        return {"total_cells_estimate": 5, "context_notes": "Demo plan (no API calls).", "outline": [
            {"cell": 1, "title": "Create a small sales dataset", "packages": ["random"], "complexity": "low"},
            {"cell": 2, "title": "Summary statistics by region", "packages": [], "complexity": "low"},
            {"cell": 3, "title": "Monthly trend", "packages": [], "complexity": "medium"},
            {"cell": 4, "title": "Save the summary to CSV", "packages": ["csv"], "complexity": "low"},
            {"cell": 5, "title": "Key findings", "packages": [], "complexity": "low"}]}

    CODE = {
        1: "import random\nrandom.seed(7)\nregions = ['North', 'South', 'East', 'West']\nrows = [{'month': m, 'region': r, 'sales': round(random.uniform(80, 160), 1)} for m in range(1, 13) for r in regions]\nprint(len(rows), 'rows;', rows[0])",
        2: ["by_region = {}\nfor row in rows:\n    by_region.setdefault(row['region'], []).append(row['sale'])\nprint(by_region)",
            "by_region = {}\nfor row in rows:\n    by_region.setdefault(row['region'], []).append(row['sales'])\nsummary = {r: {'total': round(sum(v), 1), 'mean': round(sum(v) / len(v), 1)} for r, v in by_region.items()}\nfor r, s in summary.items():\n    print(f'{r:<6} total={s[\"total\"]:>7} mean={s[\"mean\"]}')"],
        3: "monthly = [round(sum(x['sales'] for x in rows if x['month'] == m), 1) for m in range(1, 13)]\nbest = monthly.index(max(monthly)) + 1\nprint('monthly totals:', monthly)\nprint('best month:', best)",
        4: "import csv\nwith open('region_summary.csv', 'w', newline='') as f:\n    w = csv.writer(f)\n    w.writerow(['region', 'total', 'mean'])\n    for r, s in summary.items():\n        w.writerow([r, s['total'], s['mean']])\nprint('saved region_summary.csv')",
        5: "top = max(summary, key=lambda r: summary[r]['total'])\nprint(f'Top region: {top}; best month: {best}; spread of monthly totals: {max(monthly) - min(monthly):.1f}')"}

    def write(self, history, prompt, ctx, plan, stats):
        n = int(re.search(r"cell (\d+)", prompt.lower()).group(1)) if re.search(r"cell (\d+)", prompt.lower()) else 1
        if "fix" in prompt.lower() or "rejected" in prompt.lower():
            n = self.last
        self.last = n
        a = self.attempts.get(n, 0); self.attempts[n] = a + 1
        code = self.CODE[n][min(a, 1)] if isinstance(self.CODE[n], list) else self.CODE[n]
        stats.add(1400 + 300 * n, 220)
        time.sleep(0.6)
        history.append({"role": "user", "content": prompt}); history.append({"role": "assistant", "content": "(demo reply)"})
        return {"explanation": f"Demo cell {n}: {plan['outline'][n - 1]['title']}", "code": code}

    def verify(self, history, cell, result, stats):
        stats.add(700, 90); time.sleep(0.4)
        if not result["success"]:
            return {"approved": False, "feedback": f"Execution failed: {result['error']}. Fix the key name.", "risk": "low"}
        r = "high" if risky(cell["code"]) else "low"
        return {"approved": True, "feedback": "Runs and meets the goal.", "risk": r}


# ---------------------------------------------------------------- persistence
def load_context(d):
    files = {}
    if d and os.path.isdir(d):
        for p in sorted(Path(d).iterdir()):
            if p.is_file() and p.stat().st_size < 200_000 and not p.name.startswith("."):
                try: files[p.name] = p.read_text(encoding="utf-8", errors="replace")
                except Exception: pass
    return files


def context_block(files):
    return "\n\n".join(f"=== {k} ===\n{v}" for k, v in files.items()) if files else ""


def save_notebook(run_dir, cells):
    nb = {"nbformat": 4, "nbformat_minor": 5, "metadata": {"kernelspec": {"name": "python3", "display_name": "Python 3", "language": "python"}}, "cells": []}
    for c in cells:
        nb["cells"].append({"cell_type": "markdown", "metadata": {}, "source": f"### Cell {c['cell']}: {c.get('title', '')}\n\n{c['explanation']}"})
        nb["cells"].append({"cell_type": "code", "metadata": {}, "execution_count": None, "source": c["code"],
                            "outputs": [{"output_type": "stream", "name": "stdout", "text": c.get("output", "")}] if c.get("output") else []})
    write_json(Path(run_dir) / "notebook.ipynb", nb)


def slug(s):
    return re.sub(r"[^a-z0-9]+", "-", (s or "cell").lower()).strip("-")[:30] or "cell"


# ---------------------------------------------------------------- main loop
def main():
    global LOG_FILE
    ap = argparse.ArgumentParser(); ap.add_argument("--launch-config", required=True); ap.add_argument("--resume", action="store_true")
    args = ap.parse_args()
    cfg = json.loads(Path(args.launch_config).read_text(encoding="utf-8"))
    run_dir = Path(cfg["run_dir"]); run_dir.mkdir(parents=True, exist_ok=True)
    LOG_FILE = str(run_dir / "run.log")
    stats = Stats(float(cfg.get("price_in", 3.0)), float(cfg.get("price_out", 15.0)))
    max_cost, max_tokens = float(cfg.get("max_cost_usd", 2.0)), int(cfg.get("max_tokens", 300000))
    max_retries, max_consec = int(cfg.get("max_retries", 3)), int(cfg.get("max_consec_fails", 3))
    review_every, ck_timeout = bool(cfg.get("review_every", False)), int(cfg.get("checkpoint_timeout", 600))
    mock = bool(cfg.get("mock", False))
    log("=" * 56); log(f"NOTEBOOK BUILDER {'(DEMO MODE: no API calls)' if mock else 'started'}"); log(f"Run folder: {run_dir}"); log(f"Model: {'scripted demo agents' if mock else cfg.get('model')}"); log("=" * 56)

    sess_path = run_dir / "session.json"
    if args.resume and sess_path.exists():
        S = json.loads(sess_path.read_text(encoding="utf-8")); stats.load(S.get("stats")); log(f"Resumed: {len(S['approved_cells'])} cells already approved", "SUCCESS")
    else:
        S = {"session_id": run_dir.name, "created_at": datetime.now().isoformat(), "spec": cfg.get("spec", ""), "task_plan": cfg.get("plan") or {},
             "reference_files": load_context(cfg.get("context_dir", "")), "approved_cells": [], "skipped_cells": [], "writer_history": [], "verifier_history": [], "stats": {}}
    ctx = context_block(S["reference_files"])

    try:
        agents = MockAgents(cfg.get("model")) if mock else ClaudeAgents(cfg.get("model"))
    except Exception as e:
        log(f"Cannot start agents: {e}", "ERROR"); write_progress(run_dir, 0, 0, "error", str(e), stats=stats.to_dict()); return 2

    def persist():
        S["stats"] = stats.to_dict(); write_json(sess_path, S)

    if not S["task_plan"]:
        write_progress(run_dir, 0, 1, "running", "Planning the notebook...", "planner", stats.to_dict()); log("Planning...", "PLANNER")
        try:
            S["task_plan"] = agents.plan(S["spec"], ctx, stats)
        except Exception as e:
            log(f"Planning failed: {e}", "ERROR"); write_progress(run_dir, 0, 0, "error", f"Planning failed: {e}", stats=stats.to_dict()); persist(); return 3
    plan = S["task_plan"]; outline = plan.get("outline", []); total = int(plan.get("total_cells_estimate", len(outline) or 1)); persist()
    log(f"Plan: {total} cells", "SUCCESS")

    kernel = make_kernel(cfg.get("kernel_name", "python3"), str(run_dir))
    # replay approved cells so kernel state matches on resume
    for c in S["approved_cells"]:
        kernel.execute(c["code"])
    done = {c["cell"] for c in S["approved_cells"]} | set(S.get("skipped_cells", []))
    status_final, message_final = "completed", "All planned cells processed."

    try:
        for n in range(1, total + 1):
            if n in done: continue
            reason = stats.check(max_cost, max_tokens, max_consec)
            if reason:
                log(f"Circuit breaker: {reason}", "WARNING"); status_final, message_final = "stopped", f"Circuit breaker: {reason}"; break
            while read_control(run_dir) == "pause":
                write_progress(run_dir, n, total, "paused", "Paused by user.", "idle", stats.to_dict()); time.sleep(1)
            if read_control(run_dir) == "stop":
                status_final, message_final = "stopped", "Stopped by user."; break
            title = outline[n - 1].get("title", "") if n <= len(outline) else ""
            log("-" * 44); log(f"CELL {n}/{total}: {title}")
            prompt = f"Generate cell {n}: {title}."
            approved, retries = False, 0
            while retries <= max_retries:
                write_progress(run_dir, n, total, "running", f"Writer drafting cell {n}...", "writer", stats.to_dict())
                try:
                    cell = agents.write(S["writer_history"], prompt, ctx if len(S["writer_history"]) == 0 else "", plan, stats); cell["title"] = title
                except Exception as e:
                    log(f"Writer reply unusable: {e}", "ERROR"); prompt = f"Your reply for cell {n} was not valid JSON. Reply with exactly {{\"explanation\": ..., \"code\": ...}}."
                    retries += 1; stats.retries_total += 1; continue
                log(f"{cell['explanation']}", "WRITER")
                flags = risky(cell["code"])
                if flags or review_every:
                    stats.checkpoints += 1
                    ck = {"cell": n, "title": title, "code": cell["code"], "explanation": cell["explanation"], "reasons": flags or ["review every cell"], "stage": "before execution"}
                    log(f"Checkpoint before execution ({', '.join(ck['reasons'])})", "WARNING"); set_control(run_dir, "checkpoint")
                    write_progress(run_dir, n, total, "checkpoint", "Waiting for your decision", "human", stats.to_dict(), ck); persist()
                    t0, decision = time.time(), "skip"
                    while time.time() - t0 < ck_timeout:
                        c = read_control(run_dir)
                        if c == "checkpoint_accept": decision = "accept"; break
                        if c == "checkpoint_skip": decision = "skip"; break
                        if c == "stop": decision = "stop"; break
                        time.sleep(1)
                    set_control(run_dir, "run")
                    if decision == "stop": status_final, message_final = "stopped", "Stopped at checkpoint."; raise StopIteration
                    if decision == "skip":
                        log(f"Cell {n} skipped by reviewer", "WARNING"); stats.cells_skipped += 1; stats.consecutive_fails += 1; S["skipped_cells"].append(n); persist(); break
                    log("Reviewer accepted; executing", "SUCCESS")
                write_progress(run_dir, n, total, "running", f"Kernel executing cell {n}...", "kernel", stats.to_dict())
                result = kernel.execute(cell["code"])
                log(("ran OK" if result["success"] else f"error: {result['error']}") + (f" | {result['output'][:160].strip()}" if result["output"] else ""), "KERNEL")
                write_progress(run_dir, n, total, "running", f"Verifier reviewing cell {n}...", "verifier", stats.to_dict())
                try:
                    verdict = agents.verify(S["verifier_history"], cell, result, stats)
                except Exception as e:
                    verdict = {"approved": False, "feedback": f"verifier reply unusable: {e}", "risk": "medium"}
                if verdict.get("approved") and result["success"]:
                    log(f"Approved (risk={verdict.get('risk', '?')}): {verdict.get('feedback', '')}", "VERIFIER")
                    rec = {"cell": n, "title": title, "explanation": cell["explanation"], "code": cell["code"], "output": result["output"], "risk": verdict.get("risk", "low"),
                           "attempts": retries + 1, "approved_at": datetime.now().isoformat()}
                    S["approved_cells"].append(rec); stats.cells_approved += 1; stats.consecutive_fails = 0
                    cd = run_dir / f"cell_{n:02d}_{slug(title)}"; cd.mkdir(exist_ok=True)
                    (cd / "code.py").write_text(cell["code"], encoding="utf-8"); (cd / "output.txt").write_text(result["output"] or "", encoding="utf-8")
                    save_notebook(run_dir, S["approved_cells"]); persist(); approved = True; break
                log(f"Rejected: {verdict.get('feedback', '')}", "VERIFIER")
                retries += 1; stats.retries_total += 1
                prompt = f"Rejected. Fix cell {n}.\nExecution error: {result['error'] or 'none'}\nReviewer feedback: {verdict.get('feedback', '')}"
                if read_control(run_dir) == "stop": status_final, message_final = "stopped", "Stopped by user."; raise StopIteration
            if not approved and n not in S.get("skipped_cells", []):
                log(f"Cell {n} failed after {max_retries} retries; skipping", "WARNING"); stats.cells_skipped += 1; stats.consecutive_fails += 1; S["skipped_cells"].append(n); persist()
    except StopIteration:
        pass
    except Exception as e:
        log("Unexpected error: " + "".join(traceback.format_exception_only(type(e), e)).strip(), "ERROR"); status_final, message_final = "error", str(e)
    finally:
        kernel.shutdown(); persist()
    write_progress(run_dir, total, total, status_final, message_final, "idle", stats.to_dict())
    log(f"Finished: {message_final} | approved={stats.cells_approved} skipped={stats.cells_skipped} cost=${stats.cost():.4f}", "SUCCESS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
