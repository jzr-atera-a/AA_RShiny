from ._tr import T, Rec, row, L


@T("lc88", [[1, 2, 3, 0, 0, 0], 3, [2, 5, 6], 3])
def _(nums1, m, nums2, n):
    r = Rec("array", rows=[["nums1", nums1[:]], ["nums2", nums2[:]]])
    i, j, k, done = m - 1, n - 1, m + n - 1, []
    st = lambda: dict(set={"nums1": row(nums1)}, ptr={"nums1": {"i": i, "w": k}, "nums2": {"j": j}}, ok={"nums1": done[:]})
    r("Fill nums1 from the back: the end slots are free",
      "i = %d (last real value), j = %d (last of nums2), w = %d (write slot)" % (i, j, k), **st())
    while j >= 0:
        if i >= 0 and nums1[i] > nums2[j]:
            a, b = nums1[i], nums2[j]
            nums1[k] = nums1[i]; done.append(k); i -= 1; k -= 1
            r("%d > %d: copy %d to slot %d" % (a, b, a, k + 1), "nums1[i] is larger, so it goes last; i and w step left", **st())
        else:
            a = nums1[i] if i >= 0 else None
            nums1[k] = nums2[j]; done.append(k); j -= 1; k -= 1
            cmp = "%s ≤ %d" % (a, nums1[k + 1]) if a is not None else "nums1 has no values left"
            r("Write %d from nums2 at slot %d" % (nums1[k + 1], k + 1), cmp + ": take nums2[j]; j and w step left", **st())
    r("nums2 is used up: the front is already sorted", "Result: " + L(nums1), set={"nums1": row(nums1)}, ok={"nums1": list(range(m + n))})
    return r, nums1


@T("lc27", [[0, 1, 2, 2, 3, 0, 4, 2], 2])
def _(nums, val):
    r = Rec("array", rows=[["nums", nums[:]]])
    k = 0
    r("Keep every value except %d at the front" % val, "k = next slot to keep into; i reads every value once", ptr={"nums": {"k": 0, "i": 0}})
    for i in range(len(nums)):
        if nums[i] != val:
            nums[k] = nums[i]; k += 1
            r("nums[%d] = %d is kept → write to slot %d" % (i, nums[k - 1], k - 1), "k moves to %d" % k,
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))})
        else:
            r("nums[%d] = %d equals val: skip it" % (i, val), "Nothing is written; k stays at %d" % k,
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))}, bad={"nums": [i]})
    r("k = %d values kept" % k, "First k slots: " + L(nums[:k]), set={"nums": row(nums)}, ok={"nums": list(range(k))})
    return r, [k, nums]


@T("lc26", [[0, 0, 1, 1, 1, 2, 2, 3]])
def _(nums):
    r = Rec("array", rows=[["nums", nums[:]]])
    k = 1
    r("The first value is always unique: k = 1", "k = next slot for a new value; i scans from index 1", ptr={"nums": {"k": 1, "i": 1}}, ok={"nums": [0]})
    for i in range(1, len(nums)):
        if nums[i] != nums[k - 1]:
            nums[k] = nums[i]; k += 1
            r("%d is new → write it at slot %d" % (nums[i], k - 1), "It differs from the last kept value %d" % nums[k - 2],
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))})
        else:
            r("%d repeats the last kept value: skip" % nums[i], "Sorted input: duplicates sit next to each other",
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))}, bad={"nums": [i]})
    r("%d unique values at the front" % k, "Result: " + L(nums[:k]), set={"nums": row(nums)}, ok={"nums": list(range(k))})
    return r, [k, nums]


