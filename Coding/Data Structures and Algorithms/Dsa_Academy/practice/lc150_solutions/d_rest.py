# Divide & conquer, Kadane, binary search, heap, bits, math, 1-D and multidimensional DP.
from ._s import S

SOL = {
"lc108": [S("Standard", "Insert values one by one into a BST", "O(n²) worst", "O(n)",
 "Inserting a sorted array into a plain BST builds a chain. Taking the middle element as the root (optimal) keeps it balanced. This version inserts in middle-first (breadth) order to stay balanced.",
 '''
class Solution:
    def sortedArrayToBST(self, nums):
        root = None
        def insert(root, v):
            if not root:
                return TreeNode(v)
            if v < root.val: root.left = insert(root.left, v)
            else: root.right = insert(root.right, v)
            return root
        q = deque([(0, len(nums) - 1)])
        while q:                                  # middles first, so the tree stays balanced
            lo, hi = q.popleft()
            if lo > hi:
                continue
            mid = (lo + hi) // 2
            root = insert(root, nums[mid])
            q.append((lo, mid - 1)); q.append((mid + 1, hi))
        return root
''')],
"lc148": [S("Standard", "Copy values, sort, write back", "O(n log n)", "O(n)",
 "Read the values into a list, sort it with the built-in sort and write them back. Merge sort on the list itself avoids the copy.",
 '''
class Solution:
    def sortList(self, head):
        vals, p = [], head
        while p:
            vals.append(p.val); p = p.next
        vals.sort()
        p = head
        for v in vals:
            p.val = v; p = p.next
        return head
''')],
"lc427": [S("Standard", "Recursive split, scan each square", "O(n² log n)", "O(log n)",
 "If every cell of a square has the same value it is a leaf; otherwise split it into four. Prefix sums (optimal) test a square in O(1).",
 '''
class Solution:
    def construct(self, grid):
        def build(r, c, size):
            first = grid[r][c]
            if all(grid[i][j] == first for i in range(r, r + size) for j in range(c, c + size)):
                return Node(first == 1, True)
            h = size // 2
            return Node(True, False, build(r, c, h), build(r, c + h, h), build(r + h, c, h), build(r + h, c + h, h))
        return build(0, 0, len(grid))
''')],
"lc23": [
 S("Your idea", "Pull the smallest head from all lists", "O(N · k)", "O(1)",
 "Your plan: keep the current value, pull every head equal to it, then move to the next smallest head. That is the k-way merge; scanning k heads per step costs O(k), so the total is O(N · k).",
 '''
class Solution:
    def mergeKLists(self, lists):
        heads = [l for l in lists if l]
        dummy = tail = ListNode()
        while heads:
            i = min(range(len(heads)), key=lambda j: heads[j].val)   # O(k) scan for the smallest head
            node = heads[i]
            tail.next = node; tail = node
            if node.next:
                heads[i] = node.next
            else:
                heads.pop(i)
        return dummy.next
'''),
 S("Standard", "Heap of the current heads", "O(N log k)", "O(k)",
 "Your idea with a min-heap: the smallest head comes out in O(log k). The index breaks ties so nodes are never compared.",
 '''
class Solution:
    def mergeKLists(self, lists):
        heap = [(node.val, i, node) for i, node in enumerate(lists) if node]
        heapq.heapify(heap)
        dummy = tail = ListNode()
        while heap:
            val, i, node = heapq.heappop(heap)
            tail.next = node; tail = node
            if node.next:
                heapq.heappush(heap, (node.next.val, i, node.next))
        return dummy.next
'''),
 S("Optimal", "Divide and conquer: merge in pairs", "O(N log k)", "O(1)",
 "Merge lists in pairs, then pairs of results, like merge sort: log k rounds, each touching every node once, and no extra memory.",
 '''
class Solution:
    def mergeKLists(self, lists):
        if not lists:
            return None
        def merge2(a, b):
            dummy = tail = ListNode()
            while a and b:
                if a.val <= b.val:
                    tail.next, a = a, a.next
                else:
                    tail.next, b = b, b.next
                tail = tail.next
            tail.next = a or b
            return dummy.next
        step = 1
        while step < len(lists):
            for i in range(0, len(lists) - step, step * 2):
                lists[i] = merge2(lists[i], lists[i + step])
            step *= 2
        return lists[0]
''')],
"lc53": [S("Standard", "Prefix sums, best difference", "O(n)", "O(n)",
 "The best subarray sum is the largest prefix[j] − prefix[i] with i < j. Kadane does the same with one running variable.",
 '''
class Solution:
    def maxSubArray(self, nums):
        best, low, pre = float("-inf"), 0, 0
        prefix = [0]
        for x in nums:
            prefix.append(prefix[-1] + x)
        for p in prefix[1:]:
            best = max(best, p - low)
            low = min(low, p)
        return best
''')],
"lc918": [S("Standard", "Every rotation with Kadane", "O(n²)", "O(1)",
 "Run Kadane from every starting index around the circle. The optimal answer is max(best subarray, total − worst subarray).",
 '''
class Solution:
    def maxSubarraySumCircular(self, nums):
        n, best = len(nums), float("-inf")
        for s in range(n):
            cur = 0
            for k in range(n):
                x = nums[(s + k) % n]
                cur = max(x, cur + x)
                best = max(best, cur)
        return best
''')],
"lc35": [S("Standard", "Linear scan", "O(n)", "O(1)",
 "Return the first index whose value is at least the target. Binary search is O(log n).",
 '''
class Solution:
    def searchInsert(self, nums, target):
        for i, x in enumerate(nums):
            if x >= target:
                return i
        return len(nums)
''')],
"lc74": [S("Standard", "Binary search the row, then the column", "O(log m + log n)", "O(1)",
 "Find the last row whose first value is ≤ target, then binary-search inside it.",
 '''
class Solution:
    def searchMatrix(self, matrix, target):
        r = bisect.bisect_right([row[0] for row in matrix], target) - 1
        if r < 0:
            return False
        c = bisect.bisect_left(matrix[r], target)
        return c < len(matrix[r]) and matrix[r][c] == target
''')],
"lc162": [S("Standard", "Linear scan", "O(n)", "O(1)",
 "The first index whose next value is smaller is a peak. Binary search on the slope is O(log n).",
 '''
class Solution:
    def findPeakElement(self, nums):
        for i in range(len(nums) - 1):
            if nums[i] > nums[i + 1]:
                return i
        return len(nums) - 1
''')],
"lc33": [S("Standard", "Find the rotation point, then binary search", "O(log n)", "O(1)",
 "Two binary searches: one for the smallest element, one in the correct half. The optimal version does it in a single search.",
 '''
class Solution:
    def search(self, nums, target):
        lo, hi = 0, len(nums) - 1
        while lo < hi:                        # index of the minimum
            mid = (lo + hi) // 2
            if nums[mid] > nums[hi]: lo = mid + 1
            else: hi = mid
        rot = lo
        n = len(nums)
        lo, hi = 0, n - 1
        while lo <= hi:                       # search the unrotated order
            mid = (lo + hi) // 2
            v = nums[(mid + rot) % n]
            if v == target: return (mid + rot) % n
            if v < target: lo = mid + 1
            else: hi = mid - 1
        return -1
''')],
"lc34": [S("Standard", "Find one, then expand", "O(log n + k)", "O(1)",
 "Binary-search any occurrence, then walk left and right. Two binary searches for the bounds keep it O(log n).",
 '''
class Solution:
    def searchRange(self, nums, target):
        i = bisect.bisect_left(nums, target)
        if i == len(nums) or nums[i] != target:
            return [-1, -1]
        j = i
        while j + 1 < len(nums) and nums[j + 1] == target:
            j += 1
        return [i, j]
''')],
"lc153": [S("Standard", "Linear scan for the drop", "O(n)", "O(1)",
 "The minimum is the first element smaller than its predecessor (or the first element).",
 '''
class Solution:
    def findMin(self, nums):
        for i in range(1, len(nums)):
            if nums[i] < nums[i - 1]:
                return nums[i]
        return nums[0]
''')],
"lc4": [S("Standard", "Merge until the middle", "O(m + n)", "O(1)",
 "Walk both arrays like a merge, keeping only the two middle values. The binary search on the partition is O(log min(m, n)).",
 '''
class Solution:
    def findMedianSortedArrays(self, nums1, nums2):
        total = len(nums1) + len(nums2)
        i = j = 0
        prev = cur = 0
        for _ in range(total // 2 + 1):
            prev = cur
            if j >= len(nums2) or (i < len(nums1) and nums1[i] <= nums2[j]):
                cur = nums1[i]; i += 1
            else:
                cur = nums2[j]; j += 1
        return float(cur) if total % 2 else (prev + cur) / 2
''')],
"lc215": [S("Standard", "Sort", "O(n log n)", "O(n)",
 "Sort and index from the end. A size-k heap is O(n log k); quickselect is O(n) on average.",
 '''
class Solution:
    def findKthLargest(self, nums, k):
        return sorted(nums)[-k]
''')],
"lc502": [S("Standard", "Scan all projects each round", "O(n · k)", "O(n)",
 "Each round, look through every unused project you can afford and take the most profitable one.",
 '''
class Solution:
    def findMaximizedCapital(self, k, w, profits, capital):
        used = [False] * len(profits)
        for _ in range(k):
            best = -1
            for i in range(len(profits)):
                if not used[i] and capital[i] <= w and (best < 0 or profits[i] > profits[best]):
                    best = i
            if best < 0:
                break
            used[best] = True
            w += profits[best]
        return w
'''),
 S("Optimal", "Sort by capital + max-heap of affordable profits", "O(n log n + k log n)", "O(n)",
 "Greedy is safe because profits are never negative. Sorted by required capital, projects are pushed into a max-heap as they become affordable; each round pops the best.",
 '''
class Solution:
    def findMaximizedCapital(self, k, w, profits, capital):
        projects = sorted(zip(capital, profits))
        available, i = [], 0
        for _ in range(k):
            while i < len(projects) and projects[i][0] <= w:     # unlock affordable projects
                heapq.heappush(available, -projects[i][1]); i += 1
            if not available:
                break
            w -= heapq.heappop(available)                        # most profitable affordable one
        return w
''')],
"lc373": [S("Standard", "All pairs, sorted", "O(m · n log(m · n))", "O(m · n)",
 "Build every pair and sort by sum. Only feasible for small arrays; the frontier heap needs O(k log k).",
 '''
class Solution:
    def kSmallestPairs(self, nums1, nums2, k):
        pairs = [[a, b] for a in nums1[:k] for b in nums2[:k]]   # only the first k of each can matter
        pairs.sort(key=lambda p: p[0] + p[1])
        return pairs[:k]
''')],
"lc295": [S("Standard", "Sorted list with insort", "O(n) per add, O(1) median", "O(n)",
 "Keep the numbers sorted with bisect.insort; the middle is then an index. Two heaps make each add O(log n).",
 '''
class MedianFinder:
    def __init__(self):
        self.a = []
    def addNum(self, num):
        bisect.insort(self.a, num)          # O(n) shift
    def findMedian(self):
        n = len(self.a)
        return float(self.a[n // 2]) if n % 2 else (self.a[n // 2 - 1] + self.a[n // 2]) / 2
''')],
"lc67": [S("Standard", "Convert to integers", "O(m + n)", "O(m + n)",
 "Python can parse binary with int(x, 2) and print it back with bin(). The optimal version adds digit by digit with a carry.",
 '''
class Solution:
    def addBinary(self, a, b):
        return bin(int(a, 2) + int(b, 2))[2:]
''')],
"lc190": [S("Standard", "Reverse the binary string", "O(32)", "O(32)",
 "Format as 32 binary digits, reverse the string and parse it.",
 '''
class Solution:
    def reverseBits(self, n):
        return int(format(n, "032b")[::-1], 2)
''')],
"lc191": [S("Standard", "Test each of the 32 bits", "O(32)", "O(1)",
 "Shift through every bit and count the ones. Kernighan's n & (n − 1) loops once per set bit.",
 '''
class Solution:
    def hammingWeight(self, n):
        return sum((n >> b) & 1 for b in range(32))
''')],
"lc136": [S("Standard", "Count with a hash map", "O(n)", "O(n)",
 "Count every value and return the one seen once. XOR does it in O(1) memory.",
 '''
class Solution:
    def singleNumber(self, nums):
        c = Counter(nums)
        return next(x for x in c if c[x] == 1)
''')],
"lc137": [S("Standard", "Count each bit modulo 3", "O(32 · n)", "O(1)",
 "For every bit position, the number of ones is a multiple of 3 plus the single number's bit. Rebuild it and fix the sign.",
 '''
class Solution:
    def singleNumber(self, nums):
        ans = 0
        for b in range(32):
            if sum((x >> b) & 1 for x in nums) % 3:
                ans |= 1 << b                     # set bit b
        return ans - (1 << 32) if ans >= 1 << 31 else ans
'''),
 S("Optimal", "ones / twos state machine", "O(n)", "O(1)",
 "Two masks count every bit modulo 3 at once: (ones, twos) goes (0,0) → (1,0) → (0,1) → (0,0). Bits seen 3k+1 times end in ones.",
 '''
class Solution:
    def singleNumber(self, nums):
        ones = twos = 0
        for x in nums:
            ones = (ones ^ x) & ~twos
            twos = (twos ^ x) & ~ones
        return ones
''')],
"lc201": [
 S("Your idea", "Keep only bits that never become zero", "O(log right)", "O(1)",
 "Your reasoning: any zero in the range clears that bit, so only bits that stay 1 throughout survive. Those are exactly the common binary prefix of left and right: shift both until they match, then shift back.",
 '''
class Solution:
    def rangeBitwiseAnd(self, left, right):
        shift = 0
        while left < right:            # they still differ in a low bit
            left >>= 1
            right >>= 1
            shift += 1
        return left << shift           # common prefix with zeros after it
'''),
 S("Standard", "AND every number (small ranges only)", "O(right − left)", "O(1)",
 "Loop over the range and AND everything; stop early once the result is 0. Up to 2·10⁹ steps in the worst case.",
 '''
class Solution:
    def rangeBitwiseAnd(self, left, right):
        res = left
        for x in range(left + 1, right + 1):
            res &= x
            if res == 0:
                break
        return res
''')],
"lc9": [S("Standard", "Compare with the reversed string", "O(log x)", "O(log x)",
 "Turn the number into a string and compare it with its reverse. Reversing half the digits arithmetically uses O(1) memory.",
 '''
class Solution:
    def isPalindrome(self, x):
        s = str(x)
        return s == s[::-1]
''')],
"lc66": [S("Standard", "Convert to an integer and back", "O(n)", "O(n)",
 "Join the digits, add one, split again. The optimal version propagates the carry from the end.",
 '''
class Solution:
    def plusOne(self, digits):
        return [int(c) for c in str(int("".join(map(str, digits))) + 1)]
''')],
"lc172": [S("Standard", "Count factors of 5 in each number", "O(n log n)", "O(1)",
 "Every trailing zero needs a factor 10 = 2·5, and fives are rarer. Count the fives in 1..n one by one; summing n/5 + n/25 + … is O(log n).",
 '''
class Solution:
    def trailingZeroes(self, n):
        count = 0
        for i in range(5, n + 1, 5):
            while i % 5 == 0:
                count += 1; i //= 5
        return count
''')],
"lc69": [S("Standard", "Count up", "O(√x)", "O(1)",
 "Increase r while (r + 1)² ≤ x. Binary search (optimal) needs about 31 steps.",
 '''
class Solution:
    def mySqrt(self, x):
        r = 0
        while (r + 1) * (r + 1) <= x:
            r += 1
        return r
''')],
"lc50": [S("Standard", "Recursive fast power", "O(log |n|)", "O(log |n|) stack",
 "x^n = (x^(n/2))², times x when n is odd; negative n inverts x. The iterative version (optimal) needs no stack.",
 '''
class Solution:
    def myPow(self, x, n):
        if n < 0:
            return 1 / self.myPow(x, -n)
        if n == 0:
            return 1.0
        half = self.myPow(x, n // 2)
        return half * half * (x if n % 2 else 1)
''')],
"lc149": [S("Standard", "Every pair defines a line; count points on it", "O(n³)", "O(1)",
 "For each pair, count the points collinear with it (cross product zero). Grouping slopes from each point in a hash map is O(n²).",
 '''
class Solution:
    def maxPoints(self, points):
        n = len(points)
        if n <= 2:
            return n
        best = 2
        for i in range(n):
            for j in range(i + 1, n):
                (x1, y1), (x2, y2) = points[i], points[j]
                cnt = sum((x2 - x1) * (y - y1) == (y2 - y1) * (x - x1) for x, y in points)
                best = max(best, cnt)
        return best
''')],
"lc70": [S("Standard", "Memoised recursion", "O(n)", "O(n)",
 "ways(n) = ways(n − 1) + ways(n − 2), cached. Two rolling variables (optimal) need O(1) memory.",
 '''
class Solution:
    def climbStairs(self, n):
        @functools.lru_cache(None)
        def ways(k):
            return 1 if k <= 1 else ways(k - 1) + ways(k - 2)
        return ways(n)
''')],
"lc198": [S("Standard", "DP array", "O(n)", "O(n)",
 "dp[i] = max(dp[i − 1], dp[i − 2] + nums[i]); keep only the last two values to get O(1) memory.",
 '''
class Solution:
    def rob(self, nums):
        dp = [0] * (len(nums) + 1)
        dp[1] = nums[0]
        for i in range(2, len(nums) + 1):
            dp[i] = max(dp[i - 1], dp[i - 2] + nums[i - 1])
        return dp[-1]
''')],
"lc139": [S("Standard", "DP over every split point", "O(n² · L)", "O(n)",
 "dp[i] is True if s[:i] can be segmented: try every j < i with dp[j] and s[j:i] in the dictionary. Limiting j to the dictionary's word lengths is faster.",
 '''
class Solution:
    def wordBreak(self, s, wordDict):
        words = set(wordDict)
        dp = [True] + [False] * len(s)
        for i in range(1, len(s) + 1):
            dp[i] = any(dp[j] and s[j:i] in words for j in range(i))
        return dp[-1]
''')],
"lc322": [S("Standard", "Memoised recursion", "O(amount · coins)", "O(amount) stack",
 "fewest(a) = 1 + min(fewest(a − c)); the bottom-up table (optimal) avoids deep recursion.",
 '''
class Solution:
    def coinChange(self, coins, amount):
        import sys
        sys.setrecursionlimit(20000)
        @functools.lru_cache(None)
        def f(a):
            if a == 0:
                return 0
            best = min((f(a - c) for c in coins if c <= a), default=float("inf"))
            return best + 1
        r = f(amount)
        return -1 if r == float("inf") else r
''')],
"lc300": [S("Standard", "O(n²) DP", "O(n²)", "O(n)",
 "dp[i] = 1 + max(dp[j]) over j < i with nums[j] < nums[i]. Patience sorting with binary search (optimal) is O(n log n).",
 '''
class Solution:
    def lengthOfLIS(self, nums):
        dp = [1] * len(nums)
        for i in range(len(nums)):
            for j in range(i):
                if nums[j] < nums[i]:
                    dp[i] = max(dp[i], dp[j] + 1)
        return max(dp)
''')],
"lc120": [S("Standard", "Top-down DP table", "O(n²)", "O(n²)",
 "Each cell adds the smaller of the two cells above it; the answer is the smallest value in the last row. Bottom-up with one row (optimal) uses O(n).",
 '''
class Solution:
    def minimumTotal(self, triangle):
        dp = [row[:] for row in triangle]
        for i in range(1, len(dp)):
            for j in range(len(dp[i])):
                up = [dp[i - 1][k] for k in (j - 1, j) if 0 <= k < len(dp[i - 1])]
                dp[i][j] += min(up)
        return min(dp[-1])
''')],
"lc64": [S("Standard", "Full DP table", "O(m · n)", "O(m · n)",
 "dp[i][j] = grid[i][j] + min(from above, from the left); first row and column have one way in.",
 '''
class Solution:
    def minPathSum(self, grid):
        m, n = len(grid), len(grid[0])
        dp = [[0] * n for _ in range(m)]
        for i in range(m):
            for j in range(n):
                if i == 0 and j == 0:
                    dp[i][j] = grid[0][0]
                elif i == 0:
                    dp[i][j] = dp[i][j - 1] + grid[i][j]
                elif j == 0:
                    dp[i][j] = dp[i - 1][j] + grid[i][j]
                else:
                    dp[i][j] = grid[i][j] + min(dp[i - 1][j], dp[i][j - 1])
        return dp[-1][-1]
'''),
 S("Optimal", "One row of memory", "O(m · n)", "O(n)",
 "Before row[j] is updated it holds the value from above; row[j − 1] already holds the new value from the left.",
 '''
class Solution:
    def minPathSum(self, grid):
        n = len(grid[0])
        row = [float("inf")] * n
        row[0] = 0
        for r in grid:
            row[0] += r[0]                               # first column: only from above
            for j in range(1, n):
                row[j] = r[j] + min(row[j], row[j - 1])  # above (old) or left (new)
        return row[-1]
''')],
"lc63": [S("Standard", "Full DP table", "O(m · n)", "O(m · n)",
 "dp[i][j] = 0 on an obstacle, otherwise paths from above + paths from the left; only the start is seeded with 1.",
 '''
class Solution:
    def uniquePathsWithObstacles(self, obstacleGrid):
        m, n = len(obstacleGrid), len(obstacleGrid[0])
        dp = [[0] * n for _ in range(m)]
        for i in range(m):
            for j in range(n):
                if obstacleGrid[i][j] == 1:
                    dp[i][j] = 0
                elif i == 0 and j == 0:
                    dp[i][j] = 1
                else:
                    dp[i][j] = (dp[i - 1][j] if i else 0) + (dp[i][j - 1] if j else 0)
        return dp[-1][-1]
''')],
"lc5": [S("Standard", "2-D DP over intervals", "O(n²)", "O(n²)",
 "dp[i][j] is True when s[i] == s[j] and the inside s[i+1..j−1] is a palindrome; fill i from the end. Expanding around centres (optimal) needs no table.",
 '''
class Solution:
    def longestPalindrome(self, s):
        n = len(s)
        dp = [[False] * n for _ in range(n)]
        start, best = 0, 1
        for i in range(n - 1, -1, -1):
            for j in range(i, n):
                if s[i] == s[j] and (j - i < 2 or dp[i + 1][j - 1]):
                    dp[i][j] = True
                    if j - i + 1 > best:
                        start, best = i, j - i + 1
        return s[start:start + best]
''')],
"lc97": [S("Standard", "Memoised recursion on (i, j)", "O(m · n)", "O(m · n)",
 "From position (i, j) take the next character of s3 from s1 or from s2 if it matches; cache each state. The one-row table (optimal) uses O(n).",
 '''
class Solution:
    def isInterleave(self, s1, s2, s3):
        if len(s1) + len(s2) != len(s3):
            return False
        @functools.lru_cache(None)
        def go(i, j):
            if i == len(s1) and j == len(s2):
                return True
            k = i + j
            return (i < len(s1) and s1[i] == s3[k] and go(i + 1, j)) or \\
                   (j < len(s2) and s2[j] == s3[k] and go(i, j + 1))
        return go(0, 0)
''')],
"lc72": [S("Standard", "Full DP table", "O(m · n)", "O(m · n)",
 "dp[i][j] = dp[i−1][j−1] if the characters match, else 1 + min(delete, insert, replace). Base cases: dp[i][0] = i, dp[0][j] = j.",
 '''
class Solution:
    def minDistance(self, word1, word2):
        m, n = len(word1), len(word2)
        dp = [[0] * (n + 1) for _ in range(m + 1)]
        for i in range(m + 1):
            dp[i][0] = i
        for j in range(n + 1):
            dp[0][j] = j
        for i in range(1, m + 1):
            for j in range(1, n + 1):
                if word1[i - 1] == word2[j - 1]:
                    dp[i][j] = dp[i - 1][j - 1]
                else:
                    dp[i][j] = 1 + min(dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1])
        return dp[m][n]
''')],
"lc123": [S("Standard", "Best one trade on each side of every split", "O(n)", "O(n)",
 "left[i] = best single trade in prices[0..i], right[i] = best single trade in prices[i..]; the answer is max(left[i] + right[i]). Four state variables (optimal) need O(1).",
 '''
class Solution:
    def maxProfit(self, prices):
        n = len(prices)
        left, right = [0] * n, [0] * n
        low = prices[0]
        for i in range(1, n):
            low = min(low, prices[i])
            left[i] = max(left[i - 1], prices[i] - low)
        high = prices[-1]
        for i in range(n - 2, -1, -1):
            high = max(high, prices[i])
            right[i] = max(right[i + 1], high - prices[i])
        return max(left[i] + right[i] for i in range(n))
''')],
"lc188": [S("Standard", "DP table over transactions and days", "O(k · n²)", "O(k · n)",
 "dp[t][d] = max(dp[t][d−1], max over buy day b < d of prices[d] − prices[b] + dp[t−1][b]). Tracking the best (dp[t−1][b] − prices[b]) as you go removes the inner loop.",
 '''
class Solution:
    def maxProfit(self, k, prices):
        n = len(prices)
        if n < 2 or k == 0:
            return 0
        dp = [[0] * n for _ in range(k + 1)]
        for t in range(1, k + 1):
            for d in range(1, n):
                best = dp[t][d - 1]
                for b in range(d):
                    best = max(best, prices[d] - prices[b] + dp[t - 1][b])
                dp[t][d] = best
        return dp[k][n - 1]
'''),
 S("Optimal", "k pairs of buy/sell states", "O(n · k)", "O(k)",
 "buy[t] = max(buy[t], sell[t−1] − p) and sell[t] = max(sell[t], buy[t] + p); when k ≥ n/2 the limit never binds, so take every price rise.",
 '''
class Solution:
    def maxProfit(self, k, prices):
        n = len(prices)
        if n < 2 or k == 0:
            return 0
        if k >= n // 2:
            return sum(max(0, b - a) for a, b in zip(prices, prices[1:]))
        buy = [float("-inf")] * (k + 1)
        sell = [0] * (k + 1)
        for p in prices:
            for t in range(1, k + 1):
                buy[t] = max(buy[t], sell[t - 1] - p)
                sell[t] = max(sell[t], buy[t] + p)
        return sell[k]
''')],
"lc221": [S("Standard", "Full DP table", "O(m · n)", "O(m · n)",
 "dp[i][j] = 1 + min(up, left, diagonal) for a '1': the side of the largest square ending at (i, j). The answer is the largest side squared.",
 '''
class Solution:
    def maximalSquare(self, matrix):
        m, n = len(matrix), len(matrix[0])
        dp = [[0] * (n + 1) for _ in range(m + 1)]
        best = 0
        for i in range(1, m + 1):
            for j in range(1, n + 1):
                if matrix[i - 1][j - 1] == "1":
                    dp[i][j] = 1 + min(dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1])
                    best = max(best, dp[i][j])
        return best * best
''')],
}
