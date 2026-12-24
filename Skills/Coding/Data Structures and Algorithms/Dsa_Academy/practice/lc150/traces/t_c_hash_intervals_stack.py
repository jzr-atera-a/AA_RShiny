from ._tr import T, Rec, L


def M(d):
    return {str(k): (v if not isinstance(v, list) else ", ".join(map(str, v))) for k, v in d.items()}


@T("lc383", ["aab", "baaxb"])
def _(note, mag):
    r = Rec("map", tokens=list(mag) + ["|"] + list(note))
    cnt = {}
    r("Count the magazine letters", "magazine '%s', note '%s'" % (mag, note), map={})
    for i, c in enumerate(mag):
        cnt[c] = cnt.get(c, 0) + 1
        r("Magazine '%s': count %d" % (c, cnt[c]), "Letters available so far", i=i, map=M(cnt))
    for k, c in enumerate(note):
        i = len(mag) + 1 + k
        if cnt.get(c, 0) == 0:
            r("Note needs '%s': none left" % c, "Cannot write the note → false", i=i, map=M(cnt))
            return r, False
        cnt[c] -= 1
        r("Note uses '%s': %d left" % (c, cnt[c]), "Spend one letter from the magazine", i=i, map=M(cnt))
    r("Every note letter was available", "→ true", i=len(mag) + len(note), map=M(cnt))
    return r, True


@T("lc205", ["paper", "title"])
def _(s, t):
    r = Rec("map", tokens=["%s→%s" % (a, b) for a, b in zip(s, t)])
    st, ts = {}, {}
    r("Map s → t and t → s; both must stay consistent", "Each letter pair must agree with earlier pairs", map={})
    for i, (a, b) in enumerate(zip(s, t)):
        if (a in st and st[a] != b) or (b in ts and ts[b] != a):
            r("'%s'→'%s' clashes with an earlier mapping" % (a, b), "Not isomorphic → false", i=i, map=M({**{a2 + " →": b2 for a2, b2 in st.items()}, **{"→ " + b2: a2 for b2, a2 in ts.items()}}))
            return r, False
        new = a not in st
        st[a], ts[b] = b, a
        r(("New pair '%s' ↔ '%s'" if new else "'%s' ↔ '%s' matches before") % (a, b), "Forward and backward maps agree",
          i=i, map=M({**{a2 + " →": b2 for a2, b2 in st.items()}, **{"→ " + b2: a2 for b2, a2 in ts.items()}}))
    r("All pairs consistent: isomorphic", "→ true", i=len(s), map=M({**{a2 + " →": b2 for a2, b2 in st.items()}, **{"→ " + b2: a2 for b2, a2 in ts.items()}}))
    return r, True


@T("lc290", ["abba", "dog cat cat dog"])
def _(pattern, s):
    words = s.split()
    r = Rec("map", tokens=["%s→%s" % (a, b) for a, b in zip(pattern, words)])
    pw, wp = {}, {}
    view = lambda: M({**{k + " →": v for k, v in pw.items()}, **{"→ " + v: k for v, k in wp.items()}})
    r("Letters and words must map one-to-one", "pattern '%s', %d words" % (pattern, len(words)), map={})
    if len(pattern) != len(words):
        return r, False
    for i, (a, w) in enumerate(zip(pattern, words)):
        if pw.get(a, w) != w or wp.get(w, a) != a:
            r("'%s' ↔ '%s' breaks the mapping" % (a, w), "→ false", i=i, map=view())
            return r, False
        new = a not in pw
        pw[a], wp[w] = w, a
        r(("New pair '%s' ↔ '%s'" if new else "'%s' ↔ '%s' as before") % (a, w), "Both directions still agree", i=i, map=view())
    r("Pattern followed", "→ true", i=len(words), map=view())
    return r, True


@T("lc242", ["rat", "tar"])
def _(s, t):
    r = Rec("map", tokens=list(s) + ["|"] + list(t))
    cnt = {}
    r("+1 for each letter of s, −1 for each of t", "Anagrams leave every count at 0", map={})
    if len(s) != len(t):
        return r, False
    for i, c in enumerate(s):
        cnt[c] = cnt.get(c, 0) + 1
        r("s: '%s' → %d" % (c, cnt[c]), "Counting the first word", i=i, map=M(cnt))
    for k, c in enumerate(t):
        cnt[c] = cnt.get(c, 0) - 1
        bad = cnt[c] < 0
        r("t: '%s' → %d" % (c, cnt[c]), "More '%s' in t than in s → false" % c if bad else "Cancelling the second word", i=len(s) + 1 + k, map=M(cnt))
        if bad:
            return r, False
    r("All counts are 0: anagram", "→ true", i=len(s) + len(t), map=M(cnt))
    return r, True


