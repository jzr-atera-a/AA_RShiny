# How to solve each group of the Top Interview 150 in general.
# Shown in the top box of the group's tab: the idea, when to reach for it, the steps (drawn as a D3 flow diagram),
# a Python template and the usual mistakes.

FAMILIES = {

"Array / String": dict(
    summary="Walk the array once or twice and keep just enough state.",
    how="""Most array and string problems are solved in **one or two linear passes** with a small amount of state: a write index, a running best, a counter, a prefix product. Before coding, ask:

1. **What must I remember about the part I have already seen?** (the best price so far, how far I can reach, the last write position)
2. **Can I do it in place?** Overwrite with a *slow write pointer* while a *fast read pointer* scans.
3. **Would a second pass from the right help?** (products except self, candy, trapping rain water)
4. **Is there a greedy choice that is never wrong?** (jump game: keep the farthest reach)

Strings follow the same rules: split, scan with indices, build the answer in a list and `''.join` it at the end (string `+=` in a loop is quadratic).""",
    recognise=["Input is a list or string and the answer is a number, an index or a rearranged array",
               "'In place', 'O(1) extra space', 'single pass' in the statement",
               "Prefix / suffix information decides each position"],
    steps=["Read the constraints (n, in place?)", "Decide the state to carry", "Scan left → right (and maybe right → left)",
           "Update the state at each element", "Write or return the answer"],
    template='''def solve(nums):
    write = 0                      # slow pointer: next place to keep an element
    best = float("-inf")           # running state
    for read, x in enumerate(nums):  # fast pointer
        if keep(x):
            nums[write] = x
            write += 1
        best = max(best, x)
    return write''',
    pitfalls=["Off-by-one at the ends of the array", "Building strings with += inside a loop",
              "Forgetting that the second pass must not overwrite data still needed"],
    complexity="O(n) time, O(1) or O(n) space",
),

"Two Pointers": dict(
    summary="Two indices that move towards each other or in the same direction.",
    how="""Put one pointer at each end (or both at the start) and move **one pointer per step** according to a rule that can never skip the answer.

* **Opposite ends, sorted input:** if the sum is too small move `left` right; too big, move `right` left (Two Sum II, 3Sum, Container With Most Water).
* **Same direction:** one pointer reads, the other marks progress (Is Subsequence).
* **Palindromes:** compare the two ends and move inwards, skipping characters that do not count.

The proof that it works is always the same: the element you discard **cannot** be part of a better answer.""",
    recognise=["Sorted array, or the answer depends on a pair", "Palindromes and comparisons of both ends",
               "You need O(1) extra space where a hash map would be the obvious answer"],
    steps=["Sort if allowed and useful", "left = 0, right = n-1", "Compare the pair with the target",
           "Move the pointer that cannot improve", "Stop when they cross"],
    template='''def two_pointers(nums, target):
    left, right = 0, len(nums) - 1
    while left < right:
        s = nums[left] + nums[right]
        if s == target:
            return [left, right]
        if s < target:
            left += 1       # need a bigger sum
        else:
            right -= 1      # need a smaller sum
    return []''',
    pitfalls=["Duplicates in 3Sum: skip equal neighbours after using a value", "Using <= instead of < and pairing an element with itself"],
    complexity="O(n) after an O(n log n) sort; O(1) extra space",
),

"Sliding Window": dict(
    summary="A contiguous range that grows on the right and shrinks on the left.",
    how="""For questions about **contiguous subarrays or substrings**, keep a window `[left, right]` and a summary of what is inside (sum, counts, distinct letters).

1. Extend `right` one step and add the new element to the summary.
2. While the window breaks the rule (or, for minimum problems, while it still satisfies it), record the answer and move `left`, removing elements from the summary.
3. Each index enters and leaves the window once → **O(n)**.

Fixed-size windows (Substring with Concatenation) slide by exactly the window length; variable windows shrink with a `while` loop.""",
    recognise=["'Longest/shortest substring or subarray such that …'", "All elements positive (sums only grow when the window grows)",
               "Counts of characters inside a range"],
    steps=["left = 0, empty window", "Add nums[right]", "While the window is invalid: remove nums[left], left += 1",
           "Record the best window", "right += 1 until the end"],
    template='''def window(s):
    count = {}
    left = best = 0
    for right, ch in enumerate(s):
        count[ch] = count.get(ch, 0) + 1
        while invalid(count):
            count[s[left]] -= 1
            left += 1
        best = max(best, right - left + 1)
    return best''',
    pitfalls=["Negative numbers break the 'sum only grows' assumption (use prefix sums instead)",
              "Updating the answer before the window is valid again"],
    complexity="O(n) time, O(k) space for the window summary",
),

"Matrix": dict(
    summary="2-D indices, directions and in-place marking.",
    how="""Treat the grid as `rows × cols` cells addressed by `(r, c)`.

* **Traversal order** problems (Spiral) keep four boundaries `top, bottom, left, right` and shrink them after each side.
* **Transformations** (Rotate Image) are compositions of simple moves: transpose then reverse each row = rotate 90° clockwise.
* **In-place updates that depend on old values** (Set Matrix Zeroes, Game of Life) need a marker: reuse the first row/column, or encode old and new state in the same cell (e.g. 2 = was alive, now dead).
* **Validation** (Sudoku) uses sets per row, column and box, with box index `(r // 3) * 3 + c // 3`.""",
    recognise=["Input is a list of lists", "Neighbours in 4 or 8 directions", "'In place' on a grid"],
    steps=["Fix rows, cols", "Choose the traversal order", "Read neighbours with bounds checks",
           "Mark in place without losing old values", "Second pass to finalise"],
    template='''DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]

def neighbours(grid, r, c):
    rows, cols = len(grid), len(grid[0])
    for dr, dc in DIRS:
        nr, nc = r + dr, c + dc
        if 0 <= nr < rows and 0 <= nc < cols:
            yield nr, nc''',
    pitfalls=["Mixing up rows and columns on non-square grids", "Updating a cell and then reading it as if it were still old"],
    complexity="O(rows·cols) time; O(1) extra space with in-place markers",
),

"Hashmap": dict(
    summary="Trade memory for O(1) look-ups.",
    how="""When you would otherwise search the array again for every element, **remember what you have seen** in a dictionary or set.

* **Complement look-up:** for each `x`, is `target - x` already in the map? (Two Sum)
* **Counting:** `Counter` of letters to compare multisets (Ransom Note, Valid Anagram).
* **Canonical keys:** group items that are 'the same' under a key — the sorted word for anagrams, a pattern of first occurrences for isomorphic strings.
* **Bijections:** two maps (a→b and b→a) to prove a one-to-one mapping (Word Pattern).
* **Set membership** to start runs only at their beginning (Longest Consecutive Sequence).""",
    recognise=["'Have I seen this before?'", "Counting frequencies", "Grouping by a property", "O(n²) brute force with a repeated inner search"],
    steps=["Choose the key", "Choose the value (index, count, list)", "One pass: look up, then insert",
           "Answer from the map"],
    template='''def solve(nums, target):
    seen = {}                       # value -> index
    for i, x in enumerate(nums):
        if target - x in seen:      # look up before inserting
            return [seen[target - x], i]
        seen[x] = i
    return []''',
    pitfalls=["Inserting before looking up and matching an element with itself", "Using a list as a key (use a tuple)"],
    complexity="O(n) time, O(n) space",
),

"Intervals": dict(
    summary="Sort by start, then sweep and merge.",
    how="""Almost every interval problem starts with **sorting by start** (or by end for greedy selection).

* **Merge:** walk in order; if the next interval starts before the current one ends, extend the end, otherwise start a new block.
* **Insert:** copy the intervals that end before the new one, merge all that overlap it, copy the rest.
* **Minimum arrows / meeting rooms:** sort by **end**; shoot (or schedule) at the earliest end and skip everything it covers.
* **Summary ranges:** a run continues while the next number is exactly one more.""",
    recognise=["Pairs [start, end]", "Overlaps, gaps, coverage", "Minimum number of points/rooms to cover intervals"],
    steps=["Sort by start (or end)", "Take the first interval as current", "Overlap? extend current",
           "No overlap? output current, start new", "Output the last one"],
    template='''def merge(intervals):
    intervals.sort(key=lambda iv: iv[0])
    out = []
    for s, e in intervals:
        if out and s <= out[-1][1]:
            out[-1][1] = max(out[-1][1], e)
        else:
            out.append([s, e])
    return out''',
    pitfalls=["Touching intervals ([1,2] and [2,3]) — check whether the problem counts them as overlapping",
              "Forgetting max() when one interval lies inside another"],
    complexity="O(n log n) for the sort, then O(n)",
),

"Stack": dict(
    summary="Last in, first out: match, undo and evaluate.",
    how="""Use a stack when the **most recent unfinished item** decides what happens next.

* **Matching pairs:** push openers, pop on a closer and check it matches (Valid Parentheses).
* **Paths:** split on '/', push directory names, pop on '..' (Simplify Path).
* **Expressions:** push operands; an operator pops two and pushes the result (Reverse Polish Notation). For infix with parentheses, push the running result and sign when you meet '(' (Basic Calculator).
* **Min Stack:** store `(value, minimum so far)` pairs so the minimum survives pops.""",
    recognise=["Nested structure: brackets, folders, expressions", "'Undo the last step'", "Need the minimum/maximum of a stack in O(1)"],
    steps=["Read the next token", "Opener / operand? push", "Closer / operator? pop and combine",
           "Push the result back", "At the end the stack holds the answer"],
    template='''def evaluate(tokens):
    stack = []
    for tok in tokens:
        if is_operand(tok):
            stack.append(int(tok))
        else:
            b, a = stack.pop(), stack.pop()
            stack.append(apply(tok, a, b))
    return stack[-1]''',
    pitfalls=["Popping from an empty stack", "Operand order for - and / (second pop is the left operand)",
              "Python // rounds down; RPN division truncates toward zero: int(a / b)"],
    complexity="O(n) time, O(n) space",
),

"Linked List": dict(
    summary="Pointer rewiring with a dummy head, fast/slow pointers and careful order.",
    how="""Draw the nodes and arrows before writing code. Three tools solve almost everything:

1. **Dummy head** (`dummy = ListNode(0, head)`) so removing or inserting at the front is not a special case.
2. **Fast and slow pointers:** fast moves 2 steps, slow 1 — cycle detection (they meet), the middle (slow stops there), the n-th from the end (fast starts n ahead).
3. **Reversal:** `prev, curr = None, head`; each step `nxt = curr.next; curr.next = prev; prev, curr = curr, nxt`.

Save `next` **before** you overwrite it, and return `dummy.next`.""",
    recognise=["Input is ListNode", "O(1) extra space required", "Positions counted from the end, cycles, middles"],
    steps=["Create dummy → head", "Walk with prev / curr (or fast / slow)", "Save curr.next",
           "Rewire one pointer", "Advance; return dummy.next"],
    template='''def reverse(head):
    prev, curr = None, head
    while curr:
        nxt = curr.next      # save before overwriting
        curr.next = prev
        prev, curr = curr, nxt
    return prev''',
    pitfalls=["Losing the rest of the list by overwriting .next first", "Not handling an empty list or a single node",
              "Leaving a cycle at the tail after rearranging"],
    complexity="O(n) time, O(1) space",
),

"Binary Tree General": dict(
    summary="Recursion: solve for the children, combine at the node.",
    how="""Write a function that answers the question **for a subtree**, trust it on `node.left` and `node.right`, and combine:

* **Bottom-up (post-order):** depth, balanced, maximum path sum — children return values, the parent combines them.
* **Top-down (pre-order):** pass information down (current path sum, number formed so far, valid range).
* **Construction** from traversals: the preorder/postorder gives the root, the inorder position splits left and right (use a dict of value → index).
* **Two trees at once** (Same Tree, Symmetric): recurse on pairs.

Always start with the base case `if not node: return …`.""",
    recognise=["Input is TreeNode", "The answer for a node depends on its subtrees", "Paths from root to leaves"],
    steps=["Base case: empty node", "Recurse left", "Recurse right", "Combine at the node",
           "Return to the parent (and update a global best if needed)"],
    template='''def dfs(node):
    if not node:
        return 0
    left = dfs(node.left)
    right = dfs(node.right)
    return 1 + max(left, right)''',
    pitfalls=["Confusing 'leaf' (no children) with 'None'", "Returning a path that turns twice (max path sum: return one branch, record both)",
              "Deep recursion on a skewed tree — Python's limit is ~1000 by default"],
    complexity="O(n) time, O(h) recursion space",
),

"Binary Tree BFS": dict(
    summary="Level by level with a queue.",
    how="""Breadth-first search visits the tree **level by level**. Put the root in a `deque`; for each level, record `len(queue)` and pop exactly that many nodes, pushing their children.

Per level you can then take the last node (right side view), the average, the list of values, or reverse every other list (zigzag).""",
    recognise=["'Each level', 'left to right', 'right side'", "Shortest number of steps in an unweighted tree"],
    steps=["queue = [root]", "size = len(queue)", "Pop size nodes, collect values", "Push their children",
           "Record the level; repeat"],
    template='''from collections import deque

def levels(root):
    if not root:
        return []
    out, q = [], deque([root])
    while q:
        level = []
        for _ in range(len(q)):
            node = q.popleft()
            level.append(node.val)
            if node.left: q.append(node.left)
            if node.right: q.append(node.right)
        out.append(level)
    return out''',
    pitfalls=["Using len(q) after you start pushing children", "list.pop(0) is O(n) — use deque.popleft()"],
    complexity="O(n) time, O(width) space",
),

"Binary Search Tree": dict(
    summary="In-order traversal is sorted; every node bounds its subtrees.",
    how="""A BST keeps `left < node < right` **for whole subtrees**. Two consequences solve most problems:

* **In-order traversal visits values in sorted order** → k-th smallest, minimum difference between neighbours, validation (each value must exceed the previous one).
* **Ranges:** pass `(low, high)` bounds down the recursion; a node is valid only if `low < val < high`.""",
    recognise=["Input is a BST", "Sorted order, k-th element, closest values"],
    steps=["Go left as far as possible", "Visit the node (sorted order)", "Compare with the previous value",
           "Go right", "Stop early when the answer is known"],
    template='''def inorder(root):
    stack, node = [], root
    while stack or node:
        while node:
            stack.append(node)
            node = node.left
        node = stack.pop()
        yield node.val          # sorted order
        node = node.right''',
    pitfalls=["Checking only a node against its direct children (the whole subtree must respect the bound)",
              "Using float('inf') bounds when values may be the extremes — use None"],
    complexity="O(h + k) for the k-th element, O(n) for a full walk",
),

"Graph General": dict(
    summary="Build adjacency, then DFS/BFS with a visited set; topological order for dependencies.",
    how="""1. **Model** the input as a graph: grids (cells are nodes), edge lists (build `adj = defaultdict(list)`), equations (weighted edges a→b with value, b→a with 1/value).
2. **Traverse** with DFS or BFS and a `visited` set so each node is processed once.
3. **Count components** by starting a traversal from every unvisited node (Number of Islands).
4. **Dependencies** (Course Schedule): Kahn's algorithm — repeatedly take nodes with in-degree 0; if not all nodes are taken there is a cycle.
5. **Border trick** (Surrounded Regions): start from the border and mark what is safe, then flip the rest.""",
    recognise=["Grid of land/water, prerequisites, ratios between variables, cloning connected nodes"],
    steps=["Build the adjacency list", "visited = set()", "For each unvisited node: DFS/BFS",
           "Process neighbours", "Combine (count, order, result)"],
    template='''from collections import defaultdict, deque

def topo_order(n, edges):
    adj, indeg = defaultdict(list), [0] * n
    for a, b in edges:            # b must come before a
        adj[b].append(a)
        indeg[a] += 1
    q = deque(i for i in range(n) if indeg[i] == 0)
    order = []
    while q:
        u = q.popleft()
        order.append(u)
        for v in adj[u]:
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)
    return order if len(order) == n else []''',
    pitfalls=["Recursion depth on large grids — prefer an explicit stack", "Marking visited when popping instead of when pushing (duplicates in the queue)"],
    complexity="O(V + E)",
),

"Graph BFS": dict(
    summary="Shortest path in an unweighted graph = BFS by levels.",
    how="""When every move costs 1, **BFS finds the minimum number of moves**. Each state (a board square, a gene string, a word) is a node; neighbours are the states one move away.

* Push the start with distance 0, mark it visited **when you push it**.
* Pop a state, generate its neighbours, skip the visited ones, push them with distance + 1.
* The first time you pop the target, its distance is the answer.

Generating neighbours cleverly matters: change one letter at a time (26·L options) instead of comparing with every word.""",
    recognise=["'Minimum number of moves/steps/mutations'", "Each step has the same cost", "States you can enumerate"],
    steps=["queue = [(start, 0)], visited = {start}", "Pop (state, d)", "Target? return d",
           "Push unvisited neighbours with d + 1", "Queue empty → unreachable (-1 / 0)"],
    template='''from collections import deque

def bfs(start, target, neighbours):
    q, seen = deque([(start, 0)]), {start}
    while q:
        state, d = q.popleft()
        if state == target:
            return d
        for nxt in neighbours(state):
            if nxt not in seen:
                seen.add(nxt)
                q.append((nxt, d + 1))
    return -1''',
    pitfalls=["Marking visited on pop (exponential duplicates)", "Off-by-one: is the answer the number of moves or of states?"],
    complexity="O(states × neighbours per state)",
),

"Trie": dict(
    summary="A tree of characters for prefix questions.",
    how="""A trie stores words character by character: each node is a dictionary `children` plus an `end` flag.

* **Insert / search / startsWith** walk one node per character → O(length).
* **Wildcards** ('.') try every child at that position (DFS).
* **Searching many words in a grid** (Word Search II): build a trie of the words and DFS the grid once, walking the trie in step; prune branches whose words were all found.""",
    recognise=["Many words sharing prefixes", "'starts with', autocomplete", "Search a set of words at once"],
    steps=["root = empty node", "For each char: go to (or create) the child", "Mark end of word",
           "Search: follow chars; missing child → False", "Wildcard: try all children"],
    template='''class TrieNode:
    def __init__(self):
        self.children = {}
        self.end = False

def insert(root, word):
    node = root
    for ch in word:
        node = node.children.setdefault(ch, TrieNode())
    node.end = True''',
    pitfalls=["Confusing 'prefix exists' with 'word exists' (check the end flag)", "Not pruning in Word Search II → timeouts"],
    complexity="O(L) per operation; O(total characters) memory",
),

"Backtracking": dict(
    summary="Build a candidate step by step; undo the step after exploring it.",
    how="""Backtracking explores a **decision tree**: at each level choose one option, recurse, then undo the choice.

```
def backtrack(path, choices):
    if complete(path): record a copy; return
    for c in choices:
        if allowed(c): path.append(c); backtrack(...); path.pop()
```

* **Combinations** pass a start index so each set is generated once.
* **Permutations** keep a `used` set.
* **Pruning** (stop when the sum exceeds the target, when open < close, when a queen is attacked) is what makes it fast enough.""",
    recognise=["'All combinations / permutations / arrangements'", "Small n (≤ 10–20)", "Constraints checked as you build"],
    steps=["Start with an empty path", "Complete? record a copy", "For each allowed choice: add it",
           "Recurse", "Remove it (undo)"],
    template='''def subsets_of_size(n, k):
    out, path = [], []
    def bt(start):
        if len(path) == k:
            out.append(path[:])      # copy!
            return
        for x in range(start, n + 1):
            path.append(x)
            bt(x + 1)
            path.pop()               # undo
    bt(1)
    return out''',
    pitfalls=["Appending path itself instead of a copy", "Forgetting to undo the choice", "Missing the pruning that keeps it fast"],
    complexity="Exponential: O(branches^depth), reduced by pruning",
),

"Divide & Conquer": dict(
    summary="Split in halves, solve each, merge.",
    how="""Split the input into **independent halves**, solve each recursively, and combine:

* **Sorted array → balanced BST:** the middle element is the root; left half and right half become subtrees.
* **Sort List:** find the middle (fast/slow), sort both halves, merge them (merge sort, O(n log n), O(log n) stack).
* **Quad tree:** a square is a leaf if all its values are equal, otherwise split into four quadrants.
* **Merge k lists:** merge pairs of lists, halving the number of lists each round (or use a heap).""",
    recognise=["The problem on half the input is the same problem", "Merging two solved halves is easy", "Balanced structures"],
    steps=["Base case: size 0 or 1", "Split at the middle", "Solve the left half", "Solve the right half", "Merge the two answers"],
    template='''def merge_sort(a):
    if len(a) <= 1:
        return a
    mid = len(a) // 2
    left, right = merge_sort(a[:mid]), merge_sort(a[mid:])
    out, i, j = [], 0, 0
    while i < len(left) and j < len(right):
        if left[i] <= right[j]:
            out.append(left[i]); i += 1
        else:
            out.append(right[j]); j += 1
    return out + left[i:] + right[j:]''',
    pitfalls=["Not cutting the list at the middle (infinite recursion)", "Unbalanced splits destroy the log n depth"],
    complexity="T(n) = 2T(n/2) + O(n) → O(n log n)",
),

"Kadane's Algorithm": dict(
    summary="Best subarray ending here = max(element, element + best ending before).",
    how="""For the maximum-sum contiguous subarray, keep `cur` = best sum of a subarray **ending at the current index**:

`cur = max(x, cur + x)` — either extend the previous subarray or start again at `x`. The answer is the largest `cur` ever seen.

**Circular arrays:** the best wrap-around subarray is `total − (minimum subarray)`. Take the larger of the normal maximum and that, except when every number is negative (then the normal maximum is the answer).""",
    recognise=["Maximum (or minimum) sum of a contiguous subarray", "Negative numbers allowed"],
    steps=["cur = best = nums[0]", "For each next x", "cur = max(x, cur + x)", "best = max(best, cur)", "Return best"],
    template='''def max_subarray(nums):
    cur = best = nums[0]
    for x in nums[1:]:
        cur = max(x, cur + x)
        best = max(best, cur)
    return best''',
    pitfalls=["Initialising best = 0 (wrong when all numbers are negative)", "Circular case when all numbers are negative"],
    complexity="O(n) time, O(1) space",
),

"Binary Search": dict(
    summary="Halve the search space with a condition that is monotone.",
    how="""Binary search works whenever a condition is **False … False True … True** over the index range (or the answer range). Find the first True:

```
lo, hi = 0, n          # answer in [lo, hi]
while lo < hi:
    mid = (lo + hi) // 2
    if condition(mid): hi = mid
    else: lo = mid + 1
```

* **Rotated arrays:** one half around `mid` is always sorted; decide which, and whether the target lies in it.
* **2-D matrix:** index `k` ↔ `(k // cols, k % cols)`.
* **Peak:** if `nums[mid] < nums[mid+1]` a peak lies to the right.
* **Median of two arrays:** binary search the partition of the smaller array.""",
    recognise=["Sorted (or rotated sorted) input", "'O(log n)' required", "'Minimum value such that …' over a numeric range"],
    steps=["Define lo, hi so the answer is inside", "mid = (lo + hi) // 2", "Test the condition at mid",
           "Keep the half that contains the answer", "lo == hi → answer"],
    template='''def first_true(lo, hi, cond):
    while lo < hi:
        mid = (lo + hi) // 2
        if cond(mid):
            hi = mid
        else:
            lo = mid + 1
    return lo''',
    pitfalls=["Infinite loop from lo = mid (use mid + 1)", "Mixing inclusive and exclusive bounds", "Duplicates in rotated arrays"],
    complexity="O(log n)",
),

"Heap": dict(
    summary="Always know the smallest (or largest) item in O(log n).",
    how="""`heapq` keeps the smallest element at index 0; push and pop cost O(log n).

* **k-th largest:** keep a min-heap of size k; its top is the answer.
* **Greedy with a moving frontier** (IPO): sort projects by capital; push the affordable ones' profits into a max-heap (store `-profit`), take the best.
* **k smallest pairs:** start with `(nums1[i] + nums2[0], i, 0)` and push the next pair from the same row after each pop.
* **Running median:** a max-heap for the lower half and a min-heap for the upper half, balanced so sizes differ by at most one.""",
    recognise=["'k largest/smallest'", "Repeatedly take the best available option", "Streaming data with order statistics"],
    steps=["Choose min-heap or max-heap (negate)", "Push candidates", "Pop the best", "Push what becomes available",
           "Stop after k / when done"],
    template='''import heapq

def kth_largest(nums, k):
    heap = []
    for x in nums:
        heapq.heappush(heap, x)
        if len(heap) > k:
            heapq.heappop(heap)
    return heap[0]''',
    pitfalls=["Python has only a min-heap — negate values for a max-heap", "Pushing every pair up front (memory blow-up)"],
    complexity="O(n log k) or O(k log k)",
),

"Bit Manipulation": dict(
    summary="Work on the binary digits directly.",
    how="""Useful identities:

* `x & 1` — the lowest bit; `x >> 1` — drop it.
* `x & (x - 1)` — clears the lowest set bit (count bits in O(number of ones)).
* `a ^ a = 0`, `a ^ 0 = a` — XOR cancels pairs (Single Number).
* Count each bit position modulo 3 for 'every element appears three times'.
* The AND of a range is the **common prefix** of its ends: shift both right until equal.

Python integers are unbounded: mask with `& 0xFFFFFFFF` for 32-bit problems.""",
    recognise=["'Without extra space' with duplicates", "Binary strings", "Powers of two, 32-bit words"],
    steps=["Look at one bit position", "Extract it: (x >> i) & 1", "Combine with XOR / AND / OR",
           "Shift to the next bit", "Rebuild the number"],
    template='''def count_ones(n):
    c = 0
    while n:
        n &= n - 1      # clear the lowest set bit
        c += 1
    return c''',
    pitfalls=["Negative numbers in Python are infinitely sign-extended", "Operator precedence: write (x >> i) & 1 with brackets"],
    complexity="O(number of bits)",
),

"Math": dict(
    summary="Find the formula or the pattern instead of simulating.",
    how="""Before simulating, look for the arithmetic:

* **Digits** with `% 10` and `// 10` (Palindrome Number without strings).
* **Carry** from the last digit (Plus One).
* **Trailing zeros of n!** = number of factors 5: `n//5 + n//25 + …`.
* **Square root** by binary search on the answer.
* **Fast power:** `x^n = (x^(n/2))²`, O(log n).
* **Points on a line:** for each point, count others by **reduced slope** `(dy/g, dx/g)` with a fixed sign.""",
    recognise=["Large n where simulation is too slow", "Digits, divisibility, powers, geometry"],
    steps=["Write a few small cases by hand", "Spot the pattern / formula", "Handle signs and zero",
           "Implement with integers", "Check overflow and edge cases"],
    template='''def fast_pow(x, n):
    if n < 0:
        x, n = 1 / x, -n
    result = 1.0
    while n:
        if n & 1:
            result *= x
        x *= x
        n >>= 1
    return result''',
    pitfalls=["Floating-point slopes (use reduced integer pairs)", "Negative exponents and n = −2³¹"],
    complexity="Usually O(log n) or O(number of digits)",
),

"1D DP": dict(
    summary="dp[i] from a few earlier dp values.",
    how="""Dynamic programming = **recursion + remembering answers**. For one-dimensional problems:

1. **State:** `dp[i]` = the answer for the first i elements (or for amount i).
2. **Transition:** how `dp[i]` follows from smaller states — climb 1 or 2 steps, rob this house or not, last coin used, last word that ends at i.
3. **Base cases:** `dp[0]`, sometimes `dp[1]`.
4. **Order:** fill from small to large; often only the last two values are needed (O(1) space).

Longest Increasing Subsequence improves from O(n²) to O(n log n) with 'patience sorting' tails + binary search.""",
    recognise=["'Number of ways', 'minimum cost', 'can it be done'", "Choices at each position that affect later ones",
               "Overlapping subproblems in a recursive solution"],
    steps=["Define dp[i] in words", "Write the recurrence", "Set the base cases", "Fill dp in increasing i",
           "Answer = dp[n] (or max of dp)"],
    template='''def rob(nums):
    take, skip = 0, 0           # best with / without the previous house
    for x in nums:
        take, skip = skip + x, max(take, skip)
    return max(take, skip)''',
    pitfalls=["Not defining the state precisely in words first", "Wrong base case (dp[0] for 'amount 0' is 0 coins, not inf)"],
    complexity="O(n·choices) time, O(n) or O(1) space",
),

"Multidimensional DP": dict(
    summary="dp[i][j] over two indices (grid position, two prefixes, day and state).",
    how="""When the state needs two numbers — a cell `(r, c)`, prefixes of two strings `(i, j)`, or `(day, transactions)` — fill a 2-D table:

* **Grids:** `dp[r][c]` from the cell above and the cell to the left (Minimum Path Sum, Unique Paths II, Maximal Square uses three neighbours).
* **Two strings:** `dp[i][j]` for `s1[:i]` and `s2[:j]` (Edit Distance, Interleaving String).
* **Substrings:** `dp[i][j]` for `s[i..j]`, or expand around each centre (Longest Palindromic Substring).
* **Stock with k transactions:** `buy[j]`, `sell[j]` for j transactions.

Usually one row is enough (rolling array) → O(n) space.""",
    recognise=["Grid paths", "Comparing/aligning two strings", "Limited number of transactions/operations"],
    steps=["Define dp[i][j] in words", "Recurrence from neighbours", "Initialise first row / column",
           "Fill row by row", "Answer at dp[m][n] (or the best cell)"],
    template='''def min_path_sum(grid):
    m, n = len(grid), len(grid[0])
    dp = [float("inf")] * (n + 1)
    dp[1] = 0
    for r in range(m):
        for c in range(n):
            dp[c + 1] = grid[r][c] + min(dp[c], dp[c + 1])
    return dp[n]''',
    pitfalls=["Index shift between dp (size n+1) and the string (size n)", "Overwriting a value in the rolling array that is still needed"],
    complexity="O(m·n) time, O(n) space with a rolling row",
),
}
