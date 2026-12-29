from collections import deque

from ._tr import T, Rec, L, tnode, tcopy


# ── graphs ───────────────────────────────────────────────────────────────────────────────────────────────────────
@T("lc200", [[["1", "1", "0", "0", "0"], ["1", "1", "0", "0", "0"], ["0", "0", "1", "0", "0"], ["0", "0", "0", "1", "1"]]])
def _(g):
    R, C = len(g), len(g[0])
    r = Rec("grid", grid=[rw[:] for rw in g])
    names = "ABCDEFGH"
    sets, n = [], 0
    r("Scan every cell; a '1' not yet visited is a new island", "Flood it (DFS) so its cells are not counted again")
    seen = set()
    for i in range(R):
        for j in range(C):
            if g[i][j] != "1" or (i, j) in seen:
                continue
            nm = names[n]; n += 1
            r("New land at (%d, %d): island %s" % (i, j, nm), "Islands so far: %d" % n, set=sets[:], hl=[[i, j]])
            st = [(i, j)]
            seen.add((i, j))
            while st:
                a, b = st.pop()
                sets.append([a, b, nm])
                nb = [(a + da, b + db) for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1))
                      if 0 <= a + da < R and 0 <= b + db < C and g[a + da][b + db] == "1" and (a + da, b + db) not in seen]
                for x in nb:
                    seen.add(x); st.append(x)
                r("Flood (%d, %d) into island %s" % (a, b, nm), ("Next land neighbours: " + ", ".join("(%d, %d)" % x for x in nb)) if nb else "No unvisited land around",
                  set=sets[:], ok=[[x[0], x[1]] for x in seen], hl=[[a, b]])
    r("%d islands" % n, "Each cell was visited at most once: O(R × C)", set=sets, ok=[[x[0], x[1]] for x in seen])
    return r, n


@T("lc130", [[["X", "X", "X", "X"], ["X", "O", "O", "X"], ["X", "X", "O", "X"], ["X", "O", "X", "X"]]])
def _(b):
    R, C = len(b), len(b[0])
    r = Rec("grid", grid=[rw[:] for rw in b])
    safe = set()
    r("An 'O' touching the border can never be captured", "Mark border-connected O's as safe, flip the rest")
    for i in range(R):
        for j in range(C):
            if (i in (0, R - 1) or j in (0, C - 1)) and b[i][j] == "O" and (i, j) not in safe:
                st = [(i, j)]; safe.add((i, j))
                while st:
                    a, c = st.pop()
                    for x, y in ((a + 1, c), (a - 1, c), (a, c + 1), (a, c - 1)):
                        if 0 <= x < R and 0 <= y < C and b[x][y] == "O" and (x, y) not in safe:
                            safe.add((x, y)); st.append((x, y))
                r("Border O at (%d, %d) and its region are safe" % (i, j), "%d safe cells" % len(safe), ok=[list(x) for x in safe])
    out = [rw[:] for rw in b]
    flips = []
    for i in range(R):
        for j in range(C):
            if b[i][j] == "O" and (i, j) not in safe:
                out[i][j] = "X"; flips.append([i, j])
                r("(%d, %d) is surrounded: flip to X" % (i, j), "No path from it to the border", set=[[a, c, out[a][c]] for a, c in flips],
                  ok=[list(x) for x in safe], bad=[[i, j]])
    r("Captured regions flipped", " / ".join("".join(rw) for rw in out), set=[[a, c, "X"] for a, c in flips], ok=[list(x) for x in safe])
    return r, out


@T("lc133", [[[2, 4], [1, 3], [2, 4], [1, 3]]])
def _(adj):
    n = len(adj)
    edges = sorted({tuple(sorted((i + 1, j))) for i in range(n) for j in adj[i]})
    r = Rec("graph", nodes=list(range(1, n + 1)), edges=[list(e) for e in edges])
    copied, lb = {1}, {"1": "copy"}
    q = deque([1])
    r("Copy node 1; BFS over the originals", "A map original → copy stops us copying twice", ok=[1], label=dict(lb))
    while q:
        u = q.popleft()
        for v in adj[u - 1]:
            if v not in copied:
                copied.add(v); q.append(v); lb[str(v)] = "copy"
                r("From %d: copy %d, link %d'–%d'" % (u, v, u, v), "New copy; queue %d to copy its neighbours" % v, ok=sorted(copied), hl=[u, v], label=dict(lb), edges_hl=[[u, v]])
            else:
                r("From %d: %d already copied, link %d'–%d'" % (u, v, u, v), "Only the edge is added", ok=sorted(copied), hl=[u, v], label=dict(lb), edges_hl=[[u, v]])
    r("A deep copy with the same edges", "Adjacency " + L(adj), ok=sorted(copied), label=dict(lb))
    return r, adj


