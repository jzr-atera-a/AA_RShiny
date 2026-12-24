from _h import P, E, F, D

PROBLEMS = [

# ── Bit Manipulation ─────────────────────────────────────────────────────────
P("Add Binary", num=67, method="addBinary", sig="a:str, b:str", returns="str",
  statement="""Return the sum of two binary strings as a binary string.""",
  constraints=["1 ≤ lengths ≤ 10⁴", "no leading zeros except '0' itself"],
  examples=[E("11", "1", out="100"), E("1010", "1011", out="10101")],
  hidden=[["0", "0"], ["1", "1"], ["1111", "1"], ["100", "110010"]],
  reference='''class Solution:
    def addBinary(self, a, b):
        i, j, carry, out = len(a) - 1, len(b) - 1, 0, []
        while i >= 0 or j >= 0 or carry:
            s = carry
            if i >= 0:
                s += ord(a[i]) - 48
                i -= 1
            if j >= 0:
                s += ord(b[j]) - 48
                j -= 1
            out.append(str(s & 1))
            carry = s >> 1
        return "".join(reversed(out))
''',
  pattern="Column addition with carry", complexity="O(max(m, n))",
  principles=["Add from the rightmost digits, like on paper.",
              "digit = (a_i + b_j + carry) & 1, carry = sum >> 1.",
              "Continue while either string has digits or a carry remains.",
              "Collect digits in a list and reverse at the end."],
  diagram=D("bits", width=5, frames=[
      F("a = 1010, b = 1011.", rows=[["a", 10], ["b", 11]]),
      F("Column by column with carries: 10101.", rows=[["a", 10], ["b", 11], ["sum", 21]])]),
  gen='''def gen(rng):
    return ["1" + "".join(rng.choice("01") for _ in range(9999)), "1" + "".join(rng.choice("01") for _ in range(9999))]
'''),

P("Reverse Bits", num=190, method="reverseBits", sig="n:int", returns="int",
  statement="""Reverse the bits of a 32-bit unsigned integer `n` and return the result (as an unsigned integer).""",
  constraints=["0 ≤ n < 2³²"],
  examples=[E(43261596, out=964176192), E(4294967293, out=3221225471)],
  hidden=[[0], [1], [2147483648], [4294967295]],
  reference='''class Solution:
    def reverseBits(self, n):
        out = 0
        for _ in range(32):
            out = (out << 1) | (n & 1)
            n >>= 1
        return out
''',
  pattern="Shift out, shift in", complexity="O(32)",
  principles=["Take the lowest bit of n with n & 1.",
              "Shift the result left and put that bit in: out = (out << 1) | bit.",
              "Shift n right; repeat exactly 32 times (leading zeros matter).",
              "Follow-up for many calls: reverse byte by byte with a 256-entry table."],
  diagram=D("bits", width=8, frames=[
      F("8-bit illustration: 00000110.", rows=[["n", 6]]),
      F("Bits taken from the right, pushed in from the right of out: 01100000.", rows=[["n", 6], ["reversed", 96]])])),

P("Number of 1 Bits", num=191, method="hammingWeight", sig="n:int", returns="int",
  statement="""Return the number of set bits (1s) in the binary representation of the positive integer `n`.""",
  constraints=["1 ≤ n ≤ 2³¹ − 1"],
  examples=[E(11, out=3), E(128, out=1), E(2147483645, out=30)],
  hidden=[[1], [2], [255], [2147483647]],
  reference='''class Solution:
    def hammingWeight(self, n):
        c = 0
        while n:
            n &= n - 1
            c += 1
        return c
''',
  pattern="n & (n − 1) clears the lowest 1", complexity="O(number of 1 bits)",
  principles=["n − 1 flips the lowest set bit and all zeros below it.",
              "So n & (n − 1) removes exactly the lowest 1.",
              "Count how many times you can do that before n becomes 0.",
              "(bin(n).count('1') also works in Python.)"],
  diagram=D("bits", width=4, frames=[
      F("n = 1011.", rows=[["n", 11]]),
      F("1011 & 1010 = 1010; 1010 & 1001 = 1000; 1000 & 0111 = 0 → 3 ones.", rows=[["n", 11], ["step 1", 10], ["step 2", 8], ["step 3", 0]])])),

P("Single Number", num=136, method="singleNumber", sig="nums:int[]", returns="int",
  statement="""Every element appears twice except one. Find it in O(n) time and O(1) extra space.""",
  constraints=["1 ≤ n ≤ 3·10⁴"],
  examples=[E([2, 2, 1], out=1), E([4, 1, 2, 1, 2], out=4), E([1], out=1)],
  hidden=[[[-1, -1, -2]], [[0, 5, 5]], [[7, 3, 7]]],
  reference='''class Solution:
    def singleNumber(self, nums):
        x = 0
        for v in nums:
            x ^= v
        return x
''',
  pattern="XOR cancels pairs", complexity="O(n) time · O(1) space",
  principles=["a ^ a = 0 and a ^ 0 = a, and XOR is commutative.",
              "XOR all numbers: every pair cancels.",
              "What remains is the single number.",
              "No extra memory needed."],
  diagram=D("bits", width=3, frames=[
      F("4 ^ 1 ^ 2 ^ 1 ^ 2", rows=[["4", 4], ["1", 1], ["2", 2]]),
      F("The pairs cancel → 100 = 4.", rows=[["result", 4]])]),
  gen='''def gen(rng):
    vals = rng.sample(range(-3 * 10**4, 3 * 10**4), 15000)
    nums = vals + vals[1:]
    rng.shuffle(nums)
    return [nums]
'''),

P("Single Number II", num=137, method="singleNumber", sig="nums:int[]", returns="int",
  statement="""Every element appears **three times** except one, which appears once. Find it in O(n) time and O(1) extra space.""",
  constraints=["1 ≤ n ≤ 3·10⁴", "−2³¹ ≤ nums[i] ≤ 2³¹ − 1"],
  examples=[E([2, 2, 3, 2], out=3), E([0, 1, 0, 1, 0, 1, 99], out=99)],
  hidden=[[[1]], [[-2, -2, 1, 1, 4, 1, 4, 4, -4, -2]], [[-2147483648, 5, 5, 5]]],
  reference='''class Solution:
    def singleNumber(self, nums):
        ones = twos = 0
        for x in nums:
            ones = (ones ^ x) & ~twos
            twos = (twos ^ x) & ~ones
        return ones
''',
  pattern="Count each bit modulo 3", complexity="O(n) time · O(1) space",
  principles=["For each bit position, the bits of numbers appearing three times add up to a multiple of 3.",
              "So (count of 1s at that position) % 3 is the bit of the single number.",
              "Compact version: two masks ones/twos act as a counter mod 3 for all 32 bits at once.",
              "Python ints are unbounded; the two-mask version handles negatives naturally."],
  diagram=D("bits", width=2, frames=[
      F("[2, 2, 3, 2]: column counts are bit1: 4, bit0: 1.", rows=[["2", 2], ["2", 2], ["3", 3], ["2", 2]]),
      F("Counts mod 3: bit1 = 1, bit0 = 1 → 3.", rows=[["result", 3]])])),

P("Bitwise AND of Numbers Range", num=201, method="rangeBitwiseAnd", sig="left:int, right:int", returns="int",
  statement="""Return the bitwise AND of all numbers in the range [left, right].""",
  constraints=["0 ≤ left ≤ right ≤ 2³¹ − 1"],
  examples=[E(5, 7, out=4), E(0, 0, out=0), E(1, 2147483647, out=0)],
  hidden=[[1, 1], [6, 7], [8, 15], [2147483646, 2147483647]],
  reference='''class Solution:
    def rangeBitwiseAnd(self, left, right):
        shift = 0
        while left != right:
            left >>= 1
            right >>= 1
            shift += 1
        return left << shift
''',
  pattern="Common binary prefix", complexity="O(32)",
  principles=["Any bit that changes somewhere between left and right becomes 0 in the AND.",
              "The bits that never change are exactly the common prefix of left and right.",
              "Shift both right until they are equal, counting the shifts.",
              "Shift the common prefix back left."],
  diagram=D("bits", width=3, frames=[
      F("5 = 101, 7 = 111.", rows=[["left", 5], ["right", 7]]),
      F("Common prefix '1', then zeros → 100 = 4.", rows=[["left", 5], ["right", 7], ["AND", 4]])])),

# ── Math ─────────────────────────────────────────────────────────────────────
P("Palindrome Number", num=9, method="isPalindrome", sig="x:int", returns="bool",
  statement="""Return `true` if the integer `x` reads the same backwards (negative numbers are not palindromes). Try without converting to a string.""",
  constraints=["−2³¹ ≤ x ≤ 2³¹ − 1"],
  examples=[E(121, out=True), E(-121, out=False), E(10, out=False)],
  hidden=[[0], [1221], [12321], [1000021], [7]],
  reference='''class Solution:
    def isPalindrome(self, x):
        if x < 0 or (x % 10 == 0 and x != 0):
            return False
        rev = 0
        while x > rev:
            rev = rev * 10 + x % 10
            x //= 10
        return x == rev or x == rev // 10
''',
  pattern="Reverse half of the digits", complexity="O(log x)",
  principles=["Negative numbers and numbers ending in 0 (except 0) are never palindromes.",
              "Pop digits from the end (x % 10) and push them onto rev until rev ≥ the remaining x.",
              "Even length: x == rev. Odd length: x == rev // 10 (drop the middle digit).",
              "Only half the digits are reversed, so no overflow concerns."],
  diagram=D("array", rows=[["x", [1, 2, 3, 2, 1]]], frames=[
      F("rev = 1, x = 1232 → rev = 12, x = 123.", hl={"x": [3, 4]}),
      F("rev = 123, x = 12 → x == rev // 10 → true.", ok={"x": [0, 1, 2, 3, 4]})])),

P("Plus One", num=66, method="plusOne", sig="digits:int[]", returns="int[]",
  statement="""`digits` represents a non-negative integer, most significant digit first. Add one and return the digits.""",
  constraints=["1 ≤ digits.length ≤ 100"],
  examples=[E([1, 2, 3], out=[1, 2, 4]), E([4, 3, 2, 1], out=[4, 3, 2, 2]), E([9], out=[1, 0])],
  hidden=[[[0]], [[9, 9, 9]], [[1, 9, 9]], [[8, 9]]],
  reference='''class Solution:
    def plusOne(self, digits):
        for i in range(len(digits) - 1, -1, -1):
            if digits[i] < 9:
                digits[i] += 1
                return digits
            digits[i] = 0
        return [1] + digits
''',
  pattern="Carry from the end", complexity="O(n)",
  principles=["Walk from the last digit.",
              "A digit below 9 just increases by one — done.",
              "A 9 becomes 0 and the carry moves left.",
              "If every digit was 9, prepend a 1."],
  diagram=D("array", rows=[["digits", [1, 9, 9]]], frames=[
      F("9 → 0, carry.", bad={"digits": [2]}, set={"digits": {"2": 0}}),
      F("9 → 0, carry; 1 → 2 → [2, 0, 0].", set={"digits": {"0": 2, "1": 0, "2": 0}}, ok={"digits": [0]})])),

P("Factorial Trailing Zeroes", num=172, method="trailingZeroes", sig="n:int", returns="int",
  statement="""Return the number of trailing zeros of n!.""",
  constraints=["0 ≤ n ≤ 10⁴"],
  examples=[E(3, out=0), E(5, out=1), E(0, out=0)],
  hidden=[[10], [25], [100], [10000]],
  reference='''class Solution:
    def trailingZeroes(self, n):
        count = 0
        while n:
            n //= 5
            count += n
        return count
''',
  pattern="Count factors of 5", complexity="O(log n)",
  principles=["Each trailing zero comes from a factor 10 = 2 × 5.",
              "There are always more 2s than 5s, so count the 5s.",
              "Multiples of 5 give one, of 25 one more, of 125 another …",
              "Answer = n//5 + n//25 + n//125 + …"],
  diagram=D("array", rows=[["multiples of 5 ≤ 25", [5, 10, 15, 20, 25]], ["factors of 5", [1, 1, 1, 1, 2]]], frames=[
      F("25! : 25 // 5 = 5 multiples of 5.", hl={"multiples of 5 ≤ 25": [0, 1, 2, 3, 4]}),
      F("25 // 25 = 1 extra → 6 zeros.", ok={"factors of 5": [4]})])),

P("Sqrt(x)", num=69, method="mySqrt", sig="x:int", returns="int",
  statement="""Return the square root of `x` rounded down, without `pow`, `**` or `sqrt`.""",
  constraints=["0 ≤ x ≤ 2³¹ − 1"],
  examples=[E(4, out=2), E(8, out=2, note="√8 ≈ 2.83.")],
  hidden=[[0], [1], [2], [2147395599], [2147483647]],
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
  pattern="Binary search on the answer", complexity="O(log x)",
  principles=["We want the largest r with r² ≤ x.",
              "That condition is True … True False … False over r: binary search.",
              "Use the upper middle (lo + hi + 1) // 2 when setting lo = mid, or the loop never ends.",
              "Newton's method converges even faster."],
  diagram=D("array", rows=[["r", [0, 1, 2, 3, 4, 5, 6, 7, 8]], ["r² ≤ 8", ["✓", "✓", "✓", "✗", "✗", "✗", "✗", "✗", "✗"]]], frames=[
      F("mid = 4: 16 > 8 → hi = 3.", ptr={"r": {"mid": 4}}, bad={"r": [4]}),
      F("mid = 2: 4 ≤ 8 → lo = 2; mid = 3: 9 > 8 → hi = 2. Answer 2.", ok={"r": [2]})])),

P("Pow(x, n)", reuse="lc50",
  principles=["x^n = (x^(n/2))² — halve the exponent each step.",
              "Iteratively: while n > 0, if the lowest bit of n is 1 multiply the result by x; then x *= x and n >>= 1.",
              "Negative n: compute (1/x)^(−n).",
              "O(log n) multiplications instead of n."],
  diagram=D("bits", width=4, frames=[
      F("n = 10 = 1010: x^10 = x^8 · x^2.", rows=[["n", 10]]),
      F("Square x each step: x, x², x⁴, x⁸; multiply in the ones of n.", rows=[["n", 10], ["used", 10]])])),

P("Max Points on a Line", num=149, method="maxPoints", sig="points:int[][]", returns="int",
  statement="""Return the maximum number of the given (distinct) points that lie on the same straight line.""",
  constraints=["1 ≤ points.length ≤ 300", "all points are unique"],
  examples=[E([[1, 1], [2, 2], [3, 3]], out=3), E([[1, 1], [3, 2], [5, 3], [4, 1], [2, 3], [1, 4]], out=4)],
  hidden=[[[[0, 0]]], [[[0, 0], [1, 1]]], [[[0, 0], [0, 1], [0, 2], [1, 0]]], [[[1, 0], [2, 0], [3, 0], [0, 5], [0, 6]]]],
  reference='''from math import gcd
from collections import Counter
class Solution:
    def maxPoints(self, points):
        best = 1
        for i, (x1, y1) in enumerate(points):
            slopes = Counter()
            for x2, y2 in points[i + 1:]:
                dx, dy = x2 - x1, y2 - y1
                g = gcd(dx, dy)
                dx, dy = dx // g, dy // g
                if dx < 0 or (dx == 0 and dy < 0):
                    dx, dy = -dx, -dy
                slopes[(dx, dy)] += 1
            if slopes:
                best = max(best, 1 + max(slopes.values()))
        return best
''',
  pattern="Slopes from each anchor point", complexity="O(n²)",
  principles=["Fix an anchor point; every line through it is identified by its slope.",
              "Represent the slope exactly as a reduced pair (dx/g, dy/g) with a fixed sign — no floats.",
              "Count points per slope; the anchor plus the largest count is a candidate.",
              "Repeat for each anchor (only later points are needed)."],
  diagram=D("grid", grid=[["", "", "", "", ""], ["x", "", "x", "", ""], ["", "", "", "", "x"], ["x", "", "", "x", ""], ["", "", "", "", ""]], frames=[
      F("Anchor (1, 4) and slope (1, −1): (2, 3), (3, 2), (4, 1) are on it.", ok=[[1, 0], [1, 2], [2, 4], [3, 3]]),
      F("4 points on one line.", ok=[[1, 0], [1, 2], [2, 4], [3, 3]])])),

# ── 1D DP ────────────────────────────────────────────────────────────────────
P("Climbing Stairs", num=70, method="climbStairs", sig="n:int", returns="int",
  statement="""You climb 1 or 2 steps at a time. In how many distinct ways can you reach the top of `n` steps?""",
  constraints=["1 ≤ n ≤ 45"],
  examples=[E(2, out=2), E(3, out=3)],
  hidden=[[1], [5], [10], [45]],
  reference='''class Solution:
    def climbStairs(self, n):
        a, b = 1, 1
        for _ in range(n):
            a, b = b, a + b
        return a
''',
  pattern="Fibonacci", complexity="O(n) time · O(1) space",
  principles=["The last move to step n is either from n − 1 or from n − 2.",
              "So ways(n) = ways(n − 1) + ways(n − 2) with ways(0) = ways(1) = 1.",
              "Only the last two values are needed.",
              "Memoised recursion would work too; plain recursion is exponential."],
  diagram=D("array", rows=[["n", [0, 1, 2, 3, 4, 5]], ["ways", [1, 1, 2, 3, 5, 8]]], frames=[
      F("ways(2) = ways(1) + ways(0) = 2.", hl={"ways": [0, 1]}, ok={"ways": [2]}),
      F("ways(5) = 5 + 3 = 8.", hl={"ways": [3, 4]}, ok={"ways": [5]})])),

P("House Robber", num=198, method="rob", sig="nums:int[]", returns="int",
  statement="""Houses in a row hold `nums[i]` money. You cannot rob two **adjacent** houses. Return the maximum amount you can rob.""",
  constraints=["1 ≤ n ≤ 100", "0 ≤ nums[i] ≤ 400"],
  examples=[E([1, 2, 3, 1], out=4), E([2, 7, 9, 3, 1], out=12)],
  hidden=[[[5]], [[2, 1]], [[2, 1, 1, 2]], [[0, 0, 0]], [[400] * 100]],
  reference='''class Solution:
    def rob(self, nums):
        take, skip = 0, 0
        for x in nums:
            take, skip = skip + x, max(take, skip)
        return max(take, skip)
''',
  pattern="Take or skip", complexity="O(n) time · O(1) space",
  principles=["dp[i] = best for the first i houses.",
              "Either skip house i (dp[i−1]) or rob it (dp[i−2] + nums[i]).",
              "dp[i] = max(dp[i−1], dp[i−2] + nums[i]).",
              "Two variables (best with / without the previous house) are enough."],
  diagram=D("array", rows=[["nums", [2, 7, 9, 3, 1]], ["best", [2, 7, 11, 11, 12]]], frames=[
      F("best(2) = max(7, 2 + 9) = 11.", hl={"best": [0, 1]}, ok={"best": [2]}),
      F("best(4) = max(11, 11 + 1) = 12 (houses 2, 9, 1).", ok={"nums": [0, 2, 4], "best": [4]})])),

P("Word Break", reuse="lc139",
  principles=["dp[i] = True if s[:i] can be split into dictionary words.",
              "dp[0] = True (empty prefix).",
              "dp[i] is True if some j < i has dp[j] True and s[j:i] is a word.",
              "Limit j to i − (longest word length) for speed; answer dp[n]."],
  diagram=D("array", rows=[["s", list("leetcode")], ["dp", ["T", "F", "F", "F", "T", "F", "F", "F"]]], frames=[
      F("dp[4]: 'leet' is a word.", ok={"s": [0, 1, 2, 3]}),
      F("dp[8]: dp[4] and 'code' → true.", ok={"s": [4, 5, 6, 7]})])),

P("Coin Change", reuse="lc322",
  principles=["dp[a] = fewest coins to make amount a; dp[0] = 0, everything else ∞.",
              "For each amount a and coin c ≤ a: dp[a] = min(dp[a], dp[a − c] + 1).",
              "Unbounded coins → loop amounts upward.",
              "dp[amount] still ∞ → −1."],
  diagram=D("array", rows=[["amount", [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]], ["dp", [0, 1, 1, 2, 2, 1, 2, 2, 3, 3, 2, 3]]], frames=[
      F("Coins [1, 2, 5]: dp[5] = 1 (one 5).", ok={"dp": [5]}),
      F("dp[11] = dp[10] + 1 = 3 (5 + 5 + 1).", hl={"dp": [10]}, ok={"dp": [11]})])),

P("Longest Increasing Subsequence", num=300, method="lengthOfLIS", sig="nums:int[]", returns="int",
  statement="""Return the length of the longest **strictly increasing** subsequence. Try O(n log n).""",
  constraints=["1 ≤ n ≤ 2500"],
  examples=[E([10, 9, 2, 5, 3, 7, 101, 18], out=4), E([0, 1, 0, 3, 2, 3], out=4), E([7, 7, 7, 7], out=1)],
  hidden=[[[1]], [[5, 4, 3]], [[1, 3, 6, 7, 9, 4, 10, 5, 6]], [[4, 10, 4, 3, 8, 9]]],
  reference='''from bisect import bisect_left
class Solution:
    def lengthOfLIS(self, nums):
        tails = []
        for x in nums:
            i = bisect_left(tails, x)
            if i == len(tails):
                tails.append(x)
            else:
                tails[i] = x
        return len(tails)
''',
  pattern="Patience sorting (tails + binary search)", complexity="O(n log n)",
  principles=["O(n²) DP: dp[i] = 1 + max(dp[j]) over j < i with nums[j] < nums[i].",
              "Faster: tails[k] = the smallest possible tail of an increasing subsequence of length k + 1.",
              "For each x, binary search the first tail ≥ x and replace it (or append if x is larger than all).",
              "len(tails) is the answer (tails itself is not necessarily a valid subsequence)."],
  diagram=D("array", rows=[["nums", [10, 9, 2, 5, 3, 7, 101, 18]], ["tails", [2, 3, 7, 18, "", "", "", ""]]], frames=[
      F("10 → 9 → 2 replace the first tail.", hl={"nums": [0, 1, 2]}),
      F("5 appends, 3 replaces 5, 7 appends.", hl={"nums": [3, 4, 5]}),
      F("101 appends, 18 replaces 101 → length 4.", ok={"tails": [0, 1, 2, 3]})]),
  gen='''def gen(rng):
    return [[rng.randint(-10**4, 10**4) for _ in range(2500)]]
'''),

# ── Multidimensional DP ──────────────────────────────────────────────────────
P("Triangle", num=120, method="minimumTotal", sig="triangle:int[][]", returns="int",
  statement="""Return the minimum path sum from top to bottom of the triangle; from index `i` you may move to index `i` or `i + 1` on the next row.""",
  constraints=["1 ≤ rows ≤ 200"],
  examples=[E([[2], [3, 4], [6, 5, 7], [4, 1, 8, 3]], out=11, note="2 + 3 + 5 + 1."), E([[-10]], out=-10)],
  hidden=[[[[1], [2, 3]]], [[[-1], [2, 3], [1, -1, -3]]], [[[1], [-5, -2], [3, 6, 1], [-1, 2, 4, -3]]]],
  reference='''class Solution:
    def minimumTotal(self, triangle):
        dp = list(triangle[-1])
        for row in reversed(triangle[:-1]):
            for i, v in enumerate(row):
                dp[i] = v + min(dp[i], dp[i + 1])
        return dp[0]
''',
  pattern="Bottom-up DP", complexity="O(n²) time · O(n) space",
  principles=["Work from the bottom row up.",
              "dp[i] = best path from this cell down = value + min(dp[i], dp[i + 1]) of the row below.",
              "Reuse one array the size of the bottom row.",
              "The top cell's dp is the answer — no special cases at the edges."],
  diagram=D("grid", grid=[[2, "", "", ""], [3, 4, "", ""], [6, 5, 7, ""], [4, 1, 8, 3]], frames=[
      F("Row 2 from the bottom: 6+1 = 7, 5+1 = 6, 7+3 = 10.", set=[[2, 0, 7], [2, 1, 6], [2, 2, 10]], hl=[[2, 0], [2, 1], [2, 2]]),
      F("Row 1: 3+6 = 9, 4+6 = 10. Top: 2+9 = 11.", set=[[2, 0, 7], [2, 1, 6], [2, 2, 10], [1, 0, 9], [1, 1, 10], [0, 0, 11]], ok=[[0, 0], [1, 0], [2, 1], [3, 1]])]),
  gen='''def gen(rng):
    return [[[rng.randint(-10**4, 10**4) for _ in range(r + 1)] for r in range(200)]]
'''),

P("Minimum Path Sum", num=64, method="minPathSum", sig="grid:int[][]", returns="int",
  statement="""Find a path from the top-left to the bottom-right of the grid, moving only right or down, that minimises the sum of the numbers on it.""",
  constraints=["1 ≤ m, n ≤ 200", "0 ≤ grid[i][j] ≤ 200"],
  examples=[E([[1, 3, 1], [1, 5, 1], [4, 2, 1]], out=7), E([[1, 2, 3], [4, 5, 6]], out=12)],
  hidden=[[[[5]]], [[[1, 2]]], [[[1], [2]]], [[[1, 9, 1, 1], [1, 9, 1, 9], [1, 1, 1, 1]]]],
  reference='''class Solution:
    def minPathSum(self, grid):
        n = len(grid[0])
        dp = [float("inf")] * (n + 1)
        dp[1] = 0
        for row in grid:
            for c in range(n):
                dp[c + 1] = row[c] + min(dp[c], dp[c + 1])
        return dp[n]
''',
  pattern="Grid DP (top / left)", complexity="O(m·n) time · O(n) space",
  principles=["dp[r][c] = grid[r][c] + min(dp[r−1][c], dp[r][c−1]).",
              "The first row can only come from the left, the first column only from above.",
              "A rolling row with a padded ∞ at index 0 handles both edges.",
              "Answer: the bottom-right cell."],
  diagram=D("grid", grid=[[1, 3, 1], [1, 5, 1], [4, 2, 1]], frames=[
      F("First row 1, 4, 5; first column 1, 2, 6.", set=[[0, 1, 4], [0, 2, 5], [1, 0, 2], [2, 0, 6]]),
      F("Inner cells: 7, 6, then 8, 7 → answer 7.", set=[[0, 1, 4], [0, 2, 5], [1, 0, 2], [2, 0, 6], [1, 1, 7], [1, 2, 6], [2, 1, 8], [2, 2, 7]], path=[[0, 0], [0, 1], [0, 2], [1, 2], [2, 2]])]),
  gen='''def gen(rng):
    return [[[rng.randint(0, 200) for _ in range(200)] for _ in range(200)]]
'''),

P("Unique Paths II", num=63, method="uniquePathsWithObstacles", sig="obstacleGrid:int[][]", returns="int",
  statement="""A robot moves only right or down from the top-left to the bottom-right of the grid. Cells with 1 are obstacles. Return the number of unique paths.""",
  constraints=["1 ≤ m, n ≤ 100"],
  examples=[E([[0, 0, 0], [0, 1, 0], [0, 0, 0]], out=2), E([[0, 1], [0, 0]], out=1)],
  hidden=[[[[1]]], [[[0]]], [[[0, 0], [0, 1]]], [[[0, 0, 0, 0], [0, 1, 0, 0], [0, 0, 0, 1], [0, 0, 0, 0]]]],
  reference='''class Solution:
    def uniquePathsWithObstacles(self, obstacleGrid):
        n = len(obstacleGrid[0])
        dp = [0] * n
        dp[0] = 1
        for row in obstacleGrid:
            for c in range(n):
                if row[c]:
                    dp[c] = 0
                elif c:
                    dp[c] += dp[c - 1]
        return dp[-1]
''',
  pattern="Grid DP with blocked cells", complexity="O(m·n) time · O(n) space",
  principles=["paths[r][c] = paths from above + paths from the left.",
              "An obstacle cell has 0 paths.",
              "Start with 1 path at the start cell (0 if it is blocked).",
              "A rolling row: dp[c] already holds 'from above'; add dp[c − 1] for 'from the left'."],
  diagram=D("grid", grid=[[1, 1, 1], [1, "■", 1], [1, 1, 2]], frames=[
      F("First row and column: 1 path each.", hl=[[0, 0], [0, 1], [0, 2], [1, 0], [2, 0]]),
      F("The obstacle has 0; (2, 2) = 1 + 1 = 2.", bad=[[1, 1]], ok=[[2, 2]])])),

P("Longest Palindromic Substring", num=5, method="longestPalindrome", sig="s:str", returns="str", compare="custom",
  statement="""Return the longest palindromic substring of `s` (any one if there are several of the same length).""",
  constraints=["1 ≤ s.length ≤ 1000"],
  examples=[E("babad", out="bab", note="'aba' is also accepted."), E("cbbd", out="bb")],
  hidden=[["a"], ["ac"], ["aaaa"], ["forgeeksskeegfor"], ["abacdfgdcaba"]],
  reference='''class Solution:
    def longestPalindrome(self, s):
        best = s[0]
        for c in range(len(s)):
            for lo, hi in ((c, c), (c, c + 1)):
                while lo >= 0 and hi < len(s) and s[lo] == s[hi]:
                    lo -= 1
                    hi += 1
                if hi - lo - 1 > len(best):
                    best = s[lo + 1:hi]
        return best

def check(args, got, expected):
    s = args[0]
    return isinstance(got, str) and len(got) == len(expected) and got == got[::-1] and got in s
''',
  pattern="Expand around each centre", complexity="O(n²) time · O(1) space",
  principles=["Every palindrome has a centre: a character (odd length) or a gap between two characters (even).",
              "Expand from each of the 2n − 1 centres while both ends match.",
              "Keep the longest.",
              "(DP table dp[i][j] = s[i] == s[j] and dp[i+1][j−1] also works in O(n²) space.)"],
  diagram=D("array", rows=[["s", list("babad")]], frames=[
      F("Centre at index 1: 'a' → 'bab'.", win={"s": [0, 2]}),
      F("Centre at 2: 'aba' (same length). Answer 'bab'.", win={"s": [1, 3]})]),
  gen='''def gen(rng):
    return ["".join(rng.choice("ab") for _ in range(1000))]
'''),

P("Interleaving String", num=97, method="isInterleave", sig="s1:str, s2:str, s3:str", returns="bool",
  statement="""Is `s3` formed by interleaving `s1` and `s2` (keeping the order of characters within each)?""",
  constraints=["0 ≤ |s1|, |s2| ≤ 100"],
  examples=[E("aabcc", "dbbca", "aadbbcbcac", out=True), E("aabcc", "dbbca", "aadbbbaccc", out=False), E("", "", "", out=True)],
  hidden=[["a", "", "a"], ["", "b", "a"], ["ab", "ba", "abba"], ["a", "b", "ab"], ["abc", "abc", "aabbcc"]],
  reference='''class Solution:
    def isInterleave(self, s1, s2, s3):
        m, n = len(s1), len(s2)
        if m + n != len(s3):
            return False
        dp = [False] * (n + 1)
        for i in range(m + 1):
            for j in range(n + 1):
                if i == 0 and j == 0:
                    dp[j] = True
                else:
                    a = i > 0 and dp[j] and s1[i - 1] == s3[i + j - 1]
                    b = j > 0 and dp[j - 1] and s2[j - 1] == s3[i + j - 1]
                    dp[j] = a or b
        return dp[n]
''',
  pattern="DP over two prefixes", complexity="O(m·n) time · O(n) space",
  principles=["dp[i][j] = s3[:i+j] can be formed from s1[:i] and s2[:j].",
              "The last character came from s1 (dp[i−1][j] and s1[i−1] == s3[i+j−1]) or from s2 (dp[i][j−1] and s2[j−1] == s3[i+j−1]).",
              "Lengths must add up, otherwise False immediately.",
              "One rolling row is enough."],
  diagram=D("grid", grid=[["", "", "c", "d"], ["", "T", "F", "F"], ["a", "T", "T", "F"], ["b", "F", "T", "T"]], frames=[
      F("s1 = 'ab' (rows), s2 = 'cd' (columns), s3 = 'acbd'. dp[0][0] = T.", hl=[[1, 1]]),
      F("'a' from s1, then 'c' from s2: dp[1][1] = T.", path=[[1, 1], [2, 1], [2, 2]]),
      F("'b' from s1, 'd' from s2: dp[2][2] = T → true.", path=[[1, 1], [2, 1], [2, 2], [3, 2], [3, 3]], ok=[[3, 3]])])),

P("Edit Distance", num=72, method="minDistance", sig="word1:str, word2:str", returns="int",
  statement="""Return the minimum number of insertions, deletions and replacements of single characters needed to turn `word1` into `word2`.""",
  constraints=["0 ≤ lengths ≤ 500"],
  examples=[E("horse", "ros", out=3), E("intention", "execution", out=5)],
  hidden=[["", ""], ["a", ""], ["", "abc"], ["abc", "abc"], ["kitten", "sitting"]],
  reference='''class Solution:
    def minDistance(self, word1, word2):
        m, n = len(word1), len(word2)
        prev = list(range(n + 1))
        for i in range(1, m + 1):
            cur = [i] + [0] * n
            for j in range(1, n + 1):
                if word1[i - 1] == word2[j - 1]:
                    cur[j] = prev[j - 1]
                else:
                    cur[j] = 1 + min(prev[j - 1], prev[j], cur[j - 1])
            prev = cur
        return prev[n]
''',
  pattern="DP over two prefixes (Levenshtein)", complexity="O(m·n) time · O(n) space",
  principles=["dp[i][j] = edits to turn word1[:i] into word2[:j].",
              "Same last character: dp[i−1][j−1].",
              "Otherwise 1 + min(replace dp[i−1][j−1], delete dp[i−1][j], insert dp[i][j−1]).",
              "Base cases: dp[i][0] = i, dp[0][j] = j."],
  diagram=D("grid", grid=[["", "", "r", "o", "s"], ["", 0, 1, 2, 3], ["h", 1, 1, 2, 3], ["o", 2, 2, 1, 2], ["r", 3, 2, 2, 2], ["s", 4, 3, 3, 2], ["e", 5, 4, 4, 3]], frames=[
      F("Base row and column: 0, 1, 2, 3 …", hl=[[1, 1], [1, 2], [1, 3], [1, 4], [2, 1], [3, 1]]),
      F("'o' = 'o' → copy the diagonal (1).", ok=[[3, 3]]),
      F("Bottom-right = 3 edits.", ok=[[6, 4]])]),
  gen='''def gen(rng):
    return ["".join(rng.choice("abcd") for _ in range(500)), "".join(rng.choice("abcd") for _ in range(500))]
'''),

P("Best Time to Buy and Sell Stock III", num=123, method="maxProfit", sig="prices:int[]", returns="int",
  statement="""You may complete **at most two** transactions (buy then sell; no overlapping). Return the maximum profit.""",
  constraints=["1 ≤ n ≤ 10⁵"],
  examples=[E([3, 3, 5, 0, 0, 3, 1, 4], out=6), E([1, 2, 3, 4, 5], out=4), E([7, 6, 4, 3, 1], out=0)],
  hidden=[[[1]], [[1, 2]], [[2, 1, 4, 5, 2, 9, 7]], [[1, 2, 4, 2, 5, 7, 2, 4, 9, 0]]],
  reference='''class Solution:
    def maxProfit(self, prices):
        buy1 = buy2 = float("-inf")
        sell1 = sell2 = 0
        for p in prices:
            buy1 = max(buy1, -p)
            sell1 = max(sell1, buy1 + p)
            buy2 = max(buy2, sell1 - p)
            sell2 = max(sell2, buy2 + p)
        return sell2
''',
  pattern="State machine: buy1, sell1, buy2, sell2", complexity="O(n) time · O(1) space",
  principles=["Track the best balance in four states: after the 1st buy, 1st sell, 2nd buy, 2nd sell.",
              "buy1 = max(buy1, −p); sell1 = max(sell1, buy1 + p).",
              "buy2 = max(buy2, sell1 − p) — the second buy is paid from the first profit; sell2 = max(sell2, buy2 + p).",
              "sell2 is the answer (it also covers using only one transaction)."],
  diagram=D("array", rows=[["prices", [3, 3, 5, 0, 0, 3, 1, 4]]], frames=[
      F("1st transaction: buy 0, sell 3 (+3).", ok={"prices": [3, 5]}),
      F("2nd: buy 1, sell 4 (+3) → 6.", ok={"prices": [3, 5, 6, 7]})]),
  gen='''def gen(rng):
    return [[rng.randint(0, 10**5) for _ in range(100000)]]
'''),

P("Best Time to Buy and Sell Stock IV", num=188, method="maxProfit", sig="k:int, prices:int[]", returns="int",
  statement="""You may complete **at most `k`** transactions (no overlapping). Return the maximum profit.""",
  constraints=["1 ≤ k ≤ 100", "1 ≤ n ≤ 1000"],
  examples=[E(2, [2, 4, 1], out=2), E(2, [3, 2, 6, 5, 0, 3], out=7)],
  hidden=[[1, [1]], [3, [1, 2, 3, 4, 5]], [100, [3, 2, 6, 5, 0, 3]], [2, [1, 2, 4, 2, 5, 7, 2, 4, 9, 0]]],
  reference='''class Solution:
    def maxProfit(self, k, prices):
        if k >= len(prices) // 2:
            return sum(max(0, b - a) for a, b in zip(prices, prices[1:]))
        buy = [float("-inf")] * (k + 1)
        sell = [0] * (k + 1)
        for p in prices:
            for j in range(1, k + 1):
                buy[j] = max(buy[j], sell[j - 1] - p)
                sell[j] = max(sell[j], buy[j] + p)
        return sell[k]
''',
  pattern="buy[j] / sell[j] for j transactions", complexity="O(n·k) time · O(k) space",
  principles=["Generalise Stock III: buy[j] and sell[j] = best balance after the j-th buy / sell.",
              "buy[j] = max(buy[j], sell[j−1] − p); sell[j] = max(sell[j], buy[j] + p).",
              "If k ≥ n/2 the limit never binds: collect every rise (Stock II).",
              "Answer sell[k]."],
  diagram=D("array", rows=[["prices", [3, 2, 6, 5, 0, 3]]], frames=[
      F("Buy at 2, sell at 6 (+4).", ok={"prices": [1, 2]}),
      F("Buy at 0, sell at 3 (+3) → 7.", ok={"prices": [1, 2, 4, 5]})]),
  gen='''def gen(rng):
    return [100, [rng.randint(0, 1000) for _ in range(1000)]]
'''),

P("Maximal Square", num=221, method="maximalSquare", sig="matrix:str[][]", returns="int",
  statement="""In a binary matrix of `"0"` and `"1"`, return the **area** of the largest square containing only 1s.""",
  constraints=["1 ≤ m, n ≤ 300"],
  examples=[E([["1", "0", "1", "0", "0"], ["1", "0", "1", "1", "1"], ["1", "1", "1", "1", "1"], ["1", "0", "0", "1", "0"]], out=4),
            E([["0", "1"], ["1", "0"]], out=1), E([["0"]], out=0)],
  hidden=[[[["1"]]], [[["1", "1"], ["1", "1"]]], [[["1", "1", "1"], ["1", "1", "1"], ["1", "1", "0"]]]],
  reference='''class Solution:
    def maximalSquare(self, matrix):
        n = len(matrix[0])
        dp = [0] * (n + 1)
        best = 0
        for row in matrix:
            prev_diag = 0
            for c in range(n):
                tmp = dp[c + 1]
                if row[c] == "1":
                    dp[c + 1] = 1 + min(dp[c], dp[c + 1], prev_diag)
                    best = max(best, dp[c + 1])
                else:
                    dp[c + 1] = 0
                prev_diag = tmp
        return best * best
''',
  pattern="dp = 1 + min(left, up, diagonal)", complexity="O(m·n) time · O(n) space",
  principles=["dp[r][c] = side of the largest all-1 square whose bottom-right corner is (r, c).",
              "For a '1': dp = 1 + min(dp left, dp up, dp up-left) — the square is limited by its smallest neighbour.",
              "For a '0': dp = 0.",
              "Answer = (largest side)², not the side."],
  diagram=D("grid", grid=[["1", "0", "1", "0", "0"], ["1", "0", "1", "1", "1"], ["1", "1", "1", "1", "1"], ["1", "0", "0", "1", "0"]], frames=[
      F("At (2, 3): left 1, up 1, diagonal 1 → side 2.", hl=[[1, 2], [1, 3], [2, 2]], ok=[[2, 3]], set=[[2, 3, "2"]]),
      F("Largest side 2 → area 4.", ok=[[1, 2], [1, 3], [2, 2], [2, 3]])]),
  gen='''def gen(rng):
    return [[[rng.choice("1110") for _ in range(300)] for _ in range(300)]]
'''),
]
