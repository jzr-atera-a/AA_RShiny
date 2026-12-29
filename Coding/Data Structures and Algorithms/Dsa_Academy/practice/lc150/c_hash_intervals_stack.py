from _h import P, E, DE, F, D

PROBLEMS = [

# ── Hashmap ──────────────────────────────────────────────────────────────────
P("Ransom Note", num=383, method="canConstruct", sig="ransomNote:str, magazine:str", returns="bool",
  statement="""Return `true` if `ransomNote` can be built from the letters of `magazine`, using each magazine letter at most once.""",
  constraints=["1 ≤ lengths ≤ 10⁵", "lowercase letters"],
  examples=[E("a", "b", out=False), E("aa", "ab", out=False), E("aa", "aab", out=True)],
  hidden=[["abc", "cba"], ["aab", "baa"], ["z", "abcdefghijklmnopqrstuvwxy"], ["aaa", "aa"]],
  reference='''from collections import Counter
class Solution:
    def canConstruct(self, ransomNote, magazine):
        have = Counter(magazine)
        for ch in ransomNote:
            if have[ch] == 0:
                return False
            have[ch] -= 1
        return True
''',
  pattern="Letter counts", complexity="O(m + n) time · O(26) space",
  principles=["Count the letters available in the magazine.",
              "Spend one count for every letter of the note.",
              "If a count would go below zero, the note cannot be built.",
              "(Counter(note) - Counter(magazine) is empty ⇔ True.)"],
  diagram=D("map", tokens=list("aab"), frames=[
      F("Count the magazine 'aab'.", map={"a": 2, "b": 1}),
      F("Note 'aa': spend two a's → a: 0. True.", i=1, map={"a": 0, "b": 1})]),
  gen='''def gen(rng):
    letters = "abcdefghijklmnopqrstuvwxyz"
    return ["".join(rng.choice(letters) for _ in range(50000)), "".join(rng.choice(letters) for _ in range(100000))]
'''),

P("Isomorphic Strings", num=205, method="isIsomorphic", sig="s:str, t:str", returns="bool",
  statement="""Two strings are isomorphic if the characters of `s` can be replaced to get `t`: every occurrence of a character maps to the same character, and no two characters map to the same one (a character may map to itself).""",
  constraints=["1 ≤ s.length ≤ 5·10⁴", "t.length == s.length"],
  examples=[E("egg", "add", out=True), E("foo", "bar", out=False), E("paper", "title", out=True)],
  hidden=[["a", "a"], ["ab", "aa"], ["badc", "baba"], ["abcd", "dcba"]],
  reference='''class Solution:
    def isIsomorphic(self, s, t):
        st, ts = {}, {}
        for a, b in zip(s, t):
            if st.setdefault(a, b) != b or ts.setdefault(b, a) != a:
                return False
        return True
''',
  pattern="Two maps (bijection)", complexity="O(n) time · O(alphabet) space",
  principles=["Map s → t AND t → s; a single map lets two letters of s map to the same letter of t.",
              "Walk both strings together.",
              "The first time a letter appears, record its partner; later it must have the same partner.",
              "Any conflict in either map → False."],
  diagram=D("map", tokens=list("paper"), frames=[
      F("p → t, a → i.", i=1, map={"p": "t", "a": "i"}),
      F("Second p must map to t again ✓; e → l, r → e.", i=4, map={"p": "t", "a": "i", "e": "l", "r": "e"})])),

P("Word Pattern", num=290, method="wordPattern", sig="pattern:str, s:str", returns="bool",
  statement="""Does `s` (words separated by single spaces) follow `pattern`? There must be a **bijection** between the letters of `pattern` and the words of `s`.""",
  constraints=["1 ≤ pattern.length ≤ 300", "1 ≤ s.length ≤ 3000"],
  examples=[E("abba", "dog cat cat dog", out=True), E("abba", "dog cat cat fish", out=False), E("aaaa", "dog cat cat dog", out=False)],
  hidden=[["abba", "dog dog dog dog"], ["a", "dog"], ["ab", "dog"], ["abc", "b c a"]],
  reference='''class Solution:
    def wordPattern(self, pattern, s):
        words = s.split()
        if len(words) != len(pattern):
            return False
        pw, wp = {}, {}
        for c, w in zip(pattern, words):
            if pw.setdefault(c, w) != w or wp.setdefault(w, c) != c:
                return False
        return True
''',
  pattern="Two maps (bijection)", complexity="O(n) time · O(n) space",
  principles=["Split s into words; the counts must match the pattern length.",
              "Keep letter → word and word → letter maps.",
              "Every pair must agree with what is already in both maps.",
              "'abba' vs 'dog dog dog dog' fails on the second map."],
  diagram=D("map", tokens=["dog", "cat", "cat", "dog"], frames=[
      F("a ↔ dog, b ↔ cat.", i=1, map={"a": "dog", "b": "cat"}),
      F("b ↔ cat ✓, a ↔ dog ✓ → true.", i=3, map={"a": "dog", "b": "cat"})])),

P("Valid Anagram", num=242, method="isAnagram", sig="s:str, t:str", returns="bool",
  statement="""Return `true` if `t` is an anagram of `s` (same letters with the same counts).""",
  constraints=["1 ≤ lengths ≤ 5·10⁴"],
  examples=[E("anagram", "nagaram", out=True), E("rat", "car", out=False)],
  hidden=[["a", "a"], ["ab", "a"], ["aacc", "ccac"], ["listen", "silent"]],
  reference='''from collections import Counter
class Solution:
    def isAnagram(self, s, t):
        return len(s) == len(t) and Counter(s) == Counter(t)
''',
  pattern="Letter counts", complexity="O(n) time · O(alphabet) space",
  principles=["Different lengths → not anagrams.",
              "Count the letters of both strings (Counter, or an array of 26).",
              "Anagrams have identical counts.",
              "Sorting both strings also works in O(n log n)."],
  diagram=D("map", tokens=list("rat"), frames=[
      F("Counts of 'rat': r1 a1 t1.", map={"r": 1, "a": 1, "t": 1}),
      F("Counts of 'car': c1 a1 r1 — t vs c differ → false.", map={"c": 1, "a": 1, "r": 1})])),

P("Group Anagrams", reuse="lc49",
  principles=["Words are anagrams exactly when their sorted letters are equal.",
              "Use the sorted word (or a tuple of 26 counts) as a dictionary key.",
              "Append every word to the list of its key.",
              "Return the dictionary's values."],
  diagram=D("map", tokens=["eat", "tea", "tan", "ate", "nat", "bat"], frames=[
      F("eat, tea → key 'aet'.", i=1, map={"aet": "eat, tea"}),
      F("All words grouped.", i=5, map={"aet": "eat, tea, ate", "ant": "tan, nat", "abt": "bat"})])),

P("Two Sum", reuse="lc1",
  principles=["For each x you need target − x.",
              "Keep a dictionary value → index of the numbers seen so far.",
              "Look up the complement BEFORE inserting x (so x is never paired with itself).",
              "One pass, O(n)."],
  diagram=D("map", tokens=[2, 7, 11, 15], frames=[
      F("x = 2: is 7 in the map? No. Store 2 → 0.", i=0, map={"2": 0}),
      F("x = 7: 9 − 7 = 2 is in the map → [0, 1].", i=1, map={"2": 0})])),

P("Happy Number", num=202, method="isHappy", sig="n:int", returns="bool",
  statement="""Replace `n` by the sum of the squares of its digits, repeatedly. `n` is **happy** if this reaches 1; otherwise it loops forever in a cycle that does not include 1. Return whether `n` is happy.""",
  constraints=["1 ≤ n ≤ 2³¹ − 1"],
  examples=[E(19, out=True, note="1²+9² = 82 → 68 → 100 → 1."), E(2, out=False)],
  hidden=[[1], [7], [4], [100], [2147483647]],
  reference='''class Solution:
    def isHappy(self, n):
        def step(x):
            s = 0
            while x:
                x, d = divmod(x, 10)
                s += d * d
            return s
        slow, fast = n, step(n)
        while fast != 1 and slow != fast:
            slow, fast = step(slow), step(step(fast))
        return fast == 1
''',
  pattern="Cycle detection (set or fast/slow)", complexity="O(log n) per step; the sequence quickly falls below 243",
  principles=["The sequence either reaches 1 or enters a cycle.",
              "Detect the cycle with a set of seen numbers, or with fast/slow pointers (O(1) space).",
              "fast moves two steps, slow one; if they meet before 1, it is a cycle.",
              "Digit squares: divmod(x, 10) repeatedly."],
  diagram=D("list", nodes=[19, 82, 68, 100, 1], frames=[
      F("19 → 82 → 68 → 100 → 1: happy.", ok=[4]),
      F("For 2: 4 → 16 → 37 → 58 → 89 → 145 → 42 → 20 → 4 … a cycle without 1.", hl=[0, 1, 2])])),

P("Contains Duplicate II", num=219, method="containsNearbyDuplicate", sig="nums:int[], k:int", returns="bool",
  statement="""Return `true` if there are two different indices `i` and `j` with `nums[i] == nums[j]` and `|i − j| ≤ k`.""",
  constraints=["1 ≤ n ≤ 10⁵", "0 ≤ k ≤ 10⁵"],
  examples=[E([1, 2, 3, 1], 3, out=True), E([1, 0, 1, 1], 1, out=True), E([1, 2, 3, 1, 2, 3], 2, out=False)],
  hidden=[[[1], 0], [[1, 1], 0], [[1, 1], 1], [[1, 2, 1], 1], [[99, 99], 2]],
  reference='''class Solution:
    def containsNearbyDuplicate(self, nums, k):
        last = {}
        for i, x in enumerate(nums):
            if x in last and i - last[x] <= k:
                return True
            last[x] = i
        return False
''',
  pattern="Last index per value", complexity="O(n) time · O(n) space",
  principles=["Remember the last index at which each value appeared.",
              "At index i, if x was seen at j with i − j ≤ k, answer True.",
              "Otherwise update last[x] = i (the newest occurrence is the best for future checks).",
              "(Equivalent: a sliding window set of the last k values.)"],
  diagram=D("map", tokens=[1, 0, 1, 1], frames=[
      F("1 at 0, 0 at 1.", i=1, map={"1": 0, "0": 1}),
      F("1 at 2: last 1 at 0, distance 2 > k = 1. Update to 2.", i=2, map={"1": 2, "0": 1}),
      F("1 at 3: distance 1 ≤ 1 → true.", i=3, map={"1": 2, "0": 1})]),
  gen='''def gen(rng):
    return [rng.sample(range(10**6), 100000), 50]
'''),

P("Longest Consecutive Sequence", reuse="lc128",
  principles=["Put all numbers in a set.",
              "A number starts a run only if x − 1 is NOT in the set.",
              "From each start, count x + 1, x + 2, … while they are in the set.",
              "Every number is counted once in total → O(n)."],
  diagram=D("array", rows=[["nums", [100, 4, 200, 1, 3, 2]]], frames=[
      F("Starts: 100 (99 missing), 200, 1. 4, 3, 2 are not starts.", ok={"nums": [0, 2, 3]}, bad={"nums": [1, 4, 5]}),
      F("From 1: 1, 2, 3, 4 → length 4.", hl={"nums": [3, 5, 4, 1]})])),

# ── Intervals ────────────────────────────────────────────────────────────────
P("Summary Ranges", num=228, method="summaryRanges", sig="nums:int[]", returns="str[]",
  statement="""`nums` is sorted with unique values. Return the smallest list of ranges covering exactly these numbers: `"a->b"` for a range of several numbers, `"a"` for a single one.""",
  constraints=["0 ≤ nums.length ≤ 20", "−2³¹ ≤ nums[i] ≤ 2³¹ − 1"],
  examples=[E([0, 1, 2, 4, 5, 7], out=["0->2", "4->5", "7"]), E([0, 2, 3, 4, 6, 8, 9], out=["0", "2->4", "6", "8->9"])],
  hidden=[[[]], [[5]], [[-1, 0, 1]], [[-2147483648, 2147483647]]],
  reference='''class Solution:
    def summaryRanges(self, nums):
        out, i = [], 0
        while i < len(nums):
            j = i
            while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
                j += 1
            out.append(str(nums[i]) if i == j else "%d->%d" % (nums[i], nums[j]))
            i = j + 1
        return out
''',
  pattern="Runs of consecutive values", complexity="O(n) time",
  principles=["Start a range at nums[i].",
              "Extend j while the next number is exactly one more.",
              "Output 'a' or 'a->b'.",
              "Continue from j + 1."],
  diagram=D("intervals", items=[[0, 2], [4, 5], [7, 7]], frames=[
      F("0, 1, 2 form one run.", hl=[0]),
      F("4, 5 then 7 alone.", out=[[0, 2], [4, 5], [7, 7]])])),

P("Merge Intervals", reuse="lc56",
  principles=["Sort by start.",
              "Keep the last merged interval; if the next one starts before (or at) its end, extend the end with max().",
              "Otherwise start a new merged interval.",
              "O(n log n) for the sort."],
  diagram=D("intervals", items=[[1, 3], [2, 6], [8, 10], [15, 18]], frames=[
      F("[1,3] and [2,6] overlap → [1,6].", hl=[0, 1], out=[[1, 6]]),
      F("[8,10] and [15,18] stay separate.", out=[[1, 6], [8, 10], [15, 18]])])),

P("Insert Interval", num=57, method="insert", sig="intervals:int[][], newInterval:int[]", returns="int[][]",
  statement="""`intervals` are non-overlapping and sorted by start. Insert `newInterval`, merging where necessary, and return the result (still sorted and non-overlapping).""",
  constraints=["0 ≤ intervals.length ≤ 10⁴"],
  examples=[E([[1, 3], [6, 9]], [2, 5], out=[[1, 5], [6, 9]]), E([[1, 2], [3, 5], [6, 7], [8, 10], [12, 16]], [4, 8], out=[[1, 2], [3, 10], [12, 16]])],
  hidden=[[[], [5, 7]], [[[1, 5]], [2, 3]], [[[1, 5]], [6, 8]], [[[3, 5]], [1, 2]], [[[1, 5]], [0, 9]]],
  reference='''class Solution:
    def insert(self, intervals, newInterval):
        s, e = newInterval
        left = [iv for iv in intervals if iv[1] < s]
        right = [iv for iv in intervals if iv[0] > e]
        mid = [iv for iv in intervals if not (iv[1] < s or iv[0] > e)]
        if mid:
            s = min(s, mid[0][0])
            e = max(e, mid[-1][1])
        return left + [[s, e]] + right
''',
  pattern="Three parts: before, overlapping, after", complexity="O(n) time",
  principles=["Intervals ending before the new start stay as they are (left part).",
              "Intervals starting after the new end stay as they are (right part).",
              "Everything else overlaps: merge them with the new interval (min of starts, max of ends).",
              "Answer = left + merged + right."],
  diagram=D("intervals", items=[[1, 2], [3, 5], [6, 7], [8, 10], [12, 16]], frames=[
      F("New [4, 8]: [1,2] is before, [12,16] after.", hl=[1, 2, 3]),
      F("[3,5], [6,7], [8,10] merge with [4,8] → [3,10].", out=[[1, 2], [3, 10], [12, 16]])])),

P("Minimum Number of Arrows to Burst Balloons", num=452, method="findMinArrowShots", sig="points:int[][]", returns="int",
  statement="""Each balloon spans `[xstart, xend]` on the x-axis. A vertical arrow shot at `x` bursts every balloon with `xstart ≤ x ≤ xend`. Return the minimum number of arrows to burst all balloons.""",
  constraints=["1 ≤ points.length ≤ 10⁵"],
  examples=[E([[10, 16], [2, 8], [1, 6], [7, 12]], out=2), E([[1, 2], [3, 4], [5, 6], [7, 8]], out=4), E([[1, 2], [2, 3], [3, 4], [4, 5]], out=2)],
  hidden=[[[[1, 2]]], [[[1, 10], [2, 3], [4, 5]]], [[[-2147483648, 2147483647]]], [[[3, 9], [7, 12], [3, 8], [6, 8], [9, 10], [2, 9], [0, 9], [3, 9], [0, 6], [2, 8]]]],
  reference='''class Solution:
    def findMinArrowShots(self, points):
        points.sort(key=lambda p: p[1])
        arrows, x = 0, None
        for s, e in points:
            if x is None or s > x:
                arrows += 1
                x = e
        return arrows
''',
  pattern="Greedy by end point", complexity="O(n log n) time",
  principles=["Sort balloons by their END.",
              "Shoot the first arrow at the end of the first balloon — as far right as possible while still bursting it.",
              "Every balloon starting at or before that x is burst too.",
              "The first balloon starting after x needs a new arrow at its end."],
  diagram=D("intervals", items=[[1, 6], [2, 8], [7, 12], [10, 16]], frames=[
      F("Arrow at 6 bursts [1,6] and [2,8].", hl=[0, 1]),
      F("[7,12] starts after 6 → arrow at 12 bursts [7,12] and [10,16]. 2 arrows.", hl=[2, 3])]),
  gen='''def gen(rng):
    out = []
    for _ in range(100000):
        a = rng.randint(-10**9, 10**9)
        out.append([a, a + rng.randint(0, 10**5)])
    return [out]
'''),

# ── Stack ────────────────────────────────────────────────────────────────────
P("Valid Parentheses", num=20, method="isValid", sig="s:str", returns="bool",
  statement="""`s` contains only `()[]{}`. It is valid if every opener is closed by the same type of bracket in the correct order.""",
  constraints=["1 ≤ s.length ≤ 10⁴"],
  examples=[E("()", out=True), E("()[]{}", out=True), E("(]", out=False), E("([])", out=True)],
  hidden=[["("], [")"], ["([)]"], ["{[]}"], ["(("]],
  reference='''class Solution:
    def isValid(self, s):
        pair = {")": "(", "]": "[", "}": "{"}
        stack = []
        for ch in s:
            if ch in pair:
                if not stack or stack.pop() != pair[ch]:
                    return False
            else:
                stack.append(ch)
        return not stack
''',
  pattern="Stack of openers", complexity="O(n) time · O(n) space",
  principles=["Push every opening bracket.",
              "A closing bracket must match the most recent unmatched opener: pop and compare.",
              "Closing with an empty stack, or a wrong type → False.",
              "At the end the stack must be empty."],
  diagram=D("stack", tokens=list("([)]"), frames=[
      F("Push '(' and '['.", i=1, stack=["(", "["]),
      F("')' must match '[' on top → invalid.", i=2, stack=["(", "["], bad=True)])),

P("Simplify Path", reuse="lc71",
  principles=["Split the path on '/'.",
              "Skip empty parts and '.'.",
              "'..' pops the last directory (if any); any other name is pushed.",
              "Answer = '/' + '/'.join(stack)."],
  diagram=D("stack", tokens=["home", "..", "foo", ".", "bar"], frames=[
      F("Push 'home'; '..' pops it.", i=1, stack=[]),
      F("Push 'foo', skip '.', push 'bar' → /foo/bar.", i=4, stack=["foo", "bar"])])),

P("Min Stack", num=155, kind="design", cls="MinStack",
  statement="""Design a stack that supports `push(val)`, `pop()`, `top()` and `getMin()` (the minimum element) — all in **O(1)** time.""",
  constraints=["−2³¹ ≤ val ≤ 2³¹ − 1", "pop, top and getMin are called on non-empty stacks"],
  examples=[DE(["MinStack", "push", "push", "push", "getMin", "pop", "top", "getMin"], [[], [-2], [0], [-3], [], [], [], []],
               [None, None, None, None, -3, None, 0, -2])],
  hidden=[{"ops": ["MinStack", "push", "push", "getMin", "pop", "getMin"], "args": [[], [1], [1], [], [], []]},
          {"ops": ["MinStack", "push", "push", "push", "getMin", "pop", "getMin", "pop", "getMin"], "args": [[], [5], [3], [7], [], [], [], [], []]}],
  reference='''class MinStack:
    def __init__(self):
        self.st = []
    def push(self, val):
        self.st.append((val, min(val, self.st[-1][1]) if self.st else val))
    def pop(self):
        self.st.pop()
    def top(self):
        return self.st[-1][0]
    def getMin(self):
        return self.st[-1][1]
''',
  pattern="Store the minimum with each element", complexity="O(1) per operation · O(n) space",
  principles=["Each entry stores (value, minimum of the stack up to and including it).",
              "push: the new minimum is min(val, previous minimum).",
              "pop removes both together, so the minimum below is restored automatically.",
              "getMin reads the top entry's minimum."],
  diagram=D("stack", tokens=["-2", "0", "-3"], frames=[
      F("push −2, 0, −3: minima −2, −2, −3.", i=2, stack=["(−2, −2)", "(0, −2)", "(−3, −3)"]),
      F("pop: the minimum is −2 again.", i=2, stack=["(−2, −2)", "(0, −2)"])])),

P("Evaluate Reverse Polish Notation", num=150, method="evalRPN", sig="tokens:str[]", returns="int",
  statement="""Evaluate an arithmetic expression in Reverse Polish Notation. Operators are `+ - * /`; division **truncates toward zero**. The expression is valid.""",
  constraints=["1 ≤ tokens.length ≤ 10⁴"],
  examples=[E(["2", "1", "+", "3", "*"], out=9), E(["4", "13", "5", "/", "+"], out=6),
            E(["10", "6", "9", "3", "+", "-11", "*", "/", "*", "17", "+", "5", "+"], out=22)],
  hidden=[[["3"]], [["-7", "2", "/"]], [["1", "2", "-"]], [["6", "-4", "/"]]],
  reference='''class Solution:
    def evalRPN(self, tokens):
        st = []
        for t in tokens:
            if t in "+-*/" and len(t) == 1:
                b, a = st.pop(), st.pop()
                if t == "+":
                    st.append(a + b)
                elif t == "-":
                    st.append(a - b)
                elif t == "*":
                    st.append(a * b)
                else:
                    st.append(int(a / b))
            else:
                st.append(int(t))
        return st[-1]
''',
  pattern="Operand stack", complexity="O(n) time · O(n) space",
  principles=["Numbers are pushed.",
              "An operator pops b (top) and then a, and pushes a op b — the order matters for − and /.",
              "Division truncates toward zero: int(a / b), not a // b.",
              "The last value on the stack is the result."],
  diagram=D("stack", tokens=["4", "13", "5", "/", "+"], frames=[
      F("Push 4, 13, 5.", i=2, stack=["4", "13", "5"]),
      F("'/': 13 / 5 = 2.", i=3, stack=["4", "2"]),
      F("'+': 4 + 2 = 6.", i=4, stack=["6"])])),

P("Basic Calculator", num=224, method="calculate", sig="s:str", returns="int",
  statement="""Evaluate an expression containing integers, `+`, `-`, parentheses and spaces. `-` may be unary (e.g. `-(2 + 3)`). Do not use `eval`.""",
  constraints=["1 ≤ s.length ≤ 3·10⁵", "the expression is valid"],
  examples=[E("1 + 1", out=2), E(" 2-1 + 2 ", out=3), E("(1+(4+5+2)-3)+(6+8)", out=23)],
  hidden=[["-1"], ["-(2 + 3)"], ["1-(     -2)"], ["2147483647"], ["- (3 + (4 + 5))"]],
  reference='''class Solution:
    def calculate(self, s):
        total, num, sign, stack = 0, 0, 1, []
        for ch in s:
            if ch.isdigit():
                num = num * 10 + int(ch)
            elif ch in "+-":
                total += sign * num
                num, sign = 0, (1 if ch == "+" else -1)
            elif ch == "(":
                stack.append((total, sign))
                total, sign = 0, 1
            elif ch == ")":
                total += sign * num
                num = 0
                prev, psign = stack.pop()
                total = prev + psign * total
        return total + sign * num
''',
  pattern="Running total + stack for parentheses", complexity="O(n) time · O(depth) space",
  principles=["Keep a running total, the current number and the sign in front of it.",
              "On '+' or '-': add sign × num to total, reset num, set the new sign.",
              "On '(': push (total, sign) and start a fresh total inside the brackets.",
              "On ')': finish the inner total, then total = saved_total + saved_sign × inner."],
  diagram=D("stack", tokens=["1", "+", "(", "4", "+", "5", ")", "-", "3"], frames=[
      F("total = 1; '(' pushes (1, +).", i=2, stack=["(1, +)"]),
      F("Inside: 4 + 5 = 9; ')' → 1 + 9 = 10.", i=6, stack=[]),
      F("− 3 → 7.", i=8, stack=[])]),
  gen='''def gen(rng):
    parts = []
    for _ in range(20000):
        parts.append("(%d - %d) + " % (rng.randint(0, 999), rng.randint(0, 999)))
    return ["".join(parts) + "1"]
'''),
]
