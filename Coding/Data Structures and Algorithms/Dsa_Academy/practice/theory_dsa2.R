# practice/theory_dsa2.R — Maths & Theory pages (part 2): trees, heaps, graphs, advanced structures, range queries,
# sorting, recursion, dynamic programming, greedy, bits, randomised algorithms, system design, data-structure design.

THEORY$trees <- th_spec(
  idea = r"-(A binary tree's cost is set by its height \(h\): every root-to-leaf operation is \(O(h)\). A balanced tree keeps \(h = \Theta(\log n)\); a degenerate one is a linked list with \(h = n - 1\). The BST property (left < node < right) turns search into binary search on a linked structure, and in-order traversal reads the keys sorted.)-",
  formulas = list(
    th_f("Height bounds", r"-(\lceil \log_2(n+1) \rceil - 1 \;\le\; h \;\le\; n - 1)-", "A perfect tree of height \\(h\\) holds \\(2^{h+1} - 1\\) nodes."),
    th_f("AVL height", r"-(N(h) = N(h-1) + N(h-2) + 1 \ge F_{h+3} - 1 \Rightarrow h < 1.4405 \log_2(n+2))-", "The sparsest AVL trees are Fibonacci trees."),
    th_f("Red–black height", r"-(h \le 2 \log_2(n + 1))-", "Every root-to-leaf path has the same number of black nodes and no two reds in a row."),
    th_f("Random BST depth", r"-(\mathbb{E}[\text{depth}] = 2\ln n + O(1) \approx 1.39 \log_2 n,\qquad \mathbb{E}[h] \approx 4.311 \ln n)-", "Inserting keys in random order gives a well-balanced tree on average."),
    th_f("Number of binary tree shapes", r"-(C_n = \frac{1}{n+1}\binom{2n}{n})-", "Unique BSTs with keys \\(1..n\\) (Catalan numbers)."),
    th_f("Tree DP (diameter)", r"-(\text{depth}(v) = 1 + \max(\text{depth}(L), \text{depth}(R)),\quad \text{diam} = \max_v \big(\text{depth}(L_v) + \text{depth}(R_v)\big))-")),
  derive = list(
    th_d("Why balanced means logarithmic", r"-(Level \(k\) holds at most \(2^k\) nodes, so a tree of height \(h\) has \(n \le 2^{h+1} - 1\) nodes. Solving for \(h\) gives \(h \ge \log_2(n+1) - 1\): you cannot do better than \(\log n\), and balancing schemes guarantee within a constant of it.)-", r"-(n \le \sum_{k=0}^{h} 2^k = 2^{h+1} - 1)-"),
    th_d("Traversals visit each node once", r"-(Pre-, in- and post-order DFS and level-order BFS all do \(O(1)\) work per node and per edge: \(O(n)\) time. DFS uses \(O(h)\) stack; BFS uses \(O(w)\) queue, where \(w\) is the widest level (up to \(n/2\) in a perfect tree).)-"),
    th_d("BST validity needs bounds, not neighbours", r"-(Checking only \(L < v < R\) at each node is wrong: a deep left descendant could exceed an ancestor. Pass an interval \((lo, hi)\) down: the left child gets \((lo, v)\), the right \((v, hi)\). In-order traversal strictly increasing is the equivalent test.)-")),
  cost = list(
    th_c("Search / insert / delete in a BST", r"-(\(O(h)\): \(O(\log n)\) balanced, \(O(n)\) worst)-", r"-(\(O(1)\) iterative)-", "follow one path"),
    th_c("Traversal (DFS / BFS)", r"-(\(O(n)\))-", r"-(\(O(h)\) / \(O(w)\))-", "stack depth or queue width"),
    th_c("Lowest common ancestor (BST / general)", r"-(\(O(h)\) / \(O(n)\))-", r"-(\(O(h)\))-", "binary lifting: \\(O(\\log n)\\) per query after \\(O(n\\log n)\\)"),
    th_c("Build from sorted array", r"-(\(O(n)\))-", r"-(\(O(\log n)\) stack)-", "middle element as root"),
    th_c("Node memory (pointer tree)", "—", r"-(\(n(s + 2p)\), \(\approx 3\times\) an array)-", "two child pointers per node")),
  theory = list(
    th_s("Rotations preserve order", r"-(A rotation changes the shape but keeps the in-order sequence, so it never breaks the BST property. AVL and red–black trees use \(O(1)\) rotations per update to restore balance: \(O(\log n)\) guaranteed.)-"),
    th_s("B-trees for disks", r"-(With branching factor \(B\) the height is \(\log_B n\). For \(n = 10^9\) and \(B = 1000\) that is 3 levels, i.e. 3 disk reads, which is why databases index with B+ trees.)-"),
    th_s("Lower bound for BSTs", r"-(Any comparison-based dictionary needs \(\Omega(\log n)\) per search in the worst case (the decision-tree argument), so balanced BSTs are optimal; hash tables beat them only by giving up order.)-")),
  widget = th_w("height of balanced, random and degenerate trees",
    inputs = list(th_i("logn", "keys n = 10<sup>x</sup>", 6, 1, 9, 0.5)),
    out = function(v) { n <- 10^v$logn
      c("perfectly balanced" = th_fmt(ceiling(log2(n + 1)) - 1), "AVL worst" = th_fmt(floor(1.4405 * log2(n + 2))), "red–black worst" = th_fmt(floor(2 * log2(n + 1))),
        "random BST (expected height)" = th_fmt(round(4.311 * log(n))), "B-tree, B = 256" = th_fmt(ceiling(log(n, 256))), "degenerate (sorted inserts)" = th_fmt(n - 1)) },
    plot = function(v) { x <- 10^seq(1, 9, length.out = 40); list(x = x, series = list("balanced log₂ n" = log2(x), "AVL bound" = 1.4405 * log2(x + 2), "red–black bound" = 2 * log2(x + 1), "random BST" = 4.311 * log(x)), xlab = "n", ylab = "height", logx = TRUE, mark = 10^v$logn) }),
  example = r"-(<b>Insert 1, 2, 3, 4, 5 in order</b> into a plain BST: a chain of height 4. An AVL tree rebalances after 3 (rotate left) and after 5, ending with root 2 or 4 and height 2 = \(\lfloor\log_2 5\rfloor\).)-")

THEORY$heaps <- th_spec(
  idea = r"-(A binary heap is a complete binary tree stored in an array where every parent is no larger than its children (min-heap). The minimum is always at index 0; insert and pop repair the order along one root-to-leaf path, so they cost \(O(\log n)\). Building a heap from \(n\) items is only \(O(n)\), because most nodes sit near the bottom.)-",
  formulas = list(
    th_f("Array layout", r"-(\text{parent}(i) = \lfloor (i-1)/2 \rfloor,\quad \text{left}(i) = 2i+1,\quad \text{right}(i) = 2i+2)-", "No pointers: a heap of \\(n\\) items uses exactly \\(n\\) slots."),
    th_f("Heap property", r"-(A[\text{parent}(i)] \le A[i] \quad \forall i > 0)-"),
    th_f("Build-heap is linear", r"-(\sum_{h=0}^{\lfloor \log_2 n \rfloor} \left\lceil \frac{n}{2^{h+1}} \right\rceil O(h) = O\Big(n \sum_{h \ge 0} \frac{h}{2^h}\Big) = O(2n) = O(n))-"),
    th_f("Top-k with a size-k heap", r"-(T = O(n \log k),\quad M = O(k))-", "Better than sorting (\\(n\\log n\\)) when \\(k \\ll n\\)."),
    th_f("Two-heap median", r"-(|\text{lo}| - |\text{hi}| \in \{0, 1\},\quad \max(\text{lo}) \le \min(\text{hi}) \Rightarrow \text{median} = \max(\text{lo}) \text{ or mean})-"),
    th_f("Heapsort", r"-(T = O(n) + n \cdot O(\log n) = O(n \log n),\quad M = O(1))-", "In place but not stable, and cache-unfriendly.")),
  derive = list(
    th_d("Sift-up and sift-down are one path long", r"-(A complete tree with \(n\) nodes has height \(\lfloor \log_2 n \rfloor\). Push appends at the end and swaps upward while smaller than the parent; pop moves the last item to the root and swaps downward with the smaller child. Each swap moves one level: at most \(\log_2 n\) swaps.)-"),
    th_d("Why build-heap is O(n), not O(n log n)", r"-(Sift down from the last parent to the root. A node at height \(h\) costs at most \(h\) swaps, and there are at most \(\lceil n/2^{h+1}\rceil\) such nodes. The sum \(\sum h/2^h = 2\), so the total is at most \(2n\) swaps.)-", r"-(\sum_{h \ge 0} h x^h = \frac{x}{(1-x)^2} \Big|_{x = 1/2} = 2)-"),
    th_d("Top-k keeps the k largest with a min-heap", r"-(Keep a min-heap of size \(k\). A new item larger than the heap's minimum replaces it. Invariant: the heap holds the \(k\) largest items seen so far, and its root is the \(k\)-th largest.)-")),
  cost = list(
    th_c("Peek min", r"-(\(O(1)\))-", r"-(\(O(n)\) total)-", "index 0"),
    th_c("Push / pop", r"-(\(O(\log n)\))-", r"-(\(O(1)\) extra)-", "one path"),
    th_c("Build from n items (heapify)", r"-(\(O(n)\))-", r"-(in place)-", "most nodes are near the leaves"),
    th_c("Decrease-key (binary / Fibonacci heap)", r"-(\(O(\log n)\) / \(O(1)\) amortised)-", r"-(\(O(n)\))-", "Dijkstra uses lazy deletion instead"),
    th_c("Merge k sorted lists", r"-(\(O(N \log k)\))-", r"-(\(O(k)\))-", "\\(N\\) items in total"),
    th_c("Top-k / k-th largest", r"-(\(O(n\log k)\); quickselect \(O(n)\) expected)-", r"-(\(O(k)\) / \(O(1)\))-", "")),
  theory = list(
    th_s("Lower bound", r"-(A heap can sort (push all, pop all), so push + pop cannot both be \(o(\log n)\) for comparison-based heaps: otherwise sorting would beat \(\Omega(n\log n)\).)-"),
    th_s("d-ary heaps", r"-(With \(d\) children per node the height is \(\log_d n\): pushes get cheaper (\(\log_d n\)), pops cost \(d\log_d n\). Dijkstra on dense graphs is fastest with \(d \approx E/V\).)-"),
    th_s("Priority queues in systems", r"-(Schedulers, timers, event simulation and the A* frontier are all priority queues. Python's <code>heapq</code> is a min-heap on a list; push \((-x)\) for a max-heap.)-")),
  widget = th_w("top-k: heap versus full sort",
    inputs = list(th_i("logn", "items n = 10<sup>x</sup>", 7, 2, 9, 0.5), th_i("logk", "k = 10<sup>y</sup>", 2, 0, 6, 0.5)),
    out = function(v) { n <- 10^v$logn; k <- min(10^v$logk, n)
      c("sort all: n log₂ n" = th_fmt(n * log2(n)), "heap of k: n log₂ k" = th_fmt(n * max(1, log2(k))), "speed-up" = sprintf("%s×", th_fmt(log2(n) / max(1, log2(k)))), "heap memory (8-B items)" = th_bytes(8 * k), "build-heap swaps ≤ 2n" = th_fmt(2 * n)) },
    plot = function(v) { n <- 10^v$logn; k <- 10^seq(0, v$logn, length.out = 40); list(x = k, series = list("heap top-k n log k" = n * pmax(1, log2(k)), "sort n log n" = rep(n * log2(n), 40), "quickselect ≈ 2n (expected)" = rep(2 * n, 40)), xlab = "k", ylab = "comparisons", logx = TRUE, logy = TRUE, mark = 10^v$logk) }),
  example = r"-(<b>Heapify [5, 3, 8, 1, 2]:</b> sift down index 1 (3 \(\to\) swap with 1: [5, 1, 8, 3, 2]), then index 0 (5 \(\to\) swap with 1, then with 2: [1, 2, 8, 3, 5]). Three swaps, below the \(2n = 10\) bound.)-")