@T("lc399", [[["a", "b"], ["b", "c"], ["c", "d"]], [2.0, 3.0, 0.5], [["a", "c"], ["d", "b"], ["a", "e"], ["c", "c"]]])
def _(eqs, vals, queries):
    g = {}
    for (a, b), v in zip(eqs, vals):
        g.setdefault(a, {})[b] = v
        g.setdefault(b, {})[a] = 1 / v
    nodes = sorted(g)
    r = Rec("graph", nodes=nodes, edges=[[a, b, "%s/%s=%g" % (a, b, v)] for (a, b), v in zip(eqs, vals)])
    out = []
    r("a/b = 2 is an edge a→b (×2) and b→a (×½)", "A query multiplies the weights along a path")
    for x, y in queries:
        if x not in g or y not in g:
            out.append(-1.0)
            r("%s/%s: unknown variable" % (x, y), "→ −1.0", bad=[v for v in (x, y) if v in g])
            continue
        prev, q = {x: (None, 1.0)}, deque([x])
        while q:
            u = q.popleft()
            for v, w in g[u].items():
                if v not in prev:
                    prev[v] = (u, prev[u][1] * w); q.append(v)
        if y not in prev:
            out.append(-1.0)
            r("%s/%s: not connected" % (x, y), "→ −1.0", bad=[x, y])
            continue
        path, c = [], y
        while c:
            path.append(c); c = prev[c][0]
        path.reverse()
        out.append(prev[y][1])
        r("%s/%s = %g" % (x, y, prev[y][1]), "Path " + " → ".join(path) + ": multiply the ratios", ok=path, hl=[x, y],
          edges_hl=[[path[k], path[k + 1]] for k in range(len(path) - 1)])
    r("Answers: " + ", ".join("%g" % v for v in out), "One BFS per query", ok=[])
    return r, out


def _kahn(r, n, pre, order_out):
    indeg = [0] * n
    adj = [[] for _ in range(n)]
    for a, b in pre:
        adj[b].append(a); indeg[a] += 1
    lb = {str(i): "in %d" % indeg[i] for i in range(n)}
    r("Count prerequisites (in-degree) of each course", "Courses with 0 can be taken now", label=dict(lb), hl=[i for i in range(n) if indeg[i] == 0])
    q = deque(i for i in range(n) if indeg[i] == 0)
    order = []
    while q:
        u = q.popleft(); order.append(u)
        lb[str(u)] = "#%d" % len(order)
        freed = []
        for v in adj[u]:
            indeg[v] -= 1; lb[str(v)] = "in %d" % indeg[v]
            if indeg[v] == 0:
                q.append(v); freed.append(v)
        r("Take course %d" % u, ("Unlocks " + ", ".join(map(str, freed))) if freed else "Unlocks nothing new", label=dict(lb), ok=order[:], hl=list(q),
          edges_hl=[[u, v] for v in adj[u]])
    order_out.extend(order)
    return len(order) == n


@T("lc207", [4, [[1, 0], [2, 0], [3, 1], [3, 2]]])
def _(n, pre):
    r = Rec("graph", nodes=list(range(n)), edges=[[b, a] for a, b in pre], directed=True)
    order = []
    ok = _kahn(r, n, pre, order)
    r("All %d courses can be finished" % n if ok else "A cycle blocks some courses", "Order " + L(order) + (" → true" if ok else " → false"), ok=order)
    return r, ok


@T("lc210", [4, [[1, 0], [2, 0], [3, 1], [3, 2]]])
def _(n, pre):
    r = Rec("graph", nodes=list(range(n)), edges=[[b, a] for a, b in pre], directed=True)
    order = []
    ok = _kahn(r, n, pre, order)
    r("Order: " + L(order), "Every course comes after its prerequisites", ok=order)
    return r, order if ok else []