@T("lc80", [[1, 1, 1, 2, 2, 3]])
def _(nums):
    r = Rec("array", rows=[["nums", nums[:]]])
    k = 2
    r("The first two values always stay: k = 2", "A value may appear at most twice; compare with nums[k − 2]",
      ptr={"nums": {"k": 2, "i": 2}}, ok={"nums": [0, 1]})
    for i in range(2, len(nums)):
        if nums[i] != nums[k - 2]:
            nums[k] = nums[i]; k += 1
            r("%d ≠ nums[k−2]: keep it at slot %d" % (nums[i], k - 1), "Fewer than two copies kept so far; k = %d" % k,
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))})
        else:
            r("%d already kept twice: skip" % nums[i], "nums[k−2] = %d is the same value" % nums[k - 2],
              set={"nums": row(nums)}, ptr={"nums": {"k": k, "i": i}}, ok={"nums": list(range(k))}, bad={"nums": [i]})
    r("k = %d: each value at most twice" % k, "Result: " + L(nums[:k]), set={"nums": row(nums)}, ok={"nums": list(range(k))})
    return r, [k, nums]


@T("lc169", [[2, 2, 1, 1, 1, 2, 2]])
def _(nums):
    n = len(nums)
    cand_row, cnt_row = [""] * n, [""] * n
    r = Rec("array", rows=[["nums", nums[:]], ["candidate", cand_row[:]], ["count", cnt_row[:]]])
    cand, cnt = None, 0
    r("Boyer–Moore vote: one candidate and a count", "Same value: count + 1; different value: count − 1",
      ptr={"nums": {"i": 0}})
    for i, x in enumerate(nums):
        if cnt == 0:
            cand, cnt, why = x, 1, "count was 0: %d becomes the candidate" % x
        elif x == cand:
            cnt, why = cnt + 1, "%d votes for the candidate" % x
        else:
            cnt, why = cnt - 1, "%d cancels one vote of %d" % (x, cand)
        cand_row[i], cnt_row[i] = cand, cnt
        r("Read %d → candidate %d, count %d" % (x, cand, cnt), why,
          set={"candidate": row(cand_row), "count": row(cnt_row)}, ptr={"nums": {"i": i}}, hl={"nums": [i]})
    r("The majority survives every cancel: %d" % cand, "It appears more than n/2 times, so its votes outlast the rest",
      set={"candidate": row(cand_row), "count": row(cnt_row)}, ok={"nums": [i for i, x in enumerate(nums) if x == cand]})
    return r, cand


@T("lc189", [[1, 2, 3, 4, 5, 6, 7], 3])
def _(nums, k):
    r = Rec("array", rows=[["nums", nums[:]]])
    n = len(nums); k %= n
    r("Rotate right by %d with three reversals" % k, "Reverse all, then the first k, then the rest — O(1) extra space")

    def rev(a, b, what):
        while a < b:
            nums[a], nums[b] = nums[b], nums[a]
            r("%s: swap slots %d and %d" % (what, a, b), "nums = " + L(nums), set={"nums": row(nums)},
              ptr={"nums": {"l": a, "r": b}}, hl={"nums": [a, b]})
            a, b = a + 1, b - 1
    rev(0, n - 1, "Reverse all")
    r("Whole array reversed", "The last k values are now at the front, but backwards", set={"nums": row(nums)}, ok={"nums": list(range(k))})
    rev(0, k - 1, "Reverse first %d" % k)
    rev(k, n - 1, "Reverse the rest")
    r("Rotated: " + L(nums), "Each value moved %d places right, wrapping around" % k, set={"nums": row(nums)}, ok={"nums": list(range(n))})
    return r, nums