@T("lc49", [["eat", "tea", "tan", "ate", "nat", "bat"]])
def _(strs):
    r = Rec("map", tokens=strs)
    g = {}
    r("Key = the word's letters sorted", "Words with the same key are anagrams", map={})
    for i, w in enumerate(strs):
        k = "".join(sorted(w))
        new = k not in g
        g.setdefault(k, []).append(w)
        r("'%s' → key '%s'%s" % (w, k, " (new group)" if new else ""), "Group '%s' now: %s" % (k, ", ".join(g[k])), i=i, map=M(g))
    out = list(g.values())
    r("%d groups" % len(out), " · ".join(L(x) for x in out), i=len(strs), map=M(g))
    return r, out


@T("lc1", [[11, 15, 2, 7], 9])
def _(nums, target):
    r = Rec("map", tokens=nums)
    seen = {}
    r("For each value, look up target − value", "Map: value → index of values seen so far", map={})
    for i, x in enumerate(nums):
        need = target - x
        if need in seen:
            r("Need %d: seen at index %d" % (need, seen[need]), "%d + %d = %d → [%d, %d]" % (need, x, target, seen[need], i), i=i, map=M(seen))
            return r, [seen[need], i]
        seen[x] = i
        r("Need %d: not seen; store %d → %d" % (need, x, i), "A later value may complete the pair", i=i, map=M(seen))
    return r, []


@T("lc202", [19])
def _(n):
    seq = [n]
    x = n
    while x != 1 and x not in seq[:-1]:
        x = sum(int(d) ** 2 for d in str(x))
        seq.append(x)
        if seq.count(x) > 1:
            break
    r = Rec("list", nodes=seq)
    seen, cur = set(), n
    r("Replace n by the sum of its digits squared", "Either we reach 1, or a value repeats (a cycle)", order=[n], hl=[0])
    order = [n]
    while cur != 1 and cur not in seen:
        seen.add(cur)
        nx = sum(int(d) ** 2 for d in str(cur))
        order.append(nx)
        r("%d → %s = %d" % (cur, " + ".join("%s²" % d for d in str(cur)), nx), "Seen so far: " + ", ".join(map(str, order[:-1])),
          order=order[:], hl=[len(order) - 1])
        cur = nx
    ans = cur == 1
    r("Reached 1: happy" if ans else "%d repeats: a cycle" % cur, "→ " + str(ans).lower(), order=order, ok=[len(order) - 1] if ans else None,
      bad=None if ans else [len(order) - 1])
    return r, ans


@T("lc219", [[1, 2, 3, 1, 2, 3], 2])
def _(nums, k):
    r = Rec("map", tokens=nums)
    last = {}
    r("Map each value to its last index", "A repeat within distance %d answers true" % k, map={})
    for i, x in enumerate(nums):
        if x in last and i - last[x] <= k:
            r("%d again: %d − %d ≤ %d" % (x, i, last[x], k), "→ true", i=i, map=M(last))
            return r, True
        why = "%d seen at %d: %d − %d > %d, too far" % (x, last[x], i, last[x], k) if x in last else "First time we see %d" % x
        last[x] = i
        r("Store %d → index %d" % (x, i), why, i=i, map=M(last))
    r("No close duplicate", "→ false", i=len(nums), map=M(last))
    return r, False


@T("lc128", [[100, 4, 200, 1, 3, 2]])
def _(nums):
    r = Rec("array", rows=[["nums", nums]])
    s = set(nums)
    best, bestrun = 0, []
    r("Put all values in a set", "Only start counting at x when x − 1 is missing")
    for i, x in enumerate(nums):
        if x - 1 in s:
            r("%d: %d exists, not a start" % (x, x - 1), "Skip — it will be counted from its run's start", ptr={"nums": {"x": i}}, bad={"nums": [i]})
            continue
        y = x
        run = [i]
        while y + 1 in s:
            y += 1
            run.append(nums.index(y))
        if y - x + 1 > best:
            best, bestrun = y - x + 1, run
        r("%d starts a run: %d..%d" % (x, x, y), "Length %d · best %d" % (y - x + 1, best), ptr={"nums": {"x": i}}, ok={"nums": run})
    r("Longest consecutive run: %d" % best, "Each value is visited at most twice → O(n)", ok={"nums": bestrun})
    return r, best


@T("lc228", [[0, 1, 2, 4, 5, 7]])
def _(nums):
    r = Rec("intervals", items=[[x, x] for x in nums])
    out, res, i = [], [], 0
    r("Extend a run while the next value is +1", "Close the run at the first gap", out=[])
    while i < len(nums):
        j = i
        while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
            j += 1
            r("%d follows %d: extend" % (nums[j], nums[j - 1]), "Run %d → %d" % (nums[i], nums[j]), hl=list(range(i, j + 1)), out=out[:])
        out.append([nums[i], nums[j]])
        res.append(str(nums[i]) if i == j else "%d->%d" % (nums[i], nums[j]))
        r("Close run: '%s'" % res[-1], "Next value %s" % (nums[j + 1] if j + 1 < len(nums) else "— end of input"), hl=list(range(i, j + 1)), out=out[:])
        i = j + 1
    r("Ranges: " + ", ".join(res), "%d ranges from %d numbers" % (len(res), len(nums)), out=out)
    return r, res