@T("lc909", [[[-1, -1, -1, -1, -1, -1], [-1, -1, -1, -1, -1, -1], [-1, -1, -1, -1, -1, -1],
              [-1, 35, -1, -1, 13, -1], [-1, -1, -1, -1, -1, -1], [-1, 15, -1, -1, -1, -1]]])
def _(board):
    n = len(board)

    def rc(s):
        q, m = divmod(s - 1, n)
        rr = n - 1 - q
        cc = m if q % 2 == 0 else n - 1 - m
        return rr, cc
    grid = [[""] * n for _ in range(n)]
    for s in range(1, n * n + 1):
        a, b = rc(s)
        grid[a][b] = str(s) if board[a][b] == -1 else "%d→%d" % (s, board[a][b])
    r = Rec("grid", grid=grid)
    dist, q, level = {1: 0}, deque([1]), 0
    r("BFS over squares: one roll = one level", "Ladders and snakes move you as soon as you land", hl=[list(rc(1))])
    frontier = [1]
    while frontier:
        nxt = []
        for s in frontier:
            for d in range(1, 7):
                t = s + d
                if t > n * n:
                    break
                a, b = rc(t)
                if board[a][b] != -1:
                    t = board[a][b]
                if t not in dist:
                    dist[t] = dist[s] + 1; nxt.append(t)
        level += 1
        if not nxt:
            break
        jumps = [t for t in nxt if t not in range(min(frontier) + 1, max(frontier) + 7)]
        r("Roll %d reaches %d new squares" % (level, len(nxt)), "Squares " + ", ".join(map(str, sorted(nxt))) + (" (via ladder/snake: %s)" % ", ".join(map(str, jumps)) if jumps else ""),
          hl=[list(rc(t)) for t in nxt], ok=[list(rc(t)) for t in dist if dist[t] < level])
        if n * n in dist:
            break
        frontier = nxt
    ans = dist.get(n * n, -1)
    r("Square %d reached in %d rolls" % (n * n, ans), "BFS finds the fewest rolls first", ok=[list(rc(n * n))])
    return r, ans


def _ladder(r, begin, end, words, word_graph=True):
    dist, q, prev = {begin: 1}, deque([begin]), {}
    while q:
        u = q.popleft()
        new = []
        for w in words:
            if w not in dist and sum(a != b for a, b in zip(u, w)) == 1:
                dist[w] = dist[u] + 1; prev[w] = u; q.append(w); new.append(w)
        r("Expand %s (step %d)" % (u, dist[u]), ("New: " + ", ".join(new)) if new else "No unvisited neighbour", hl=new, ok=[w for w in dist if w not in new],
          edges_hl=[[u, w] for w in new])
        if end in dist:
            path, c = [end], end
            while c in prev:
                c = prev[c]; path.append(c)
            return dist[end], path[::-1]
    return 0, []


@T("lc433", ["AACCGGTT", "AAACGGTA", ["AACCGGTA", "AACCGCTA", "AAACGGTA"]])
def _(start, end, bank):
    nodes = [start] + bank
    edges = [[a, b] for i, a in enumerate(nodes) for b in nodes[i + 1:] if sum(x != y for x, y in zip(a, b)) == 1]
    r = Rec("graph", nodes=nodes, edges=edges)
    r("Genes are nodes; one changed letter is an edge", "BFS from %s gives the fewest mutations" % start, hl=[start])
    d, path = _ladder(r, start, end, bank)
    ans = d - 1 if d else -1
    r("%d mutations" % ans if ans >= 0 else "Unreachable", " → ".join(path), ok=path)
    return r, ans


@T("lc127", ["hit", "cog", ["hot", "dot", "dog", "lot", "log", "cog"]])
def _(begin, end, words):
    nodes = [begin] + words
    edges = [[a, b] for i, a in enumerate(nodes) for b in nodes[i + 1:] if sum(x != y for x, y in zip(a, b)) == 1]
    r = Rec("graph", nodes=nodes, edges=edges)
    r("Words differing by one letter are linked", "BFS from '%s' level by level" % begin, hl=[begin])
    d, path = _ladder(r, begin, end, words)
    r("Ladder length %d" % d, " → ".join(path), ok=path)
    return r, d


