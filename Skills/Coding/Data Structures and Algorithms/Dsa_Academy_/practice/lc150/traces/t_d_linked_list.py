from ._tr import T, Rec, L


def arrow(xs):
    return " → ".join(map(str, xs)) if xs else "(empty)"


@T("lc141", [[[3, 2, 0, -4], 1]])
def _(arg):
    vals, pos = arg
    r = Rec("list", nodes=vals, cycle=pos)
    nxt = lambda i: (i + 1 if i + 1 < len(vals) else pos) if i is not None else None
    s = f = 0
    r("Slow moves 1 step, fast moves 2", "If there is a cycle, fast laps slow and they meet", ptr={"slow": 0, "fast": 0})
    step = 0
    while True:
        s = nxt(s)
        f = nxt(nxt(f)) if f is not None and nxt(f) is not None else None
        step += 1
        if f is None:
            r("Fast reached the end", "No cycle → false", ptr={"slow": s})
            return r, False
        same = s == f
        r("Step %d: slow at %d, fast at %d" % (step, vals[s], vals[f]), "They meet → cycle → true" if same else "Fast gains one node per step",
          ptr={"slow": s, "fast": f}, ok=[s] if same else None, hl=None if same else [s, f])
        if same:
            return r, True


@T("lc2", [[2, 4, 3], [5, 6, 4]])
def _(a, b):
    r = Rec("list", nodes=[7, 0, 8])
    out, carry, i = [], 0, 0
    r("Digits are stored backwards: add column by column", "%s + %s, carry starts at 0" % (arrow(a), arrow(b)), order=[], ptr={})
    while i < len(a) or i < len(b) or carry:
        x = a[i] if i < len(a) else 0
        y = b[i] if i < len(b) else 0
        s = x + y + carry
        out.append(s % 10)
        r("%d + %d + carry %d = %d" % (x, y, carry, s), "Write %d, carry %d to the next node" % (s % 10, s // 10), order=out[:], hl=[len(out) - 1])
        carry = s // 10
        i += 1
    r("Sum list: " + arrow(out), "%s + %s = %s (reading backwards)" % ("".join(map(str, a[::-1])), "".join(map(str, b[::-1])), "".join(map(str, out[::-1]))),
      order=out, ok=list(range(len(out))))
    return r, out


@T("lc21", [[1, 2, 4], [1, 3, 4]])
def _(a, b):
    r = Rec("list", nodes=sorted(a + b))
    i = j = 0
    out = []
    r("A dummy head; always link the smaller front node", "list1 = %s, list2 = %s" % (arrow(a), arrow(b)), order=[])
    while i < len(a) and j < len(b):
        if a[i] <= b[j]:
            out.append(a[i])
            r("%d ≤ %d: take %d from list1" % (a[i], b[j], a[i]), "Merged: " + arrow(out), order=out[:], hl=[len(out) - 1])
            i += 1
        else:
            out.append(b[j])
            r("%d < %d: take %d from list2" % (b[j], a[i], b[j]), "Merged: " + arrow(out), order=out[:], hl=[len(out) - 1])
            j += 1
    rest = a[i:] + b[j:]
    out += rest
    r("Link the rest: " + arrow(rest), "One list is empty; the other is already sorted", order=out[:], ok=list(range(len(out) - len(rest), len(out))))
    r("Merged list", arrow(out), order=out, ok=list(range(len(out))))
    return r, out


@T("lc138", [[[7, None], [13, 0], [11, 4], [10, 2], [1, 0]]])
def _(nodes):
    vals = [v for v, _ in nodes]
    rnd = [t for _, t in nodes]
    r = Rec("list", nodes=vals, randoms=rnd)
    r("Weave a copy after every node", "Then the copy of X.random is X.random.next", ptr={})
    order = []
    for i, v in enumerate(vals):
        order = []
        for k, w in enumerate(vals):
            order.append(w)
            if k <= i:
                order.append("%s'" % w)
        r("Insert copy %s' after %s" % (v, v), "Interleaved: original, copy, original, copy …", order=order[:], hl=[2 * i + 1])
    for i, (v, t) in enumerate(nodes):
        r("%s'.random = %s" % (v, ("%s'" % vals[t]) if t is not None else "None"),
          ("%s.random is %s, whose copy sits right after it" % (v, vals[t])) if t is not None else "%s.random is None" % v,
          order=order, hl=[2 * i + 1] + ([2 * t + 1] if t is not None else []))
    r("Unweave: copies form their own list", "Originals are restored; copies point only to copies",
      order=["%s'" % v for v in vals], ok=list(range(len(vals))))
    return r, nodes


@T("lc92", [[1, 2, 3, 4, 5, 6], 2, 5])
def _(vals, left, right):
    r = Rec("list", nodes=vals)
    a = vals[:]
    p = left - 2
    r("Walk to the node before position %d" % left, "prev = node %d; reverse %d..%d by head insertion" % (left - 1, left, right),
      order=a[:], ptr={"prev": p, "cur": p + 1}, hl=list(range(left - 1, right)))
    cur = left - 1
    for _ in range(right - left):
        nx = a[cur + 1]
        a.pop(cur + 1)
        a.insert(p + 1, nx)
        cur += 1
        r("Move %d to just after prev" % nx, "cur (%d) keeps its place; its next is pulled to the front" % a[cur], order=a[:],
          ptr={"prev": p, "cur": cur}, hl=[p + 1])
    r("Positions %d–%d reversed" % (left, right), arrow(a), order=a, ok=list(range(left - 1, right)))
    return r, a


@T("lc25", [[1, 2, 3, 4, 5, 6, 7, 8], 3])
def _(vals, k):
    r = Rec("list", nodes=vals)
    a = vals[:]
    r("Reverse each full group of %d" % k, "A last group shorter than k stays as it is", order=a[:], ptr={})
    g = 0
    while g + k <= len(a):
        r("Group %s has %d nodes" % (arrow(a[g:g + k]), k), "Reverse it in place", order=a[:], hl=list(range(g, g + k)), ptr={"start": g})
        a[g:g + k] = a[g:g + k][::-1]
        r("Reversed to %s" % arrow(a[g:g + k]), "Link the previous group's tail to %d" % a[g], order=a[:], ok=list(range(g, g + k)), ptr={"start": g})
        g += k
    if g < len(a):
        r("Only %d left: keep %s" % (len(a) - g, arrow(a[g:])), "Fewer than k nodes", order=a[:], ok=list(range(g)), hl=list(range(g, len(a))))
    r("Result", arrow(a), order=a, ok=list(range(len(a))))
    return r, a


@T("lc19", [[1, 2, 3, 4, 5], 2])
def _(vals, n):
    r = Rec("list", nodes=vals)
    f = s = -1
    r("Fast goes %d steps ahead of slow" % n, "Start both at a dummy before the head", ptr={"slow": -1, "fast": -1})
    for k in range(n):
        f += 1
        r("Fast step %d → node %d" % (k + 1, vals[f]), "Gap between fast and slow: %d" % (k + 1), ptr={"slow": s, "fast": f})
    while f + 1 < len(vals):
        f += 1; s += 1
        r("Both move: slow %s, fast %d" % (vals[s], vals[f]), "Keep the gap of %d" % n, ptr={"slow": s, "fast": f})
    rm = s + 1
    a = vals[:rm] + vals[rm + 1:]
    r("Fast is last: remove node %d" % vals[rm], "slow.next = slow.next.next", ptr={"slow": s, "fast": f}, bad=[rm])
    r("Result", arrow(a), order=a, ok=list(range(len(a))))
    return r, a


@T("lc82", [[1, 2, 3, 3, 4, 4, 5]])
def _(vals):
    r = Rec("list", nodes=vals)
    a = vals[:]
    i = 0
    r("Drop every value that appears more than once", "prev stays before the run; cur scans the run", ptr={"cur": 0})
    keep = []
    while i < len(a):
        j = i
        while j + 1 < len(a) and a[j + 1] == a[i]:
            j += 1
        if j > i:
            r("%d appears %d times: remove all" % (a[i], j - i + 1), "prev.next skips the whole run", order=a[:], bad=list(range(i, j + 1)), ptr={"cur": i})
            a = a[:i] + a[j + 1:]
        else:
            keep.append(a[i])
            r("%d is unique: keep" % a[i], "prev moves to it", order=a[:], ok=list(range(len(keep))), ptr={"cur": i})
            i += 1
    r("Result", arrow(a), order=a, ok=list(range(len(a))))
    return r, a


@T("lc61", [[1, 2, 3, 4, 5], 2])
def _(vals, k):
    n = len(vals)
    r = Rec("list", nodes=vals)
    for i in range(n):
        r("Count node %d: length %d" % (vals[i], i + 1), "Walk to the tail to learn n", ptr={"tail": i})
    kk = k % n
    r("Close the loop: tail → head", "k = %d mod %d = %d" % (k, n, kk), ptr={"tail": n - 1}, hl=[n - 1, 0])
    t = n - kk - 1
    for i in range(t + 1):
        r("Walk %d of %d to the new tail" % (i, t), "The new tail is n − k − 1 = %d steps from the head" % t, ptr={"walk": i}, hl=[n - 1, 0])
    r("New tail is %d steps from head" % t, "Node %d becomes the tail, %d the head" % (vals[t], vals[(t + 1) % n]), ptr={"new tail": t}, hl=[t])
    a = vals[t + 1:] + vals[:t + 1]
    r("Cut after the new tail", arrow(a), order=a, ok=list(range(n)))
    return r, a


@T("lc86", [[1, 4, 3, 2, 5, 2], 3])
def _(vals, x):
    r = Rec("list", nodes=vals)
    lo, hi = [], []
    r("Two lists: < %d and ≥ %d" % (x, x), "Keep the original order inside each", ptr={})
    for i, v in enumerate(vals):
        (lo if v < x else hi).append(v)
        r("%d %s %d → %s list" % (v, "<" if v < x else "≥", x, "small" if v < x else "big"), "small: %s · big: %s" % (arrow(lo), arrow(hi)),
          order=lo + hi, ok=list(range(len(lo))), hl=list(range(len(lo), len(lo) + len(hi))))
    r("Join small → big", arrow(lo + hi), order=lo + hi, ok=list(range(len(vals))))
    return r, lo + hi


@T("lc146", {"ops": ["LRUCache", "put", "put", "get", "put", "get", "put", "get", "get", "get"],
             "args": [[2], [1, 1], [2, 2], [1], [3, 3], [2], [4, 4], [1], [3], [4]]})
def _(spec):
    cap = spec["args"][0][0]
    r = Rec("list", nodes=["1", "2"])
    od, out = [], [None]
    lab = lambda: ["%d:%d" % (k, v) for k, v in od]
    r("Most recent first; evict from the end", "Capacity %d · map key → node gives O(1) access" % cap, order=[])
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        if op == "put":
            k, v = a
            od = [(kk, vv) for kk, vv in od if kk != k]
            od.insert(0, (k, v)); out.append(None)
            if len(od) > cap:
                ev = od.pop()
                r("put(%d, %d): evict key %d" % (k, v, ev[0]), "Over capacity: drop the least recently used", order=lab(), ok=[0])
            else:
                r("put(%d, %d): add at the front" % (k, v), "Cache: " + ", ".join(lab()), order=lab(), ok=[0])
        else:
            k = a[0]
            hit = [x for x in od if x[0] == k]
            if hit:
                od = [x for x in od if x[0] != k]
                od.insert(0, hit[0]); out.append(hit[0][1])
                r("get(%d) = %d: move to front" % (k, hit[0][1]), "Now the most recently used", order=lab(), hl=[0])
            else:
                out.append(-1)
                r("get(%d) = −1: not cached" % k, "It was evicted or never added", order=lab(), bad=[])
    r("All operations O(1)", "Outputs: " + ", ".join("null" if x is None else str(x) for x in out), order=lab())
    return r, out