THEORY$graphs <- th_spec(
  idea = r"-(A graph \(G = (V, E)\) is the most general structure: nodes and relations. BFS and DFS visit everything in \(O(V + E)\); shortest paths, spanning trees and orderings all build on them by changing what is stored and in what order nodes are expanded. The representation (adjacency list versus matrix) decides memory and the speed of edge queries.)-",
  formulas = list(
    th_f("Handshake lemma", r"-(\sum_{v \in V} \deg(v) = 2|E|)-", "So an adjacency list for an undirected graph stores \\(2E\\) entries."),
    th_f("Edge counts", r"-(|E| \le \binom{V}{2} = \frac{V(V-1)}{2},\qquad \text{tree: } |E| = V - 1)-", "Sparse: \\(E = O(V)\\); dense: \\(E = \\Theta(V^2)\\)."),
    th_f("Relaxation (Bellman equation)", r"-(d(v) \leftarrow \min\big(d(v),\ d(u) + w(u, v)\big),\qquad d^*(v) = \min_{(u,v) \in E} d^*(u) + w(u,v))-"),
    th_f("Dijkstra with a binary heap", r"-(T = O\big((V + E)\log V\big);\quad \text{Fibonacci heap: } O(E + V\log V))-", "Requires non-negative weights."),
    th_f("Bellman–Ford", r"-(V - 1 \text{ rounds of relaxing all } E \text{ edges} \Rightarrow O(VE);\ \text{a change in round } V \Rightarrow \text{negative cycle})-"),
    th_f("Cut property (MST)", r"-(\forall\, S \subset V: \text{ the lightest edge crossing } (S, V\setminus S) \text{ is in some MST})-", "Justifies both Kruskal and Prim.")),
  derive = list(
    th_d("Why BFS gives shortest paths in unweighted graphs", r"-(BFS processes nodes in order of distance: all nodes at distance \(k\) leave the queue before any at \(k+1\). The first time a node is discovered is therefore along a shortest path. Each node enters the queue once and each edge is checked once or twice: \(O(V+E)\).)-"),
    th_d("Why Dijkstra's greedy choice is safe", r"-(When the unvisited node \(u\) with the smallest tentative distance is popped, any other path to \(u\) must leave the visited set through some node with distance \(\ge d(u)\), and non-negative edges cannot make it shorter. So \(d(u)\) is final.)-"),
    th_d("Topological order exists iff there is no cycle", r"-(Kahn's algorithm repeatedly removes a node of in-degree 0. A DAG always has one (follow edges backwards; without a cycle you must stop). If nodes remain and none has in-degree 0, they contain a cycle. \(O(V+E)\).)-"),
    th_d("Bellman–Ford needs V − 1 rounds", r"-(A shortest path without cycles has at most \(V-1\) edges. After round \(k\), \(d(v)\) is at most the best path using \(\le k\) edges (induction on \(k\)). So \(V-1\) rounds suffice; that is also why limiting rounds to \(k+1\) solves 'at most \(k\) stops'.)-")),
  cost = list(
    th_c("Adjacency list / matrix memory", "—", r"-(\(O(V + E)\) / \(O(V^2)\))-", "matrix: \\(O(1)\\) edge test"),
    th_c("BFS / DFS / connected components", r"-(\(O(V + E)\))-", r"-(\(O(V)\))-", "visited set + queue/stack"),
    th_c("Topological sort (Kahn / DFS)", r"-(\(O(V + E)\))-", r"-(\(O(V)\))-", "in-degrees or post-order"),
    th_c("Dijkstra (binary heap)", r"-(\(O((V+E)\log V)\))-", r"-(\(O(V + E)\))-", "array version \\(O(V^2)\\) for dense graphs"),
    th_c("Bellman–Ford", r"-(\(O(VE)\))-", r"-(\(O(V)\))-", "handles negative edges"),
    th_c("Floyd–Warshall (all pairs)", r"-(\(O(V^3)\))-", r"-(\(O(V^2)\))-", "\\(d_{ij} \\leftarrow \\min(d_{ij}, d_{ik} + d_{kj})\\)"),
    th_c("Kruskal / Prim MST", r"-(\(O(E\log E)\) / \(O(E\log V)\))-", r"-(\(O(V+E)\))-", "Kruskal needs union-find")),
  theory = list(
    th_s("Choosing a shortest-path algorithm", r"-(Unweighted: BFS. Weights 0/1: 0-1 BFS with a deque, \(O(V+E)\). Non-negative: Dijkstra. Negative edges: Bellman–Ford (or SPFA). All pairs on small graphs: Floyd–Warshall. A grid with a good heuristic: A*, which expands no more nodes than Dijkstra when the heuristic is consistent.)-"),
    th_s("Strongly connected components", r"-(Tarjan's algorithm (1972) finds all SCCs in one DFS using discovery times and low-links, \(O(V+E)\). Bridges and articulation points come from the same low-link values: edge \((u,v)\) is a bridge iff \(\text{low}(v) > \text{disc}(u)\).)-"),
    th_s("Hardness boundary", r"-(Shortest path is easy; longest simple path, Hamiltonian cycle and travelling salesman are NP-hard. Held–Karp DP solves TSP in \(O(2^V V^2)\), feasible only for \(V \le 20\) or so.)-")),
  widget = th_w("graph representation and algorithm cost",
    inputs = list(th_i("logv", "vertices V = 10<sup>x</sup>", 5, 1, 7, 0.5), th_i("deg", "average degree", 10, 1, 1000, 1)),
    out = function(v) { V <- 10^v$logv; E <- min(V * v$deg / 2, V * (V - 1) / 2)
      c("edges E" = th_fmt(E), "adjacency list (8-B ids)" = th_bytes(8 * (V + 2 * E)), "adjacency matrix (1 bit)" = th_bytes(V * V / 8), "BFS steps V + 2E" = th_fmt(V + 2 * E),
        "Dijkstra (V+E) log₂ V" = th_fmt((V + E) * log2(V)), "Dijkstra array V²" = th_fmt(V^2), "Bellman–Ford V·E" = th_fmt(V * E)) },
    plot = function(v) { V <- 10^v$logv; d <- 10^seq(0, log10(max(2, V - 1)), length.out = 40); E <- V * d / 2; list(x = d, series = list("Dijkstra heap" = (V + E) * log2(V), "Dijkstra array" = rep(V^2, 40), "BFS" = V + 2 * E), xlab = "average degree", ylab = "operations", logx = TRUE, logy = TRUE, mark = v$deg) },
    note = "The heap version wins on sparse graphs; the array version only when the graph is nearly complete."),
  example = r"-(<b>Dijkstra</b> from A on A\(\to\)B (4), A\(\to\)C (1), C\(\to\)B (2), B\(\to\)D (1): pop A (0), relax B = 4, C = 1; pop C (1), relax B = 3; pop B (3), relax D = 4; pop D. Final distances A 0, C 1, B 3, D 4.)-")