# ── tries ────────────────────────────────────────────────────────────────────────────────────────────────────────
def _trie_tree(t, name="root"):
    node = {"name": name}
    kids = [_trie_tree(t[ch], ch + (" ✓" if "$" in t[ch] else "")) for ch in sorted(k for k in t if k != "$")]
    if kids:
        node["children"] = kids
    return node


def _names(path_chars, t):
    out, node = [], t
    for ch in path_chars:
        if ch not in node:
            break
        node = node[ch]
        out.append(ch + (" ✓" if "$" in node else ""))
    return out


@T("lc208", {"ops": ["Trie", "insert", "search", "search", "startsWith", "insert", "search"],
             "args": [[], ["apple"], ["apple"], ["app"], ["app"], ["app"], ["app"]]})
def _(spec):
    trie = {}
    final = {}
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        if op == "insert":
            n = final
            for ch in a[0]:
                n = n.setdefault(ch, {})
            n["$"] = True
    r = Rec("ntree", root=_trie_tree(final))
    out = [None]
    r("One node per letter; ✓ marks the end of a word", "Shared prefixes share nodes", root_after={"name": "root"})
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        w = a[0]
        if op == "insert":
            n = trie
            for k, ch in enumerate(w):
                new = ch not in n
                n = n.setdefault(ch, {})
                if k == len(w) - 1:
                    n["$"] = True
                r("insert('%s'): %s '%s'" % (w, "create" if new else "walk", ch), "Prefix '%s'%s" % (w[:k + 1], " — mark the end ✓" if k == len(w) - 1 else ""),
                  root_after=_trie_tree(trie), hl=_names(w[:k + 1], trie))
            out.append(None)
        else:
            n, ok = trie, True
            for ch in w:
                if ch not in n:
                    ok = False; break
                n = n[ch]
            res = ok and ("$" in n if op == "search" else True)
            out.append(res)
            why = ("ends at a ✓ node" if res else "the last node has no ✓") if ok and op == "search" else ("prefix exists" if ok else "a letter is missing")
            r("%s('%s') = %s" % (op, w, str(res).lower()), "Walk %s: %s" % (" → ".join(w), why), root_after=_trie_tree(trie),
              ok=_names(w, trie) if res else None, bad=None if res else _names(w, trie)[-1:])
    r("Each operation costs O(word length)", "Outputs: " + ", ".join("null" if x is None else str(x).lower() for x in out), root_after=_trie_tree(trie))
    return r, out


@T("lc211", {"ops": ["WordDictionary", "addWord", "addWord", "addWord", "search", "search", "search", "search"],
             "args": [[], ["bad"], ["dad"], ["mad"], ["pad"], ["bad"], [".ad"], ["b.."]]})
def _(spec):
    trie = {}
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        if op == "addWord":
            n = trie
            for ch in a[0]:
                n = n.setdefault(ch, {})
            n["$"] = True
    r = Rec("ntree", root=_trie_tree(trie))
    out = [None]
    r("Store the words in a trie", "'.' matches any letter: try every child at that level")
    for op, a in zip(spec["ops"][1:], spec["args"][1:]):
        w = a[0]
        if op == "addWord":
            out.append(None)
            r("addWord('%s')" % w, "Letters %s, end marked ✓" % " → ".join(w), hl=_names(w, trie))
            continue
        hits, tried = [], []

        def dfs(n, i, path):
            if i == len(w):
                if "$" in n:
                    hits.append(path)
                    return True
                return False
            chs = [c for c in n if c != "$"] if w[i] == "." else ([w[i]] if w[i] in n else [])
            for c in sorted(chs):
                tried.append(path + c)
                if dfs(n[c], i + 1, path + c):
                    return True
            return False
        res = dfs(trie, 0, "")
        out.append(res)
        names = _names(hits[0], trie) if hits else []
        r("search('%s') = %s" % (w, str(res).lower()), ("Matched '%s'" % hits[0]) if hits else ("Tried %s — no complete word" % (", ".join(tried) or "nothing: first letter missing")),
          ok=names if res else None, bad=None if res else [n for t in tried for n in _names(t, trie)][-1:])
    r("Dots branch; letters follow one path", "Outputs: " + ", ".join("null" if x is None else str(x).lower() for x in out))
    return r, out


