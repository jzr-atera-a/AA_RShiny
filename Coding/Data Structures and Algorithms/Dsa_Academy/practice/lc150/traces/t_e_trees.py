from ._tr import T, Rec, L, N, build, ser


def lab(d):
    return {str(k): str(v) for k, v in d.items()}


@T("lc104", [[3, 9, 20, None, None, 15, 7]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    d, done = {}, []
    r("depth(node) = 1 + max(depth(left), depth(right))", "An empty child has depth 0; answers flow up from the leaves")

    def go(n):
        if not n:
            return 0
        r("Visit %d: first its children" % n.val, "Recursion goes down before any answer comes back", hl=[n.val], label=lab(d), ok=done[:])
        a, b = go(n.left), go(n.right)
        d[n.val] = 1 + max(a, b); done.append(n.val)
        r("%d: 1 + max(%d, %d) = %d" % (n.val, a, b, d[n.val]), "Return %d to the parent" % d[n.val], label=lab(d), ok=done[:], hl=[n.val])
        return d[n.val]
    ans = go(root)
    r("Maximum depth: %d" % ans, "The root's value is the answer", label=lab(d), ok=done)
    return r, ans


@T("lc100", [[1, 2, 3, 4, 5], [1, 2, 3, 4, 5]])
def _(a, b):
    p, q = build(a), build(b)
    r = Rec("tree", tree=a)
    done = []
    r("Compare both trees node by node", "Same shape and same values everywhere → true; q = " + L(b))

    def go(x, y):
        if not x and not y:
            return True
        if not x or not y or x.val != y.val:
            r("Mismatch at %s" % (x.val if x else y.val), "→ false", bad=[x.val if x else y.val], ok=done[:])
            return False
        done.append(x.val)
        r("Both have %d here" % x.val, "Now compare the left subtrees, then the right ones", ok=done[:], hl=[x.val])
        return go(x.left, y.left) and go(x.right, y.right)
    ans = go(p, q)
    r("Same tree" if ans else "Different trees", "→ " + str(ans).lower(), ok=done if ans else None)
    return r, ans


@T("lc226", [[4, 2, 7, 1, 3, 6, 9]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    r("At every node swap its left and right child", "Do it top-down; each subtree is then inverted the same way", tree_after=ser(root))

    def go(n):
        if not n:
            return
        n.left, n.right = n.right, n.left
        r("Swap the children of %d" % n.val, "Left was %s, right was %s" % (n.right.val if n.right else "∅", n.left.val if n.left else "∅"),
          tree_after=ser(root), hl=[n.val] + [c.val for c in (n.left, n.right) if c])
        go(n.left); go(n.right)
    go(root)
    out = ser(root)
    r("Inverted: a mirror image", "Level order " + L(out), tree_after=out, ok=[x for x in out if x is not None])
    return r, out


@T("lc101", [[1, 2, 2, 3, 4, 4, 3]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    ok = []
    r("Compare mirror pairs: left.left with right.right", "and left.right with right.left")

    def go(a, b, where):
        if not a and not b:
            return True
        if not a or not b or a.val != b.val:
            r("%s: %s vs %s differ" % (where, a.val if a else "∅", b.val if b else "∅"), "→ false", bad=[x.val for x in (a, b) if x], ok=ok[:])
            return False
        ok.append(a.val)
        r("%s: %d mirrors %d" % (where, a.val, b.val), "Next: outer pair, then inner pair", ok=ok[:], hl=[a.val])
        return go(a.left, b.right, "outer") and go(a.right, b.left, "inner")
    ans = go(root.left, root.right, "root's children")
    r("Symmetric" if ans else "Not symmetric", "→ " + str(ans).lower(), ok=ok if ans else None)
    return r, ans


def _build_trace(r, rows, order_name, order, ino, from_pre):
    """Recursion over (order, inorder) shown on the two original arrays: the root is taken from preorder (front) or
    postorder (back), its place in inorder splits the left part from the right part."""
    idx = {v: i for i, v in enumerate(ino)}
    seq = list(order) if from_pre else list(reversed(order))
    pos = [0]
    used, placed = [], []

    def oi(v):
        return order.index(v)

    def go(lo, hi, parent, side):
        if lo > hi:
            return None
        v = seq[pos[0]]; pos[0] += 1
        k = idx[v]
        used.append(oi(v)); placed.append(k)
        where = "the root" if parent is None else "%s child of %d" % (side, parent)
        r("%d is %s" % (v, where), "Inorder %s | %d | %s" % (L(ino[lo:k]) if k > lo else "[]", v, L(ino[k + 1:hi + 1]) if hi > k else "[]"),
          ok={order_name: used[:], "inorder": placed[:]}, hl={"inorder": [i for i in range(lo, hi + 1) if i != k]}, bad=None)
        if from_pre:
            go(lo, k - 1, v, "left"); go(k + 1, hi, v, "right")
        else:
            go(k + 1, hi, v, "right"); go(lo, k - 1, v, "left")
        return v
    go(0, len(ino) - 1, None, None)


@T("lc105", [[3, 9, 20, 15, 7], [9, 3, 15, 20, 7]])
def _(pre, ino):
    r = Rec("array", rows=[["preorder", pre], ["inorder", ino]])
    r("Preorder gives the roots; inorder splits left from right", "Take preorder values from the front, one per node")
    _build_trace(r, None, "preorder", pre, ino, True)
    root = _rebuild(pre, ino, True)
    out = ser(root)
    r("Tree rebuilt: " + L(out), "Every value placed once — O(n) with a value → index map", ok={"preorder": list(range(len(pre))), "inorder": list(range(len(ino)))})
    return r, out


@T("lc106", [[9, 3, 15, 20, 7], [9, 15, 7, 20, 3]])
def _(ino, post):
    r = Rec("array", rows=[["inorder", ino], ["postorder", post]])
    r("Postorder's last value is the root", "Read postorder backwards: build the right subtree before the left")
    _build_trace(r, None, "postorder", post, ino, False)
    root = _rebuild(post, ino, False)
    out = ser(root)
    r("Tree rebuilt: " + L(out), "Every value placed once — O(n) with a value → index map", ok={"postorder": list(range(len(post))), "inorder": list(range(len(ino)))})
    return r, out


def _rebuild(order, ino, from_pre):
    idx = {v: i for i, v in enumerate(ino)}
    seq = list(order) if from_pre else list(reversed(order))
    pos = [0]

    def go(lo, hi):
        if lo > hi:
            return None
        v = seq[pos[0]]; pos[0] += 1
        n = N(v)
        if from_pre:
            n.left = go(lo, idx[v] - 1); n.right = go(idx[v] + 1, hi)
        else:
            n.right = go(idx[v] + 1, hi); n.left = go(lo, idx[v] - 1)
        return n
    return go(0, len(ino) - 1)


@T("lc117", [[1, 2, 3, 4, 5, None, 7]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    nx = {}
    r("Walk each level through next pointers", "While walking level k, wire up level k + 1", label={})
    head = root
    while head:
        cur, dummy = head, N(0)
        tail = dummy
        while cur:
            for ch in (cur.left, cur.right):
                if ch:
                    if tail is not dummy:
                        nx[tail.val] = "→%d" % ch.val
                        r("%d.next = %d" % (tail.val, ch.val), "Children of level nodes are linked left to right", label=dict(nx), hl=[tail.val, ch.val])
                    tail.next = ch; tail = ch
            cur = cur.next
        if tail is not dummy:
            nx[tail.val] = "→∅"
            r("%d is last on its level: next = None" % tail.val, "Move down to the level that starts at %d" % dummy.next.val, label=dict(nx), hl=[tail.val])
        head = dummy.next
    nx[root.val] = "→∅"
    out, h = [], root
    while h:
        c, nxt = h, None
        while c:
            out.append(c.val)
            nxt = nxt or c.left or c.right
            c = c.next
        out.append("#")
        h = nxt
    r("Every level is a linked list", "Serialised: " + " ".join(map(str, out)), label=dict(nx))
    return r, out


@T("lc114", [[1, 2, 5, 3, 4, None, 6]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    r("Flatten into preorder along right pointers", "For a node with a left subtree: splice it in", tree_after=ser(root))
    cur = root
    while cur:
        if cur.left:
            p = cur.left
            while p.right:
                p = p.right
            r("%d has a left subtree" % cur.val, "Its rightmost node %d will point to %s" % (p.val, cur.right.val if cur.right else "∅"),
              tree_after=ser(root), hl=[cur.val, p.val])
            p.right = cur.right
            cur.right = cur.left
            cur.left = None
            r("Move the left subtree to the right of %d" % cur.val, "Old right subtree hangs under %d" % p.val, tree_after=ser(root), hl=[cur.val])
        else:
            r("%d has no left child: step right" % cur.val, "Nothing to splice", tree_after=ser(root), hl=[cur.val])
        cur = cur.right
    out = ser(root)
    r("A right-leaning chain in preorder", " → ".join(str(x) for x in out if x is not None), tree_after=out, ok=[x for x in out if x is not None])
    return r, out


@T("lc112", [[5, 4, 8, 11, None, 13, 4, 7, 2, None, None, None, 1], 22])
def _(t, target):
    root = build(t)
    r = Rec("tree", tree=t)
    rem = {}
    path = []
    r("Subtract each value on the way down", "A leaf with 0 remaining means a path sums to %d" % target, label={})

    def go(n, left):
        if not n:
            return False
        left -= n.val
        rem[n.val] = "need %d" % left
        path.append(n.val)
        leaf = not n.left and not n.right
        if leaf and left == 0:
            r("Leaf %d: remaining 0" % n.val, "Path %s sums to %d → true" % (" + ".join(map(str, path)), target), label=dict(rem), ok=path[:])
            return True
        r(("Leaf %d: remaining %d, not 0" if leaf else "At %d: still need %d") % (n.val, left), "Path so far " + L(path),
          label=dict(rem), hl=path[:], bad=[n.val] if leaf else None)
        found = go(n.left, left) or go(n.right, left)
        path.pop()
        return found
    ans = go(root, target)
    if not ans:
        r("No root-to-leaf path works", "→ false", label=dict(rem))
    return r, ans


@T("lc129", [[4, 9, 0, 5, 1]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    num, tot = {}, [0]
    r("Carry the number down: num × 10 + digit", "Add the number at every leaf", label={})

    def go(n, cur):
        if not n:
            return
        cur = cur * 10 + n.val
        num[n.val] = str(cur)
        if not n.left and not n.right:
            tot[0] += cur
            r("Leaf %d: number %d" % (n.val, cur), "Total so far %d" % tot[0], label=dict(num), ok=[n.val])
            return
        r("At %d: number so far %d" % (n.val, cur), "Pass %d down to the children" % cur, label=dict(num), hl=[n.val])
        go(n.left, cur); go(n.right, cur)
    go(root, 0)
    r("Sum of all root-to-leaf numbers: %d" % tot[0], "Each leaf contributed its full number", label=dict(num))
    return r, tot[0]


@T("lc124", [[-10, 9, 20, None, None, 15, 7]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    g, best = {}, [float("-inf")]
    r("gain(node) = val + max(0, best child gain)", "A path may bend at one node: val + left gain + right gain", label={})

    def go(n):
        if not n:
            return 0
        a, b = max(go(n.left), 0), max(go(n.right), 0)
        through = n.val + a + b
        best[0] = max(best[0], through)
        g[n.val] = "gain %d" % (n.val + max(a, b))
        r("%d: bend here = %d + %d + %d = %d" % (n.val, a, n.val, b, through), "Best %d · return gain %d upward" % (best[0], n.val + max(a, b)),
          label=dict(g), hl=[n.val])
        return n.val + max(a, b)
    go(root)
    r("Maximum path sum: %d" % best[0], "15 → 20 → 7 bends at 20" if best[0] == 42 else "Best bend found above", label=dict(g))
    return r, best[0]


@T("lc173", {"ops": ["BSTIterator", "next", "next", "hasNext", "next", "hasNext", "next", "hasNext", "next", "hasNext"],
             "args": [[[7, 3, 15, None, None, 9, 20]], [], [], [], [], [], [], [], [], []]})
def _(spec):
    t = spec["args"][0][0]
    root = build(t)
    r = Rec("tree", tree=t)
    st, out, done = [], [None], []

    def push_left(n):
        while n:
            st.append(n); n = n.left
    push_left(root)
    r("Stack holds the path of left children", "Stack: " + L([n.val for n in st]), hl=[n.val for n in st])
    for op in spec["ops"][1:]:
        if op == "next":
            n = st.pop()
            push_left(n.right)
            out.append(n.val); done.append(n.val)
            r("next() = %d" % n.val, "Pop it; push the left path of its right child · stack " + L([x.val for x in st]),
              ok=done[:], hl=[x.val for x in st])
        else:
            out.append(bool(st))
            r("hasNext() = %s" % str(bool(st)).lower(), "The stack is %s" % ("not empty" if st else "empty"), ok=done[:], hl=[x.val for x in st])
    r("In-order, O(h) memory", "Outputs: " + ", ".join("null" if x is None else str(x).lower() for x in out), ok=done)
    return r, out


@T("lc222", [[1, 2, 3, 4, 5, 6]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    cnt = {}
    r("Compare the leftmost and rightmost depth", "Equal → perfect subtree: 2^h − 1 nodes without visiting them", label={})

    def go(n):
        if not n:
            return 0
        lh, x = 0, n
        while x:
            lh += 1; x = x.left
        rh, x = 0, n
        while x:
            rh += 1; x = x.right
        if lh == rh:
            c = 2 ** lh - 1
            cnt[n.val] = str(c)
            r("%d: heights %d = %d → %d nodes" % (n.val, lh, rh, c), "Perfect subtree, counted by formula", label=dict(cnt), ok=[n.val])
            return c
        r("%d: heights %d ≠ %d" % (n.val, lh, rh), "Not perfect: count 1 + left + right", label=dict(cnt), hl=[n.val])
        c = 1 + go(n.left) + go(n.right)
        cnt[n.val] = str(c)
        r("%d: 1 + children = %d nodes" % (n.val, c), "Return %d upward" % c, label=dict(cnt), hl=[n.val])
        return c
    ans = go(root)
    r("%d nodes" % ans, "O(log² n) instead of visiting all", label=dict(cnt))
    return r, ans


@T("lc236", [[3, 5, 1, 6, 2, 0, 8, None, None, 7, 4], 6, 4])
def _(t, p, q):
    root = build(t)
    r = Rec("tree", tree=t)
    ret = {}
    r("Post-order: each node reports p, q, or the answer", "Looking for %d and %d" % (p, q), label={}, hl=[p, q])
    ans = [None]

    def go(n):
        if not n:
            return None
        if n.val in (p, q):
            ret[n.val] = "found %d" % n.val
            r("%d is one of the targets" % n.val, "Return it upward; no need to look below", label=dict(ret), ok=[n.val])
            return n
        a, b = go(n.left), go(n.right)
        if a and b:
            ret[n.val] = "LCA"
            ans[0] = n.val
            r("%d gets one target from each side" % n.val, "%d is the lowest common ancestor" % n.val, label=dict(ret), ok=[n.val])
            return n
        res = a or b
        ret[n.val] = ("pass %d" % res.val) if res else "none"
        r("%d: passes up %s" % (n.val, res.val if res else "nothing"), "Only one side (or neither) contained a target", label=dict(ret), hl=[n.val])
        return res
    res = go(root)
    r("LCA(%d, %d) = %d" % (p, q, res.val), "The deepest node with both below it", label=dict(ret), ok=[res.val])
    return r, res.val


def _levels(t):
    root = build(t)
    lv, q = [], [root] if root else []
    while q:
        lv.append(q)
        q = [c for n in q for c in (n.left, n.right) if c]
    return lv


@T("lc199", [[1, 2, 3, None, 5, None, 4]])
def _(t):
    r = Rec("tree", tree=t)
    out = []
    r("BFS level by level", "The last node of each level is visible from the right")
    for d, lv in enumerate(_levels(t)):
        out.append(lv[-1].val)
        r("Level %d: %s → see %d" % (d, L([n.val for n in lv]), lv[-1].val), "Right side view so far " + L(out), hl=[n.val for n in lv], ok=out[:])
    r("Right side view: " + L(out), "One value per level", ok=out)
    return r, out


@T("lc637", [[3, 9, 20, None, None, 15, 7]])
def _(t):
    r = Rec("tree", tree=t)
    out = []
    r("BFS level by level", "Average = sum of the level / number of nodes")
    for d, lv in enumerate(_levels(t)):
        v = [n.val for n in lv]
        out.append(sum(v) / len(v))
        r("Level %d: %s → %s" % (d, L(v), out[-1]), "%d / %d" % (sum(v), len(v)), hl=v)
    r("Averages: " + L(out), "One number per level", ok=[])
    return r, out


@T("lc102", [[3, 9, 20, None, None, 15, 7]])
def _(t):
    r = Rec("tree", tree=t)
    out, seen = [], []
    r("Queue the root; take one whole level per round", "The queue's length at the start of a round = that level's size")
    for d, lv in enumerate(_levels(t)):
        v = [n.val for n in lv]
        out.append(v); seen += v
        kids = [c.val for n in lv for c in (n.left, n.right) if c]
        r("Level %d: %s" % (d, L(v)), "Queue their children next: " + (L(kids) if kids else "none"), hl=v, ok=seen[:])
    r("Level order: " + " ".join(L(x) for x in out), "Every node visited once", ok=seen)
    return r, out


@T("lc103", [[3, 9, 20, None, None, 15, 7]])
def _(t):
    r = Rec("tree", tree=t)
    out, seen = [], []
    r("Level order, flipping direction every level", "Even levels left → right, odd levels right → left")
    for d, lv in enumerate(_levels(t)):
        v = [n.val for n in lv]
        if d % 2:
            v = v[::-1]
        out.append(v); seen += v
        r("Level %d %s: %s" % (d, "right → left" if d % 2 else "left → right", L(v)), "Result so far " + " ".join(L(x) for x in out), hl=v, ok=seen[:])
    r("Zigzag: " + " ".join(L(x) for x in out), "Same BFS, alternate reading order", ok=seen)
    return r, out


def _inorder(n, acc):
    if n:
        _inorder(n.left, acc); acc.append(n.val); _inorder(n.right, acc)
    return acc


@T("lc530", [[4, 2, 6, 1, 3]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    seq = _inorder(root, [])
    best, prev, seen = float("inf"), None, []
    r("In-order visits a BST in sorted order", "So the minimum gap is between neighbours in that order")
    for v in seq:
        if prev is not None:
            best = min(best, v - prev)
            r("Visit %d: gap to %d is %d" % (v, prev, v - prev), "Minimum so far %d" % best, ok=seen[:], hl=[prev, v])
        else:
            r("Visit %d (smallest)" % v, "No previous value yet", hl=[v])
        seen.append(v); prev = v
    r("Minimum difference: %d" % best, "Sorted order: " + L(seq), ok=seen)
    return r, best


@T("lc230", [[5, 3, 6, 2, 4, None, None, 1], 3])
def _(t, k):
    root = build(t)
    r = Rec("tree", tree=t)
    seen, lb = [], {}
    r("In-order counts values from the smallest", "Stop at the %d-th" % k, label={})
    st, n = [], root
    while st or n:
        while n:
            st.append(n); n = n.left
        n = st.pop()
        seen.append(n.val); lb[n.val] = "#%d" % len(seen)
        if len(seen) == k:
            r("Visit %d: number %d → answer" % (n.val, k), "The %d-th smallest value is %d" % (k, n.val), label=dict(lb), ok=[n.val])
            return r, n.val
        r("Visit %d: number %d" % (n.val, len(seen)), "Still fewer than %d values" % k, label=dict(lb), hl=[n.val])
        n = n.right
    return r, None


@T("lc98", [[5, 4, 6, None, None, 3, 7]])
def _(t):
    root = build(t)
    r = Rec("tree", tree=t)
    rng, ok = {}, []
    r("Every node must lie inside a range", "Going left lowers the upper bound; going right raises the lower bound", label={})
    fmt = lambda x: "−∞" if x == float("-inf") else "∞" if x == float("inf") else str(x)

    def go(n, lo, hi):
        if not n:
            return True
        rng[n.val] = "(%s, %s)" % (fmt(lo), fmt(hi))
        if not lo < n.val < hi:
            r("%d is outside (%s, %s)" % (n.val, fmt(lo), fmt(hi)), "→ not a valid BST", label=dict(rng), bad=[n.val], ok=ok[:])
            return False
        ok.append(n.val)
        r("%d fits (%s, %s)" % (n.val, fmt(lo), fmt(hi)), "Left child range (%s, %d), right child range (%d, %s)" % (fmt(lo), n.val, n.val, fmt(hi)),
          label=dict(rng), ok=ok[:])
        return go(n.left, lo, n.val) and go(n.right, n.val, hi)
    ans = go(root, float("-inf"), float("inf"))
    if ans:
        r("All nodes within range: valid", "→ true", label=dict(rng), ok=ok)
    return r, ans