THEORY$advanced <- th_spec(
  idea = r"-(Two structures that turn repeated work into near-constant work. A trie shares prefixes, so a lookup costs the length of the word, not the number of words. Union-Find keeps disjoint sets as trees; with union by rank and path compression, each operation costs the inverse Ackermann function \(\alpha(n)\), which is at most 4 for any input that fits in the universe.)-",
  formulas = list(
    th_f("Trie operation cost", r"-(T(\text{insert}, \text{search}, \text{startsWith}) = O(L),\qquad \text{nodes} \le \sum_{w} |w|)-", "\\(L\\) is the word length, independent of how many words are stored."),
    th_f("Trie memory", r"-(M = O\big(\text{nodes} \cdot \sigma\big) \text{ with arrays},\quad O(\text{nodes}) \text{ with hash maps})-", "\\(\\sigma = 26\\) for lowercase letters; 26 pointers per node is 208 bytes."),
    th_f("Union by rank height", r"-(\text{a root of rank } r \text{ has} \ge 2^r \text{ nodes} \Rightarrow \text{rank} \le \log_2 n)-"),
    th_f("Tarjan's bound", r"-(m \text{ operations on } n \text{ elements: } O\big(m\,\alpha(m, n)\big),\qquad \alpha(n) \le 4 \text{ for } n < 2^{2^{2^{16}}})-"),
    th_f("Components count", r"-(\#\text{components} = n - \#\{\text{successful unions}\})-"),
    th_f("Kruskal with union-find", r"-(T = O(E \log E) + O(E\,\alpha(V)))-", "Sorting dominates.")),
  derive = list(
    th_d("Why union by rank alone gives O(log n)", r"-(A tree's rank increases only when two trees of equal rank \(r\) join, giving rank \(r+1\) with at least \(2^r + 2^r = 2^{r+1}\) nodes. So rank \(\le \log_2 n\), and find walks at most that many parents.)-", r"-(|T_{r+1}| \ge 2\,|T_r| \ge 2^{r+1})-"),
    th_d("Path compression flattens trees", r"-(During find, point every node on the path straight at the root. Later finds on those nodes take one step. Combined with union by rank, Tarjan (1975) proved the amortised cost per operation is \(\Theta(\alpha(n))\), and that this is optimal for pointer machines.)-"),
    th_d("Tries answer prefix queries for free", r"-(Every node is a prefix. Searching for a prefix ends at its node; the words below it are exactly the words with that prefix. Counting them takes \(O(1)\) if each node stores a count, updated on insert along the path.)-")),
  cost = list(
    th_c("Trie insert / search", r"-(\(O(L)\))-", r"-(\(O(L)\) new nodes)-", "one node per new character"),
    th_c("Hash set of words (comparison)", r"-(\(O(L)\) to hash)-", r"-(\(O(\sum |w|)\))-", "no prefix queries"),
    th_c("Word Search II (trie + DFS)", r"-(\(O(mn\,4^L)\) worst)-", r"-(\(O(\sum |w|)\))-", "prunes branches with no prefix"),
    th_c("Union-Find find / union", r"-(\(O(\alpha(n))\) amortised)-", r"-(\(O(n)\))-", "parent and rank arrays"),
    th_c("Union-Find without either trick", r"-(\(O(n)\) worst per find)-", r"-(\(O(n)\))-", "chains can form"),
    th_c("Connected components (UF vs DFS)", r"-(\(O((V+E)\alpha)\) / \(O(V+E)\))-", r"-(\(O(V)\))-", "UF works online as edges arrive")),
  theory = list(
    th_s("The Ackermann function", r"-(\(A(0, n) = n + 1\), \(A(m, 0) = A(m-1, 1)\), \(A(m, n) = A(m-1, A(m, n-1))\). It grows faster than any primitive recursive function; \(\alpha\) is its inverse, so it grows slower than \(\log^* n\) (the number of times you take \(\log_2\) to reach 1).)-"),
    th_s("Compressed tries", r"-(A radix (Patricia) tree merges chains of single-child nodes, bounding the node count by \(2k\) for \(k\) words. Suffix trees index every suffix of a text in \(O(n)\) space and answer substring queries in \(O(m)\).)-"),
    th_s("Offline versus online", r"-(Union-Find handles edge insertions only. Deletions need offline tricks (process in reverse) or dynamic-connectivity structures with polylogarithmic cost.)-")),
  widget = th_w("union-find tree height with and without the tricks",
    inputs = list(th_i("logn", "elements n = 10<sup>x</sup>", 6, 1, 9, 0.5), th_i("L", "average word length (trie)", 8, 2, 30, 1), th_i("logw", "words = 10<sup>y</sup>", 5, 2, 8, 0.5)),
    out = function(v) { n <- 10^v$logn; lstar <- function(x) { k <- 0; while (x > 1) { x <- log2(x); k <- k + 1 }; k }
      W <- 10^v$logw
      c("naive worst find" = th_fmt(n - 1), "union by rank: ≤ log₂ n" = th_fmt(floor(log2(n))), "log* n" = as.character(lstar(n)), "α(n)" = "≤ 4",
        "trie nodes (no sharing, worst)" = th_fmt(W * v$L), "trie memory, 26-pointer arrays" = th_bytes(W * v$L * 26 * 8)) },
    plot = function(v) { x <- 10^seq(1, 9, length.out = 40); list(x = x, series = list("naive chain n" = x, "union by rank log₂ n" = log2(x), "with compression (≈ α)" = rep(4, 40)), xlab = "n", ylab = "worst find steps", logx = TRUE, logy = TRUE, mark = 10^v$logn) }),
  example = r"-(<b>Redundant connection.</b> Edges (1,2), (1,3), (2,3): union(1,2) and union(1,3) succeed; find(2) = find(3) before union(2,3), so (2,3) closes a cycle and is the answer. Three operations, each near-constant.)-")

THEORY$rangeq <- th_spec(
  idea = r"-(Range queries ask for an aggregate (sum, min, max) over \(a[l..r]\), possibly with updates in between. Prefix sums give \(O(1)\) queries but \(O(n)\) updates; a Fenwick tree or segment tree balances both at \(O(\log n)\) by storing aggregates of power-of-two blocks; a sparse table answers idempotent queries (min, max) in \(O(1)\) on static data.)-",
  formulas = list(
    th_f("Lowest set bit", r"-(\text{lsb}(i) = i \,\&\, (-i))-", "In two's complement, \\(-i = \\lnot i + 1\\), which keeps exactly the lowest 1 bit."),
    th_f("Fenwick tree", r"-(T[i] = \sum_{k = i - \text{lsb}(i) + 1}^{i} a_k,\quad \text{prefix}(i) = \sum T[i],\ i \leftarrow i - \text{lsb}(i);\quad \text{add}: i \leftarrow i + \text{lsb}(i))-", "Both loops run at most \\(\\lfloor\\log_2 n\\rfloor + 1\\) times."),
    th_f("Segment tree size", r"-(\text{nodes} \le 2 \cdot 2^{\lceil \log_2 n \rceil} - 1 < 4n)-"),
    th_f("Sparse table", r"-(ST[k][i] = \min(a_i, \dots, a_{i + 2^k - 1}),\quad \min(l, r) = \min\big(ST[k][l],\ ST[k][r - 2^k + 1]\big),\ k = \lfloor\log_2(r - l + 1)\rfloor)-", "Overlap is fine because min is idempotent."),
    th_f("Difference array (range add)", r"-(D_l \mathrel{+}= x,\ D_{r+1} \mathrel{-}= x,\qquad a_i = \sum_{k \le i} D_k)-"),
    th_f("Square-root decomposition", r"-(\text{blocks of size } \sqrt n:\quad O(\sqrt n) \text{ per query},\ O(1) \text{ per point update})-")),
  derive = list(
    th_d("Why a Fenwick query takes log n steps", r"-(Each step \(i \leftarrow i - \text{lsb}(i)\) clears the lowest set bit of \(i\). A number below \(2^{k}\) has at most \(k\) set bits, so a prefix query takes at most \(\lceil \log_2(n+1) \rceil\) steps; the blocks it adds are disjoint and cover \([1, i]\).)-"),
    th_d("Why a segment-tree query touches O(log n) nodes", r"-(At each depth, at most two nodes are partially covered by \([l, r]\) (the ones containing \(l\) and \(r\)); fully covered nodes stop the recursion. With depth \(\lceil\log_2 n\rceil\), at most \(4\log_2 n\) nodes are visited.)-"),
    th_d("Inversions with a Fenwick tree", r"-(Walk from the right; for each value query how many smaller values have been seen (prefix sum over ranks), then add 1 at its rank. That counts pairs \(i < j\) with \(a_i > a_j\) in \(O(n\log n)\).)-")),
  cost = list(
    th_c("Prefix sums", r"-(\(O(n)\) build, \(O(1)\) query, \(O(n)\) update)-", r"-(\(O(n)\))-", "static data"),
    th_c("Fenwick tree (BIT)", r"-(\(O(n)\) build, \(O(\log n)\) query and update)-", r"-(\(n + 1\) integers)-", "sums (invertible operations)"),
    th_c("Segment tree", r"-(\(O(n)\) build, \(O(\log n)\) query and update)-", r"-(\(< 4n\))-", "any associative operation; lazy for range updates"),
    th_c("Sparse table", r"-(\(O(n\log n)\) build, \(O(1)\) query)-", r"-(\(O(n\log n)\))-", "idempotent operations, no updates"),
    th_c("Square-root decomposition", r"-(\(O(\sqrt n)\) query)-", r"-(\(O(n)\))-", "simple, flexible")),
  theory = list(
    th_s("Which operations each structure supports", r"-(Fenwick trees need an inverse (sum: subtract) to turn prefixes into ranges, so they cannot do range min directly. Segment trees need only associativity (a monoid). Sparse tables need idempotence (\(x \oplus x = x\)) as well.)-"),
    th_s("Lower bound", r"-(For dynamic prefix sums, Pătraşcu and Demaine proved \(\Omega(\log n)\) per operation in the cell-probe model: Fenwick and segment trees are optimal.)-"),
    th_s("Offline tricks", r"-(Mo's algorithm reorders range queries in blocks of \(\sqrt n\) so a sliding window answers them in \(O((n + q)\sqrt n)\) total, useful for 'distinct values in a range'.)-")),
  widget = th_w("q queries and u updates on n items",
    inputs = list(th_i("logn", "n = 10<sup>x</sup>", 5, 2, 8, 0.5), th_i("logq", "queries q = 10<sup>y</sup>", 5, 1, 8, 0.5), th_i("upd", "updates as % of operations", 50, 0, 100, 5)),
    out = function(v) { n <- 10^v$logn; ops <- 10^v$logq; u <- ops * v$upd / 100; q <- ops - u; lg <- log2(n)
      c("prefix sums" = th_fmt(n + q + u * n), "Fenwick tree" = th_fmt(n + (q + u) * lg), "segment tree" = th_fmt(2 * n + (q + u) * 2 * lg), "naive (sum each range)" = th_fmt(q * n / 2 + u), "sqrt decomposition" = th_fmt(n + q * 2 * sqrt(n) + u)) },
    plot = function(v) { n <- 10^v$logn; ops <- 10^v$logq; f <- seq(0, 1, by = 0.02); lg <- log2(n)
      list(x = 100 * f, series = list("prefix sums" = n + ops * (1 - f) + ops * f * n, "Fenwick" = rep(n + ops * lg, length(f)), "sqrt decomposition" = n + ops * (1 - f) * 2 * sqrt(n) + ops * f), xlab = "updates (%)", ylab = "operations", logy = TRUE, mark = v$upd) }),
  example = r"-(<b>Fenwick, n = 8.</b> prefix(7) adds \(T[7]\) (covers 7), \(T[6]\) (5–6), \(T[4]\) (1–4): \(7 = 111_2 \to 110_2 \to 100_2 \to 0\), three steps. add(3) updates \(T[3], T[4], T[8]\): \(3 \to 4 \to 8\).)-")