@T("lc56", [[[1, 3], [8, 10], [2, 6], [15, 18], [9, 12]]])
def _(iv):
    a = sorted(iv)
    r = Rec("intervals", items=a)
    out = []
    r("Sort by start, then sweep", "Sorted: " + " ".join(L(x) for x in a), out=[])
    for i, (s, e) in enumerate(a):
        if out and s <= out[-1][1]:
            old = out[-1][:]
            out[-1][1] = max(out[-1][1], e)
            r("[%d, %d] overlaps %s → merge" % (s, e, L(old)), "Start %d ≤ end %d; new end %d" % (s, old[1], out[-1][1]), hl=[i], out=[x[:] for x in out])
        else:
            out.append([s, e])
            r("[%d, %d] starts a new block" % (s, e), "No overlap with the previous end" if len(out) > 1 else "First interval", hl=[i], out=[x[:] for x in out])
    r("Merged: " + " ".join(L(x) for x in out), "%d → %d intervals" % (len(a), len(out)), out=out)
    return r, out


@T("lc57", [[[1, 2], [3, 5], [6, 7], [8, 10], [12, 16]], [4, 8]])
def _(iv, new):
    r = Rec("intervals", items=iv + [new])
    out, i, n = [], 0, len(iv)
    ni = n
    r("Insert [%d, %d] into sorted intervals" % tuple(new), "Before it, overlapping it, after it", hl=[ni], out=[])
    while i < n and iv[i][1] < new[0]:
        out.append(iv[i][:])
        r("%s ends before %d: keep" % (L(iv[i]), new[0]), "Entirely left of the new interval", hl=[i], out=[x[:] for x in out])
        i += 1
    s, e = new
    while i < n and iv[i][0] <= e:
        s, e = min(s, iv[i][0]), max(e, iv[i][1])
        r("%s overlaps: grow to [%d, %d]" % (L(iv[i]), s, e), "Start %d ≤ current end" % iv[i][0], hl=[i, ni], out=[x[:] for x in out] + [[s, e]])
        i += 1
    out.append([s, e])
    r("Place merged [%d, %d]" % (s, e), "Nothing else overlaps it", out=[x[:] for x in out])
    while i < n:
        out.append(iv[i][:])
        r("%s is after: keep" % L(iv[i]), "Copy the rest unchanged", hl=[i], out=[x[:] for x in out])
        i += 1
    r("Result: " + " ".join(L(x) for x in out), "One pass, O(n)", out=out)
    return r, out


@T("lc452", [[[10, 16], [2, 8], [1, 6], [7, 12]]])
def _(pts):
    a = sorted(pts, key=lambda p: p[1])
    r = Rec("intervals", items=a)
    arrows, end, hit = 0, None, []
    r("Sort balloons by their end", "Shoot at the end of the first balloon; it hits every overlap", out=[])
    shots = []
    for i, (s, e) in enumerate(a):
        if end is None or s > end:
            arrows += 1; end = e; shots.append([e, e])
            r("Arrow %d at x = %d" % (arrows, e), "%s is not hit by earlier arrows" % L(a[i]), hl=[i], out=[x[:] for x in shots])
        else:
            r("%s already burst by the arrow at %d" % (L(a[i]), end), "Its start %d ≤ %d" % (s, end), hl=[i], out=[x[:] for x in shots])
    r("Minimum arrows: %d" % arrows, "Arrows at " + ", ".join(str(x[0]) for x in shots), out=shots)
    return r, arrows


@T("lc20", ["([]{})"])
def _(s):
    r = Rec("stack", tokens=list(s))
    st, pair = [], {")": "(", "]": "[", "}": "{"}
    r("Push openers; a closer must match the top", "An empty stack at the end means valid", stack=[])
    for i, c in enumerate(s):
        if c in pair:
            if not st or st[-1] != pair[c]:
                r("'%s' does not match the top" % c, "→ false", i=i, stack=st[:], bad=True)
                return r, False
            st.pop()
            r("'%s' closes '%s': pop" % (c, pair[c]), "Stack: " + (" ".join(st) or "empty"), i=i, stack=st[:])
        else:
            st.append(c)
            r("'%s' opens: push" % c, "Waiting for its closer", i=i, stack=st[:])
    ok = not st
    r("Stack empty: valid" if ok else "Unclosed brackets remain", "→ " + str(ok).lower(), i=len(s), stack=st)
    return r, ok