@T("lc212", [[["o", "a", "a", "n"], ["e", "t", "a", "e"], ["i", "h", "k", "r"], ["i", "f", "l", "v"]], ["oath", "pea", "eat", "rain"]])
def _(board, words):
    R, C = len(board), len(board[0])
    r = Rec("grid", grid=board)
    trie = {}
    for w in words:
        n = trie
        for ch in w:
            n = n.setdefault(ch, {})
        n["$"] = w
    found, okc = [], []
    r("Put all words in a trie", "Start a DFS only where the first letter is in the trie: " + ", ".join(sorted(trie)))

    def dfs(i, j, node, path):
        ch = board[i][j]
        if ch not in node:
            return
        node = node[ch]
        path = path + [[i, j]]
        if "$" in node and node["$"] not in found:
            found.append(node["$"]); okc.extend(path)
            r("Found '%s'" % node["$"], "Path " + " → ".join("(%d,%d)" % tuple(p) for p in path), path=path, ok=okc[:])
        board[i][j] = "#"
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if 0 <= a < R and 0 <= b < C and board[a][b] != "#":
                dfs(a, b, node, path)
        board[i][j] = ch
    for i in range(R):
        for j in range(C):
            if board[i][j] in trie:
                before = len(found)
                r("Start at (%d, %d) '%s'" % (i, j, board[i][j]), "Follow the trie from '%s'" % board[i][j], hl=[[i, j]], ok=okc[:])
                dfs(i, j, trie, [])
                if len(found) == before:
                    r("No word completes from (%d, %d)" % (i, j), "The trie path dies out", bad=[[i, j]], ok=okc[:])
    r("Words found: " + ", ".join(sorted(found)), "'pea' and 'rain' cannot be traced on the board", ok=okc)
    return r, sorted(found)


# ── backtracking: the tree of choices grows as the search runs ───────────────────────────────────────────────────
def _marks(t, sym):
    out = [t["name"]] if t["name"].endswith(sym) else []
    for c in t.get("children", []):
        out += _marks(c, sym)
    return out


class Tree:
    def __init__(self, root):
        self.root = tnode(root)

    def add(self, path):
        n = self.root
        for nm in path:
            nxt = [c for c in n["children"] if c["name"] == nm]
            if nxt:
                n = nxt[0]
            else:
                c = tnode(nm); n["children"].append(c); n = c
        return n

    def snap(self):
        return tcopy(self.root)


@T("lc17", ["23"])
def _(digits):
    keys = {"2": "abc", "3": "def"}
    tr = Tree("·")
    out = []

    def full(p, path):
        if len(p) == len(digits):
            return
        for ch in keys[digits[len(p)]]:
            tr.add(path + [p + ch]); full(p + ch, path + [p + ch])
    full("", [])
    r = Rec("ntree", root=tr.snap())
    tr = Tree("·")
    r("One level per digit; each key's letters branch", "'2' → abc, '3' → def", root_after=tr.snap())

    def go(p, path):
        if len(p) == len(digits):
            out.append(p)
            r("'%s' is complete" % p, "Combinations so far: %d" % len(out), root_after=tr.snap(), ok=path[-1:], hl=path[:-1])
            return
        d = digits[len(p)]
        for ch in keys[d]:
            nm = p + ch + (" ✓" if len(p) + 1 == len(digits) else "")
            tr.add(path + [nm])
            if len(p) + 1 < len(digits):
                r("Choose '%s' for digit %s" % (ch, d), "Prefix '%s'; go one level deeper" % (p + ch), root_after=tr.snap(), hl=path + [nm])
            go(p + ch, path + [nm])
    go("", [])
    r("%d combinations" % len(out), ", ".join(out), root_after=tr.snap(), ok=_marks(tr.snap(), "✓"))
    return r, out


