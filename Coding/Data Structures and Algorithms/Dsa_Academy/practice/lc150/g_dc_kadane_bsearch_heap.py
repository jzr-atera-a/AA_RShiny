from _h import P, E, F, D

QUAD_NODE = '''class Node:
    def __init__(self, val=False, isLeaf=False, topLeft=None, topRight=None, bottomLeft=None, bottomRight=None):
        self.val = val
        self.isLeaf = isLeaf
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomLeft = bottomLeft
        self.bottomRight = bottomRight
'''

PROBLEMS = [

# ── Divide & Conquer ─────────────────────────────────────────────────────────
P("Convert Sorted Array to Binary Search Tree", num=108, method="sortedArrayToBST", sig="nums:int[]", returns="TreeNode", compare="custom",
  statement="""`nums` is sorted in ascending order. Build a **height-balanced** BST from it (the depths of every node's two subtrees differ by at most 1). Any such tree is accepted.""",
  constraints=["1 ≤ nums.length ≤ 10⁴", "strictly increasing"],
  examples=[E([-10, -3, 0, 5, 9], out=[0, -3, 9, -10, None, 5]), E([1, 3], out=[3, 1])],
  hidden=[[[1]], [[1, 2, 3]], [list(range(10))], [list(range(-20, 21, 3))]],
  reference='''class Solution:
    def sortedArrayToBST(self, nums):
        def build(lo, hi):
            if lo > hi:
                return None
            mid = (lo + hi) // 2
            node = TreeNode(nums[mid])
            node.left = build(lo, mid - 1)
            node.right = build(mid + 1, hi)
            return node
        return build(0, len(nums) - 1)

def check(args, got, expected):
    """got is the level-order list; rebuild it, check in-order == nums and balance."""
    nums = args[0]
    if not isinstance(got, list) or not got:
        return nums == []
    nodes = [None if v is None else [v, None, None] for v in got]
    kids = [n for n in nodes[1:]]
    root = nodes[0]
    q, k = [root], 0
    for n in q:
        if n is None:
            continue
        if k < len(kids):
            n[1] = kids[k]; k += 1
        if k < len(kids):
            n[2] = kids[k]; k += 1
        q.extend([n[1], n[2]])
        if len(q) > 10 * len(got) + 10:
            return False
    order = []
    def walk(n):
        if n is None:
            return 0
        hl = walk(n[1])
        order.append(n[0])
        hr = walk(n[2])
        if hl < 0 or hr < 0 or abs(hl - hr) > 1:
            return -1
        return 1 + max(hl, hr)
    return walk(root) >= 0 and order == nums
''',
  pattern="Middle element as root", complexity="O(n) time · O(log n) stack",
  principles=["The middle element becomes the root: equal halves on both sides keep it balanced.",
              "Recursively build the left subtree from the left half and the right subtree from the right half.",
              "Pass index bounds (lo, hi) instead of slicing to stay O(n).",
              "Either middle of an even-length range works."],
  diagram=D("tree", tree=[0, -3, 9, -10, None, 5], frames=[
      F("Middle of [−10, −3, 0, 5, 9] is 0 → root.", hl=[0]),
      F("Left half [−10, −3] → −3 with child −10; right half [5, 9] → 9 with child 5.", ok=[0, -3, 9, -10, 5])])),

P("Sort List", num=148, method="sortList", sig="head:ListNode", returns="ListNode",
  statement="""Sort the linked list in ascending order. Aim for O(n log n) time.""",
  constraints=["0 ≤ n ≤ 5·10⁴"],
  examples=[E([4, 2, 1, 3], out=[1, 2, 3, 4]), E([-1, 5, 3, 4, 0], out=[-1, 0, 3, 4, 5]), E([], out=[])],
  hidden=[[[1]], [[2, 1]], [[3, 3, 1, 1]], [list(range(20, 0, -1))]],
  reference='''class Solution:
    def sortList(self, head):
        if not head or not head.next:
            return head
        slow, fast = head, head.next
        while fast and fast.next:
            slow, fast = slow.next, fast.next.next
        mid, slow.next = slow.next, None
        a, b = self.sortList(head), self.sortList(mid)
        dummy = tail = ListNode()
        while a and b:
            if a.val <= b.val:
                tail.next, a = a, a.next
            else:
                tail.next, b = b, b.next
            tail = tail.next
        tail.next = a or b
        return dummy.next
''',
  pattern="Merge sort on a list", complexity="O(n log n) time · O(log n) stack",
  principles=["Find the middle with slow/fast pointers (start fast at head.next so two nodes split into one + one).",
              "Cut the list in two (slow.next = None).",
              "Sort both halves recursively.",
              "Merge the two sorted halves with a dummy head."],
  diagram=D("list", nodes=[4, 2, 1, 3], frames=[
      F("Split: 4 2 | 1 3.", hl=[0, 1]),
      F("Sort halves: 2 4 and 1 3.", order=[2, 4, 1, 3]),
      F("Merge: 1 2 3 4.", order=[1, 2, 3, 4], ok=[0, 1, 2, 3])]),
  gen='''def gen(rng):
    return [[rng.randint(-10**5, 10**5) for _ in range(50000)]]
'''),

P("Construct Quad Tree", num=427, method="construct", sig="grid:int[][]", returns="QuadTree", preamble=QUAD_NODE,
  statement="""Build a quad tree for the n×n 0/1 grid (n is a power of 2). A node is a leaf with `val` = the value if its whole square has one value; otherwise it has four children: topLeft, topRight, bottomLeft, bottomRight for the four quadrants.

Output: the tree in level order as `[isLeaf, val]` pairs (`val` of an inner node is shown as 1), with `null` for the children of leaves.""",
  constraints=["n = 2^x, 0 ≤ x ≤ 6"],
  examples=[E([[0, 1], [1, 0]], out=[[0, 1], [1, 0], [1, 1], [1, 1], [1, 0]]),
            E([[1, 1, 1, 1, 0, 0, 0, 0], [1, 1, 1, 1, 0, 0, 0, 0], [1, 1, 1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1, 1, 1],
               [1, 1, 1, 1, 0, 0, 0, 0], [1, 1, 1, 1, 0, 0, 0, 0], [1, 1, 1, 1, 0, 0, 0, 0], [1, 1, 1, 1, 0, 0, 0, 0]],
              out=[[0, 1], [1, 1], [0, 1], [1, 1], [1, 0], None, None, None, None, [1, 0], [1, 0], [1, 1], [1, 1]])],
  hidden=[[[[1]]], [[[0, 0], [0, 0]]], [[[1, 1, 0, 0], [1, 1, 0, 0], [0, 0, 1, 1], [0, 0, 1, 0]]]],
  reference='''class Solution:
    def construct(self, grid):
        n = len(grid)
        pre = [[0] * (n + 1) for _ in range(n + 1)]
        for r in range(n):
            for c in range(n):
                pre[r + 1][c + 1] = grid[r][c] + pre[r][c + 1] + pre[r + 1][c] - pre[r][c]
        def total(r, c, s):
            return pre[r + s][c + s] - pre[r][c + s] - pre[r + s][c] + pre[r][c]
        def build(r, c, s):
            t = total(r, c, s)
            if t == 0 or t == s * s:
                return Node(t > 0, True)
            h = s // 2
            return Node(True, False, build(r, c, h), build(r, c + h, h), build(r + h, c, h), build(r + h, c + h, h))
        return build(0, 0, n)
''',
  pattern="Quadrants recursively (+ prefix sums)", complexity="O(n²) with prefix sums",
  principles=["A square is a leaf if all its cells are equal.",
              "Otherwise split it into four half-size squares and build each recursively.",
              "With a 2-D prefix sum, 'all equal' is a O(1) check: the sum is 0 or s².",
              "Order of children: topLeft, topRight, bottomLeft, bottomRight."],
  diagram=D("grid", grid=[[1, 1, 0, 0], [1, 1, 0, 0], [0, 0, 1, 1], [0, 0, 1, 0]], frames=[
      F("Whole grid is mixed → split into four.", hl=[[0, 0], [0, 3], [3, 0], [3, 3]]),
      F("Top-left all 1, top-right all 0, bottom-left all 0 → leaves.", ok=[[0, 0], [0, 1], [1, 0], [1, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 0], [2, 1], [3, 0], [3, 1]]),
      F("Bottom-right is mixed → split once more into four 1×1 leaves.", hl=[[2, 2], [2, 3], [3, 2], [3, 3]])])),

P("Merge k Sorted Lists", reuse="lc23",
  principles=["Put the head of every list in a min-heap keyed by value (add the list index to break ties).",
              "Pop the smallest node, append it to the result, and push its next node.",
              "The heap never holds more than k nodes → O(N log k).",
              "Divide & conquer alternative: merge lists in pairs, halving their number each round."],
  diagram=D("list", nodes=[1, 1, 2, 3, 4, 4, 5, 6], frames=[
      F("Heap holds 1 (list 1), 1 (list 2), 2 (list 3).", hl=[0, 1, 2]),
      F("Pop 1, push 4; pop 1, push 3 …", ok=[0, 1]),
      F("Merged: 1 1 2 3 4 4 5 6.", ok=[0, 1, 2, 3, 4, 5, 6, 7])])),

# ── Kadane's Algorithm ───────────────────────────────────────────────────────
P("Maximum Subarray", num=53, method="maxSubArray", sig="nums:int[]", returns="int",
  statement="""Return the largest sum of a non-empty contiguous subarray.""",
  constraints=["1 ≤ n ≤ 10⁵", "−10⁴ ≤ nums[i] ≤ 10⁴"],
  examples=[E([-2, 1, -3, 4, -1, 2, 1, -5, 4], out=6, note="[4, −1, 2, 1]."), E([1], out=1), E([5, 4, -1, 7, 8], out=23)],
  hidden=[[[-1]], [[-3, -2, -5]], [[0, 0]], [[2, -1, 2, -1, 2]]],
  reference='''class Solution:
    def maxSubArray(self, nums):
        cur = best = nums[0]
        for x in nums[1:]:
            cur = max(x, cur + x)
            best = max(best, cur)
        return best
''',
  pattern="Kadane", complexity="O(n) time · O(1) space",
  principles=["cur = best sum of a subarray that ENDS at the current index.",
              "Either extend the previous one (cur + x) or start fresh at x: cur = max(x, cur + x).",
              "best = the largest cur seen.",
              "Initialise with nums[0] so an all-negative array returns its largest element."],
  diagram=D("array", rows=[["nums", [-2, 1, -3, 4, -1, 2, 1, -5, 4]], ["cur", [-2, 1, -2, 4, 3, 5, 6, 1, 5]]], frames=[
      F("At 4 starting fresh beats extending (−2 + 4).", hl={"cur": [3]}),
      F("Extending: 3, 5, 6 → best 6.", win={"nums": [3, 6]}, ok={"cur": [6]})]),
  gen='''def gen(rng):
    return [[rng.randint(-10**4, 10**4) for _ in range(100000)]]
'''),

P("Maximum Sum Circular Subarray", num=918, method="maxSubarraySumCircular", sig="nums:int[]", returns="int",
  statement="""`nums` is circular (the end wraps to the start). Return the maximum sum of a non-empty subarray, using each element at most once.""",
  constraints=["1 ≤ n ≤ 3·10⁴", "−3·10⁴ ≤ nums[i] ≤ 3·10⁴"],
  examples=[E([1, -2, 3, -2], out=3), E([5, -3, 5], out=10, note="[5, 5] wrapping around."), E([-3, -2, -3], out=-2)],
  hidden=[[[1]], [[3, -1, 2, -1]], [[3, -2, 2, -3]], [[-2, 4, -5, 4, -5, 9, 4]]],
  reference='''class Solution:
    def maxSubarraySumCircular(self, nums):
        total = 0
        cur_max = cur_min = 0
        best_max, best_min = nums[0], nums[0]
        for x in nums:
            cur_max = max(x, cur_max + x)
            best_max = max(best_max, cur_max)
            cur_min = min(x, cur_min + x)
            best_min = min(best_min, cur_min)
            total += x
        return best_max if best_max < 0 else max(best_max, total - best_min)
''',
  pattern="Kadane for max and min", complexity="O(n) time · O(1) space",
  principles=["Case 1: the best subarray does not wrap → ordinary Kadane maximum.",
              "Case 2: it wraps → it is everything EXCEPT a middle subarray, so total − (minimum subarray).",
              "Run Kadane for the maximum and for the minimum in the same pass.",
              "If every number is negative, case 2 would choose an empty subarray — return the normal maximum."],
  diagram=D("array", rows=[["nums", [5, -3, 5]]], frames=[
      F("Normal Kadane maximum (no wrap): [5, −3, 5] = 7.", win={"nums": [0, 2]}),
      F("Minimum subarray [−3] = −3; total 7 − (−3) = 10 (wrap 5 + 5).", bad={"nums": [1]}, ok={"nums": [0, 2]})]),
  gen='''def gen(rng):
    return [[rng.randint(-30000, 30000) for _ in range(30000)]]
'''),

# ── Binary Search ────────────────────────────────────────────────────────────
P("Search Insert Position", num=35, method="searchInsert", sig="nums:int[], target:int", returns="int",
  statement="""`nums` is sorted with distinct values. Return the index of `target`, or the index where it would be inserted to keep the order. O(log n).""",
  constraints=["1 ≤ n ≤ 10⁴"],
  examples=[E([1, 3, 5, 6], 5, out=2), E([1, 3, 5, 6], 2, out=1), E([1, 3, 5, 6], 7, out=4)],
  hidden=[[[1], 0], [[1], 1], [[1], 2], [[1, 3, 5, 6], 0], [[-5, -1, 2], -1]],
  reference='''class Solution:
    def searchInsert(self, nums, target):
        lo, hi = 0, len(nums)
        while lo < hi:
            mid = (lo + hi) // 2
            if nums[mid] < target:
                lo = mid + 1
            else:
                hi = mid
        return lo
''',
  pattern="First index with nums[i] ≥ target", complexity="O(log n)",
  principles=["The answer is the first index whose value is ≥ target (lower bound).",
              "Search on [lo, hi) with hi = n so 'insert at the end' is possible.",
              "nums[mid] < target → the answer is right of mid: lo = mid + 1; else hi = mid.",
              "lo == hi is the answer (bisect_left)."],
  diagram=D("array", rows=[["nums", [1, 3, 5, 6]]], frames=[
      F("target 2: mid = 2 (5 ≥ 2) → hi = 2.", ptr={"nums": {"lo": 0, "mid": 2, "hi": 3}}),
      F("mid = 1 (3 ≥ 2) → hi = 1; mid = 0 (1 < 2) → lo = 1.", ptr={"nums": {"lo": 1, "hi": 1}}, ok={"nums": [1]})]),
  gen='''def gen(rng):
    return [sorted(rng.sample(range(-10**6, 10**6), 10000)), 12345]
'''),

P("Search a 2D Matrix", num=74, method="searchMatrix", sig="matrix:int[][], target:int", returns="bool",
  statement="""Each row is sorted and the first value of each row is greater than the last value of the previous row. Return whether `target` is in the matrix, in O(log(m·n)).""",
  constraints=["1 ≤ m, n ≤ 100"],
  examples=[E([[1, 3, 5, 7], [10, 11, 16, 20], [23, 30, 34, 60]], 3, out=True), E([[1, 3, 5, 7], [10, 11, 16, 20], [23, 30, 34, 60]], 13, out=False)],
  hidden=[[[[1]], 1], [[[1]], 2], [[[1, 3]], 3], [[[1], [3]], 3], [[[1, 2, 3], [4, 5, 6]], 0]],
  reference='''class Solution:
    def searchMatrix(self, matrix, target):
        m, n = len(matrix), len(matrix[0])
        lo, hi = 0, m * n - 1
        while lo <= hi:
            mid = (lo + hi) // 2
            v = matrix[mid // n][mid % n]
            if v == target:
                return True
            if v < target:
                lo = mid + 1
            else:
                hi = mid - 1
        return False
''',
  pattern="Treat the matrix as one sorted array", complexity="O(log(m·n))",
  principles=["Read row by row, the matrix is one sorted array of length m·n.",
              "Index k corresponds to (k // n, k % n).",
              "Ordinary binary search on k in [0, m·n − 1].",
              "No need to search rows and columns separately."],
  diagram=D("grid", grid=[[1, 3, 5, 7], [10, 11, 16, 20], [23, 30, 34, 60]], frames=[
      F("mid = 5 → (1, 1) = 11 > 3 → search left.", hl=[[1, 1]]),
      F("mid = 2 → (0, 2) = 5 > 3; mid = 0 → 1 < 3; mid = 1 → 3 found.", ok=[[0, 1]])])),

P("Find Peak Element", reuse="lc162",
  principles=["Imagine nums[−1] = nums[n] = −∞: a peak always exists.",
              "If nums[mid] < nums[mid + 1] you are on a rising slope: a peak lies to the right.",
              "Otherwise a peak lies at mid or to its left.",
              "Binary search on that rule → O(log n)."],
  diagram=D("array", rows=[["nums", [1, 2, 1, 3, 5, 6, 4]]], frames=[
      F("mid = 3: 3 < 5 → rising, go right.", ptr={"nums": {"mid": 3}}),
      F("mid = 5: 6 > 4 → peak at or left of 5 → 6 is a peak.", ok={"nums": [5]})])),

P("Search in Rotated Sorted Array", reuse="lc33",
  principles=["After rotation, at least one half around mid is sorted.",
              "If nums[lo] ≤ nums[mid] the left half is sorted: keep it if target lies within [nums[lo], nums[mid]).",
              "Otherwise the right half is sorted: keep it if target lies within (nums[mid], nums[hi]].",
              "Discard the other half each step → O(log n)."],
  diagram=D("array", rows=[["nums", [4, 5, 6, 7, 0, 1, 2]]], frames=[
      F("target 0, mid = 7: left half 4..7 sorted, 0 not in it → go right.", win={"nums": [0, 3]}, bad={"nums": [0, 1, 2, 3]}),
      F("Right half [0, 1, 2]: found 0 at index 4.", ok={"nums": [4]})])),

P("Find First and Last Position of Element in Sorted Array", num=34, method="searchRange", sig="nums:int[], target:int", returns="int[]",
  statement="""`nums` is sorted (non-decreasing). Return `[first, last]` positions of `target`, or `[-1, -1]`. O(log n).""",
  constraints=["0 ≤ n ≤ 10⁵"],
  examples=[E([5, 7, 7, 8, 8, 10], 8, out=[3, 4]), E([5, 7, 7, 8, 8, 10], 6, out=[-1, -1]), E([], 0, out=[-1, -1])],
  hidden=[[[1], 1], [[2, 2], 2], [[1, 2, 3], 3], [[1, 1, 1, 2, 2], 1]],
  reference='''from bisect import bisect_left
class Solution:
    def searchRange(self, nums, target):
        lo = bisect_left(nums, target)
        if lo == len(nums) or nums[lo] != target:
            return [-1, -1]
        return [lo, bisect_left(nums, target + 1) - 1]
''',
  pattern="Two lower-bound searches", complexity="O(log n)",
  principles=["first = the first index with value ≥ target (lower bound).",
              "If that index is past the end or holds another value, target is absent.",
              "last = (first index with value ≥ target + 1) − 1 — the same search again.",
              "Writing one lower_bound helper avoids two subtly different loops."],
  diagram=D("array", rows=[["nums", [5, 7, 7, 8, 8, 10]]], frames=[
      F("lower_bound(8) = 3.", ok={"nums": [3]}),
      F("lower_bound(9) = 5 → last = 4.", ok={"nums": [3, 4]}, hl={"nums": [5]})]),
  gen='''def gen(rng):
    return [sorted(rng.randint(0, 1000) for _ in range(100000)), 500]
'''),

P("Find Minimum in Rotated Sorted Array", reuse="lc153",
  principles=["Compare nums[mid] with nums[hi].",
              "nums[mid] > nums[hi]: the rotation point (minimum) is right of mid → lo = mid + 1.",
              "Otherwise the minimum is at mid or to its left → hi = mid.",
              "When lo == hi, that is the minimum."],
  diagram=D("array", rows=[["nums", [3, 4, 5, 1, 2]]], frames=[
      F("mid = 5 > 2 → minimum is right of mid.", ptr={"nums": {"lo": 0, "mid": 2, "hi": 4}}),
      F("lo = 3, mid = 1 ≤ 2 → hi = 3 → minimum 1.", ok={"nums": [3]})])),

P("Median of Two Sorted Arrays", num=4, method="findMedianSortedArrays", sig="nums1:int[], nums2:int[]", returns="float", compare="float",
  statement="""Return the median of the two sorted arrays combined, in O(log(m + n)).""",
  constraints=["0 ≤ m, n ≤ 1000", "1 ≤ m + n"],
  examples=[E([1, 3], [2], out=2.0), E([1, 2], [3, 4], out=2.5)],
  hidden=[[[], [1]], [[2], []], [[1, 1], [1, 1]], [[1, 2, 3, 4, 5], [6, 7, 8, 9]], [[-5, 3, 6, 12, 15], [-12, -10, -6, -3, 4, 10]]],
  reference='''class Solution:
    def findMedianSortedArrays(self, nums1, nums2):
        a, b = (nums1, nums2) if len(nums1) <= len(nums2) else (nums2, nums1)
        m, n = len(a), len(b)
        half = (m + n + 1) // 2
        lo, hi = 0, m
        while lo <= hi:
            i = (lo + hi) // 2
            j = half - i
            a_left = a[i - 1] if i > 0 else float("-inf")
            a_right = a[i] if i < m else float("inf")
            b_left = b[j - 1] if j > 0 else float("-inf")
            b_right = b[j] if j < n else float("inf")
            if a_left <= b_right and b_left <= a_right:
                if (m + n) % 2:
                    return float(max(a_left, b_left))
                return (max(a_left, b_left) + min(a_right, b_right)) / 2
            if a_left > b_right:
                hi = i - 1
            else:
                lo = i + 1
''',
  pattern="Binary search on the partition", complexity="O(log min(m, n))",
  principles=["Split both arrays so the left parts together hold half of all elements.",
              "Choose i elements from the smaller array, then j = half − i from the other.",
              "The split is right when a[i−1] ≤ b[j] and b[j−1] ≤ a[i]; binary search i on that condition.",
              "Median = max of the left parts (odd total) or the average of max-left and min-right (even total)."],
  diagram=D("array", rows=[["nums1", [1, 2]], ["nums2", [3, 4]]], frames=[
      F("half = 2. Try i = 1, j = 1: 1 | 2 and 3 | 4 → 3 > 2 is wrong.", hl={"nums1": [0], "nums2": [0]}),
      F("i = 2, j = 0: left = {1, 2}, right = {3, 4} → (2 + 3) / 2 = 2.5.", ok={"nums1": [0, 1]})])),

# ── Heap ─────────────────────────────────────────────────────────────────────
P("Kth Largest Element in an Array", reuse="lc215",
  principles=["Keep a min-heap of the k largest values seen so far.",
              "Push each value; if the heap grows beyond k, pop the smallest.",
              "At the end the top of the heap is the k-th largest.",
              "Quickselect gives O(n) average time."],
  diagram=D("tree", tree=[4, 5, 6], frames=[
      F("[3,2,1,5,6,4], k = 2: heap keeps the two largest.", hl=[5, 6]),
      F("Top of the min-heap = 5 = 2nd largest.", ok=[5])])),

P("IPO", num=502, method="findMaximizedCapital", sig="k:int, w:int, profits:int[], capital:int[]", returns="int",
  statement="""You start with capital `w` and may finish at most `k` distinct projects. Project `i` needs capital `capital[i]` to start and adds `profits[i]` to your capital when finished. Return the maximum final capital.""",
  constraints=["1 ≤ k ≤ 10⁵", "1 ≤ n ≤ 10⁵"],
  examples=[E(2, 0, [1, 2, 3], [0, 1, 1], out=4), E(3, 0, [1, 2, 3], [0, 1, 2], out=6)],
  hidden=[[1, 0, [1, 2, 3], [1, 1, 2]], [10, 0, [1, 2, 3], [0, 1, 2]], [1, 2, [1, 2, 3], [1, 1, 2]], [2, 1, [5, 1], [3, 0]]],
  reference='''import heapq
class Solution:
    def findMaximizedCapital(self, k, w, profits, capital):
        projects = sorted(zip(capital, profits))
        heap, i = [], 0
        for _ in range(k):
            while i < len(projects) and projects[i][0] <= w:
                heapq.heappush(heap, -projects[i][1])
                i += 1
            if not heap:
                break
            w -= heapq.heappop(heap)
        return w
''',
  pattern="Sort by capital + max-heap of profits", complexity="O(n log n)",
  principles=["Sort projects by required capital.",
              "Before each choice, push the profits of every project you can now afford into a max-heap.",
              "Take the most profitable affordable project (greedy) — more capital never hurts later choices.",
              "Stop after k projects or when nothing is affordable."],
  diagram=D("array", rows=[["capital", [0, 1, 1]], ["profit", [1, 2, 3]]], frames=[
      F("w = 0: only project 0 is affordable → w = 1.", ok={"profit": [0]}),
      F("w = 1: projects 1 and 2 → take profit 3 → w = 4.", ok={"profit": [0, 2]}, hl={"profit": [1]})]),
  gen='''def gen(rng):
    n = 100000
    return [n // 2, 0, [rng.randint(0, 10**4) for _ in range(n)], [rng.randint(0, 10**5) for _ in range(n)]]
'''),

P("Find K Pairs with Smallest Sums", num=373, method="kSmallestPairs", sig="nums1:int[], nums2:int[], k:int", returns="int[][]", compare="custom",
  statement="""Both arrays are sorted. Return the `k` pairs `[u, v]` (u from nums1, v from nums2) with the smallest sums. Pairs with equal sums may be returned in any order.""",
  constraints=["1 ≤ lengths ≤ 10⁵", "1 ≤ k ≤ 10⁴", "k ≤ m·n"],
  examples=[E([1, 7, 11], [2, 4, 6], 3, out=[[1, 2], [1, 4], [1, 6]]), E([1, 1, 2], [1, 2, 3], 2, out=[[1, 1], [1, 1]])],
  hidden=[[[1, 2], [3], 2], [[1], [1], 1], [[-10, -4, 0, 0, 6], [3, 5, 6, 7, 8, 100], 10]],
  reference='''import heapq
from collections import Counter
class Solution:
    def kSmallestPairs(self, nums1, nums2, k):
        heap = [(nums1[i] + nums2[0], i, 0) for i in range(min(k, len(nums1)))]
        heapq.heapify(heap)
        out = []
        while heap and len(out) < k:
            _, i, j = heapq.heappop(heap)
            out.append([nums1[i], nums2[j]])
            if j + 1 < len(nums2):
                heapq.heappush(heap, (nums1[i] + nums2[j + 1], i, j + 1))
        return out

def check(args, got, expected):
    nums1, nums2, k = args
    if not isinstance(got, list) or len(got) != len(expected):
        return False
    if sorted(u + v for u, v in got) != sorted(u + v for u, v in expected):
        return False
    c1, c2 = Counter(nums1), Counter(nums2)
    for (u, v), cnt in Counter(map(tuple, got)).items():
        if cnt > c1[u] * c2[v]:
            return False
    return True
''',
  pattern="Min-heap frontier", complexity="O(k log k)",
  principles=["Think of an m×n grid of sums: row i is nums1[i] + nums2[·], sorted left to right.",
              "Start the heap with the first column (nums1[i] + nums2[0]) for the first k rows.",
              "Pop the smallest; push the next pair in the same row (j + 1).",
              "After k pops you have the k smallest — the heap stays at most k big."],
  diagram=D("grid", grid=[[3, 5, 7], [9, 11, 13], [13, 15, 17]], frames=[
      F("Sums nums1[i] + nums2[j]. Heap starts with the first column.", hl=[[0, 0], [1, 0], [2, 0]]),
      F("Pop 3 → push 5; pop 5 → push 7.", ok=[[0, 0], [0, 1]], hl=[[0, 2]]),
      F("k = 3 pairs: [1,2], [1,4], [1,6].", ok=[[0, 0], [0, 1], [0, 2]])]),
  gen='''def gen(rng):
    return [sorted(rng.randint(-10**9, 10**9) for _ in range(100000)), sorted(rng.randint(-10**9, 10**9) for _ in range(100000)), 10000]
'''),

P("Find Median from Data Stream", reuse="lc295",
  principles=["Keep the smaller half in a max-heap (store negatives) and the larger half in a min-heap.",
              "addNum: push into the max-heap, move its top to the min-heap, and rebalance so the max-heap has the same size or one more.",
              "findMedian: the max-heap's top (odd count) or the average of both tops (even count).",
              "O(log n) per add, O(1) per median."],
  diagram=D("tree", tree=[2, 1, 3], frames=[
      F("Lower half {1, 2} in a max-heap, upper half {3} in a min-heap.", hl=[2]),
      F("Odd count → median = top of the lower half = 2.", ok=[2])])),
]
