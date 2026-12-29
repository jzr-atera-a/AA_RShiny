# Practice bank 11.0 — string algorithms, greedy, bits, Big-O, tries & union-find, linked lists,
# range queries, graphs (topological order, Bellman–Ford) and a rate-limiting design problem.
# Every problem has a reference, an independent brute force and a random small-input generator.

MG = ["Meta", "Google"]
G = ["Google"]

PROBLEMS = [

# ── Strings ────────────────────────────────────────────────────────────────
dict(
    id="lc28", num=28, title="Find the Index of the First Occurrence in a String",
    slug="find-the-index-of-the-first-occurrence-in-a-string", difficulty="Easy", topic="strings",
    pattern="KMP failure function", companies=MG,
    kind="function", cls="Solution", method="strStr",
    params=[{"name": "haystack", "type": "str"}, {"name": "needle", "type": "str"}], returns="int",
    statement="""Return the index of the first occurrence of `needle` in `haystack`, or `-1` if `needle` is not part of `haystack`.

Aim for **O(n + m)** time without using `find`, `index` or `in`.""",
    constraints=["1 ≤ haystack.length, needle.length ≤ 10⁴", "Lowercase English letters only."],
    examples=[
        dict(args=["sadbutsad", "sad"], expected=0, explanation="'sad' occurs at 0 and 6; the first is 0."),
        dict(args=["leetcode", "leeto"], expected=-1),
    ],
    hidden=[dict(args=["a", "a"]), dict(args=["aaaaab", "aab"]), dict(args=["abc", "abcd"]), dict(args=["mississippi", "issip"])],
    starter='''class Solution:
    def strStr(self, haystack: str, needle: str) -> int:
        pass
''',
    reference='''class Solution:
    def strStr(self, haystack, needle):
        m = len(needle)
        lps, k = [0] * m, 0
        for i in range(1, m):
            while k and needle[i] != needle[k]:
                k = lps[k - 1]
            if needle[i] == needle[k]:
                k += 1
            lps[i] = k
        j = 0
        for i, c in enumerate(haystack):
            while j and c != needle[j]:
                j = lps[j - 1]
            if c == needle[j]:
                j += 1
            if j == m:
                return i - m + 1
        return -1
''',
    brute='''class Solution:
    def strStr(self, haystack, needle):
        for i in range(len(haystack) - len(needle) + 1):
            if haystack[i:i + len(needle)] == needle:
                return i
        return -1
''',
    small_gen='''def gen(rng):
    a = "ab"[:rng.randint(1, 2)]
    return ["".join(rng.choice(a) for _ in range(rng.randint(1, 14))), "".join(rng.choice(a) for _ in range(rng.randint(1, 4)))]
''',
    gens=[dict(name="Worst case for the naive scan (aaaa…a, aaa…ab)", code='''def gen(rng):
    return ["a" * 10000, "a" * 4999 + "b"]
''')],
    hints=["The naive scan is O(n·m): try haystack = 'aaaa…a', needle = 'aaa…ab'.",
           "Precompute lps[i]: the longest proper prefix of needle[:i+1] that is also its suffix.",
           "On a mismatch, set j = lps[j − 1] and keep i where it is."],
    approach="""**KMP.** Build the failure table `lps` of the needle in O(m). Scan the haystack once with `j` = number of needle characters matched. On a mismatch fall back with `j = lps[j − 1]`; on a match advance `j`; when `j == m` the match started at `i − m + 1`.

`j` can rise at most n times, so it falls at most n times: O(n + m) overall.""",
    complexity="O(n + m) time · O(m) space",
    followups=["Return all occurrences, including overlapping ones.", "Use the Z-algorithm on needle + '$' + haystack instead.",
               "Solve it with a rolling hash (Rabin–Karp)."],
),

dict(
    id="lc459", num=459, title="Repeated Substring Pattern", slug="repeated-substring-pattern", difficulty="Easy", topic="strings",
    pattern="Failure function period", companies=G,
    kind="function", cls="Solution", method="repeatedSubstringPattern",
    params=[{"name": "s", "type": "str"}], returns="bool",
    statement="""Return `true` if `s` can be built by taking a substring of it and appending copies of that substring **two or more** times.""",
    constraints=["1 ≤ s.length ≤ 10⁴", "Lowercase English letters only."],
    examples=[
        dict(args=["abab"], expected=True, explanation="'ab' twice."),
        dict(args=["aba"], expected=False),
        dict(args=["abcabcabcabc"], expected=True, explanation="'abc' four times (or 'abcabc' twice)."),
    ],
    hidden=[dict(args=["a"]), dict(args=["aa"]), dict(args=["abac"]), dict(args=["ababab"]), dict(args=["aabaaba"])],
    starter='''class Solution:
    def repeatedSubstringPattern(self, s: str) -> bool:
        pass
''',
    reference='''class Solution:
    def repeatedSubstringPattern(self, s):
        n = len(s)
        lps, k = [0] * n, 0
        for i in range(1, n):
            while k and s[i] != s[k]:
                k = lps[k - 1]
            if s[i] == s[k]:
                k += 1
            lps[i] = k
        period = n - lps[-1]
        return lps[-1] > 0 and n % period == 0
''',
    brute='''class Solution:
    def repeatedSubstringPattern(self, s):
        n = len(s)
        return any(n % L == 0 and s[:L] * (n // L) == s for L in range(1, n // 2 + 1))
''',
    small_gen='''def gen(rng):
    if rng.random() < 0.5:
        u = "".join(rng.choice("ab") for _ in range(rng.randint(1, 4)))
        return [u * rng.randint(1, 4)]
    return ["".join(rng.choice("ab") for _ in range(rng.randint(1, 10)))]
''',
    hints=["Brute force: try every length L that divides n.",
           "The failure table's last value lps[n − 1] is the longest border of s.",
           "s is periodic with period p = n − lps[n − 1]; it is made of repeats exactly when p divides n and p < n."],
    approach="""Compute the KMP failure table. The shortest period of `s` is `p = n − lps[n − 1]`. If `lps[n − 1] > 0` and `n % p == 0`, the string is `n / p ≥ 2` copies of `s[:p]`.

(The one-liner `s in (s + s)[1:-1]` also works; explain why if you use it.)""",
    complexity="O(n) time · O(n) space",
    followups=["Return the shortest repeating unit.", "Why does `s in (s + s)[1:-1]` work?", "Longest Happy Prefix (#1392) asks for lps[n − 1] itself."],
),

dict(
    id="lc5", num=5, title="Longest Palindromic Substring", slug="longest-palindromic-substring", difficulty="Medium", topic="strings",
    pattern="Expand around centre / Manacher", companies=MG,
    kind="function", cls="Solution", method="longestPalindrome",
    params=[{"name": "s", "type": "str"}], returns="str", compare="custom",
    statement="""Return the **longest palindromic substring** of `s`. If several have the same maximum length, any one of them is accepted.""",
    constraints=["1 ≤ s.length ≤ 1000", "Digits and English letters."],
    examples=[
        dict(args=["babad"], expected="bab", explanation="'aba' is also accepted."),
        dict(args=["cbbd"], expected="bb"),
    ],
    hidden=[dict(args=["a"]), dict(args=["ac"]), dict(args=["forgeeksskeegfor"]), dict(args=["aaaa"]), dict(args=["abacdfgdcaba"])],
    starter='''class Solution:
    def longestPalindrome(self, s: str) -> str:
        pass
''',
    reference='''class Solution:
    def longestPalindrome(self, s):
        t = "#" + "#".join(s) + "#"
        n = len(t); p = [0] * n
        c = r = 0
        for i in range(n):
            if i < r:
                p[i] = min(r - i, p[2 * c - i])
            while i - p[i] - 1 >= 0 and i + p[i] + 1 < n and t[i - p[i] - 1] == t[i + p[i] + 1]:
                p[i] += 1
            if i + p[i] > r:
                c, r = i, i + p[i]
        k = max(range(n), key=p.__getitem__)
        return s[(k - p[k]) // 2:(k + p[k]) // 2]

def check(args, got, expected):
    s = args[0]
    return isinstance(got, str) and len(got) == len(expected) and got == got[::-1] and got in s
''',
    brute='''class Solution:
    def longestPalindrome(self, s):
        best = s[0]
        for i in range(len(s)):
            for j in range(i + 1, len(s) + 1):
                w = s[i:j]
                if len(w) > len(best) and w == w[::-1]:
                    best = w
        return best
''',
    small_gen='''def gen(rng):
    return ["".join(rng.choice("abc"[:rng.randint(1, 3)]) for _ in range(rng.randint(1, 12)))]
''',
    gens=[dict(name="n = 1000, two letters", code='''def gen(rng):
    return ["".join(rng.choice("ab") for _ in range(1000))]
''')],
    hints=["Every palindrome has a centre: a character (odd length) or a gap between two characters (even length).",
           "Expand outwards from each of the 2n − 1 centres: O(n²), fine for n = 1000.",
           "For O(n), Manacher reuses the radius of the mirror centre inside the right-most palindrome found so far."],
    approach="""**Expand around centre** (O(n²)) is the expected interview answer: for each of the 2n − 1 centres, grow while the ends match and keep the longest.

**Manacher** (O(n)) inserts `#` between characters so every palindrome has odd length, then for each centre starts from `min(r − i, p[mirror])` before expanding. The right edge `r` only moves forward, so the total work is linear.""",
    complexity="O(n) time with Manacher (O(n²) expand-around-centre) · O(n) space",
    followups=["Count all palindromic substrings (#647).", "Shortest palindrome by adding characters in front (#214).", "Longest palindromic subsequence (#516) — a DP, not this."],
),

dict(
    id="lc187", num=187, title="Repeated DNA Sequences", slug="repeated-dna-sequences", difficulty="Medium", topic="strings",
    pattern="Rolling hash over fixed windows", companies=G,
    kind="function", cls="Solution", method="findRepeatedDnaSequences",
    params=[{"name": "s", "type": "str"}], returns="str[]", compare="unordered",
    statement="""A DNA sequence is a string of the letters `A`, `C`, `G` and `T`. Return every **10-letter-long** substring that occurs **more than once** in `s`, in any order.""",
    constraints=["1 ≤ s.length ≤ 10⁵", "s[i] is one of A, C, G, T."],
    examples=[
        dict(args=["AAAAACCCCCAAAAACCCCCCAAAAAGGGTTT"], expected=["AAAAACCCCC", "CCCCCAAAAA"]),
        dict(args=["AAAAAAAAAAAAA"], expected=["AAAAAAAAAA"]),
    ],
    hidden=[dict(args=["A"]), dict(args=["ACGTACGTAC"]), dict(args=["ACGTACGTACGTACGTACGT"])],
    starter='''class Solution:
    def findRepeatedDnaSequences(self, s: str) -> List[str]:
        pass
''',
    reference='''class Solution:
    def findRepeatedDnaSequences(self, s):
        code = {"A": 0, "C": 1, "G": 2, "T": 3}
        L, mask = 10, (1 << 20) - 1
        if len(s) <= L:
            return []
        h = 0
        seen, out = set(), set()
        for i, ch in enumerate(s):
            h = ((h << 2) | code[ch]) & mask        # 2 bits per letter: an exact rolling hash
            if i >= L - 1:
                if h in seen:
                    out.add(s[i - L + 1:i + 1])
                seen.add(h)
        return list(out)
''',
    brute='''class Solution:
    def findRepeatedDnaSequences(self, s):
        cnt = {}
        for i in range(len(s) - 9):
            w = s[i:i + 10]
            cnt[w] = cnt.get(w, 0) + 1
        return [w for w, c in cnt.items() if c > 1]
''',
    small_gen='''def gen(rng):
    return ["".join(rng.choice("AC" if rng.random() < 0.5 else "ACGT") for _ in range(rng.randint(1, 40)))]
''',
    gens=[dict(name="n = 100,000", code='''def gen(rng):
    return ["".join(rng.choice("ACGT") for _ in range(100000))]
''')],
    hints=["A hash set of all 10-letter windows works: O(10·n).",
           "Four letters fit in 2 bits, so a window fits in 20 bits.",
           "Slide the window by shifting left 2 bits, adding the new letter and masking to 20 bits — a rolling hash with no collisions."],
    approach="""Encode A, C, G, T as 0–3. A 10-letter window is a 20-bit integer. Slide it in O(1): `h = ((h << 2) | code) & (2²⁰ − 1)`. Keep a set of hashes seen; a hash seen before means the window repeats. Because the encoding is exact, there are no collisions to check.""",
    complexity="O(n) time · O(n) space",
    followups=["Windows of length k given at run time.", "Use a polynomial hash with a modulus — now you must handle collisions.", "Longest Duplicate Substring (#1044)."],
),

dict(
    id="lc214", num=214, title="Shortest Palindrome", slug="shortest-palindrome", difficulty="Hard", topic="strings",
    pattern="Failure function of s + '#' + reverse(s)", companies=G,
    kind="function", cls="Solution", method="shortestPalindrome",
    params=[{"name": "s", "type": "str"}], returns="str",
    statement="""You may add characters **in front of** `s`. Return the shortest palindrome you can make this way.""",
    constraints=["0 ≤ s.length ≤ 5 · 10⁴", "Lowercase English letters only."],
    examples=[
        dict(args=["aacecaaa"], expected="aaacecaaa"),
        dict(args=["abcd"], expected="dcbabcd"),
    ],
    hidden=[dict(args=[""]), dict(args=["a"]), dict(args=["aba"]), dict(args=["ab"]), dict(args=["aabba"])],
    starter='''class Solution:
    def shortestPalindrome(self, s: str) -> str:
        pass
''',
    reference='''class Solution:
    def shortestPalindrome(self, s):
        t = s + "#" + s[::-1]
        lps, k = [0] * len(t), 0
        for i in range(1, len(t)):
            while k and t[i] != t[k]:
                k = lps[k - 1]
            if t[i] == t[k]:
                k += 1
            lps[i] = k
        keep = lps[-1] if t else 0          # longest palindromic prefix of s
        return s[keep:][::-1] + s
''',
    brute='''class Solution:
    def shortestPalindrome(self, s):
        for k in range(len(s), -1, -1):
            if s[:k] == s[:k][::-1]:
                return s[k:][::-1] + s
        return s
''',
    small_gen='''def gen(rng):
    return ["".join(rng.choice("ab") for _ in range(rng.randint(0, 12)))]
''',
    gens=[dict(name="n = 50,000, almost all a", code='''def gen(rng):
    return ["a" * 25000 + "b" + "a" * 24999]
''')],
    hints=["The answer keeps the longest palindromic prefix of s and mirrors the rest in front.",
           "Checking every prefix is O(n²).",
           "In t = s + '#' + reverse(s), the last failure value is the longest prefix of s that equals a suffix of reverse(s) — a palindromic prefix."],
    approach="""Let `k` be the length of the longest palindromic prefix of `s`; the answer is `reverse(s[k:]) + s`.

Build `t = s + '#' + reverse(s)` and its KMP failure table. The last value is the longest prefix of `s` that is also a suffix of `reverse(s)` — exactly the longest palindromic prefix. The `#` stops a border from crossing the middle.""",
    complexity="O(n) time · O(n) space",
    followups=["Add characters at the end instead.", "Solve it with a rolling hash of s and reverse(s).", "Longest Happy Prefix (#1392)."],
),

# ── Greedy ─────────────────────────────────────────────────────────────────
dict(
    id="lc455", num=455, title="Assign Cookies", slug="assign-cookies", difficulty="Easy", topic="greedy",
    pattern="Sort both, match smallest that fits", companies=G,
    kind="function", cls="Solution", method="findContentChildren",
    params=[{"name": "g", "type": "int[]"}, {"name": "s", "type": "int[]"}], returns="int",
    statement="""Child `i` is content with a cookie of size at least `g[i]`. Cookie `j` has size `s[j]`. Each child gets at most one cookie. Return the **maximum number of content children**.""",
    constraints=["1 ≤ g.length ≤ 3 · 10⁴", "0 ≤ s.length ≤ 3 · 10⁴", "1 ≤ g[i], s[j] ≤ 2³¹ − 1"],
    examples=[
        dict(args=[[1, 2, 3], [1, 1]], expected=1),
        dict(args=[[1, 2], [1, 2, 3]], expected=2),
    ],
    hidden=[dict(args=[[5], []]), dict(args=[[2, 2], [1, 1]]), dict(args=[[1, 1, 1], [3]]), dict(args=[[10, 9, 8, 7], [5, 6, 7, 8]])],
    starter='''class Solution:
    def findContentChildren(self, g: List[int], s: List[int]) -> int:
        pass
''',
    reference='''class Solution:
    def findContentChildren(self, g, s):
        g, s = sorted(g), sorted(s)
        i = 0
        for size in s:
            if i < len(g) and size >= g[i]:
                i += 1
        return i
''',
    brute='''class Solution:
    def findContentChildren(self, g, s):
        from itertools import permutations
        best = 0
        for perm in permutations(range(len(s)), min(len(s), len(g))):
            best = max(best, sum(1 for c, j in enumerate(perm) if s[j] >= g[c]))
        if len(s) < len(g):
            from itertools import combinations
            for kids in combinations(range(len(g)), len(s)):
                for perm in permutations(range(len(s))):
                    best = max(best, sum(1 for c, j in zip(kids, perm) if s[j] >= g[c]))
        return best
''',
    small_gen='''def gen(rng):
    return [[rng.randint(1, 6) for _ in range(rng.randint(1, 4))], [rng.randint(1, 6) for _ in range(rng.randint(0, 4))]]
''',
    small_n=200,
    hints=["Give the smallest cookie that is big enough to the least greedy child.",
           "Sort both lists.", "Walk the cookies once with a pointer into the children."],
    approach="""Sort greed factors and cookie sizes. For each cookie in increasing size, if it satisfies the least greedy child still waiting, that child is content. Using a cookie on a less greedy child never hurts (exchange argument).""",
    complexity="O(n log n + m log m) time · O(1) extra space",
    followups=["Each child may take several cookies whose total reaches g[i].", "Cookies can be cut in two.", "Return which cookie each child gets."],
),

dict(
    id="lc55", num=55, title="Jump Game", slug="jump-game", difficulty="Medium", topic="greedy",
    pattern="Track farthest reach", companies=MG,
    kind="function", cls="Solution", method="canJump",
    params=[{"name": "nums", "type": "int[]"}], returns="bool",
    statement="""You start at index 0. `nums[i]` is the **maximum** jump length from index `i`. Return `true` if you can reach the last index.""",
    constraints=["1 ≤ nums.length ≤ 10⁴", "0 ≤ nums[i] ≤ 10⁵"],
    examples=[
        dict(args=[[2, 3, 1, 1, 4]], expected=True),
        dict(args=[[3, 2, 1, 0, 4]], expected=False, explanation="Every path lands on index 3, whose jump length is 0."),
    ],
    hidden=[dict(args=[[0]]), dict(args=[[0, 1]]), dict(args=[[1, 0, 1]]), dict(args=[[2, 0, 0]])],
    starter='''class Solution:
    def canJump(self, nums: List[int]) -> bool:
        pass
''',
    reference='''class Solution:
    def canJump(self, nums):
        reach = 0
        for i, x in enumerate(nums):
            if i > reach:
                return False
            reach = max(reach, i + x)
        return True
''',
    brute='''class Solution:
    def canJump(self, nums):
        n = len(nums)
        ok = [False] * n
        ok[0] = True
        for i in range(n):
            if ok[i]:
                for j in range(i + 1, min(n, i + nums[i] + 1)):
                    ok[j] = True
        return ok[-1]
''',
    small_gen='''def gen(rng):
    return [[rng.randint(0, 3) for _ in range(rng.randint(1, 10))]]
''',
    gens=[dict(name="n = 10,000", code='''def gen(rng):
    return [[rng.randint(0, 3) for _ in range(10000)]]
''')],
    hints=["Which indices can you reach? They always form a prefix 0..reach.",
           "Walk left to right, extending reach = max(reach, i + nums[i]).",
           "If i ever exceeds reach, you are stuck."],
    approach="""The reachable indices form a prefix. Keep the farthest index `reach`; at each `i ≤ reach` extend it with `i + nums[i]`. If you meet an `i > reach`, the end is unreachable.""",
    complexity="O(n) time · O(1) space",
    followups=["Minimum number of jumps (#45) — greedy BFS by levels.", "Jump Game III (#1306): jump i ± nums[i].", "Prove the greedy is correct."],
),

dict(
    id="lc435", num=435, title="Non-overlapping Intervals", slug="non-overlapping-intervals", difficulty="Medium", topic="greedy",
    pattern="Sort by end time", companies=MG,
    kind="function", cls="Solution", method="eraseOverlapIntervals",
    params=[{"name": "intervals", "type": "int[][]"}], returns="int",
    statement="""Return the **minimum number of intervals to remove** so that the rest do not overlap. Intervals that only touch, like `[1, 2]` and `[2, 3]`, do not overlap.""",
    constraints=["1 ≤ intervals.length ≤ 10⁵", "−5 · 10⁴ ≤ start < end ≤ 5 · 10⁴"],
    examples=[
        dict(args=[[[1, 2], [2, 3], [3, 4], [1, 3]]], expected=1),
        dict(args=[[[1, 2], [1, 2], [1, 2]]], expected=2),
        dict(args=[[[1, 2], [2, 3]]], expected=0),
    ],
    hidden=[dict(args=[[[0, 5]]]), dict(args=[[[1, 100], [11, 22], [1, 11], [2, 12]]]), dict(args=[[[-3, -1], [-2, 0], [0, 2]]])],
    starter='''class Solution:
    def eraseOverlapIntervals(self, intervals: List[List[int]]) -> int:
        pass
''',
    reference='''class Solution:
    def eraseOverlapIntervals(self, intervals):
        keep, end = 0, float("-inf")
        for s, e in sorted(intervals, key=lambda x: x[1]):
            if s >= end:
                keep += 1
                end = e
        return len(intervals) - keep
''',
    brute='''class Solution:
    def eraseOverlapIntervals(self, intervals):
        n = len(intervals); best = 0
        for mask in range(1 << n):
            chosen = sorted(intervals[i] for i in range(n) if mask >> i & 1)
            if all(chosen[k][1] <= chosen[k + 1][0] for k in range(len(chosen) - 1)):
                best = max(best, len(chosen))
        return n - best
''',
    small_gen='''def gen(rng):
    out = []
    for _ in range(rng.randint(1, 8)):
        a = rng.randint(0, 8); out.append([a, a + rng.randint(1, 4)])
    return [out]
''',
    gens=[dict(name="n = 100,000", code='''def gen(rng):
    out = []
    for _ in range(100000):
        a = rng.randint(-50000, 49990); out.append([a, a + rng.randint(1, 10)])
    return [out]
''')],
    hints=["Equivalent: keep the largest set of non-overlapping intervals.",
           "Which interval should you keep first? The one that finishes earliest.",
           "Sort by end; keep an interval if it starts at or after the last kept end."],
    approach="""This is interval scheduling. Sort by end time and greedily keep each interval that starts at or after the end of the last kept one. Finishing earliest leaves the most room for the rest (exchange argument). The answer is n minus the number kept.""",
    complexity="O(n log n) time · O(1) extra space",
    followups=["Minimum Number of Arrows to Burst Balloons (#452).", "Weighted intervals — needs DP + binary search.", "Meeting Rooms II (#253): minimum rooms."],
),

dict(
    id="lc134", num=134, title="Gas Station", slug="gas-station", difficulty="Medium", topic="greedy",
    pattern="Reset start when the tank goes negative", companies=G,
    kind="function", cls="Solution", method="canCompleteCircuit",
    params=[{"name": "gas", "type": "int[]"}, {"name": "cost", "type": "int[]"}], returns="int",
    statement="""Stations on a circular route have `gas[i]` fuel; driving from station `i` to `i + 1` costs `cost[i]`. With an empty tank, return the starting station from which you can drive the full circle once, or `-1`. If a solution exists it is unique.""",
    constraints=["1 ≤ n ≤ 10⁵", "0 ≤ gas[i], cost[i] ≤ 10⁴", "The answer, if any, is unique."],
    examples=[
        dict(args=[[1, 2, 3, 4, 5], [3, 4, 5, 1, 2]], expected=3),
        dict(args=[[2, 3, 4], [3, 4, 3]], expected=-1),
    ],
    hidden=[dict(args=[[5], [4]]), dict(args=[[1], [2]]), dict(args=[[3, 1, 1], [1, 2, 2]]), dict(args=[[5, 1, 2, 3, 4], [4, 4, 1, 5, 1]])],
    starter='''class Solution:
    def canCompleteCircuit(self, gas: List[int], cost: List[int]) -> int:
        pass
''',
    reference='''class Solution:
    def canCompleteCircuit(self, gas, cost):
        if sum(gas) < sum(cost):
            return -1
        start = tank = 0
        for i in range(len(gas)):
            tank += gas[i] - cost[i]
            if tank < 0:
                start, tank = i + 1, 0
        return start
''',
    brute='''class Solution:
    def canCompleteCircuit(self, gas, cost):
        n = len(gas)
        good = []
        for s in range(n):
            tank, ok = 0, True
            for k in range(n):
                i = (s + k) % n
                tank += gas[i] - cost[i]
                if tank < 0:
                    ok = False; break
            if ok:
                good.append(s)
        return good[0] if len(good) == 1 else -1
''',
    small_gen='''def gen(rng):
    while True:
        n = rng.randint(1, 6)
        gas = [rng.randint(0, 5) for _ in range(n)]; cost = [rng.randint(0, 5) for _ in range(n)]
        d = [g - c for g, c in zip(gas, cost)]
        starts = [s for s in range(n) if all(sum(d[(s + j) % n] for j in range(k + 1)) >= 0 for k in range(n))]
        if len(starts) <= 1:
            return [gas, cost]
''',
    hints=["If the total gas is less than the total cost, no start works.",
           "Drive from a candidate start; if the tank goes negative at station i, no station between the start and i can be the start either.",
           "So restart the candidate at i + 1: one pass."],
    approach="""If `sum(gas) < sum(cost)` return −1. Otherwise scan once with a running tank; whenever it goes negative at `i`, set the start to `i + 1` and empty the tank. Any station inside the failed stretch would arrive at `i` with even less fuel, so it cannot be the start. With a non-negative total, the last candidate completes the circle.""",
    complexity="O(n) time · O(1) space",
    followups=["Return all valid starts when uniqueness is not promised.", "Prove why the final candidate works.", "Minimum refuelling stops (#871) — a heap."],
),

# ── Bit manipulation ───────────────────────────────────────────────────────
dict(
    id="lc136", num=136, title="Single Number", slug="single-number", difficulty="Easy", topic="bits",
    pattern="XOR cancels pairs", companies=MG,
    kind="function", cls="Solution", method="singleNumber",
    params=[{"name": "nums", "type": "int[]"}], returns="int",
    statement="""Every element of `nums` appears **twice** except one. Return that one, in O(n) time and **O(1) extra space**.""",
    constraints=["1 ≤ nums.length ≤ 3 · 10⁴", "−3 · 10⁴ ≤ nums[i] ≤ 3 · 10⁴"],
    examples=[dict(args=[[2, 2, 1]], expected=1), dict(args=[[4, 1, 2, 1, 2]], expected=4), dict(args=[[1]], expected=1)],
    hidden=[dict(args=[[-1, -1, -2]]), dict(args=[[0, 5, 5]]), dict(args=[[7, 3, 9, 3, 7]])],
    starter='''class Solution:
    def singleNumber(self, nums: List[int]) -> int:
        pass
''',
    reference='''class Solution:
    def singleNumber(self, nums):
        x = 0
        for v in nums:
            x ^= v
        return x
''',
    brute='''class Solution:
    def singleNumber(self, nums):
        from collections import Counter
        return next(v for v, c in Counter(nums).items() if c == 1)
''',
    small_gen='''def gen(rng):
    vals = rng.sample(range(-20, 21), rng.randint(1, 6))
    a = vals[1:] * 2 + [vals[0]]
    rng.shuffle(a)
    return [a]
''',
    hints=["A hash set works but uses O(n) space.", "a ^ a = 0 and a ^ 0 = a.", "XOR is commutative, so the order of the elements does not matter."],
    approach="""XOR all the values. Each pair cancels to 0 and the unpaired value remains.""",
    complexity="O(n) time · O(1) space",
    followups=["Every other value appears three times (#137).", "Two values appear once (#260): split by a differing bit.", "Missing Number (#268)."],
),

dict(
    id="lc338", num=338, title="Counting Bits", slug="counting-bits", difficulty="Easy", topic="bits",
    pattern="bits[i] = bits[i >> 1] + (i & 1)", companies=G,
    kind="function", cls="Solution", method="countBits",
    params=[{"name": "n", "type": "int"}], returns="int[]",
    statement="""Return an array `ans` of length `n + 1` where `ans[i]` is the number of `1` bits in the binary form of `i`. Aim for O(n) without a built-in popcount.""",
    constraints=["0 ≤ n ≤ 10⁵"],
    examples=[dict(args=[2], expected=[0, 1, 1]), dict(args=[5], expected=[0, 1, 1, 2, 1, 2])],
    hidden=[dict(args=[0]), dict(args=[1]), dict(args=[16])],
    starter='''class Solution:
    def countBits(self, n: int) -> List[int]:
        pass
''',
    reference='''class Solution:
    def countBits(self, n):
        bits = [0] * (n + 1)
        for i in range(1, n + 1):
            bits[i] = bits[i >> 1] + (i & 1)
        return bits
''',
    brute='''class Solution:
    def countBits(self, n):
        return [bin(i).count("1") for i in range(n + 1)]
''',
    small_gen='''def gen(rng):
    return [rng.randint(0, 64)]
''',
    gens=[dict(name="n = 100,000", code='''def gen(rng):
    return [100000]
''')],
    hints=["Counting each number separately is O(n log n).", "i >> 1 drops the last bit and is smaller than i, so it is already solved.",
           "Add back the dropped bit: i & 1."],
    approach="""Dynamic programming over the bits: `bits[i] = bits[i >> 1] + (i & 1)`. Alternatively `bits[i] = bits[i & (i − 1)] + 1`, dropping the lowest set bit.""",
    complexity="O(n) time · O(n) space for the answer",
    followups=["Use i & (i − 1) instead.", "Number of 1 Bits (#191) for a single integer.", "Hamming Distance (#461)."],
),

dict(
    id="lc137", num=137, title="Single Number II", slug="single-number-ii", difficulty="Medium", topic="bits",
    pattern="Count each bit mod 3", companies=G,
    kind="function", cls="Solution", method="singleNumber",
    params=[{"name": "nums", "type": "int[]"}], returns="int",
    statement="""Every element appears **three times** except one, which appears once. Return it, in O(n) time and O(1) extra space. Values are 32-bit signed integers.""",
    constraints=["1 ≤ nums.length ≤ 3 · 10⁴", "−2³¹ ≤ nums[i] ≤ 2³¹ − 1"],
    examples=[dict(args=[[2, 2, 3, 2]], expected=3), dict(args=[[0, 1, 0, 1, 0, 1, 99]], expected=99)],
    hidden=[dict(args=[[-2, -2, 1, 1, 4, 1, 4, 4, -4, -2]]), dict(args=[[7]]), dict(args=[[-2147483648, 5, 5, 5]])],
    starter='''class Solution:
    def singleNumber(self, nums: List[int]) -> int:
        pass
''',
    reference='''class Solution:
    def singleNumber(self, nums):
        ans = 0
        for b in range(32):
            if sum((v >> b) & 1 for v in nums) % 3:
                ans |= 1 << b
        return ans - (1 << 32) if ans >= 1 << 31 else ans   # back to a signed 32-bit value
''',
    brute='''class Solution:
    def singleNumber(self, nums):
        from collections import Counter
        return next(v for v, c in Counter(nums).items() if c == 1)
''',
    small_gen='''def gen(rng):
    vals = rng.sample(range(-40, 41), rng.randint(1, 5))
    a = vals[1:] * 3 + [vals[0]]
    rng.shuffle(a)
    return [a]
''',
    hints=["XOR no longer works: three copies leave one copy.", "Look at one bit position: how many 1s does it have across all values?",
           "Bits of the triplicated values contribute multiples of 3; the remainder is the answer's bit. Mind the sign bit."],
    approach="""For each of the 32 bit positions, count how many values have that bit set. Counts from the triplicated values are multiples of 3, so `count % 3` is the bit of the single value. Rebuild it and convert from 32-bit two's complement to a Python int (subtract 2³² if bit 31 is set).

The constant-space state machine `ones, twos` does the same thing without the 32 passes.""",
    complexity="O(32 · n) time · O(1) space",
    followups=["The ones / twos state machine.", "Every value appears k times except one.", "Single Number III (#260)."],
),

# ── Big-O ──────────────────────────────────────────────────────────────────
dict(
    id="lc217", num=217, title="Contains Duplicate", slug="contains-duplicate", difficulty="Easy", topic="bigo",
    pattern="O(n²) → O(n log n) → O(n)", companies=MG,
    kind="function", cls="Solution", method="containsDuplicate",
    params=[{"name": "nums", "type": "int[]"}], returns="bool",
    statement="""Return `true` if any value appears **at least twice** in `nums`, otherwise `false`.

The hidden large test has n = 10⁵: an O(n²) pair check will time out. State all three complexities you know for this problem before submitting.""",
    constraints=["1 ≤ nums.length ≤ 10⁵", "−10⁹ ≤ nums[i] ≤ 10⁹"],
    examples=[dict(args=[[1, 2, 3, 1]], expected=True), dict(args=[[1, 2, 3, 4]], expected=False)],
    hidden=[dict(args=[[1]]), dict(args=[[1, 1]]), dict(args=[[-1, 0, 1, -1]])],
    starter='''class Solution:
    def containsDuplicate(self, nums: List[int]) -> bool:
        pass
''',
    reference='''class Solution:
    def containsDuplicate(self, nums):
        seen = set()
        for v in nums:
            if v in seen:
                return True
            seen.add(v)
        return False
''',
    brute='''class Solution:
    def containsDuplicate(self, nums):
        return any(nums[i] == nums[j] for i in range(len(nums)) for j in range(i + 1, len(nums)))
''',
    small_gen='''def gen(rng):
    return [[rng.randint(-5, 5) for _ in range(rng.randint(1, 8))]]
''',
    gens=[dict(name="n = 100,000, all distinct", code='''def gen(rng):
    return [rng.sample(range(-10**9, 10**9), 100000)]
''')],
    hints=["Comparing every pair is O(n²): 5 · 10⁹ comparisons at n = 10⁵.",
           "Sorting puts equal values next to each other: O(n log n), O(1) extra space.",
           "A hash set answers 'seen before?' in O(1) on average: O(n) time, O(n) space."],
    approach="""Three answers, three costs: pairs O(n²) time / O(1) space; sort then check neighbours O(n log n) / O(1) extra; hash set O(n) / O(n). In an interview, state the trade-off: the set is fastest, sorting saves memory but changes the input.""",
    complexity="O(n) time · O(n) space (hash set)",
    followups=["Contains Duplicate II (#219): within distance k.", "Contains Duplicate III (#220): values within t.", "What if memory is O(1) and the input is read-only?"],
),

dict(
    id="lc69", num=69, title="Sqrt(x)", slug="sqrtx", difficulty="Easy", topic="bigo",
    pattern="O(√x) → O(log x) binary search", companies=MG,
    kind="function", cls="Solution", method="mySqrt",
    params=[{"name": "x", "type": "int"}], returns="int",
    statement="""Return the square root of the non-negative integer `x` **rounded down**, without using `**`, `pow` or `sqrt`.""",
    constraints=["0 ≤ x ≤ 2³¹ − 1"],
    examples=[dict(args=[4], expected=2), dict(args=[8], expected=2, explanation="√8 ≈ 2.83, rounded down to 2.")],
    hidden=[dict(args=[0]), dict(args=[1]), dict(args=[2147395599]), dict(args=[2147483647])],
    starter='''class Solution:
    def mySqrt(self, x: int) -> int:
        pass
''',
    reference='''class Solution:
    def mySqrt(self, x):
        lo, hi = 0, x
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if mid * mid <= x:
                lo = mid
            else:
                hi = mid - 1
        return lo
''',
    brute='''class Solution:
    def mySqrt(self, x):
        r = 0
        while (r + 1) * (r + 1) <= x:
            r += 1
        return r
''',
    small_gen='''def gen(rng):
    return [rng.randint(0, 2000)]
''',
    hints=["Counting up r = 0, 1, 2, … is O(√x): about 46,000 steps for the largest x.",
           "The predicate r² ≤ x is true then false: a monotone yes/no — binary search on the answer.",
           "Round mid up to avoid an infinite loop when lo and hi are adjacent."],
    approach="""Binary search on the answer: find the largest `r` with `r² ≤ x` in `[0, x]`. Each step halves the range, so O(log x) ≈ 31 steps. Use `mid = (lo + hi + 1) // 2` because the update is `lo = mid`.""",
    complexity="O(log x) time · O(1) space",
    followups=["Newton's method converges even faster.", "Valid Perfect Square (#367).", "Return the root to 5 decimal places."],
),

# ── Tries & union-find ─────────────────────────────────────────────────────
dict(
    id="lc1971", num=1971, title="Find if Path Exists in Graph", slug="find-if-path-exists-in-graph", difficulty="Easy", topic="advanced",
    pattern="Union-Find", companies=G,
    kind="function", cls="Solution", method="validPath",
    params=[{"name": "n", "type": "int"}, {"name": "edges", "type": "int[][]"}, {"name": "source", "type": "int"}, {"name": "destination", "type": "int"}], returns="bool",
    statement="""An undirected graph has vertices `0 … n − 1` and the given `edges`. Return `true` if there is a path from `source` to `destination`.""",
    constraints=["1 ≤ n ≤ 2 · 10⁵", "0 ≤ edges.length ≤ 2 · 10⁵", "No self-loops or duplicate edges."],
    examples=[
        dict(args=[3, [[0, 1], [1, 2], [2, 0]], 0, 2], expected=True),
        dict(args=[6, [[0, 1], [0, 2], [3, 5], [5, 4], [4, 3]], 0, 5], expected=False),
    ],
    hidden=[dict(args=[1, [], 0, 0]), dict(args=[2, [], 0, 1]), dict(args=[4, [[0, 1], [2, 3]], 1, 0])],
    starter='''class Solution:
    def validPath(self, n: int, edges: List[List[int]], source: int, destination: int) -> bool:
        pass
''',
    reference='''class Solution:
    def validPath(self, n, edges, source, destination):
        parent = list(range(n))
        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]        # path halving
                x = parent[x]
            return x
        for a, b in edges:
            ra, rb = find(a), find(b)
            if ra != rb:
                parent[ra] = rb
        return find(source) == find(destination)
''',
    brute='''class Solution:
    def validPath(self, n, edges, source, destination):
        adj = [[] for _ in range(n)]
        for a, b in edges:
            adj[a].append(b); adj[b].append(a)
        seen, stack = {source}, [source]
        while stack:
            u = stack.pop()
            for v in adj[u]:
                if v not in seen:
                    seen.add(v); stack.append(v)
        return destination in seen
''',
    small_gen='''def gen(rng):
    n = rng.randint(1, 8)
    pairs = [(a, b) for a in range(n) for b in range(a + 1, n)]
    edges = [list(e) for e in rng.sample(pairs, rng.randint(0, min(len(pairs), 6)))]
    return [n, edges, rng.randrange(n), rng.randrange(n)]
''',
    gens=[dict(name="n = 200,000 path", code='''def gen(rng):
    n = 200000
    return [n, [[i, i + 1] for i in range(n - 1)], 0, n - 1]
''')],
    hints=["BFS or DFS from source works in O(n + m).", "Union-Find: union both ends of every edge, then compare the roots.",
           "Use path compression (or halving) so find stays almost O(1)."],
    approach="""Union-Find: start with every vertex as its own set; for each edge union the two sets. The path exists exactly when `source` and `destination` share a root. Path halving keeps trees flat, so each operation is near-constant (inverse Ackermann).""",
    complexity="O((n + m) · α(n)) time · O(n) space",
    followups=["Answer many source/destination queries.", "Edges arrive over time (online connectivity).", "Number of Provinces (#547)."],
),

dict(
    id="lc547", num=547, title="Number of Provinces", slug="number-of-provinces", difficulty="Medium", topic="advanced",
    pattern="Union-Find count of roots", companies=MG,
    kind="function", cls="Solution", method="findCircleNum",
    params=[{"name": "isConnected", "type": "int[][]"}], returns="int",
    statement="""`isConnected[i][j] = 1` if cities `i` and `j` are directly connected. A province is a group of cities connected directly or indirectly. Return the number of provinces.""",
    constraints=["1 ≤ n ≤ 200", "isConnected is symmetric with 1 on the diagonal."],
    examples=[dict(args=[[[1, 1, 0], [1, 1, 0], [0, 0, 1]]], expected=2), dict(args=[[[1, 0, 0], [0, 1, 0], [0, 0, 1]]], expected=3)],
    hidden=[dict(args=[[[1]]]), dict(args=[[[1, 0, 0, 1], [0, 1, 1, 0], [0, 1, 1, 1], [1, 0, 1, 1]]])],
    starter='''class Solution:
    def findCircleNum(self, isConnected: List[List[int]]) -> int:
        pass
''',
    reference='''class Solution:
    def findCircleNum(self, isConnected):
        n = len(isConnected)
        parent, rank = list(range(n)), [0] * n
        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x
        groups = n
        for i in range(n):
            for j in range(i + 1, n):
                if isConnected[i][j]:
                    a, b = find(i), find(j)
                    if a != b:
                        if rank[a] < rank[b]:
                            a, b = b, a
                        parent[b] = a
                        rank[a] += rank[a] == rank[b]
                        groups -= 1
        return groups
''',
    brute='''class Solution:
    def findCircleNum(self, isConnected):
        n = len(isConnected); seen = [False] * n; count = 0
        for s in range(n):
            if not seen[s]:
                count += 1; stack = [s]; seen[s] = True
                while stack:
                    u = stack.pop()
                    for v in range(n):
                        if isConnected[u][v] and not seen[v]:
                            seen[v] = True; stack.append(v)
        return count
''',
    small_gen='''def gen(rng):
    n = rng.randint(1, 7)
    m = [[1 if i == j else 0 for j in range(n)] for i in range(n)]
    for i in range(n):
        for j in range(i + 1, n):
            if rng.random() < 0.25:
                m[i][j] = m[j][i] = 1
    return [m]
''',
    hints=["Count connected components.", "DFS from every unvisited city, or Union-Find.",
           "With Union-Find, start with n groups and subtract one for every successful union."],
    approach="""Start with `n` groups. For every connected pair, union their sets; each union that joins two different roots reduces the count by one. Union by rank and path compression keep finds near O(1).""",
    complexity="O(n² · α(n)) time · O(n) space",
    followups=["Input as an edge list instead of a matrix.", "Number of Islands (#200) with Union-Find.", "Redundant Connection (#684)."],
),

dict(
    id="lc720", num=720, title="Longest Word in Dictionary", slug="longest-word-in-dictionary", difficulty="Medium", topic="advanced",
    pattern="Trie, walk only through word ends", companies=G,
    kind="function", cls="Solution", method="longestWord",
    params=[{"name": "words", "type": "str[]"}], returns="str",
    statement="""Return the longest word in `words` that can be built **one character at a time** by other words in `words` (every prefix of it is also in the list). Break ties by the lexicographically smallest word. Return `""` if there is none.""",
    constraints=["1 ≤ words.length ≤ 1000", "1 ≤ words[i].length ≤ 30", "Lowercase English letters."],
    examples=[
        dict(args=[["w", "wo", "wor", "worl", "world"]], expected="world"),
        dict(args=[["a", "banana", "app", "appl", "ap", "apply", "apple"]], expected="apple", explanation="'apply' and 'apple' both work; 'apple' is smaller."),
    ],
    hidden=[dict(args=[["b"]]), dict(args=[["ab", "abc"]]), dict(args=[["a", "b", "c"]]), dict(args=[["m", "mo", "moc", "moch", "mocha", "l", "la", "lat", "latt", "latte", "c", "ca", "cat"]])],
    starter='''class Solution:
    def longestWord(self, words: List[str]) -> str:
        pass
''',
    reference='''class Solution:
    def longestWord(self, words):
        root = {}
        for w in words:
            node = root
            for ch in w:
                node = node.setdefault(ch, {})
            node["$"] = w
        best = ""
        stack = [root]
        while stack:
            node = stack.pop()
            for ch, child in node.items():
                if ch != "$" and "$" in child:          # only step onto nodes that end a word
                    w = child["$"]
                    if len(w) > len(best) or (len(w) == len(best) and w < best):
                        best = w
                    stack.append(child)
        return best
''',
    brute='''class Solution:
    def longestWord(self, words):
        s = set(words); best = ""
        for w in words:
            if all(w[:k] in s for k in range(1, len(w))):
                if len(w) > len(best) or (len(w) == len(best) and w < best):
                    best = w
        return best
''',
    small_gen='''def gen(rng):
    return [list({"".join(rng.choice("ab") for _ in range(rng.randint(1, 4))) for _ in range(rng.randint(1, 10))})]
''',
    hints=["Brute force: put the words in a set and check every prefix of every word.",
           "In a trie, a word is buildable if every node on its path marks the end of a word.",
           "DFS the trie, stepping only onto word-end nodes, and keep the best word seen."],
    approach="""Insert every word into a trie and mark word ends. A word is buildable exactly when every node on its path is a word end, so a DFS that only steps onto word-end nodes visits precisely the buildable words; keep the longest (smallest on ties).""",
    complexity="O(total characters) time and space",
    followups=["Return all buildable words.", "Word Search II (#212) — trie plus grid DFS.", "Implement Trie (#208)."],
),

dict(
    id="lc208", num=208, title="Implement Trie (Prefix Tree)", slug="implement-trie-prefix-tree", difficulty="Medium", topic="advanced",
    pattern="Nested children maps + end flag", companies=MG,
    kind="design", cls="Trie",
    statement="""Implement a trie:

* `Trie()` creates an empty trie.
* `insert(word)` adds `word`.
* `search(word)` returns `true` if `word` was inserted.
* `startsWith(prefix)` returns `true` if some inserted word starts with `prefix`.""",
    constraints=["1 ≤ word.length, prefix.length ≤ 2000", "Lowercase English letters.", "At most 3 · 10⁴ calls."],
    examples=[
        dict(args={"ops": ["Trie", "insert", "search", "search", "startsWith", "insert", "search"],
                   "args": [[], ["apple"], ["apple"], ["app"], ["app"], ["app"], ["app"]]},
             expected=[None, None, True, False, True, None, True]),
    ],
    hidden=[dict(args={"ops": ["Trie", "search", "startsWith", "insert", "startsWith", "search"], "args": [[], ["a"], ["a"], ["ab"], ["a"], ["a"]]})],
    starter='''class Trie:

    def __init__(self):
        pass

    def insert(self, word: str) -> None:
        pass

    def search(self, word: str) -> bool:
        pass

    def startsWith(self, prefix: str) -> bool:
        pass
''',
    reference='''class Trie:
    def __init__(self):
        self.root = {}

    def _walk(self, s):
        node = self.root
        for ch in s:
            if ch not in node:
                return None
            node = node[ch]
        return node

    def insert(self, word):
        node = self.root
        for ch in word:
            node = node.setdefault(ch, {})
        node["$"] = True

    def search(self, word):
        node = self._walk(word)
        return node is not None and "$" in node

    def startsWith(self, prefix):
        return self._walk(prefix) is not None
''',
    brute='''class Trie:
    def __init__(self):
        self.words = []

    def insert(self, word):
        self.words.append(word)

    def search(self, word):
        return word in self.words

    def startsWith(self, prefix):
        return any(w.startswith(prefix) for w in self.words)
''',
    small_gen='''def gen(rng):
    ops, args = ["Trie"], [[]]
    for _ in range(rng.randint(1, 14)):
        op = rng.choice(["insert", "search", "startsWith"])
        ops.append(op); args.append(["".join(rng.choice("ab") for _ in range(rng.randint(1, 3)))])
    return {"ops": ops, "args": args}
''',
    hints=["Each node maps a character to a child node.", "Mark the node where a word ends; 'app' is a prefix of 'apple' but not a word until inserted.",
           "search and startsWith share the same walk; they differ only in the end check."],
    approach="""Store nodes as dictionaries from character to child, plus an end-of-word marker. `insert` creates missing nodes along the path and marks the last one. `search` walks the path and checks the marker; `startsWith` only needs the walk to succeed.""",
    complexity="O(L) per operation · O(total characters) space",
    followups=["Delete a word.", "Count words with a given prefix.", "Search with '.' wildcards (#211)."],
),

# ── Linked lists ───────────────────────────────────────────────────────────
dict(
    id="lc206", num=206, title="Reverse Linked List", slug="reverse-linked-list", difficulty="Easy", topic="linkedlists",
    pattern="Three pointers: prev, cur, next", companies=MG,
    kind="function", cls="Solution", method="reverseList",
    params=[{"name": "head", "type": "ListNode"}], returns="ListNode",
    statement="""Reverse a singly linked list and return the new head.""",
    constraints=["0 ≤ number of nodes ≤ 5000", "−5000 ≤ Node.val ≤ 5000"],
    examples=[dict(args=[[1, 2, 3, 4, 5]], expected=[5, 4, 3, 2, 1]), dict(args=[[1, 2]], expected=[2, 1]), dict(args=[[]], expected=[])],
    hidden=[dict(args=[[7]]), dict(args=[[1, 1, 2]])],
    starter='''# class ListNode:
#     def __init__(self, val=0, next=None):
#         self.val = val
#         self.next = next
class Solution:
    def reverseList(self, head: Optional[ListNode]) -> Optional[ListNode]:
        pass
''',
    reference='''class Solution:
    def reverseList(self, head):
        prev, cur = None, head
        while cur:
            cur.next, prev, cur = prev, cur, cur.next
        return prev
''',
    brute='''class Solution:
    def reverseList(self, head):
        vals = []
        while head:
            vals.append(head.val); head = head.next
        dummy = tail = ListNode()
        for v in reversed(vals):
            tail.next = ListNode(v); tail = tail.next
        return dummy.next
''',
    small_gen='''def gen(rng):
    return [[rng.randint(-9, 9) for _ in range(rng.randint(0, 8))]]
''',
    hints=["Walk the list once, turning each next pointer around.", "Save cur.next before you overwrite it.", "Recursive version: reverse the rest, then put head at its end."],
    approach="""Keep `prev` (the reversed part) and `cur`. At each step point `cur.next` back to `prev`, then advance both. When `cur` is `None`, `prev` is the new head.""",
    complexity="O(n) time · O(1) space",
    followups=["Recursive version — what is its space cost?", "Reverse only positions left..right (#92).", "Reverse in groups of k (#25)."],
),

dict(
    id="lc21", num=21, title="Merge Two Sorted Lists", slug="merge-two-sorted-lists", difficulty="Easy", topic="linkedlists",
    pattern="Dummy head + tail pointer", companies=MG,
    kind="function", cls="Solution", method="mergeTwoLists",
    params=[{"name": "list1", "type": "ListNode"}, {"name": "list2", "type": "ListNode"}], returns="ListNode",
    statement="""Merge two sorted linked lists into one sorted list by splicing their nodes together, and return its head.""",
    constraints=["0 ≤ nodes in each list ≤ 50", "−100 ≤ Node.val ≤ 100", "Both lists are sorted non-decreasingly."],
    examples=[dict(args=[[1, 2, 4], [1, 3, 4]], expected=[1, 1, 2, 3, 4, 4]), dict(args=[[], []], expected=[]), dict(args=[[], [0]], expected=[0])],
    hidden=[dict(args=[[5], [1, 2, 3]]), dict(args=[[1, 1, 1], [1]])],
    starter='''class Solution:
    def mergeTwoLists(self, list1: Optional[ListNode], list2: Optional[ListNode]) -> Optional[ListNode]:
        pass
''',
    reference='''class Solution:
    def mergeTwoLists(self, list1, list2):
        dummy = tail = ListNode()
        while list1 and list2:
            if list1.val <= list2.val:
                tail.next, list1 = list1, list1.next
            else:
                tail.next, list2 = list2, list2.next
            tail = tail.next
        tail.next = list1 or list2
        return dummy.next
''',
    brute='''class Solution:
    def mergeTwoLists(self, list1, list2):
        vals = []
        for h in (list1, list2):
            while h:
                vals.append(h.val); h = h.next
        dummy = tail = ListNode()
        for v in sorted(vals):
            tail.next = ListNode(v); tail = tail.next
        return dummy.next
''',
    small_gen='''def gen(rng):
    return [sorted(rng.randint(-5, 5) for _ in range(rng.randint(0, 6))), sorted(rng.randint(-5, 5) for _ in range(rng.randint(0, 6)))]
''',
    hints=["A dummy head node removes the special case for the first node.", "Always attach the smaller head and advance that list.", "When one list runs out, attach the rest of the other."],
    approach="""Use a dummy node and a `tail` pointer. While both lists have nodes, attach the smaller head to `tail` and advance it. Finally attach whichever list remains.""",
    complexity="O(n + m) time · O(1) space",
    followups=["Merge k sorted lists (#23) with a heap.", "Recursive version.", "Merge sort a linked list (#148)."],
),

dict(
    id="lc876", num=876, title="Middle of the Linked List", slug="middle-of-the-linked-list", difficulty="Easy", topic="linkedlists",
    pattern="Slow and fast pointers", companies=G,
    kind="function", cls="Solution", method="middleNode",
    params=[{"name": "head", "type": "ListNode"}], returns="ListNode",
    statement="""Return the middle node of the list (the returned list runs from it to the end). With two middle nodes, return the **second** one.""",
    constraints=["1 ≤ number of nodes ≤ 100"],
    examples=[dict(args=[[1, 2, 3, 4, 5]], expected=[3, 4, 5]), dict(args=[[1, 2, 3, 4, 5, 6]], expected=[4, 5, 6])],
    hidden=[dict(args=[[1]]), dict(args=[[1, 2]])],
    starter='''class Solution:
    def middleNode(self, head: Optional[ListNode]) -> Optional[ListNode]:
        pass
''',
    reference='''class Solution:
    def middleNode(self, head):
        slow = fast = head
        while fast and fast.next:
            slow, fast = slow.next, fast.next.next
        return slow
''',
    brute='''class Solution:
    def middleNode(self, head):
        nodes = []
        while head:
            nodes.append(head); head = head.next
        return nodes[len(nodes) // 2]
''',
    small_gen='''def gen(rng):
    return [[rng.randint(0, 9) for _ in range(rng.randint(1, 9))]]
''',
    hints=["Two passes: count, then walk half way.", "One pass: move slow by one and fast by two.", "When fast reaches the end, slow is in the middle."],
    approach="""Move `slow` one step and `fast` two steps until `fast` cannot move. `slow` has then covered half the distance. The loop condition `fast and fast.next` returns the second middle for even lengths.""",
    complexity="O(n) time · O(1) space",
    followups=["Return the first middle instead.", "Linked List Cycle (#141) with the same pointers.", "Palindrome Linked List (#234)."],
),

dict(
    id="lc19", num=19, title="Remove Nth Node From End of List", slug="remove-nth-node-from-end-of-list", difficulty="Medium", topic="linkedlists",
    pattern="Gap of n between two pointers", companies=MG,
    kind="function", cls="Solution", method="removeNthFromEnd",
    params=[{"name": "head", "type": "ListNode"}, {"name": "n", "type": "int"}], returns="ListNode",
    statement="""Remove the `n`-th node from the **end** of the list and return its head. Try one pass.""",
    constraints=["1 ≤ size ≤ 30", "1 ≤ n ≤ size"],
    examples=[dict(args=[[1, 2, 3, 4, 5], 2], expected=[1, 2, 3, 5]), dict(args=[[1], 1], expected=[]), dict(args=[[1, 2], 1], expected=[1])],
    hidden=[dict(args=[[1, 2], 2]), dict(args=[[1, 2, 3], 3])],
    starter='''class Solution:
    def removeNthFromEnd(self, head: Optional[ListNode], n: int) -> Optional[ListNode]:
        pass
''',
    reference='''class Solution:
    def removeNthFromEnd(self, head, n):
        dummy = ListNode(0, head)
        lead = trail = dummy
        for _ in range(n):
            lead = lead.next
        while lead.next:
            lead, trail = lead.next, trail.next
        trail.next = trail.next.next
        return dummy.next
''',
    brute='''class Solution:
    def removeNthFromEnd(self, head, n):
        vals = []
        while head:
            vals.append(head.val); head = head.next
        del vals[len(vals) - n]
        dummy = tail = ListNode()
        for v in vals:
            tail.next = ListNode(v); tail = tail.next
        return dummy.next
''',
    small_gen='''def gen(rng):
    k = rng.randint(1, 8)
    return [[rng.randint(0, 9) for _ in range(k)], rng.randint(1, k)]
''',
    hints=["Two passes: count the length L, then remove node L − n.", "One pass: move a lead pointer n steps ahead first.",
           "A dummy node before head handles removing the head itself."],
    approach="""Put a dummy before the head. Advance `lead` n nodes, then move `lead` and `trail` together until `lead` is the last node; `trail` now sits just before the node to remove. Unlink it.""",
    complexity="O(L) time · O(1) space",
    followups=["Why does the dummy node matter for n = size?", "Swap the k-th node from the start and from the end (#1721).", "Rotate List (#61)."],
),

# ── Range queries ──────────────────────────────────────────────────────────
dict(
    id="lc1480", num=1480, title="Running Sum of 1d Array", slug="running-sum-of-1d-array", difficulty="Easy", topic="rangeq",
    pattern="Prefix sums", companies=G,
    kind="function", cls="Solution", method="runningSum",
    params=[{"name": "nums", "type": "int[]"}], returns="int[]",
    statement="""Return the running sum of `nums`: `ans[i] = nums[0] + … + nums[i]`. Then any range sum is `ans[r] − ans[l − 1]` in O(1).""",
    constraints=["1 ≤ nums.length ≤ 1000", "−10⁶ ≤ nums[i] ≤ 10⁶"],
    examples=[dict(args=[[1, 2, 3, 4]], expected=[1, 3, 6, 10]), dict(args=[[3, 1, 2, 10, 1]], expected=[3, 4, 6, 16, 17])],
    hidden=[dict(args=[[5]]), dict(args=[[-1, 1, -1, 1]])],
    starter='''class Solution:
    def runningSum(self, nums: List[int]) -> List[int]:
        pass
''',
    reference='''class Solution:
    def runningSum(self, nums):
        out, s = [], 0
        for v in nums:
            s += v
            out.append(s)
        return out
''',
    brute='''class Solution:
    def runningSum(self, nums):
        return [sum(nums[:i + 1]) for i in range(len(nums))]
''',
    small_gen='''def gen(rng):
    return [[rng.randint(-9, 9) for _ in range(rng.randint(1, 10))]]
''',
    hints=["Recomputing each sum from scratch is O(n²).", "ans[i] = ans[i − 1] + nums[i].", "This array is what makes range sums O(1)."],
    approach="""Keep a running total and append it after adding each element: one pass. The result is the prefix-sum array behind O(1) range-sum queries.""",
    complexity="O(n) time · O(n) space for the answer",
    followups=["Range Sum Query – Immutable (#303).", "Updates between queries: Fenwick tree (#307).", "2-D prefix sums (#304)."],
),

dict(
    id="lc724", num=724, title="Find Pivot Index", slug="find-pivot-index", difficulty="Easy", topic="rangeq",
    pattern="Total minus left prefix", companies=MG,
    kind="function", cls="Solution", method="pivotIndex",
    params=[{"name": "nums", "type": "int[]"}], returns="int",
    statement="""Return the **left-most** index where the sum of the elements strictly to its left equals the sum strictly to its right, or `-1`. An empty side sums to 0.""",
    constraints=["1 ≤ nums.length ≤ 10⁴", "−1000 ≤ nums[i] ≤ 1000"],
    examples=[dict(args=[[1, 7, 3, 6, 5, 6]], expected=3), dict(args=[[1, 2, 3]], expected=-1), dict(args=[[2, 1, -1]], expected=0)],
    hidden=[dict(args=[[0]]), dict(args=[[-1, -1, 0, 1, 1, 0]]), dict(args=[[0, 0, 0]])],
    starter='''class Solution:
    def pivotIndex(self, nums: List[int]) -> int:
        pass
''',
    reference='''class Solution:
    def pivotIndex(self, nums):
        total, left = sum(nums), 0
        for i, v in enumerate(nums):
            if left == total - left - v:
                return i
            left += v
        return -1
''',
    brute='''class Solution:
    def pivotIndex(self, nums):
        for i in range(len(nums)):
            if sum(nums[:i]) == sum(nums[i + 1:]):
                return i
        return -1
''',
    small_gen='''def gen(rng):
    return [[rng.randint(-3, 3) for _ in range(rng.randint(1, 8))]]
''',
    gens=[dict(name="n = 10,000", code='''def gen(rng):
    return [[rng.randint(-1000, 1000) for _ in range(10000)]]
''')],
    hints=["Summing both sides for every index is O(n²).", "right = total − left − nums[i].", "Update left after the check, not before."],
    approach="""Compute the total once. Walk left to right keeping `left`, the sum before `i`; the right side is `total − left − nums[i]`. Return the first index where they match.""",
    complexity="O(n) time · O(1) space",
    followups=["Return all pivot indices.", "Subarray Sum Equals K (#560): prefix sums + hash map.", "Product of Array Except Self (#238)."],
),

dict(
    id="lc315", num=315, title="Count of Smaller Numbers After Self", slug="count-of-smaller-numbers-after-self", difficulty="Hard", topic="rangeq",
    pattern="Fenwick tree over value ranks", companies=G,
    kind="function", cls="Solution", method="countSmaller",
    params=[{"name": "nums", "type": "int[]"}], returns="int[]",
    statement="""Return `counts` where `counts[i]` is the number of elements to the **right** of `nums[i]` that are **strictly smaller** than it.""",
    constraints=["1 ≤ nums.length ≤ 10⁵", "−10⁴ ≤ nums[i] ≤ 10⁴"],
    examples=[dict(args=[[5, 2, 6, 1]], expected=[2, 1, 1, 0]), dict(args=[[-1]], expected=[0]), dict(args=[[-1, -1]], expected=[0, 0])],
    hidden=[dict(args=[[1, 2, 3]]), dict(args=[[3, 2, 1]]), dict(args=[[2, 0, 1, 0, 2]])],
    starter='''class Solution:
    def countSmaller(self, nums: List[int]) -> List[int]:
        pass
''',
    reference='''class Solution:
    def countSmaller(self, nums):
        rank = {v: i + 1 for i, v in enumerate(sorted(set(nums)))}
        n = len(rank); tree = [0] * (n + 1)
        out = []
        for v in reversed(nums):
            r = rank[v] - 1; s = 0          # count values with rank < rank[v]
            while r > 0:
                s += tree[r]; r -= r & -r
            out.append(s)
            r = rank[v]
            while r <= n:
                tree[r] += 1; r += r & -r
        return out[::-1]
''',
    brute='''class Solution:
    def countSmaller(self, nums):
        return [sum(1 for w in nums[i + 1:] if w < v) for i, v in enumerate(nums)]
''',
    small_gen='''def gen(rng):
    return [[rng.randint(-4, 4) for _ in range(rng.randint(1, 10))]]
''',
    gens=[dict(name="n = 100,000", code='''def gen(rng):
    return [[rng.randint(-10000, 10000) for _ in range(100000)]]
''')],
    hints=["Brute force compares every pair to the right: O(n²).",
           "Walk from the right, keeping counts of the values already seen.",
           "A Fenwick tree over value ranks answers 'how many seen values are smaller?' and records a value, each in O(log n)."],
    approach="""Compress values to ranks 1..k. Walk from the right: query the Fenwick tree for the count of ranks below `rank[v]` (prefix sum with `r −= r & −r`), then add 1 at `rank[v]` (`r += r & −r`). Reverse the answers. Merge sort that counts inversions per element is the other classic O(n log n) solution.""",
    complexity="O(n log n) time · O(n) space",
    followups=["Solve it with merge sort.", "Count of Range Sum (#327).", "Reverse Pairs (#493)."],
),

# ── Graphs: topological order and Bellman–Ford ─────────────────────────────
dict(
    id="lc210", num=210, title="Course Schedule II", slug="course-schedule-ii", difficulty="Medium", topic="graphs",
    pattern="Topological sort (Kahn's algorithm)", companies=MG,
    kind="function", cls="Solution", method="findOrder",
    params=[{"name": "numCourses", "type": "int"}, {"name": "prerequisites", "type": "int[][]"}], returns="int[]", compare="custom",
    statement="""`prerequisites[i] = [a, b]` means course `b` must be taken before course `a`. Return **any** order in which all `numCourses` courses can be taken, or `[]` if that is impossible (there is a cycle).""",
    constraints=["1 ≤ numCourses ≤ 2000", "0 ≤ prerequisites.length ≤ n(n − 1)", "All pairs are distinct."],
    examples=[
        dict(args=[2, [[1, 0]]], expected=[0, 1]),
        dict(args=[4, [[1, 0], [2, 0], [3, 1], [3, 2]]], expected=[0, 1, 2, 3], explanation="[0, 2, 1, 3] is also accepted."),
        dict(args=[2, [[1, 0], [0, 1]]], expected=[], explanation="A cycle: no order exists."),
    ],
    hidden=[dict(args=[1, []]), dict(args=[3, [[0, 1], [1, 2], [2, 0]]]), dict(args=[3, [[1, 0]]])],
    starter='''class Solution:
    def findOrder(self, numCourses: int, prerequisites: List[List[int]]) -> List[int]:
        pass
''',
    reference='''class Solution:
    def findOrder(self, numCourses, prerequisites):
        adj = [[] for _ in range(numCourses)]
        indeg = [0] * numCourses
        for a, b in prerequisites:
            adj[b].append(a); indeg[a] += 1
        queue = deque(i for i in range(numCourses) if indeg[i] == 0)
        order = []
        while queue:
            u = queue.popleft(); order.append(u)
            for v in adj[u]:
                indeg[v] -= 1
                if indeg[v] == 0:
                    queue.append(v)
        return order if len(order) == numCourses else []

def check(args, got, expected):
    n, pre = args
    if not isinstance(got, list):
        return False
    if not expected:
        return got == []
    if sorted(got) != list(range(n)):
        return False
    pos = {c: i for i, c in enumerate(got)}
    return all(pos[b] < pos[a] for a, b in pre)
''',
    brute='''class Solution:
    def findOrder(self, numCourses, prerequisites):
        from itertools import permutations
        for perm in permutations(range(numCourses)):
            pos = {c: i for i, c in enumerate(perm)}
            if all(pos[b] < pos[a] for a, b in prerequisites):
                return list(perm)
        return []
''',
    small_gen='''def gen(rng):
    n = rng.randint(1, 6)
    pairs = [[a, b] for a in range(n) for b in range(n) if a != b]
    return [n, rng.sample(pairs, rng.randint(0, min(len(pairs), 6)))]
''',
    gens=[dict(name="2,000 courses in a chain", code='''def gen(rng):
    n = 2000
    return [n, [[i + 1, i] for i in range(n - 1)]]
''')],
    hints=["Model courses as a directed graph b → a.",
           "Courses with no remaining prerequisites (in-degree 0) can be taken now.",
           "Take them, lower their neighbours' in-degree, repeat. If some course never reaches 0, there is a cycle."],
    approach="""**Kahn's algorithm (1962).** Count in-degrees; queue every course with in-degree 0. Pop a course, append it to the order, and decrement the in-degree of each course that depends on it, queueing any that reach 0. If the order has all `n` courses it is a valid topological order; otherwise the remaining courses sit on a cycle.""",
    complexity="O(V + E) time · O(V + E) space",
    followups=["DFS post-order version with three colours.", "Return the lexicographically smallest order (use a heap).", "Parallel Courses (#1136): minimum number of semesters."],
),

dict(
    id="lc787", num=787, title="Cheapest Flights Within K Stops", slug="cheapest-flights-within-k-stops", difficulty="Medium", topic="graphs",
    pattern="Bellman–Ford limited to k + 1 rounds", companies=MG,
    kind="function", cls="Solution", method="findCheapestPrice",
    params=[{"name": "n", "type": "int"}, {"name": "flights", "type": "int[][]"}, {"name": "src", "type": "int"}, {"name": "dst", "type": "int"}, {"name": "k", "type": "int"}], returns="int",
    statement="""`flights[i] = [from, to, price]`. Return the cheapest price from `src` to `dst` using **at most `k` stops** (so at most `k + 1` flights), or `-1` if there is no such route.""",
    constraints=["1 ≤ n ≤ 100", "0 ≤ flights.length ≤ n(n − 1) / 2", "1 ≤ price ≤ 10⁴", "0 ≤ k < n", "No duplicate flights or self-loops."],
    examples=[
        dict(args=[4, [[0, 1, 100], [1, 2, 100], [2, 0, 100], [1, 3, 600], [2, 3, 200]], 0, 3, 1], expected=700,
             explanation="0 → 1 → 3 costs 700 with one stop; 0 → 1 → 2 → 3 is cheaper but needs two stops."),
        dict(args=[3, [[0, 1, 100], [1, 2, 100], [0, 2, 500]], 0, 2, 1], expected=200),
        dict(args=[3, [[0, 1, 100], [1, 2, 100], [0, 2, 500]], 0, 2, 0], expected=500),
    ],
    hidden=[dict(args=[2, [], 0, 1, 1]), dict(args=[3, [[0, 1, 5]], 1, 0, 2]), dict(args=[4, [[0, 1, 1], [1, 2, 1], [2, 3, 1], [0, 3, 10]], 0, 3, 1])],
    starter='''class Solution:
    def findCheapestPrice(self, n: int, flights: List[List[int]], src: int, dst: int, k: int) -> int:
        pass
''',
    reference='''class Solution:
    def findCheapestPrice(self, n, flights, src, dst, k):
        INF = float("inf")
        dist = [INF] * n
        dist[src] = 0
        for _ in range(k + 1):                 # round r allows paths of at most r flights
            nxt = dist[:]                      # relax from the previous round only
            for u, v, w in flights:
                if dist[u] + w < nxt[v]:
                    nxt[v] = dist[u] + w
            dist = nxt
        return -1 if dist[dst] == INF else dist[dst]
''',
    brute='''class Solution:
    def findCheapestPrice(self, n, flights, src, dst, k):
        adj = {}
        for u, v, w in flights:
            adj.setdefault(u, []).append((v, w))
        best = [float("inf")]
        def dfs(u, cost, used, seen):
            if u == dst:
                best[0] = min(best[0], cost); return
            if used == k + 1:
                return
            for v, w in adj.get(u, []):
                if v not in seen:
                    dfs(v, cost + w, used + 1, seen | {v})
        dfs(src, 0, 0, {src})
        return -1 if best[0] == float("inf") else best[0]
''',
    small_gen='''def gen(rng):
    n = rng.randint(2, 6)
    pairs = [(a, b) for a in range(n) for b in range(n) if a != b]
    fl = [[a, b, rng.randint(1, 20)] for a, b in rng.sample(pairs, rng.randint(0, min(len(pairs), 9)))]
    s, d = rng.sample(range(n), 2)
    return [n, fl, s, d, rng.randint(0, n - 1)]
''',
    hints=["Plain Dijkstra ignores the stop limit: the cheapest path may use too many flights.",
           "Bellman–Ford after r rounds knows the best cost using at most r edges.",
           "Run exactly k + 1 rounds and relax from a copy of the previous round, so one round never chains two flights."],
    approach="""**Bellman–Ford (Bellman, 1958) with a round limit.** After round `r`, `dist[v]` is the cheapest cost to `v` using at most `r` flights. Each round relaxes every flight from the *previous* round's distances (copy the array), so a round adds at most one flight. After `k + 1` rounds, `dist[dst]` is the answer.""",
    complexity="O(k · E) time · O(n) space",
    followups=["Dijkstra on (node, stops) states.", "Detect a negative cycle with an extra round.", "Network Delay Time (#743) without a stop limit."],
),

# ── System design: rate limiting ───────────────────────────────────────────
dict(
    id="lc362", num=362, title="Design Hit Counter", slug="design-hit-counter", difficulty="Medium", topic="systemdesign",
    pattern="Sliding window queue of timestamps", companies=G,
    kind="design", cls="HitCounter",
    statement="""Count the hits received in the **past 5 minutes** (300 seconds).

* `HitCounter()` initialises the counter.
* `hit(timestamp)` records a hit at `timestamp` (seconds). Several hits can share a timestamp.
* `getHits(timestamp)` returns the number of hits in `(timestamp − 300, timestamp]`.

Timestamps are non-decreasing across calls.""",
    constraints=["1 ≤ timestamp ≤ 2 · 10⁹", "At most 300 calls."],
    examples=[
        dict(args={"ops": ["HitCounter", "hit", "hit", "hit", "getHits", "hit", "getHits", "getHits"],
                   "args": [[], [1], [2], [3], [4], [300], [300], [301]]},
             expected=[None, None, None, None, 3, None, 4, 3]),
    ],
    hidden=[dict(args={"ops": ["HitCounter", "getHits", "hit", "hit", "getHits", "getHits"], "args": [[], [1], [5], [5], [304], [305]]})],
    starter='''class HitCounter:

    def __init__(self):
        pass

    def hit(self, timestamp: int) -> None:
        pass

    def getHits(self, timestamp: int) -> int:
        pass
''',
    reference='''class HitCounter:
    def __init__(self):
        self.q = deque()                       # [timestamp, count], oldest first
        self.total = 0

    def hit(self, timestamp):
        if self.q and self.q[-1][0] == timestamp:
            self.q[-1][1] += 1
        else:
            self.q.append([timestamp, 1])
        self.total += 1

    def getHits(self, timestamp):
        while self.q and self.q[0][0] <= timestamp - 300:
            self.total -= self.q.popleft()[1]
        return self.total
''',
    brute='''class HitCounter:
    def __init__(self):
        self.hits = []

    def hit(self, timestamp):
        self.hits.append(timestamp)

    def getHits(self, timestamp):
        return sum(1 for t in self.hits if timestamp - 300 < t <= timestamp)
''',
    small_gen='''def gen(rng):
    ops, args, t = ["HitCounter"], [[]], 1
    for _ in range(rng.randint(1, 15)):
        t += rng.choice([0, 0, 1, 50, 150, 299, 300, 301])
        op = rng.choice(["hit", "hit", "getHits"])
        ops.append(op); args.append([t])
    return {"ops": ops, "args": args}
''',
    hints=["Store every hit and count the recent ones: memory grows forever.",
           "Hits older than 300 seconds can never count again — drop them.",
           "Group equal timestamps into [time, count] pairs in a deque and keep a running total."],
    approach="""Keep a deque of `[timestamp, count]` pairs and a running total. `hit` increments the last pair or appends a new one. `getHits` pops pairs that are 300 or more seconds old, subtracting their counts, then returns the total. Each pair is pushed and popped once: amortised O(1).

At scale, a fixed ring of 300 one-second buckets bounds memory regardless of traffic.""",
    complexity="Amortised O(1) per call · O(distinct timestamps in the window) space",
    followups=["Hits per second are huge: use 300 buckets indexed by t mod 300.", "Make it thread-safe.", "Distributed counters: shard and sum."],
),
]