@T("lc121", [[7, 1, 5, 3, 6, 4]])
def _(prices):
    n = len(prices)
    mins, prof = [""] * n, [""] * n
    r = Rec("array", rows=[["prices", prices[:]], ["min so far", mins[:]], ["profit if sold", prof[:]]])
    lo, best, bi = float("inf"), 0, None
    r("One pass: remember the cheapest day so far", "Selling today earns price − cheapest earlier price")
    for i, p in enumerate(prices):
        lo = min(lo, p); mins[i] = lo; prof[i] = p - lo
        if p - lo > best:
            best, bi = p - lo, i
        r("Day %d: price %d, cheapest %d, profit %d" % (i, p, lo, p - lo), "Best profit so far: %d" % best,
          set={"min so far": row(mins), "profit if sold": row(prof)}, ptr={"prices": {"day": i}},
          ok={"profit if sold": [bi] if bi is not None else []})
    r("Maximum profit: %d" % best, "Buy at the cheapest day before day %s, sell on day %s" % (bi, bi),
      set={"min so far": row(mins), "profit if sold": row(prof)}, ok={"profit if sold": [bi] if bi is not None else []})
    return r, best


@T("lc122", [[7, 1, 5, 3, 6, 4]])
def _(prices):
    n = len(prices)
    gain = [""] * n
    r = Rec("array", rows=[["prices", prices[:]], ["gain", gain[:]]])
    tot, up = 0, []
    r("Collect every rise from one day to the next", "Any profit = the sum of its daily rises; skip the falls")
    for i in range(1, n):
        d = prices[i] - prices[i - 1]
        gain[i] = max(d, 0)
        if d > 0:
            tot += d; up.append(i)
            r("Day %d−%d: +%d, take it" % (i - 1, i, d), "Buy day %d, sell day %d · total %d" % (i - 1, i, tot),
              set={"gain": row(gain)}, ptr={"prices": {"i": i}}, ok={"gain": up[:]})
        else:
            r("Day %d−%d: %d, skip" % (i - 1, i, d), "Prices fall: hold no stock · total %d" % tot,
              set={"gain": row(gain)}, ptr={"prices": {"i": i}}, ok={"gain": up[:]}, bad={"gain": [i]})
    r("Total profit: %d" % tot, "Sum of the positive gains: " + " + ".join(str(gain[i]) for i in up),
      set={"gain": row(gain)}, ok={"gain": up})
    return r, tot


@T("lc55", [[3, 2, 1, 0, 4]])
def _(nums):
    n = len(nums)
    reach = [""] * n
    r = Rec("array", rows=[["nums", nums[:]], ["farthest", reach[:]]])
    far = 0
    r("Track the farthest index we can reach", "Walk left to right; stop if i is beyond reach")
    for i, x in enumerate(nums):
        if i > far:
            r("Index %d is beyond reach %d: stuck" % (i, far), "No jump from 0..%d lands past index %d → false" % (far, far),
              set={"farthest": row(reach)}, ptr={"nums": {"i": i}}, bad={"nums": [i]})
            return r, False
        far = max(far, i + x); reach[i] = far
        r("From %d jump up to %d → reach %d" % (i, x, far), "farthest = max(farthest, i + nums[i])",
          set={"farthest": row(reach)}, ptr={"nums": {"i": i}}, ok={"nums": list(range(min(far, n - 1) + 1))})
        if far >= n - 1:
            r("The last index is reachable", "farthest %d ≥ %d → true" % (far, n - 1), set={"farthest": row(reach)}, ok={"nums": list(range(n))})
            return r, True
    return r, True


@T("lc45", [[2, 3, 1, 1, 4]])
def _(nums):
    n = len(nums)
    r = Rec("array", rows=[["nums", nums[:]]])
    jumps, end, far = 0, 0, 0
    r("BFS by ranges: each jump covers a window", "end = edge of the current jump's window, far = best next edge",
      ptr={"nums": {"end": 0}}, win={"nums": [0, 0]})
    for i in range(n - 1):
        far = max(far, i + nums[i])
        r("At %d: can reach %d, far = %d" % (i, i + nums[i], far), "Still inside window [.., %d] of jump %d" % (end, jumps),
          ptr={"nums": {"i": i, "end": end}}, win={"nums": [max(0, i - (i - 0)), end]}, hl={"nums": [i]})
        if i == end:
            jumps += 1; start = end + 1; end = far
            r("Window ends: jump %d, new window to %d" % (jumps, end), "Everything up to %d is reachable in %d jumps" % (end, jumps),
              ptr={"nums": {"end": min(end, n - 1)}}, win={"nums": [start, min(end, n - 1)]})
            if end >= n - 1:
                break
    r("Minimum jumps: %d" % jumps, "The last index lies inside window %d" % jumps, ok={"nums": [n - 1]})
    return r, jumps


