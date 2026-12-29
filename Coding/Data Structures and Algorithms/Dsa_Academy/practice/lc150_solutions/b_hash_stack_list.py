# Hashmap, Intervals, Stack, Linked List: standard solutions, your ideas and optimal overrides.
from ._s import S

SOL = {
"lc383": [S("Standard", "Remove letters one by one", "O(m · n)", "O(n)",
 "For each letter of the note, find and remove one copy from a list of the magazine's letters. Counting with an array is O(m + n).",
 '''
class Solution:
    def canConstruct(self, ransomNote, magazine):
        letters = list(magazine)
        for c in ransomNote:
            if c not in letters:
                return False
            letters.remove(c)          # O(n) search and shift
        return True
''')],
"lc205": [S("Standard", "Compare first-occurrence patterns", "O(n)", "O(n)",
 "Two strings are isomorphic when every character is replaced by the index of its first occurrence and the results match.",
 '''
class Solution:
    def isIsomorphic(self, s, t):
        return [s.index(c) for c in s] == [t.index(c) for c in t]   # index() is O(n): O(n²) worst
''')],
"lc290": [S("Standard", "Compare first-occurrence patterns", "O(n²) worst", "O(n)",
 "Map letters and words to the index of their first occurrence; the two lists must match.",
 '''
class Solution:
    def wordPattern(self, pattern, s):
        words = s.split()
        if len(words) != len(pattern):
            return False
        return [pattern.index(c) for c in pattern] == [words.index(w) for w in words]
''')],
"lc242": [S("Standard", "Sort both strings", "O(n log n)", "O(n)",
 "Anagrams have the same letters, so their sorted forms are equal. Counting letters is O(n).",
 '''
class Solution:
    def isAnagram(self, s, t):
        return sorted(s) == sorted(t)
''')],
"lc49": [S("Standard", "Compare every pair", "O(n² · k log k)", "O(n · k)",
 "Put each word in the first group whose representative is an anagram of it. Keying a dictionary by the sorted word is much faster.",
 '''
class Solution:
    def groupAnagrams(self, strs):
        groups = []
        for w in strs:
            for g in groups:
                if sorted(g[0]) == sorted(w):
                    g.append(w)
                    break
            else:
                groups.append([w])
        return groups
''')],
"lc1": [S("Standard", "Check every pair", "O(n²)", "O(1)",
 "Try all pairs i < j. A hash map of seen values finds the partner in O(1).",
 '''
class Solution:
    def twoSum(self, nums, target):
        for i in range(len(nums)):
            for j in range(i + 1, len(nums)):
                if nums[i] + nums[j] == target:
                    return [i, j]
''')],
"lc202": [S("Standard", "Remember every number seen", "O(log n) per step", "O(steps)",
 "Keep applying the digit-square sum; stop at 1 (happy) or when a number repeats (a cycle). Floyd's two pointers need no set.",
 '''
class Solution:
    def isHappy(self, n):
        seen = set()
        while n != 1 and n not in seen:
            seen.add(n)
            n = sum(int(d) ** 2 for d in str(n))
        return n == 1
''')],
"lc219": [S("Standard", "Check the next k elements", "O(n · k)", "O(1)",
 "For each index compare with the following k values. A hash map of last positions is O(n).",
 '''
class Solution:
    def containsNearbyDuplicate(self, nums, k):
        for i in range(len(nums)):
            for j in range(i + 1, min(len(nums), i + k + 1)):
                if nums[i] == nums[j]:
                    return True
        return False
''')],
"lc128": [S("Standard", "Sort, then count runs", "O(n log n)", "O(n)",
 "Sort the distinct values and count the longest run of consecutive numbers. The set-based version is O(n).",
 '''
class Solution:
    def longestConsecutive(self, nums):
        if not nums:
            return 0
        v = sorted(set(nums))
        best = run = 1
        for a, b in zip(v, v[1:]):
            run = run + 1 if b == a + 1 else 1
            best = max(best, run)
        return best
''')],
"lc228": [S("Standard", "Group with a start pointer", "O(n)", "O(1) extra",
 "Walk the array; when the next value is not current + 1, close the range from its start.",
 '''
class Solution:
    def summaryRanges(self, nums):
        out, i = [], 0
        while i < len(nums):
            j = i
            while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
                j += 1
            out.append(str(nums[i]) if i == j else "%d->%d" % (nums[i], nums[j]))
            i = j + 1
        return out
''')],
"lc56": [S("Standard", "Merge repeatedly until stable", "O(n²) or worse", "O(n)",
 "Keep merging any two overlapping intervals until no pair overlaps. Sorting by start first makes it one pass.",
 '''
class Solution:
    def merge(self, intervals):
        res = [list(x) for x in intervals]
        changed = True
        while changed:
            changed = False
            for i in range(len(res)):
                for j in range(i + 1, len(res)):
                    a, b = res[i], res[j]
                    if a[0] <= b[1] and b[0] <= a[1]:
                        res[i] = [min(a[0], b[0]), max(a[1], b[1])]
                        res.pop(j)
                        changed = True
                        break
                if changed:
                    break
        return sorted(res)
''')],
"lc57": [S("Standard", "Append, sort and merge", "O(n log n)", "O(n)",
 "Add the new interval, sort by start and merge overlaps. The list is already sorted, so a single pass is O(n).",
 '''
class Solution:
    def insert(self, intervals, newInterval):
        res = []
        for s, e in sorted(intervals + [newInterval]):
            if res and s <= res[-1][1]:
                res[-1][1] = max(res[-1][1], e)
            else:
                res.append([s, e])
        return res
''')],
"lc452": [S("Standard", "Sort by start, track the overlap", "O(n log n)", "O(1) extra",
 "Sort by start and keep the smallest end of the current group; a balloon starting after it needs a new arrow.",
 '''
class Solution:
    def findMinArrowShots(self, points):
        points.sort()
        arrows, end = 0, float("-inf")
        for s, e in points:
            if s > end:
                arrows += 1
                end = e
            else:
                end = min(end, e)
        return arrows
''')],
"lc20": [S("Standard", "Repeatedly delete matched pairs", "O(n²)", "O(n)",
 "Remove '()', '[]' and '{}' until nothing changes; the string is valid if it becomes empty. A stack does it in one pass.",
 '''
class Solution:
    def isValid(self, s):
        prev = None
        while prev != s:
            prev = s
            s = s.replace("()", "").replace("[]", "").replace("{}", "")
        return s == ""
''')],
"lc71": [S("Standard", "Split on '/' with a stack", "O(n)", "O(n)",
 "Skip empty parts and '.', pop on '..', push everything else, then join. This is the standard and optimal approach.",
 '''
class Solution:
    def simplifyPath(self, path):
        stack = []
        for part in path.split("/"):
            if part == "..":
                if stack:
                    stack.pop()
            elif part and part != ".":
                stack.append(part)
        return "/" + "/".join(stack)
''')],
"lc155": [S("Standard", "Stack + scan for the minimum", "O(n) getMin", "O(n)",
 "Keep a list; getMin scans it. Storing the running minimum with each entry makes getMin O(1).",
 '''
class MinStack:
    def __init__(self):
        self.s = []
    def push(self, val):
        self.s.append(val)
    def pop(self):
        self.s.pop()
    def top(self):
        return self.s[-1]
    def getMin(self):
        return min(self.s)
''')],
"lc150": [S("Standard", "Recursive evaluation from the end", "O(n)", "O(n) stack",
 "The last token is the operator applied to the two sub-expressions before it; evaluate them recursively.",
 '''
class Solution:
    def evalRPN(self, tokens):
        it = iter(reversed(tokens))
        def ev():
            t = next(it)
            if t not in "+-*/" or len(t) > 1:
                return int(t)
            b, a = ev(), ev()
            if t == "+": return a + b
            if t == "-": return a - b
            if t == "*": return a * b
            return int(a / b)
        return ev()
''')],
"lc224": [
 S("Your idea", "Stack, with precedence rules for each level", "O(n)", "O(n)",
 "Your plan: a stack plus precedence rules per parenthesis level. A stack is right; the precedence rules are not needed here because only + and − appear (same precedence, left to right). This version keeps a general shunting-yard style evaluator, which would also handle * and /.",
 '''
class Solution:
    def calculate(self, s):
        def parse(i):                      # evaluates from s[i] until ')' or the end
            terms, num, op = [], 0, "+"
            while i < len(s):
                c = s[i]
                if c.isdigit():
                    num = num * 10 + int(c)
                elif c == "(":
                    num, i = parse(i + 1)
                if c in "+-)" or i == len(s) - 1:
                    terms.append(num if op == "+" else -num)   # same precedence: just collect signed terms
                    if c in "+-":
                        op, num = c, 0
                    if c == ")":
                        return sum(terms), i
                i += 1
            return sum(terms), i
        return parse(0)[0]
'''),
 S("Standard", "Recursive descent over parentheses", "O(n)", "O(depth) stack",
 "Evaluate a parenthesised group with a recursive call that returns its value and where it ended.",
 '''
class Solution:
    def calculate(self, s):
        def go(i):
            res, num, sign = 0, 0, 1
            while i < len(s):
                c = s[i]
                if c.isdigit():
                    num = num * 10 + int(c)
                elif c in "+-":
                    res += sign * num; num = 0; sign = 1 if c == "+" else -1
                elif c == "(":
                    num, i = go(i + 1)
                elif c == ")":
                    return res + sign * num, i
                i += 1
            return res + sign * num, i
        return go(0)[0]
''')],
"lc141": [S("Standard", "Set of visited nodes", "O(n)", "O(n)",
 "Remember every node; meeting one again means a cycle. Floyd's slow/fast pointers use O(1) memory.",
 '''
class Solution:
    def hasCycle(self, head):
        seen = set()
        while head:
            if head in seen:
                return True
            seen.add(head)
            head = head.next
        return False
''')],
"lc2": [S("Standard", "Convert to integers and back", "O(m + n)", "O(m + n)",
 "Read both lists as numbers (digits are reversed), add them, and build the result list. Works in Python because integers are unbounded.",
 '''
class Solution:
    def addTwoNumbers(self, l1, l2):
        def num(l):
            v, p = 0, 1
            while l:
                v += l.val * p; p *= 10; l = l.next
            return v
        total = num(l1) + num(l2)
        dummy = tail = ListNode()
        for d in reversed(str(total)):
            tail.next = ListNode(int(d)); tail = tail.next
        return dummy.next
''')],
"lc21": [S("Standard", "Recursive merge", "O(m + n)", "O(m + n) stack",
 "The smaller head comes first, followed by the merge of the rest.",
 '''
class Solution:
    def mergeTwoLists(self, list1, list2):
        if not list1 or not list2:
            return list1 or list2
        if list1.val <= list2.val:
            list1.next = self.mergeTwoLists(list1.next, list2)
            return list1
        list2.next = self.mergeTwoLists(list1, list2.next)
        return list2
''')],
"lc138": [S("Standard", "Hash map old → new", "O(n)", "O(n)",
 "First pass creates a copy of every node in a map; second pass sets next and random through the map. Interleaving copies avoids the map.",
 '''
class Solution:
    def copyRandomList(self, head):
        if not head:
            return None
        copy = {}
        n = head
        while n:
            copy[n] = Node(n.val); n = n.next
        n = head
        while n:
            copy[n].next = copy.get(n.next)
            copy[n].random = copy.get(n.random)
            n = n.next
        return copy[head]
''')],
"lc92": [S("Standard", "Copy values, reverse the slice", "O(n)", "O(n)",
 "Read the values into a list, reverse positions left..right, and write them back. Pointer reversal in place is O(1) memory.",
 '''
class Solution:
    def reverseBetween(self, head, left, right):
        vals, n = [], head
        while n:
            vals.append(n.val); n = n.next
        vals[left - 1:right] = vals[left - 1:right][::-1]
        n = head
        for v in vals:
            n.val = v; n = n.next
        return head
''')],
"lc25": [S("Standard", "Collect nodes in a list, relink by groups", "O(n)", "O(n)",
 "Put the nodes in an array, reverse each full block of k in the array, then relink. The optimal solution reverses pointers in place.",
 '''
class Solution:
    def reverseKGroup(self, head, k):
        nodes = []
        while head:
            nodes.append(head); head = head.next
        for i in range(0, len(nodes) - len(nodes) % k, k):
            nodes[i:i + k] = nodes[i:i + k][::-1]
        for a, b in zip(nodes, nodes[1:]):
            a.next = b
        nodes[-1].next = None
        return nodes[0]
'''),
 S("Optimal", "Reverse each group in place with a dummy head", "O(n)", "O(1)",
 "Find the k-th node ahead; if it exists, reverse the group so its first node points at the node after the group, reconnect, and move on.",
 '''
class Solution:
    def reverseKGroup(self, head, k):
        dummy = ListNode(0, head)
        prev = dummy
        while True:
            kth = prev
            for _ in range(k):                 # is there a full group?
                kth = kth.next
                if kth is None:
                    return dummy.next
            group_next = kth.next
            prev_node, cur = group_next, prev.next
            while cur is not group_next:       # reverse the group
                cur.next, prev_node, cur = prev_node, cur, cur.next
            first = prev.next
            prev.next = kth                    # reconnect
            prev = first
''')],
"lc19": [S("Standard", "Two passes: count, then remove", "O(n)", "O(1)",
 "Count the length L, then walk to node L − n and unlink the next one. The optimal version uses a gap of n between two pointers in one pass.",
 '''
class Solution:
    def removeNthFromEnd(self, head, n):
        L, p = 0, head
        while p:
            L += 1; p = p.next
        dummy = ListNode(0, head)
        p = dummy
        for _ in range(L - n):
            p = p.next
        p.next = p.next.next
        return dummy.next
''')],
"lc82": [S("Standard", "Count values, rebuild", "O(n)", "O(n)",
 "Count each value, then build a new list of the values that appear once.",
 '''
class Solution:
    def deleteDuplicates(self, head):
        cnt, p = Counter(), head
        while p:
            cnt[p.val] += 1; p = p.next
        dummy = tail = ListNode()
        p = head
        while p:
            if cnt[p.val] == 1:
                tail.next = ListNode(p.val); tail = tail.next
            p = p.next
        return dummy.next
''')],
"lc61": [S("Standard", "Move the last node to the front k mod n times", "O(n · (k mod n))", "O(1)",
 "Each rotation moves the tail to the head. Closing the list into a ring and cutting once is O(n).",
 '''
class Solution:
    def rotateRight(self, head, k):
        if not head or not head.next:
            return head
        n, p = 0, head
        while p:
            n += 1; p = p.next
        for _ in range(k % n):
            prev, p = None, head
            while p.next:
                prev, p = p, p.next
            prev.next = None
            p.next = head
            head = p
        return head
''')],
"lc86": [S("Standard", "Collect values, rebuild", "O(n)", "O(n)",
 "Read the values, list the smaller ones first (keeping order), then the rest, and write them back.",
 '''
class Solution:
    def partition(self, head, x):
        vals, p = [], head
        while p:
            vals.append(p.val); p = p.next
        order = [v for v in vals if v < x] + [v for v in vals if v >= x]
        p = head
        for v in order:
            p.val = v; p = p.next
        return head
''')],
"lc146": [S("Standard", "Dictionary + recency list", "O(capacity) per call", "O(capacity)",
 "Keep keys in a list ordered by use; moving a key to the end is O(capacity). An OrderedDict or a doubly linked list makes it O(1).",
 '''
class LRUCache:
    def __init__(self, capacity):
        self.cap, self.d, self.order = capacity, {}, []
    def get(self, key):
        if key not in self.d:
            return -1
        self.order.remove(key); self.order.append(key)
        return self.d[key]
    def put(self, key, value):
        if key in self.d:
            self.order.remove(key)
        elif len(self.d) == self.cap:
            del self.d[self.order.pop(0)]
        self.d[key] = value
        self.order.append(key)
''')],
}