THEORY$sorting <- th_spec(
  idea = r"-(Sorting puts \(n\) items in order. Comparison sorts cannot beat \(\Theta(n\log n)\) comparisons in the worst case, and merge sort, heapsort and (expected) quicksort achieve it. Counting and radix sort escape the bound by looking at the digits of the keys. Binary search is the reason sorting pays off: once sorted, a membership query costs \(O(\log n)\).)-",
  formulas = list(
    th_f("Comparison lower bound", r"-(\text{height} \ge \log_2 n! = n\log_2 n - n\log_2 e + O(\log n))-", "Stirling's formula. For \\(n = 10^6\\): about \\(1.85\\times10^7\\) comparisons at least."),
    th_f("Merge sort recurrence", r"-(T(n) = 2T(n/2) + n - 1 \Rightarrow T(n) = n\log_2 n - n + 1 \text{ comparisons (worst, } n = 2^k))-"),
    th_f("Quicksort expected comparisons", r"-(\mathbb{E}[C_n] = 2(n+1)H_n - 4n \approx 1.386\, n\log_2 n)-", "With a random pivot; worst case \\(\\binom n2\\) when pivots are extremes."),
    th_f("Pair-compared probability", r"-(\Pr[z_i \text{ and } z_j \text{ compared}] = \frac{2}{j - i + 1})-", "The basis of the expected-value proof."),
    th_f("Counting / radix sort", r"-(T = O(n + k),\qquad \text{radix: } O\big(d\,(n + b)\big))-", "\\(k\\) = key range; \\(d\\) digits in base \\(b\\)."),
    th_f("Quickselect", r"-(\mathbb{E}[T(n)] \le n + \frac{1}{n}\sum_{k} T(\max(k, n-k)) \Rightarrow \mathbb{E}[T] \le 4n = O(n))-")),
  derive = list(
    th_d("The decision-tree argument", r"-(A comparison sort is a binary tree whose leaves are the \(n!\) possible orderings it can output. A binary tree of height \(h\) has at most \(2^h\) leaves, so \(2^h \ge n!\) and \(h \ge \log_2 n!\). Using \(n! \ge (n/2)^{n/2}\): \(h \ge \frac n2\log_2\frac n2 = \Omega(n\log n)\).)-", r"-(2^h \ge n! \Rightarrow h \ge \log_2 n! = \Theta(n \log n))-"),
    th_d("Quicksort's expectation by linearity", r"-(Let \(X_{ij} = 1\) if the \(i\)-th and \(j\)-th smallest items are compared. They are compared iff one of them is the first pivot chosen among \(z_i..z_j\): probability \(2/(j-i+1)\). Summing over pairs gives \(\sum_{i \lt j} \frac{2}{j-i+1} \le 2n H_n = O(n\log n)\).)-"),
    th_d("Stability and why it matters", r"-(A stable sort keeps equal keys in input order. Radix sort depends on it: sorting by the least significant digit first, then stably by the next, leaves the array sorted by the whole key. Python's Timsort is stable, so multi-key sorts can be done in passes.)-")),
  cost = list(
    th_c("Merge sort", r"-(\(\Theta(n\log n)\) always)-", r"-(\(O(n)\))-", "stable; good for linked lists and external sort"),
    th_c("Quicksort (random pivot)", r"-(\(O(n\log n)\) expected, \(O(n^2)\) worst)-", r"-(\(O(\log n)\) stack)-", "fastest in practice, in place"),
    th_c("Heapsort", r"-(\(O(n\log n)\))-", r"-(\(O(1)\))-", "not stable, poor cache use"),
    th_c("Timsort (Python)", r"-(\(O(n)\) on sorted runs, \(O(n\log n)\) worst)-", r"-(\(O(n)\))-", "adapts to existing order"),
    th_c("Insertion sort", r"-(\(O(n + \text{inversions})\))-", r"-(\(O(1)\))-", "best for tiny or nearly sorted input"),
    th_c("Counting / radix", r"-(\(O(n + k)\) / \(O(d(n + b))\))-", r"-(\(O(n + k)\))-", "integer keys only"),
    th_c("Binary search", r"-(\(O(\log n)\))-", r"-(\(O(1)\))-", "also 'search on the answer'")),
  theory = list(
    th_s("Inversions measure disorder", r"-(An inversion is a pair \(i < j\) with \(a_i > a_j\). Insertion sort does exactly one swap per inversion, so it is \(O(n)\) on nearly sorted data. The maximum is \(\binom n2\); merge sort counts them in \(O(n\log n)\).)-"),
    th_s("Introsort", r"-(C++'s std::sort runs quicksort but switches to heapsort when the recursion depth passes \(2\log_2 n\), guaranteeing \(O(n\log n)\) while keeping quicksort's speed.)-"),
    th_s("External sorting", r"-(When data exceeds memory \(M\) with block size \(B\), sort runs of size \(M\) and merge them \(M/B\) at a time: \(O\big(\frac{n}{B}\log_{M/B}\frac{n}{B}\big)\) disk transfers, which is optimal.)-")),
  widget = th_w("comparisons: lower bound and the main sorts",
    inputs = list(th_i("logn", "items n = 10<sup>x</sup>", 6, 1, 9, 0.5)),
    out = function(v) { n <- 10^v$logn; lb <- lgamma(n + 1) / log(2)
      c("lower bound log₂ n!" = th_fmt(lb), "merge sort ≈ n log₂ n − n" = th_fmt(n * log2(n) - n + 1), "quicksort expected 1.386 n log₂ n" = th_fmt(1.386 * n * log2(n)), "insertion sort average n²/4" = th_fmt(n^2 / 4), "binary searches after sorting" = sprintf("%d comparisons each", ceiling(log2(n + 1)))) },
    plot = function(v) { x <- 10^seq(1, 9, length.out = 40); list(x = x, series = list("log₂ n! (bound)" = lgamma(x + 1) / log(2), "merge sort" = x * log2(x) - x + 1, "quicksort expected" = 1.386 * x * log2(x), "insertion average" = x^2 / 4), xlab = "n", ylab = "comparisons", logx = TRUE, logy = TRUE, mark = 10^v$logn) }),
  example = r"-(<b>\(n = 3\):</b> \(3! = 6\) orderings, so any comparison sort needs \(\lceil\log_2 6\rceil = 3\) comparisons in the worst case. Insertion sort on [3, 1, 2] makes 3 comparisons and fixes 2 inversions.)-")

