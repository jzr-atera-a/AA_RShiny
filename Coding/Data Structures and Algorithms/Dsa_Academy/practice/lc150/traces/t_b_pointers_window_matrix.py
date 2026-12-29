from ._tr import T, Rec, row, L


@T("lc125", ["race a car"])
def _(s):
    r = Rec("array", rows=[["s", [c if c != " " else "␣" for c in s]]])
    i, j = 0, len(s) - 1
    r("Two pointers from both ends", "Skip anything that is not a letter or digit; compare lowercase", ptr={"s": {"L": i, "R": j}})
    while i < j:
        if not s[i].isalnum():
            r("'%s' at %d is not alphanumeric: skip" % (s[i] if s[i] != " " else "␣", i), "L moves right", ptr={"s": {"L": i, "R": j}}, bad={"s": [i]})
            i += 1; continue
        if not s[j].isalnum():
            r("'%s' at %d is not alphanumeric: skip" % (s[j] if s[j] != " " else "␣", j), "R moves left", ptr={"s": {"L": i, "R": j}}, bad={"s": [j]})
            j -= 1; continue
        if s[i].lower() != s[j].lower():
            r("'%s' ≠ '%s': not a palindrome" % (s[i], s[j]), "One mismatch is enough → false", ptr={"s": {"L": i, "R": j}}, bad={"s": [i, j]})
            return r, False
        r("'%s' = '%s': match" % (s[i], s[j]), "Both pointers move inwards", ptr={"s": {"L": i, "R": j}}, ok={"s": [i, j]})
        i, j = i + 1, j - 1
    r("Pointers met: palindrome", "Every pair matched → true", ok={"s": list(range(len(s)))})
    return r, True


@T("lc392", ["abc", "ahbgdc"])
def _(s, t):
    r = Rec("array", rows=[["s", list(s)], ["t", list(t)]])
    i, got = 0, []
    r("Walk t once; advance in s on each match", "i points into s, j reads t", ptr={"s": {"i": 0}, "t": {"j": 0}})
    for j, ch in enumerate(t):
        if i < len(s) and s[i] == ch:
            got.append(j); i += 1
            r("t[%d] = '%s' matches s[%d]" % (j, ch, i - 1), "Matched %d of %d letters of s" % (i, len(s)), ptr={"s": {"i": i}, "t": {"j": j}},
              ok={"s": list(range(i)), "t": got[:]})
        else:
            r("t[%d] = '%s' is not s[%d]: skip" % (j, ch, i) if i < len(s) else "s is complete: skip '%s'" % ch,
              "Only t moves", ptr={"s": {"i": i}, "t": {"j": j}}, ok={"s": list(range(i)), "t": got[:]}, bad={"t": [j]})
    ans = i == len(s)
    r("All of s matched in order" if ans else "s not fully matched", "%d / %d letters → %s" % (i, len(s), str(ans).lower()),
      ok={"s": list(range(i)), "t": got})
    return r, ans


@T("lc167", [[1, 3, 4, 5, 7, 10, 11], 9])
def _(a, target):
    r = Rec("array", rows=[["numbers", a]])
    i, j = 0, len(a) - 1
    r("Sorted: start with the smallest and the largest", "Too big → move R left; too small → move L right", ptr={"numbers": {"L": i, "R": j}})
    while i < j:
        s = a[i] + a[j]
        if s == target:
            r("%d + %d = %d: found" % (a[i], a[j], s), "Answer (1-based): [%d, %d]" % (i + 1, j + 1), ptr={"numbers": {"L": i, "R": j}}, ok={"numbers": [i, j]})
            return r, [i + 1, j + 1]
        if s > target:
            r("%d + %d = %d > %d" % (a[i], a[j], s, target), "Too big: the largest value cannot pair with anything; R moves left",
              ptr={"numbers": {"L": i, "R": j}}, bad={"numbers": [j]})
            j -= 1
        else:
            r("%d + %d = %d < %d" % (a[i], a[j], s, target), "Too small: the smallest value is useless; L moves right",
              ptr={"numbers": {"L": i, "R": j}}, bad={"numbers": [i]})
            i += 1
    return r, []