@T("lc274", [[3, 0, 6, 1, 5]])
def _(citations):
    c = sorted(citations, reverse=True)
    n = len(c)
    rank = [""] * n
    r = Rec("array", rows=[["citations", citations[:]], ["sorted ↓", c[:]], ["papers so far", rank[:]]])
    r("Sort citations from most to fewest", "Sorted: " + L(c))
    h = 0
    for i, x in enumerate(c):
        rank[i] = i + 1
        if x >= i + 1:
            h = i + 1
            r("Paper %d has %d ≥ %d citations" % (i + 1, x, i + 1), "%d papers with at least %d citations → h ≥ %d" % (i + 1, i + 1, h),
              set={"papers so far": row(rank)}, ok={"sorted ↓": list(range(i + 1))}, ptr={"sorted ↓": {"i": i}})
        else:
            r("Paper %d has only %d < %d citations" % (i + 1, x, i + 1), "h cannot reach %d; it stays %d" % (i + 1, h),
              set={"papers so far": row(rank)}, ok={"sorted ↓": list(range(h))}, bad={"sorted ↓": [i]}, ptr={"sorted ↓": {"i": i}})
            break
    r("H-index = %d" % h, "%d papers have at least %d citations each" % (h, h), ok={"sorted ↓": list(range(h))})
    return r, h


@T("lc380", {"ops": ["RandomizedSet", "insert", "insert", "insert", "remove", "insert", "remove", "insert"],
             "args": [[], [5], [8], [2], [8], [9], [7], [5]]})
def _(spec):
    cap = 4
    vals = [""] * cap
    r = Rec("array", rows=[["vals", vals[:]]])
    pos, arr, out = {}, [], [None]
    r("A list for values, a map value → index", "insert / remove / getRandom all in O(1)")
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        x = a[0]
        if op == "insert":
            if x in pos:
                out.append(False)
                r("insert(%d): already there → false" % x, "map has %d at index %d" % (x, pos[x]), set={"vals": row(vals)}, bad={"vals": [pos[x]]})
                continue
            pos[x] = len(arr); arr.append(x); vals[pos[x]] = x; out.append(True)
            r("insert(%d): append at index %d" % (x, pos[x]), "map: " + ", ".join("%s→%s" % kv for kv in pos.items()),
              set={"vals": row(vals)}, ok={"vals": [pos[x]]})
        else:
            if x not in pos:
                out.append(False)
                r("remove(%d): not present → false" % x, "The map has no key %d" % x, set={"vals": row(vals)})
                continue
            i, last = pos[x], arr[-1]
            arr[i] = last; pos[last] = i; arr.pop(); del pos[x]
            vals = arr + [""] * (cap - len(arr)); out.append(True)
            r("remove(%d): move last value %d into its slot" % (x, last), "Then pop the end — no shifting · map: " + ", ".join("%s→%s" % kv for kv in pos.items()),
              set={"vals": row(vals)}, hl={"vals": [i]})
    r("Every operation touched O(1) slots", "Results: " + ", ".join("null" if v is None else str(v).lower() for v in out), set={"vals": row(vals)})
    return r, out