THEORY$recursion <- th_spec(
  idea = r"-(Recursion solves a problem by solving smaller copies of it. Its cost is the size of the recursion tree: branching factor \(b\) and depth \(d\) give up to \(b^d\) calls, which is why subsets cost \(2^n\) and permutations \(n!\). Backtracking explores the same tree but prunes branches that cannot lead to a solution, which changes the constant, not the worst case.)-",
  formulas = list(
    th_f("Calls in a recursion tree", r"-(\text{calls} = \sum_{k=0}^{d} b^k = \frac{b^{d+1} - 1}{b - 1} = \Theta(b^d))-"),
    th_f("Subsets and permutations", r"-(|\mathcal{P}(S)| = 2^n,\qquad n! \approx \sqrt{2\pi n}\Big(\frac{n}{e}\Big)^n,\qquad \binom{n}{k} = \frac{n!}{k!(n-k)!})-", "Generating them costs \\(\\Theta(n 2^n)\\), \\(\\Theta(n\\cdot n!)\\) and \\(\\Theta(k\\binom nk)\\)."),
    th_f("Naive Fibonacci", r"-(T(n) = T(n-1) + T(n-2) + 1 \Rightarrow T(n) = \Theta(\varphi^n),\ \varphi = \frac{1+\sqrt5}{2} \approx 1.618)-", "Memoisation collapses the tree to \\(n\\) distinct calls."),
    th_f("Space of recursion", r"-(M = O(\text{depth} \times \text{frame size}))-", "Python frames are about 0.5 KB; the default limit is 1000."),
    th_f("Fast exponentiation", r"-(x^n = \begin{cases} (x^{n/2})^2 & n \text{ even} \\ x \cdot x^{n-1} & n \text{ odd} \end{cases} \Rightarrow O(\log n) \text{ multiplications})-"),
    th_f("N-Queens search space", r"-(\text{no pruning: } \binom{n^2}{n};\quad \text{one per row: } n^n;\quad \text{one per row and column: } n!)-", "Each constraint shrinks the tree by orders of magnitude.")),
  derive = list(
    th_d("Prove it by induction", r"-(A recursive function is correct if the base case is right and, assuming the calls on smaller inputs are right, the combination is right. Termination needs a measure (size, depth) that strictly decreases on every call.)-"),
    th_d("Solve the Fibonacci recurrence", r"-(Try \(T(n) = r^n\) in \(T(n) = T(n-1) + T(n-2)\): \(r^2 = r + 1\), so \(r = \varphi\) or \(1 - \varphi\). The \(\varphi^n\) term dominates, giving exponential time; the same characteristic-equation method solves any linear recurrence.)-", r"-(r^2 - r - 1 = 0 \Rightarrow r = \frac{1 \pm \sqrt 5}{2})-"),
    th_d("Count leaves to bound backtracking", r"-(Subsets: each element is in or out, so \(2^n\) leaves, and copying each answer costs \(O(n)\): \(O(n2^n)\). Permutations: \(n\) choices, then \(n-1\), ...: \(n!\) leaves. Combination sum: the depth is at most \(\text{target}/\min(c)\).)-")),
  cost = list(
    th_c("Subsets / power set", r"-(\(O(n\,2^n)\))-", r"-(\(O(n)\) stack + output)-", "\\(n = 20\\): about 2\\(\\times 10^7\\)"),
    th_c("Permutations", r"-(\(O(n\cdot n!)\))-", r"-(\(O(n)\) + output)-", "\\(n = 10\\): 3.6 million"),
    th_c("Combinations C(n, k)", r"-(\(O(k\binom{n}{k})\))-", r"-(\(O(k)\))-", ""),
    th_c("N-Queens (sets for columns, diagonals)", r"-(\(O(n!)\) worst)-", r"-(\(O(n)\))-", "pruning makes it far smaller"),
    th_c("Naive / memoised Fibonacci", r"-(\(O(\varphi^n)\) / \(O(n)\))-", r"-(\(O(n)\))-", "same tree, shared subproblems"),
    th_c("Fast power, binary search (recursive)", r"-(\(O(\log n)\))-", r"-(\(O(\log n)\) stack)-", "halving")),
  theory = list(
    th_s("Tail calls and stack depth", r"-(A tail-recursive call can reuse the caller's frame, but Python does not do this. Convert deep recursion to a loop or an explicit stack, or raise <code>sys.setrecursionlimit</code> and the thread stack size together.)-"),
    th_s("When to memoise", r"-(Memoisation helps when the recursion tree has repeated subproblems (overlapping subproblems). It turns the cost into (number of distinct states) \(\times\) (work per state), which is exactly a dynamic programme.)-"),
    th_s("Branch and bound", r"-(Backtracking with an optimistic bound prunes any branch whose bound cannot beat the best solution found. Good ordering (most constrained choice first) often cuts the tree by orders of magnitude without changing the worst case.)-")),
  widget = th_w("how big is the search tree?",
    inputs = list(th_i("n", "n", 15, 1, 30, 1), th_i("ops", "operations per second = 10<sup>y</sup>", 7, 6, 9, 0.5)),
    out = function(v) { n <- v$n; s <- 10^v$ops; tt <- function(x) { t <- x / s; if (t < 1) sprintf("%.2f s", t) else if (t < 3600) sprintf("%.0f s", t) else if (t < 86400 * 365) sprintf("%.1f days", t / 86400) else sprintf("%s years", th_fmt(t / 3.15e7)) }
      c("subsets n·2ⁿ" = paste(th_fmt(n * 2^n), "→", tt(n * 2^n)), "permutations n·n!" = paste(th_fmt(n * factorial(n)), "→", tt(n * factorial(n))),
        "naive Fibonacci φⁿ" = paste(th_fmt(1.618^n), "→", tt(1.618^n)), "memoised n" = th_fmt(n)) },
    plot = function(v) { x <- 1:30; list(x = x, series = list("2ⁿ" = 2^x, "n!" = factorial(x), "φⁿ" = 1.618^x, "n³" = x^3), xlab = "n", ylab = "calls", logy = TRUE, mark = v$n) },
    note = "This is why constraints like n ≤ 20 hint at 2ⁿ search and n ≤ 10 at n!."),
  example = r"-(<b>Subsets of {1, 2, 3}:</b> the include/exclude tree has 8 leaves: {}, {3}, {2}, {2,3}, {1}, {1,3}, {1,2}, {1,2,3}. Depth 3, 15 calls in total \(= 2^4 - 1\).)-")

THEORY$dp <- th_spec(
  idea = r"-(Dynamic programming applies when a problem has optimal substructure (an optimal answer is built from optimal answers to subproblems) and overlapping subproblems (the same subproblem recurs). Define a state, write a recurrence (Bellman's principle of optimality), and evaluate each state once: cost = number of states \(\times\) work per transition.)-",
  formulas = list(
    th_f("Cost of a DP", r"-(T = |\text{states}| \times \text{transition cost},\qquad M = |\text{states}| \text{ (often reducible to one row)})-"),
    th_f("0/1 knapsack", r"-(f(i, w) = \max\big(f(i-1, w),\ f(i-1, w - w_i) + v_i\big),\quad T = O(nW))-", "Pseudo-polynomial: \\(W\\) is a number, so \\(O(nW)\\) is exponential in its bit length."),
    th_f("Longest common subsequence", r"-(L(i, j) = \begin{cases} L(i-1, j-1) + 1 & a_i = b_j \\ \max(L(i-1, j), L(i, j-1)) & \text{otherwise} \end{cases})-"),
    th_f("Edit distance", r"-(D(i, j) = \min\big(D(i-1, j) + 1,\ D(i, j-1) + 1,\ D(i-1, j-1) + [a_i \ne b_j]\big))-"),
    th_f("Longest increasing subsequence", r"-(\text{tails}[k] = \text{smallest tail of an increasing subsequence of length } k+1 \Rightarrow O(n\log n))-", "Patience sorting with binary search."),
    th_f("Bellman equation (MDPs)", r"-(V^*(s) = \max_a \Big[r(s, a) + \gamma \sum_{s'} P(s' \mid s, a)\,V^*(s')\Big])-", "The same principle drives reinforcement learning; value iteration converges at rate \\(\\gamma^k\\).")),
  derive = list(
    th_d("Find the state", r"-(Ask what you must know about the past to decide the future. For House Robber it is 'best total up to house \(i\)'. If two different histories with the same state could need different decisions later, the state is too small.)-"),
    th_d("Write the recurrence and its order", r"-(House Robber: \(f(i) = \max(f(i-1), f(i-2) + a_i)\). Each state depends on smaller indices, so filling \(i = 0, 1, \dots\) evaluates every dependency before it is needed (a topological order of the state graph).)-", r"-(f(i) = \max\big(f(i-1),\ f(i-2) + a_i\big))-"),
    th_d("Shrink the memory", r"-(If row \(i\) depends only on row \(i-1\), keep two rows (or one, iterating \(w\) downward for 0/1 knapsack so each item is used once). LCS goes from \(O(mn)\) to \(O(\min(m, n))\) memory; reconstructing the answer then needs Hirschberg's divide and conquer.)-")),
  cost = list(
    th_c("1-D DP (climbing stairs, robber)", r"-(\(O(n)\))-", r"-(\(O(1)\) with rolling variables)-", ""),
    th_c("Coin change (amount A, k coins)", r"-(\(O(kA)\))-", r"-(\(O(A)\))-", "unbounded: iterate amounts upward"),
    th_c("LCS / edit distance", r"-(\(O(mn)\))-", r"-(\(O(\min(m,n))\) for the value)-", ""),
    th_c("LIS", r"-(\(O(n^2)\) DP, \(O(n\log n)\) patience)-", r"-(\(O(n)\))-", ""),
    th_c("0/1 knapsack", r"-(\(O(nW)\))-", r"-(\(O(W)\))-", "NP-hard in general (W large)"),
    th_c("Interval DP (burst balloons)", r"-(\(O(n^3)\))-", r"-(\(O(n^2)\))-", "states \\((i,j)\\), split point \\(k\\)"),
    th_c("Bitmask DP (TSP)", r"-(\(O(2^n n^2)\))-", r"-(\(O(2^n n)\))-", "\\(n \\le 20\\)")),
  theory = list(
    th_s("Principle of optimality (Bellman, 1957)", r"-(An optimal policy has the property that whatever the first decision, the remaining decisions are optimal for the state that results. That is what lets a DP discard every non-optimal partial solution.)-"),
    th_s("Convergence of value iteration", r"-(The Bellman operator is a \(\gamma\)-contraction in the max norm: \(\|TV - TU\|_\infty \le \gamma\|V - U\|_\infty\). By Banach's fixed-point theorem, value iteration converges to \(V^*\) and the error after \(k\) steps is at most \(\gamma^k \|V_0 - V^*\|_\infty\).)-"),
    th_s("Greedy or DP?", r"-(Greedy commits to one choice per step and never revisits it; DP keeps the best answer for every state. If an exchange argument proves the greedy choice safe, greedy is faster; if not (0/1 knapsack, coin change with arbitrary coins), you need DP.)-")),
  widget = th_w("state-space size and memory of a 2-D DP",
    inputs = list(th_i("m", "length of string A (m)", 2000, 10, 20000, 10), th_i("n", "length of string B (n)", 2000, 10, 20000, 10), th_i("gamma", "discount γ (value iteration)", 0.9, 0.5, 0.999, 0.001)),
    out = function(v) { cells <- v$m * v$n
      c("table cells m·n" = th_fmt(cells), "full table (4-B ints)" = th_bytes(4 * cells), "two rolling rows" = th_bytes(8 * min(v$m, v$n)), "Python list of lists (≈ 36 B/cell)" = th_bytes(36 * cells),
        "value-iteration steps for 10⁻⁶ accuracy" = th_fmt(ceiling(log(1e-6) / log(v$gamma)))) },
    plot = function(v) { k <- 0:200; list(x = k, series = list("error bound γᵏ" = v$gamma^k), xlab = "iteration k", ylab = "relative error", logy = TRUE) },
    note = "The chart is the contraction bound for value iteration at your γ; the KPIs size the LCS / edit-distance table."),
  example = r"-(<b>Edit distance</b> horse \(\to\) ros = 3: replace h \(\to\) r, delete r, delete e. The \(6\times4\) table fills row by row; each cell takes the minimum of three neighbours, \(O(5\cdot3)\) work.)-")