@T("lc77", [4, 2])
def _(n, k):
    tr = Tree("[]")
    out = []
    r = Rec("ntree", root={"name": "[]"})
    r("Pick numbers in increasing order", "Stop a branch at %d numbers" % k, root_after=tr.snap())

    def go(start, cur, path):
        if len(cur) == k:
            out.append(cur[:])
            r("Combination %s" % L(cur), "Total %d" % len(out), root_after=tr.snap(), ok=path[-1:], hl=path[:-1])
            return
        for x in range(start, n + 1):
            if n - x + 1 < k - len(cur):
                r("Prune: too few numbers after %d" % (x - 1), "Need %d more, only %d remain" % (k - len(cur), n - x + 1), root_after=tr.snap(), hl=path)
                break
            nm = "".join(map(str, cur + [x])) + (" ✓" if len(cur) + 1 == k else "")
            tr.add(path + [nm])
            if len(cur) + 1 < k:
                r("Take %d → %s" % (x, L(cur + [x])), "Next numbers start after %d" % x, root_after=tr.snap(), hl=path + [nm])
            go(x + 1, cur + [x], path + [nm])
    go(1, [], [])
    r = r
    tr_final = tr.snap()
    r.d["root"] = tr_final
    r("%d combinations" % len(out), " ".join(L(c) for c in out), root_after=tr_final, ok=_marks(tr_final, "✓"))
    return r, out


@T("lc46", [[1, 2, 3]])
def _(nums):
    tr = Tree("[]")
    out = []
    r = Rec("ntree", root={"name": "[]"})
    r("Each level picks one unused number", "Leaves are the permutations", root_after=tr.snap())

    def go(cur, path):
        if len(cur) == len(nums):
            out.append(cur[:])
            r("Permutation %s" % L(cur), "Found %d; undo the last choice" % len(out), root_after=tr.snap(), ok=path[-1:], hl=path[:-1])
            return
        for x in nums:
            if x in cur:
                continue
            nm = "".join(map(str, cur + [x])) + (" ✓" if len(cur) + 1 == len(nums) else "")
            tr.add(path + [nm])
            if len(cur) + 1 < len(nums):
                r("Choose %d → %s" % (x, L(cur + [x])), "Unused: " + L([y for y in nums if y not in cur + [x]]), root_after=tr.snap(), hl=path + [nm])
            go(cur + [x], path + [nm])
    go([], [])
    r.d["root"] = tr.snap()
    r("%d permutations" % len(out), " ".join(L(p) for p in out), root_after=tr.snap(), ok=_marks(tr.snap(), "✓"))
    return r, out


@T("lc39", [[2, 3, 6, 7], 7])
def _(cands, target):
    cands = sorted(cands)
    tr = Tree(str(target))
    out = []
    r = Rec("ntree", root={"name": str(target)})
    r("Each node shows what is still to reach", "Reuse allowed; only take candidates ≥ the last one", root_after=tr.snap())

    def go(start, left, cur, path):
        if left == 0:
            out.append(cur[:])
            r("Reached 0: %s" % L(cur), "Combination %d found" % len(out), root_after=tr.snap(), ok=path[-1:], hl=path[:-1])
            return
        for i in range(start, len(cands)):
            c = cands[i]
            if c > left:
                tr.add(path + ["%d ✗" % c])
                r("%d > %d left: prune" % (c, left), "Sorted, so bigger candidates fail too", root_after=tr.snap(), hl=path, bad=["%d ✗" % c])
                break
            nm = "%d →%d" % (c, left - c) + (" ✓" if left == c else "")
            tr.add(path + [nm])
            if left - c:
                r("Take %d: %d left" % (c, left - c), "Path " + " + ".join(map(str, cur + [c])), root_after=tr.snap(), hl=path + [nm])
            go(i, left - c, cur + [c], path + [nm])
    go(0, target, [], [])
    r.d["root"] = tr.snap()
    r("%d combinations" % len(out), " ".join(L(c) for c in out), root_after=tr.snap(), ok=_marks(tr.snap(), "✓"), bad=_marks(tr.snap(), "✗"))
    return r, out