@T("lc238", [[1, 2, 3, 4]])
def _(nums):
    n = len(nums)
    ans = [""] * n
    r = Rec("array", rows=[["nums", nums[:]], ["answer", ans[:]]])
    r("answer[i] = product left of i × product right of i", "Two passes, no division")
    p = 1
    for i in range(n):
        ans[i] = p
        r("Left pass i=%d: answer = %d" % (i, p), "Product of everything left of %d is %d; then × %d" % (i, p, nums[i]),
          set={"answer": row(ans)}, ptr={"nums": {"i": i}}, hl={"nums": list(range(i))})
        p *= nums[i]
    s = 1
    for i in range(n - 1, -1, -1):
        ans[i] *= s
        r("Right pass i=%d: × %d → %d" % (i, s, ans[i]), "Product of everything right of %d is %d" % (i, s),
          set={"answer": row(ans)}, ptr={"nums": {"i": i}}, hl={"nums": list(range(i + 1, n))}, ok={"answer": list(range(i, n))})
        s *= nums[i]
    r("Done: " + L(ans), "Each slot holds the product of all other values", set={"answer": row(ans)}, ok={"answer": list(range(n))})
    return r, ans


@T("lc134", [[1, 2, 3, 4, 5], [3, 4, 5, 1, 2]])
def _(gas, cost):
    n = len(gas)
    diff = [g - c for g, c in zip(gas, cost)]
    tank = [""] * n
    r = Rec("array", rows=[["gas", gas], ["cost", cost], ["gas − cost", diff], ["tank", tank[:]]])
    total, cur, start = 0, 0, 0
    r("If total gas ≥ total cost, one start works", "Drive along; when the tank goes negative, start after that station")
    for i in range(n):
        total += diff[i]; cur += diff[i]; tank[i] = cur
        if cur < 0:
            r("Station %d: tank %d < 0, reset" % (i, cur), "No start in %d..%d works; try start = %d" % (start, i, i + 1),
              set={"tank": row(tank)}, ptr={"gas − cost": {"start": start, "i": i}}, bad={"tank": [i]})
            start, cur = i + 1, 0
        else:
            r("Station %d: tank %d" % (i, cur), "Running from start %d is still fine · total %d" % (start, total),
              set={"tank": row(tank)}, ptr={"gas − cost": {"start": start, "i": i}}, ok={"tank": [i]})
    ans = start if total >= 0 else -1
    r("Total %d ≥ 0 → start at station %d" % (total, start) if ans >= 0 else "Total < 0: impossible",
      "Gas left over overall makes the full circle possible" if ans >= 0 else "Not enough gas overall → −1",
      set={"tank": row(tank)}, ok={"gas − cost": [start]} if ans >= 0 else None)
    return r, ans


@T("lc135", [[1, 3, 2, 2, 1]])
def _(ratings):
    n = len(ratings)
    c = [1] * n
    r = Rec("array", rows=[["ratings", ratings], ["candies", c[:]]])
    r("Everyone starts with 1 candy", "Left pass fixes left neighbours, right pass fixes right ones")
    for i in range(1, n):
        if ratings[i] > ratings[i - 1]:
            c[i] = c[i - 1] + 1
            r("Left pass: %d > %d → %d candies" % (ratings[i], ratings[i - 1], c[i]), "Child %d beats its left neighbour" % i,
              set={"candies": row(c)}, ptr={"ratings": {"i": i}}, hl={"candies": [i]})
        else:
            r("Left pass: %d ≤ %d → keep %d" % (ratings[i], ratings[i - 1], c[i]), "No rule from the left for child %d" % i,
              set={"candies": row(c)}, ptr={"ratings": {"i": i}})
    for i in range(n - 2, -1, -1):
        if ratings[i] > ratings[i + 1] and c[i] <= c[i + 1]:
            c[i] = c[i + 1] + 1
            r("Right pass: %d > %d → %d candies" % (ratings[i], ratings[i + 1], c[i]), "Child %d must beat its right neighbour too" % i,
              set={"candies": row(c)}, ptr={"ratings": {"i": i}}, hl={"candies": [i]})
        else:
            r("Right pass: child %d already fine" % i, "candies %d satisfy the right neighbour rule" % c[i],
              set={"candies": row(c)}, ptr={"ratings": {"i": i}})
    r("Minimum total: %d" % sum(c), " + ".join(map(str, c)), set={"candies": row(c)}, ok={"candies": list(range(n))})
    return r, sum(c)


