# Array / String, Two Pointers, Sliding Window, Matrix: standard solutions, your ideas, and optimal overrides.
# A problem without an "Optimal" entry uses its reference solution (lc150.json) as the optimal one.
from ._s import S

SOL = {
"lc88": [S("Standard", "Copy, then sort", "O((m+n) log(m+n))", "O(1) extra (sort in place)",
 "Put `nums2` into the empty tail of `nums1` and sort the whole array. Simple, but it ignores that both halves are already sorted.",
 '''
class Solution:
    def merge(self, nums1, m, nums2, n):
        nums1[m:] = nums2          # fill the placeholders
        nums1.sort()               # re-sort everything
''')],
"lc27": [S("Standard", "Build a new list, copy back", "O(n)", "O(n)",
 "Collect the values that are not `val` in a new list, then copy them to the front of `nums`.",
 '''
class Solution:
    def removeElement(self, nums, val):
        keep = [x for x in nums if x != val]   # extra list of size n
        nums[:len(keep)] = keep
        return len(keep)
''')],
"lc26": [S("Standard", "Set of seen values", "O(n log n)", "O(n)",
 "Take the distinct values with a set, sort them back into order and write them to the front.",
 '''
class Solution:
    def removeDuplicates(self, nums):
        uniq = sorted(set(nums))   # loses the "already sorted" advantage
        nums[:len(uniq)] = uniq
        return len(uniq)
''')],
"lc80": [S("Standard", "Count each value", "O(n)", "O(n)",
 "Count occurrences with a dictionary (insertion order keeps the sorted order), then write each value at most twice.",
 '''
class Solution:
    def removeDuplicates(self, nums):
        count = {}
        for x in nums:
            count[x] = count.get(x, 0) + 1
        k = 0
        for x, c in count.items():          # values in sorted order
            for _ in range(min(c, 2)):
                nums[k] = x
                k += 1
        return k
''')],
"lc169": [S("Standard", "Count with a hash map", "O(n)", "O(n)",
 "Count every value; the one whose count exceeds n/2 is the answer. Boyer–Moore voting does it in O(1) memory.",
 '''
class Solution:
    def majorityElement(self, nums):
        count = {}
        for x in nums:
            count[x] = count.get(x, 0) + 1
            if count[x] > len(nums) // 2:
                return x
''')],
"lc189": [S("Standard", "Extra array", "O(n)", "O(n)",
 "Element i moves to (i + k) mod n: place every element in a new array, then copy it back.",
 '''
class Solution:
    def rotate(self, nums, k):
        n = len(nums)
        out = [0] * n
        for i, x in enumerate(nums):
            out[(i + k) % n] = x
        nums[:] = out
''')],
"lc121": [S("Standard", "Try every buy/sell pair", "O(n²)", "O(1)",
 "For every buy day, check every later sell day. Correct but too slow for 10⁵ prices.",
 '''
class Solution:
    def maxProfit(self, prices):
        best = 0
        for i in range(len(prices)):
            for j in range(i + 1, len(prices)):
                best = max(best, prices[j] - prices[i])
        return best
''')],
"lc122": [S("Standard", "DP: holding or not", "O(n)", "O(1)",
 "Track the best profit while holding a share and while not holding one; each day you may buy, sell or wait.",
 '''
class Solution:
    def maxProfit(self, prices):
        hold, free = float("-inf"), 0
        for p in prices:
            hold, free = max(hold, free - p), max(free, hold + p)
        return free
''')],
"lc55": [S("Standard", "DP: which indices are reachable", "O(n²) worst", "O(n)",
 "Mark index 0 reachable, then from each reachable index mark every index within its jump.",
 '''
class Solution:
    def canJump(self, nums):
        n = len(nums)
        ok = [False] * n
        ok[0] = True
        for i in range(n):
            if ok[i]:
                for j in range(i + 1, min(n, i + nums[i] + 1)):
                    ok[j] = True
        return ok[-1]
''')],
"lc45": [S("Standard", "DP: fewest jumps to each index", "O(n²) worst", "O(n)",
 "jumps[j] = min(jumps[i] + 1) over every i that can reach j.",
 '''
class Solution:
    def jump(self, nums):
        n = len(nums)
        jumps = [float("inf")] * n
        jumps[0] = 0
        for i in range(n):
            for j in range(i + 1, min(n, i + nums[i] + 1)):
                jumps[j] = min(jumps[j], jumps[i] + 1)
        return jumps[-1]
''')],
"lc274": [S("Standard", "Sort descending", "O(n log n)", "O(1) extra",
 "Sort citations from high to low; h is the last position i where the i-th paper has at least i citations.",
 '''
class Solution:
    def hIndex(self, citations):
        c = sorted(citations, reverse=True)
        h = 0
        for i, x in enumerate(c, 1):
            if x >= i:
                h = i
        return h
''')],
"lc380": [S("Standard", "A plain set (getRandom is O(n))", "O(1) insert/remove, O(n) getRandom", "O(n)",
 "A set gives O(1) insert and remove, but picking a random element needs a list copy each time.",
 '''
class RandomizedSet:
    def __init__(self):
        self.s = set()
    def insert(self, val):
        if val in self.s:
            return False
        self.s.add(val)
        return True
    def remove(self, val):
        if val not in self.s:
            return False
        self.s.remove(val)
        return True
    def getRandom(self):
        return random.choice(list(self.s))     # O(n) copy every call
''')],
"lc238": [S("Standard", "Prefix and suffix arrays", "O(n)", "O(n)",
 "left[i] = product of everything before i, right[i] = product after i; the answer is left[i]·right[i]. The optimal version reuses the output array for one of them.",
 '''
class Solution:
    def productExceptSelf(self, nums):
        n = len(nums)
        left, right = [1] * n, [1] * n
        for i in range(1, n):
            left[i] = left[i - 1] * nums[i - 1]
        for i in range(n - 2, -1, -1):
            right[i] = right[i + 1] * nums[i + 1]
        return [left[i] * right[i] for i in range(n)]
''')],
"lc134": [S("Standard", "Simulate from every start", "O(n²)", "O(1)",
 "Try each station as the start and drive around; return the first start whose tank never goes negative.",
 '''
class Solution:
    def canCompleteCircuit(self, gas, cost):
        n = len(gas)
        for s in range(n):
            tank = 0
            for k in range(n):
                i = (s + k) % n
                tank += gas[i] - cost[i]
                if tank < 0:
                    break
            else:
                return s
        return -1
''')],
"lc135": [
 S("Standard", "Two passes (left rule, then right rule)", "O(n)", "O(n)",
 "Give everyone 1. Left to right: a child rated above the left neighbour gets one more than that neighbour. Right to left: a child rated above the right neighbour needs at least one more than it — take the max so the left rule still holds.",
 '''
class Solution:
    def candy(self, ratings):
        n = len(ratings)
        candies = [1] * n                      # rule 1: at least one each
        for i in range(1, n):                  # left rule
            if ratings[i] > ratings[i - 1]:
                candies[i] = candies[i - 1] + 1
        for i in range(n - 2, -1, -1):         # right rule, keeping the left rule with max
            if ratings[i] > ratings[i + 1]:
                candies[i] = max(candies[i], candies[i + 1] + 1)
        return sum(candies)
'''),
 S("Optimal", "One pass over the slopes", "O(n)", "O(1)",
 "Count the lengths of rising and falling runs instead of storing an array. A falling run of length d costs 1 + 2 + … + d; the peak needs max(up, down) + 1, so when the fall gets as long as the rise, the peak's extra candy is taken back.",
 '''
class Solution:
    def candy(self, ratings):
        total = 1                       # first child
        up = down = peak = 0            # rising length, falling length, height of the last peak
        for i in range(1, len(ratings)):
            if ratings[i] > ratings[i - 1]:      # going up: one more than the previous
                up += 1
                down = 0
                peak = up
                total += 1 + up
            elif ratings[i] == ratings[i - 1]:   # flat: no constraint, restart at 1
                up = down = peak = 0
                total += 1
            else:                                # going down: rebuild the slope from the bottom
                up = 0
                down += 1
                total += 1 + down
                if peak >= down:                 # the peak already had enough candies
                    total -= 1
        return total
''')],
"lc42": [
 S("Your idea", "Trim the edges, then fill level by level", "O(n · H)  (H = tallest bar)", "O(n)",
 "Trim the rising start and the falling end (their border is the array edge, so they hold nothing). Then for every level h, water fills each cell lower than h between the leftmost and rightmost bars of height **≥ h** (≥, not =). Correct and easy to picture, but too slow when bars are up to 10⁵ tall.",
 '''
class Solution:
    def trap(self, height):
        l, r = 0, len(height) - 1
        while l < r and height[l] <= height[l + 1]:    # rising start leaks left
            l += 1
        while r > l and height[r] <= height[r - 1]:    # falling end leaks right
            r -= 1
        sub = height[l:r + 1]
        total = 0
        for lev in range(1, max(sub, default=0) + 1):
            walls = [i for i, x in enumerate(sub) if x >= lev]
            if len(walls) >= 2:
                total += (walls[-1] - walls[0] + 1) - len(walls)   # cells in the span that are not walls
        return total
'''),
 S("Standard", "Prefix and suffix maxima", "O(n)", "O(n)",
 "Column i holds min(highest bar on its left, highest bar on its right) − height[i]. Precompute both maxima in two arrays.",
 '''
class Solution:
    def trap(self, height):
        n = len(height)
        left, right = [0] * n, [0] * n
        for i in range(n):
            left[i] = max(left[i - 1] if i else 0, height[i])
        for i in range(n - 1, -1, -1):
            right[i] = max(right[i + 1] if i < n - 1 else 0, height[i])
        return sum(min(left[i], right[i]) - height[i] for i in range(n))
''')],
"lc13": [S("Standard", "Replace subtractive pairs first", "O(n)", "O(1)",
 "Turn the six subtractive pairs (IV, IX, …) into plain sums, then add symbol values.",
 '''
class Solution:
    def romanToInt(self, s):
        val = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000}
        for a, b in (("IV", "IIII"), ("IX", "VIIII"), ("XL", "XXXX"), ("XC", "LXXXX"), ("CD", "CCCC"), ("CM", "DCCCC")):
            s = s.replace(a, b)
        return sum(val[c] for c in s)
''')],
"lc12": [S("Standard", "Digit by digit with tables", "O(1)", "O(1)",
 "Look up the Roman spelling of the thousands, hundreds, tens and units digits.",
 '''
class Solution:
    def intToRoman(self, num):
        M = ["", "M", "MM", "MMM"]
        C = ["", "C", "CC", "CCC", "CD", "D", "DC", "DCC", "DCCC", "CM"]
        X = ["", "X", "XX", "XXX", "XL", "L", "LX", "LXX", "LXXX", "XC"]
        I = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]
        return M[num // 1000] + C[num % 1000 // 100] + X[num % 100 // 10] + I[num % 10]
''')],
"lc58": [S("Standard", "Split into words", "O(n)", "O(n)",
 "Split on whitespace and take the length of the last word. Scanning from the end avoids the extra list.",
 '''
class Solution:
    def lengthOfLastWord(self, s):
        return len(s.split()[-1])
''')],
"lc14": [S("Standard", "Sort, compare first and last", "O(S log n)", "O(1) extra",
 "After sorting, the common prefix of all strings is the common prefix of the first and the last.",
 '''
class Solution:
    def longestCommonPrefix(self, strs):
        s = sorted(strs)
        a, b = s[0], s[-1]
        i = 0
        while i < min(len(a), len(b)) and a[i] == b[i]:
            i += 1
        return a[:i]
''')],
"lc151": [S("Standard", "Split, reverse, join", "O(n)", "O(n)",
 "Python's split() drops extra spaces; reverse the word list and join with single spaces.",
 '''
class Solution:
    def reverseWords(self, s):
        return " ".join(reversed(s.split()))
''')],
"lc6": [S("Standard", "Simulate the zigzag rows", "O(n)", "O(n)",
 "Walk down and up the rows, appending each character to its row, then join the rows.",
 '''
class Solution:
    def convert(self, s, numRows):
        if numRows == 1:
            return s
        rows = [""] * numRows
        r, step = 0, 1
        for ch in s:
            rows[r] += ch
            if r == 0:
                step = 1
            elif r == numRows - 1:
                step = -1
            r += step
        return "".join(rows)
''')],
"lc28": [S("Standard", "Try every start", "O(n · m)", "O(1)",
 "Compare the needle with the haystack at every start index. KMP (optimal) never re-reads text characters.",
 '''
class Solution:
    def strStr(self, haystack, needle):
        n, m = len(haystack), len(needle)
        for i in range(n - m + 1):
            if haystack[i:i + m] == needle:
                return i
        return -1
''')],
"lc68": [
 S("Your idea", "Pack each line greedily, then justify it", "O(total characters)", "O(output)",
 "Your plan: fill each line with as many words as fit (letters + one space between words ≤ maxWidth), then move on. That is exactly the greedy packing; a second step spreads the spare spaces (left gaps get the extra ones), and single-word lines and the last line are left-justified.",
 '''
class Solution:
    def fullJustify(self, words, maxWidth):
        lines, cur, length = [], [], 0
        for w in words:                                    # step 1: your greedy packing
            if cur and length + len(cur) + len(w) > maxWidth:
                lines.append(cur)
                cur, length = [], 0
            cur.append(w)
            length += len(w)
        out = []
        for line in lines:                                 # step 2: justify each full line
            spaces = maxWidth - sum(map(len, line))
            gaps = len(line) - 1
            if gaps == 0:
                out.append(line[0] + " " * spaces)
                continue
            q, r = divmod(spaces, gaps)
            out.append("".join(w + " " * (q + (i < r)) for i, w in enumerate(line[:-1])) + line[-1])
        out.append(" ".join(cur).ljust(maxWidth))          # last line: left-justified
        return out
'''),
 S("Standard", "Pack and justify in one pass", "O(total characters)", "O(output)",
 "Same idea in one loop: when the next word would overflow, justify the current line with divmod(spaces, gaps) and start a new one.",
 '''
class Solution:
    def fullJustify(self, words, maxWidth):
        res, line, length = [], [], 0
        for w in words:
            if line and length + len(line) + len(w) > maxWidth:
                spaces, gaps = maxWidth - length, len(line) - 1
                if gaps == 0:
                    res.append(line[0] + " " * spaces)
                else:
                    q, r = divmod(spaces, gaps)
                    res.append("".join(x + " " * (q + (i < r)) for i, x in enumerate(line[:-1])) + line[-1])
                line, length = [], 0
            line.append(w)
            length += len(w)
        res.append(" ".join(line).ljust(maxWidth))
        return res
''')],
"lc125": [S("Standard", "Clean the string, compare with its reverse", "O(n)", "O(n)",
 "Keep only lowercase letters and digits, then check it reads the same backwards. Two pointers avoid the copy.",
 '''
class Solution:
    def isPalindrome(self, s):
        t = [c.lower() for c in s if c.isalnum()]
        return t == t[::-1]
''')],
"lc392": [S("Standard", "Recursion on both strings", "O(|t|) calls", "O(|t|) stack",
 "If the first characters match, drop both; otherwise drop t's first character. Same logic as two pointers, but uses the call stack.",
 '''
class Solution:
    def isSubsequence(self, s, t):
        def go(i, j):
            if i == len(s):
                return True
            if j == len(t):
                return False
            return go(i + 1, j + 1) if s[i] == t[j] else go(i, j + 1)
        return go(0, 0)
''')],
"lc167": [S("Standard", "Binary search the partner", "O(n log n)", "O(1)",
 "For each index i, binary-search target − numbers[i] to its right.",
 '''
class Solution:
    def twoSum(self, numbers, target):
        for i, x in enumerate(numbers):
            j = bisect.bisect_left(numbers, target - x, i + 1)
            if j < len(numbers) and numbers[j] == target - x:
                return [i + 1, j + 1]
''')],
"lc11": [S("Standard", "Try every pair of lines", "O(n²)", "O(1)",
 "Area = width × the shorter line. Checking all pairs is correct but too slow for 10⁵ lines.",
 '''
class Solution:
    def maxArea(self, height):
        best = 0
        for i in range(len(height)):
            for j in range(i + 1, len(height)):
                best = max(best, (j - i) * min(height[i], height[j]))
        return best
''')],
"lc15": [S("Standard", "Hash set for the third number", "O(n²)", "O(n)",
 "Sort, fix the first number, and use a set to find pairs summing to its negation; a set of tuples removes duplicates.",
 '''
class Solution:
    def threeSum(self, nums):
        nums.sort()
        res = set()
        for i in range(len(nums)):
            seen = set()
            for j in range(i + 1, len(nums)):
                need = -nums[i] - nums[j]
                if need in seen:
                    res.add((nums[i], need, nums[j]))
                seen.add(nums[j])
        return [list(t) for t in res]
''')],
"lc209": [S("Standard", "Prefix sums + binary search", "O(n log n)", "O(n)",
 "For each start, binary-search the first prefix sum that reaches the target. The sliding window is O(n).",
 '''
class Solution:
    def minSubArrayLen(self, target, nums):
        pre = [0]
        for x in nums:
            pre.append(pre[-1] + x)
        best = float("inf")
        for i in range(len(nums)):
            j = bisect.bisect_left(pre, pre[i] + target)
            if j < len(pre):
                best = min(best, j - i)
        return 0 if best == float("inf") else best
''')],
"lc3": [S("Standard", "Grow from every start", "O(n · alphabet)", "O(alphabet)",
 "From each start, extend while characters are new. The window version jumps the left edge instead of restarting.",
 '''
class Solution:
    def lengthOfLongestSubstring(self, s):
        best = 0
        for i in range(len(s)):
            seen = set()
            for j in range(i, len(s)):
                if s[j] in seen:
                    break
                seen.add(s[j])
            best = max(best, len(seen))
        return best
''')],
"lc30": [S("Standard", "Check every start index", "O(n · k · L)", "O(k)",
 "For each start, cut k words of length L and compare their counts with the word counts.",
 '''
class Solution:
    def findSubstring(self, s, words):
        L, k = len(words[0]), len(words)
        need = Counter(words)
        out = []
        for i in range(len(s) - L * k + 1):
            seen = Counter(s[i + j * L:i + (j + 1) * L] for j in range(k))
            if seen == need:
                out.append(i)
        return out
'''),
 S("Optimal", "Word-sized sliding window per offset", "O(n · L)", "O(k)",
 "For each offset 0…L−1, slide a window of whole words: an unknown word resets it, a word seen too often shrinks it from the left, and a window of exactly k words is a match.",
 '''
class Solution:
    def findSubstring(self, s, words):
        L, k = len(words[0]), len(words)
        need = Counter(words)
        out = []
        for off in range(L):
            left, count, have = off, 0, Counter()
            for right in range(off, len(s) - L + 1, L):
                w = s[right:right + L]
                if w not in need:                  # not a word: reset
                    have.clear(); count = 0; left = right + L
                    continue
                have[w] += 1; count += 1
                while have[w] > need[w]:           # too many copies: shrink from the left
                    have[s[left:left + L]] -= 1; count -= 1; left += L
                if count == k:                     # exact match
                    out.append(left)
                    have[s[left:left + L]] -= 1; count -= 1; left += L
        return out
''')],
"lc76": [
 S("Your idea", "Index lists per character + search the window", "O(m · k · log m)", "O(m)",
 "Your plan: map each character to the list of its indexes, then decide each window's end from those lists. For every start, find (by binary search) the index where each required character reaches its needed count; the window ends at the largest of those. Correct, but slower and fiddlier than the sliding window.",
 '''
class Solution:
    def minWindow(self, s, t):
        need = Counter(t)
        pos = defaultdict(list)
        for i, c in enumerate(s):
            if c in need:
                pos[c].append(i)                      # your index lists
        if any(len(pos[c]) < k for c, k in need.items()):
            return ""
        best = (0, float("inf"))
        for start in range(len(s)):
            if s[start] not in need:
                continue
            end = start
            for c, k in need.items():
                j = bisect.bisect_left(pos[c], start) + k - 1   # k-th occurrence at or after start
                if j >= len(pos[c]):
                    end = None
                    break
                end = max(end, pos[c][j])
            if end is None:
                break
            if end - start < best[1] - best[0]:
                best = (start, end)
        return "" if best[1] == float("inf") else s[best[0]:best[1] + 1]
'''),
 S("Standard", "Try every window start, extend until covered", "O(m²)", "O(alphabet)",
 "From each start, extend the end until every character of t is covered, and keep the shortest.",
 '''
class Solution:
    def minWindow(self, s, t):
        need = Counter(t)
        best = ""
        for i in range(len(s)):
            have, missing = Counter(), len(t)
            for j in range(i, len(s)):
                c = s[j]
                if have[c] < need[c]:
                    missing -= 1
                have[c] += 1
                if missing == 0:
                    if not best or j - i + 1 < len(best):
                        best = s[i:j + 1]
                    break
        return best
''')],
"lc36": [S("Standard", "Check rows, columns and boxes separately", "O(81)", "O(9)",
 "Three passes, each checking 9 groups of 9 cells for repeated digits. The optimal version checks all three in one pass with sets.",
 '''
class Solution:
    def isValidSudoku(self, board):
        def ok(cells):
            d = [c for c in cells if c != "."]
            return len(d) == len(set(d))
        rows = all(ok(r) for r in board)
        cols = all(ok([board[r][c] for r in range(9)]) for c in range(9))
        boxes = all(ok([board[r][c] for r in range(br, br + 3) for c in range(bc, bc + 3)])
                    for br in (0, 3, 6) for bc in (0, 3, 6))
        return rows and cols and boxes
''')],
"lc54": [S("Standard", "Walk and turn, marking visited cells", "O(m · n)", "O(m · n)",
 "Move right, down, left and up; turn when you hit the edge or a visited cell. The optimal version shrinks four boundaries instead of storing visited cells.",
 '''
class Solution:
    def spiralOrder(self, matrix):
        m, n = len(matrix), len(matrix[0])
        seen = [[False] * n for _ in range(m)]
        dr, dc = [0, 1, 0, -1], [1, 0, -1, 0]
        r = c = d = 0
        out = []
        for _ in range(m * n):
            out.append(matrix[r][c]); seen[r][c] = True
            nr, nc = r + dr[d], c + dc[d]
            if not (0 <= nr < m and 0 <= nc < n and not seen[nr][nc]):
                d = (d + 1) % 4
                nr, nc = r + dr[d], c + dc[d]
            r, c = nr, nc
        return out
''')],
"lc48": [S("Standard", "Rotate into a copy", "O(n²)", "O(n²)",
 "Cell (i, j) goes to (j, n−1−i). Build the rotated copy, then write it back. Transpose + reverse rows does it in place.",
 '''
class Solution:
    def rotate(self, matrix):
        n = len(matrix)
        out = [[0] * n for _ in range(n)]
        for i in range(n):
            for j in range(n):
                out[j][n - 1 - i] = matrix[i][j]
        matrix[:] = out
''')],
"lc73": [S("Standard", "Remember zero rows and columns in sets", "O(m · n)", "O(m + n)",
 "First pass records which rows and columns contain a zero; second pass clears them. The optimal version stores these marks in the first row and column.",
 '''
class Solution:
    def setZeroes(self, matrix):
        rows, cols = set(), set()
        for i, row in enumerate(matrix):
            for j, x in enumerate(row):
                if x == 0:
                    rows.add(i); cols.add(j)
        for i in range(len(matrix)):
            for j in range(len(matrix[0])):
                if i in rows or j in cols:
                    matrix[i][j] = 0
''')],
"lc289": [S("Standard", "Compute the next board in a copy", "O(m · n)", "O(m · n)",
 "Count live neighbours from an unchanged copy of the board. The optimal version encodes old and new state in the same cell.",
 '''
class Solution:
    def gameOfLife(self, board):
        m, n = len(board), len(board[0])
        old = [row[:] for row in board]
        for i in range(m):
            for j in range(n):
                live = sum(old[a][b] for a in range(max(0, i - 1), min(m, i + 2))
                           for b in range(max(0, j - 1), min(n, j + 2))) - old[i][j]
                board[i][j] = 1 if live == 3 or (old[i][j] and live == 2) else 0
''')],
}