@T("lc52", [4])
def _(n):
    r = Rec("grid", grid=[[""] * n for _ in range(n)])
    cols, d1, d2, q = set(), set(), set(), []
    cnt = [0]
    sol = []
    board = lambda: [[i, c, "Q"] for i, c in enumerate(q)]
    r("Place one queen per row", "A square is unsafe if its column or diagonal is taken")

    def go(i):
        if i == n:
            cnt[0] += 1
            sol.append(q[:])
            r("Solution %d: columns %s" % (cnt[0], L(q)), "All %d queens placed safely" % n, set=board(), ok=[[k, c] for k, c in enumerate(q)])
            return
        for c in range(n):
            if c in cols or i - c in d1 or i + c in d2:
                continue
            cols.add(c); d1.add(i - c); d2.add(i + c); q.append(c)
            if i + 1 < n:
                r("Row %d: queen at column %d" % (i, c), "Safe from the queens above", set=board(), hl=[[i, c]])
            go(i + 1)
            q.pop(); cols.discard(c); d1.discard(i - c); d2.discard(i + c)
        if i and len(q) == i:
            r("Row %d: no safe column — back up" % i, "Remove the queen in row %d and try its next column" % (i - 1), set=board(), bad=[[i - 1, q[-1]]])
    go(0)
    r("%d solutions for n = %d" % (cnt[0], n), "Backtracking skipped every unsafe square")
    return r, cnt[0]


@T("lc22", [3])
def _(n):
    tr = Tree("·")
    out = []
    r = Rec("ntree", root={"name": "·"})
    r("Add '(' while opens < %d" % n, "Add ')' only while it closes an open one", root_after=tr.snap())

    def go(s, o, c, path):
        if len(s) == 2 * n:
            out.append(s)
            r("'%s' is complete" % s, "Found %d" % len(out), root_after=tr.snap(), ok=path[-1:], hl=path[:-1])
            return
        done = " ✓" if len(s) + 1 == 2 * n else ""
        if o < n:
            tr.add(path + [s + "(" + done])
            if len(s) + 1 < 2 * n:
                r("Add '(' → '%s'" % (s + "("), "opens %d, closes %d" % (o + 1, c), root_after=tr.snap(), hl=path + [s + "(" + done])
            go(s + "(", o + 1, c, path + [s + "(" + done])
        if c < o:
            tr.add(path + [s + ")" + done])
            if len(s) + 1 < 2 * n:
                r("Add ')' → '%s'" % (s + ")"), "opens %d, closes %d" % (o, c + 1), root_after=tr.snap(), hl=path + [s + ")" + done])
            go(s + ")", o, c + 1, path + [s + ")" + done])
    go("", 0, 0, [])
    r.d["root"] = tr.snap()
    r("%d valid strings" % len(out), ", ".join(out), root_after=tr.snap(), ok=_marks(tr.snap(), "✓"))
    return r, out


@T("lc79", [[["A", "B", "C", "E"], ["S", "F", "C", "S"], ["A", "D", "E", "E"]], "ABCCED"])
def _(board, word):
    R, C = len(board), len(board[0])
    r = Rec("grid", grid=[rw[:] for rw in board])
    r("Try each start cell; DFS letter by letter", "Mark cells on the current path so none is used twice")
    path = []

    def dfs(i, j, k):
        if board[i][j] != word[k]:
            return False
        path.append([i, j])
        if k == len(word) - 1:
            return True
        r("'%s' at (%d, %d) matches letter %d" % (word[k], i, j, k + 1), "Path '%s'; look at the neighbours" % word[:k + 1], path=path[:], hl=[[i, j]])
        ch, board[i][j] = board[i][j], "#"
        for a, b in ((i, j + 1), (i + 1, j), (i, j - 1), (i - 1, j)):
            if 0 <= a < R and 0 <= b < C and board[a][b] != "#":
                if dfs(a, b, k + 1):
                    board[i][j] = ch
                    return True
        board[i][j] = ch
        path.pop()
        r("Dead end after '%s': back up" % word[:k + 1], "No neighbour continues with '%s'" % word[k + 1], path=path[:], bad=[[i, j]])
        return False
    for i in range(R):
        for j in range(C):
            if board[i][j] == word[0]:
                if dfs(i, j, 0):
                    r("'%s' found" % word, "Path " + " → ".join("(%d,%d)" % tuple(p) for p in path), path=path, ok=path)
                    return r, True
    r("'%s' not on the board" % word, "→ false")
    return r, False
