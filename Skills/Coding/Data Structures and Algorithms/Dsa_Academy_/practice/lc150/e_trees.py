from _h import P, E, F, D

NEXT_NODE = '''class Node:
    def __init__(self, val=0, left=None, right=None, next=None):
        self.val = val
        self.left = left
        self.right = right
        self.next = next
'''

PROBLEMS = [

# ── Binary Tree General ──────────────────────────────────────────────────────
P("Maximum Depth of Binary Tree", num=104, method="maxDepth", sig="root:TreeNode", returns="int",
  statement="""Return the maximum depth: the number of nodes on the longest path from the root down to a leaf.""",
  constraints=["0 ≤ nodes ≤ 10⁴"],
  examples=[E([3, 9, 20, None, None, 15, 7], out=3), E([1, None, 2], out=2)],
  hidden=[[[]], [[0]], [[1, 2, 3, 4, None, None, 5, 6]], [[1, 2, None, 3, None, 4]]],
  reference='''class Solution:
    def maxDepth(self, root):
        depth, level = 0, [root] if root else []
        while level:
            depth += 1
            level = [c for n in level for c in (n.left, n.right) if c]
        return depth
''',
  pattern="Recursion (or BFS by levels)", complexity="O(n) time · O(h) space",
  principles=["Base case: an empty tree has depth 0.",
              "depth(node) = 1 + max(depth(left), depth(right)).",
              "Equivalent BFS: count the levels.",
              "On very deep trees prefer BFS or an explicit stack (Python recursion limit)."],
  diagram=D("tree", tree=[3, 9, 20, None, None, 15, 7], frames=[
      F("Leaves 9, 15, 7 have depth 1.", label={"9": "1", "15": "1", "7": "1"}),
      F("20 → 1 + max(1, 1) = 2.", label={"9": "1", "15": "1", "7": "1", "20": "2"}, hl=[20]),
      F("Root → 1 + max(1, 2) = 3.", label={"9": "1", "20": "2", "3": "3"}, ok=[3, 20, 15])]),
  gen='''def gen(rng):
    return [rand_tree(rng, 10000)]
'''),

P("Same Tree", num=100, method="isSameTree", sig="p:TreeNode, q:TreeNode", returns="bool",
  statement="""Return `true` if the two binary trees have the same structure and the same values.""",
  constraints=["0 ≤ nodes ≤ 100"],
  examples=[E([1, 2, 3], [1, 2, 3], out=True), E([1, 2], [1, None, 2], out=False), E([1, 2, 1], [1, 1, 2], out=False)],
  hidden=[[[], []], [[1], []], [[1, 2, 3, 4], [1, 2, 3, 4]], [[1, 2, 3, 4], [1, 2, 3, None, 4]]],
  reference='''class Solution:
    def isSameTree(self, p, q):
        if not p or not q:
            return p is q
        return p.val == q.val and self.isSameTree(p.left, q.left) and self.isSameTree(p.right, q.right)
''',
  pattern="Recursion on pairs", complexity="O(n) time · O(h) space",
  principles=["Compare the trees node by node, recursing on (left, left) and (right, right).",
              "Both empty → True; exactly one empty → False.",
              "Values must match at every pair.",
              "Short-circuit with 'and'."],
  diagram=D("tree", tree=[1, 2, 3], frames=[
      F("Roots 1 = 1.", ok=[1]),
      F("Left 2 = 2, right 3 = 3 → same.", ok=[1, 2, 3])])),

P("Invert Binary Tree", num=226, method="invertTree", sig="root:TreeNode", returns="TreeNode",
  statement="""Mirror the tree (swap every node's left and right children) and return its root.""",
  constraints=["0 ≤ nodes ≤ 100"],
  examples=[E([4, 2, 7, 1, 3, 6, 9], out=[4, 7, 2, 9, 6, 3, 1]), E([2, 1, 3], out=[2, 3, 1]), E([], out=[])],
  hidden=[[[1]], [[1, 2]], [[1, None, 2, 3]]],
  reference='''class Solution:
    def invertTree(self, root):
        if root:
            root.left, root.right = self.invertTree(root.right), self.invertTree(root.left)
        return root
''',
  pattern="Recursion: swap children", complexity="O(n) time · O(h) space",
  principles=["At every node swap left and right.",
              "Do it for both subtrees (before or after the swap — both work).",
              "Return the same root.",
              "BFS with a queue works too."],
  diagram=D("tree", tree=[4, 2, 7, 1, 3, 6, 9], frames=[
      F("Swap the children of 4.", hl=[4]),
      F("Recursively every subtree is mirrored.", tree_after=[4, 7, 2, 9, 6, 3, 1], ok=[4, 7, 2, 9, 6, 3, 1])])),

P("Symmetric Tree", num=101, method="isSymmetric", sig="root:TreeNode", returns="bool",
  statement="""Return `true` if the tree is a mirror of itself around its centre.""",
  constraints=["1 ≤ nodes ≤ 1000"],
  examples=[E([1, 2, 2, 3, 4, 4, 3], out=True), E([1, 2, 2, None, 3, None, 3], out=False)],
  hidden=[[[1]], [[1, 2, 3]], [[1, 2, 2, 2, None, 2]], [[1, 2, 2, None, 3, 3]]],
  reference='''class Solution:
    def isSymmetric(self, root):
        def mirror(a, b):
            if not a or not b:
                return a is b
            return a.val == b.val and mirror(a.left, b.right) and mirror(a.right, b.left)
        return mirror(root.left, root.right)
''',
  pattern="Recursion on mirrored pairs", complexity="O(n) time · O(h) space",
  principles=["Compare the left subtree with the right subtree as mirror images.",
              "mirror(a, b): values equal, a.left mirrors b.right and a.right mirrors b.left.",
              "Both None → True; one None → False.",
              "Start with mirror(root.left, root.right)."],
  diagram=D("tree", tree=[1, 2, 2, 3, 4, 4, 3], frames=[
      F("Outer pair 3 ↔ 3.", ok=[3]),
      F("Inner pair 4 ↔ 4 → symmetric.", ok=[3, 4, 2])])),

P("Construct Binary Tree from Preorder and Inorder Traversal", num=105, method="buildTree", sig="preorder:int[], inorder:int[]", returns="TreeNode",
  statement="""Given the preorder and inorder traversals of a tree with **unique** values, build and return the tree.""",
  constraints=["1 ≤ n ≤ 3000", "values are unique"],
  examples=[E([3, 9, 20, 15, 7], [9, 3, 15, 20, 7], out=[3, 9, 20, None, None, 15, 7]), E([-1], [-1], out=[-1])],
  hidden=[[[1, 2], [2, 1]], [[1, 2], [1, 2]], [[1, 2, 4, 5, 3, 6], [4, 2, 5, 1, 6, 3]]],
  reference='''class Solution:
    def buildTree(self, preorder, inorder):
        pos = {v: i for i, v in enumerate(inorder)}
        it = iter(preorder)
        def build(lo, hi):
            if lo > hi:
                return None
            val = next(it)
            node = TreeNode(val)
            node.left = build(lo, pos[val] - 1)
            node.right = build(pos[val] + 1, hi)
            return node
        return build(0, len(inorder) - 1)
''',
  pattern="Root from preorder, split by inorder", complexity="O(n) time · O(n) space",
  principles=["preorder[0] is the root.",
              "Its index in inorder splits the inorder list into the left subtree and the right subtree.",
              "Recurse: build the left subtree first (preorder lists the whole left subtree next), then the right.",
              "A dict value → inorder index makes each split O(1)."],
  diagram=D("array", rows=[["preorder", [3, 9, 20, 15, 7]], ["inorder", [9, 3, 15, 20, 7]]], frames=[
      F("Root 3; inorder splits [9] | [15, 20, 7].", ok={"preorder": [0], "inorder": [1]}, hl={"inorder": [0]}),
      F("Left subtree: 9. Right subtree root: 20.", ok={"preorder": [1, 2]}, hl={"inorder": [2, 3, 4]}),
      F("20 splits [15] | [7].", ok={"preorder": [3, 4]})])),

P("Construct Binary Tree from Inorder and Postorder Traversal", num=106, method="buildTree", sig="inorder:int[], postorder:int[]", returns="TreeNode",
  statement="""Given the inorder and postorder traversals of a tree with **unique** values, build and return the tree.""",
  constraints=["1 ≤ n ≤ 3000", "values are unique"],
  examples=[E([9, 3, 15, 20, 7], [9, 15, 7, 20, 3], out=[3, 9, 20, None, None, 15, 7]), E([-1], [-1], out=[-1])],
  hidden=[[[2, 1], [2, 1]], [[1, 2], [2, 1]], [[4, 2, 5, 1, 6, 3], [4, 5, 2, 6, 3, 1]]],
  reference='''class Solution:
    def buildTree(self, inorder, postorder):
        pos = {v: i for i, v in enumerate(inorder)}
        post = list(postorder)
        def build(lo, hi):
            if lo > hi:
                return None
            val = post.pop()
            node = TreeNode(val)
            node.right = build(pos[val] + 1, hi)
            node.left = build(lo, pos[val] - 1)
            return node
        return build(0, len(inorder) - 1)
''',
  pattern="Root from the END of postorder", complexity="O(n) time · O(n) space",
  principles=["The last postorder value is the root.",
              "Its inorder index splits left and right subtrees.",
              "Taking values from the end of postorder, build the RIGHT subtree first, then the left.",
              "Use a dict for inorder positions."],
  diagram=D("array", rows=[["inorder", [9, 3, 15, 20, 7]], ["postorder", [9, 15, 7, 20, 3]]], frames=[
      F("Root 3 (last of postorder).", ok={"postorder": [4], "inorder": [1]}),
      F("Right subtree root 20, built first.", ok={"postorder": [3]}, hl={"inorder": [2, 3, 4]}),
      F("Then 7, 15, and finally the left subtree 9.", ok={"postorder": [0, 1, 2]})])),

P("Populating Next Right Pointers in Each Node II", num=117, method="connect", sig="root:NextTree", returns="NextTree", preamble=NEXT_NODE,
  statement="""Set every node's `next` pointer to the next node to its right on the **same level** (or `None`). The tree is any binary tree. Return the root.

Output format: each level read through the `next` pointers, followed by `"#"`.""",
  constraints=["0 ≤ nodes ≤ 6000", "Follow-up: O(1) extra space"],
  examples=[E([1, 2, 3, 4, 5, None, 7], out=[1, "#", 2, 3, "#", 4, 5, 7, "#"]), E([], out=[])],
  hidden=[[[1]], [[1, 2]], [[1, None, 2, 3]], [[1, 2, 3, 4, None, None, 5]]],
  reference='''class Solution:
    def connect(self, root):
        head = root
        while head:
            dummy = tail = Node(0)
            cur = head
            while cur:
                for child in (cur.left, cur.right):
                    if child:
                        tail.next = child
                        tail = child
                cur = cur.next
            head = dummy.next
        return root
''',
  pattern="Walk a level through next, build the next level", complexity="O(n) time · O(1) space",
  principles=["The current level is already linked through next (the root alone is level 0).",
              "Walk it with cur = cur.next and append each child to a dummy-headed list for the next level.",
              "The dummy's next is the first node of the next level.",
              "Repeat until a level has no children — no queue needed."],
  diagram=D("tree", tree=[1, 2, 3, 4, 5, None, 7], frames=[
      F("Level 1: 2 → 3.", hl=[2, 3], label={"2": "→3"}),
      F("Walking 2 → 3 links their children: 4 → 5 → 7.", ok=[4, 5, 7], label={"2": "→3", "4": "→5", "5": "→7"})])),

P("Flatten Binary Tree to Linked List", num=114, method="flatten", sig="root:TreeNode", returns="void", inplace=0,
  statement="""Flatten the tree **in place** into a 'linked list' that uses the `right` pointers, in **preorder**, with every `left` pointer set to `None`.""",
  constraints=["0 ≤ nodes ≤ 2000"],
  examples=[E([1, 2, 5, 3, 4, None, 6], out=[1, None, 2, None, 3, None, 4, None, 5, None, 6]), E([], out=[]), E([0], out=[0])],
  hidden=[[[1, 2]], [[1, None, 2, 3]], [[1, 2, 3, 4, 5]]],
  reference='''class Solution:
    def flatten(self, root):
        cur = root
        while cur:
            if cur.left:
                pre = cur.left
                while pre.right:
                    pre = pre.right
                pre.right = cur.right
                cur.right = cur.left
                cur.left = None
            cur = cur.right
''',
  pattern="Rewire the left subtree in front of the right (Morris-like)", complexity="O(n) time · O(1) space",
  principles=["At a node with a left subtree: find the rightmost node of that left subtree (it is the last in preorder).",
              "Attach the current right subtree after it.",
              "Move the left subtree to the right and clear left.",
              "Continue with cur.right."],
  diagram=D("tree", tree=[1, 2, 5, 3, 4, None, 6], frames=[
      F("At 1: the rightmost of the left subtree is 4; hang 5 under it.", hl=[1, 4, 5]),
      F("Move 2 to the right of 1. Repeat at 2 (3 goes before 4).", hl=[2, 3]),
      F("Result: 1 → 2 → 3 → 4 → 5 → 6 along right pointers.", tree_after=[1, None, 2, None, 3, None, 4, None, 5, None, 6], ok=[1, 2, 3, 4, 5, 6])])),

P("Path Sum", num=112, method="hasPathSum", sig="root:TreeNode, targetSum:int", returns="bool",
  statement="""Return `true` if some **root-to-leaf** path has values summing to `targetSum`.""",
  constraints=["0 ≤ nodes ≤ 5000", "−1000 ≤ val ≤ 1000"],
  examples=[E([5, 4, 8, 11, None, 13, 4, 7, 2, None, None, None, 1], 22, out=True), E([1, 2, 3], 5, out=False), E([], 0, out=False)],
  hidden=[[[1, 2], 1], [[1, 2], 3], [[-2, None, -3], -5], [[1], 1]],
  reference='''class Solution:
    def hasPathSum(self, root, targetSum):
        if not root:
            return False
        rest = targetSum - root.val
        if not root.left and not root.right:
            return rest == 0
        return self.hasPathSum(root.left, rest) or self.hasPathSum(root.right, rest)
''',
  pattern="Top-down: pass the remaining sum", complexity="O(n) time · O(h) space",
  principles=["Subtract the node's value from the target and pass the rest down.",
              "Only at a LEAF (no children) check whether the rest is 0.",
              "An empty tree has no path (even for target 0).",
              "Return True if either subtree succeeds."],
  diagram=D("tree", tree=[5, 4, 8, 11, None, 13, 4, 7, 2, None, None, None, 1], frames=[
      F("Remaining: 22 → 17 → 13 → 2.", label={"5": "17", "4": "13", "11": "2"}, hl=[5, 4, 11]),
      F("Leaf 2: 2 − 2 = 0 → true.", ok=[5, 4, 11, 2])])),

P("Sum Root to Leaf Numbers", num=129, method="sumNumbers", sig="root:TreeNode", returns="int",
  statement="""Each node holds a digit 0–9. Each root-to-leaf path forms a number (1→2→3 is 123). Return the sum of all these numbers.""",
  constraints=["1 ≤ nodes ≤ 1000", "depth ≤ 10"],
  examples=[E([1, 2, 3], out=25, note="12 + 13."), E([4, 9, 0, 5, 1], out=1026, note="495 + 491 + 40.")],
  hidden=[[[0]], [[1, 0]], [[9, 9, 9, 9, 9, 9, 9]], [[1, None, 2, None, 3]]],
  reference='''class Solution:
    def sumNumbers(self, root):
        def dfs(node, num):
            if not node:
                return 0
            num = num * 10 + node.val
            if not node.left and not node.right:
                return num
            return dfs(node.left, num) + dfs(node.right, num)
        return dfs(root, 0)
''',
  pattern="Top-down: carry the number formed so far", complexity="O(n) time · O(h) space",
  principles=["Pass down the number built so far: num * 10 + node.val.",
              "At a leaf return the number.",
              "At an inner node return the sum of both subtrees' results.",
              "Empty child contributes 0."],
  diagram=D("tree", tree=[4, 9, 0, 5, 1], frames=[
      F("4 → 49 → 495 and 491.", label={"4": "4", "9": "49", "5": "495", "1": "491"}, hl=[4, 9]),
      F("4 → 40. Sum 495 + 491 + 40 = 1026.", label={"5": "495", "1": "491", "0": "40"}, ok=[5, 1, 0])])),

P("Binary Tree Maximum Path Sum", reuse="lc124",
  principles=["A path may start and end anywhere but cannot turn twice.",
              "gain(node) = node.val + max(0, gain(left), gain(right)) — the best path going DOWN from node (negative branches are dropped).",
              "At each node a path can also bend through it: node.val + max(0, gain(left)) + max(0, gain(right)); keep the best.",
              "Return gain to the parent (one branch), record the bent path globally (both branches)."],
  diagram=D("tree", tree=[-10, 9, 20, None, None, 15, 7], frames=[
      F("gain(15) = 15, gain(7) = 7.", label={"15": "15", "7": "7"}),
      F("At 20: bent path 15 + 20 + 7 = 42 (best). gain(20) = 35.", label={"15": "15", "7": "7", "20": "42"}, ok=[15, 20, 7]),
      F("At −10: 9 − 10 + 35 = 34 < 42. Answer 42.", label={"-10": "34", "20": "35"})])),

P("Binary Search Tree Iterator", reuse="lc173",
  principles=["Simulate an in-order traversal lazily with a stack.",
              "Initially push the root and all its left descendants.",
              "next(): pop a node (the next smallest), then push its right child and that child's left descendants.",
              "hasNext(): the stack is not empty. Average O(1) per call, O(h) memory."],
  diagram=D("tree", tree=[7, 3, 15, None, None, 9, 20], frames=[
      F("Stack after init: 7, 3.", hl=[7, 3]),
      F("next() = 3, next() = 7 then push 15, 9.", ok=[3, 7], hl=[15, 9]),
      F("Values come out sorted: 3 7 9 15 20.", ok=[3, 7, 9, 15, 20])])),

P("Count Complete Tree Nodes", num=222, method="countNodes", sig="root:TreeNode", returns="int",
  statement="""Count the nodes of a **complete** binary tree (every level full except possibly the last, which is filled from the left) in less than O(n) time.""",
  constraints=["0 ≤ nodes ≤ 5·10⁴", "the tree is complete"],
  examples=[E([1, 2, 3, 4, 5, 6], out=6), E([], out=0), E([1], out=1)],
  hidden=[[[1, 2]], [[1, 2, 3]], [list(range(1, 16))], [list(range(1, 12))]],
  reference='''class Solution:
    def countNodes(self, root):
        def height(node, left):
            h = 0
            while node:
                h += 1
                node = node.left if left else node.right
            return h
        if not root:
            return 0
        lh, rh = height(root, True), height(root, False)
        if lh == rh:
            return (1 << lh) - 1
        return 1 + self.countNodes(root.left) + self.countNodes(root.right)
''',
  pattern="Perfect subtrees counted by formula", complexity="O(log² n) time",
  principles=["Measure the leftmost depth and the rightmost depth of a subtree.",
              "If they are equal the subtree is perfect: it has 2^h − 1 nodes — no need to visit them.",
              "Otherwise count 1 + left + right recursively.",
              "At least one of the two children is perfect each time → O(log² n)."],
  diagram=D("tree", tree=[1, 2, 3, 4, 5, 6], frames=[
      F("Root: left depth 3, right depth 2 → not perfect.", hl=[1]),
      F("Subtree 2 is perfect (depth 2): 3 nodes by formula.", ok=[2, 4, 5]),
      F("Subtree 3 has 2 nodes → total 1 + 3 + 2 = 6.", ok=[3, 6])]),
  gen='''def gen(rng):
    return [list(range(1, 50001))]
'''),

P("Lowest Common Ancestor of a Binary Tree", reuse="lc236",
  principles=["Search both nodes in one recursion.",
              "If the current node is p or q, return it.",
              "If p and q are found in different subtrees, the current node is their LCA.",
              "Otherwise pass up whichever side found something."],
  diagram=D("tree", tree=[3, 5, 1, 6, 2, 0, 8, None, None, 7, 4], frames=[
      F("p = 5 found in the left subtree, q = 1 in the right.", hl=[5, 1]),
      F("Both sides non-empty at 3 → LCA = 3.", ok=[3])])),

# ── Binary Tree BFS ──────────────────────────────────────────────────────────
P("Binary Tree Right Side View", reuse="lc199",
  principles=["Do a level-order traversal.",
              "The last node of each level is what you see from the right.",
              "(DFS alternative: visit right before left and record the first node at each new depth.)",
              "O(n) time."],
  diagram=D("tree", tree=[1, 2, 3, None, 5, None, 4], frames=[
      F("Level 0: 1. Level 1: 2, 3 → 3.", ok=[1, 3]),
      F("Level 2: 5, 4 → 4. View [1, 3, 4].", ok=[1, 3, 4])])),

P("Average of Levels in Binary Tree", num=637, method="averageOfLevels", sig="root:TreeNode", returns="float[]", compare="float",
  statement="""Return the average value of the nodes on each level (answers within 10⁻⁵ are accepted).""",
  constraints=["1 ≤ nodes ≤ 10⁴"],
  examples=[E([3, 9, 20, None, None, 15, 7], out=[3.0, 14.5, 11.0]), E([3, 9, 20, 15, 7], out=[3.0, 14.5, 11.0])],
  hidden=[[[1]], [[2147483647, 2147483647, 2147483647]], [[1, 2, None, 3]]],
  reference='''from collections import deque
class Solution:
    def averageOfLevels(self, root):
        out, q = [], deque([root])
        while q:
            total, size = 0, len(q)
            for _ in range(size):
                node = q.popleft()
                total += node.val
                if node.left:
                    q.append(node.left)
                if node.right:
                    q.append(node.right)
            out.append(total / size)
        return out
''',
  pattern="BFS by levels", complexity="O(n) time · O(width) space",
  principles=["Process the queue level by level (size = len(q) at the start of a level).",
              "Sum the values of exactly size nodes, pushing their children.",
              "Append sum / size.",
              "Python integers do not overflow, so large values are safe."],
  diagram=D("tree", tree=[3, 9, 20, None, None, 15, 7], frames=[
      F("Level 0: 3 → 3.0", hl=[3]),
      F("Level 1: (9 + 20) / 2 = 14.5", hl=[9, 20]),
      F("Level 2: (15 + 7) / 2 = 11.0", hl=[15, 7])])),

P("Binary Tree Level Order Traversal", num=102, method="levelOrder", sig="root:TreeNode", returns="int[][]",
  statement="""Return the values level by level, left to right.""",
  constraints=["0 ≤ nodes ≤ 2000"],
  examples=[E([3, 9, 20, None, None, 15, 7], out=[[3], [9, 20], [15, 7]]), E([1], out=[[1]]), E([], out=[])],
  hidden=[[[1, 2]], [[1, 2, 3, 4, None, None, 5]], [[1, None, 2, None, 3]]],
  reference='''class Solution:
    def levelOrder(self, root):
        out, level = [], [root] if root else []
        while level:
            out.append([n.val for n in level])
            level = [c for n in level for c in (n.left, n.right) if c]
        return out
''',
  pattern="BFS by levels", complexity="O(n) time · O(width) space",
  principles=["Start with the root's level.",
              "Record the values of the current level.",
              "The next level = the children of the current level, left to right.",
              "Stop when a level is empty."],
  diagram=D("tree", tree=[3, 9, 20, None, None, 15, 7], frames=[
      F("[3]", hl=[3]), F("[9, 20]", hl=[9, 20]), F("[15, 7]", hl=[15, 7])])),

P("Binary Tree Zigzag Level Order Traversal", num=103, method="zigzagLevelOrder", sig="root:TreeNode", returns="int[][]",
  statement="""Return the level-order values, alternating direction: left→right, then right→left, and so on.""",
  constraints=["0 ≤ nodes ≤ 2000"],
  examples=[E([3, 9, 20, None, None, 15, 7], out=[[3], [20, 9], [15, 7]]), E([1], out=[[1]]), E([], out=[])],
  hidden=[[[1, 2, 3, 4, None, None, 5]], [[1, 2, 3, 4, 5, 6, 7]]],
  reference='''class Solution:
    def zigzagLevelOrder(self, root):
        out, level, flip = [], [root] if root else [], False
        while level:
            vals = [n.val for n in level]
            out.append(vals[::-1] if flip else vals)
            flip = not flip
            level = [c for n in level for c in (n.left, n.right) if c]
        return out
''',
  pattern="BFS by levels + reverse every other level", complexity="O(n) time",
  principles=["Do a normal level-order traversal.",
              "Reverse the values of every second level (the traversal order itself stays left → right).",
              "Keep a boolean that flips after each level.",
              "(Or append to the left of a deque on odd levels.)"],
  diagram=D("tree", tree=[3, 9, 20, None, None, 15, 7], frames=[
      F("Level 0 → [3]", hl=[3]), F("Level 1 reversed → [20, 9]", hl=[20, 9]), F("Level 2 → [15, 7]", hl=[15, 7])])),

# ── Binary Search Tree ───────────────────────────────────────────────────────
P("Minimum Absolute Difference in BST", num=530, method="getMinimumDifference", sig="root:TreeNode", returns="int",
  statement="""Return the minimum absolute difference between the values of any two different nodes of the BST.""",
  constraints=["2 ≤ nodes ≤ 10⁴"],
  examples=[E([4, 2, 6, 1, 3], out=1), E([1, 0, 48, None, None, 12, 49], out=1)],
  hidden=[[[1, None, 3]], [[5, 1, 10]], [[236, 104, 701, None, 227, None, 911]]],
  reference='''class Solution:
    def getMinimumDifference(self, root):
        best, prev, stack, node = float("inf"), None, [], root
        while stack or node:
            while node:
                stack.append(node)
                node = node.left
            node = stack.pop()
            if prev is not None:
                best = min(best, node.val - prev)
            prev = node.val
            node = node.right
        return best
''',
  pattern="In-order = sorted; compare neighbours", complexity="O(n) time · O(h) space",
  principles=["An in-order traversal of a BST visits values in sorted order.",
              "In a sorted list the closest pair is always adjacent.",
              "Keep the previous value and update the minimum difference.",
              "Iterative traversal avoids recursion limits."],
  diagram=D("tree", tree=[4, 2, 6, 1, 3], frames=[
      F("In-order: 1, 2, 3, 4, 6.", label={"1": "1st", "2": "2nd", "3": "3rd", "4": "4th", "6": "5th"}),
      F("Adjacent differences 1, 1, 1, 2 → 1.", ok=[1, 2])])),

P("Kth Smallest Element in a BST", num=230, method="kthSmallest", sig="root:TreeNode, k:int", returns="int",
  statement="""Return the `k`-th smallest value (1-indexed) in the BST.""",
  constraints=["1 ≤ k ≤ n ≤ 10⁴"],
  examples=[E([3, 1, 4, None, 2], 1, out=1), E([5, 3, 6, 2, 4, None, None, 1], 3, out=3)],
  hidden=[[[1], 1], [[2, 1, 3], 3], [[5, 3, 6, 2, 4, None, None, 1], 6]],
  reference='''class Solution:
    def kthSmallest(self, root, k):
        stack, node = [], root
        while stack or node:
            while node:
                stack.append(node)
                node = node.left
            node = stack.pop()
            k -= 1
            if k == 0:
                return node.val
            node = node.right
''',
  pattern="In-order traversal, stop at k", complexity="O(h + k) time · O(h) space",
  principles=["In-order traversal yields values in increasing order.",
              "Use an explicit stack so you can stop as soon as k values have been produced.",
              "Decrease k on every visited node; when it reaches 0, return that value.",
              "Follow-up (frequent updates): store subtree sizes in the nodes."],
  diagram=D("tree", tree=[5, 3, 6, 2, 4, None, None, 1], frames=[
      F("Go left: 5, 3, 2, 1 on the stack.", hl=[5, 3, 2, 1]),
      F("Pop 1 (k=2 left), 2 (k=1), 3 (k=0) → 3.", ok=[1, 2, 3])])),

P("Validate Binary Search Tree", num=98, method="isValidBST", sig="root:TreeNode", returns="bool",
  statement="""Return `true` if the tree is a valid BST: every node's left subtree has only smaller values, its right subtree only larger values, and both subtrees are BSTs.""",
  constraints=["1 ≤ nodes ≤ 10⁴", "−2³¹ ≤ val ≤ 2³¹ − 1"],
  examples=[E([2, 1, 3], out=True), E([5, 1, 4, None, None, 3, 6], out=False, note="4 is in 5's right subtree but smaller than 5.")],
  hidden=[[[1]], [[1, 1]], [[5, 4, 6, None, None, 3, 7]], [[2147483647]], [[3, 1, 5, 0, 2, 4, 6]]],
  reference='''class Solution:
    def isValidBST(self, root):
        def ok(node, lo, hi):
            if not node:
                return True
            if (lo is not None and node.val <= lo) or (hi is not None and node.val >= hi):
                return False
            return ok(node.left, lo, node.val) and ok(node.right, node.val, hi)
        return ok(root, None, None)
''',
  pattern="Pass (low, high) bounds down", complexity="O(n) time · O(h) space",
  principles=["Checking only parent vs child is not enough: a node must respect ALL its ancestors.",
              "Pass an open interval (low, high) down the recursion.",
              "Going left the upper bound becomes the node's value; going right the lower bound does.",
              "Use None for 'no bound' (values may be ±2³¹)."],
  diagram=D("tree", tree=[5, 4, 6, None, None, 3, 7], frames=[
      F("6 is in (5, ∞) ✓.", ok=[5, 6], label={"6": "(5,∞)"}),
      F("3 must be in (5, 6) — it is not → false.", bad=[3], label={"3": "(5,6)"})])),
]
