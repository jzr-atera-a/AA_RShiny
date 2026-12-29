# Binary trees, BST, graphs, trie, backtracking: standard solutions, your ideas and optimal overrides.
from ._s import S

SOL = {
"lc104": [S("Standard", "Breadth-first, count the levels", "O(n)", "O(width)",
 "Process the tree level by level with a queue; the number of levels is the depth.",
 '''
class Solution:
    def maxDepth(self, root):
        if not root:
            return 0
        q, depth = deque([root]), 0
        while q:
            depth += 1
            for _ in range(len(q)):
                n = q.popleft()
                if n.left: q.append(n.left)
                if n.right: q.append(n.right)
        return depth
''')],
"lc100": [S("Standard", "Compare serialisations", "O(n)", "O(n)",
 "Two trees are the same when their pre-order listings including empty children are equal.",
 '''
class Solution:
    def isSameTree(self, p, q):
        def ser(n):
            return "#" if not n else "%d,%s,%s" % (n.val, ser(n.left), ser(n.right))
        return ser(p) == ser(q)
''')],
"lc226": [S("Standard", "Breadth-first swap", "O(n)", "O(width)",
 "Visit every node with a queue and swap its children.",
 '''
class Solution:
    def invertTree(self, root):
        q = deque([root] if root else [])
        while q:
            n = q.popleft()
            n.left, n.right = n.right, n.left
            if n.left: q.append(n.left)
            if n.right: q.append(n.right)
        return root
''')],
"lc101": [S("Standard", "Each level must read the same both ways", "O(n)", "O(width)",
 "Collect every level including gaps; a symmetric tree has palindromic levels.",
 '''
class Solution:
    def isSymmetric(self, root):
        level = [root]
        while any(level):
            vals = [n.val if n else None for n in level]
            if vals != vals[::-1]:
                return False
            level = [c for n in level if n for c in (n.left, n.right)]
        return True
''')],
"lc105": [S("Standard", "Recursion with list slicing and index()", "O(n²)", "O(n²)",
 "The first preorder value is the root; find it in inorder to split the left and right subtrees. A hash map of inorder positions makes it O(n).",
 '''
class Solution:
    def buildTree(self, preorder, inorder):
        if not preorder:
            return None
        root = TreeNode(preorder[0])
        i = inorder.index(preorder[0])
        root.left = self.buildTree(preorder[1:i + 1], inorder[:i])
        root.right = self.buildTree(preorder[i + 1:], inorder[i + 1:])
        return root
''')],
"lc106": [S("Standard", "Recursion with list slicing and index()", "O(n²)", "O(n²)",
 "The last postorder value is the root; split inorder around it.",
 '''
class Solution:
    def buildTree(self, inorder, postorder):
        if not postorder:
            return None
        root = TreeNode(postorder[-1])
        i = inorder.index(postorder[-1])
        root.left = self.buildTree(inorder[:i], postorder[:i])
        root.right = self.buildTree(inorder[i + 1:], postorder[i:-1])
        return root
''')],
"lc117": [S("Standard", "Level-order with a queue", "O(n)", "O(width)",
 "Link each node to the next one in its level. The optimal version walks the already-linked level and needs no queue.",
 '''
class Solution:
    def connect(self, root):
        q = deque([root] if root else [])
        while q:
            prev = None
            for _ in range(len(q)):
                n = q.popleft()
                if prev:
                    prev.next = n
                prev = n
                if n.left: q.append(n.left)
                if n.right: q.append(n.right)
        return root
''')],
"lc114": [S("Standard", "Preorder list, then relink", "O(n)", "O(n)",
 "Collect nodes in preorder, then point each node's right at the next one. Morris-style rewiring needs O(1) memory.",
 '''
class Solution:
    def flatten(self, root):
        nodes = []
        def pre(n):
            if n:
                nodes.append(n); pre(n.left); pre(n.right)
        pre(root)
        for a, b in zip(nodes, nodes[1:] + [None]):
            a.left, a.right = None, b
''')],
"lc112": [S("Standard", "List every root-to-leaf sum", "O(n)", "O(n)",
 "Collect all root-to-leaf sums, then check for the target. The optimal version stops at the first match.",
 '''
class Solution:
    def hasPathSum(self, root, targetSum):
        sums = []
        def go(n, s):
            if not n:
                return
            s += n.val
            if not n.left and not n.right:
                sums.append(s)
            go(n.left, s); go(n.right, s)
        go(root, 0)
        return targetSum in sums
''')],
"lc129": [S("Standard", "Collect path strings", "O(n · h)", "O(n · h)",
 "Build the digit string of every root-to-leaf path and add them as integers.",
 '''
class Solution:
    def sumNumbers(self, root):
        paths = []
        def go(n, s):
            if not n:
                return
            s += str(n.val)
            if not n.left and not n.right:
                paths.append(s)
            go(n.left, s); go(n.right, s)
        go(root, "")
        return sum(int(p) for p in paths)
''')],
"lc124": [S("Standard", "Best downward path from every node, recomputed", "O(n²)", "O(h)",
 "For each node, compute the best downward path of each child from scratch and combine them. Correct but repeats work; the optimal version returns the gain bottom-up once.",
 '''
class Solution:
    def maxPathSum(self, root):
        def down(n):                       # best path starting at n going down
            if not n:
                return 0
            return n.val + max(0, down(n.left), down(n.right))
        best = float("-inf")
        stack = [root]
        while stack:
            n = stack.pop()
            best = max(best, n.val + max(0, down(n.left)) + max(0, down(n.right)))
            stack += [c for c in (n.left, n.right) if c]
        return best
'''),
 S("Optimal", "One post-order pass: return gain, record the bend", "O(n)", "O(h)",
 "gain(node) = node.val + max(0, gain(left), gain(right)) is what the node offers its parent; node.val + max(0, gain(left)) + max(0, gain(right)) is the best path bending at the node. Record the maximum of the second, return the first.",
 '''
class Solution:
    def maxPathSum(self, root):
        best = root.val
        def gain(node):
            nonlocal best
            if node is None:
                return 0
            left = max(gain(node.left), 0)       # drop a branch that lowers the sum
            right = max(gain(node.right), 0)
            best = max(best, node.val + left + right)   # path bending here
            return node.val + max(left, right)          # only one side continues up
        gain(root)
        return best
''')],
"lc173": [S("Standard", "Flatten the tree up front", "O(n) constructor, O(1) next", "O(n)",
 "Store the whole in-order traversal in a list. The optimal iterator keeps only a stack of the left spine: O(h) memory.",
 '''
class BSTIterator:
    def __init__(self, root):
        self.vals = []
        def ino(n):
            if n:
                ino(n.left); self.vals.append(n.val); ino(n.right)
        ino(root)
        self.i = 0
    def next(self):
        self.i += 1
        return self.vals[self.i - 1]
    def hasNext(self):
        return self.i < len(self.vals)
''')],
"lc222": [S("Standard", "Count every node", "O(n)", "O(h)",
 "Visit every node. Comparing left and right heights uses completeness to skip whole subtrees: O(log² n).",
 '''
class Solution:
    def countNodes(self, root):
        return 0 if not root else 1 + self.countNodes(root.left) + self.countNodes(root.right)
''')],
"lc236": [S("Standard", "Parent pointers + ancestor set", "O(n)", "O(n)",
 "Record every node's parent, collect p's ancestors, then walk up from q until you meet one.",
 '''
class Solution:
    def lowestCommonAncestor(self, root, p, q):
        parent, stack = {root: None}, [root]
        while p not in parent or q not in parent:
            n = stack.pop()
            for c in (n.left, n.right):
                if c:
                    parent[c] = n; stack.append(c)
        anc = set()
        while p:
            anc.add(p); p = parent[p]
        while q not in anc:
            q = parent[q]
        return q
''')],
"lc199": [S("Standard", "Depth-first, right child first", "O(n)", "O(h)",
 "Visit right before left; the first node seen at each depth is the visible one.",
 '''
class Solution:
    def rightSideView(self, root):
        out = []
        def go(n, d):
            if not n:
                return
            if d == len(out):
                out.append(n.val)
            go(n.right, d + 1); go(n.left, d + 1)
        go(root, 0)
        return out
''')],
"lc637": [S("Standard", "Depth-first sums and counts per level", "O(n)", "O(h)",
 "Accumulate the sum and count for each depth during a DFS, then divide.",
 '''
class Solution:
    def averageOfLevels(self, root):
        s, c = [], []
        def go(n, d):
            if not n:
                return
            if d == len(s):
                s.append(0); c.append(0)
            s[d] += n.val; c[d] += 1
            go(n.left, d + 1); go(n.right, d + 1)
        go(root, 0)
        return [a / b for a, b in zip(s, c)]
''')],
"lc102": [S("Standard", "Depth-first with the depth as index", "O(n)", "O(h)",
 "Append each node to the list for its depth.",
 '''
class Solution:
    def levelOrder(self, root):
        out = []
        def go(n, d):
            if not n:
                return
            if d == len(out):
                out.append([])
            out[d].append(n.val)
            go(n.left, d + 1); go(n.right, d + 1)
        go(root, 0)
        return out
''')],
"lc103": [S("Standard", "Level order, then reverse odd levels", "O(n)", "O(width)",
 "Do a normal level-order traversal and reverse every second level.",
 '''
class Solution:
    def zigzagLevelOrder(self, root):
        out, q = [], deque([root] if root else [])
        while q:
            level = []
            for _ in range(len(q)):
                n = q.popleft(); level.append(n.val)
                if n.left: q.append(n.left)
                if n.right: q.append(n.right)
            out.append(level[::-1] if len(out) % 2 else level)
        return out
''')],
"lc530": [S("Standard", "Collect values, sort, compare neighbours", "O(n log n)", "O(n)",
 "Any traversal plus a sort; the in-order traversal of a BST is already sorted, which saves the sort.",
 '''
class Solution:
    def getMinimumDifference(self, root):
        vals, stack = [], [root]
        while stack:
            n = stack.pop()
            if n:
                vals.append(n.val); stack += [n.left, n.right]
        vals.sort()
        return min(b - a for a, b in zip(vals, vals[1:]))
''')],
"lc230": [S("Standard", "Full in-order list", "O(n)", "O(n)",
 "List every value in order and take the k-th. The optimal version stops after k steps.",
 '''
class Solution:
    def kthSmallest(self, root, k):
        vals = []
        def ino(n):
            if n:
                ino(n.left); vals.append(n.val); ino(n.right)
        ino(root)
        return vals[k - 1]
''')],
"lc98": [S("Standard", "In-order list must be strictly increasing", "O(n)", "O(n)",
 "A BST's in-order traversal is sorted with no repeats. Passing (low, high) bounds avoids the list.",
 '''
class Solution:
    def isValidBST(self, root):
        vals = []
        def ino(n):
            if n:
                ino(n.left); vals.append(n.val); ino(n.right)
        ino(root)
        return all(a < b for a, b in zip(vals, vals[1:]))
''')],
"lc200": [S("Standard", "Union-Find over land cells", "O(R · C · α)", "O(R · C)",
 "Union each land cell with its land neighbours; the number of distinct roots is the number of islands.",
 '''
class Solution:
    def numIslands(self, grid):
        R, C = len(grid), len(grid[0])
        parent = {}
        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]; x = parent[x]
            return x
        for r in range(R):
            for c in range(C):
                if grid[r][c] == "1":
                    parent[(r, c)] = (r, c)
        for r, c in list(parent):
            for nr, nc in ((r + 1, c), (r, c + 1)):
                if (nr, nc) in parent:
                    parent[find((r, c))] = find((nr, nc))
        return len({find(x) for x in parent})
''')],
"lc130": [S("Standard", "Flood fill from every O, check if it touches the border", "O((m·n)²) worst", "O(m·n)",
 "For each unvisited O region, collect it; capture it only if none of its cells is on the border. Starting the fill from border Os is O(m·n).",
 '''
class Solution:
    def solve(self, board):
        m, n = len(board), len(board[0])
        seen = set()
        for i in range(m):
            for j in range(n):
                if board[i][j] == "O" and (i, j) not in seen:
                    region, stack, border = [], [(i, j)], False
                    seen.add((i, j))
                    while stack:
                        r, c = stack.pop(); region.append((r, c))
                        border |= r in (0, m - 1) or c in (0, n - 1)
                        for a, b in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
                            if 0 <= a < m and 0 <= b < n and board[a][b] == "O" and (a, b) not in seen:
                                seen.add((a, b)); stack.append((a, b))
                    if not border:
                        for r, c in region:
                            board[r][c] = "X"
''')],
"lc133": [S("Standard", "Breadth-first copy with a map", "O(V + E)", "O(V)",
 "Copy nodes as they are discovered by BFS; the map from old to new nodes also marks them as visited.",
 '''
class Solution:
    def cloneGraph(self, node):
        if not node:
            return None
        copy = {node: Node(node.val)}
        q = deque([node])
        while q:
            n = q.popleft()
            for nb in n.neighbors:
                if nb not in copy:
                    copy[nb] = Node(nb.val); q.append(nb)
                copy[n].neighbors.append(copy[nb])
        return copy[node]
''')],
"lc399": [S("Standard", "Floyd–Warshall over all variables", "O(V³ + Q)", "O(V²)",
 "Fill a ratio table from the equations, then close it with Floyd–Warshall so every query is a lookup.",
 '''
class Solution:
    def calcEquation(self, equations, values, queries):
        r = defaultdict(dict)
        for (a, b), v in zip(equations, values):
            r[a][a] = r[b][b] = 1.0
            r[a][b] = v; r[b][a] = 1 / v
        for k in r:
            for i in r:
                if k in r[i]:
                    for j in r[k]:
                        r[i][j] = r[i][k] * r[k][j]
        return [r[a].get(b, -1.0) for a, b in queries]
''')],
"lc207": [S("Standard", "DFS with three colours", "O(V + E)", "O(V + E)",
 "A cycle exists if DFS meets a node that is still on the current path (grey).",
 '''
class Solution:
    def canFinish(self, numCourses, prerequisites):
        g = defaultdict(list)
        for a, b in prerequisites:
            g[b].append(a)
        color = [0] * numCourses           # 0 new, 1 on path, 2 done
        def dfs(u):
            color[u] = 1
            for v in g[u]:
                if color[v] == 1 or (color[v] == 0 and not dfs(v)):
                    return False
            color[u] = 2
            return True
        return all(color[u] or dfs(u) for u in range(numCourses))
''')],
"lc210": [S("Standard", "DFS post-order", "O(V + E)", "O(V + E)",
 "Finish a course after all courses that depend on it; the reversed finishing order is a valid order.",
 '''
class Solution:
    def findOrder(self, numCourses, prerequisites):
        g = defaultdict(list)
        for a, b in prerequisites:
            g[b].append(a)
        color, order = [0] * numCourses, []
        def dfs(u):
            color[u] = 1
            for v in g[u]:
                if color[v] == 1 or (color[v] == 0 and not dfs(v)):
                    return False
            color[u] = 2; order.append(u)
            return True
        if not all(color[u] or dfs(u) for u in range(numCourses)):
            return []
        return order[::-1]
''')],
"lc909": [S("Standard", "BFS on squares (same as optimal)", "O(n²)", "O(n²)",
 "Number the squares in the boustrophedon order, then BFS with up to six moves per square; ladders and snakes redirect the landing square.",
 '''
class Solution:
    def snakesAndLadders(self, board):
        n = len(board)
        def cell(s):
            r, c = divmod(s - 1, n)
            return board[n - 1 - r][c if r % 2 == 0 else n - 1 - c]
        dist = {1: 0}
        q = deque([1])
        while q:
            s = q.popleft()
            if s == n * n:
                return dist[s]
            for t in range(s + 1, min(s + 6, n * n) + 1):
                d = cell(t)
                t = d if d != -1 else t
                if t not in dist:
                    dist[t] = dist[s] + 1; q.append(t)
        return -1
''')],
"lc433": [S("Standard", "DFS trying every path", "Exponential worst", "O(B)",
 "Recursively try every one-letter mutation in the bank and keep the shortest path. BFS finds the shortest path directly.",
 '''
class Solution:
    def minMutation(self, startGene, endGene, bank):
        bank = set(bank)
        best = float("inf")
        def dfs(g, steps, seen):
            nonlocal best
            if g == endGene:
                best = min(best, steps); return
            for b in bank:
                if b not in seen and sum(x != y for x, y in zip(g, b)) == 1:
                    dfs(b, steps + 1, seen | {b})
        dfs(startGene, 0, {startGene})
        return -1 if best == float("inf") else best
''')],
"lc127": [S("Standard", "BFS comparing against every word", "O(N² · L)", "O(N)",
 "BFS over words; neighbours are found by comparing with every unused word. Generating the 26·L patterns per word (optimal) is faster for large lists.",
 '''
class Solution:
    def ladderLength(self, beginWord, endWord, wordList):
        left = set(wordList)
        if endWord not in left:
            return 0
        q = deque([(beginWord, 1)])
        while q:
            w, d = q.popleft()
            if w == endWord:
                return d
            nxt = [x for x in left if sum(a != b for a, b in zip(w, x)) == 1]
            for x in nxt:
                left.discard(x); q.append((x, d + 1))
        return 0
''')],
"lc208": [S("Standard", "Store words in a set and a list", "O(n · L) startsWith", "O(total)",
 "Search is O(1) on average with a set, but startsWith checks every word. A trie makes every operation O(L).",
 '''
class Trie:
    def __init__(self):
        self.words = set()
    def insert(self, word):
        self.words.add(word)
    def search(self, word):
        return word in self.words
    def startsWith(self, prefix):
        return any(w.startswith(prefix) for w in self.words)
''')],
"lc211": [S("Standard", "Words grouped by length, regex-like match", "O(n · L) per search", "O(total)",
 "Keep words by length; a search compares the pattern with each word of that length, treating '.' as any letter.",
 '''
class WordDictionary:
    def __init__(self):
        self.by_len = defaultdict(list)
    def addWord(self, word):
        self.by_len[len(word)].append(word)
    def search(self, word):
        return any(all(p == "." or p == c for p, c in zip(word, w)) for w in self.by_len[len(word)])
''')],
"lc212": [S("Standard", "Word Search for each word separately", "O(W · m · n · 3^L)", "O(L)",
 "Run the single-word grid DFS once per word. A trie lets one DFS search all words at once and prune dead prefixes.",
 '''
class Solution:
    def findWords(self, board, words):
        m, n = len(board), len(board[0])
        def exist(word):
            def dfs(r, c, i):
                if i == len(word):
                    return True
                if not (0 <= r < m and 0 <= c < n) or board[r][c] != word[i]:
                    return False
                ch, board[r][c] = board[r][c], "#"
                ok = any(dfs(r + a, c + b, i + 1) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                board[r][c] = ch
                return ok
            return any(dfs(r, c, 0) for r in range(m) for c in range(n))
        return [w for w in set(words) if exist(w)]
''')],
"lc17": [
 S("Your idea", "Map digits to letters and combine them by position", "O(n · 4ⁿ)", "O(n) + output",
 "Your plan: map each digit to its letters and combine the groups in order, one letter per digit. That is the Cartesian product, built level by level here.",
 '''
class Solution:
    def letterCombinations(self, digits):
        if not digits:
            return []
        phone = {"2": "abc", "3": "def", "4": "ghi", "5": "jkl", "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"}
        combos = [""]
        for d in digits:                       # extend every partial string by each letter of d
            combos = [p + ch for p in combos for ch in phone[d]]
        return combos
'''),
 S("Standard", "itertools.product", "O(n · 4ⁿ)", "output",
 "The standard library computes the same Cartesian product directly.",
 '''
class Solution:
    def letterCombinations(self, digits):
        if not digits:
            return []
        phone = {"2": "abc", "3": "def", "4": "ghi", "5": "jkl", "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"}
        return ["".join(p) for p in itertools.product(*(phone[d] for d in digits))]
''')],
"lc77": [S("Standard", "itertools.combinations", "O(k · C(n, k))", "output",
 "The library generates every k-subset in order. Backtracking (optimal) builds them the same way by hand.",
 '''
class Solution:
    def combine(self, n, k):
        return [list(c) for c in itertools.combinations(range(1, n + 1), k)]
''')],
"lc46": [S("Standard", "Insert the next number at every position", "O(n · n!)", "output",
 "Build permutations of the first i numbers, then insert the next number into every gap.",
 '''
class Solution:
    def permute(self, nums):
        perms = [[]]
        for x in nums:
            perms = [p[:i] + [x] + p[i:] for p in perms for i in range(len(p) + 1)]
        return perms
''')],
"lc39": [S("Standard", "DP over sums", "O(target · n · answers)", "O(answers)",
 "dp[s] lists the combinations for sum s, built from smaller sums using candidates in order (so each combination appears once).",
 '''
class Solution:
    def combinationSum(self, candidates, target):
        dp = [[] for _ in range(target + 1)]
        dp[0] = [[]]
        for c in candidates:                     # candidates in the outer loop: no reordered duplicates
            for s in range(c, target + 1):
                dp[s] += [comb + [c] for comb in dp[s - c]]
        return dp[target]
'''),
 S("Optimal", "Backtracking with a start index and early stop", "O(N^(T/m)) worst", "O(T/m)",
 "Sort, then choose numbers in non-decreasing order (recurse on i, not i + 1, to allow reuse) and break as soon as a number overshoots the remaining target.",
 '''
class Solution:
    def combinationSum(self, candidates, target):
        candidates.sort()
        out, path = [], []
        def backtrack(start, remain):
            if remain == 0:
                out.append(path[:]); return
            for i in range(start, len(candidates)):
                c = candidates[i]
                if c > remain:                   # every later number overshoots too
                    break
                path.append(c)
                backtrack(i, remain - c)         # i: c may be used again
                path.pop()
        backtrack(0, target)
        return out
''')],
"lc52": [S("Standard", "Backtracking with sets", "O(n!)", "O(n)",
 "One queen per row; sets of used columns and diagonals (row − col, row + col) make each check O(1). The bitmask version (optimal) is the same search with integers.",
 '''
class Solution:
    def totalNQueens(self, n):
        cols, d1, d2 = set(), set(), set()
        def place(r):
            if r == n:
                return 1
            count = 0
            for c in range(n):
                if c in cols or r - c in d1 or r + c in d2:
                    continue
                cols.add(c); d1.add(r - c); d2.add(r + c)
                count += place(r + 1)
                cols.remove(c); d1.remove(r - c); d2.remove(r + c)
            return count
        return place(0)
'''),
 S("Optimal", "Backtracking with bitmasks", "O(n!)", "O(n)",
 "Free columns in a row are full & ~(cols | d1 | d2); take them one at a time with x & -x and shift the diagonal masks for the next row.",
 '''
class Solution:
    def totalNQueens(self, n):
        full = (1 << n) - 1
        def place(cols, d1, d2):
            if cols == full:
                return 1
            count = 0
            free = full & ~(cols | d1 | d2)
            while free:
                bit = free & -free                 # lowest safe column
                free ^= bit
                count += place(cols | bit, ((d1 | bit) << 1) & full, (d2 | bit) >> 1)
            return count
        return place(0, 0, 0)
''')],
"lc22": [S("Standard", "Generate all strings, keep the valid ones", "O(2^(2n) · n)", "O(2^(2n))",
 "Try every string of 2n brackets and keep the balanced ones. Backtracking only builds valid prefixes.",
 '''
class Solution:
    def generateParenthesis(self, n):
        def valid(s):
            b = 0
            for c in s:
                b += 1 if c == "(" else -1
                if b < 0:
                    return False
            return b == 0
        return ["".join(p) for p in itertools.product("()", repeat=2 * n) if valid(p)]
''')],
"lc79": [S("Standard", "DFS with a visited set", "O(m · n · 3^L)", "O(L)",
 "Search from every cell; a set of visited positions prevents reuse on the current path.",
 '''
class Solution:
    def exist(self, board, word):
        m, n = len(board), len(board[0])
        def dfs(r, c, i, seen):
            if i == len(word):
                return True
            if not (0 <= r < m and 0 <= c < n) or (r, c) in seen or board[r][c] != word[i]:
                return False
            seen.add((r, c))
            ok = any(dfs(r + a, c + b, i + 1, seen) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            seen.discard((r, c))
            return ok
        return any(dfs(r, c, 0, set()) for r in range(m) for c in range(n))
'''),
 S("Optimal", "In-place marking + pruning", "O(m · n · 3^L)", "O(L)",
 "Mark cells in the board itself instead of a set, reject words whose letters the board lacks, and start from the rarer end of the word.",
 '''
class Solution:
    def exist(self, board, word):
        m, n = len(board), len(board[0])
        have = Counter(ch for row in board for ch in row)
        if any(have[c] < k for c, k in Counter(word).items()):
            return False                        # not enough letters on the board
        if have[word[0]] > have[word[-1]]:
            word = word[::-1]                   # start from the rarer end
        def dfs(r, c, i):
            if i == len(word):
                return True
            if r < 0 or r >= m or c < 0 or c >= n or board[r][c] != word[i]:
                return False
            saved, board[r][c] = board[r][c], "#"   # mark as used
            found = dfs(r + 1, c, i + 1) or dfs(r - 1, c, i + 1) or dfs(r, c + 1, i + 1) or dfs(r, c - 1, i + 1)
            board[r][c] = saved                     # undo
            return found
        return any(dfs(r, c, 0) for r in range(m) for c in range(n))
''')],
}