@T("lc11", [[1, 8, 6, 2, 5, 4, 8, 3, 7]])
def _(h):
    r = Rec("array", rows=[["height", h]])
    i, j, best, bp = 0, len(h) - 1, 0, None
    r("Widest container first, then move the shorter wall", "Area = min(left, right) × width", ptr={"height": {"L": i, "R": j}})
    while i < j:
        area = min(h[i], h[j]) * (j - i)
        if area > best:
            best, bp = area, [i, j]
        side = "L" if h[i] < h[j] else "R"
        r("Walls %d and %d: area %d" % (h[i], h[j], area), "min(%d, %d) × %d · best %d · move %s (shorter)" % (h[i], h[j], j - i, best, side),
          ptr={"height": {"L": i, "R": j}}, win={"height": [i, j]}, ok={"height": bp})
        if h[i] < h[j]:
            i += 1
        else:
            j -= 1
    r("Most water: %d" % best, "Walls at %d and %d" % tuple(bp), ok={"height": bp}, win={"height": bp})
    return r, best


@T("lc15", [[-1, 0, 1, 2, -1, -4]])
def _(nums):
    a = sorted(nums)
    r = Rec("array", rows=[["sorted", a]])
    out = []
    r("Sort, fix one value, two-pointer the rest", "Sorted: " + L(a))
    for i in range(len(a) - 2):
        if i and a[i] == a[i - 1]:
            r("Skip a repeated %d" % a[i], "Same first value would repeat triplets", ptr={"sorted": {"i": i}}, bad={"sorted": [i]})
            continue
        lo, hi = i + 1, len(a) - 1
        while lo < hi:
            s = a[i] + a[lo] + a[hi]
            if s == 0:
                out.append([a[i], a[lo], a[hi]])
                r("%d + %d + %d = 0: triplet" % (a[i], a[lo], a[hi]), "Found %d so far; skip repeats on both sides" % len(out),
                  ptr={"sorted": {"i": i, "L": lo, "R": hi}}, ok={"sorted": [i, lo, hi]})
                lo += 1; hi -= 1
                while lo < hi and a[lo] == a[lo - 1]:
                    lo += 1
            elif s < 0:
                r("Sum %d < 0: L moves right" % s, "%d + %d + %d is too small" % (a[i], a[lo], a[hi]), ptr={"sorted": {"i": i, "L": lo, "R": hi}}, hl={"sorted": [i, lo, hi]})
                lo += 1
            else:
                r("Sum %d > 0: R moves left" % s, "%d + %d + %d is too big" % (a[i], a[lo], a[hi]), ptr={"sorted": {"i": i, "L": lo, "R": hi}}, hl={"sorted": [i, lo, hi]})
                hi -= 1
    r("%d triplets" % len(out), " ".join(L(t) for t in out))
    return r, out


@T("lc209", [7, [2, 3, 1, 2, 4, 3]])
def _(target, nums):
    r = Rec("array", rows=[["nums", nums]])
    lo, s, best, bw = 0, 0, float("inf"), None
    r("Grow the window right; shrink it while sum ≥ %d" % target, "Keep the shortest window that reaches the target")
    for hi, x in enumerate(nums):
        s += x
        r("Add %d: sum %d" % (x, s), "Window [%d, %d]" % (lo, hi), win={"nums": [lo, hi]}, ptr={"nums": {"lo": lo, "hi": hi}})
        while s >= target:
            if hi - lo + 1 < best:
                best, bw = hi - lo + 1, [lo, hi]
            r("Sum %d ≥ %d: length %d" % (s, target, hi - lo + 1), "Best %d · drop %d from the left" % (best, nums[lo]),
              win={"nums": [lo, hi]}, ptr={"nums": {"lo": lo, "hi": hi}}, ok={"nums": list(range(bw[0], bw[1] + 1))})
            s -= nums[lo]; lo += 1
    ans = 0 if best == float("inf") else best
    r("Shortest length: %d" % ans, "Window %s" % L(nums[bw[0]:bw[1] + 1]) if bw else "No window reaches the target",
      ok={"nums": list(range(bw[0], bw[1] + 1))} if bw else None)
    return r, ans