THEORY$greedy <- th_spec(
  idea = r"-(A greedy algorithm makes the locally best choice and never undoes it. It is correct only when an exchange argument shows some optimal solution agrees with the greedy choice (the greedy-choice property) and the rest is again an instance of the same problem. When it works it is usually a sort followed by one pass.)-",
  formulas = list(
    th_f("Exchange argument (scheme)", r"-(\text{OPT} = (o_1, o_2, \dots),\ g_1 \ne o_1 \Rightarrow \text{OPT}' = (g_1, o_2, \dots) \text{ is feasible and } \text{cost}(\text{OPT}') \le \text{cost}(\text{OPT}))-"),
    th_f("Interval scheduling", r"-(\text{sort by finish time};\ \text{take } i \text{ if } s_i \ge f_{\text{last}} \Rightarrow \text{maximum number of compatible intervals})-"),
    th_f("Huffman coding bound", r"-(H(p) \le \bar L_{\text{Huffman}} < H(p) + 1,\qquad H(p) = -\sum_i p_i \log_2 p_i)-", "Optimal among prefix codes (Huffman, 1952)."),
    th_f("Fractional knapsack", r"-(\text{sort by } v_i / w_i \text{ descending; fill; split the last item})-", "Greedy is optimal here, but not for 0/1 knapsack."),
    th_f("Matroids", r"-((E, \mathcal{I}) \text{ a matroid} \iff \text{greedy finds a max-weight independent set for every weight function})-", "Spanning forests (Kruskal) are the classic matroid."),
    th_f("Jump game reach", r"-(R_i = \max(R_{i-1},\ i + a_i),\qquad \text{reachable} \iff i \le R_{i-1}\ \forall i)-")),
  derive = list(
    th_d("Why earliest finish time is safe", r"-(Let OPT's first interval be \(o_1\) and the greedy choice \(g_1\) finish no later. Replacing \(o_1\) by \(g_1\) keeps every later interval compatible (they start after \(o_1\) ends, hence after \(g_1\) ends). So an optimal solution starts with \(g_1\); induct on the rest.)-"),
    th_d("Why the gas-station reset works", r"-(If the tank first goes negative at station \(j\) when starting from \(s\), any start \(k\) in \((s, j]\) reaches \(j\) with at most the fuel the run from \(s\) had at \(k\), which was \(\ge 0\), so it also fails. All of them can be skipped: one pass.)-"),
    th_d("When greedy fails", r"-(Coins {1, 3, 4}, amount 6: greedy takes 4 + 1 + 1 (3 coins) but 3 + 3 uses 2. No exchange argument exists because taking the largest coin can block a better combination: use DP.)-")),
  cost = list(
    th_c("Sort + scan (intervals, cookies)", r"-(\(O(n\log n)\))-", r"-(\(O(1)\)–\(O(n)\))-", "sorting dominates"),
    th_c("Jump game, gas station", r"-(\(O(n)\))-", r"-(\(O(1)\))-", "one pass"),
    th_c("Huffman coding", r"-(\(O(n\log n)\))-", r"-(\(O(n)\))-", "heap of weights"),
    th_c("Kruskal / Prim", r"-(\(O(E\log E)\))-", r"-(\(O(V+E)\))-", "matroid greedy"),
    th_c("Task scheduler with cooldown", r"-(\(O(n)\))-", r"-(\(O(26)\))-", "formula \\((f_{\\max}-1)(k+1)+c\\)")),
  theory = list(
    th_s("Approximation when greedy is not exact", r"-(For set cover, picking the set covering the most uncovered elements gives a \(H_n \approx \ln n\) approximation, and no polynomial algorithm does better unless P = NP. Greedy is often the best practical answer for hard problems.)-"),
    th_s("Proof patterns", r"-(Three standard proofs: 'greedy stays ahead' (after each step greedy is at least as good as any solution), exchange arguments, and matroid structure. If you cannot write one of them, test the greedy on small cases against brute force.)-"),
    th_s("Entropy and compression", r"-(Shannon's source-coding theorem says no lossless code averages fewer than \(H(p)\) bits per symbol; Huffman is within 1 bit, and arithmetic coding gets arbitrarily close.)-")),
  widget = th_w("Huffman code length versus entropy",
    inputs = list(th_i("k", "number of symbols", 8, 2, 40, 1), th_i("skew", "skew of the distribution (Zipf exponent)", 1, 0, 3, 0.1)),
    out = function(v) { p <- (1:v$k)^(-v$skew); p <- p / sum(p); H <- -sum(p * log2(p))
      w <- p; depth <- rep(0, v$k); groups <- as.list(1:v$k)
      while (length(w) > 1) { o <- order(w)[1:2]; g <- c(groups[[o[1]]], groups[[o[2]]]); depth[g] <- depth[g] + 1; w <- c(w[-o], sum(w[o])); groups <- c(groups[-o], list(g)) }
      L <- sum(p * depth)
      c("entropy H(p)" = sprintf("%.3f bits", H), "Huffman average length" = sprintf("%.3f bits", L), "fixed-length code" = sprintf("%d bits", ceiling(log2(v$k))), "overhead L − H" = sprintf("%.3f bits", L - H)) },
    plot = function(v) { p <- (1:v$k)^(-v$skew); p <- p / sum(p); list(x = 1:v$k, series = list("probability" = p, "ideal length −log₂ p (scaled ÷ 10)" = -log2(p) / 10), xlab = "symbol rank", ylab = "") }),
  example = r"-(<b>Assign cookies</b> greed [1, 2, 3], cookies [1, 1]: sorted, the first cookie satisfies child 1, the second cannot satisfy child 2. Answer 1. Swapping which child gets a cookie never helps, so the greedy is optimal.)-")

THEORY$bits <- th_spec(
  idea = r"-(Integers are vectors of bits, and bitwise operations act on all of them at once in one machine instruction. XOR is addition without carry (a group where every element is its own inverse), masks select subsets, and two's complement makes subtraction and negation the same circuit as addition.)-",
  formulas = list(
    th_f("Two's complement", r"-(-x = \lnot x + 1,\qquad x \in [-2^{w-1},\ 2^{w-1} - 1] \text{ for } w \text{ bits})-"),
    th_f("XOR algebra", r"-(a \oplus a = 0,\quad a \oplus 0 = a,\quad a \oplus b = b \oplus a,\quad (a\oplus b)\oplus c = a \oplus (b \oplus c))-", "So XOR-ing a multiset cancels every value that appears an even number of times."),
    th_f("Lowest set bit tricks", r"-(x \,\&\, (x-1) \text{ clears it},\qquad x \,\&\, (-x) \text{ isolates it},\qquad x \,\&\, (x-1) = 0 \iff x \text{ is a power of 2 (or 0)})-"),
    th_f("Popcount recurrence", r"-(\text{pop}(i) = \text{pop}(i \gg 1) + (i \,\&\, 1))-"),
    th_f("Subset enumeration", r"-(\text{masks } 0, \dots, 2^n - 1;\qquad \text{submasks of } m: s \leftarrow (s - 1) \,\&\, m \Rightarrow \sum_m 2^{|m|} = 3^n)-"),
    th_f("Addition without +", r"-(a + b = (a \oplus b) + \big((a \,\&\, b) \ll 1\big))-", "Repeat until the carry is 0: at most \\(w\\) rounds.")),
  derive = list(
    th_d("Why XOR finds the single number", r"-(XOR is commutative and associative, so the order of the list does not matter: group equal values, each pair gives 0, and \(0 \oplus x = x\). One pass, one register.)-"),
    th_d("Why \\(x \\& (x-1)\\) clears the lowest 1", r"-(Subtracting 1 flips the lowest set bit to 0 and every 0 below it to 1, leaving higher bits unchanged. AND with the original keeps the higher bits and clears everything from the lowest set bit down. Kernighan's popcount loops once per set bit.)-"),
    th_d("Counting bits mod 3", r"-(When every value appears three times except one, each bit position's count of 1s is \(3k\) or \(3k + 1\); the remainder is the single value's bit. For signed 32-bit inputs, rebuild the value and subtract \(2^{32}\) when bit 31 is set.)-")),
  cost = list(
    th_c("AND, OR, XOR, shifts", r"-(\(O(1)\))-", r"-(\(O(1)\))-", "one instruction on a 64-bit word"),
    th_c("Popcount", r"-(\(O(1)\) hardware, \(O(\text{set bits})\) Kernighan)-", r"-(\(O(1)\))-", "Python 3.10+: <code>int.bit_count()</code>"),
    th_c("Bitset of n flags", r"-(\(O(n/64)\) per bulk operation)-", r"-(\(n/8\) bytes)-", "64\\(\\times\\) less than a bool list"),
    th_c("Enumerate subsets / submasks", r"-(\(O(2^n)\) / \(O(3^n)\) total)-", r"-(\(O(1)\))-", ""),
    th_c("Bitmask DP", r"-(\(O(2^n \cdot n)\) states)-", r"-(\(O(2^n)\))-", "\\(n \\le 20\\)")),
  theory = list(
    th_s("Word-RAM model", r"-(Algorithm analysis usually assumes \(w = \Theta(\log n)\)-bit words with \(O(1)\) arithmetic. Bit tricks exploit this word-level parallelism; bitset algorithms (e.g. for subset-sum) divide running time by \(w\).)-"),
    th_s("Python integers are unbounded", r"-(Python ints never overflow, so shifts and negatives behave mathematically: <code>-1 >> 1 == -1</code> and <code>~x == -x - 1</code>. Simulate 32-bit behaviour with masks: <code>x & 0xFFFFFFFF</code>.)-"),
    th_s("Gray code", r"-(\(g(i) = i \oplus (i \gg 1)\) lists all \(2^n\) masks so consecutive codes differ in one bit, useful for enumerating subsets with \(O(1)\) updates.)-")),
  widget = th_w("bitset memory and subset counts",
    inputs = list(th_i("logn", "flags n = 10<sup>x</sup>", 8, 2, 10, 0.5), th_i("k", "set size for subset enumeration", 20, 1, 30, 1)),
    out = function(v) { n <- 10^v$logn
      c("Python list of bools" = th_bytes(8 * n), "bytearray" = th_bytes(n), "bitset" = th_bytes(n / 8), "subsets 2ᵏ" = th_fmt(2^v$k), "submask pairs 3ᵏ" = th_fmt(3^v$k)) },
    plot = function(v) { x <- 1:30; list(x = x, series = list("2ᵏ subsets" = 2^x, "3ᵏ submask pairs" = 3^x, "2ᵏ·k² (TSP DP)" = 2^x * x^2), xlab = "k", ylab = "count", logy = TRUE, mark = v$k) }),
  example = r"-(<b>12 = 1100₂.</b> \(12 \,\&\, 11 = 1100 \,\&\, 1011 = 1000 = 8\); \(12 \,\&\, (-12) = 0100 = 4\). Counting bits: pop(12) = pop(6) + 0 = pop(3) + 0 = 2.)-")

