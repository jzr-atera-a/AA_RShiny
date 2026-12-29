from ._tr import T, Rec, row, L


# ── bits ─────────────────────────────────────────────────────────────────────────────────────────────────────────
@T("lc67", ["1010", "1011"])
def _(a, b):
    A, B = int(a, 2), int(b, 2)
    W = max(len(a), len(b)) + 1
    r = Rec("bits", width=W)
    r("Add from the rightmost bit with a carry", "a = %s, b = %s" % (a, b), rows=[["a", A], ["b", B]])
    i, j, carry, out = len(a) - 1, len(b) - 1, 0, ""
    col = 0
    while i >= 0 or j >= 0 or carry:
        x = int(a[i]) if i >= 0 else 0
        y = int(b[j]) if j >= 0 else 0
        s = x + y + carry
        out = str(s % 2) + out
        r("Bit %d: %d + %d + carry %d = %d" % (col, x, y, carry, s), "Write %d, carry %d" % (s % 2, s // 2), rows=[["a", A], ["b", B], ["sum", int(out, 2)]])
        carry = s // 2; i -= 1; j -= 1; col += 1
    r("Sum = %s" % out, "%d + %d = %d" % (A, B, int(out, 2)), rows=[["a", A], ["b", B], ["sum", int(out, 2)]])
    return r, out


@T("lc190", [43261596])
def _(n):
    r = Rec("bits", width=32)
    res = 0
    r("Take bits from the right, push them in from the left", "32 rounds: res = (res << 1) | (n & 1)", rows=[["n", n], ["result", 0]])
    x = n
    for k in range(32):
        res = (res << 1) | (x & 1); x >>= 1
        if k % 4 == 3:
            r("After %d bits" % (k + 1), "Bits %d–%d of n are now at the top of result" % (k - 3, k), rows=[["n", n], ["n (shifted)", x], ["result", res << (31 - k)]])
    r("Reversed: %d" % res, "Bit i moved to bit 31 − i", rows=[["n", n], ["result", res]])
    return r, res


@T("lc191", [11])
def _(n):
    r = Rec("bits", width=4)
    c = 0
    r("n & (n − 1) clears the lowest set bit", "Count how many times until n is 0", rows=[["n", n]])
    while n:
        m = n & (n - 1); c += 1
        r("%d & %d = %d" % (n, n - 1, m), "One set bit removed · count %d" % c, rows=[["n", n], ["n − 1", n - 1], ["n & (n − 1)", m]])
        n = m
    r("%d set bits" % c, "The loop ran once per 1-bit", rows=[["n", 0]])
    return r, c


@T("lc136", [[4, 1, 2, 1, 2]])
def _(nums):
    r = Rec("bits", width=3)
    acc = 0
    r("XOR everything: pairs cancel out", "x ^ x = 0 and x ^ 0 = x", rows=[["acc", 0]])
    for x in nums:
        old = acc; acc ^= x
        r("%d ^ %d = %d" % (old, x, acc), "Bits flip where %d has 1s" % x, rows=[["acc", old], ["x", x], ["acc ^ x", acc]])
    r("The single number is %d" % acc, "Every value seen twice cancelled", rows=[["result", acc]])
    return r, acc


@T("lc137", [[2, 2, 3, 2]])
def _(nums):
    r = Rec("bits", width=2)
    ones = twos = 0
    r("Count each bit mod 3 with two masks", "ones = bits seen once, twos = bits seen twice", rows=[["ones", 0], ["twos", 0]])
    for x in nums:
        ones = (ones ^ x) & ~twos
        twos = (twos ^ x) & ~ones
        r("Read %d" % x, "ones = %d, twos = %d (a third time clears both)" % (ones, twos), rows=[["x", x], ["ones", ones], ["twos", twos]])
    r("Answer: ones = %d" % ones, "Bits seen three times vanished", rows=[["result", ones]])
    return r, ones


@T("lc201", [5, 7])
def _(left, right):
    r = Rec("bits", width=3)
    s = 0
    r("AND of a range keeps only the common prefix", "Shift both right until they are equal", rows=[["left", left], ["right", right]])
    while left < right:
        left >>= 1; right >>= 1; s += 1
        r("Shift %d: %d vs %d" % (s, left, right), "The changing low bits are dropped", rows=[["left", left], ["right", right]])
    ans = left << s
    r("Prefix %d shifted back: %d" % (left, ans), "Shift left %d times" % s, rows=[["result", ans]])
    return r, ans


# ── math ─────────────────────────────────────────────────────────────────────────────────────────────────────────
@T("lc9", [12321])
def _(x):
    r = Rec("array", rows=[["x", [x, "", "", ""]], ["reversed half", [0, "", "", ""]]])
    xs, rv = [x], [0]
    r("Reverse only the last half of the digits", "Stop when the reversed part reaches the rest")
    if x < 0 or (x % 10 == 0 and x):
        return r, False
    while x > rv[-1]:
        d = x % 10
        x //= 10; xs.append(x); rv.append(rv[-1] * 10 + d)
        r("Move digit %d: x = %d, rev = %d" % (d, x, rv[-1]), "x %s rev" % (">" if x > rv[-1] else "≤"),
          set={"x": row(xs + [""] * (4 - len(xs))), "reversed half": row(rv + [""] * (4 - len(rv)))}, hl={"x": [len(xs) - 1], "reversed half": [len(rv) - 1]})
    ans = x == rv[-1] or x == rv[-1] // 10
    r("%d vs %d → %s" % (x, rv[-1], "palindrome" if ans else "not a palindrome"), "Odd length: drop the middle digit (rev // 10)",
      set={"x": row(xs + [""] * (4 - len(xs))), "reversed half": row(rv + [""] * (4 - len(rv)))})
    return r, ans


@T("lc66", [[9, 9]])
def _(d):
    r = Rec("array", rows=[["digits", d[:]]])
    a = d[:]
    r("Add 1 from the last digit", "A 9 becomes 0 and carries left")
    for i in range(len(a) - 1, -1, -1):
        if a[i] < 9:
            a[i] += 1
            r("%d + 1 = %d: no carry" % (a[i] - 1, a[i]), "Done: " + L(a), set={"digits": row(a)}, ok={"digits": [i]})
            return r, a
        a[i] = 0
        r("9 + 1 = 10: write 0, carry 1", "Move left to index %d" % (i - 1), set={"digits": row(a)}, bad={"digits": [i]})
    a = [1] + a
    r("Carry left over: prepend 1", L(a), rows_after=[["digits", a]], ok={"digits": [0]})
    return r, a


@T("lc172", [130])
def _(n):
    steps = []
    p = 5
    while p <= n:
        steps.append(p); p *= 5
    r = Rec("array", rows=[["power of 5", steps], ["multiples ≤ %d" % n, [""] * len(steps)]])
    tot, cnt = 0, []
    r("Each trailing zero needs a factor 5 (2s are plenty)", "Count multiples of 5, 25, 125 … up to %d" % n)
    for p in steps:
        c = n // p; cnt.append(c); tot += c
        r("%d // %d = %d" % (n, p, c), "Each adds one more factor 5 · total %d" % tot, set={"multiples ≤ %d" % n: row(cnt + [""] * (len(steps) - len(cnt)))},
          hl={"power of 5": [len(cnt) - 1]})
    r("%d! ends with %d zeros" % (n, tot), " + ".join(map(str, cnt)), set={"multiples ≤ %d" % n: row(cnt)})
    return r, tot


@T("lc69", [27])
def _(x):
    rs = list(range(0, x // 2 + 2))
    r = Rec("array", rows=[["r", rs], ["r²", [k * k for k in rs]]])
    lo, hi, ans = 0, x, 0
    r("Binary search the largest r with r² ≤ %d" % x, "lo = 0, hi = %d" % x)
    while lo <= hi:
        mid = (lo + hi) // 2
        if mid * mid <= x:
            ans = mid
            r("mid %d: %d ≤ %d → answer ≥ %d" % (mid, mid * mid, x, mid), "lo = %d" % (mid + 1), ok={"r": [mid]}, ptr={"r": {"mid": mid}})
            lo = mid + 1
        else:
            r("mid %d: %d > %d → too big" % (mid, mid * mid, x), "hi = %d" % (mid - 1), bad={"r": [mid]}, ptr={"r": {"mid": mid}})
            hi = mid - 1
    r("⌊√%d⌋ = %d" % (x, ans), "%d² = %d ≤ %d < %d² = %d" % (ans, ans * ans, x, ans + 1, (ans + 1) ** 2), ok={"r": [ans]})
    return r, ans


@T("lc50", [2.0, 10])
def _(x, n):
    r = Rec("bits", width=4)
    res, base, k = 1.0, x, n
    r("Fast power: square the base, use n's bits", "n = %d in binary; a 1-bit multiplies base into the result" % n, rows=[["n", n]])
    while k:
        if k & 1:
            res *= base
            r("Low bit 1: result × %g = %g" % (base, res), "Then square the base and shift n", rows=[["n", k]])
        else:
            r("Low bit 0: skip", "Square the base %g → %g" % (base, base * base), rows=[["n", k]])
        base *= base; k >>= 1
    r("%g^%d = %g" % (x, n, res), "O(log n) multiplications", rows=[["n", n]])
    return r, res


@T("lc149", [[[1, 1], [3, 2], [5, 3], [4, 1], [2, 3], [1, 4]]])
def _(pts):
    from math import gcd
    X = max(p[0] for p in pts) + 1
    Y = max(p[1] for p in pts) + 1
    g = [["" for _ in range(X)] for _ in range(Y)]
    cell = lambda p: [Y - 1 - p[1], p[0]]
    for p in pts:
        c = cell(p); g[c[0]][c[1]] = "•"
    r = Rec("grid", grid=g)
    best, bl = 1, []
    r("Fix one point; group the others by slope", "Slope as a reduced fraction dy/dx avoids float errors")
    for i, p in enumerate(pts):
        cnt = {}
        for q in pts[i + 1:]:
            dx, dy = q[0] - p[0], q[1] - p[1]
            d = gcd(dx, dy) or 1
            dx, dy = dx // d, dy // d
            if dx < 0 or (dx == 0 and dy < 0):
                dx, dy = -dx, -dy
            cnt.setdefault((dy, dx), []).append(q)
        if not cnt:
            continue
        s, line = max(cnt.items(), key=lambda kv: len(kv[1]))
        if len(line) + 1 > best:
            best, bl = len(line) + 1, [p] + line
        r("From (%d, %d): slope %d/%d hits %d" % (p[0], p[1], s[0], s[1], len(line) + 1), "Best line so far: %d points" % best,
          hl=[cell(q) for q in line], ok=[cell(p)], bad=None)
    r("Max points on a line: %d" % best, " ".join("(%d,%d)" % tuple(q) for q in bl), ok=[cell(q) for q in bl])
    return r, best


# ── dynamic programming ──────────────────────────────────────────────────────────────────────────────────────────
@T("lc70", [6])
def _(n):
    ways = [""] * (n + 1)
    r = Rec("array", rows=[["step", list(range(n + 1))], ["ways", ways[:]]])
    ways[0] = 1; ways[1] = 1
    r("ways[i] = ways[i − 1] + ways[i − 2]", "Last move is 1 step or 2 steps · ways[0] = ways[1] = 1", set={"ways": row(ways)}, ok={"ways": [0, 1]})
    for i in range(2, n + 1):
        ways[i] = ways[i - 1] + ways[i - 2]
        r("ways[%d] = %d + %d = %d" % (i, ways[i - 1], ways[i - 2], ways[i]), "From step %d or step %d" % (i - 1, i - 2), set={"ways": row(ways)},
          hl={"ways": [i - 1, i - 2]}, ok={"ways": [i]})
    r("%d ways to climb %d steps" % (ways[n], n), "Fibonacci numbers", set={"ways": row(ways)}, ok={"ways": [n]})
    return r, ways[n]


@T("lc198", [[2, 7, 9, 3, 1]])
def _(nums):
    n = len(nums)
    best = [""] * n
    r = Rec("array", rows=[["money", nums], ["best up to here", best[:]]])
    r("best[i] = max(best[i−1], best[i−2] + money[i])", "Skip this house, or rob it and skip the previous one")
    for i, x in enumerate(nums):
        a = best[i - 1] if i >= 1 else 0
        b = (best[i - 2] if i >= 2 else 0) + x
        best[i] = max(a, b)
        r("House %d: max(%d, %d) = %d" % (i, a, b, best[i]), "Rob it" if b >= a else "Skip it", set={"best up to here": row(best)},
          ptr={"money": {"i": i}}, ok={"best up to here": [i]})
    r("Maximum loot: %d" % best[-1], "Houses never adjacent", set={"best up to here": row(best)}, ok={"best up to here": [n - 1]})
    return r, best[-1]


@T("lc139", ["leetcode", ["leet", "code"]])
def _(s, words):
    n = len(s)
    dp = ["F"] * (n + 1)
    dp[0] = "T"
    r = Rec("array", rows=[["s", list(s) + [""]], ["dp (prefix ok)", dp[:]]])
    ws = set(words)
    r("dp[i] = can s[:i] be split into words?", "dp[0] = True (empty prefix)", set={"dp (prefix ok)": row(dp)}, ok={"dp (prefix ok)": [0]})
    for i in range(1, n + 1):
        hit = None
        for j in range(i):
            if dp[j] == "T" and s[j:i] in ws:
                hit = j; break
        dp[i] = "T" if hit is not None else "F"
        r(("dp[%d]: '%s' is a word after dp[%d]" % (i, s[hit:i], hit)) if hit is not None else "dp[%d]: no split works" % i,
          "Prefix '%s' → %s" % (s[:i], dp[i]), set={"dp (prefix ok)": row(dp)}, ok={"dp (prefix ok)": [i]} if hit is not None else None,
          hl={"s": list(range(hit, i))} if hit is not None else None)
    ans = dp[n] == "T"
    r("dp[%d] = %s" % (n, dp[n]), "'%s' %s be segmented" % (s, "can" if ans else "cannot"), set={"dp (prefix ok)": row(dp)})
    return r, ans


@T("lc322", [[1, 2, 5], 11])
def _(coins, amount):
    INF = float("inf")
    dp = [0] + [INF] * amount
    r = Rec("array", rows=[["amount", list(range(amount + 1))], ["fewest coins", [0] + [""] * amount]])
    show = lambda: row([("∞" if v == INF else v) for v in dp])
    r("dp[a] = 1 + min(dp[a − coin])", "Coins %s; dp[0] = 0" % L(coins), set={"fewest coins": row([0] + [""] * amount)})
    for a in range(1, amount + 1):
        best, bc = INF, None
        for c in coins:
            if c <= a and dp[a - c] + 1 < best:
                best, bc = dp[a - c] + 1, c
        dp[a] = best
        r("dp[%d] = %s" % (a, "∞" if best == INF else best), ("Use coin %d after dp[%d] = %d" % (bc, a - bc, dp[a - bc])) if bc else "No coin fits",
          set={"fewest coins": show()}, hl={"fewest coins": [a - bc]} if bc else None, ok={"fewest coins": [a]})
    ans = -1 if dp[amount] == INF else dp[amount]
    r("Fewest coins for %d: %d" % (amount, ans), "11 = 5 + 5 + 1" if amount == 11 else "Read dp[amount]", set={"fewest coins": show()}, ok={"fewest coins": [amount]})
    return r, ans


@T("lc300", [[10, 9, 2, 5, 3, 7, 101, 18]])
def _(nums):
    import bisect
    n = len(nums)
    r = Rec("array", rows=[["nums", nums], ["tails", [""] * n]])
    t = []
    r("tails[k] = smallest end of an increasing run of length k+1", "Binary search where each value goes")
    for i, x in enumerate(nums):
        k = bisect.bisect_left(t, x)
        if k == len(t):
            t.append(x); why = "%d is larger than every tail: extend to length %d" % (x, len(t))
        else:
            old = t[k]; t[k] = x; why = "Replace tails[%d] = %d with smaller %d" % (k, old, x)
        r("Read %d → tails %s" % (x, L(t)), why, set={"tails": row(t + [""] * (n - len(t)))}, ptr={"nums": {"i": i}}, ok={"tails": [k]})
    r("LIS length: %d" % len(t), "The number of tails", set={"tails": row(t + [""] * (n - len(t)))}, ok={"tails": list(range(len(t)))})
    return r, len(t)


@T("lc120", [[[2], [3, 4], [6, 5, 7], [4, 1, 8, 3]]])
def _(tri):
    n = len(tri)
    g = [[str(v) for v in rw] + [""] * (n - len(rw)) for rw in tri]
    r = Rec("grid", grid=g)
    dp = tri[-1][:]
    sets = [[n - 1, j, dp[j]] for j in range(n)]
    r("Bottom-up: the last row is its own best", "Each cell = its value + min of the two cells below", set=sets[:], ok=[[n - 1, j] for j in range(n)])
    for i in range(n - 2, -1, -1):
        for j in range(i + 1):
            a, b = dp[j], dp[j + 1]
            dp[j] = tri[i][j] + min(a, b)
            sets.append([i, j, dp[j]])
            r("(%d,%d): %d + min(%d, %d) = %d" % (i, j, tri[i][j], a, b, dp[j]), "Best path from here to the bottom", set=sets[:], hl=[[i + 1, j], [i + 1, j + 1]], ok=[[i, j]])
    r("Minimum path sum: %d" % dp[0], "Read at the top", set=sets, ok=[[0, 0]])
    return r, dp[0]


@T("lc64", [[[1, 3, 1], [1, 5, 1], [4, 2, 1]]])
def _(g):
    R, C = len(g), len(g[0])
    r = Rec("grid", grid=[rw[:] for rw in g])
    dp = [[0] * C for _ in range(R)]
    sets = []
    r("dp = cell + min(from above, from left)", "Fill row by row; the first row and column have one way in")
    for i in range(R):
        for j in range(C):
            if i == 0 and j == 0:
                dp[i][j] = g[i][j]; why = "Start"
            elif i == 0:
                dp[i][j] = g[i][j] + dp[i][j - 1]; why = "Only from the left"
            elif j == 0:
                dp[i][j] = g[i][j] + dp[i - 1][j]; why = "Only from above"
            else:
                dp[i][j] = g[i][j] + min(dp[i - 1][j], dp[i][j - 1]); why = "min(%d above, %d left)" % (dp[i - 1][j], dp[i][j - 1])
            sets.append([i, j, dp[i][j]])
            r("(%d,%d): %d + best in = %d" % (i, j, g[i][j], dp[i][j]), why, set=sets[:], ok=[[i, j]])
    path, i, j = [[R - 1, C - 1]], R - 1, C - 1
    while i or j:
        if i and (not j or dp[i - 1][j] <= dp[i][j - 1]):
            i -= 1
        else:
            j -= 1
        path.append([i, j])
    r("Minimum path sum: %d" % dp[-1][-1], "Trace back the cheaper neighbour", set=sets, path=path[::-1])
    return r, dp[-1][-1]


@T("lc63", [[[0, 0, 0, 0], [0, 1, 0, 0], [0, 0, 0, 1], [1, 0, 0, 0]]])
def _(g):
    R, C = len(g), len(g[0])
    r = Rec("grid", grid=[["■" if v else "" for v in rw] for rw in g])
    dp = [[0] * C for _ in range(R)]
    sets = []
    r("paths = from above + from left; obstacles have 0", "■ cells block every path through them", bad=[[i, j] for i in range(R) for j in range(C) if g[i][j]])
    for i in range(R):
        for j in range(C):
            if g[i][j]:
                dp[i][j] = 0
                sets.append([i, j, "■"])
                continue
            dp[i][j] = 1 if i == 0 and j == 0 else (dp[i - 1][j] if i else 0) + (dp[i][j - 1] if j else 0)
            sets.append([i, j, dp[i][j]])
            r("(%d,%d) = %d" % (i, j, dp[i][j]), "%s above + %s left" % (dp[i - 1][j] if i else 0, dp[i][j - 1] if j else 0) if (i or j) else "One way to stand on the start",
              set=sets[:], ok=[[i, j]], bad=[[a, b] for a in range(R) for b in range(C) if g[a][b]])
    r("%d unique paths" % dp[-1][-1], "Read at the bottom-right", set=sets, ok=[[R - 1, C - 1]])
    return r, dp[-1][-1]


@T("lc5", ["babad"])
def _(s):
    n = len(s)
    r = Rec("array", rows=[["s", list(s)]])
    best = (0, 0)
    r("Expand around every centre", "2n − 1 centres: on a letter (odd) or between two (even)")
    for c in range(2 * n - 1):
        lo, hi = c // 2, c // 2 + c % 2
        while lo >= 0 and hi < n and s[lo] == s[hi]:
            lo -= 1; hi += 1
        lo += 1; hi -= 1
        where = "letter %d" % (c // 2) if c % 2 == 0 else "between %d and %d" % (c // 2, c // 2 + 1)
        if hi >= lo and hi - lo > best[1] - best[0]:
            best = (lo, hi)
        r(("Centre %s: '%s'" % (where, s[lo:hi + 1])) if hi >= lo else "Centre %s: nothing" % where, "Longest so far '%s'" % s[best[0]:best[1] + 1],
          win={"s": [lo, hi]} if hi >= lo else None, ok={"s": list(range(best[0], best[1] + 1))})
    r("Longest palindrome: '%s'" % s[best[0]:best[1] + 1], "O(n²) time, O(1) space", ok={"s": list(range(best[0], best[1] + 1))})
    return r, s[best[0]:best[1] + 1]


@T("lc97", ["aab", "axy", "aaxaby"])
def _(s1, s2, s3):
    R, C = len(s1) + 1, len(s2) + 1
    g = [[""] * (C + 1) for _ in range(R + 1)]
    for j, ch in enumerate(s2):
        g[0][j + 2] = ch
    for i, ch in enumerate(s1):
        g[i + 2][0] = ch
    r = Rec("grid", grid=g)
    dp = [[False] * C for _ in range(R)]
    sets = []
    r("dp[i][j]: s1[:i] and s2[:j] interleave s3[:i+j]", "Rows: letters of s1, columns: letters of s2")
    for i in range(R):
        for j in range(C):
            if i == 0 and j == 0:
                dp[i][j] = True; why = "Empty strings interleave"
            else:
                k = i + j - 1
                a = i > 0 and dp[i - 1][j] and s1[i - 1] == s3[k]
                b = j > 0 and dp[i][j - 1] and s2[j - 1] == s3[k]
                dp[i][j] = a or b
                why = ("s3[%d] = '%s' from s1" % (k, s3[k]) if a else "s3[%d] = '%s' from s2" % (k, s3[k]) if b else "s3[%d] = '%s' fits neither" % (k, s3[k]))
            sets.append([i + 1, j + 1, "T" if dp[i][j] else "F"])
            r("dp[%d][%d] = %s" % (i, j, "T" if dp[i][j] else "F"), why, set=sets[:], ok=[[i + 1, j + 1]] if dp[i][j] else None, bad=None if dp[i][j] else [[i + 1, j + 1]])
    r("Interleaving: %s" % str(dp[-1][-1]).lower(), "Read dp[%d][%d]" % (R - 1, C - 1), set=sets)
    return r, dp[-1][-1]


@T("lc72", ["horse", "ros"])
def _(a, b):
    R, C = len(a) + 1, len(b) + 1
    g = [[""] * (C + 1) for _ in range(R + 1)]
    for j, ch in enumerate(b):
        g[0][j + 2] = ch
    for i, ch in enumerate(a):
        g[i + 2][0] = ch
    r = Rec("grid", grid=g)
    dp = [[0] * C for _ in range(R)]
    sets = []
    for i in range(R):
        dp[i][0] = i; sets.append([i + 1, 1, i])
    for j in range(C):
        dp[0][j] = j; sets.append([1, j + 1, j])
    r("dp[i][j] = edits turning a[:i] into b[:j]", "First row and column: insert or delete everything", set=sets[:])
    for i in range(1, R):
        for j in range(1, C):
            if a[i - 1] == b[j - 1]:
                dp[i][j] = dp[i - 1][j - 1]; why = "'%s' = '%s': copy the diagonal" % (a[i - 1], b[j - 1])
            else:
                rep, dele, ins = dp[i - 1][j - 1], dp[i - 1][j], dp[i][j - 1]
                dp[i][j] = 1 + min(rep, dele, ins)
                op = "replace" if rep <= min(dele, ins) else "delete" if dele <= ins else "insert"
                why = "'%s' ≠ '%s': 1 + min(%d, %d, %d) → %s" % (a[i - 1], b[j - 1], rep, dele, ins, op)
            sets.append([i + 1, j + 1, dp[i][j]])
            r("dp[%d][%d] = %d" % (i, j, dp[i][j]), why, set=sets[:], ok=[[i + 1, j + 1]], hl=[[i, j], [i, j + 1], [i + 1, j]])
    r("Edit distance: %d" % dp[-1][-1], "horse → rorse → rose → ros" if (a, b) == ("horse", "ros") else "Read the bottom-right cell", set=sets)
    return r, dp[-1][-1]


@T("lc123", [[3, 3, 5, 0, 0, 3, 1, 4]])
def _(prices):
    n = len(prices)
    keys = ["buy 1", "sell 1", "buy 2", "sell 2"]
    tab = {k: [""] * n for k in keys}
    r = Rec("array", rows=[["prices", prices]] + [[k, [""] * n] for k in keys])
    b1, s1, b2, s2 = float("-inf"), 0, float("-inf"), 0
    r("Four states: best money after each action", "buy1 → sell1 → buy2 → sell2, updated every day")
    for i, p in enumerate(prices):
        b1 = max(b1, -p); s1 = max(s1, b1 + p); b2 = max(b2, s1 - p); s2 = max(s2, b2 + p)
        for k, v in zip(keys, (b1, s1, b2, s2)):
            tab[k][i] = v
        r("Day %d, price %d" % (i, p), "buy1 %d · sell1 %d · buy2 %d · sell2 %d" % (b1, s1, b2, s2), set={k: row(tab[k]) for k in keys},
          ptr={"prices": {"day": i}}, hl={k: [i] for k in keys})
    r("Max profit with two trades: %d" % s2, "sell 2 on the last day", set={k: row(tab[k]) for k in keys}, ok={"sell 2": [n - 1]})
    return r, s2


@T("lc188", [2, [3, 2, 6, 5, 0, 3]])
def _(k, prices):
    n = len(prices)
    keys = ["buy %d" % (t + 1) for t in range(k)] + ["sell %d" % (t + 1) for t in range(k)]
    tab = {kk: [""] * n for kk in keys}
    r = Rec("array", rows=[["prices", prices]] + [[kk, [""] * n] for kk in keys])
    buy, sell = [float("-inf")] * k, [0] * k
    r("buy[t], sell[t] for each of the %d transactions" % k, "buy[t] = max(buy[t], sell[t−1] − price); sell[t] = max(sell[t], buy[t] + price)")
    for i, p in enumerate(prices):
        for t in range(k):
            buy[t] = max(buy[t], (sell[t - 1] if t else 0) - p)
            sell[t] = max(sell[t], buy[t] + p)
            tab["buy %d" % (t + 1)][i] = buy[t]; tab["sell %d" % (t + 1)][i] = sell[t]
        r("Day %d, price %d" % (i, p), " · ".join("buy%d %d, sell%d %d" % (t + 1, buy[t], t + 1, sell[t]) for t in range(k)),
          set={kk: row(tab[kk]) for kk in keys}, ptr={"prices": {"day": i}}, hl={kk: [i] for kk in keys})
    r("Max profit: %d" % sell[-1], "Buy 2 → sell 6, buy 0 → sell 3" if prices == [3, 2, 6, 5, 0, 3] else "sell %d on the last day" % k,
      set={kk: row(tab[kk]) for kk in keys}, ok={"sell %d" % k: [n - 1]})
    return r, sell[-1]


@T("lc221", [[["1", "0", "1", "0", "0"], ["1", "0", "1", "1", "1"], ["1", "1", "1", "1", "1"], ["1", "0", "0", "1", "0"]]])
def _(m):
    R, C = len(m), len(m[0])
    r = Rec("grid", grid=[rw[:] for rw in m])
    dp = [[0] * C for _ in range(R)]
    sets, best, bc = [], 0, None
    r("dp = side of the largest square ending here", "For a '1': 1 + min(above, left, diagonal)")
    for i in range(R):
        for j in range(C):
            if m[i][j] == "1":
                dp[i][j] = 1 if i == 0 or j == 0 else 1 + min(dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1])
                if dp[i][j] > best:
                    best, bc = dp[i][j], (i, j)
                why = "Edge cell: side 1" if i == 0 or j == 0 else "1 + min(%d, %d, %d)" % (dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1])
            else:
                why = "'0' cell: no square ends here"
            sets.append([i, j, dp[i][j]])
            if m[i][j] == "1" or i == 0:
                r("(%d,%d): side %d" % (i, j, dp[i][j]), why + " · best side %d" % best, set=sets[:], ok=[[i, j]] if dp[i][j] else None, bad=None if dp[i][j] else [[i, j]])
    sq = [[a, b] for a in range(bc[0] - best + 1, bc[0] + 1) for b in range(bc[1] - best + 1, bc[1] + 1)]
    r("Largest square: side %d, area %d" % (best, best * best), "Ends at (%d, %d)" % bc, set=sets, ok=sq)
    return r, best * best