@T("lc42", [[0, 1, 0, 2, 1, 0, 1, 3, 2, 1, 2, 1]])
def _(h):
    n = len(h)
    w = [""] * n
    r = Rec("array", rows=[["height", h], ["water", w[:]]])
    l, rr, lm, rm, tot = 0, n - 1, 0, 0, 0
    r("Two pointers; the lower wall side is settled", "Water at i = (max wall on that side) − height[i]",
      ptr={"height": {"L": l, "R": rr}})
    while l < rr:
        if h[l] < h[rr]:
            lm = max(lm, h[l]); w[l] = lm - h[l]; tot += w[l]
            r("Left side is lower: water[%d] = %d − %d = %d" % (l, lm, h[l], w[l]), "Right wall %d ≥ left max, so left max decides · total %d" % (h[rr], tot),
              set={"water": row(w)}, ptr={"height": {"L": l, "R": rr}}, hl={"water": [l]})
            l += 1
        else:
            rm = max(rm, h[rr]); w[rr] = rm - h[rr]; tot += w[rr]
            r("Right side is lower: water[%d] = %d − %d = %d" % (rr, rm, h[rr], w[rr]), "Left wall %d ≥ right max, so right max decides · total %d" % (h[l], tot),
              set={"water": row(w)}, ptr={"height": {"L": l, "R": rr}}, hl={"water": [rr]})
            rr -= 1
    r("Trapped water: %d" % tot, "The pointers met at index %d" % l, set={"water": row([x if x != "" else 0 for x in w])},
      ok={"water": [i for i in range(n) if w[i] not in ("", 0)]})
    return r, tot


@T("lc13", ["MCMXCIV"])
def _(s):
    V = dict(I=1, V=5, X=10, L=50, C=100, D=500, M=1000)
    n = len(s)
    sg = [""] * n
    r = Rec("array", rows=[["s", list(s)], ["value", [V[c] for c in s]], ["added", sg[:]]])
    tot = 0
    r("Add each symbol; subtract it if a bigger one follows", "IV = 4, CM = 900: the smaller symbol comes first")
    for i, ch in enumerate(s):
        v = V[ch]
        if i + 1 < n and v < V[s[i + 1]]:
            tot -= v; sg[i] = -v
            r("%s before %s: subtract %d" % (ch, s[i + 1], v), "Running total %d" % tot, set={"added": row(sg)}, ptr={"s": {"i": i}}, bad={"added": [i]})
        else:
            tot += v; sg[i] = v
            r("%s: add %d" % (ch, v), "Running total %d" % tot, set={"added": row(sg)}, ptr={"s": {"i": i}}, ok={"added": [i]})
    r("%s = %d" % (s, tot), " + ".join(str(x) for x in sg).replace("+ -", "− "), set={"added": row(sg)})
    return r, tot


@T("lc12", [1994])
def _(num):
    vals = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
    syms = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
    used = [0] * 13
    r = Rec("array", rows=[["symbol", syms], ["value", vals], ["used", used[:]]])
    out, left = "", num
    r("Greedy: take the biggest symbol that still fits", "Start with %d; the table includes the 6 subtractive pairs" % num)
    for i, v in enumerate(vals):
        while left >= v:
            left -= v; out += syms[i]; used[i] += 1
            r("%d ≥ %d: write %s" % (left + v, v, syms[i]), "Left: %d · so far %s" % (left, out), set={"used": row(used)},
              ptr={"value": {"v": i}}, ok={"used": [i]})
        if left == 0:
            break
    r("%d = %s" % (num, out), "Each step removed the largest possible value", set={"used": row(used)},
      ok={"used": [i for i in range(13) if used[i]]})
    return r, out