THEORY$random <- th_spec(
  idea = r"-(Randomised algorithms use coin flips to get simple, fast behaviour that holds for every input in expectation or with high probability. Linearity of expectation, indicator variables and tail bounds (Markov, Chebyshev, Chernoff) are the whole toolkit: they analyse quicksort, hashing, reservoir sampling, Monte Carlo estimates and randomised min-cut.)-",
  formulas = list(
    th_f("Linearity of expectation", r"-(\mathbb{E}\Big[\sum_i X_i\Big] = \sum_i \mathbb{E}[X_i] \quad \text{(no independence needed)})-"),
    th_f("Markov and Chebyshev", r"-(\Pr[X \ge a] \le \frac{\mathbb{E}[X]}{a},\qquad \Pr\big[|X - \mu| \ge k\sigma\big] \le \frac{1}{k^2})-"),
    th_f("Chernoff bound", r"-(\Pr\big[X \ge (1+\delta)\mu\big] \le e^{-\delta^2 \mu / 3},\quad 0 < \delta \le 1)-", "For sums of independent 0/1 variables the tail falls exponentially."),
    th_f("Reservoir sampling", r"-(\Pr[\text{item } i \text{ kept}] = \frac{k}{i} \prod_{j = i+1}^{n} \Big(1 - \frac{1}{j}\Big) = \frac{k}{n})-", "Vitter's Algorithm R: replace a random slot with probability \\(k/j\\) at item \\(j\\)."),
    th_f("Monte Carlo error", r"-(\hat\mu_N = \frac1N\sum X_i,\qquad \text{SE} = \frac{\sigma}{\sqrt N})-", "Halving the error needs 4\\(\\times\\) the samples."),
    th_f("Karger's min-cut", r"-(\Pr[\text{one run finds a min cut}] \ge \binom{n}{2}^{-1} \Rightarrow \binom n2 \ln n \text{ runs fail with prob.} \le \frac1n)-")),
  derive = list(
    th_d("Fisher–Yates is uniform", r"-(At step \(i\) (from the end), swap position \(i\) with a uniform \(j \le i\). The number of possible swap sequences is \(n \cdot (n-1) \cdots 1 = n!\), and each yields a different permutation, so every permutation has probability \(1/n!\).)-"),
    th_d("Reservoir sampling by induction", r"-(Assume after \(j-1\) items each is kept with probability \(k/(j-1)\). Item \(j\) enters with probability \(k/j\) and evicts a given slot with probability \(\frac kj \cdot \frac1k = \frac1j\). An old item survives with \(\frac{k}{j-1}(1 - \frac1j) = \frac kj\).)-", r"-(\frac{k}{j-1}\cdot\frac{j-1}{j} = \frac{k}{j})-"),
    th_d("Las Vegas versus Monte Carlo", r"-(Las Vegas algorithms are always correct with random running time (randomised quicksort). Monte Carlo algorithms have bounded time and a small error probability (Miller–Rabin primality, Karger). Repeating a Monte Carlo test \(t\) times drives an error \(\epsilon\) to \(\epsilon^t\).)-")),
  cost = list(
    th_c("Fisher–Yates shuffle", r"-(\(O(n)\))-", r"-(\(O(1)\))-", "in place"),
    th_c("Reservoir sample of k from a stream", r"-(\(O(n)\))-", r"-(\(O(k)\))-", "one pass, n unknown"),
    th_c("Random pick by weight (prefix + bisect)", r"-(\(O(n)\) build, \(O(\log n)\) pick)-", r"-(\(O(n)\))-", "alias method: \\(O(1)\\) pick"),
    th_c("Randomised quickselect", r"-(\(O(n)\) expected)-", r"-(\(O(1)\))-", ""),
    th_c("Monte Carlo estimate to ±ε", r"-(\(O(\sigma^2/\varepsilon^2)\) samples)-", r"-(\(O(1)\))-", "independent of dimension"),
    th_c("Miller–Rabin, k rounds", r"-(\(O(k\log^3 n)\))-", r"-(\(O(1)\))-", "error \\(\\le 4^{-k}\\)")),
  theory = list(
    th_s("Coupon collector", r"-(Collecting all \(n\) coupons with uniform draws takes \(\mathbb{E} = nH_n \approx n\ln n\) draws. The same bound says how many random probes you need to hit every bucket or test every server.)-"),
    th_s("Derandomisation", r"-(Some random algorithms can be made deterministic (median-of-medians for selection), usually with worse constants. Randomness is often the simplest way to defeat adversarial inputs.)-"),
    th_s("Pseudo-randomness", r"-(Algorithms assume independent uniform bits; real generators are deterministic. Use <code>random</code> for simulations and <code>secrets</code> for anything security-related.)-")),
  widget = th_w("Monte Carlo error and Chernoff tails",
    inputs = list(th_i("logN", "samples N = 10<sup>x</sup>", 4, 1, 8, 0.25), th_i("sigma", "standard deviation σ of one sample", 1, 0.1, 10, 0.1), th_i("delta", "Chernoff deviation δ", 0.1, 0.01, 1, 0.01)),
    out = function(v) { N <- 10^v$logN; se <- v$sigma / sqrt(N)
      c("standard error σ/√N" = th_fmt(se), "95% interval ±" = th_fmt(1.96 * se), "samples for half the error" = th_fmt(4 * N), "Chernoff tail (μ = N/2)" = th_fmt(exp(-v$delta^2 * (N / 2) / 3)), "Chebyshev at 3σ" = "≤ 0.111") },
    plot = function(v) { x <- 10^seq(1, 8, length.out = 40); list(x = x, series = list("standard error" = v$sigma / sqrt(x)), xlab = "samples N", ylab = "error", logx = TRUE, logy = TRUE, mark = 10^v$logN) },
    note = "A slope of −1/2 on the log-log chart: every extra digit of accuracy costs 100× the samples."),
  example = r"-(<b>Estimate \(\pi\)</b> by dropping \(N\) points in the unit square: \(\hat\pi = 4\cdot\frac{\text{inside}}{N}\). Each indicator has \(\sigma = \sqrt{p(1-p)} \approx 0.41\), so \(\text{SE}(\hat\pi) \approx 4\cdot 0.41/\sqrt N\): about 0.016 at \(N = 10^4\).)-")

