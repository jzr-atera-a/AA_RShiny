import heapq

from ._tr import T, Rec, row, L, N, ser


def arrow(xs):
    return " → ".join(map(str, xs))


@T("lc108", [[-10, -3, 0, 5, 9]])
def _(nums):
    r = Rec("tree", tree=[0, -3, 9, -10, None, 5])
    holder = {}
    r("The middle value becomes the root", "Left half builds the left subtree, right half the right one", tree_after=[nums[len(nums) // 2]])

    def go(lo, hi, parent, side):
        if lo > hi:
            return
        mid = (lo + hi) // 2
        n = N(nums[mid])
        if parent is None:
            holder["r"] = n
        else:
            setattr(parent, side, n)
        r("Middle of %s is %d" % (L(nums[lo:hi + 1]), nums[mid]), "It becomes %s" % ("the root" if parent is None else "%s's %s child" % (parent.val, side)),
          tree_after=ser(holder["r"]), hl=[nums[mid]])
        go(lo, mid - 1, n, "left"); go(mid + 1, hi, n, "right")
    go(0, len(nums) - 1, None, None)
    out = ser(holder["r"])
    r("Height-balanced BST", "Level order " + L(out), tree_after=out, ok=nums)
    return r, out


@T("lc148", [[4, 2, 1, 3, 6, 5]])
def _(vals):
    r = Rec("list", nodes=vals)
    a = vals[:]
    r("Merge sort: split in halves, sort each, merge", "Fast/slow pointers find the middle of a list", order=a[:])

    def sort(lo, hi):
        if hi - lo <= 1:
            return
        mid = (lo + hi) // 2
        r("Split %s | %s" % (L(a[lo:mid]), L(a[mid:hi])), "Sort both halves first", order=a[:], hl=list(range(lo, hi)))
        sort(lo, mid); sort(mid, hi)
        a[lo:hi] = sorted(a[lo:hi])
        r("Merge → %s" % L(a[lo:hi]), "Take the smaller front node each time", order=a[:], ok=list(range(lo, hi)))
    sort(0, len(a))
    r("Sorted", arrow(a), order=a, ok=list(range(len(a))))
    return r, a


@T("lc427", [[[1, 1, 0, 0], [1, 1, 0, 0], [0, 0, 1, 1], [0, 0, 1, 0]]])
def _(g):
    n = len(g)
    r = Rec("grid", grid=g)
    leaves = []
    r("Is the square all one value? Then it is a leaf", "Otherwise split into four quadrants and recurse")

    def go(i, j, s):
        cells = [[a, b] for a in range(i, i + s) for b in range(j, j + s)]
        v = {g[a][b] for a, b in cells}
        if len(v) == 1:
            leaves.extend(cells)
            r("%d×%d at (%d, %d): all %d → leaf" % (s, s, i, j, v.pop()), "No need to look inside", ok=leaves[:], hl=cells)
            return {"leaf": 1, "val": g[i][j]}
        r("%d×%d at (%d, %d) is mixed → split" % (s, s, i, j), "Four children: top-left, top-right, bottom-left, bottom-right", hl=cells, ok=leaves[:])
        h = s // 2
        return {"leaf": 0, "val": 1, "kids": [go(i, j, h), go(i, j + h, h), go(i + h, j, h), go(i + h, j + h, h)]}
    root = go(0, 0, n)
    out, q = [], [root]
    while q:
        x = q.pop(0)
        if x is None:
            out.append(None); continue
        out.append([x["leaf"], x["val"]])
        q.extend(x["kids"] if not x["leaf"] else [None] * 4)
    while out and out[-1] is None:
        out.pop()
    r("Quad tree built: %d nodes" % sum(1 for x in out if x is not None),
      "Root splits; three quadrants are leaves, the last splits into four leaves", ok=leaves)
    return r, out


@T("lc23", [[[1, 4, 5], [1, 3, 4], [2, 6]]])
def _(lists):
    r = Rec("list", nodes=sorted(sum(lists, [])))
    h = [(l[0], i, 0) for i, l in enumerate(lists) if l]
    heapq.heapify(h)
    out = []
    r("Min-heap of the k list heads", "Heap: " + ", ".join("%d (list %d)" % (v, i) for v, i, _ in sorted(h)), order=[])
    while h:
        v, i, k = heapq.heappop(h)
        out.append(v)
        nxt = ""
        if k + 1 < len(lists[i]):
            heapq.heappush(h, (lists[i][k + 1], i, k + 1)); nxt = "; push %d from list %d" % (lists[i][k + 1], i)
        r("Pop %d (list %d)" % (v, i), "Append it%s · heap %s" % (nxt, L(sorted(x[0] for x in h))), order=out[:], hl=[len(out) - 1])
    r("All lists merged", arrow(out), order=out, ok=list(range(len(out))))
    return r, out


@T("lc53", [[-2, 1, -3, 4, -1, 2, 1, -5, 4]])
def _(nums):
    n = len(nums)
    cur = [""] * n
    r = Rec("array", rows=[["nums", nums], ["best ending here", cur[:]]])
    best, c, bs, be, s = nums[0], 0, 0, 0, 0
    r("Kadane: extend the run or start fresh", "best ending here = max(x, previous + x)")
    for i, x in enumerate(nums):
        if i == 0 or c + x < x:
            c, s, how = x, i, "start fresh at %d" % x
        else:
            c, how = c + x, "extend: %d" % c if False else "extend the run"
        cur[i] = c
        if c > best or i == 0:
            best, bs, be = c, s, i
        r("At %d: %s → %d" % (x, how, c), "Best so far %d (indices %d–%d)" % (best, bs, be), set={"best ending here": row(cur)},
          ptr={"nums": {"i": i}}, win={"nums": [s, i]}, ok={"best ending here": [be]})
    r("Maximum subarray sum: %d" % best, L(nums[bs:be + 1]), set={"best ending here": row(cur)}, ok={"nums": list(range(bs, be + 1))})
    return r, best


@T("lc918", [[5, -3, 5, -2]])
def _(nums):
    r = Rec("array", rows=[["nums", nums]])
    tot, cmax, cmin, mx, mn = 0, 0, 0, nums[0], nums[0]
    r("Answer = best normal run, or total − worst run", "The wrap-around run is the array minus a middle run")
    for i, x in enumerate(nums):
        cmax = max(x, cmax + x); mx = max(mx, cmax)
        cmin = min(x, cmin + x); mn = min(mn, cmin)
        tot += x
        r("At %d: max run %d, min run %d" % (x, mx, mn), "Running max %d, running min %d, total %d" % (cmax, cmin, tot), ptr={"nums": {"i": i}}, hl={"nums": [i]})
    ans = mx if mx < 0 else max(mx, tot - mn)
    r("max(%d, %d − %d) = %d" % (mx, tot, mn, ans), "Wrapping wins" if tot - mn > mx else "A normal run wins", ok={"nums": list(range(len(nums)))})
    return r, ans


def _bs(r, a, target, name="nums"):
    lo, hi = 0, len(a) - 1
    while lo <= hi:
        mid = (lo + hi) // 2
        if a[mid] == target:
            r("nums[%d] = %d: found" % (mid, a[mid]), "Index %d" % mid, ptr={name: {"lo": lo, "mid": mid, "hi": hi}}, ok={name: [mid]})
            return mid, lo
        if a[mid] < target:
            r("nums[%d] = %d < %d: go right" % (mid, a[mid], target), "lo = mid + 1 = %d" % (mid + 1), ptr={name: {"lo": lo, "mid": mid, "hi": hi}},
              win={name: [lo, hi]}, bad={name: list(range(lo, mid + 1))})
            lo = mid + 1
        else:
            r("nums[%d] = %d > %d: go left" % (mid, a[mid], target), "hi = mid − 1 = %d" % (mid - 1), ptr={name: {"lo": lo, "mid": mid, "hi": hi}},
              win={name: [lo, hi]}, bad={name: list(range(mid, hi + 1))})
            hi = mid - 1
    return None, lo


@T("lc35", [[1, 3, 5, 6, 8, 10, 12], 7])
def _(a, target):
    r = Rec("array", rows=[["nums", a]])
    r("Binary search for %d" % target, "If absent, lo ends where it should be inserted", ptr={"nums": {"lo": 0, "hi": len(a) - 1}})
    k, lo = _bs(r, a, target)
    ans = k if k is not None else lo
    if k is None:
        r("lo passed hi: insert at %d" % lo, "Everything left of %d is smaller than %d" % (lo, target), ptr={"nums": {"lo": lo}}, ok={"nums": [lo]} if lo < len(a) else None)
    return r, ans


@T("lc74", [[[1, 3, 5, 7], [10, 11, 16, 20], [23, 30, 34, 60]], 13])
def _(m, target):
    R, C = len(m), len(m[0])
    r = Rec("grid", grid=m)
    lo, hi = 0, R * C - 1
    r("Treat the matrix as one sorted list", "Index k ↔ cell (k // %d, k %% %d)" % (C, C))
    while lo <= hi:
        mid = (lo + hi) // 2
        i, j = divmod(mid, C)
        v = m[i][j]
        rng = [[k // C, k % C] for k in range(lo, hi + 1)]
        if v == target:
            r("Cell (%d, %d) = %d: found" % (i, j, v), "→ true", ok=[[i, j]], hl=rng)
            return r, True
        r("k = %d → (%d, %d) = %d %s %d" % (mid, i, j, v, "<" if v < target else ">", target), "Search %s" % ("right" if v < target else "left"), hl=rng, bad=[[i, j]])
        if v < target:
            lo = mid + 1
        else:
            hi = mid - 1
    r("%d is not in the matrix" % target, "→ false")
    return r, False


@T("lc162", [[1, 2, 1, 3, 5, 6, 4]])
def _(a):
    r = Rec("array", rows=[["nums", a]])
    lo, hi = 0, len(a) - 1
    r("Walk uphill with binary search", "If nums[mid] < nums[mid + 1], a peak lies to the right", ptr={"nums": {"lo": lo, "hi": hi}})
    while lo < hi:
        mid = (lo + hi) // 2
        if a[mid] < a[mid + 1]:
            r("%d < %d: peak is right of %d" % (a[mid], a[mid + 1], mid), "lo = %d" % (mid + 1), ptr={"nums": {"lo": lo, "mid": mid, "hi": hi}}, win={"nums": [lo, hi]})
            lo = mid + 1
        else:
            r("%d > %d: peak at %d or left" % (a[mid], a[mid + 1], mid), "hi = %d" % mid, ptr={"nums": {"lo": lo, "mid": mid, "hi": hi}}, win={"nums": [lo, hi]})
            hi = mid
    r("Peak at index %d (value %d)" % (lo, a[lo]), "Both neighbours are smaller", ok={"nums": [lo]})
    return r, lo


@T("lc33", [[4, 5, 6, 7, 0, 1, 2], 0])
def _(a, target):
    r = Rec("array", rows=[["nums", a]])
    lo, hi = 0, len(a) - 1
    r("One half around mid is always sorted", "Check whether %d lies in that sorted half" % target, ptr={"nums": {"lo": lo, "hi": hi}})
    while lo <= hi:
        mid = (lo + hi) // 2
        P = {"nums": {"lo": lo, "mid": mid, "hi": hi}}
        if a[mid] == target:
            r("nums[%d] = %d: found" % (mid, target), "Index %d" % mid, ptr=P, ok={"nums": [mid]})
            return r, mid
        if a[lo] <= a[mid]:
            inside = a[lo] <= target < a[mid]
            r("Left half %s is sorted" % L(a[lo:mid + 1]), "%d %s inside → go %s" % (target, "is" if inside else "is not", "left" if inside else "right"), ptr=P, win={"nums": [lo, mid]})
            if inside:
                hi = mid - 1
            else:
                lo = mid + 1
        else:
            inside = a[mid] < target <= a[hi]
            r("Right half %s is sorted" % L(a[mid:hi + 1]), "%d %s inside → go %s" % (target, "is" if inside else "is not", "right" if inside else "left"), ptr=P, win={"nums": [mid, hi]})
            if inside:
                lo = mid + 1
            else:
                hi = mid - 1
    r("Not found", "→ −1")
    return r, -1


@T("lc34", [[5, 7, 7, 8, 8, 8, 10], 8])
def _(a, target):
    r = Rec("array", rows=[["nums", a]])
    r("Two binary searches: leftmost and rightmost %d" % target, "On a match, keep searching towards that side")
    res = []
    for side in ("first", "last"):
        lo, hi, ans = 0, len(a) - 1, -1
        while lo <= hi:
            mid = (lo + hi) // 2
            P = {"nums": {"lo": lo, "mid": mid, "hi": hi}}
            if a[mid] == target:
                ans = mid
                r("%s: match at %d" % (side.title(), mid), "Remember it; keep looking %s" % ("left" if side == "first" else "right"), ptr=P, ok={"nums": [mid]})
                if side == "first":
                    hi = mid - 1
                else:
                    lo = mid + 1
            elif a[mid] < target:
                r("%s: %d < %d, go right" % (side.title(), a[mid], target), "lo = %d" % (mid + 1), ptr=P)
                lo = mid + 1
            else:
                r("%s: %d > %d, go left" % (side.title(), a[mid], target), "hi = %d" % (mid - 1), ptr=P)
                hi = mid - 1
        res.append(ans)
    r("Range: %s" % L(res), "Both searches O(log n)", ok={"nums": list(range(res[0], res[1] + 1))} if res[0] >= 0 else None)
    return r, res


@T("lc153", [[4, 5, 6, 7, 0, 1, 2]])
def _(a):
    r = Rec("array", rows=[["nums", a]])
    lo, hi = 0, len(a) - 1
    r("Compare mid with the right end", "mid > right → the drop (minimum) is right of mid", ptr={"nums": {"lo": lo, "hi": hi}})
    while lo < hi:
        mid = (lo + hi) // 2
        P = {"nums": {"lo": lo, "mid": mid, "hi": hi}}
        if a[mid] > a[hi]:
            r("%d > %d: minimum is right of %d" % (a[mid], a[hi], mid), "lo = %d" % (mid + 1), ptr=P, win={"nums": [lo, hi]})
            lo = mid + 1
        else:
            r("%d ≤ %d: minimum at %d or left" % (a[mid], a[hi], mid), "hi = %d" % mid, ptr=P, win={"nums": [lo, hi]})
            hi = mid
    r("Minimum: %d at index %d" % (a[lo], lo), "Where the rotation starts", ok={"nums": [lo]})
    return r, a[lo]


@T("lc4", [[1, 3, 8, 9, 15], [7, 11, 18, 19, 21, 25]])
def _(A, B):
    r = Rec("array", rows=[["A", A], ["B", B]])
    m, n = len(A), len(B)
    half = (m + n + 1) // 2
    lo, hi = 0, m
    r("Cut both arrays so the left parts hold %d values" % half, "Binary search the cut in the shorter array A")
    while lo <= hi:
        i = (lo + hi) // 2
        j = half - i
        aL = A[i - 1] if i else float("-inf"); aR = A[i] if i < m else float("inf")
        bL = B[j - 1] if j else float("-inf"); bR = B[j] if j < n else float("inf")
        f = lambda x: "−∞" if x == float("-inf") else "∞" if x == float("inf") else str(x)
        P = {"A": {"cut": i}, "B": {"cut": j}}
        H = {"A": list(range(i)), "B": list(range(j))}
        if aL <= bR and bL <= aR:
            left, right = max(aL, bL), min(aR, bR)
            ans = float(left) if (m + n) % 2 else (left + right) / 2
            r("Cut A at %d, B at %d: balanced" % (i, j), "max left %s, min right %s → median %g" % (f(left), f(right), ans), ptr=P, ok=H)
            return r, ans
        if aL > bR:
            r("A cut %d: %s > %s, move left" % (i, f(aL), f(bR)), "Too many large values from A", ptr=P, hl=H, bad={"A": [i - 1]})
            hi = i - 1
        else:
            r("A cut %d: %s > %s, move right" % (i, f(bL), f(aR)), "Take more values from A", ptr=P, hl=H, bad={"B": [j - 1]})
            lo = i + 1
    return r, None


def _heap_tree(h):
    return list(h)


@T("lc215", [[3, 2, 3, 1, 2, 4, 5, 5, 6], 4])
def _(nums, k):
    r = Rec("tree", tree=[3, 4, 5, 5])
    h = []
    r("Keep a min-heap of the %d largest values" % k, "Its root is the k-th largest", tree_after=[])
    for x in nums:
        if len(h) < k:
            heapq.heappush(h, x)
            r("Push %d (heap not full)" % x, "Heap size %d of %d" % (len(h), k), tree_after=list(h), hl=[x])
        elif x > h[0]:
            out = heapq.heapreplace(h, x)
            r("%d > root %d: replace it" % (x, out), "%d can no longer be in the top %d" % (out, k), tree_after=list(h), hl=[x])
        else:
            r("%d ≤ root %d: ignore" % (x, h[0]), "Not among the %d largest" % k, tree_after=list(h), bad=[])
    r("%d-th largest: %d" % (k, h[0]), "The heap's root", tree_after=list(h), ok=[h[0]])
    return r, h[0]


@T("lc502", [2, 0, [1, 2, 3], [0, 1, 1]])
def _(k, w, profits, capital):
    r = Rec("array", rows=[["capital", capital], ["profit", profits]])
    order = sorted(range(len(profits)), key=lambda i: capital[i])
    h, i, done = [], 0, []
    r("Sort projects by capital; max-heap of affordable profits", "Start with capital %d, at most %d projects" % (w, k))
    for step in range(k):
        newly = []
        while i < len(order) and capital[order[i]] <= w:
            heapq.heappush(h, -profits[order[i]]); newly.append(order[i]); i += 1
        if newly:
            r("Capital %d unlocks projects %s" % (w, ", ".join(map(str, newly))), "Heap of profits: " + L(sorted((-x for x in h), reverse=True)),
              hl={"capital": newly}, ok={"profit": done[:]})
        if not h:
            r("Nothing affordable: stop", "Final capital %d" % w)
            break
        p = -heapq.heappop(h)
        j = [x for x in range(len(profits)) if profits[x] == p and x not in done][0]
        done.append(j); w += p
        r("Do project %d: +%d → capital %d" % (j, p, w), "Always the most profitable affordable project", ok={"profit": done[:]})
    r("Final capital: %d" % w, "%d projects done" % len(done), ok={"profit": done})
    return r, w


@T("lc373", [[1, 7, 11], [2, 4, 6], 3])
def _(a, b, k):
    g = [[x + y for y in b] for x in a]
    r = Rec("grid", grid=g)
    h = [(a[i] + b[0], i, 0) for i in range(min(k, len(a)))]
    heapq.heapify(h)
    out, okc = [], []
    r("Cell (i, j) = a[i] + b[j]; rows and columns grow", "Heap starts with column 0 of each row", hl=[[i, 0] for _, i, _ in h])
    while h and len(out) < k:
        s, i, j = heapq.heappop(h)
        out.append([a[i], b[j]]); okc.append([i, j])
        push = ""
        if j + 1 < len(b):
            heapq.heappush(h, (a[i] + b[j + 1], i, j + 1)); push = "; push (%d, %d) = %d" % (i, j + 1, a[i] + b[j + 1])
        r("Pop %d = %d + %d" % (s, a[i], b[j]), "Pair %d of %d%s" % (len(out), k, push), ok=okc[:], hl=[[x[1], x[2]] for x in h])
    r("Smallest pairs: " + " ".join(L(p) for p in out), "Only O(k log k) cells were touched", ok=okc)
    return r, out


@T("lc295", {"ops": ["MedianFinder", "addNum", "addNum", "findMedian", "addNum", "findMedian", "addNum", "findMedian"],
             "args": [[], [5], [15], [], [1], [], [3], []]})
def _(spec):
    lo, hi, out = [], [], [None]

    def heap_node(vals, desc):
        """A heap drawn as a binary tree (array layout)."""
        vs = sorted(vals, reverse=desc)
        nodes = [N(v) for v in vs]
        for i, n in enumerate(nodes):
            if 2 * i + 1 < len(nodes): n.left = nodes[2 * i + 1]
            if 2 * i + 2 < len(nodes): n.right = nodes[2 * i + 2]
        return nodes[0] if nodes else None

    def pic():
        root = N("median")
        root.left = heap_node([-x for x in lo], True)
        root.right = heap_node(hi, False)
        return ser(root)
    r = Rec("tree", tree=[2, 1, 3])
    r("Lower half: max-heap (left); upper half: min-heap (right)", "The median sits at the tops of the two heaps", tree_after=["median"])
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        if op == "addNum":
            x = a[0]
            heapq.heappush(lo, -x)
            heapq.heappush(hi, -heapq.heappop(lo))
            moved = ""
            if len(hi) > len(lo):
                heapq.heappush(lo, -heapq.heappop(hi)); moved = "; rebalance one back to the lower half"
            out.append(None)
            r("addNum(%d)" % x, "Push into the lower half, move its max to the upper half%s" % moved, tree_after=pic(), hl=[x])
        else:
            m = float(-lo[0]) if len(lo) > len(hi) else (-lo[0] + hi[0]) / 2
            out.append(m)
            tops = [-lo[0]] if len(lo) > len(hi) else [-lo[0], hi[0]]
            r("findMedian() = %g" % m, "Top of the lower half%s" % ("" if len(lo) > len(hi) else " and top of the upper half, averaged"), tree_after=pic(), ok=tops)
    r("Add O(log n), median O(1)", "Outputs: " + ", ".join("null" if x is None else "%g" % x for x in out), tree_after=pic())
    return r, out