@T("lc58", ["fly me to the moon  "])
def _(s):
    r = Rec("array", rows=[["s", [c if c != " " else "␣" for c in s]]])
    i = len(s) - 1
    r("Scan from the end", "Skip trailing spaces, then count letters until a space", ptr={"s": {"i": i}})
    while i >= 0 and s[i] == " ":
        r("Index %d is a space: skip" % i, "Trailing spaces are not part of a word", ptr={"s": {"i": i}}, bad={"s": [i]})
        i -= 1
    n, end = 0, i
    while i >= 0 and s[i] != " ":
        n += 1
        r("'%s' is a letter: length %d" % (s[i], n), "Counting the last word backwards", ptr={"s": {"i": i}}, ok={"s": list(range(i, end + 1))})
        i -= 1
    r("Space before the word: stop", "The last word '%s' has length %d" % (s[end - n + 1:end + 1], n), ok={"s": list(range(end - n + 1, end + 1))})
    return r, n


@T("lc14", [["flower", "flow", "flight"]])
def _(strs):
    W = max(map(len, strs))
    g = [list(s) + [""] * (W - len(s)) for s in strs]
    r = Rec("grid", grid=g)
    r("Compare the words column by column", "The prefix grows while every word has the same letter")
    ok, col = [], 0
    while True:
        cs = [s[col] if col < len(s) else None for s in strs]
        cells = [[k, col] for k in range(len(strs))]
        if None in cs or len(set(cs)) > 1:
            r("Column %d differs: %s" % (col, ", ".join(c or "(end)" for c in cs)), "Stop here: prefix = '%s'" % strs[0][:col], ok=ok[:], bad=cells)
            break
        ok += cells
        r("Column %d: all '%s'" % (col, cs[0]), "Prefix so far: '%s'" % strs[0][:col + 1], ok=ok[:], hl=cells)
        col += 1
    r("Longest common prefix: '%s'" % strs[0][:col], "Checked %d columns × %d words" % (col + 1, len(strs)), ok=ok)
    return r, strs[0][:col]


@T("lc151", ["the sky is blue"])
def _(s):
    w = s.split()
    r = Rec("array", rows=[["words", w[:]]])
    r("Split into words, then reverse the list", "split() drops extra spaces: " + L(w))
    a, b = 0, len(w) - 1
    while a < b:
        w[a], w[b] = w[b], w[a]
        r("Swap '%s' and '%s'" % (w[b], w[a]), "Two pointers move towards the middle", set={"words": row(w)}, ptr={"words": {"l": a, "r": b}}, hl={"words": [a, b]})
        a, b = a + 1, b - 1
    out = " ".join(w)
    r("Join with single spaces", "'%s'" % out, set={"words": row(w)}, ok={"words": list(range(len(w)))})
    return r, out


@T("lc6", ["PAYPALISHIRING", 3])
def _(s, nr):
    cols, rr, c, d, pos = [], 0, 0, 1, []
    for ch in s:
        pos.append((rr, c))
        if nr > 1:
            if rr == 0: d = 1
            elif rr == nr - 1: d = -1
            if d == 1: rr += 1
            else: rr -= 1; c += 1
    C = max(p[1] for p in pos) + 1
    g = [[""] * C for _ in range(nr)]
    r = Rec("grid", grid=[row_[:] for row_ in g])
    r("Write the letters down and diagonally up", "%d rows: bounce at the top and bottom row" % nr)
    sets = []
    for k, ch in enumerate(s):
        (a, b) = pos[k]
        sets.append([a, b, ch])
        dirn = "down" if (k + 1 < len(s) and pos[k + 1][0] > a) else "up-right"
        r("'%s' goes to row %d" % (ch, a), "Next letter moves %s" % dirn, set=sets[:], hl=[[a, b]])
    rows_ = ["".join(ch for (a, b, ch) in sorted([t for t in sets if t[0] == rw], key=lambda t: t[1])) for rw in range(nr)]
    out = "".join(rows_)
    for rw in range(nr):
        r("Read row %d: %s" % (rw, rows_[rw]), "Output so far: " + "".join(rows_[:rw + 1]), set=sets, ok=[[t[0], t[1]] for t in sets if t[0] <= rw])
    r("Result: " + out, "Row-by-row reading of the zigzag", set=sets, ok=[[t[0], t[1]] for t in sets])
    return r, out