@T("lc3", ["abcabcbb"])
def _(s):
    r = Rec("array", rows=[["s", list(s)]])
    last, lo, best, bw = {}, 0, 0, [0, 0]
    r("Window with no repeated letter", "Remember each letter's last index; jump lo past a repeat")
    for hi, ch in enumerate(s):
        if ch in last and last[ch] >= lo:
            old = lo; lo = last[ch] + 1
            r("'%s' repeats (index %d): lo %d → %d" % (ch, last[ch], old, lo), "The window must start after the earlier '%s'" % ch,
              win={"s": [lo, hi]}, ptr={"s": {"lo": lo, "hi": hi}}, bad={"s": [last[ch]]})
        last[ch] = hi
        if hi - lo + 1 > best:
            best, bw = hi - lo + 1, [lo, hi]
        r("Add '%s': window '%s'" % (ch, s[lo:hi + 1]), "Length %d · best %d" % (hi - lo + 1, best),
          win={"s": [lo, hi]}, ptr={"s": {"lo": lo, "hi": hi}}, ok={"s": [hi]})
    r("Longest: %d ('%s')" % (best, s[bw[0]:bw[1] + 1]), "Each letter entered and left the window once", ok={"s": list(range(bw[0], bw[1] + 1))})
    return r, best


@T("lc30", ["barfoothefoobarman", ["foo", "bar"]])
def _(s, words):
    w, k = len(words[0]), len(words)
    need = {}
    for x in words:
        need[x] = need.get(x, 0) + 1
    out = []
    chunks = [s[i:i + w] for i in range(0, len(s) - w + 1, w)]
    r = Rec("array", rows=[["chunks", chunks]])
    r("Cut s into %d-letter chunks; slide a window of %d" % (w, k), "need: " + ", ".join("%s×%d" % kv for kv in need.items()))
    for off in range(w):
        cs = [s[i:i + w] for i in range(off, len(s) - w + 1, w)]
        RA = [["chunks", cs]]
        if off:
            r("Offset %d: cut again, starting at letter %d" % (off, off), "Chunks: " + " ".join(cs), rows_after=RA)
        lo, have = 0, {}
        for hi, c in enumerate(cs):
            if c not in need:
                r("'%s' is not a word: reset" % c, "Window restarts after chunk %d" % hi, rows_after=RA, win={"chunks": [hi, hi]}, bad={"chunks": [hi]})
                lo, have = hi + 1, {}
                continue
            have[c] = have.get(c, 0) + 1
            while have[c] > need[c]:
                have[cs[lo]] -= 1; lo += 1
            r("Take '%s': window chunks %d–%d" % (c, lo, hi), "counts: " + ", ".join("%s×%d" % kv for kv in have.items()),
              rows_after=RA, win={"chunks": [lo, hi]}, hl={"chunks": [hi]})
            if hi - lo + 1 == k:
                idx = off + lo * w
                out.append(idx)
                r("All %d words used: match at %d" % (k, idx), "'%s' starts at index %d" % ("".join(cs[lo:hi + 1]), idx),
                  rows_after=RA, win={"chunks": [lo, hi]}, ok={"chunks": list(range(lo, hi + 1))})
                have[cs[lo]] -= 1; lo += 1
    out.sort()
    r("Start indices: " + L(out), "Each offset 0..%d was scanned once" % (w - 1), rows_after=[["chunks", chunks]],
      ok={"chunks": [i // w for i in out]})
    return r, out


@T("lc76", ["ADOBECODEBANC", "ABC"])
def _(s, t):
    r = Rec("array", rows=[["s", list(s)]])
    need = {}
    for c in t:
        need[c] = need.get(c, 0) + 1
    missing, lo, best = len(t), 0, None
    r("Expand until every letter of '%s' is inside" % t, "Then shrink from the left while it stays valid")
    for hi, c in enumerate(s):
        if need.get(c, 0) > 0:
            missing -= 1
        need[c] = need.get(c, 0) - 1
        r("Add '%s': %d letters still missing" % (c, missing), "Window '%s'" % s[lo:hi + 1], win={"s": [lo, hi]},
          hl={"s": [hi]} if c in t else None, ok={"s": list(range(best[0], best[1] + 1))} if best else None)
        if missing == 0:
            while need[s[lo]] < 0:
                need[s[lo]] += 1; lo += 1
            if best is None or hi - lo < best[1] - best[0]:
                best = [lo, hi]
            r("Valid: shrink to '%s'" % s[lo:hi + 1], "Shortest so far '%s'; drop '%s' to look further" % (s[best[0]:best[1] + 1], s[lo]),
              win={"s": [lo, hi]}, ok={"s": list(range(best[0], best[1] + 1))})
            need[s[lo]] += 1; missing += 1; lo += 1
    ans = s[best[0]:best[1] + 1] if best else ""
    r("Minimum window: '%s'" % ans, "Indices %d–%d" % tuple(best), ok={"s": list(range(best[0], best[1] + 1))})
    return r, ans


@T("lc36", [[["5", "3", ".", ".", "7", ".", ".", ".", "."], ["6", ".", ".", "1", "9", "5", ".", ".", "."],
             [".", "9", "8", ".", ".", ".", ".", "6", "."], ["8", ".", ".", ".", "6", ".", ".", ".", "3"],
             ["4", ".", ".", "8", ".", "3", ".", ".", "1"], ["7", ".", ".", ".", "2", ".", ".", ".", "6"],
             [".", "6", ".", ".", ".", ".", "2", "8", "."], [".", ".", ".", "4", "1", "9", ".", ".", "5"],
             [".", ".", ".", ".", "8", ".", ".", "7", "9"]]])
def _(b):
    r = Rec("grid", grid=[[c if c != "." else "" for c in rw] for rw in b])
    rows, cols, boxes = [set() for _ in range(9)], [set() for _ in range(9)], [set() for _ in range(9)]
    r("Scan once; each digit joins its row, column and box", "A digit already in any of the three sets means invalid")
    done = []
    for i in range(9):
        cells = []
        for j in range(9):
            c = b[i][j]
            if c == ".":
                continue
            k = (i // 3) * 3 + j // 3
            if c in rows[i] or c in cols[j] or c in boxes[k]:
                r("%s at (%d, %d) repeats" % (c, i, j), "Invalid board", ok=done, bad=[[i, j]])
                return r, False
            rows[i].add(c); cols[j].add(c); boxes[k].add(c); cells.append([i, j])
        done += cells
        r("Row %d: %s — no repeats" % (i, " ".join(b[i][j] for j in range(9) if b[i][j] != ".")),
          "Each digit was also new in its column and 3×3 box", ok=done[:], hl=cells)
    r("Valid: no digit repeats", "%d filled cells, each checked in O(1)" % len(done), ok=done)
    return r, True


@T("lc54", [[[1, 2, 3, 4], [5, 6, 7, 8], [9, 10, 11, 12]]])
def _(m):
    r = Rec("grid", grid=m)
    top, bot, lft, rgt = 0, len(m) - 1, 0, len(m[0]) - 1
    out, path = [], []
    r("Walk the outer ring, then shrink the bounds", "top %d, bottom %d, left %d, right %d" % (top, bot, lft, rgt))

    def take(i, j, why):
        out.append(m[i][j]); path.append([i, j])
        r("Take %d" % m[i][j], why + " · output " + L(out), path=path[:], hl=[[i, j]])
    while top <= bot and lft <= rgt:
        for j in range(lft, rgt + 1):
            take(top, j, "Along the top row %d, left to right" % top)
        top += 1
        for i in range(top, bot + 1):
            take(i, rgt, "Down the right column %d" % rgt)
        rgt -= 1
        if top <= bot:
            for j in range(rgt, lft - 1, -1):
                take(bot, j, "Along the bottom row %d, right to left" % bot)
            bot -= 1
        if lft <= rgt:
            for i in range(bot, top - 1, -1):
                take(i, lft, "Up the left column %d" % lft)
            lft += 1
    r("Spiral order complete", L(out), path=path, ok=path)
    return r, out


@T("lc48", [[[1, 2, 3], [4, 5, 6], [7, 8, 9]]])
def _(m):
    n = len(m)
    r = Rec("grid", grid=[rw[:] for rw in m])
    full = lambda: [[i, j, m[i][j]] for i in range(n) for j in range(n)]
    r("Rotate 90° clockwise = transpose, then mirror", "Both steps are in place, O(1) extra space")
    for i in range(n):
        for j in range(i + 1, n):
            m[i][j], m[j][i] = m[j][i], m[i][j]
            r("Transpose: swap (%d,%d) and (%d,%d)" % (i, j, j, i), "Values %d and %d trade places across the diagonal" % (m[i][j], m[j][i]),
              set=full(), hl=[[i, j], [j, i]])
    r("Transposed: rows became columns", "Now reverse each row", set=full())
    for i in range(n):
        m[i].reverse()
        r("Reverse row %d → %s" % (i, L(m[i])), "Mirror left ↔ right", set=full(), ok=[[i, j] for j in range(n)])
    r("Rotated", " / ".join(L(rw) for rw in m), set=full(), ok=[[i, j] for i in range(n) for j in range(n)])
    return r, m


@T("lc73", [[[0, 1, 2, 0], [3, 4, 5, 2], [1, 3, 1, 5]]])
def _(m):
    R, C = len(m), len(m[0])
    r = Rec("grid", grid=[rw[:] for rw in m])
    full = lambda: [[i, j, m[i][j]] for i in range(R) for j in range(C)]
    zr, zc = set(), set()
    r("First find every zero", "Then clear their rows and columns (marking first avoids chain reactions)")
    for i in range(R):
        for j in range(C):
            if m[i][j] == 0:
                zr.add(i); zc.add(j)
                r("Zero at (%d, %d)" % (i, j), "Mark row %d and column %d" % (i, j), bad=[[i, j]])
    for i in sorted(zr):
        for j in range(C):
            m[i][j] = 0
        r("Clear row %d" % i, "Every cell in row %d becomes 0" % i, set=full(), bad=[[i, j] for j in range(C)])
    for j in sorted(zc):
        for i in range(R):
            m[i][j] = 0
        r("Clear column %d" % j, "Every cell in column %d becomes 0" % j, set=full(), bad=[[i, j] for i in range(R)])
    r("Done", " / ".join(L(rw) for rw in m), set=full(), bad=[[i, j] for i in range(R) for j in range(C) if m[i][j] == 0])
    return r, m


@T("lc289", [[[0, 1, 0], [0, 0, 1], [1, 1, 1], [0, 0, 0]]])
def _(b):
    R, C = len(b), len(b[0])
    r = Rec("grid", grid=[rw[:] for rw in b])
    nxt = [[None] * C for _ in range(R)]
    r("Count live neighbours of every cell (old board)", "Live with 2–3 lives on; dead with exactly 3 is born")
    for i in range(R):
        for j in range(C):
            n = sum(b[x][y] for x in range(i - 1, i + 2) for y in range(j - 1, j + 2)
                    if (x, y) != (i, j) and 0 <= x < R and 0 <= y < C)
            alive = b[i][j] == 1
            nxt[i][j] = 1 if (alive and n in (2, 3)) or (not alive and n == 3) else 0
            fate = ("lives" if nxt[i][j] else "dies") if alive else ("is born" if nxt[i][j] else "stays dead")
            r("(%d,%d): %d live neighbours → %s" % (i, j, n, fate), "Current %d, next %d" % (b[i][j], nxt[i][j]),
              hl=[[x, y] for x in range(i - 1, i + 2) for y in range(j - 1, j + 2) if 0 <= x < R and 0 <= y < C and (x, y) != (i, j)],
              ok=[[i, j]] if nxt[i][j] else None, bad=[[i, j]] if not nxt[i][j] else None)
    for i in range(R):
        for j in range(C):
            b[i][j] = nxt[i][j]
    r("Write the next generation at once", " / ".join(L(rw) for rw in b), set=[[i, j, b[i][j]] for i in range(R) for j in range(C)],
      ok=[[i, j] for i in range(R) for j in range(C) if b[i][j]])
    return r, b