@T("lc71", ["/home/../foo/./bar//"])
def _(path):
    parts = [p for p in path.split("/") if p]
    r = Rec("stack", tokens=parts)
    st = []
    r("Split on '/', then use a stack of folders", "'..' pops, '.' and empty parts are skipped", stack=[])
    for i, p in enumerate(parts):
        if p == "..":
            if st:
                st.pop()
            r("'..': go up one folder", "Pop → /" + "/".join(st), i=i, stack=st[:])
        elif p == ".":
            r("'.': stay in place", "Nothing changes", i=i, stack=st[:])
        else:
            st.append(p)
            r("'%s': enter folder" % p, "Push → /" + "/".join(st), i=i, stack=st[:])
    out = "/" + "/".join(st)
    r("Canonical path: " + out, "Join the stack with '/'", i=len(parts), stack=st)
    return r, out


@T("lc155", {"ops": ["MinStack", "push", "push", "push", "getMin", "pop", "top", "getMin", "push", "getMin"],
             "args": [[], [-2], [0], [-3], [], [], [], [], [-5], []]})
def _(spec):
    toks = []
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        toks.append("%s(%s)" % (op, a[0]) if a else op + "()")
    r = Rec("stack", tokens=toks)
    st, out = [], [None]
    show = lambda: ["%d (min %d)" % (v, m) for v, m in st]
    r("Each entry stores its value and the minimum so far", "getMin reads the top's minimum in O(1)", stack=[])
    for i, (op, a) in enumerate(zip(spec["ops"][1:], spec["args"][1:])):
        if op == "push":
            m = min(a[0], st[-1][1]) if st else a[0]
            st.append((a[0], m)); out.append(None)
            r("push(%d): min is now %d" % (a[0], m), "min(%d, previous min)" % a[0], i=i, stack=show())
        elif op == "pop":
            v = st.pop(); out.append(None)
            r("pop(): remove %d" % v[0], "The minimum below is restored automatically", i=i, stack=show())
        elif op == "top":
            out.append(st[-1][0])
            r("top() = %d" % st[-1][0], "Read the top value", i=i, stack=show())
        else:
            out.append(st[-1][1])
            r("getMin() = %d" % st[-1][1], "Stored with the top entry", i=i, stack=show())
    r("Every operation was O(1)", "Outputs: " + ", ".join("null" if x is None else str(x) for x in out), i=len(toks), stack=show())
    return r, out


@T("lc150", [["4", "13", "5", "/", "+", "2", "*"]])
def _(tokens):
    r = Rec("stack", tokens=tokens)
    st = []
    r("Numbers are pushed; an operator pops two", "Apply it as (second-from-top) op (top), push the result", stack=[])
    for i, t in enumerate(tokens):
        if t in "+-*/":
            b, a = st.pop(), st.pop()
            v = a + b if t == "+" else a - b if t == "-" else a * b if t == "*" else int(a / b)
            st.append(v)
            r("%d %s %d = %d" % (a, t, b, v), "Pop %d and %d, push %d%s" % (b, a, v, " (division truncates toward 0)" if t == "/" else ""), i=i, stack=[str(x) for x in st])
        else:
            st.append(int(t))
            r("Push %s" % t, "A number waits for its operator", i=i, stack=[str(x) for x in st])
    r("Result: %d" % st[0], "One value left on the stack", i=len(tokens), stack=[str(st[0])])
    return r, st[0]


@T("lc224", ["1 + (4 + 5) - 3"])
def _(s):
    toks = [c for c in s if c != " "]
    r = Rec("stack", tokens=toks)
    res, sign, num, st = 0, 1, 0, []
    show = lambda: ["saved %d, sign %+d" % (a, b) for a, b in st]
    r("Running result and sign; '(' saves them on a stack", "')' finishes the inner result and restores the outer one", stack=[])
    for i, c in enumerate(toks):
        if c.isdigit():
            num = num * 10 + int(c)
            nxt = toks[i + 1] if i + 1 < len(toks) else ""
            if not nxt.isdigit():
                res += sign * num
                r("Number %d: result %d" % (num, res), "Add it with sign %+d" % sign, i=i, stack=show())
                num = 0
        elif c in "+-":
            sign = 1 if c == "+" else -1
            r("'%s': next sign %+d" % (c, sign), "Result so far %d" % res, i=i, stack=show())
        elif c == "(":
            st.append((res, sign)); res, sign = 0, 1
            r("'(': save result and sign", "Start a fresh result inside the brackets", i=i, stack=show())
        else:
            a, b = st.pop()
            inner = res
            res = a + b * res
            r("')': %d %s %d = %d" % (a, "+" if b > 0 else "−", inner, res), "Restore the outer result and its sign", i=i, stack=show())
    r("Result: %d" % res, s + " = %d" % res, i=len(toks), stack=[])
    return r, res
