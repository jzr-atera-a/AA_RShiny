from _h import P, E, F, D

SUDOKU_OK = [["5", "3", ".", ".", "7", ".", ".", ".", "."], ["6", ".", ".", "1", "9", "5", ".", ".", "."],
             [".", "9", "8", ".", ".", ".", ".", "6", "."], ["8", ".", ".", ".", "6", ".", ".", ".", "3"],
             ["4", ".", ".", "8", ".", "3", ".", ".", "1"], ["7", ".", ".", ".", "2", ".", ".", ".", "6"],
             [".", "6", ".", ".", ".", ".", "2", "8", "."], [".", ".", ".", "4", "1", "9", ".", ".", "5"],
             [".", ".", ".", ".", "8", ".", ".", "7", "9"]]
SUDOKU_BAD = [r[:] for r in SUDOKU_OK]
SUDOKU_BAD[0][0] = "8"

PROBLEMS = [

# ── Two Pointers ─────────────────────────────────────────────────────────────
P("Valid Palindrome", num=125, method="isPalindrome", sig="s:str", returns="bool",
  statement="""After converting all letters to lowercase and removing every non-alphanumeric character, does `s` read the same forwards and backwards? Return `true` or `false`.""",
  constraints=["1 ≤ s.length ≤ 2·10⁵", "Printable ASCII"],
  examples=[E("A man, a plan, a canal: Panama", out=True), E("race a car", out=False), E(" ", out=True)],
  hidden=[["a."], ["0P"], ["ab_a"], ["No 'x' in Nixon"]],
  reference='''class Solution:
    def isPalindrome(self, s):
        i, j = 0, len(s) - 1
        while i < j:
            if not s[i].isalnum():
                i += 1
            elif not s[j].isalnum():
                j -= 1
            elif s[i].lower() != s[j].lower():
                return False
            else:
                i += 1
                j -= 1
        return True
''',
  pattern="Two pointers from both ends", complexity="O(n) time · O(1) space",
  principles=["Put i at the start and j at the end.",
              "Skip characters that are not letters or digits on either side.",
              "Compare the lowercase characters; a mismatch means False.",
              "Move both inwards until they meet."],
  diagram=D("array", rows=[["s", list("race a car")]], frames=[
      F("r = r, a = a, c = c.", ptr={"s": {"i": 0, "j": 9}}, ok={"s": [0, 1, 2, 7, 8, 9]}),
      F("Skip the space; e ≠ a → false.", ptr={"s": {"i": 3, "j": 5}}, bad={"s": [3, 5]})]),
  gen='''def gen(rng):
    half = "".join(rng.choice("abc, ") for _ in range(100000))
    return [half + half[::-1]]
'''),

P("Is Subsequence", num=392, method="isSubsequence", sig="s:str, t:str", returns="bool",
  statement="""Return `true` if `s` is a **subsequence** of `t`: it can be obtained by deleting some characters of `t` without changing the order of the rest.""",
  constraints=["0 ≤ s.length ≤ 100", "0 ≤ t.length ≤ 10⁴"],
  examples=[E("abc", "ahbgdc", out=True), E("axc", "ahbgdc", out=False)],
  hidden=[["", "abc"], ["a", ""], ["aaa", "aa"], ["b", "abc"], ["acb", "abc"]],
  reference='''class Solution:
    def isSubsequence(self, s, t):
        i = 0
        for ch in t:
            if i < len(s) and s[i] == ch:
                i += 1
        return i == len(s)
''',
  pattern="Two pointers, same direction", complexity="O(|t|) time · O(1) space",
  principles=["Pointer i marks the next character of s still to be matched.",
              "Scan t once; whenever t's character equals s[i], advance i.",
              "Matching greedily as early as possible never hurts later matches.",
              "s is a subsequence exactly when i reaches len(s)."],
  diagram=D("array", rows=[["s", list("abc")], ["t", list("ahbgdc")]], frames=[
      F("'a' matches t[0].", ok={"s": [0], "t": [0]}),
      F("'b' matches t[2] (h is skipped).", ok={"s": [0, 1], "t": [0, 2]}, bad={"t": [1]}),
      F("'c' matches t[5] → true.", ok={"s": [0, 1, 2], "t": [0, 2, 5]})])),

P("Two Sum II - Input Array Is Sorted", num=167, method="twoSum", sig="numbers:int[], target:int", returns="int[]",
  statement="""`numbers` is sorted in non-decreasing order. Find two numbers that add up to `target` and return their **1-indexed** positions `[i, j]` with `i < j`. There is exactly one solution. Use only O(1) extra space.""",
  constraints=["2 ≤ numbers.length ≤ 3·10⁴", "−1000 ≤ numbers[i] ≤ 1000"],
  examples=[E([2, 7, 11, 15], 9, out=[1, 2]), E([2, 3, 4], 6, out=[1, 3]), E([-1, 0], -1, out=[1, 2])],
  hidden=[[[1, 2], 3], [[0, 0, 3, 4], 0], [[-3, -1, 0, 2, 5], 4], [[1, 1, 1, 9], 10]],
  reference='''class Solution:
    def twoSum(self, numbers, target):
        i, j = 0, len(numbers) - 1
        while i < j:
            s = numbers[i] + numbers[j]
            if s == target:
                return [i + 1, j + 1]
            if s < target:
                i += 1
            else:
                j -= 1
        return []
''',
  pattern="Two pointers on sorted input", complexity="O(n) time · O(1) space",
  principles=["Start with the smallest and largest numbers.",
              "Sum too small → the left number can never work with anything smaller on the right: move left.",
              "Sum too big → move right inwards.",
              "Each step discards one number for good, so one pass finds the pair."],
  diagram=D("array", rows=[["numbers", [2, 7, 11, 15]]], frames=[
      F("2 + 15 = 17 > 9 → move right.", ptr={"numbers": {"i": 0, "j": 3}}, bad={"numbers": [3]}),
      F("2 + 11 = 13 > 9 → move right.", ptr={"numbers": {"i": 0, "j": 2}}, bad={"numbers": [2]}),
      F("2 + 7 = 9 → answer [1, 2].", ptr={"numbers": {"i": 0, "j": 1}}, ok={"numbers": [0, 1]})]),
  gen='''def gen(rng):
    nums = sorted(rng.randint(-1000, 1000) for _ in range(30000))
    return [nums, nums[100] + nums[29000]]
'''),

P("Container With Most Water", num=11, method="maxArea", sig="height:int[]", returns="int",
  statement="""`height[i]` is a vertical line at x = i. Choose two lines that, together with the x-axis, hold the most water. Return that amount (width × the shorter height).""",
  constraints=["2 ≤ n ≤ 10⁵", "0 ≤ height[i] ≤ 10⁴"],
  examples=[E([1, 8, 6, 2, 5, 4, 8, 3, 7], out=49), E([1, 1], out=1)],
  hidden=[[[4, 3, 2, 1, 4]], [[1, 2, 1]], [[0, 0]], [[2, 3, 10, 5, 7, 8, 9]]],
  reference='''class Solution:
    def maxArea(self, height):
        i, j, best = 0, len(height) - 1, 0
        while i < j:
            best = max(best, (j - i) * min(height[i], height[j]))
            if height[i] < height[j]:
                i += 1
            else:
                j -= 1
        return best
''',
  pattern="Two pointers, move the shorter line", complexity="O(n) time · O(1) space",
  principles=["Start with the widest container: both ends.",
              "The area is limited by the shorter line.",
              "Moving the taller line can only shrink the width without raising the limit — so always move the SHORTER line.",
              "Track the best area seen."],
  diagram=D("array", rows=[["height", [1, 8, 6, 2, 5, 4, 8, 3, 7]]], frames=[
      F("Ends: width 8 × min(1, 7) = 8. Move the shorter (left).", ptr={"height": {"i": 0, "j": 8}}, bad={"height": [0]}),
      F("i = 1: 7 × min(8, 7) = 49 (best).", ptr={"height": {"i": 1, "j": 8}}, ok={"height": [1, 8]}),
      F("Keep moving the shorter side; nothing beats 49.", ptr={"height": {"i": 1, "j": 6}})]),
  gen='''def gen(rng):
    return [[rng.randint(0, 10**4) for _ in range(100000)]]
'''),

P("3Sum", num=15, method="threeSum", sig="nums:int[]", returns="int[][]", compare="unordered_nested",
  statement="""Return all **unique** triplets `[a, b, c]` from `nums` (different indices) with `a + b + c = 0`. The order of triplets and of numbers inside a triplet does not matter.""",
  constraints=["3 ≤ nums.length ≤ 3000", "−10⁵ ≤ nums[i] ≤ 10⁵"],
  examples=[E([-1, 0, 1, 2, -1, -4], out=[[-1, -1, 2], [-1, 0, 1]]), E([0, 1, 1], out=[]), E([0, 0, 0], out=[[0, 0, 0]])],
  hidden=[[[0, 0, 0, 0]], [[-2, 0, 1, 1, 2]], [[1, -1, -1, 0]], [[3, -2, 1, 0]]],
  reference='''class Solution:
    def threeSum(self, nums):
        nums.sort()
        out = []
        for k in range(len(nums) - 2):
            if nums[k] > 0:
                break
            if k and nums[k] == nums[k - 1]:
                continue
            i, j = k + 1, len(nums) - 1
            while i < j:
                s = nums[k] + nums[i] + nums[j]
                if s < 0:
                    i += 1
                elif s > 0:
                    j -= 1
                else:
                    out.append([nums[k], nums[i], nums[j]])
                    i += 1
                    j -= 1
                    while i < j and nums[i] == nums[i - 1]:
                        i += 1
        return out
''',
  pattern="Sort + fix one + two pointers", complexity="O(n²) time · O(1) extra space",
  principles=["Sort the array.",
              "Fix the first number nums[k]; find pairs summing to −nums[k] in the rest with two pointers.",
              "Skip a value of k equal to the previous one, and after a hit skip equal values of i — that removes duplicates.",
              "Stop when nums[k] > 0 (three positives cannot sum to 0)."],
  diagram=D("array", rows=[["sorted", [-4, -1, -1, 0, 1, 2]]], frames=[
      F("k = −4: no pair sums to 4.", ptr={"sorted": {"k": 0, "i": 1, "j": 5}}),
      F("k = −1: −1 + 2 = 1 → triplet [−1, −1, 2].", ptr={"sorted": {"k": 1, "i": 2, "j": 5}}, ok={"sorted": [1, 2, 5]}),
      F("Then [−1, 0, 1]. The second −1 at k = 2 is skipped (duplicate).", ptr={"sorted": {"k": 1, "i": 3, "j": 4}}, ok={"sorted": [1, 3, 4]}, bad={"sorted": [2]})]),
  gen='''def gen(rng):
    return [[rng.randint(-1000, 1000) for _ in range(3000)]]
'''),

# ── Sliding Window ───────────────────────────────────────────────────────────
P("Minimum Size Subarray Sum", num=209, method="minSubArrayLen", sig="target:int, nums:int[]", returns="int",
  statement="""All numbers are positive. Return the minimal length of a **contiguous** subarray whose sum is **≥ target**, or 0 if there is none.""",
  constraints=["1 ≤ target ≤ 10⁹", "1 ≤ nums.length ≤ 10⁵", "1 ≤ nums[i] ≤ 10⁴"],
  examples=[E(7, [2, 3, 1, 2, 4, 3], out=2, note="[4, 3]."), E(4, [1, 4, 4], out=1), E(11, [1, 1, 1, 1, 1, 1, 1, 1], out=0)],
  hidden=[[1, [1]], [3, [1, 1]], [15, [1, 2, 3, 4, 5]], [6, [10, 2, 3]]],
  reference='''class Solution:
    def minSubArrayLen(self, target, nums):
        left = total = 0
        best = float("inf")
        for right, x in enumerate(nums):
            total += x
            while total >= target:
                best = min(best, right - left + 1)
                total -= nums[left]
                left += 1
        return 0 if best == float("inf") else best
''',
  pattern="Variable sliding window", complexity="O(n) time · O(1) space",
  principles=["Grow the window to the right, adding each number to a running sum.",
              "As soon as the sum reaches target, the window is valid: record its length.",
              "Then shrink from the left while it stays valid — looking for a shorter one.",
              "Positive numbers guarantee that shrinking only lowers the sum, so each index moves at most once."],
  diagram=D("array", rows=[["nums", [2, 3, 1, 2, 4, 3]]], frames=[
      F("Window [2,3,1,2] sum 8 ≥ 7 → length 4.", win={"nums": [0, 3]}),
      F("Shrink: [3,1,2,4] 10 → 4, [1,2,4] 7 → 3.", win={"nums": [2, 4]}),
      F("[4,3] sum 7 → length 2 (best).", win={"nums": [4, 5]}, ok={"nums": [4, 5]})]),
  gen='''def gen(rng):
    return [10**6, [rng.randint(1, 10**4) for _ in range(100000)]]
'''),

P("Longest Substring Without Repeating Characters", reuse="lc3",
  principles=["Keep a window with no repeated character and a dict of the last index of each character.",
              "When s[right] was seen inside the window, jump left to one past its previous position.",
              "Update the last index of s[right] and the best length right − left + 1.",
              "Each character is processed once: O(n)."],
  diagram=D("array", rows=[["s", list("abcabcbb")]], frames=[
      F("'abc' has no repeat: length 3.", win={"s": [0, 2]}),
      F("Second 'a': left jumps past the first 'a'.", win={"s": [1, 3]}, bad={"s": [0]}),
      F("The window keeps length ≤ 3 → answer 3.", win={"s": [4, 6]})])),

P("Substring with Concatenation of All Words", num=30, method="findSubstring", sig="s:str, words:str[]", returns="int[]", compare="unordered",
  statement="""All strings in `words` have the **same length**. Return all starting indices of substrings of `s` that are a concatenation of **every word exactly once**, in any order.""",
  constraints=["1 ≤ s.length ≤ 10⁴", "1 ≤ words.length ≤ 5000", "1 ≤ words[i].length ≤ 30"],
  examples=[E("barfoothefoobarman", ["foo", "bar"], out=[0, 9]), E("wordgoodgoodgoodbestword", ["word", "good", "best", "word"], out=[]),
            E("barfoofoobarthefoobarman", ["bar", "foo", "the"], out=[6, 9, 12])],
  hidden=[["a", ["a"]], ["aaa", ["a", "a"]], ["abababab", ["ab", "ba"]], ["lingmindraboofooowingdingbarrwingmonkeypoundcake", ["fooo", "barr", "wing", "ding", "wing"]]],
  reference='''from collections import Counter
class Solution:
    def findSubstring(self, s, words):
        w, k = len(words[0]), len(words)
        need = Counter(words)
        out = []
        for offset in range(w):
            left, have, used = offset, Counter(), 0
            for right in range(offset, len(s) - w + 1, w):
                word = s[right:right + w]
                if word not in need:
                    left, have, used = right + w, Counter(), 0
                    continue
                have[word] += 1
                used += 1
                while have[word] > need[word]:
                    have[s[left:left + w]] -= 1
                    left += w
                    used -= 1
                if used == k:
                    out.append(left)
                    have[s[left:left + w]] -= 1
                    left += w
                    used -= 1
        return out
''',
  pattern="Sliding window of words, one per offset", complexity="O(|s| · w) time · O(k) space",
  principles=["All words have length w, so cut s into w-length chunks starting at offsets 0..w−1.",
              "For each offset slide a window over the chunks with a Counter of the words inside.",
              "An unknown chunk resets the window; a word seen too often shrinks it from the left.",
              "When the window holds exactly k words, record its start and slide one word on."],
  diagram=D("array", rows=[["chunks", ["bar", "foo", "the", "foo", "bar", "man"]]], frames=[
      F("Offset 0: 'bar','foo' = all words → index 0.", win={"chunks": [0, 1]}, ok={"chunks": [0, 1]}),
      F("'the' is not a word → reset after it.", bad={"chunks": [2]}),
      F("'foo','bar' → index 9.", win={"chunks": [3, 4]}, ok={"chunks": [3, 4]})])),

P("Minimum Window Substring", reuse="lc76",
  principles=["Count what t needs; keep 'missing' = number of characters still required.",
              "Extend right; when a needed character enters, decrease missing.",
              "When missing == 0 the window covers t: shrink from the left while it still covers, recording the smallest.",
              "Each pointer moves at most n times → O(|s| + |t|)."],
  diagram=D("array", rows=[["s", list("ADOBECODEBANC")]], frames=[
      F("Grow until A, B, C are inside: 'ADOBEC'.", win={"s": [0, 5]}),
      F("Shrink and grow again …", win={"s": [5, 10]}),
      F("Smallest window 'BANC'.", win={"s": [9, 12]}, ok={"s": [9, 10, 11, 12]})])),

# ── Matrix ───────────────────────────────────────────────────────────────────
P("Valid Sudoku", num=36, method="isValidSudoku", sig="board:str[][]", returns="bool",
  statement="""Check whether a partially filled 9×9 Sudoku board is **valid**: no digit 1–9 repeats in any row, any column or any of the nine 3×3 boxes. Empty cells are `"."`. The board need not be solvable.""",
  constraints=["board is 9 × 9", "cells are '1'–'9' or '.'"],
  examples=[E(SUDOKU_OK, out=True), E(SUDOKU_BAD, out=False, note="Two 8's in the top-left box (and in column 0).")],
  hidden=[[[["."] * 9 for _ in range(9)]],
          [[["1", "1"] + ["."] * 7] + [["."] * 9 for _ in range(8)]],
          [[["2"] + ["."] * 8] + [["."] * 9 for _ in range(7)] + [["2"] + ["."] * 8]],
          [[["3"] + ["."] * 8, [".", "3"] + ["."] * 7] + [["."] * 9 for _ in range(7)]]],
  reference='''class Solution:
    def isValidSudoku(self, board):
        seen = set()
        for r in range(9):
            for c in range(9):
                v = board[r][c]
                if v == ".":
                    continue
                keys = (("row", r, v), ("col", c, v), ("box", r // 3, c // 3, v))
                if any(k in seen for k in keys):
                    return False
                seen.update(keys)
        return True
''',
  pattern="Sets per row, column and box", complexity="O(81) time · O(81) space",
  principles=["Visit every filled cell once.",
              "Record it under three keys: (row, r, v), (col, c, v), (box, r//3, c//3, v).",
              "If any key was already recorded, a digit repeats: return False.",
              "The box index (r // 3, c // 3) groups the 81 cells into nine boxes."],
  diagram=D("grid", grid=[r[:] for r in SUDOKU_BAD[:3]], frames=[
      F("The 8 at (0, 0) is recorded in row 0, column 0 and box (0, 0).", hl=[[0, 0]]),
      F("The 8 at (2, 2) is in the same box (0, 0) → invalid.", bad=[[0, 0], [2, 2]])])),

P("Spiral Matrix", reuse="lc54",
  principles=["Keep four boundaries: top, bottom, left, right.",
              "Walk the top row left → right, then top += 1; the right column top → bottom, then right −= 1.",
              "Then the bottom row right → left and the left column bottom → top, if those rows/columns still exist.",
              "Stop when the boundaries cross."],
  diagram=D("grid", grid=[[1, 2, 3, 4], [5, 6, 7, 8], [9, 10, 11, 12]], frames=[
      F("Top row 1 2 3 4, then the right column 8 12.", path=[[0, 0], [0, 1], [0, 2], [0, 3], [1, 3], [2, 3]]),
      F("Bottom row 11 10 9, left column 5.", path=[[0, 0], [0, 1], [0, 2], [0, 3], [1, 3], [2, 3], [2, 2], [2, 1], [2, 0], [1, 0]]),
      F("Inner row 6 7 → 1 2 3 4 8 12 11 10 9 5 6 7.", path=[[0, 0], [0, 1], [0, 2], [0, 3], [1, 3], [2, 3], [2, 2], [2, 1], [2, 0], [1, 0], [1, 1], [1, 2]])])),

P("Rotate Image", num=48, method="rotate", sig="matrix:int[][]", returns="void", inplace=0,
  statement="""Rotate the n×n `matrix` by 90° **clockwise**, in place.""",
  constraints=["1 ≤ n ≤ 20", "−1000 ≤ matrix[i][j] ≤ 1000"],
  examples=[E([[1, 2, 3], [4, 5, 6], [7, 8, 9]], out=[[7, 4, 1], [8, 5, 2], [9, 6, 3]]),
            E([[5, 1, 9, 11], [2, 4, 8, 10], [13, 3, 6, 7], [15, 14, 12, 16]], out=[[15, 13, 2, 5], [14, 3, 4, 1], [12, 6, 8, 9], [16, 7, 10, 11]])],
  hidden=[[[[1]]], [[[1, 2], [3, 4]]], [[[i * 5 + j for j in range(5)] for i in range(5)]]],
  reference='''class Solution:
    def rotate(self, matrix):
        n = len(matrix)
        for i in range(n):
            for j in range(i + 1, n):
                matrix[i][j], matrix[j][i] = matrix[j][i], matrix[i][j]
        for row in matrix:
            row.reverse()
''',
  pattern="Transpose + reverse rows", complexity="O(n²) time · O(1) space",
  principles=["A clockwise rotation = transpose (swap matrix[i][j] with matrix[j][i]) followed by reversing every row.",
              "Transpose only the upper triangle (j > i), or every pair is swapped twice.",
              "Counter-clockwise would be transpose + reverse each column.",
              "Everything happens in place."],
  diagram=D("grid", grid=[[1, 2, 3], [4, 5, 6], [7, 8, 9]], frames=[
      F("Start.", hl=[[0, 0], [1, 1], [2, 2]]),
      F("Transpose: rows become columns.", set=[[0, 1, 4], [0, 2, 7], [1, 0, 2], [1, 2, 8], [2, 0, 3], [2, 1, 6]], hl=[[0, 1], [0, 2], [1, 2]]),
      F("Reverse each row: 7 4 1 / 8 5 2 / 9 6 3.", set=[[0, 0, 7], [0, 1, 4], [0, 2, 1], [1, 0, 8], [1, 1, 5], [1, 2, 2], [2, 0, 9], [2, 1, 6], [2, 2, 3]], ok=[[0, 0], [0, 1], [0, 2]])])),

P("Set Matrix Zeroes", num=73, method="setZeroes", sig="matrix:int[][]", returns="void", inplace=0,
  statement="""If an element is 0, set its **entire row and column** to 0, in place. Follow-up: O(1) extra space.""",
  constraints=["1 ≤ m, n ≤ 200", "−2³¹ ≤ matrix[i][j] ≤ 2³¹ − 1"],
  examples=[E([[1, 1, 1], [1, 0, 1], [1, 1, 1]], out=[[1, 0, 1], [0, 0, 0], [1, 0, 1]]),
            E([[0, 1, 2, 0], [3, 4, 5, 2], [1, 3, 1, 5]], out=[[0, 0, 0, 0], [0, 4, 5, 0], [0, 3, 1, 0]])],
  hidden=[[[[0]]], [[[1]]], [[[1, 0]]], [[[1], [0], [3]]], [[[1, 2, 3], [4, 0, 6], [7, 8, 0]]]],
  reference='''class Solution:
    def setZeroes(self, matrix):
        m, n = len(matrix), len(matrix[0])
        first_row = any(v == 0 for v in matrix[0])
        first_col = any(matrix[r][0] == 0 for r in range(m))
        for r in range(1, m):
            for c in range(1, n):
                if matrix[r][c] == 0:
                    matrix[r][0] = matrix[0][c] = 0
        for r in range(1, m):
            for c in range(1, n):
                if matrix[r][0] == 0 or matrix[0][c] == 0:
                    matrix[r][c] = 0
        if first_row:
            for c in range(n):
                matrix[0][c] = 0
        if first_col:
            for r in range(m):
                matrix[r][0] = 0
''',
  pattern="First row/column as markers", complexity="O(m·n) time · O(1) space",
  principles=["Zeroing immediately would destroy information — mark first, zero later.",
              "Use row 0 and column 0 as marker arrays: matrix[r][0] = 0 means 'zero row r', matrix[0][c] = 0 means 'zero column c'.",
              "Remember separately whether row 0 / column 0 themselves contained a zero.",
              "Zero the inner cells from the markers, then row 0 and column 0 last."],
  diagram=D("grid", grid=[[0, 1, 2, 0], [3, 4, 5, 2], [1, 3, 1, 5]], frames=[
      F("Zeros at (0,0) and (0,3) — both in the first row, so remember first_row = True.", bad=[[0, 0], [0, 3]]),
      F("Inner cells: columns 0 and 3 are marked.", set=[[1, 0, 0], [2, 0, 0], [1, 3, 0], [2, 3, 0]], hl=[[1, 0], [2, 0], [1, 3], [2, 3]]),
      F("Finally zero row 0.", set=[[0, 1, 0], [0, 2, 0], [1, 0, 0], [2, 0, 0], [1, 3, 0], [2, 3, 0]], ok=[[0, 0], [0, 1], [0, 2], [0, 3]])])),

P("Game of Life", num=289, method="gameOfLife", sig="board:int[][]", returns="void", inplace=0,
  statement="""Each cell is live (1) or dead (0) and has 8 neighbours. Compute the next state **in place**, all cells at once:

* a live cell with < 2 or > 3 live neighbours dies; with 2 or 3 it lives;
* a dead cell with exactly 3 live neighbours becomes live.""",
  constraints=["1 ≤ m, n ≤ 25"],
  examples=[E([[0, 1, 0], [0, 0, 1], [1, 1, 1], [0, 0, 0]], out=[[0, 0, 0], [1, 0, 1], [0, 1, 1], [0, 1, 0]]),
            E([[1, 1], [1, 0]], out=[[1, 1], [1, 1]])],
  hidden=[[[[1]]], [[[0]]], [[[1, 1, 1]]], [[[0, 1, 0], [0, 1, 0], [0, 1, 0]]]],
  reference='''class Solution:
    def gameOfLife(self, board):
        m, n = len(board), len(board[0])
        for r in range(m):
            for c in range(n):
                live = 0
                for dr in (-1, 0, 1):
                    for dc in (-1, 0, 1):
                        if (dr or dc) and 0 <= r + dr < m and 0 <= c + dc < n:
                            live += board[r + dr][c + dc] & 1
                if board[r][c] & 1 and live in (2, 3):
                    board[r][c] |= 2
                if not board[r][c] & 1 and live == 3:
                    board[r][c] |= 2
        for r in range(m):
            for c in range(n):
                board[r][c] >>= 1
''',
  pattern="Encode old and new state in one cell", complexity="O(m·n) time · O(1) space",
  principles=["All cells change at the same time, so you must read the OLD state while writing the new one.",
              "Store the new state in bit 1 and keep the old state in bit 0: old = cell & 1.",
              "Count live neighbours with & 1; set bit 1 when the cell lives in the next generation.",
              "A final pass shifts every cell right by one bit."],
  diagram=D("grid", grid=[[0, 1, 0], [0, 0, 1], [1, 1, 1], [0, 0, 0]], frames=[
      F("(1, 0) is dead with 3 live neighbours → becomes live.", hl=[[1, 0]], ok=[[0, 1], [2, 0], [2, 1]]),
      F("(0, 1) is live with 1 neighbour → dies.", bad=[[0, 1]]),
      F("Next generation.", set=[[0, 0, 0], [0, 1, 0], [0, 2, 0], [1, 0, 1], [1, 1, 0], [1, 2, 1], [2, 0, 0], [2, 1, 1], [2, 2, 1], [3, 0, 0], [3, 1, 1], [3, 2, 0]], ok=[[1, 0], [1, 2], [2, 1], [2, 2], [3, 1]])])),
]