@T("lc28", ["mississippi", "issip"])
def _(h, nd):
    r = Rec("array", rows=[["haystack", list(h)], ["needle", list(nd)]])
    m = len(nd)
    r("Try each start; compare the needle letter by letter", "Stop a try at the first mismatch")
    for i in range(len(h) - m + 1):
        k = 0
        while k < m and h[i + k] == nd[k]:
            k += 1
        if k == m:
            r("Start %d: all %d letters match" % (i, m), "First occurrence at index %d" % i, win={"haystack": [i, i + m - 1]}, ok={"haystack": list(range(i, i + m)), "needle": list(range(m))})
            return r, i
        r("Start %d: mismatch at needle[%d]" % (i, k), "'%s' ≠ '%s' after %d matching letters" % (h[i + k], nd[k], k),
          win={"haystack": [i, i + m - 1]}, ok={"haystack": list(range(i, i + k)), "needle": list(range(k))}, bad={"haystack": [i + k], "needle": [k]})
    r("No match", "Return −1", )
    return r, -1


@T("lc68", [["This", "is", "an", "example", "of", "text", "justification."], 16])
def _(words, W):
    lines, cur = [], []
    for w in words:
        if cur and len(" ".join(cur + [w])) > W:
            lines.append(cur); cur = []
        cur.append(w)
    lines.append(cur)
    r = Rec("array", rows=[["words", words[:]]])
    built, out, start = [["words", words[:]]], [], 0
    r("Pack words greedily, then spread the spaces", "Width %d; the last line is left-aligned" % W, rows_after=[x[:] for x in built])
    for li, ln in enumerate(lines):
        idx = list(range(start, start + len(ln)))
        r("Line %d takes: %s" % (li + 1, " ".join(ln)), "%d letters; adding '%s' would pass width %d" % (sum(map(len, ln)), words[start + len(ln)] if start + len(ln) < len(words) else "nothing", W),
          rows_after=[x[:] for x in built], hl={"words": idx})
        letters = sum(map(len, ln))
        cells = []
        if li == len(lines) - 1 or len(ln) == 1:
            txt = " ".join(ln).ljust(W)
            for k, w in enumerate(ln):
                cells.append(w)
                if k < len(ln) - 1:
                    cells.append("_")
            pad = W - len(" ".join(ln))
            if pad:
                cells.append(" ".join(["_"] * min(pad, 4)) + ("…" if pad > 4 else ""))
            why = "Last line: single spaces, then %d spaces of padding on the right" % pad
        else:
            gaps = len(ln) - 1; sp = W - letters; q, rem = divmod(sp, gaps)
            txt = ""
            for k, w in enumerate(ln[:-1]):
                g = q + (1 if k < rem else 0)
                txt += w + " " * g
                cells += [w, " ".join(["_"] * g)]
            txt += ln[-1]; cells.append(ln[-1])
            why = "%d spaces over %d gaps: %d each%s" % (sp, gaps, q, ", the extra ones go left" if rem else "")
        out.append(txt)
        built.append(["line %d" % (li + 1), cells])
        r("Line %d justified" % (li + 1), why, rows_after=[x[:] for x in built], ok={"words": idx, "line %d" % (li + 1): list(range(len(cells)))})
        start += len(ln)
    r("Done: %d lines of width %d" % (len(out), W), " | ".join(t.replace(" ", "_") for t in out), rows_after=built)
    return r, out
