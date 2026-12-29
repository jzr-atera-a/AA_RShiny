"""complexity_lab.py — times a user's Python function on growing inputs, for the Complexity Lab page.

Job file (JSON): {"code": str, "func": str, "gen": str, "sizes": [int], "repeats": int, "budget": float}
Prints one line: @@DONE {"sizes": [...], "times": [...], "ops": [...], "error": str|null, "stopped": str|null}

The user's code runs locally, in this process, exactly like the judge (practice/runner.py). Each size is timed as the
best of `repeats` runs with time.perf_counter; the run stops early when one call exceeds `budget` seconds.
"""
import json, random, sys, time, string


def make_input(gen, n, rng):
    if gen == "random_list":
        return [rng.randint(-10**6, 10**6) for _ in range(n)]
    if gen == "sorted_list":
        return sorted(rng.randint(-10**6, 10**6) for _ in range(n))
    if gen == "reversed_list":
        return sorted((rng.randint(-10**6, 10**6) for _ in range(n)), reverse=True)
    if gen == "few_unique":
        return [rng.randint(0, 9) for _ in range(n)]
    if gen == "string":
        return "".join(rng.choice(string.ascii_lowercase) for _ in range(n))
    if gen == "int":
        return n
    raise ValueError("unknown input generator: " + gen)


def copy_input(x):
    return list(x) if isinstance(x, list) else x


def main(path):
    with open(path, encoding="utf-8") as f:
        job = json.load(f)
    out = {"sizes": [], "times": [], "error": None, "stopped": None}
    ns = {"__name__": "complexity_lab_user"}
    try:
        exec(compile(job["code"], "<your code>", "exec"), ns)
        fn = ns[job["func"]]
    except KeyError:
        out["error"] = "Function '%s' was not found in your code." % job["func"]
        print("@@DONE " + json.dumps(out)); return
    except Exception as e:  # syntax or runtime error at definition time
        out["error"] = "%s: %s" % (type(e).__name__, e)
        print("@@DONE " + json.dumps(out)); return
    sys.setrecursionlimit(max(10000, sys.getrecursionlimit()))
    rng = random.Random(20261227)
    budget = float(job.get("budget", 1.5)); reps = max(1, int(job.get("repeats", 3))); t_total = time.perf_counter()
    for n in job["sizes"]:
        base = make_input(job["gen"], int(n), rng)
        best = None
        try:
            # 11.0: fast calls are timed in batches of k fresh copies (made before the clock starts) until a batch
            # takes about 20 ms, so timer resolution and one-off noise do not swamp small n.
            x = copy_input(base)
            t0 = time.perf_counter(); fn(x); dt = time.perf_counter() - t0
            k = 1
            if dt < 0.002:
                k = max(1, min(int(0.02 / max(dt, 1e-7)), 2000, max(1, 2000000 // max(1, int(n)))))
            for _ in range(reps):
                xs = [copy_input(base) for _ in range(k)]
                t0 = time.perf_counter()
                for x in xs:
                    fn(x)
                dt = (time.perf_counter() - t0) / k
                best = dt if best is None else min(best, dt)
                if dt > budget:
                    break
        except RecursionError:
            out["stopped"] = "Recursion too deep at n = %d" % n; break
        except Exception as e:
            out["error"] = "n = %d: %s: %s" % (n, type(e).__name__, e); break
        out["sizes"].append(int(n)); out["times"].append(best)
        if best > budget:
            out["stopped"] = "Stopped after n = %d: one call took %.2f s (budget %.1f s)." % (n, best, budget); break
        if time.perf_counter() - t_total > 20:
            out["stopped"] = "Stopped after n = %d: 20 s total time used." % n; break
    print("@@DONE " + json.dumps(out))


if __name__ == "__main__":
    main(sys.argv[1])
