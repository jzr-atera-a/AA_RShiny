from _h import P, E, DE, F, D

GRAPH_NODE = '''class Node:
    def __init__(self, val=0, neighbors=None):
        self.val = val
        self.neighbors = neighbors if neighbors is not None else []
'''

BOARD_WS = [["o", "a", "a", "n"], ["e", "t", "a", "e"], ["i", "h", "k", "r"], ["i", "f", "l", "v"]]

PROBLEMS = [

# ── Graph General ────────────────────────────────────────────────────────────
P("Number of Islands", reuse="lc200",
  principles=["Every '1' cell is land; an island is a group of land cells connected up/down/left/right.",
              "Scan the grid; each time you meet unvisited land, count an island and flood-fill it (DFS/BFS).",
              "The flood fill marks the whole island as visited (e.g. overwrite with '0').",
              "Each cell is visited once: O(rows·cols)."],
  diagram=D("grid", grid=[["1", "1", "0", "0"], ["1", "1", "0", "0"], ["0", "0", "1", "0"], ["0", "0", "0", "1"]], frames=[
      F("Island 1: flood-fill the top-left block.", ok=[[0, 0], [0, 1], [1, 0], [1, 1]]),
      F("Island 2 at (2, 2), island 3 at (3, 3).", ok=[[0, 0], [0, 1], [1, 0], [1, 1]], hl=[[2, 2], [3, 3]])])),

P("Surrounded Regions", num=130, method="solve", sig="board:str[][]", returns="void", inplace=0,
  statement="""The board contains `"X"` and `"O"`. Capture every region of `"O"` that is **completely surrounded** by `"X"` (not connected to the border) by flipping it to `"X"`, in place.""",
  constraints=["1 ≤ m, n ≤ 200"],
  examples=[E([["X", "X", "X", "X"], ["X", "O", "O", "X"], ["X", "X", "O", "X"], ["X", "O", "X", "X"]],
              out=[["X", "X", "X", "X"], ["X", "X", "X", "X"], ["X", "X", "X", "X"], ["X", "O", "X", "X"]]),
            E([["X"]], out=[["X"]])],
  hidden=[[[["O"]]], [[["O", "O"], ["O", "O"]]], [[["X", "O", "X"], ["O", "X", "O"], ["X", "O", "X"]]],
          [[["X", "X", "X"], ["X", "O", "X"], ["X", "X", "X"]]]],
  reference='''class Solution:
    def solve(self, board):
        m, n = len(board), len(board[0])
        stack = [(r, c) for r in range(m) for c in range(n) if (r in (0, m - 1) or c in (0, n - 1)) and board[r][c] == "O"]
        while stack:
            r, c = stack.pop()
            if 0 <= r < m and 0 <= c < n and board[r][c] == "O":
                board[r][c] = "S"
                stack += [(r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)]
        for r in range(m):
            for c in range(n):
                board[r][c] = "O" if board[r][c] == "S" else "X"
''',
  pattern="Flood fill from the border", complexity="O(m·n) time",
  principles=["An 'O' region survives exactly when it touches the border.",
              "Flood-fill from every border 'O' and mark those cells safe (e.g. 'S').",
              "Then every remaining 'O' is surrounded → 'X'; every 'S' goes back to 'O'.",
              "Use an explicit stack (200×200 grids are too deep for recursion)."],
  diagram=D("grid", grid=[["X", "X", "X", "X"], ["X", "O", "O", "X"], ["X", "X", "O", "X"], ["X", "O", "X", "X"]], frames=[
      F("The 'O' at (3, 1) touches the border → safe.", ok=[[3, 1]]),
      F("The inner region is surrounded → flipped to X.", bad=[[1, 1], [1, 2], [2, 2]], set=[[1, 1, "X"], [1, 2, "X"], [2, 2, "X"]])]),
  gen='''def gen(rng):
    return [[[rng.choice("XO") for _ in range(200)] for _ in range(200)]]
'''),

P("Clone Graph", num=133, method="cloneGraph", sig="node:GraphNode", returns="GraphNode", preamble=GRAPH_NODE,
  statement="""Return a **deep copy** of a connected undirected graph, given a reference to node 1. Each node has `val` and a list `neighbors`.

Tests describe the graph as an adjacency list: node `i+1`'s neighbours are `adjList[i]`. The judge rejects copies that reuse original nodes.""",
  constraints=["0 ≤ nodes ≤ 100", "values 1..n are unique"],
  examples=[E([[2, 4], [1, 3], [2, 4], [1, 3]], out=[[2, 4], [1, 3], [2, 4], [1, 3]]), E([[]], out=[[]]), E([], out=[])],
  hidden=[[[[2], [1]]], [[[2, 3], [1, 3], [1, 2]]], [[[2], [1, 3], [2, 4], [3, 5], [4]]]],
  reference='''class Solution:
    def cloneGraph(self, node):
        if not node:
            return None
        copy = {node: Node(node.val)}
        stack = [node]
        while stack:
            cur = stack.pop()
            for nb in cur.neighbors:
                if nb not in copy:
                    copy[nb] = Node(nb.val)
                    stack.append(nb)
                copy[cur].neighbors.append(copy[nb])
        return copy[node]
''',
  pattern="DFS/BFS with old → new map", complexity="O(V + E)",
  principles=["Keep a dict original → copy; it doubles as the visited set.",
              "Create a node's copy the first time you see it, then push the original to visit later.",
              "For every edge cur–nb, append copy[nb] to copy[cur].neighbors.",
              "Return the copy of the start node."],
  diagram=D("graph", nodes=[1, 2, 3, 4], edges=[[1, 2], [2, 3], [3, 4], [4, 1]], frames=[
      F("Copy 1; visit its neighbours 2 and 4.", hl=[1], ok=[2, 4]),
      F("From 2 and 4 copy 3; every edge is wired between copies.", ok=[1, 2, 3, 4])])),

P("Evaluate Division", num=399, method="calcEquation", sig="equations:str[][], values:float[], queries:str[][]", returns="float[]", compare="float",
  statement="""`equations[i] = [A, B]` with `values[i] = k` means A / B = k. Answer each query C / D, or `-1.0` if it cannot be determined (including unknown variables).""",
  constraints=["1 ≤ equations.length ≤ 20", "1 ≤ queries.length ≤ 20", "no contradictions"],
  examples=[E([["a", "b"], ["b", "c"]], [2.0, 3.0], [["a", "c"], ["b", "a"], ["a", "e"], ["a", "a"], ["x", "x"]],
              out=[6.0, 0.5, -1.0, 1.0, -1.0]),
            E([["a", "b"], ["b", "c"], ["bc", "cd"]], [1.5, 2.5, 5.0], [["a", "c"], ["c", "b"], ["bc", "cd"], ["cd", "bc"]],
              out=[3.75, 0.4, 5.0, 0.2])],
  hidden=[[[["a", "b"]], [0.5], [["a", "b"], ["b", "a"], ["a", "c"], ["x", "y"]]],
          [[["x1", "x2"], ["x2", "x3"], ["x3", "x4"]], [3.0, 4.0, 5.0], [["x1", "x4"], ["x4", "x1"], ["x2", "x2"]]]],
  reference='''from collections import defaultdict
class Solution:
    def calcEquation(self, equations, values, queries):
        g = defaultdict(dict)
        for (a, b), k in zip(equations, values):
            g[a][b] = k
            g[b][a] = 1 / k
        def find(src, dst):
            if src not in g or dst not in g:
                return -1.0
            stack, seen = [(src, 1.0)], {src}
            while stack:
                node, acc = stack.pop()
                if node == dst:
                    return acc
                for nb, w in g[node].items():
                    if nb not in seen:
                        seen.add(nb)
                        stack.append((nb, acc * w))
            return -1.0
        return [find(c, d) for c, d in queries]
''',
  pattern="Weighted graph + DFS multiplying weights", complexity="O(Q·(V + E))",
  principles=["Each equation A / B = k is an edge A → B with weight k and B → A with weight 1/k.",
              "A query C / D is the product of the weights along any path from C to D.",
              "DFS/BFS from C multiplying as you go; reaching D gives the answer.",
              "Unknown variable or no path → −1.0 (even x / x when x is unknown)."],
  diagram=D("graph", nodes=["a", "b", "c"], edges=[["a", "b", "2"], ["b", "c", "3"]], directed=True, frames=[
      F("a / b = 2, b / c = 3.", hl=["a", "b", "c"]),
      F("a / c = 2 × 3 = 6 along a → b → c.", ok=["a", "b", "c"], edges_hl=[["a", "b"], ["b", "c"]])])),

P("Course Schedule", reuse="lc207",
  principles=["Courses are nodes; [a, b] is an edge b → a ('b before a').",
              "All courses can be finished exactly when the graph has no cycle.",
              "Kahn's algorithm: repeatedly take a course with no remaining prerequisites (in-degree 0).",
              "If every course gets taken, return True."],
  diagram=D("graph", nodes=[0, 1, 2, 3], edges=[[0, 1], [0, 2], [1, 3], [2, 3]], directed=True, frames=[
      F("In-degree 0: course 0.", ok=[0]),
      F("Taking 0 frees 1 and 2; then 3.", ok=[0, 1, 2, 3])])),

P("Course Schedule II", num=210, method="findOrder", sig="numCourses:int, prerequisites:int[][]", returns="int[]", compare="custom",
  statement="""`prerequisites[i] = [a, b]` means course `b` must be taken before `a`. Return **any** valid order to take all courses, or `[]` if it is impossible.""",
  constraints=["1 ≤ numCourses ≤ 2000"],
  examples=[E(2, [[1, 0]], out=[0, 1]), E(4, [[1, 0], [2, 0], [3, 1], [3, 2]], out=[0, 1, 2, 3]), E(1, [], out=[0])],
  hidden=[[2, [[1, 0], [0, 1]]], [3, []], [3, [[0, 1], [1, 2]]], [4, [[1, 0], [2, 1], [3, 2], [1, 3]]]],
  reference='''from collections import deque
class Solution:
    def findOrder(self, numCourses, prerequisites):
        adj = [[] for _ in range(numCourses)]
        indeg = [0] * numCourses
        for a, b in prerequisites:
            adj[b].append(a)
            indeg[a] += 1
        q = deque(i for i in range(numCourses) if indeg[i] == 0)
        order = []
        while q:
            u = q.popleft()
            order.append(u)
            for v in adj[u]:
                indeg[v] -= 1
                if indeg[v] == 0:
                    q.append(v)
        return order if len(order) == numCourses else []

def check(args, got, expected):
    n, pre = args
    if expected == []:
        return got == []
    if not isinstance(got, list) or sorted(got) != list(range(n)):
        return False
    pos = {c: i for i, c in enumerate(got)}
    return all(pos[b] < pos[a] for a, b in pre)
''',
  pattern="Topological sort (Kahn)", complexity="O(V + E)",
  principles=["Build edges b → a and count in-degrees.",
              "Queue every course with in-degree 0; pop one, add it to the order, and lower its neighbours' in-degrees.",
              "A neighbour whose in-degree reaches 0 joins the queue.",
              "If the order has fewer than numCourses courses there is a cycle → []."],
  diagram=D("graph", nodes=[0, 1, 2, 3], edges=[[0, 1], [0, 2], [1, 3], [2, 3]], directed=True, frames=[
      F("Queue [0].", ok=[0], label={"1": "in 1", "2": "in 1", "3": "in 2"}),
      F("Pop 0 → 1 and 2 reach in-degree 0.", ok=[0, 1, 2], label={"3": "in 2"}),
      F("Pop 1, 2 → 3 is free. Order 0 1 2 3.", ok=[0, 1, 2, 3])]),
  gen='''def gen(rng):
    n = 2000
    perm = list(range(n))
    rng.shuffle(perm)
    pre = []
    for _ in range(5000):
        i, j = sorted(rng.sample(range(n), 2))
        pre.append([perm[j], perm[i]])
    return [n, pre]
'''),

# ── Graph BFS ────────────────────────────────────────────────────────────────
P("Snakes and Ladders", num=909, method="snakesAndLadders", sig="board:int[][]", returns="int",
  statement="""An n×n board is numbered 1..n² in a **boustrophedon** order starting at the bottom-left (left→right on the bottom row, then right→left, …). From square `cur` you roll a die and go to `next` in `[cur+1, min(cur+6, n²)]`; if `board` at `next` is not −1 you must take that snake or ladder to its value (only once per move). Return the minimum number of moves to reach n², or −1.""",
  constraints=["2 ≤ n ≤ 20"],
  examples=[E([[-1, -1, -1, -1, -1, -1], [-1, -1, -1, -1, -1, -1], [-1, -1, -1, -1, -1, -1], [-1, 35, -1, -1, 13, -1],
               [-1, -1, -1, -1, -1, -1], [-1, 15, -1, -1, -1, -1]], out=4),
            E([[-1, -1], [-1, 3]], out=1)],
  hidden=[[[[-1, -1], [-1, -1]]], [[[-1, 4, -1], [6, 2, 6], [-1, 3, -1]]], [[[1, 1, -1], [1, 1, 1], [-1, 1, 1]]],
          [[[-1, -1, -1], [-1, 9, 8], [-1, 8, 9]]]],
  reference='''from collections import deque
class Solution:
    def snakesAndLadders(self, board):
        n = len(board)
        def cell(k):
            r, c = divmod(k - 1, n)
            row = n - 1 - r
            col = c if r % 2 == 0 else n - 1 - c
            return board[row][col]
        target = n * n
        dist = {1: 0}
        q = deque([1])
        while q:
            cur = q.popleft()
            if cur == target:
                return dist[cur]
            for nxt in range(cur + 1, min(cur + 6, target) + 1):
                dest = cell(nxt)
                if dest != -1:
                    nxt = dest
                if nxt not in dist:
                    dist[nxt] = dist[cur] + 1
                    q.append(nxt)
        return -1
''',
  pattern="BFS over square numbers", complexity="O(n²) time",
  principles=["Each square number is a BFS node; each die roll (1–6) is an edge of cost 1.",
              "Convert square k to (row, col): r, c = divmod(k−1, n); the row counts from the bottom and odd rows run right to left.",
              "If the landing square has a snake/ladder, the node you reach is its destination.",
              "BFS gives the minimum number of moves; −1 if n² is never reached."],
  diagram=D("grid", grid=[[36, 35, 34, 33, 32, 31], [25, 26, 27, 28, 29, 30], [24, 23, 22, 21, 20, 19],
                          [13, 14, 15, 16, 17, 18], [12, 11, 10, 9, 8, 7], [1, 2, 3, 4, 5, 6]], frames=[
      F("Square numbers in boustrophedon order (36 at the top-left).", hl=[[5, 0]]),
      F("Move 1: 1 → 2, ladder to 15.", path=[[5, 0], [5, 1], [3, 2]]),
      F("Move 2: 15 → 17, snake to 13. Move 3: 13 → 14, ladder to 35. Move 4: 35 → 36.", path=[[3, 2], [3, 4], [3, 0], [3, 1], [0, 1], [0, 0]])])),

P("Minimum Genetic Mutation", num=433, method="minMutation", sig="startGene:str, endGene:str, bank:str[]", returns="int",
  statement="""A gene is an 8-character string of `A C G T`. One mutation changes one character, and every intermediate gene must be in `bank`. Return the minimum number of mutations from `startGene` to `endGene`, or −1.""",
  constraints=["0 ≤ bank.length ≤ 10"],
  examples=[E("AACCGGTT", "AACCGGTA", ["AACCGGTA"], out=1), E("AACCGGTT", "AAACGGTA", ["AACCGGTA", "AACCGCTA", "AAACGGTA"], out=2)],
  hidden=[["AACCGGTT", "AACCGGTA", []], ["AAAAACCC", "AACCCCCC", ["AAAACCCC", "AAACCCCC", "AACCCCCC"]], ["AACCGGTT", "AACCGGTT", []]],
  reference='''from collections import deque
class Solution:
    def minMutation(self, startGene, endGene, bank):
        bank = set(bank)
        q, seen = deque([(startGene, 0)]), {startGene}
        while q:
            g, d = q.popleft()
            if g == endGene:
                return d
            for i in range(8):
                for ch in "ACGT":
                    m = g[:i] + ch + g[i + 1:]
                    if m in bank and m not in seen:
                        seen.add(m)
                        q.append((m, d + 1))
        return -1
''',
  pattern="BFS over strings", complexity="O(B · 8 · 4)",
  principles=["Each gene is a node; two genes are connected if they differ in one character and the new one is in the bank.",
              "BFS from the start; generate neighbours by changing each of the 8 positions to each of A, C, G, T.",
              "Mark genes visited when they are pushed.",
              "The BFS level at which the end gene appears is the answer."],
  diagram=D("graph", nodes=["AACCGGTT", "AACCGGTA", "AAACGGTA", "AACCGCTA"], edges=[["AACCGGTT", "AACCGGTA"], ["AACCGGTA", "AAACGGTA"], ["AACCGGTA", "AACCGCTA"]], frames=[
      F("Level 1: AACCGGTA.", ok=["AACCGGTT", "AACCGGTA"]),
      F("Level 2: AAACGGTA (target).", ok=["AACCGGTT", "AACCGGTA", "AAACGGTA"])])),

P("Word Ladder", num=127, method="ladderLength", sig="beginWord:str, endWord:str, wordList:str[]", returns="int",
  statement="""Transform `beginWord` into `endWord` changing one letter at a time; every intermediate word must be in `wordList`. Return the number of **words** in the shortest sequence (including both ends), or 0.""",
  constraints=["1 ≤ word length ≤ 10", "1 ≤ wordList.length ≤ 5000"],
  examples=[E("hit", "cog", ["hot", "dot", "dog", "lot", "log", "cog"], out=5), E("hit", "cog", ["hot", "dot", "dog", "lot", "log"], out=0)],
  hidden=[["a", "c", ["a", "b", "c"]], ["hot", "dog", ["hot", "dog"]], ["red", "tax", ["ted", "tex", "red", "tax", "tad", "den", "rex", "pee"]]],
  reference='''from collections import deque, defaultdict
class Solution:
    def ladderLength(self, beginWord, endWord, wordList):
        words = set(wordList)
        if endWord not in words:
            return 0
        L = len(beginWord)
        buckets = defaultdict(list)
        for w in words:
            for i in range(L):
                buckets[w[:i] + "*" + w[i + 1:]].append(w)
        q, seen = deque([(beginWord, 1)]), {beginWord}
        while q:
            w, d = q.popleft()
            if w == endWord:
                return d
            for i in range(L):
                key = w[:i] + "*" + w[i + 1:]
                for nb in buckets[key]:
                    if nb not in seen:
                        seen.add(nb)
                        q.append((nb, d + 1))
                buckets[key] = []
        return 0
''',
  pattern="BFS with wildcard buckets", complexity="O(N · L²)",
  principles=["Words are nodes; one-letter changes are edges; BFS finds the shortest ladder.",
              "Precompute buckets 'h*t' → [hot, hit, …] so neighbours are found without comparing all pairs.",
              "Clear a bucket after using it (its words are all queued) to avoid rework.",
              "Count words, not moves: start at 1."],
  diagram=D("graph", nodes=["hit", "hot", "dot", "lot", "dog", "log", "cog"],
            edges=[["hit", "hot"], ["hot", "dot"], ["hot", "lot"], ["dot", "dog"], ["lot", "log"], ["dog", "cog"], ["log", "cog"], ["dot", "lot"], ["dog", "log"]], frames=[
      F("Level 1: hit → hot.", ok=["hit", "hot"]),
      F("Level 3: dot, lot → dog, log.", ok=["hit", "hot", "dot", "lot"], hl=["dog", "log"]),
      F("Level 5: cog. Ladder length 5.", ok=["hit", "hot", "dot", "dog", "cog"])])),

# ── Trie ─────────────────────────────────────────────────────────────────────
P("Implement Trie (Prefix Tree)", num=208, kind="design", cls="Trie",
  statement="""Implement a trie with `insert(word)`, `search(word)` (is the whole word stored?) and `startsWith(prefix)` (does any stored word start with prefix?).""",
  constraints=["1 ≤ word.length ≤ 2000", "at most 3·10⁴ calls"],
  examples=[DE(["Trie", "insert", "search", "search", "startsWith", "insert", "search"], [[], ["apple"], ["apple"], ["app"], ["app"], ["app"], ["app"]],
               [None, None, True, False, True, None, True])],
  hidden=[{"ops": ["Trie", "search", "startsWith", "insert", "startsWith", "search"], "args": [[], ["a"], ["a"], ["ab"], ["a"], ["a"]]},
          {"ops": ["Trie", "insert", "insert", "search", "search", "startsWith"], "args": [[], ["car"], ["cart"], ["car"], ["ca"], ["cart"]]}],
  reference='''class Trie:
    def __init__(self):
        self.root = {}
    def insert(self, word):
        node = self.root
        for ch in word:
            node = node.setdefault(ch, {})
        node["$"] = True
    def _walk(self, s):
        node = self.root
        for ch in s:
            if ch not in node:
                return None
            node = node[ch]
        return node
    def search(self, word):
        node = self._walk(word)
        return node is not None and "$" in node
    def startsWith(self, prefix):
        return self._walk(prefix) is not None
''',
  pattern="Nested dictionaries", complexity="O(L) per operation",
  principles=["Each node is a dict char → child node; a special key marks the end of a word.",
              "insert walks the characters, creating children as needed, and marks the end.",
              "search walks; it fails on a missing child and needs the end mark at the end.",
              "startsWith only needs the walk to succeed."],
  diagram=D("ntree", root={"name": "root", "children": [{"name": "a", "children": [{"name": "p", "children": [{"name": "p ✓", "children": [{"name": "l", "children": [{"name": "e ✓"}]}]}]}]}]}, frames=[
      F("insert('apple'): a → p → p → l → e, end mark on e.", hl=["a", "p", "l", "e ✓"]),
      F("search('app') needs the end mark on the second p (set after insert('app')).", ok=["p ✓"])])),

P("Design Add and Search Words Data Structure", num=211, kind="design", cls="WordDictionary",
  statement="""Implement `addWord(word)` and `search(word)`, where `word` in `search` may contain `'.'`, which matches any single letter.""",
  constraints=["1 ≤ word.length ≤ 25", "at most 2 dots per search", "at most 10⁴ calls"],
  examples=[DE(["WordDictionary", "addWord", "addWord", "addWord", "search", "search", "search", "search"],
               [[], ["bad"], ["dad"], ["mad"], ["pad"], ["bad"], [".ad"], ["b.."]], [None, None, None, None, False, True, True, True])],
  hidden=[{"ops": ["WordDictionary", "search", "addWord", "search", "search", "search"], "args": [[], ["."], ["a"], ["."], [".."], ["a"]]},
          {"ops": ["WordDictionary", "addWord", "addWord", "search", "search", "search"], "args": [[], ["at"], ["and"], ["a."], [".nd"], ["a.d."]]}],
  reference='''class WordDictionary:
    def __init__(self):
        self.root = {}
    def addWord(self, word):
        node = self.root
        for ch in word:
            node = node.setdefault(ch, {})
        node["$"] = True
    def search(self, word):
        def dfs(node, i):
            if i == len(word):
                return "$" in node
            ch = word[i]
            if ch == ".":
                return any(dfs(child, i + 1) for k, child in node.items() if k != "$")
            return ch in node and dfs(node[ch], i + 1)
        return dfs(self.root, 0)
''',
  pattern="Trie + DFS on wildcards", complexity="O(L) per add; search O(26^dots · L)",
  principles=["Store words in a trie.",
              "search follows the letters; a '.' tries every child at that depth (DFS).",
              "Only a node with the end mark at the final position counts.",
              "Dots are limited, so the branching stays small."],
  diagram=D("ntree", root={"name": "root", "children": [{"name": "b", "children": [{"name": "a", "children": [{"name": "d ✓"}]}]},
                                                       {"name": "d", "children": [{"name": "a ", "children": [{"name": "d ✓ "}]}]},
                                                       {"name": "m", "children": [{"name": "a  ", "children": [{"name": "d ✓  "}]}]}]}, frames=[
      F("'.ad': the dot tries b, d and m.", hl=["b", "d", "m"]),
      F("b → a → d ✓ matches → true.", ok=["b", "a", "d ✓"])])),

P("Word Search II", num=212, method="findWords", sig="board:str[][], words:str[]", returns="str[]", compare="unordered",
  statement="""Return all words from `words` that can be formed in the board by sequentially adjacent cells (up/down/left/right), using each cell at most once per word.""",
  constraints=["1 ≤ m, n ≤ 12", "1 ≤ words.length ≤ 3·10⁴", "word length ≤ 10"],
  examples=[E(BOARD_WS, ["oath", "pea", "eat", "rain"], out=["eat", "oath"]), E([["a", "b"], ["c", "d"]], ["abcb"], out=[])],
  hidden=[[[["a"]], ["a", "b"]], [[["a", "a"]], ["aaa", "aa"]], [[["o", "a", "b", "n"], ["o", "t", "a", "e"], ["a", "h", "k", "r"], ["a", "f", "l", "v"]], ["oa", "oaa"]]],
  reference='''class Solution:
    def findWords(self, board, words):
        root = {}
        for w in words:
            node = root
            for ch in w:
                node = node.setdefault(ch, {})
            node["$"] = w
        m, n = len(board), len(board[0])
        found = []
        def dfs(r, c, parent):
            ch = board[r][c]
            node = parent[ch]
            if "$" in node:
                found.append(node.pop("$"))
            board[r][c] = "#"
            for nr, nc in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
                if 0 <= nr < m and 0 <= nc < n and board[nr][nc] in node:
                    dfs(nr, nc, node)
            board[r][c] = ch
            if not node:
                parent.pop(ch)
        for r in range(m):
            for c in range(n):
                if board[r][c] in root:
                    dfs(r, c, root)
        return found
''',
  pattern="Trie of the words + grid DFS", complexity="O(m·n·4·3^(L−1)) worst case, pruned by the trie",
  principles=["Put all words in a trie, storing the whole word at its end node.",
              "DFS from every cell, walking the trie in step with the path; stop when the next letter is not a child.",
              "Mark cells in use (e.g. '#') and restore them on the way back.",
              "Remove found words and empty trie branches so the search keeps shrinking."],
  diagram=D("grid", grid=BOARD_WS, frames=[
      F("'oath': o → a → t → h.", path=[[0, 0], [0, 1], [1, 1], [2, 1]]),
      F("'eat': e → a → t.", path=[[1, 3], [1, 2], [1, 1]])])),

# ── Backtracking ─────────────────────────────────────────────────────────────
P("Letter Combinations of a Phone Number", num=17, method="letterCombinations", sig="digits:str", returns="str[]", compare="unordered",
  statement="""Each digit 2–9 maps to letters as on a phone keypad (2: abc, 3: def, 4: ghi, 5: jkl, 6: mno, 7: pqrs, 8: tuv, 9: wxyz). Return all letter combinations the digits could represent, in any order.""",
  constraints=["0 ≤ digits.length ≤ 4"],
  examples=[E("23", out=["ad", "ae", "af", "bd", "be", "bf", "cd", "ce", "cf"]), E("", out=[]), E("2", out=["a", "b", "c"])],
  hidden=[["7"], ["79"], ["234"]],
  reference='''class Solution:
    def letterCombinations(self, digits):
        if not digits:
            return []
        keys = {"2": "abc", "3": "def", "4": "ghi", "5": "jkl", "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"}
        out = []
        def bt(i, path):
            if i == len(digits):
                out.append("".join(path))
                return
            for ch in keys[digits[i]]:
                path.append(ch)
                bt(i + 1, path)
                path.pop()
        bt(0, [])
        return out
''',
  pattern="Backtracking over positions", complexity="O(4ⁿ · n)",
  principles=["Position i chooses one letter of digits[i].",
              "Recurse to the next position; when all positions are chosen, record the string.",
              "Undo the choice (pop) before trying the next letter.",
              "Empty input → empty list, not ['']."],
  diagram=D("ntree", root={"name": "·", "children": [{"name": "a", "children": [{"name": "ad"}, {"name": "ae"}, {"name": "af"}]},
                                                    {"name": "b", "children": [{"name": "bd"}, {"name": "be"}, {"name": "bf"}]},
                                                    {"name": "c", "children": [{"name": "cd"}, {"name": "ce"}, {"name": "cf"}]}]}, frames=[
      F("Digit 2 chooses a, b or c.", hl=["a", "b", "c"]),
      F("Digit 3 extends each with d, e or f: 9 leaves.", ok=["ad", "ae", "af", "bd", "be", "bf", "cd", "ce", "cf"])])),

P("Combinations", num=77, method="combine", sig="n:int, k:int", returns="int[][]", compare="unordered_nested",
  statement="""Return all combinations of `k` numbers chosen from `1..n`, in any order.""",
  constraints=["1 ≤ n ≤ 20", "1 ≤ k ≤ n"],
  examples=[E(4, 2, out=[[1, 2], [1, 3], [1, 4], [2, 3], [2, 4], [3, 4]]), E(1, 1, out=[[1]])],
  hidden=[[3, 3], [5, 1], [6, 3]],
  reference='''class Solution:
    def combine(self, n, k):
        out, path = [], []
        def bt(start):
            if len(path) == k:
                out.append(path[:])
                return
            for x in range(start, n - (k - len(path)) + 2):
                path.append(x)
                bt(x + 1)
                path.pop()
        bt(1)
        return out
''',
  pattern="Backtracking with a start index", complexity="O(C(n, k) · k)",
  principles=["Choose numbers in increasing order (a start index) so each set appears once.",
              "When the path has k numbers, record a COPY.",
              "Prune: stop the loop when there are not enough numbers left to fill the path.",
              "Undo each choice after the recursive call."],
  diagram=D("ntree", root={"name": "[]", "children": [{"name": "1", "children": [{"name": "12"}, {"name": "13"}, {"name": "14"}]},
                                                     {"name": "2", "children": [{"name": "23"}, {"name": "24"}]},
                                                     {"name": "3", "children": [{"name": "34"}]}]}, frames=[
      F("Start with 1: complete with 2, 3, 4.", hl=["1"], ok=["12", "13", "14"]),
      F("Then 2 (only larger numbers), then 3. 4 alone cannot complete a pair (pruned).", ok=["23", "24", "34"])])),

P("Permutations", num=46, method="permute", sig="nums:int[]", returns="int[][]", compare="unordered",
  statement="""Return all permutations of the distinct integers in `nums`, in any order.""",
  constraints=["1 ≤ nums.length ≤ 6", "values are distinct"],
  examples=[E([1, 2, 3], out=[[1, 2, 3], [1, 3, 2], [2, 1, 3], [2, 3, 1], [3, 1, 2], [3, 2, 1]]), E([0, 1], out=[[0, 1], [1, 0]]), E([1], out=[[1]])],
  hidden=[[[5, -1]], [[1, 2, 3, 4]]],
  reference='''class Solution:
    def permute(self, nums):
        out, path, used = [], [], [False] * len(nums)
        def bt():
            if len(path) == len(nums):
                out.append(path[:])
                return
            for i, x in enumerate(nums):
                if not used[i]:
                    used[i] = True
                    path.append(x)
                    bt()
                    path.pop()
                    used[i] = False
        bt()
        return out
''',
  pattern="Backtracking with a used set", complexity="O(n! · n)",
  principles=["At each position try every number not used yet.",
              "Mark it used, recurse, then unmark (undo).",
              "A full-length path is one permutation — store a copy.",
              "n! results, so this is as good as it gets."],
  diagram=D("ntree", root={"name": "[]", "children": [{"name": "1", "children": [{"name": "12", "children": [{"name": "123"}]}, {"name": "13", "children": [{"name": "132"}]}]},
                                                     {"name": "2", "children": [{"name": "21", "children": [{"name": "213"}]}, {"name": "23", "children": [{"name": "231"}]}]},
                                                     {"name": "3", "children": [{"name": "31", "children": [{"name": "312"}]}, {"name": "32", "children": [{"name": "321"}]}]}]}, frames=[
      F("First choice: 1, 2 or 3.", hl=["1", "2", "3"]),
      F("Each branch uses the remaining numbers: 6 leaves.", ok=["123", "132", "213", "231", "312", "321"])])),

P("Combination Sum", num=39, method="combinationSum", sig="candidates:int[], target:int", returns="int[][]", compare="unordered_nested",
  statement="""Return all unique combinations of `candidates` (distinct positive integers) that sum to `target`. A number may be used **any number of times**. Combinations are unique as multisets.""",
  constraints=["1 ≤ candidates.length ≤ 30", "2 ≤ candidates[i] ≤ 40", "1 ≤ target ≤ 40"],
  examples=[E([2, 3, 6, 7], 7, out=[[2, 2, 3], [7]]), E([2, 3, 5], 8, out=[[2, 2, 2, 2], [2, 3, 3], [3, 5]]), E([2], 1, out=[])],
  hidden=[[[1], 2], [[7, 3, 2], 18], [[8, 7, 4, 3], 11]],
  reference='''class Solution:
    def combinationSum(self, candidates, target):
        candidates = sorted(candidates)
        out, path = [], []
        def bt(start, rest):
            if rest == 0:
                out.append(path[:])
                return
            for i in range(start, len(candidates)):
                c = candidates[i]
                if c > rest:
                    break
                path.append(c)
                bt(i, rest - c)
                path.pop()
        bt(0, target)
        return out
''',
  pattern="Backtracking, reuse allowed (start = i)", complexity="Exponential, pruned by sorting",
  principles=["Sort the candidates.",
              "From index start, try each candidate c; recurse with the SAME index i (reuse allowed) and rest − c.",
              "Passing i (not 0) keeps combinations in non-decreasing order → no duplicate multisets.",
              "Break the loop as soon as c > rest (sorted → every later one is too big)."],
  diagram=D("ntree", root={"name": "7", "children": [{"name": "2 →5", "children": [{"name": "2 →3", "children": [{"name": "2 →1 ✗"}, {"name": "3 →0 ✓"}]}, {"name": "3 →2 ✗"}]},
                                                    {"name": "3 →4", "children": [{"name": "3 →1 ✗"}]}, {"name": "7 →0 ✓"}]}, frames=[
      F("Take 2, 2, 3 → [2, 2, 3].", ok=["2 →5", "2 →3", "3 →0 ✓"]),
      F("Dead ends are cut when the rest gets too small; [7] also works.", bad=["2 →1 ✗", "3 →2 ✗", "3 →1 ✗"], ok=["7 →0 ✓"])])),

P("N-Queens II", num=52, method="totalNQueens", sig="n:int", returns="int",
  statement="""Return the number of ways to place `n` queens on an n×n board so that no two attack each other (same row, column or diagonal).""",
  constraints=["1 ≤ n ≤ 9"],
  examples=[E(4, out=2), E(1, out=1)],
  hidden=[[2], [3], [5], [8], [9]],
  reference='''class Solution:
    def totalNQueens(self, n):
        cols, d1, d2 = set(), set(), set()
        def bt(r):
            if r == n:
                return 1
            total = 0
            for c in range(n):
                if c in cols or r - c in d1 or r + c in d2:
                    continue
                cols.add(c); d1.add(r - c); d2.add(r + c)
                total += bt(r + 1)
                cols.remove(c); d1.remove(r - c); d2.remove(r + c)
            return total
        return bt(0)
''',
  pattern="Row-by-row backtracking with column/diagonal sets", complexity="O(n!) worst case",
  principles=["Place exactly one queen per row, row by row.",
              "A column c is attacked if c is used, or the diagonal r − c, or the anti-diagonal r + c is used.",
              "Add the three keys, recurse to the next row, remove them (undo).",
              "Reaching row n counts one solution."],
  diagram=D("grid", grid=[["", "Q", "", ""], ["", "", "", "Q"], ["Q", "", "", ""], ["", "", "Q", ""]], frames=[
      F("Row 0: queen at column 1.", ok=[[0, 1]]),
      F("Row 1: columns 0–2 are attacked → column 3.", ok=[[0, 1], [1, 3]], bad=[[1, 0], [1, 1], [1, 2]]),
      F("Rows 2 and 3 fit → one of the 2 solutions.", ok=[[0, 1], [1, 3], [2, 0], [3, 2]])])),

P("Generate Parentheses", reuse="lc22",
  principles=["Build the string left to right keeping counts of '(' and ')' used.",
              "You may add '(' while open < n.",
              "You may add ')' only while close < open (never more closers than openers).",
              "Length 2n → record it."],
  diagram=D("ntree", root={"name": "", "children": [{"name": "(", "children": [{"name": "((", "children": [{"name": "(()", "children": [{"name": "(())"}]}]},
                                                                             {"name": "()", "children": [{"name": "()(", "children": [{"name": "()()"}]}]}]}]}, frames=[
      F("Only '(' is allowed first.", hl=["("]),
      F("n = 2: '(())' and '()()'.", ok=["(())", "()()"])])),

P("Word Search", num=79, method="exist", sig="board:str[][], word:str", returns="bool",
  statement="""Return `true` if `word` can be formed by sequentially adjacent cells (up/down/left/right) of the board, using each cell at most once.""",
  constraints=["1 ≤ m, n ≤ 6", "1 ≤ word.length ≤ 15"],
  examples=[E([["A", "B", "C", "E"], ["S", "F", "C", "S"], ["A", "D", "E", "E"]], "ABCCED", out=True),
            E([["A", "B", "C", "E"], ["S", "F", "C", "S"], ["A", "D", "E", "E"]], "SEE", out=True),
            E([["A", "B", "C", "E"], ["S", "F", "C", "S"], ["A", "D", "E", "E"]], "ABCB", out=False)],
  hidden=[[[["a"]], "a"], [[["a", "b"]], "ba"], [[["a", "a"]], "aaa"], [[["C", "A", "A"], ["A", "A", "A"], ["B", "C", "D"]], "AAB"]],
  reference='''class Solution:
    def exist(self, board, word):
        m, n = len(board), len(board[0])
        def dfs(r, c, i):
            if i == len(word):
                return True
            if not (0 <= r < m and 0 <= c < n) or board[r][c] != word[i]:
                return False
            board[r][c] = "#"
            ok = dfs(r + 1, c, i + 1) or dfs(r - 1, c, i + 1) or dfs(r, c + 1, i + 1) or dfs(r, c - 1, i + 1)
            board[r][c] = word[i]
            return ok
        return any(dfs(r, c, 0) for r in range(m) for c in range(n))
''',
  pattern="Grid DFS with backtracking", complexity="O(m·n·3^L)",
  principles=["Try every cell as the start of the word.",
              "DFS: the cell must match word[i]; mark it used ('#') so the path cannot reuse it.",
              "Try the four neighbours for word[i+1]; restore the cell when returning.",
              "Success when i reaches the length of the word."],
  diagram=D("grid", grid=[["A", "B", "C", "E"], ["S", "F", "C", "S"], ["A", "D", "E", "E"]], frames=[
      F("A → B → C.", path=[[0, 0], [0, 1], [0, 2]]),
      F("→ C → E → D: 'ABCCED' found.", path=[[0, 0], [0, 1], [0, 2], [1, 2], [2, 2], [2, 1]])])),
]