THEORY$systemdesign <- th_spec(
  idea = r"-(System design questions are estimation and trade-off problems. Back-of-the-envelope maths turns users into requests per second, bytes and machines; queueing theory explains why latency rises near capacity; probability explains replication and tail latency; consistent hashing explains how data moves when machines come and go.)-",
  formulas = list(
    th_f("Throughput from users", r"-(\text{QPS}_{\text{avg}} = \frac{\text{DAU} \times \text{requests per user per day}}{86{,}400},\qquad \text{QPS}_{\text{peak}} \approx 2\text{–}3 \times \text{avg})-"),
    th_f("Storage growth", r"-(\text{bytes/year} = \text{writes/day} \times \text{bytes per write} \times 365 \times \text{replication factor})-"),
    th_f("Little's law", r"-(\text{concurrency} = \text{throughput} \times \text{latency})-", "1,000 QPS at 200 ms needs 200 requests in flight."),
    th_f("Availability", r"-(A_{\text{series}} = \prod_i A_i,\qquad A_{\text{parallel}} = 1 - \prod_i (1 - A_i))-", "Two 99% replicas give 99.99%; five 99.9% services in series give 99.5%."),
    th_f("Tail latency at fan-out", r"-(\Pr[\text{request slow}] = 1 - (1 - p)^k)-", "With \\(k = 100\\) backends each slow 1% of the time, 63% of requests hit a slow one."),
    th_f("Consistent hashing", r"-(\text{keys moved on adding a node} \approx \frac{K}{N+1},\qquad \text{load std. dev.} \propto \frac{1}{\sqrt{v}} \text{ with } v \text{ virtual nodes})-")),
  derive = list(
    th_d("Estimate, then round", r"-(Use powers of ten: a day is about \(10^5\) s, a char is a byte, a tweet about 300 B, an image 300 KB. 100 M DAU \(\times\) 10 reads / 86,400 \(\approx 1.2\times10^4\) QPS average, so plan for about 30,000 at peak.)-"),
    th_d("Why caches matter", r"-(With hit ratio \(h\), average latency is \(h\,t_{\text{cache}} + (1-h)\,t_{\text{db}}\). With 1 ms cache, 20 ms database and \(h = 0.9\): 2.9 ms. Raising \(h\) to 0.99 gives 1.19 ms; most of the gain is in the last few percent.)-", r"-(\bar t = h\,t_c + (1-h)\,t_d)-"),
    th_d("Replication and quorums", r"-(With \(N\) replicas, write quorum \(W\) and read quorum \(R\), \(R + W > N\) guarantees that every read overlaps the latest write. \(N = 3, W = 2, R = 2\) survives one failure for both reads and writes.)-")),
  cost = list(
    th_c("Memory access / SSD read / disk seek", "100 ns / 16 µs / 2 ms", "—", "orders of magnitude apart"),
    th_c("Same-datacentre / cross-continent round trip", "0.5 ms / 150 ms", "—", "network dominates"),
    th_c("Cache lookup (Redis)", r"-(\(\approx\) 0.2–1 ms)-", r"-(\(\approx\) 50–100 B overhead per key)-", "in memory"),
    th_c("Token-bucket rate limiter", r"-(\(O(1)\) per request)-", r"-(\(O(1)\) per user)-", "rate \\(r\\), burst \\(b\\)"),
    th_c("Sliding-window counter / log", r"-(\(O(1)\) / \(O(\log w)\))-", r"-(\(O(1)\) / \(O(w)\))-", "window w"),
    th_c("Consistent hashing lookup", r"-(\(O(\log(Nv))\))-", r"-(\(O(Nv)\))-", "binary search on the ring")),
  theory = list(
    th_s("CAP and PACELC", r"-(During a network partition a system must choose consistency or availability (CAP). PACELC adds that, even without a partition, there is a trade-off between latency and consistency, which is the everyday choice.)-"),
    th_s("Utilisation and headroom", r"-(For an M/M/1 queue the mean response time is \(1/(\mu - \lambda)\): at 50% utilisation it is \(2\times\) the service time, at 90% \(10\times\). Capacity plans target 50–70% at peak for this reason.)-"),
    th_s("Probabilistic structures at scale", r"-(Bloom filters (membership), HyperLogLog (distinct counts with 1.04/\(\sqrt m\) relative error in a few KB) and count-min sketches (frequencies) trade exactness for fixed, tiny memory.)-")),
  widget = th_w("capacity estimate",
    inputs = list(th_i("dau", "daily active users (millions)", 50, 1, 1000, 1), th_i("req", "requests per user per day", 20, 1, 500, 1), th_i("kb", "KB written per request (10% of requests write)", 2, 0.1, 500, 0.1), th_i("lat", "latency per request (ms)", 100, 5, 1000, 5)),
    out = function(v) { avg <- v$dau * 1e6 * v$req / 86400; peak <- 3 * avg
      c("average QPS" = th_fmt(avg), "peak QPS (×3)" = th_fmt(peak), "in flight at peak (Little)" = th_fmt(peak * v$lat / 1000), "storage per year (×3 replicas)" = th_bytes(v$dau * 1e6 * v$req * 0.1 * v$kb * 1024 * 365 * 3),
        "servers at 1,000 QPS each, 60% target" = th_fmt(ceiling(peak / 600))) },
    plot = function(v) { k <- 1:200; list(x = k, series = list("p = 1% slow per backend" = 1 - 0.99^k, "p = 0.1%" = 1 - 0.999^k), xlab = "fan-out k (backends per request)", ylab = "share of slow requests") },
    note = "The chart shows why tail latency dominates fan-out systems: hedged requests and timeouts are the cure."),
  example = r"-(<b>URL shortener:</b> 100 M new URLs/month \(\approx\) 40 writes/s; with 100:1 reads, 4,000 reads/s. 500 B per record \(\times\) 1.2 B per year = 600 GB/year before replication. A 7-character base-62 code gives \(62^7 \approx 3.5\times10^{12}\) ids.)-")

THEORY$design <- th_spec(
  idea = r"-(Designing a data structure means choosing representations so every required operation meets its bound. The usual trick is to combine two structures, each good at half the job (hash map + linked list for LRU, two stacks for a queue, a stack of pairs for min-stack), and to prove the cost with amortised analysis when some operations are occasionally expensive.)-",
  formulas = list(
    th_f("Potential method", r"-(\hat c_i = c_i + \Phi(D_i) - \Phi(D_{i-1}),\qquad \sum_i c_i = \sum_i \hat c_i - \Phi(D_m) + \Phi(D_0) \le \sum_i \hat c_i)-", "Needs \\(\\Phi \\ge \\Phi(D_0)\\)."),
    th_f("Accounting method", r"-(\text{charge } \hat c_i \ge c_i \text{ on cheap operations, bank the credit, spend it on expensive ones})-"),
    th_f("LRU cache", r"-(\text{get, put} = O(1):\ \text{hash map key} \to \text{node} + \text{doubly linked list in recency order})-"),
    th_f("Min-stack", r"-(\text{push } (x, \min(x, \text{top.min})) \Rightarrow \text{getMin} = O(1))-"),
    th_f("Randomised set (insert/delete/getRandom O(1))", r"-(\text{array of values} + \text{map value} \to \text{index};\ \text{delete: swap with last, pop})-"),
    th_f("Iterator memory (BST iterator)", r"-(M = O(h),\quad \text{next} = O(1) \text{ amortised (each node pushed and popped once)})-")),
  derive = list(
    th_d("Queue from two stacks", r"-(Push to <i>in</i>. Pop from <i>out</i>; if it is empty, move everything from <i>in</i> to <i>out</i>. Potential \(\Phi = 2\,|in|\): a push costs \(1 + 2 = 3\), a move of \(k\) items costs \(k\) but releases \(2k\) potential, so every operation is \(O(1)\) amortised.)-", r"-(\Phi = 2\,|\text{in}|)-"),
    th_d("Why LRU needs both structures", r"-(The map finds a key's node in \(O(1)\); the doubly linked list moves that node to the front and removes the tail in \(O(1)\) because each node knows its neighbours. Either structure alone makes one of the operations \(O(n)\).)-"),
    th_d("Design checklist", r"-(List the operations and their target bounds, then pick a representation for each and keep them in sync. State invariants (e.g. 'the list order is recency') and check each operation preserves them.)-")),
  cost = list(
    th_c("LRU get / put", r"-(\(O(1)\))-", r"-(\(O(\text{capacity})\))-", "OrderedDict does the same"),
    th_c("LFU get / put", r"-(\(O(1)\))-", r"-(\(O(\text{capacity})\))-", "map of frequency \\(\\to\\) linked list"),
    th_c("Min-stack operations", r"-(\(O(1)\))-", r"-(\(O(n)\), \(2\times\) a stack)-", "store the running minimum"),
    th_c("Queue with two stacks", r"-(\(O(1)\) amortised)-", r"-(\(O(n)\))-", ""),
    th_c("Time-based key-value store", r"-(\(O(1)\) set, \(O(\log n)\) get)-", r"-(\(O(n)\))-", "timestamps arrive sorted: bisect"),
    th_c("Median finder (two heaps)", r"-(\(O(\log n)\) add, \(O(1)\) median)-", r"-(\(O(n)\))-", "")),
  theory = list(
    th_s("Amortised is still worst case", r"-(An amortised bound holds for every sequence of operations, not on average over inputs. A single operation may be slow (a resize), which matters for real-time systems; incremental resizing spreads that work out.)-"),
    th_s("Lower bounds guide design", r"-(If a structure could insert and extract-min in \(o(\log n)\) comparisons, you could sort faster than \(n\log n\). Knowing the bound tells you when to stop looking for a faster design.)-"),
    th_s("Caching theory", r"-(LRU is \(k\)-competitive: on any request sequence it incurs at most \(k\) times the misses of the optimal offline policy (Belady's) with the same cache size \(k\), and no deterministic online policy does better (Sleator and Tarjan, 1985).)-")),
  widget = th_w("cache hit ratio and average latency",
    inputs = list(th_i("cap", "cache size (% of distinct keys)", 10, 1, 100, 1), th_i("skew", "popularity skew (Zipf exponent)", 1, 0.2, 2, 0.05), th_i("tdb", "miss cost (ms)", 20, 1, 200, 1)),
    out = function(v) { K <- 10000; p <- (1:K)^(-v$skew); p <- p / sum(p); h <- sum(p[seq_len(max(1, round(K * v$cap / 100)))])
      c("hit ratio (ideal, top keys cached)" = sprintf("%.1f%%", 100 * h), "average latency" = sprintf("%.2f ms", h * 0.5 + (1 - h) * v$tdb), "latency without cache" = sprintf("%.0f ms", v$tdb)) },
    plot = function(v) { K <- 10000; p <- (1:K)^(-v$skew); p <- p / sum(p); cs <- cumsum(p); x <- seq(1, 100, by = 1); list(x = x, series = list("hit ratio" = cs[pmax(1, round(K * x / 100))]), xlab = "cache size (% of keys)", ylab = "hit ratio", mark = v$cap) },
    note = "With skewed (Zipf) popularity a small cache serves most requests; LRU approaches this ideal when popularity is stable."),
  example = r"-(<b>LRU, capacity 2:</b> put(1), put(2), get(1) (order 1, 2), put(3) evicts 2, get(2) misses. Every step is one map lookup plus at most two pointer splices.)-")
