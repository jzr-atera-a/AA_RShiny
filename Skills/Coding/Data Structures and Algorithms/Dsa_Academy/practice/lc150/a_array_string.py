from _h import P, E, DE, F, D, sig

KEEP_K = '''
def check(args, got, expected):
    """got = [k, nums after the call]; only the first k elements count."""
    if not isinstance(got, list) or len(got) != 2:
        return False
    k, arr = got
    ek, earr = expected
    return k == ek and isinstance(arr, list) and arr[:k] == earr[:k]
'''

KEEP_K_ANY_ORDER = '''
def check(args, got, expected):
    """got = [k, nums after the call]; the first k elements may be in any order."""
    if not isinstance(got, list) or len(got) != 2:
        return False
    k, arr = got
    ek, earr = expected
    return k == ek and isinstance(arr, list) and sorted(arr[:k]) == sorted(earr[:k])
'''

PROBLEMS = [

P("Merge Sorted Array", reuse="lc88",
  principles=["Both arrays are sorted and nums1 has empty space at the END — so fill nums1 from the back.",
              "Keep three pointers: i = m-1 (last real value of nums1), j = n-1 (last of nums2), w = m+n-1 (write position).",
              "Write the larger of nums1[i] and nums2[j] at w and move that pointer left; nothing unread is ever overwritten.",
              "When nums2 is used up you are done; if nums1 runs out first, copy the rest of nums2."],
  diagram=D("array", rows=[["nums1", [1, 2, 3, 0, 0, 0]], ["nums2", [2, 5, 6]]], frames=[
      F("Start at the ends: i → 3, j → 6, w = last slot.", ptr={"nums1": {"i": 2, "w": 5}, "nums2": {"j": 2}}),
      F("6 > 3: write 6 at w, move j and w.", ptr={"nums1": {"i": 2, "w": 4}, "nums2": {"j": 1}}, set={"nums1": {"5": 6}}, ok={"nums1": [5]}),
      F("5 > 3: write 5. Then 3 ≥ 2: write 3.", ptr={"nums1": {"i": 1, "w": 3}, "nums2": {"j": 0}}, set={"nums1": {"4": 5, "5": 6}}, ok={"nums1": [4, 5]}),
      F("Finished: [1, 2, 2, 3, 5, 6]", set={"nums1": {"0": 1, "1": 2, "2": 2, "3": 3, "4": 5, "5": 6}}, ok={"nums1": [0, 1, 2, 3, 4, 5]})])),

P("Remove Element", num=27, method="removeElement", sig="nums:int[], val:int", returns="int", ret_inplace=0, compare="custom",
  statement="""Remove every occurrence of `val` from `nums` **in place** and return `k`, the number of elements that are not `val`.

The first `k` elements of `nums` must hold the kept values (in any order); what is left after them does not matter.""",
  constraints=["0 ≤ nums.length ≤ 100", "0 ≤ nums[i], val ≤ 100"],
  examples=[E([3, 2, 2, 3], 3, out=[2, [2, 2, 3, 3]], note="k = 2; nums starts with [2, 2]."),
            E([0, 1, 2, 2, 3, 0, 4, 2], 2, out=[5, [0, 1, 3, 0, 4, 0, 4, 2]])],
  hidden=[[[], 1], [[1], 1], [[1], 2], [[4, 4, 4], 4], [[1, 2, 3, 4], 5]],
  reference='''class Solution:
    def removeElement(self, nums, val):
        k = 0
        for x in nums:
            if x != val:
                nums[k] = x
                k += 1
        return k
''' + KEEP_K_ANY_ORDER,
  pattern="Read / write pointers", complexity="O(n) time · O(1) space",
  principles=["Use a write pointer k that marks where the next kept value goes.",
              "Scan every element with a read pointer; when it is not val, copy it to nums[k] and increase k.",
              "Elements equal to val are simply skipped — they get overwritten later or end up after position k.",
              "Return k; the order of the kept values is preserved for free."],
  diagram=D("array", rows=[["nums", [0, 1, 2, 2, 3, 0, 4, 2]]], frames=[
      F("val = 2. k = 0, read from the left.", ptr={"nums": {"k": 0, "r": 0}}),
      F("0 and 1 are kept: written at 0 and 1.", ptr={"nums": {"k": 2, "r": 2}}, ok={"nums": [0, 1]}),
      F("Two 2's are skipped; 3 is copied to position 2.", ptr={"nums": {"k": 3, "r": 5}}, set={"nums": {"2": 3}}, ok={"nums": [0, 1, 2]}, bad={"nums": [3]}),
      F("End: k = 5, nums starts with [0, 1, 3, 0, 4].", set={"nums": {"2": 3, "3": 0, "4": 4}}, ok={"nums": [0, 1, 2, 3, 4]})]),
  gen='''def gen(rng):
    return [[rng.randint(0, 100) for _ in range(100000)], 7]
'''),

P("Remove Duplicates from Sorted Array", num=26, method="removeDuplicates", sig="nums:int[]", returns="int", ret_inplace=0, compare="custom",
  statement="""`nums` is sorted in non-decreasing order. Remove the duplicates **in place** so each value appears once, keeping the order, and return `k`, the number of unique values.

The first `k` elements must be the unique values in order.""",
  constraints=["1 ≤ nums.length ≤ 3·10⁴", "−100 ≤ nums[i] ≤ 100", "nums is sorted"],
  examples=[E([1, 1, 2], out=[2, [1, 2, 2]]), E([0, 0, 1, 1, 1, 2, 2, 3, 3, 4], out=[5, [0, 1, 2, 3, 4, 2, 2, 3, 3, 4]])],
  hidden=[[[1]], [[1, 1, 1]], [[1, 2, 3]], [[-3, -3, 0, 5, 5, 7]]],
  reference='''class Solution:
    def removeDuplicates(self, nums):
        k = 1
        for i in range(1, len(nums)):
            if nums[i] != nums[k - 1]:
                nums[k] = nums[i]
                k += 1
        return k
''' + KEEP_K,
  pattern="Read / write pointers on sorted data", complexity="O(n) time · O(1) space",
  principles=["Because the array is sorted, duplicates are next to each other.",
              "The first element is always kept: start the write pointer at k = 1.",
              "For each next element compare it with the LAST KEPT value nums[k-1]; if different, write it at k.",
              "Return k."],
  diagram=D("array", rows=[["nums", [0, 0, 1, 1, 1, 2, 2, 3]]], frames=[
      F("k = 1: nums[0] = 0 is kept.", ptr={"nums": {"k": 1, "i": 1}}, ok={"nums": [0]}),
      F("nums[1] = 0 equals the last kept value → skip.", ptr={"nums": {"k": 1, "i": 1}}, bad={"nums": [1]}),
      F("nums[2] = 1 is new → write it at k = 1.", ptr={"nums": {"k": 2, "i": 2}}, set={"nums": {"1": 1}}, ok={"nums": [0, 1]}),
      F("Continue: unique values 0, 1, 2, 3 fill the front; k = 4.", set={"nums": {"1": 1, "2": 2, "3": 3}}, ok={"nums": [0, 1, 2, 3]})]),
  gen='''def gen(rng):
    return [sorted(rng.randint(-100, 100) for _ in range(30000))]
'''),

P("Remove Duplicates from Sorted Array II", num=80, method="removeDuplicates", sig="nums:int[]", returns="int", ret_inplace=0, compare="custom",
  statement="""`nums` is sorted. Remove duplicates **in place** so that each value appears **at most twice**, keep the order, and return `k`, the new length.""",
  constraints=["1 ≤ nums.length ≤ 3·10⁴", "−10⁴ ≤ nums[i] ≤ 10⁴", "nums is sorted"],
  examples=[E([1, 1, 1, 2, 2, 3], out=[5, [1, 1, 2, 2, 3, 3]]), E([0, 0, 1, 1, 1, 1, 2, 3, 3], out=[7, [0, 0, 1, 1, 2, 3, 3, 3, 3]])],
  hidden=[[[1]], [[1, 1]], [[1, 1, 1]], [[1, 2, 2, 2, 3, 3, 3, 3]]],
  reference='''class Solution:
    def removeDuplicates(self, nums):
        k = 0
        for x in nums:
            if k < 2 or x != nums[k - 2]:
                nums[k] = x
                k += 1
        return k
''' + KEEP_K,
  pattern="Write pointer compared two places back", complexity="O(n) time · O(1) space",
  principles=["Generalise the 'keep once' rule: keep a value if it differs from the value TWO positions behind the write pointer.",
              "The first two elements are always kept (k < 2).",
              "nums[k-2] == x means x already appears twice in the kept part, so skip it.",
              "The same idea with k-m keeps each value at most m times."],
  diagram=D("array", rows=[["nums", [1, 1, 1, 2, 2, 3]]], frames=[
      F("Keep the first two 1's (k < 2).", ptr={"nums": {"k": 2}}, ok={"nums": [0, 1]}),
      F("Third 1: nums[k-2] = 1 equals it → skip.", ptr={"nums": {"k": 2, "x": 2}}, bad={"nums": [2]}),
      F("2 differs from nums[k-2] = 1 → write at k = 2; same for the next 2 and the 3.", set={"nums": {"2": 2, "3": 2, "4": 3}}, ok={"nums": [0, 1, 2, 3, 4]})]),
  gen='''def gen(rng):
    return [sorted(rng.randint(-50, 50) for _ in range(30000))]
'''),

P("Majority Element", num=169, method="majorityElement", sig="nums:int[]", returns="int",
  statement="""Return the element that appears **more than ⌊n / 2⌋ times**. It always exists.

Follow-up: O(n) time and O(1) extra space.""",
  constraints=["1 ≤ n ≤ 5·10⁴", "−10⁹ ≤ nums[i] ≤ 10⁹"],
  examples=[E([3, 2, 3], out=3), E([2, 2, 1, 1, 1, 2, 2], out=2)],
  hidden=[[[1]], [[5, 5, 1]], [[-1, -1, -1, 7, 8]], [[4, 9, 4, 9, 4]]],
  reference='''class Solution:
    def majorityElement(self, nums):
        cand, count = None, 0
        for x in nums:
            if count == 0:
                cand = x
            count += 1 if x == cand else -1
        return cand
''',
  pattern="Boyer–Moore voting", complexity="O(n) time · O(1) space",
  principles=["Boyer–Moore voting: keep a candidate and a counter.",
              "When the counter is 0, the current element becomes the candidate.",
              "Same value → +1, different value → −1: every 'different' element cancels one vote of the candidate.",
              "The majority has more votes than all others together, so it is the candidate at the end."],
  diagram=D("array", rows=[["nums", [2, 2, 1, 1, 1, 2, 2]], ["count", [1, 2, 1, 0, 1, 0, 1]]], frames=[
      F("cand = 2, count goes 1, 2.", hl={"nums": [0, 1], "count": [0, 1]}),
      F("Three 1's cancel: count 1, 0 → cand becomes 1 at index 4.", hl={"nums": [2, 3, 4], "count": [2, 3, 4]}),
      F("Two more 2's: count 0 → cand = 2, count 1. Answer 2.", hl={"nums": [5, 6], "count": [5, 6]}, ok={"nums": [6]})]),
  gen='''def gen(rng):
    n = 50000
    nums = [7] * (n // 2 + 1) + [rng.randint(-10**9, 10**9) for _ in range(n - n // 2 - 1)]
    rng.shuffle(nums)
    return [nums]
'''),

P("Rotate Array", num=189, method="rotate", sig="nums:int[], k:int", returns="void", inplace=0,
  statement="""Rotate `nums` to the **right** by `k` steps, in place.

Example: rotating `[1,2,3,4,5,6,7]` by 3 gives `[5,6,7,1,2,3,4]`.""",
  constraints=["1 ≤ nums.length ≤ 10⁵", "0 ≤ k ≤ 10⁵"],
  examples=[E([1, 2, 3, 4, 5, 6, 7], 3, out=[5, 6, 7, 1, 2, 3, 4]), E([-1, -100, 3, 99], 2, out=[3, 99, -1, -100])],
  hidden=[[[1], 5], [[1, 2], 3], [[1, 2, 3], 0], [[1, 2, 3, 4, 5, 6], 6]],
  reference='''class Solution:
    def rotate(self, nums, k):
        n = len(nums)
        k %= n
        def rev(i, j):
            while i < j:
                nums[i], nums[j] = nums[j], nums[i]
                i += 1
                j -= 1
        rev(0, n - 1)
        rev(0, k - 1)
        rev(k, n - 1)
''',
  pattern="Three reversals", complexity="O(n) time · O(1) space",
  principles=["k can exceed n: first take k %= n.",
              "Reverse the whole array: the last k elements move to the front, but backwards.",
              "Reverse the first k elements, then the remaining n−k elements, to fix both orders.",
              "(Simple alternative with O(n) space: nums[:] = nums[-k:] + nums[:-k].)"],
  diagram=D("array", rows=[["nums", [1, 2, 3, 4, 5, 6, 7]]], frames=[
      F("k = 3. Reverse everything.", set={"nums": {"0": 7, "1": 6, "2": 5, "3": 4, "4": 3, "5": 2, "6": 1}}, hl={"nums": [0, 1, 2, 3, 4, 5, 6]}),
      F("Reverse the first k = 3: 5 6 7.", set={"nums": {"0": 5, "1": 6, "2": 7, "3": 4, "4": 3, "5": 2, "6": 1}}, ok={"nums": [0, 1, 2]}),
      F("Reverse the rest: 1 2 3 4. Done.", set={"nums": {"0": 5, "1": 6, "2": 7, "3": 1, "4": 2, "5": 3, "6": 4}}, ok={"nums": [0, 1, 2, 3, 4, 5, 6]})]),
  gen='''def gen(rng):
    return [[rng.randint(-10**9, 10**9) for _ in range(100000)], 12345]
'''),

P("Best Time to Buy and Sell Stock", num=121, method="maxProfit", sig="prices:int[]", returns="int",
  statement="""`prices[i]` is the price of a stock on day `i`. Choose **one** day to buy and a **later** day to sell. Return the maximum profit, or 0 if no profit is possible.""",
  constraints=["1 ≤ prices.length ≤ 10⁵", "0 ≤ prices[i] ≤ 10⁴"],
  examples=[E([7, 1, 5, 3, 6, 4], out=5, note="Buy at 1 (day 1), sell at 6 (day 4)."), E([7, 6, 4, 3, 1], out=0)],
  hidden=[[[1]], [[1, 2]], [[2, 1, 2, 0, 1]], [[3, 3, 3]], [[2, 4, 1, 7]]],
  reference='''class Solution:
    def maxProfit(self, prices):
        low, best = float("inf"), 0
        for p in prices:
            low = min(low, p)
            best = max(best, p - low)
        return best
''',
  pattern="Running minimum", complexity="O(n) time · O(1) space",
  principles=["For a sale on day i, the best buy day is the cheapest day BEFORE i.",
              "So scan once, keeping the minimum price seen so far.",
              "At each day the candidate profit is price − minimum; keep the largest.",
              "If prices only fall, the best stays 0."],
  diagram=D("array", rows=[["prices", [7, 1, 5, 3, 6, 4]], ["min so far", [7, 1, 1, 1, 1, 1]], ["profit", [0, 0, 4, 2, 5, 3]]], frames=[
      F("Day 1: new minimum 1.", hl={"prices": [1], "min so far": [1]}),
      F("Day 2: sell at 5 → profit 4.", hl={"prices": [2], "profit": [2]}),
      F("Day 4: sell at 6 → profit 5 (best).", ok={"prices": [1, 4], "profit": [4]})]),
  gen='''def gen(rng):
    return [[rng.randint(0, 10**4) for _ in range(100000)]]
'''),

P("Best Time to Buy and Sell Stock II", num=122, method="maxProfit", sig="prices:int[]", returns="int",
  statement="""You may buy and sell **any number of times**, but hold at most one share at a time (you may sell and buy again on the same day). Return the maximum profit.""",
  constraints=["1 ≤ prices.length ≤ 3·10⁴", "0 ≤ prices[i] ≤ 10⁴"],
  examples=[E([7, 1, 5, 3, 6, 4], out=7, note="Buy 1 sell 5 (+4), buy 3 sell 6 (+3)."), E([1, 2, 3, 4, 5], out=4), E([7, 6, 4, 3, 1], out=0)],
  hidden=[[[1]], [[2, 1, 2, 0, 1]], [[1, 5, 1, 5]]],
  reference='''class Solution:
    def maxProfit(self, prices):
        return sum(max(0, b - a) for a, b in zip(prices, prices[1:]))
''',
  pattern="Greedy: collect every rise", complexity="O(n) time · O(1) space",
  principles=["Any profitable trade from day i to day j equals the sum of the daily changes in between.",
              "So the best plan collects every positive day-to-day difference and ignores every fall.",
              "Answer = Σ max(0, prices[i+1] − prices[i]).",
              "No need to know when you 'really' buy or sell."],
  diagram=D("array", rows=[["prices", [7, 1, 5, 3, 6, 4]], ["gain", ["", 0, 4, 0, 3, 0]]], frames=[
      F("Falls (7→1, 5→3, 6→4) add nothing.", bad={"gain": [1, 3, 5]}),
      F("Rises 1→5 (+4) and 3→6 (+3) are collected.", ok={"gain": [2, 4], "prices": [1, 2, 3, 4]}),
      F("Total profit 7.")]),
  gen='''def gen(rng):
    return [[rng.randint(0, 10**4) for _ in range(30000)]]
'''),

P("Jump Game", num=55, method="canJump", sig="nums:int[]", returns="bool",
  statement="""You start at index 0. `nums[i]` is the **maximum** jump length from index `i`. Return `true` if you can reach the last index.""",
  constraints=["1 ≤ nums.length ≤ 10⁴", "0 ≤ nums[i] ≤ 10⁵"],
  examples=[E([2, 3, 1, 1, 4], out=True), E([3, 2, 1, 0, 4], out=False, note="Every path stops at index 3, where the jump length is 0.")],
  hidden=[[[0]], [[1, 0]], [[0, 1]], [[2, 0, 0]], [[1, 1, 0, 1]]],
  reference='''class Solution:
    def canJump(self, nums):
        reach = 0
        for i, x in enumerate(nums):
            if i > reach:
                return False
            reach = max(reach, i + x)
        return True
''',
  pattern="Greedy farthest reach", complexity="O(n) time · O(1) space",
  principles=["Track reach = the farthest index reachable so far.",
              "Walk i from left to right; if i > reach you are stuck: return False.",
              "Otherwise update reach = max(reach, i + nums[i]).",
              "If the loop finishes, the last index was reachable."],
  diagram=D("array", rows=[["nums", [3, 2, 1, 0, 4]], ["reach", [3, 3, 3, 3, ""]]], frames=[
      F("From 0 we can reach index 3.", win={"nums": [0, 3]}),
      F("Indices 1 and 2 cannot push reach past 3.", win={"nums": [0, 3]}, hl={"nums": [1, 2]}),
      F("Index 4 > reach 3 → unreachable: false.", bad={"nums": [3, 4]})]),
  gen='''def gen(rng):
    return [[rng.randint(1, 3) for _ in range(10000)]]
'''),

P("Jump Game II", num=45, method="jump", sig="nums:int[]", returns="int",
  statement="""Same jumps as Jump Game, but the last index is always reachable. Return the **minimum number of jumps** to reach it.""",
  constraints=["1 ≤ nums.length ≤ 10⁴", "0 ≤ nums[i] ≤ 1000", "The last index is reachable"],
  examples=[E([2, 3, 1, 1, 4], out=2, note="0 → 1 → 4."), E([2, 3, 0, 1, 4], out=2)],
  hidden=[[[0]], [[1, 1, 1, 1]], [[5, 1, 1, 1, 1]], [[1, 2, 1, 1, 1]]],
  reference='''class Solution:
    def jump(self, nums):
        jumps = end = far = 0
        for i in range(len(nums) - 1):
            far = max(far, i + nums[i])
            if i == end:
                jumps += 1
                end = far
        return jumps
''',
  pattern="Greedy BFS by layers", complexity="O(n) time · O(1) space",
  principles=["Think of BFS: all indices reachable with j jumps form a contiguous layer [start, end].",
              "While scanning the current layer, compute far = the farthest index reachable with one more jump.",
              "When i reaches the end of the layer, you must jump: jumps += 1, end = far.",
              "Stop before the last index (you never need to jump from it)."],
  diagram=D("array", rows=[["nums", [2, 3, 1, 1, 4]]], frames=[
      F("Layer 0: index 0. It reaches up to 2 → jump 1.", win={"nums": [0, 0]}, hl={"nums": [1, 2]}),
      F("Layer 1: indices 1–2; index 1 reaches 4 → jump 2.", win={"nums": [1, 2]}, hl={"nums": [3, 4]}),
      F("The last index is in layer 2: answer 2.", ok={"nums": [4]})]),
  gen='''def gen(rng):
    return [[rng.randint(1, 5) for _ in range(10000)]]
'''),

P("H-Index", num=274, method="hIndex", sig="citations:int[]", returns="int",
  statement="""`citations[i]` is the number of citations of paper `i`. The **h-index** is the largest `h` such that at least `h` papers have at least `h` citations each. Return it.""",
  constraints=["1 ≤ n ≤ 5000", "0 ≤ citations[i] ≤ 1000"],
  examples=[E([3, 0, 6, 1, 5], out=3), E([1, 3, 1], out=1)],
  hidden=[[[0]], [[100]], [[0, 0, 0]], [[10, 10, 10, 10]], [[1, 2, 3, 4, 5, 6]]],
  reference='''class Solution:
    def hIndex(self, citations):
        n = len(citations)
        bucket = [0] * (n + 1)
        for c in citations:
            bucket[min(c, n)] += 1
        papers = 0
        for h in range(n, -1, -1):
            papers += bucket[h]
            if papers >= h:
                return h
        return 0
''',
  pattern="Counting sort / sorting", complexity="O(n) time · O(n) space",
  principles=["Sort descending: the h-index is the largest i+1 with citations[i] ≥ i+1 (O(n log n)).",
              "Faster: counts in buckets 0..n (anything above n goes into bucket n).",
              "Walk h from n down, accumulating how many papers have ≥ h citations.",
              "The first h where that count ≥ h is the answer."],
  diagram=D("array", rows=[["sorted ↓", [6, 5, 3, 1, 0]], ["i + 1", [1, 2, 3, 4, 5]]], frames=[
      F("Sort descending: 6 5 3 1 0.", hl={"sorted ↓": [0, 1, 2, 3, 4]}),
      F("6 ≥ 1, 5 ≥ 2, 3 ≥ 3 hold.", ok={"sorted ↓": [0, 1, 2], "i + 1": [0, 1, 2]}),
      F("1 < 4 fails → h = 3.", bad={"sorted ↓": [3], "i + 1": [3]})])),

P("Insert Delete GetRandom O(1)", num=380, kind="design", cls="RandomizedSet", compare="custom",
  statement="""Implement `RandomizedSet`:

* `insert(val)` adds `val` if absent; returns `true` if it was added.
* `remove(val)` removes `val` if present; returns `true` if it was removed.
* `getRandom()` returns a random element (each with equal probability). At least one element exists when it is called.

Every function must run in **average O(1)** time.""",
  constraints=["−2³¹ ≤ val ≤ 2³¹ − 1", "At most 2·10⁵ calls"],
  examples=[DE(["RandomizedSet", "insert", "remove", "insert", "getRandom", "remove", "insert", "getRandom"],
               [[], [1], [2], [2], [], [1], [2], []], [None, True, False, True, 1, True, False, 2],
               note="The first getRandom may return 1 or 2; the last must return 2.")],
  hidden=[{"ops": ["RandomizedSet", "insert", "insert", "remove", "remove", "insert", "getRandom"], "args": [[], [0], [0], [0], [0], [-5], []]},
          {"ops": ["RandomizedSet", "insert", "insert", "insert", "remove", "getRandom", "remove", "getRandom"], "args": [[], [3], [4], [5], [4], [], [3], []]}],
  reference='''import random
class RandomizedSet:
    def __init__(self):
        self.pos = {}
        self.vals = []
    def insert(self, val):
        if val in self.pos:
            return False
        self.pos[val] = len(self.vals)
        self.vals.append(val)
        return True
    def remove(self, val):
        if val not in self.pos:
            return False
        i, last = self.pos[val], self.vals[-1]
        self.vals[i] = last
        self.pos[last] = i
        self.vals.pop()
        del self.pos[val]
        return True
    def getRandom(self):
        return random.choice(self.vals)

def check(args, got, expected):
    """getRandom may return any element present at that moment; everything else must match."""
    if not isinstance(got, list) or len(got) != len(args["ops"]):
        return False
    present = set()
    for op, a, g, e in zip(args["ops"], args["args"], got, expected):
        if op == "insert":
            if g != (a[0] not in present):
                return False
            present.add(a[0])
        elif op == "remove":
            if g != (a[0] in present):
                return False
            present.discard(a[0])
        elif op == "getRandom":
            if g not in present:
                return False
    return True
''',
  pattern="Array + index map, swap with last", complexity="O(1) average per call · O(n) space",
  principles=["A list gives O(1) random choice; a dict value → index gives O(1) look-up.",
              "insert: append to the list and record its index.",
              "remove: move the LAST element into the removed slot, fix its index in the dict, pop the list end.",
              "getRandom: random.choice(list)."],
  diagram=D("array", rows=[["vals", [5, 8, 2, 9]]], frames=[
      F("Remove 8 (index 1). The last value is 9.", hl={"vals": [1]}, ptr={"vals": {"last": 3}}),
      F("Move 9 into index 1 and update pos[9] = 1.", set={"vals": {"1": 9}}, ok={"vals": [1]}),
      F("Pop the end: vals = [5, 9, 2]. All O(1).", set={"vals": {"1": 9, "3": ""}}, bad={"vals": [3]})])),

P("Product of Array Except Self", reuse="lc238",
  principles=["answer[i] = (product of everything left of i) × (product of everything right of i) — no division needed.",
              "First pass left → right: answer[i] = running product of the prefix before i.",
              "Second pass right → left: multiply answer[i] by a running product of the suffix after i.",
              "Only the output array is used: O(1) extra space."],
  diagram=D("array", rows=[["nums", [1, 2, 3, 4]], ["prefix", [1, 1, 2, 6]], ["suffix", [24, 12, 4, 1]], ["answer", [24, 12, 8, 6]]], frames=[
      F("Prefix products before each index.", hl={"prefix": [0, 1, 2, 3]}),
      F("Suffix products after each index.", hl={"suffix": [0, 1, 2, 3]}),
      F("answer = prefix × suffix: 24 12 8 6.", ok={"answer": [0, 1, 2, 3]})])),

P("Gas Station", num=134, method="canCompleteCircuit", sig="gas:int[], cost:int[]", returns="int",
  statement="""There are `n` stations on a circle. Station `i` gives `gas[i]`, and driving to station `i+1` costs `cost[i]`. Starting with an empty tank, return the index of the station from which you can drive around the circle once, or `-1`. The answer is unique if it exists.""",
  constraints=["1 ≤ n ≤ 10⁵", "0 ≤ gas[i], cost[i] ≤ 10⁴"],
  examples=[E([1, 2, 3, 4, 5], [3, 4, 5, 1, 2], out=3), E([2, 3, 4], [3, 4, 3], out=-1)],
  hidden=[[[5], [4]], [[1], [2]], [[3, 1, 1], [1, 2, 2]], [[5, 1, 2, 3, 4], [4, 4, 1, 5, 1]]],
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
  pattern="Greedy restart", complexity="O(n) time · O(1) space",
  principles=["If total gas < total cost, no start works: return −1.",
              "Otherwise drive from start = 0, keeping the tank balance.",
              "If the tank goes negative at i, no station between start and i can be the start: restart at i + 1 with an empty tank.",
              "The last start chosen is the answer (the total guarantees it finishes the circle)."],
  diagram=D("array", rows=[["gas − cost", [-2, -2, -2, 3, 3]], ["tank", [-2, -2, -2, 3, 6]]], frames=[
      F("Start 0: tank −2 → restart at 1.", bad={"gas − cost": [0]}),
      F("Starts 1 and 2 also fail immediately.", bad={"gas − cost": [0, 1, 2]}),
      F("Start 3: tank 3, 6 … total ≥ 0 so 3 is the answer.", ok={"gas − cost": [3, 4]})]),
  gen='''def gen(rng):
    n = 100000
    gas = [rng.randint(0, 10**4) for _ in range(n)]
    cost = [rng.randint(0, 10**4) for _ in range(n)]
    return [gas, cost]
'''),

P("Candy", num=135, method="candy", sig="ratings:int[]", returns="int",
  statement="""Children stand in a line with `ratings`. Give each child at least one candy, and a child with a **higher rating than a neighbour** must get **more candies than that neighbour**. Return the minimum total number of candies.""",
  constraints=["1 ≤ n ≤ 2·10⁴", "0 ≤ ratings[i] ≤ 2·10⁴"],
  examples=[E([1, 0, 2], out=5), E([1, 2, 2], out=4, note="Candies 1, 2, 1.")],
  hidden=[[[5]], [[1, 2, 3]], [[3, 2, 1]], [[1, 3, 2, 2, 1]], [[1, 2, 87, 87, 87, 2, 1]]],
  reference='''class Solution:
    def candy(self, ratings):
        n = len(ratings)
        c = [1] * n
        for i in range(1, n):
            if ratings[i] > ratings[i - 1]:
                c[i] = c[i - 1] + 1
        for i in range(n - 2, -1, -1):
            if ratings[i] > ratings[i + 1]:
                c[i] = max(c[i], c[i + 1] + 1)
        return sum(c)
''',
  pattern="Two passes (left and right constraints)", complexity="O(n) time · O(n) space",
  principles=["Split the rule into two: 'more than the left neighbour' and 'more than the right neighbour'.",
              "Left → right pass: if ratings[i] > ratings[i−1], c[i] = c[i−1] + 1.",
              "Right → left pass: if ratings[i] > ratings[i+1], c[i] = max(c[i], c[i+1] + 1).",
              "max() keeps the first rule satisfied while adding the second; sum the counts."],
  diagram=D("array", rows=[["ratings", [1, 3, 2, 2, 1]], ["left pass", [1, 2, 1, 1, 1]], ["right pass", [1, 2, 1, 2, 1]]], frames=[
      F("Left pass: only 3 > 1 needs more (2).", hl={"left pass": [1]}),
      F("Right pass: 2 > 1 at index 3 needs 2.", hl={"right pass": [3]}),
      F("Total 1 + 2 + 1 + 2 + 1 = 7.", ok={"right pass": [0, 1, 2, 3, 4]})]),
  gen='''def gen(rng):
    return [[rng.randint(0, 20000) for _ in range(20000)]]
'''),

P("Trapping Rain Water", reuse="lc42",
  principles=["Water above bar i = min(highest bar on its left, highest bar on its right) − height[i].",
              "Two pointers from both ends with left_max and right_max.",
              "Move the side with the LOWER max: its water level is decided by that max, whatever lies in between.",
              "Add max − height at each step; O(1) space."],
  diagram=D("array", rows=[["height", [0, 1, 0, 2, 1, 0, 1, 3, 2, 1, 2, 1]], ["water", [0, 0, 1, 0, 1, 2, 1, 0, 0, 1, 0, 0]]], frames=[
      F("Pointers at both ends; left_max = 0, right_max = 1.", ptr={"height": {"L": 0, "R": 11}}),
      F("The left side is lower: fill from the left using left_max.", ptr={"height": {"L": 5, "R": 11}}, hl={"water": [2, 4, 5]}),
      F("Total water 6.", ok={"water": [2, 4, 5, 6, 9]})])),

P("Roman to Integer", num=13, method="romanToInt", sig="s:str", returns="int",
  statement="""Convert a Roman numeral (I=1, V=5, X=10, L=50, C=100, D=500, M=1000) to an integer. A smaller symbol **before** a larger one is subtracted (IV = 4, IX = 9, XL = 40, XC = 90, CD = 400, CM = 900).""",
  constraints=["1 ≤ s.length ≤ 15", "s is a valid numeral in [1, 3999]"],
  examples=[E("III", out=3), E("LVIII", out=58), E("MCMXCIV", out=1994)],
  hidden=[["I"], ["IV"], ["IX"], ["MMMCMXCIX"], ["CDXLIV"]],
  reference='''class Solution:
    def romanToInt(self, s):
        v = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000}
        total = 0
        for i, ch in enumerate(s):
            if i + 1 < len(s) and v[ch] < v[s[i + 1]]:
                total -= v[ch]
            else:
                total += v[ch]
        return total
''',
  pattern="Look one symbol ahead", complexity="O(n) time · O(1) space",
  principles=["Map each symbol to its value.",
              "Read left to right; if a symbol is smaller than the next one, subtract it, otherwise add it.",
              "That single rule covers all six subtractive pairs.",
              "Sum the result."],
  diagram=D("array", rows=[["s", ["M", "C", "M", "X", "C", "I", "V"]], ["value", [1000, -100, 1000, -10, 100, -1, 5]]], frames=[
      F("C before M is subtracted (−100).", hl={"s": [1, 2]}, bad={"value": [1]}),
      F("X before C (−10), I before V (−1).", bad={"value": [3, 5]}),
      F("Sum = 1994.", ok={"value": [0, 1, 2, 3, 4, 5, 6]})])),

P("Integer to Roman", num=12, method="intToRoman", sig="num:int", returns="str",
  statement="""Convert an integer between 1 and 3999 to a Roman numeral, using the subtractive forms IV, IX, XL, XC, CD and CM.""",
  constraints=["1 ≤ num ≤ 3999"],
  examples=[E(3749, out="MMMDCCXLIX"), E(58, out="LVIII"), E(1994, out="MCMXCIV")],
  hidden=[[1], [4], [9], [3999], [444], [2024]],
  reference='''class Solution:
    def intToRoman(self, num):
        table = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                 (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        out = []
        for value, sym in table:
            q, num = divmod(num, value)
            out.append(sym * q)
        return "".join(out)
''',
  pattern="Greedy with a value table", complexity="O(1) (13 symbols)",
  principles=["List the 13 values INCLUDING the subtractive pairs (900, 400, 90, 40, 9, 4), largest first.",
              "Greedily take the largest value that still fits, as many times as it fits (divmod).",
              "Append its symbol that many times and continue with the remainder.",
              "Join the pieces."],
  diagram=D("array", rows=[["values", [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]], ["1994 uses", [1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0]]], frames=[
      F("1994 − 1000 (M) = 994.", ok={"values": [0]}),
      F("994 − 900 (CM) = 94; 94 − 90 (XC) = 4.", ok={"values": [0, 1, 5]}),
      F("4 = IV → MCMXCIV.", ok={"values": [0, 1, 5, 11]})])),

P("Length of Last Word", num=58, method="lengthOfLastWord", sig="s:str", returns="int",
  statement="""`s` consists of words separated by spaces (possibly with leading/trailing spaces). Return the length of the **last word**.""",
  constraints=["1 ≤ s.length ≤ 10⁴", "s has at least one word"],
  examples=[E("Hello World", out=5), E("   fly me   to   the moon  ", out=4), E("luffy is still joyboy", out=6)],
  hidden=[["a"], ["a "], ["  ab"], ["x y z"]],
  reference='''class Solution:
    def lengthOfLastWord(self, s):
        i = len(s) - 1
        while s[i] == " ":
            i -= 1
        n = 0
        while i >= 0 and s[i] != " ":
            n += 1
            i -= 1
        return n
''',
  pattern="Scan from the right", complexity="O(n) time · O(1) space",
  principles=["Start at the end of the string.",
              "Skip trailing spaces.",
              "Count characters until the next space or the start.",
              "(One-liner: len(s.split()[-1]).)"],
  diagram=D("array", rows=[["s", list("fly me to the moon  ")]], frames=[
      F("Skip the two trailing spaces.", bad={"s": [18, 19]}),
      F("Count 'moon' → 4.", ok={"s": [14, 15, 16, 17]})])),

P("Longest Common Prefix", num=14, method="longestCommonPrefix", sig="strs:str[]", returns="str",
  statement="""Return the longest common prefix of all strings in `strs` (empty string if there is none).""",
  constraints=["1 ≤ strs.length ≤ 200", "0 ≤ strs[i].length ≤ 200"],
  examples=[E(["flower", "flow", "flight"], out="fl"), E(["dog", "racecar", "car"], out="")],
  hidden=[[["a"]], [[""]], [["ab", "a"]], [["abc", "abc", "abc"]], [["prefix", "pre", "prepare"]]],
  reference='''class Solution:
    def longestCommonPrefix(self, strs):
        first = strs[0]
        for i, ch in enumerate(first):
            for s in strs[1:]:
                if i >= len(s) or s[i] != ch:
                    return first[:i]
        return first
''',
  pattern="Vertical scan", complexity="O(total characters) time · O(1) extra space",
  principles=["Compare column by column: character i of every string.",
              "The first word bounds the prefix length.",
              "Stop at the first column where a word is too short or differs.",
              "(Alternative: the prefix of min(strs) and max(strs) in sorted order.)"],
  diagram=D("grid", grid=[list("flower"), list("flow__"), list("flight")], frames=[
      F("Column 0 'f' and column 1 'l' match in all words.", ok=[[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1]]),
      F("Column 2: 'o', 'o', 'i' differ → prefix 'fl'.", bad=[[0, 2], [1, 2], [2, 2]])])),

P("Reverse Words in a String", num=151, method="reverseWords", sig="s:str", returns="str",
  statement="""Reverse the order of the **words** in `s`. Words are separated by one or more spaces; the result must have single spaces and no leading/trailing spaces.""",
  constraints=["1 ≤ s.length ≤ 10⁴", "s contains at least one word"],
  examples=[E("the sky is blue", out="blue is sky the"), E("  hello world  ", out="world hello"), E("a good   example", out="example good a")],
  hidden=[["one"], ["  x  "], ["a b c d"]],
  reference='''class Solution:
    def reverseWords(self, s):
        return " ".join(reversed(s.split()))
''',
  pattern="Split / reverse / join", complexity="O(n) time · O(n) space",
  principles=["s.split() with no argument splits on runs of whitespace and drops empty pieces.",
              "Reverse the list of words.",
              "Join with single spaces.",
              "In-place variant (for char arrays): reverse the whole string, then reverse each word."],
  diagram=D("array", rows=[["words", ["the", "sky", "is", "blue"]]], frames=[
      F("Split into words.", hl={"words": [0, 1, 2, 3]}),
      F("Reverse the order.", set={"words": {"0": "blue", "1": "is", "2": "sky", "3": "the"}}, ok={"words": [0, 1, 2, 3]})])),

P("Zigzag Conversion", num=6, method="convert", sig="s:str, numRows:int", returns="str",
  statement="""Write `s` in a zigzag on `numRows` rows (down the rows, then diagonally up, repeating) and read it row by row.

`"PAYPALISHIRING"` on 3 rows gives `"PAHNAPLSIIGYIR"`.""",
  constraints=["1 ≤ s.length ≤ 1000", "1 ≤ numRows ≤ 1000"],
  examples=[E("PAYPALISHIRING", 3, out="PAHNAPLSIIGYIR"), E("PAYPALISHIRING", 4, out="PINALSIGYAHRPI"), E("A", 1, out="A")],
  hidden=[["AB", 1], ["ABC", 2], ["ABCDE", 5], ["ABCDEFG", 10]],
  reference='''class Solution:
    def convert(self, s, numRows):
        if numRows == 1 or numRows >= len(s):
            return s
        rows = [[] for _ in range(numRows)]
        r, step = 0, 1
        for ch in s:
            rows[r].append(ch)
            if r == 0:
                step = 1
            elif r == numRows - 1:
                step = -1
            r += step
        return "".join("".join(row) for row in rows)
''',
  pattern="Simulate the row index", complexity="O(n) time · O(n) space",
  principles=["Keep one list per row and a current row r with a direction step (+1 down, −1 up).",
              "Put each character in rows[r]; flip the direction at the top and bottom rows.",
              "Concatenate the rows.",
              "numRows = 1 is a special case (the direction would never flip)."],
  diagram=D("grid", grid=[["P", "", "", "", "A", "", "", "", "H", "", "", "", "N"], ["A", "", "P", "", "L", "", "S", "", "I", "", "I", "", "G"], ["Y", "", "", "", "I", "", "", "", "R", "", "", "", ""]], frames=[
      F("Down: P A Y, then diagonally up: P.", ok=[[0, 0], [1, 0], [2, 0], [1, 2]]),
      F("Read row by row: PAHN + APLSIIG + YIR.", hl=[[0, 0], [0, 4], [0, 8], [0, 12]])])),

P("Find the Index of the First Occurrence in a String", num=28, method="strStr", sig="haystack:str, needle:str", returns="int",
  statement="""Return the index of the first occurrence of `needle` in `haystack`, or `-1` if it does not occur.""",
  constraints=["1 ≤ haystack.length, needle.length ≤ 10⁴"],
  examples=[E("sadbutsad", "sad", out=0), E("leetcode", "leeto", out=-1)],
  hidden=[["a", "a"], ["abc", "c"], ["aaaaab", "aab"], ["mississippi", "issip"]],
  reference='''class Solution:
    def strStr(self, haystack, needle):
        # KMP: failure function of the needle, then one pass over the haystack
        lps = [0] * len(needle)
        k = 0
        for i in range(1, len(needle)):
            while k and needle[i] != needle[k]:
                k = lps[k - 1]
            if needle[i] == needle[k]:
                k += 1
            lps[i] = k
        k = 0
        for i, ch in enumerate(haystack):
            while k and ch != needle[k]:
                k = lps[k - 1]
            if ch == needle[k]:
                k += 1
            if k == len(needle):
                return i - k + 1
        return -1
''',
  pattern="Sliding comparison / KMP", complexity="O(n + m) with KMP (O(n·m) brute force)",
  principles=["Brute force: try every start i and compare haystack[i:i+m] with needle — fine for these limits.",
              "KMP avoids re-reading: the failure table lps[i] = length of the longest proper prefix of needle[:i+1] that is also a suffix.",
              "On a mismatch, fall back to lps[k−1] instead of restarting at 0.",
              "When k reaches m, the match starts at i − m + 1."],
  diagram=D("array", rows=[["haystack", list("mississippi")], ["needle", list("issip")]], frames=[
      F("Match 'issi' at index 1, mismatch at 's' vs 'p'.", hl={"haystack": [1, 2, 3, 4]}, bad={"haystack": [5]}),
      F("KMP falls back to the prefix 'i' instead of restarting.", hl={"haystack": [4]}),
      F("Match 'issip' at index 4.", ok={"haystack": [4, 5, 6, 7, 8]})]),
  gen='''def gen(rng):
    return ["a" * 9999 + "b", "a" * 500 + "b"]
'''),

P("Text Justification", num=68, method="fullJustify", sig="words:str[], maxWidth:int", returns="str[]",
  statement="""Format `words` into lines of exactly `maxWidth` characters, packing as many words per line as fit.

* Extra spaces are distributed as evenly as possible between words; when they do not divide evenly, the **left** gaps get more.
* A line with a single word is left-justified (padded on the right).
* The **last line** is left-justified: single spaces between words, padded on the right.""",
  constraints=["1 ≤ words.length ≤ 300", "1 ≤ words[i].length ≤ maxWidth ≤ 100"],
  examples=[E(["This", "is", "an", "example", "of", "text", "justification."], 16,
              out=["This    is    an", "example  of text", "justification.  "]),
            E(["What", "must", "be", "acknowledgment", "shall", "be"], 16, out=["What   must   be", "acknowledgment  ", "shall be        "])],
  hidden=[[["a"], 1], [["a", "b", "c", "d"], 3], [["Science", "is", "what", "we", "understand", "well", "enough", "to", "explain", "to", "a", "computer."], 20]],
  reference='''class Solution:
    def fullJustify(self, words, maxWidth):
        out, i, n = [], 0, len(words)
        while i < n:
            j, width = i, 0
            while j < n and width + len(words[j]) + (j - i) <= maxWidth:
                width += len(words[j])
                j += 1
            gaps = j - i - 1
            if j == n or gaps == 0:
                line = " ".join(words[i:j])
                out.append(line + " " * (maxWidth - len(line)))
            else:
                spaces = maxWidth - width
                q, r = divmod(spaces, gaps)
                line = ""
                for k in range(i, j - 1):
                    line += words[k] + " " * (q + (1 if k - i < r else 0))
                out.append(line + words[j - 1])
            i = j
        return out
''',
  pattern="Greedy line packing + space distribution", complexity="O(total characters)",
  principles=["Greedily take words while width_of_words + (number_of_words − 1) ≤ maxWidth.",
              "For a normal line: spaces = maxWidth − letters; each of the g gaps gets spaces // g, and the first spaces % g gaps get one more.",
              "Last line or a single-word line: join with single spaces and pad on the right.",
              "Repeat from the next unused word."],
  diagram=D("array", rows=[["line 1", ["This", "_ _ _ _", "is", "_ _ _ _", "an"]]], frames=[
      F("'This is an' fits (8 letters + 2 gaps ≤ 16); 'example' would not.", hl={"line 1": [0, 2, 4]}),
      F("16 − 8 = 8 spaces over 2 gaps → 4 and 4.", ok={"line 1": [1, 3]})])),
]
