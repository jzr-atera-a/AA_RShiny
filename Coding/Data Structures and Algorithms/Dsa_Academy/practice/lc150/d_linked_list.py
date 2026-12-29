from _h import P, E, F, D

RANDOM_NODE = '''class Node:
    def __init__(self, x, next=None, random=None):
        self.val = int(x)
        self.next = next
        self.random = random
'''

PROBLEMS = [

P("Linked List Cycle", num=141, method="hasCycle", sig="head:CycleList", returns="bool",
  statement="""Return `true` if the linked list has a cycle. In the tests the input is written `[values, pos]`: the tail links back to node `pos` (`-1` = no cycle). `pos` is not passed to your function.""",
  constraints=["0 ≤ nodes ≤ 10⁴", "Follow-up: O(1) memory"],
  examples=[E([[3, 2, 0, -4], 1], out=True), E([[1, 2], 0], out=True), E([[1], -1], out=False)],
  hidden=[[[[], -1]], [[[1, 2, 3, 4], -1]], [[[1, 2, 3, 4], 3]], [[[5], 0]]],
  reference='''class Solution:
    def hasCycle(self, head):
        slow = fast = head
        while fast and fast.next:
            slow = slow.next
            fast = fast.next.next
            if slow is fast:
                return True
        return False
''',
  pattern="Fast and slow pointers (Floyd)", complexity="O(n) time · O(1) space",
  principles=["Move slow one step and fast two steps.",
              "Without a cycle fast reaches None.",
              "With a cycle fast gains one node per step on slow inside the loop, so they must meet.",
              "Compare nodes with 'is', not values."],
  diagram=D("list", nodes=[3, 2, 0, -4], cycle=1, frames=[
      F("slow = 3, fast = 3.", ptr={"slow": 0, "fast": 0}),
      F("slow = 2, fast = 0.", ptr={"slow": 1, "fast": 2}),
      F("slow = 0, fast = 2 → … they meet at −4: cycle.", ptr={"slow": 3, "fast": 3}, ok=[3])]),
  gen='''def gen(rng):
    return [[list(range(10000)), 5000]]
'''),

P("Add Two Numbers", reuse="lc2",
  principles=["The digits are stored in reverse order, so add from the head like column addition.",
              "Keep a carry; each new digit is (a + b + carry) % 10 and the carry becomes the // 10.",
              "Continue while either list has nodes OR the carry is non-zero.",
              "A dummy head makes building the result list easy."],
  diagram=D("list", nodes=[7, 0, 8], frames=[
      F("2 + 5 = 7.", hl=[0]),
      F("4 + 6 = 10 → digit 0, carry 1.", hl=[1]),
      F("3 + 4 + 1 = 8 → 342 + 465 = 807.", ok=[0, 1, 2])])),

P("Merge Two Sorted Lists", num=21, method="mergeTwoLists", sig="list1:ListNode, list2:ListNode", returns="ListNode",
  statement="""Merge two sorted linked lists into one sorted list by splicing their nodes together. Return its head.""",
  constraints=["0 ≤ nodes ≤ 50 each"],
  examples=[E([1, 2, 4], [1, 3, 4], out=[1, 1, 2, 3, 4, 4]), E([], [], out=[]), E([], [0], out=[0])],
  hidden=[[[5], [1, 2, 3]], [[1, 1], [1]], [[-3, 0, 7], [-5, 8]]],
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
  pattern="Dummy head + tail pointer", complexity="O(m + n) time · O(1) space",
  principles=["Start from a dummy node and keep a tail pointer.",
              "Attach the smaller of the two heads and advance that list.",
              "When one list is empty, attach the rest of the other in one step.",
              "Return dummy.next."],
  diagram=D("list", nodes=[1, 1, 2, 3, 4, 4], frames=[
      F("Take 1 (list1), 1 (list2).", ok=[0, 1]),
      F("Then 2, 3, 4 …", ok=[0, 1, 2, 3, 4]),
      F("Attach the leftover 4.", ok=[0, 1, 2, 3, 4, 5])])),

P("Copy List with Random Pointer", num=138, method="copyRandomList", sig="head:RandomList", returns="RandomList", preamble=RANDOM_NODE,
  statement="""Each node has `next` and a `random` pointer (to any node or `None`). Return a **deep copy**: new nodes only, with the same values and the same `next`/`random` structure.

Tests write a list as `[[val, random_index], ...]`. The judge rejects a result that reuses original nodes.""",
  constraints=["0 ≤ n ≤ 1000"],
  examples=[E([[7, None], [13, 0], [11, 4], [10, 2], [1, 0]], out=[[7, None], [13, 0], [11, 4], [10, 2], [1, 0]]),
            E([[1, 1], [2, 1]], out=[[1, 1], [2, 1]]), E([[3, None], [3, 0], [3, None]], out=[[3, None], [3, 0], [3, None]])],
  hidden=[[[]], [[[1, 0]]], [[[1, None], [2, None]]], [[[5, 2], [6, 2], [7, 0]]]],
  reference='''class Solution:
    def copyRandomList(self, head):
        copy = {None: None}
        cur = head
        while cur:
            copy[cur] = Node(cur.val)
            cur = cur.next
        cur = head
        while cur:
            copy[cur].next = copy[cur.next]
            copy[cur].random = copy[cur.random]
            cur = cur.next
        return copy[head]
''',
  pattern="Old node → new node map", complexity="O(n) time · O(n) space",
  principles=["First pass: create a copy of every node and store original → copy in a dict.",
              "Second pass: copy[node].next = copy[node.next], copy[node].random = copy[node.random].",
              "Mapping None → None removes all special cases.",
              "(O(1) extra space: interleave copies A→A'→B→B', set randoms, then split.)"],
  diagram=D("list", nodes=[7, 13, 11, 10, 1], randoms=[None, 0, 4, 2, 0], frames=[
      F("Original with random pointers (dashed).", hl=[1, 2]),
      F("Copy nodes 7' 13' 11' 10' 1' in a dict.", ok=[0, 1, 2, 3, 4]),
      F("Wire next and random through the dict.", ok=[0, 1, 2, 3, 4])])),

P("Reverse Linked List II", num=92, method="reverseBetween", sig="head:ListNode, left:int, right:int", returns="ListNode",
  statement="""Reverse the nodes from position `left` to position `right` (1-indexed, inclusive) and return the list.""",
  constraints=["1 ≤ n ≤ 500", "1 ≤ left ≤ right ≤ n"],
  examples=[E([1, 2, 3, 4, 5], 2, 4, out=[1, 4, 3, 2, 5]), E([5], 1, 1, out=[5])],
  hidden=[[[1, 2], 1, 2], [[1, 2, 3], 1, 3], [[1, 2, 3, 4], 3, 4], [[1, 2, 3], 2, 2]],
  reference='''class Solution:
    def reverseBetween(self, head, left, right):
        dummy = ListNode(0, head)
        prev = dummy
        for _ in range(left - 1):
            prev = prev.next
        cur = prev.next
        for _ in range(right - left):
            nxt = cur.next
            cur.next = nxt.next
            nxt.next = prev.next
            prev.next = nxt
        return dummy.next
''',
  pattern="Dummy head + head insertion", complexity="O(n) time · O(1) space",
  principles=["Walk prev to the node just before position left (a dummy head covers left = 1).",
              "cur = the first node of the section; it ends up as the last.",
              "Repeat right − left times: take the node after cur and move it right after prev.",
              "Return dummy.next."],
  diagram=D("list", nodes=[1, 2, 3, 4, 5], frames=[
      F("prev = 1, cur = 2.", ptr={"prev": 0, "cur": 1}),
      F("Move 3 to the front of the section: 1 3 2 4 5.", ptr={"prev": 0, "cur": 2}, order=[1, 3, 2, 4, 5]),
      F("Move 4: 1 4 3 2 5.", ptr={"prev": 0, "cur": 3}, order=[1, 4, 3, 2, 5], ok=[1, 2, 3])])),

P("Reverse Nodes in k-Group", num=25, method="reverseKGroup", sig="head:ListNode, k:int", returns="ListNode",
  statement="""Reverse the nodes of the list `k` at a time. A final group with fewer than `k` nodes stays as it is. Only change the links, not the values.""",
  constraints=["1 ≤ k ≤ n ≤ 5000"],
  examples=[E([1, 2, 3, 4, 5], 2, out=[2, 1, 4, 3, 5]), E([1, 2, 3, 4, 5], 3, out=[3, 2, 1, 4, 5])],
  hidden=[[[1], 1], [[1, 2], 2], [[1, 2, 3, 4], 4], [[1, 2, 3, 4, 5, 6, 7], 3]],
  reference='''class Solution:
    def reverseKGroup(self, head, k):
        dummy = ListNode(0, head)
        group_prev = dummy
        while True:
            kth = group_prev
            for _ in range(k):
                kth = kth.next
                if not kth:
                    return dummy.next
            group_next = kth.next
            prev, cur = group_next, group_prev.next
            while cur is not group_next:
                nxt = cur.next
                cur.next = prev
                prev, cur = cur, nxt
            first = group_prev.next
            group_prev.next = kth
            group_prev = first
''',
  pattern="Find k-th node, reverse the group, reconnect", complexity="O(n) time · O(1) space",
  principles=["From the node before the group, walk k steps; if you fall off, stop (short last group).",
              "Reverse the k nodes, starting prev at the node AFTER the group so the reversed tail links onward.",
              "Connect group_prev to the new first node (the old k-th).",
              "The old first node becomes group_prev for the next round."],
  diagram=D("list", nodes=[1, 2, 3, 4, 5], frames=[
      F("Group 1–2–3 (k = 3) exists.", hl=[0, 1, 2]),
      F("Reverse it: 3 2 1, linked to 4.", order=[3, 2, 1, 4, 5], ok=[0, 1, 2]),
      F("Only 4–5 remain (< 3) → leave them.", order=[3, 2, 1, 4, 5], bad=[3, 4])]),
  gen='''def gen(rng):
    return [list(range(5000)), 7]
'''),

P("Remove Nth Node From End of List", num=19, method="removeNthFromEnd", sig="head:ListNode, n:int", returns="ListNode",
  statement="""Remove the `n`-th node from the **end** of the list and return its head. Try one pass.""",
  constraints=["1 ≤ n ≤ size ≤ 30"],
  examples=[E([1, 2, 3, 4, 5], 2, out=[1, 2, 3, 5]), E([1], 1, out=[]), E([1, 2], 1, out=[1])],
  hidden=[[[1, 2], 2], [[1, 2, 3], 3], [[1, 2, 3], 1]],
  reference='''class Solution:
    def removeNthFromEnd(self, head, n):
        dummy = ListNode(0, head)
        fast = slow = dummy
        for _ in range(n):
            fast = fast.next
        while fast.next:
            fast, slow = fast.next, slow.next
        slow.next = slow.next.next
        return dummy.next
''',
  pattern="Gap of n between two pointers", complexity="O(n) time · O(1) space",
  principles=["Start fast and slow at a dummy head.",
              "Move fast n steps ahead.",
              "Move both until fast is on the last node — slow is then just before the node to delete.",
              "slow.next = slow.next.next; the dummy covers deleting the head."],
  diagram=D("list", nodes=[1, 2, 3, 4, 5], frames=[
      F("fast moves n = 2 ahead.", ptr={"slow": -1, "fast": 1}),
      F("Move both until fast is at 5: slow is at 3.", ptr={"slow": 2, "fast": 4}),
      F("Skip 4: 1 2 3 5.", order=[1, 2, 3, 5], bad=[3])])),

P("Remove Duplicates from Sorted List II", num=82, method="deleteDuplicates", sig="head:ListNode", returns="ListNode",
  statement="""The list is sorted. Delete **all** nodes whose value appears more than once, leaving only distinct values.""",
  constraints=["0 ≤ n ≤ 300"],
  examples=[E([1, 2, 3, 3, 4, 4, 5], out=[1, 2, 5]), E([1, 1, 1, 2, 3], out=[2, 3])],
  hidden=[[[]], [[1, 1]], [[1, 2, 2]], [[1, 2, 3]]],
  reference='''class Solution:
    def deleteDuplicates(self, head):
        dummy = ListNode(0, head)
        prev, cur = dummy, head
        while cur:
            if cur.next and cur.next.val == cur.val:
                while cur.next and cur.next.val == cur.val:
                    cur = cur.next
                prev.next = cur.next
            else:
                prev = prev.next
            cur = cur.next
        return dummy.next
''',
  pattern="Dummy head, skip whole runs", complexity="O(n) time · O(1) space",
  principles=["prev is the last node known to be kept (start at a dummy).",
              "If cur starts a run of equal values, move cur to the end of the run and link prev past it.",
              "Otherwise cur is unique: advance prev.",
              "Continue from the next node."],
  diagram=D("list", nodes=[1, 2, 3, 3, 4, 4, 5], frames=[
      F("1 and 2 are unique: keep.", ok=[0, 1]),
      F("Runs 3 3 and 4 4 are skipped entirely.", bad=[2, 3, 4, 5]),
      F("Result 1 2 5.", order=[1, 2, 5], ok=[0, 1, 2])])),

P("Rotate List", num=61, method="rotateRight", sig="head:ListNode, k:int", returns="ListNode",
  statement="""Rotate the list to the **right** by `k` places.""",
  constraints=["0 ≤ n ≤ 500", "0 ≤ k ≤ 2·10⁹"],
  examples=[E([1, 2, 3, 4, 5], 2, out=[4, 5, 1, 2, 3]), E([0, 1, 2], 4, out=[2, 0, 1])],
  hidden=[[[], 3], [[1], 99], [[1, 2], 2], [[1, 2, 3], 2000000000]],
  reference='''class Solution:
    def rotateRight(self, head, k):
        if not head:
            return None
        n, tail = 1, head
        while tail.next:
            tail = tail.next
            n += 1
        k %= n
        if k == 0:
            return head
        tail.next = head
        new_tail = head
        for _ in range(n - k - 1):
            new_tail = new_tail.next
        new_head = new_tail.next
        new_tail.next = None
        return new_head
''',
  pattern="Close into a ring, cut", complexity="O(n) time · O(1) space",
  principles=["Find the length n and the tail; k can be huge, so k %= n.",
              "Link the tail to the head to form a ring.",
              "The new tail is n − k − 1 steps from the head; the node after it is the new head.",
              "Cut the ring after the new tail."],
  diagram=D("list", nodes=[1, 2, 3, 4, 5], cycle=0, frames=[
      F("Join 5 → 1 into a ring.", hl=[4, 0]),
      F("k = 2: new tail is 3 (n−k−1 = 2 steps), new head 4.", ptr={"new tail": 2, "new head": 3}),
      F("Cut after 3: 4 5 1 2 3.", order=[4, 5, 1, 2, 3])])),

P("Partition List", num=86, method="partition", sig="head:ListNode, x:int", returns="ListNode",
  statement="""Rearrange the list so that all nodes **less than `x`** come before nodes **greater than or equal to `x`**, keeping the original relative order within each part.""",
  constraints=["0 ≤ n ≤ 200"],
  examples=[E([1, 4, 3, 2, 5, 2], 3, out=[1, 2, 2, 4, 3, 5]), E([2, 1], 2, out=[1, 2])],
  hidden=[[[], 0], [[1], 2], [[3, 1, 2], 3], [[5, 4, 3], 1]],
  reference='''class Solution:
    def partition(self, head, x):
        small = s = ListNode()
        big = b = ListNode()
        while head:
            if head.val < x:
                s.next, s = head, head
            else:
                b.next, b = head, head
            head = head.next
        b.next = None
        s.next = big.next
        return small.next
''',
  pattern="Two dummy lists, then join", complexity="O(n) time · O(1) space",
  principles=["Build two lists with their own dummy heads: values < x and values ≥ x.",
              "Append each node to one of them, preserving order.",
              "End the 'big' list with None (otherwise an old link may form a cycle).",
              "Link the end of 'small' to the start of 'big'."],
  diagram=D("list", nodes=[1, 4, 3, 2, 5, 2], frames=[
      F("< 3: 1, 2, 2.", ok=[0, 3, 5]),
      F("≥ 3: 4, 3, 5.", hl=[1, 2, 4]),
      F("Join: 1 2 2 4 3 5.", order=[1, 2, 2, 4, 3, 5])])),

P("LRU Cache", reuse="lc146",
  principles=["A dict gives O(1) look-up; a doubly linked list (or OrderedDict) keeps usage order.",
              "get: if present, move the key to the 'most recent' end and return its value.",
              "put: insert/update and move to the most-recent end; if over capacity, evict from the least-recent end.",
              "In Python, OrderedDict.move_to_end and popitem(last=False) do both in O(1)."],
  diagram=D("list", nodes=["1", "2"], frames=[
      F("put(1), put(2): order 1 → 2 (2 most recent).", hl=[1]),
      F("get(1) moves 1 to the end: 2 → 1.", order=["2", "1"]),
      F("put(3) with capacity 2 evicts the least recent key, 2. Order now 1 → 3 (3 most recent).", order=["1", "3"], ok=[1])])),
]
