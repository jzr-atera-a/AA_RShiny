# practice/academy_ext.R — DSA Academy 10.0: the learnings of AgentForge Academy applied to every topic page.
# Sourced from global.R after the modules. It changes no module file:
#   * topic_tabs() gains three tabs on all 19 topic pages:
#       🧭 Decide     — an animated decision flow (which technique for which clue), with a technique table
#       🎯 Mastery    — quiz + in-app problems + LeetCode 150 progress combined into one mastery score, an exit
#                       question with a self-check, and the next best action
#       📚 Read & Cite — Harvard references (textbooks and the original papers)
#   * flow helpers (N, E, S, flow, flow_ui) for www/js/flow.js
#   * ext_topic_server(tab) renders the Mastery tab (wired in app.R)

# ── Flow helpers (same data model as AgentForge's flow.js) ───────────────────
FN <- function(id, label, sub = "", kind = "process", lane = NULL, row = NULL) Filter(Negate(is.null), list(id = id, label = label, sub = sub, kind = kind, lane = lane, row = row))
FE <- function(from, to, label = "", style = "data") list(from = from, to = to, label = label, style = style)
FS <- function(title, why, nodes = character(0), edges = character(0)) list(title = title, why = why, nodes = I(as.character(nodes)), edges = I(as.character(edges)))
flow_ui <- function(spec, id) tags$div(class = "flow-host", id = id, `data-spec` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE, null = "null")), tags$div(class = "flow-loading", "Drawing the diagram\u2026"))

# A decision flow from a list of branches: each branch asks a question; "yes" leads to a technique and its cost,
# "no" moves to the next question. Steps walk the branches one at a time, then loop (ambient + autoplay).
decision_flow <- function(title, input, branches, fallback = NULL) {
  k <- length(branches); nodes <- list(FN("in", input[1], input[2], "actor", "clue", 1)); edges <- list(); steps <- list(FS("Read the problem", "Collect the clues: input shape, what is asked, the constraints.", "in"))
  for (i in seq_len(k)) { b <- branches[[i]]; q <- paste0("q", i); t <- paste0("t", i); c <- paste0("c", i)
    nodes <- c(nodes, list(FN(q, b$q, b$qs %||% "", "guard", "clue", i + 1), FN(t, b$t, b$ts %||% "", "process", "tech", i + 1), FN(c, b$c, b$cs %||% "", "monitor", "cost", i + 1)))
    edges <- c(edges, list(FE(if (i == 1) "in" else paste0("q", i - 1), q, if (i == 1) "" else "no", if (i == 1) "data" else "event"), FE(q, t, "yes", "control"), FE(t, c)))
    steps <- c(steps, list(FS(b$q, b$why, c(if (i == 1) "in" else paste0("q", i - 1), q, t, c), c(paste0(if (i == 1) "in" else paste0("q", i - 1), ">", q), paste0(q, ">", t), paste0(t, ">", c))))) }
  if (!is.null(fallback)) { nodes <- c(nodes, list(FN("fb", fallback[1], fallback[2], "external", "tech", k + 2))); edges <- c(edges, list(FE(paste0("q", k), "fb", "no", "event")))
    steps <- c(steps, list(FS("None of the clues fit", fallback[3] %||% fallback[2], c(paste0("q", k), "fb"), paste0("q", k, ">fb")))) }
  list(title = title, lanes = list(list(id = "clue", label = "Clue in the problem"), list(id = "tech", label = "Technique"), list(id = "cost", label = "Typical cost")),
       nodes = nodes, edges = edges, steps = steps, ambient = TRUE, autoplay = TRUE)
}
B <- function(q, t, c, why, qs = "", ts = "", cs = "") list(q = q, t = t, c = c, why = why, qs = qs, ts = ts, cs = cs)

# ── Harvard references ───────────────────────────────────────────────────────
ACC_DSA <- "(Accessed: 27 December 2026)"
hu <- function(t, url) paste0(t, " Available at: ", url, " ", ACC_DSA)
DSA_REFS <- list(
  clrs2022 = "Cormen, T.H., Leiserson, C.E., Rivest, R.L. and Stein, C. (2022) <i>Introduction to algorithms</i>. 4th edn. Cambridge, MA: MIT Press. ISBN 9780262046305.",
  sedgewick2011 = "Sedgewick, R. and Wayne, K. (2011) <i>Algorithms</i>. 4th edn. Upper Saddle River, NJ: Addison-Wesley. ISBN 9780321573513.",
  skiena2020 = "Skiena, S.S. (2020) <i>The algorithm design manual</i>. 3rd edn. Cham: Springer. ISBN 9783030542559.",
  kleinberg2006 = "Kleinberg, J. and Tardos, \u00C9. (2006) <i>Algorithm design</i>. Boston, MA: Pearson/Addison-Wesley. ISBN 9780321295354.",
  knuth1998 = "Knuth, D.E. (1998) <i>The art of computer programming, volume 3: sorting and searching</i>. 2nd edn. Reading, MA: Addison-Wesley. ISBN 9780201896855.",
  mcdowell2015 = "McDowell, G.L. (2015) <i>Cracking the coding interview: 189 programming questions and solutions</i>. 6th edn. Palo Alto, CA: CareerCup. ISBN 9780984782857.",
  bentley2000 = "Bentley, J. (2000) <i>Programming pearls</i>. 2nd edn. Boston, MA: Addison-Wesley. ISBN 9780201657883.",
  bentley1984 = hu("Bentley, J. (1984) 'Programming pearls: algorithm design techniques', <i>Communications of the ACM</i>, 27(9), pp. 865\u2013873.", "https://doi.org/10.1145/358234.381162"),
  dijkstra1959 = hu("Dijkstra, E.W. (1959) 'A note on two problems in connexion with graphs', <i>Numerische Mathematik</i>, 1, pp. 269\u2013271.", "https://doi.org/10.1007/BF01386390"),
  kahn1962 = hu("Kahn, A.B. (1962) 'Topological sorting of large networks', <i>Communications of the ACM</i>, 5(11), pp. 558\u2013562.", "https://doi.org/10.1145/368996.369025"),
  tarjan1975 = hu("Tarjan, R.E. (1975) 'Efficiency of a good but not linear set union algorithm', <i>Journal of the ACM</i>, 22(2), pp. 215\u2013225.", "https://doi.org/10.1145/321879.321884"),
  kruskal1956 = hu("Kruskal, J.B. (1956) 'On the shortest spanning subtree of a graph and the traveling salesman problem', <i>Proceedings of the American Mathematical Society</i>, 7(1), pp. 48\u201350.", "https://doi.org/10.1090/S0002-9939-1956-0078686-7"),
  fredkin1960 = hu("Fredkin, E. (1960) 'Trie memory', <i>Communications of the ACM</i>, 3(9), pp. 490\u2013499.", "https://doi.org/10.1145/367390.367400"),
  fenwick1994 = hu("Fenwick, P.M. (1994) 'A new data structure for cumulative frequency tables', <i>Software: Practice and Experience</i>, 24(3), pp. 327\u2013336.", "https://doi.org/10.1002/spe.4380240306"),
  bender2000 = hu("Bender, M.A. and Farach-Colton, M. (2000) 'The LCA problem revisited', <i>LATIN 2000: Theoretical Informatics</i>, LNCS 1776, pp. 88\u201394.", "https://doi.org/10.1007/10719839_9"),
  hoare1962 = hu("Hoare, C.A.R. (1962) 'Quicksort', <i>The Computer Journal</i>, 5(1), pp. 10\u201316.", "https://doi.org/10.1093/comjnl/5.1.10"),
  williams1964 = "Williams, J.W.J. (1964) 'Algorithm 232: Heapsort', <i>Communications of the ACM</i>, 7(6), pp. 347\u2013348.",
  python_sort = hu("Python Software Foundation (2026) <i>Sorting techniques</i> (Timsort and stability). Python documentation.", "https://docs.python.org/3/howto/sorting.html"),
  python_tc = hu("Python Software Foundation (2023) <i>TimeComplexity</i>. Python Wiki.", "https://wiki.python.org/moin/TimeComplexity"),
  python_heapq = hu("Python Software Foundation (2026) <i>heapq: heap queue algorithm</i>. Python documentation.", "https://docs.python.org/3/library/heapq.html"),
  bellman1957 = "Bellman, R. (1957) <i>Dynamic programming</i>. Princeton, NJ: Princeton University Press.",
  wagner1974 = hu("Wagner, R.A. and Fischer, M.J. (1974) 'The string-to-string correction problem', <i>Journal of the ACM</i>, 21(1), pp. 168\u2013173.", "https://doi.org/10.1145/321796.321811"),
  huffman1952 = hu("Huffman, D.A. (1952) 'A method for the construction of minimum-redundancy codes', <i>Proceedings of the IRE</i>, 40(9), pp. 1098\u20131101.", "https://doi.org/10.1109/JRPROC.1952.273898"),
  warren2012 = "Warren, H.S. (2012) <i>Hacker's delight</i>. 2nd edn. Upper Saddle River, NJ: Addison-Wesley. ISBN 9780321842688.",
  vitter1985 = hu("Vitter, J.S. (1985) 'Random sampling with a reservoir', <i>ACM Transactions on Mathematical Software</i>, 11(1), pp. 37\u201357.", "https://doi.org/10.1145/3147.3165"),
  durstenfeld1964 = hu("Durstenfeld, R. (1964) 'Algorithm 235: Random permutation', <i>Communications of the ACM</i>, 7(7), p. 420.", "https://doi.org/10.1145/364520.364540"),
  motwani1995 = "Motwani, R. and Raghavan, P. (1995) <i>Randomized algorithms</i>. Cambridge: Cambridge University Press. ISBN 9780521474658.",
  karger1997 = hu("Karger, D., Lehman, E., Leighton, T., Panigrahy, R., Levine, M. and Lewin, D. (1997) 'Consistent hashing and random trees', <i>Proceedings of the 29th ACM Symposium on Theory of Computing</i>, pp. 654\u2013663.", "https://doi.org/10.1145/258533.258660"),
  bloom1970 = hu("Bloom, B.H. (1970) 'Space/time trade-offs in hash coding with allowable errors', <i>Communications of the ACM</i>, 13(7), pp. 422\u2013426.", "https://doi.org/10.1145/362686.362692"),
  kleppmann2017 = "Kleppmann, M. (2017) <i>Designing data-intensive applications</i>. Sebastopol, CA: O'Reilly Media. ISBN 9781449373320.",
  xu2020 = "Xu, A. (2020) <i>System design interview: an insider's guide</i>. 2nd edn. Independently published. ISBN 9798664653403.",
  gamma1994 = "Gamma, E., Helm, R., Johnson, R. and Vlissides, J. (1994) <i>Design patterns: elements of reusable object-oriented software</i>. Reading, MA: Addison-Wesley. ISBN 9780201633610.",
  floyd1967 = hu("Floyd, R.W. (1967) 'Nondeterministic algorithms', <i>Journal of the ACM</i>, 14(4), pp. 636\u2013644 (the tortoise-and-hare cycle detection is attributed to Floyd; see Knuth, 1998, ex. 3.1-6).", "https://doi.org/10.1145/321420.321422"),
  knuth1977 = hu("Knuth, D.E., Morris, J.H. and Pratt, V.R. (1977) 'Fast pattern matching in strings', <i>SIAM Journal on Computing</i>, 6(2), pp. 323\u2013350.", "https://doi.org/10.1137/0206024"),
  knuth1976 = hu("Knuth, D.E. (1976) 'Big Omicron and big Omega and big Theta', <i>ACM SIGACT News</i>, 8(2), pp. 18\u201324.", "https://doi.org/10.1145/1008328.1008329"),
  tarjan1985 = hu("Tarjan, R.E. (1985) 'Amortized computational complexity', <i>SIAM Journal on Algebraic and Discrete Methods</i>, 6(2), pp. 306\u2013318.", "https://doi.org/10.1137/0606031"),
  lc150 = hu("LeetCode (2026) <i>Top Interview 150</i> study plan.", "https://leetcode.com/studyplan/top-interview-150/"),
  aziz2018 = "Aziz, A., Lee, T.-H. and Prakash, A. (2018) <i>Elements of programming interviews in Python</i>. Scotts Valley, CA: CreateSpace. ISBN 9781537713946.")

dsa_refs_box <- function(keys, title = "References (Harvard)") {
  keys <- unique(keys[keys %in% names(DSA_REFS)])
  txt <- vapply(keys, function(k) DSA_REFS[[k]], ""); o <- order(gsub("<[^>]+>", "", txt)); txt <- txt[o]
  txt <- gsub("Available at: (https?://[^ ]+)", "Available at: <a href=\"\\1\" target=\"_blank\" rel=\"noopener\">\\1</a>", txt)
  tags$div(class = "harvard-box", tags$div(class = "harvard-title", "\U0001F4DA ", title), tags$ol(lapply(txt, function(x) tags$li(HTML(x)))),
           tags$p(class = "hint", "Harvard style. Books are cited by edition; papers by journal, volume, issue and pages, with a DOI link where one exists."))
}

# ── Per-topic content ────────────────────────────────────────────────────────
TOPIC_EXT <- list(
  bigo = list(input = c("Constraints", "n, time limit"), lc = character(0), refs = c("clrs2022", "knuth1976", "tarjan1985", "skiena2020", "python_tc"),
    branches = list(B("n \u2264 ~12?", "Brute force / permutations", "O(n!) or O(2\u207F)", "Tiny inputs allow trying every arrangement or subset.", ts = "enumerate everything"),
                    B("n \u2264 ~500?", "Triple loops, cubic DP", "O(n\u00B3)", "About 10\u2078 simple operations fit in a second.", ts = "interval DP, Floyd\u2013Warshall"),
                    B("n \u2264 ~5,000?", "All pairs, quadratic DP", "O(n\u00B2)", "25 million steps are fine; 10\u2075 squared is not.", ts = "nested loops, LCS"),
                    B("n \u2264 ~10\u2076?", "Sort, heap, linear scan", "O(n log n) or O(n)", "Large inputs need near-linear work.", ts = "two pointers, hashing"),
                    B("n up to 10\u00B9\u2078?", "Binary search or maths", "O(log n) or O(1)", "You cannot even read n items; work on the number itself.", ts = "search on answer, formula")),
    exit = list(q = "n \u2264 2\u00B710\u2075 and the limit is 1 second. Which complexities pass, and how do you check a solution against them?", points = c("About 10\u2078 simple operations per second", "O(n log n) and O(n) pass; O(n\u00B2) = 4\u00B710\u00B9\u2070 does not", "Count loops and the cost of each operation inside (hidden costs: slicing, list.pop(0), in on a list)", "Use amortised cost for dynamic arrays and hash maps"))),
  arrays = list(input = c("Array or string", "indices, values"), lc = c("Array / String", "Two Pointers", "Sliding Window", "Binary Search", "Kadane's Algorithm"), refs = c("clrs2022", "bentley1984", "bentley2000", "sedgewick2011", "mcdowell2015"),
    branches = list(B("Sorted, and searching?", "Binary search", "O(log n)", "Each probe halves the range that can hold the answer.", ts = "lo, hi, mid"),
                    B("Pair / triple with a target?", "Two pointers", "O(n) after sort", "Moving the left or right end changes the sum in a known direction.", ts = "ends move inwards"),
                    B("Contiguous run with a rule?", "Sliding window", "O(n)", "Each element enters and leaves the window once.", ts = "grow right, shrink left"),
                    B("Many range-sum queries?", "Prefix sums", "O(n) build, O(1) query", "sum(i..j) = P[j+1] \u2212 P[i].", ts = "P[k] = sum of first k"),
                    B("Best contiguous sum?", "Kadane's algorithm", "O(n), O(1) space", "Either extend the best run ending here or start fresh (Bentley, 1984).", ts = "cur = max(x, cur + x)")),
    fallback = c("Hash map or sort first", "then re-check the clues", "Sorting often turns a hard array problem into a two-pointer one."),
    exit = list(q = "Find the longest substring without repeating characters. Choose the technique and explain why it is linear.", points = c("Sliding window over a contiguous run", "A map of last-seen index (or a set) for the window's contents", "Right end always advances; left end only jumps forward", "Each character enters and leaves at most once: O(n)", "Edge cases: empty string, all identical"))),
  linkedlists = list(input = c("Linked list", "head pointer"), lc = c("Linked List"), refs = c("clrs2022", "floyd1967", "knuth1998", "sedgewick2011"),
    branches = list(B("Reverse or reorder?", "Pointer reversal", "O(n), O(1)", "prev, cur, next: re-point one link per step.", ts = "prev / cur / nxt"),
                    B("Cycle or middle?", "Fast and slow pointers", "O(n), O(1)", "The fast pointer gains one step per move, so it meets the slow one inside a cycle.", ts = "Floyd's tortoise and hare"),
                    B("Merge sorted lists?", "Dummy head + merge", "O(n + m)", "A dummy node removes the empty-list special case.", ts = "tail.next = smaller"),
                    B("k-th from the end?", "Two pointers with a gap", "O(n), one pass", "Lead pointer starts k ahead; when it ends, the trailer is in place.", ts = "gap of k"),
                    B("Copy with extra pointers?", "Hash map or interleave", "O(n)", "Map old node \u2192 new node, then wire random pointers.", ts = "old \u2192 new")),
    exit = list(q = "Reverse nodes in groups of k. Describe the pointer moves and the edge cases.", points = c("Check k nodes exist before reversing a group", "Reverse the group with prev/cur/next", "Connect previous group's tail to the new head", "Keep the remainder if fewer than k", "O(n) time, O(1) extra space"))),
  stacks = list(input = c("Sequence of tokens", "or array"), lc = c("Stack"), refs = c("clrs2022", "sedgewick2011", "knuth1998", "mcdowell2015"),
    branches = list(B("Nested pairs to match?", "Stack of openers", "O(n)", "The most recent unmatched opener must close first.", ts = "push open, pop on close"),
                    B("Next greater / smaller?", "Monotonic stack", "O(n)", "Each index is pushed and popped once.", ts = "pop while smaller"),
                    B("Evaluate an expression?", "Operand + operator stacks", "O(n)", "Postfix evaluates with one stack; infix needs precedence.", ts = "shunting-yard"),
                    B("Process in arrival order?", "Queue (deque)", "O(1) per op", "First in, first out: BFS levels, task queues.", ts = "collections.deque"),
                    B("Max of a sliding window?", "Monotonic deque", "O(n)", "Front is the window max; drop smaller values from the back.", ts = "indices, decreasing")),
    exit = list(q = "Daily temperatures: for each day, how many days until a warmer one? Explain the monotonic stack.", points = c("Stack of indices with decreasing temperatures", "On a warmer day, pop and set answer = i \u2212 popped", "Push the current index", "Each index pushed and popped once: O(n)", "Remaining indices get 0"))),
  hashing = list(input = c("Values or strings", "need fast lookup"), lc = c("Hashmap"), refs = c("clrs2022", "knuth1998", "python_tc", "sedgewick2011"),
    branches = list(B("Seen this before?", "Hash set", "O(1) average", "Membership in a set is constant time on average.", ts = "duplicates, visited"),
                    B("Need a complement?", "Map value \u2192 index", "O(n), one pass", "Look up target \u2212 x before storing x.", ts = "two sum"),
                    B("Group by a key?", "Map key \u2192 list", "O(n \u00B7 key cost)", "Equal keys collect in the same bucket.", ts = "sorted word, counts tuple"),
                    B("Count frequencies?", "Counter", "O(n)", "Counts answer 'how many' and 'most common'.", ts = "collections.Counter"),
                    B("Subarrays with sum k?", "Map prefix \u2192 count", "O(n)", "A subarray sums to k when P[j] \u2212 P[i] = k.", ts = "prefix sums + map")),
    exit = list(q = "Count subarrays whose sum equals k (values may be negative). Why does a sliding window fail and what works?", points = c("Negatives break the window's monotonicity", "Running prefix sum P", "Map of prefix sum \u2192 count, seeded with {0: 1}", "Add count[P \u2212 k] at each step", "O(n) time, O(n) space"))),
  matrix = list(input = c("Grid or intervals", "rows, columns, ranges"), lc = c("Matrix", "Intervals"), refs = c("clrs2022", "skiena2020", "mcdowell2015"),
    branches = list(B("Walk layer by layer?", "Spiral boundaries", "O(mn)", "Shrink top, bottom, left, right after each side.", ts = "four bounds"),
                    B("Rotate in place?", "Transpose + reverse rows", "O(n\u00B2), O(1)", "A 90\u00B0 turn is a transpose followed by a mirror.", ts = "swap a[i][j], a[j][i]"),
                    B("Overlapping intervals?", "Sort by start, merge", "O(n log n)", "After sorting, only the last merged interval can overlap.", ts = "extend end"),
                    B("Max overlap at once?", "Sweep line or heap", "O(n log n)", "+1 at starts, \u22121 at ends; track the running total.", ts = "events sorted"),
                    B("Mark rows / cols in place?", "First row/col as markers", "O(mn), O(1)", "Reuse the matrix's own first row and column for flags.", ts = "set zeroes")),
    exit = list(q = "Insert an interval into a sorted, non-overlapping list. Describe the three phases.", points = c("Copy intervals ending before the new one", "Merge all that overlap (min start, max end)", "Copy the rest", "O(n) time", "Touching ends: decide whether they merge"))),
  trees = list(input = c("Binary tree / BST", "root"), lc = c("Binary Tree General", "Binary Tree BFS", "Binary Search Tree"), refs = c("clrs2022", "sedgewick2011", "knuth1998", "bender2000"),
    branches = list(B("Answer from children?", "DFS returning values", "O(n)", "Post-order: combine left and right results.", ts = "height, path sums"),
                    B("Level by level?", "BFS with a queue", "O(n)", "Process one level's size at a time.", ts = "right view, zigzag"),
                    B("Ordered (BST)?", "Bounds or in-order", "O(h)", "In-order visits a BST in sorted order.", ts = "validate, kth smallest"),
                    B("Lowest common ancestor?", "Split point recursion", "O(n), O(h) in BST", "The first node with targets on both sides.", ts = "return node if found"),
                    B("Build from traversals?", "Root from preorder, split by inorder", "O(n) with a map", "Inorder index separates left and right subtrees.", ts = "index map")),
    exit = list(q = "Binary tree maximum path sum. Explain what each recursive call returns and what it records.", points = c("Return the best downward path from this node (max with 0 for children)", "Record node + left + right as a candidate", "Global best updated at every node", "Negative values: clip child gains at 0", "O(n) time, O(h) stack"))),
  heaps = list(input = c("Stream or collection", "priorities"), lc = c("Heap"), refs = c("clrs2022", "williams1964", "python_heapq", "sedgewick2011"),
    branches = list(B("Top k of many?", "Size-k heap", "O(n log k)", "Keep the k best; the root is the weakest kept.", ts = "min-heap of size k"),
                    B("Merge k sorted streams?", "Heap of heads", "O(N log k)", "Always take the smallest current head.", ts = "(value, list, index)"),
                    B("Running median?", "Two heaps", "O(log n) per add", "Max-heap low half, min-heap high half, balanced.", ts = "rebalance sizes"),
                    B("Repeatedly take the best?", "Priority queue", "O(log n) per op", "Scheduling, Dijkstra, greedy picks.", ts = "heapq push / pop"),
                    B("k-th in sorted rows?", "Frontier heap", "O(k log k)", "Expand only from the current smallest.", ts = "pairs with smallest sums")),
    exit = list(q = "Find median from a data stream. How do the two heaps stay balanced and why is it O(log n)?", points = c("Max-heap for the lower half, min-heap for the upper half", "Push to one, move its top to the other", "Rebalance so sizes differ by at most one", "Median from tops", "Each add is a constant number of heap operations"))),
  graphs = list(input = c("Graph or grid", "nodes, edges"), lc = c("Graph General", "Graph BFS"), refs = c("clrs2022", "dijkstra1959", "kahn1962", "sedgewick2011", "skiena2020"),
    branches = list(B("Unweighted shortest path?", "BFS", "O(V + E)", "The first time BFS reaches a node is the shortest.", ts = "queue + visited"),
                    B("Explore / count parts?", "DFS or union-find", "O(V + E)", "Each start of a new search is a new component.", ts = "islands, provinces"),
                    B("Weighted, non-negative?", "Dijkstra", "O(E log V)", "Settle the closest unsettled node each time (Dijkstra, 1959).", ts = "heap of (dist, node)"),
                    B("Order with dependencies?", "Topological sort", "O(V + E)", "Repeatedly take nodes with no incoming edges (Kahn, 1962).", ts = "in-degree queue"),
                    B("Many sources at once?", "Multi-source BFS", "O(V + E)", "Start BFS with all sources in the queue.", ts = "rotting oranges")),
    exit = list(q = "Course schedule: can all courses be finished? Explain the algorithm and how it detects a cycle.", points = c("Build adjacency and in-degrees", "Queue all in-degree-0 courses (Kahn)", "Pop, decrement neighbours, enqueue new zeros", "If fewer than n processed, a cycle exists", "O(V + E)"))),
  advanced = list(input = c("Words or connections", "prefixes, merges"), lc = c("Trie"), refs = c("fredkin1960", "tarjan1975", "kruskal1956", "clrs2022"),
    branches = list(B("Prefix queries on words?", "Trie", "O(L) per word", "Shared prefixes share nodes (Fredkin, 1960).", ts = "children map + end flag"),
                    B("Merge sets, ask 'same set?'", "Union-find", "\u2248 O(\u03B1(n)) per op", "Path compression + union by rank (Tarjan, 1975).", ts = "parent, rank"),
                    B("Cheapest network?", "Kruskal's MST", "O(E log E)", "Add cheapest edges that join different sets (Kruskal, 1956).", ts = "sort edges + union-find"),
                    B("Many words on a board?", "Trie + DFS", "O(cells \u00B7 4^L) pruned", "Walk the trie while walking the board; prune dead prefixes.", ts = "word search II"),
                    B("Edge that closes a cycle?", "Union-find check", "O(E \u03B1(n))", "If both ends already share a root, the edge is redundant.", ts = "redundant connection")),
    exit = list(q = "Number of islands with additions over time (land added one cell at a time). Why union-find and not repeated DFS?", points = c("Each addition can merge up to 4 neighbours", "Union-find answers count after every addition", "Path compression + union by rank keep it near-constant", "Repeated DFS would be O(cells) per addition", "Map 2-D cells to 1-D ids"))),
  rangeq = list(input = c("Array + queries", "ranges, updates"), lc = character(0), refs = c("fenwick1994", "bender2000", "clrs2022", "skiena2020"),
    branches = list(B("Static, sums only?", "Prefix sums", "O(1) query", "No updates: precompute once.", ts = "P array"),
                    B("Point updates + sums?", "Fenwick tree", "O(log n) both", "Lowbit jumps cover ranges of powers of two (Fenwick, 1994).", ts = "i += i & -i"),
                    B("Min / max with updates?", "Segment tree", "O(log n) both", "Each node stores its segment's answer.", ts = "combine children"),
                    B("Static min / max?", "Sparse table", "O(1) query, O(n log n) build", "Two overlapping power-of-two blocks cover any range.", ts = "idempotent op"),
                    B("Range updates?", "Lazy segment tree / difference array", "O(log n) / O(1)", "Defer updates until a query needs them.", ts = "lazy tags")),
    exit = list(q = "An array of 10\u2075 values gets 10\u2075 mixed point updates and range-sum queries. Which structure, and why not prefix sums?", points = c("Prefix sums need O(n) per update", "Fenwick tree: O(log n) update and query", "Update walks i += i & -i; query walks i -= i & -i", "Segment tree also works and supports min/max", "Total O((n + q) log n)"))),
  sorting = list(input = c("Collection to order", "or a monotone answer"), lc = c("Binary Search", "Divide & Conquer"), refs = c("knuth1998", "hoare1962", "clrs2022", "python_sort", "sedgewick2011"),
    branches = list(B("Just need it sorted?", "Built-in sort (Timsort)", "O(n log n), stable", "Python's sort is stable and adaptive (Python Software Foundation, 2026).", ts = "key= functions"),
                    B("Equal keys keep order?", "Stable sort (merge)", "O(n log n)", "Stability lets you sort by several keys in passes.", ts = "merge sort"),
                    B("Small integer range?", "Counting / radix sort", "O(n + k)", "Count instead of compare when keys are small.", ts = "buckets"),
                    B("Only the k-th element?", "Quickselect", "O(n) average", "Partition and recurse into one side only (Hoare, 1962).", ts = "partition"),
                    B("Yes/no test monotone in x?", "Binary search on the answer", "O(log range \u00B7 check)", "Find the smallest x that passes.", ts = "capacity, speed")),
    exit = list(q = "Koko eating bananas: find the minimum speed to finish in h hours. Explain binary search on the answer.", points = c("Answer space: speeds 1..max(pile)", "Check(speed): total hours \u2264 h, monotone in speed", "Binary search for the smallest passing speed", "O(n log max)", "Use ceil division correctly"))),
  recursion = list(input = c("Choices to make", "or self-similar data"), lc = c("Backtracking", "Divide & Conquer"), refs = c("clrs2022", "skiena2020", "knuth1998"),
    branches = list(B("All subsets / permutations?", "Backtracking", "O(2\u207F) / O(n!)", "Choose, explore, un-choose.", ts = "path + used"),
                    B("Constraints to satisfy?", "Backtracking + pruning", "much smaller than brute force", "Abandon a branch as soon as it breaks a rule.", ts = "N-Queens columns/diagonals"),
                    B("Split into halves?", "Divide and conquer", "O(n log n) typical", "Solve halves, combine (merge sort, closest pair).", ts = "T(n) = 2T(n/2) + O(n)"),
                    B("Same subproblem twice?", "Memoised recursion", "O(states \u00B7 work)", "Cache results: recursion becomes DP.", ts = "@lru_cache"),
                    B("Tree-shaped input?", "Recurse on children", "O(n)", "The data's shape is the recursion's shape.", ts = "base case = leaf")),
    exit = list(q = "Combination sum (numbers reusable). Write the recursion's state and the pruning you would add.", points = c("State: start index, remaining target, current path", "Reuse allowed: recurse with the same index", "Sort candidates; stop when candidate > remaining", "Record path when remaining == 0", "Copy the path when recording"))),
  dp = list(input = c("Optimise or count", "over choices"), lc = c("1D DP", "Multidimensional DP"), refs = c("bellman1957", "wagner1974", "clrs2022", "kleinberg2006"),
    branches = list(B("Sequence, step by step?", "1-D DP", "O(n)", "dp[i] from dp[i\u22121], dp[i\u22122] (house robber, climbing stairs).", ts = "rolling variables"),
                    B("Two strings?", "2-D table", "O(nm)", "dp[i][j] for prefixes (LCS, edit distance: Wagner and Fischer, 1974).", ts = "i, j prefixes"),
                    B("Capacity / budget?", "Knapsack", "O(n \u00B7 W)", "Item in or out; iterate capacity backwards for 0/1.", ts = "coin change"),
                    B("Grid paths?", "Grid DP", "O(mn)", "Each cell from above and left.", ts = "unique paths, min path sum"),
                    B("Split into intervals?", "Interval DP", "O(n\u00B3)", "Best split point inside [i, j].", ts = "burst balloons")),
    fallback = c("Write the brute-force recursion", "then memoise it", "Find the state, the transition and the base case; the table follows."),
    exit = list(q = "Edit distance between two words. Define the state, transitions and base cases.", points = c("dp[i][j] = cost to turn word1[:i] into word2[:j]", "Equal letters: dp[i\u22121][j\u22121]", "Otherwise 1 + min(insert, delete, replace)", "Base: dp[i][0] = i, dp[0][j] = j", "O(nm) time; O(min(n, m)) space possible"))),
  greedy = list(input = c("Choices with a local rule", "intervals, jumps, costs"), lc = character(0), refs = c("kleinberg2006", "huffman1952", "clrs2022"),
    branches = list(B("Most non-overlapping?", "Sort by end time", "O(n log n)", "Finishing earliest leaves the most room (exchange argument).", ts = "interval scheduling"),
                    B("Can I reach the end?", "Track farthest reach", "O(n)", "If i passes the farthest reach, you are stuck.", ts = "jump game"),
                    B("Combine cheapest first?", "Heap of costs", "O(n log n)", "Huffman merges the two smallest (Huffman, 1952).", ts = "ropes, codes"),
                    B("Balance two constraints?", "Two passes", "O(n)", "Left-to-right then right-to-left (candy).", ts = "candy"),
                    B("Greedy proof fails?", "Switch to DP", "depends", "Coin change with arbitrary coins needs DP.", ts = "counter-example first")),
    exit = list(q = "Gas station: from which start can you complete the circuit? Justify the greedy choice.", points = c("If total gas < total cost, impossible", "Running tank; when it goes negative, restart after this station", "No station in the failed stretch can be a start", "One pass: O(n)", "Unique answer guaranteed by the problem"))),
  bits = list(input = c("Integers as bit patterns", "flags, sets"), lc = c("Bit Manipulation", "Math"), refs = c("warren2012", "knuth1998", "clrs2022"),
    branches = list(B("One value unpaired?", "XOR everything", "O(n), O(1)", "x ^ x = 0, x ^ 0 = x.", ts = "single number"),
                    B("Small n subsets?", "Bitmask enumeration", "O(2\u207F \u00B7 n)", "Bit i set = element i chosen.", ts = "for mask in range(1 << n)"),
                    B("Lowest set bit?", "x & -x, x & (x \u2212 1)", "O(1)", "Isolate or clear the lowest 1 (Warren, 2012).", ts = "power of two"),
                    B("Count set bits?", "Kernighan's loop", "O(set bits)", "Each x &= x \u2212 1 clears one bit.", ts = "bin(x).count('1')"),
                    B("Each bit independently?", "Per-bit counting", "O(32n)", "Count 1s in each position mod k.", ts = "single number II")),
    exit = list(q = "Single Number II: every value appears three times except one. Give an O(n), O(1)-space method.", points = c("Count set bits per position", "Bits of the single value are counts mod 3", "Handle negatives (32-bit two's complement)", "Alternative: ones/twos state machine", "O(32n) time, O(1) space"))),
  random = list(input = c("Need randomness", "fair, weighted, streaming"), lc = character(0), refs = c("vitter1985", "durstenfeld1964", "motwani1995", "knuth1998"),
    branches = list(B("Uniform from a stream?", "Reservoir sampling", "O(n), O(k)", "Keep item t with probability k / t (Vitter, 1985).", ts = "unknown length"),
                    B("Weighted pick?", "Prefix sums + binary search", "O(log n) per pick", "Draw u in [0, total) and find its slot.", ts = "bisect"),
                    B("Shuffle fairly?", "Fisher\u2013Yates", "O(n)", "Swap i with a random j \u2264 i (Durstenfeld, 1964).", ts = "in place"),
                    B("Uniform from a biased source?", "Rejection sampling", "expected O(1)", "Draw, reject outside the target, repeat.", ts = "rand7 \u2192 rand10"),
                    B("O(1) insert, delete, random?", "Array + index map", "O(1) average", "Swap the deleted item with the last one.", ts = "RandomizedSet")),
    exit = list(q = "Pick a random line from a huge log file read once. Prove the method is uniform.", points = c("Reservoir sampling with k = 1", "Keep line t with probability 1/t", "P(line i kept) = 1/i \u00B7 \u220F (1 \u2212 1/t) for t > i = 1/n", "One pass, O(1) memory", "Use a good random source"))),
  systemdesign = list(input = c("A service to design", "traffic, data, latency"), lc = character(0), refs = c("kleppmann2017", "xu2020", "karger1997", "bloom1970"),
    branches = list(B("How big is it?", "Back-of-envelope maths", "QPS, storage, bandwidth", "Numbers decide the architecture.", ts = "DAU \u00D7 actions / 86,400"),
                    B("Spread keys over servers?", "Consistent hashing", "move ~1/n keys on change", "Ring + virtual nodes (Karger <i>et al.</i>, 1997).", ts = "virtual nodes"),
                    B("Hot data, limited memory?", "LRU cache", "O(1) get / put", "Hash map + doubly linked list.", ts = "evict least recent"),
                    B("Too many requests?", "Token bucket", "O(1) per request", "Tokens refill at a rate; bursts up to capacity.", ts = "rate limiting"),
                    B("Is it maybe in the set?", "Bloom filter", "O(k) per op, no false negatives", "k hash bits; small memory, some false positives (Bloom, 1970).", ts = "approximate membership")),
    exit = list(q = "Design a URL shortener's core. Which numbers and data structures do you start with?", points = c("Estimate writes/reads per second and storage over 5 years", "ID generation and base-62 encoding", "Key-value store; cache hot links (LRU)", "Consistent hashing to shard", "Rate limiting and analytics as async"))),
  design = list(input = c("A class to design", "operations + costs"), lc = character(0), refs = c("gamma1994", "clrs2022", "tarjan1985", "aziz2018"),
    branches = list(B("Iterate lazily?", "Iterator with a stack", "O(1) amortised next", "Hold only the path you still need.", ts = "BST iterator"),
                    B("O(1) random element?", "Array + map", "O(1) average", "Map value \u2192 index; swap-delete.", ts = "RandomizedSet"),
                    B("Evict least recent?", "Map + doubly linked list", "O(1) per op", "Move to front on use; drop from the back.", ts = "LRU cache"),
                    B("Track the minimum?", "Stack of (value, min)", "O(1) per op", "Each entry remembers the minimum below it.", ts = "min stack"),
                    B("Queue from stacks?", "Two stacks", "O(1) amortised", "Pour in-stack into out-stack only when empty (Tarjan, 1985).", ts = "amortised analysis")),
    exit = list(q = "Implement an LRU cache with O(1) get and put. Describe the two structures and every pointer change on get.", points = c("Hash map key \u2192 node", "Doubly linked list ordered by recency, with sentinels", "get: unlink node, insert at front", "put: update or insert; evict tail when over capacity", "All operations O(1)")))
)

# ── Mastery: quiz 40% + problems 40% + exit self-check 20% (as in AgentForge) ─
topic_mastery_dsa <- function(tab) {
  q <- db_quiz_best(); quiz <- if (nrow(q) && tab %in% q$topic) q$best[q$topic == tab] else NA
  s <- db_problem_status(); pr <- s[s$topic == tab, , drop = FALSE]
  fam <- TOPIC_EXT[[tab]]$lc %||% character(0); lc <- if (length(fam)) { l <- lc_status(); l[l$family %in% fam, , drop = FALSE] } else NULL
  n_tot <- nrow(pr) + (if (is.null(lc)) 0 else nrow(lc)); n_done <- sum(pr$solved) + (if (is.null(lc)) 0 else sum(lc$done, na.rm = TRUE))
  probs <- if (n_tot) n_done / n_tot else NA
  pts <- length(TOPIC_EXT[[tab]]$exit$points %||% character(0)); ck <- setting_get(paste0("exit_", tab), "")
  ticked <- if (nzchar(ck)) length(strsplit(ck, ",")[[1]]) else 0; exit <- if (pts) ticked / pts else NA
  parts <- c(quiz = quiz, problems = probs, exit = exit); w <- c(quiz = 0.4, problems = 0.4, exit = 0.2)
  m <- if (all(is.na(parts))) NA else sum((ifelse(is.na(parts), 0, parts)) * w)
  list(mastery = m, parts = parts, n_done = n_done, n_tot = n_tot, pr = pr, lc = lc, ticked = ticked, pts = pts)
}

# ── The three new tabs ───────────────────────────────────────────────────────
ext_decide_tab <- function(ns, tab) { x <- TOPIC_EXT[[tab]]
  spec <- decision_flow(paste(TAB_TITLE[[tab]] %||% tab, "\u2014 which technique when?"), x$input, x$branches, x$fallback)
  tech <- data.frame(Clue = vapply(x$branches, `[[`, "", "q"), Technique = vapply(x$branches, function(b) sprintf("<b>%s</b><br><span class='hint'>%s</span>", b$t, b$ts), ""),
                     `Typical cost` = vapply(x$branches, `[[`, "", "c"), `Why it works` = vapply(x$branches, `[[`, "", "why"), check.names = FALSE, stringsAsFactors = FALSE)
  tagList(fluidRow(box(title = "Decision flow \u2014 press Play, or hover any box", status = "primary", solidHeader = TRUE, width = 12,
            tags$p(class = "hint", "Read the clue in the left column; a yes leads to the technique and its cost, a no moves down to the next question. The flow plays by itself until you press a control."),
            flow_ui(spec, ns("decide_flow")))),
          fluidRow(box(title = "The techniques side by side", status = "info", solidHeader = TRUE, width = 12, cplx_table_html(tech))))
}
ext_mastery_tab <- function(ns, tab) { x <- TOPIC_EXT[[tab]]
  tagList(fluidRow(box(title = "Your mastery of this topic", status = "success", solidHeader = TRUE, width = 7, uiOutput(ns("ext_mastery"))),
                   box(title = "Exit question \u2014 answer it out loud, then tick what you covered", status = "warning", solidHeader = TRUE, width = 5,
                       tags$p(tags$b(HTML(x$exit$q))), textAreaInput(ns("ext_exit_txt"), NULL, "", width = "100%", height = "120px", placeholder = "Your answer (kept in this session only)"),
                       checkboxGroupInput(ns("ext_exit_ck"), "A strong answer covers:", choices = setNames(seq_along(x$exit$points), x$exit$points)),
                       tags$p(class = "hint", "Ticks are saved and count for 20% of mastery. Be honest: this is for you."))))
}
ext_refs_tab <- function(tab) { x <- TOPIC_EXT[[tab]]
  fluidRow(box(title = "Read & Cite", status = "primary", solidHeader = TRUE, width = 12, dsa_refs_box(x$refs),
               callout("<b>How to use these.</b> The textbooks explain the technique with proofs; the papers are where the idea first appeared. Interviewers rarely ask for citations, but knowing <i>why</i> an algorithm is correct is what lets you adapt it under pressure.", "info")))
}
cplx_table_html <- function(df) tags$div(class = "table-responsive", tags$table(class = "table cplx-table ext-table", tags$thead(tags$tr(lapply(names(df), tags$th))),
  tags$tbody(lapply(seq_len(nrow(df)), function(i) tags$tr(lapply(df[i, ], function(v) tags$td(HTML(as.character(v)))))))))

topic_tabs <- function(ns, visual, learn, practice) {
  tab <- sub("-$", "", ns("")); x <- TOPIC_EXT[[tab]]
  tabs <- list(tabPanel("\U0001F3AC Visualise", visual), tabPanel("\U0001F4A1 Understand", learn))
  if (!is.null(THEORY[[tab]])) tabs <- c(tabs, list(tabPanel("\U0001F9EE Maths & Theory", theory_tab_ui(ns, tab), value = "theory")))
  if (!is.null(x)) tabs <- c(tabs, list(tabPanel("\U0001F9ED Decide", ext_decide_tab(ns, tab), value = "decide")))
  tabs <- c(tabs, list(tabPanel("\U0001F4DD Practise", practice)))
  if (!is.null(x)) tabs <- c(tabs, list(tabPanel("\U0001F3AF Mastery", ext_mastery_tab(ns, tab), value = "mastery"), tabPanel("\U0001F4DA Read & Cite", ext_refs_tab(tab))))
  tags$div(class = "topic-tabs", do.call(tabsetPanel, c(list(id = ns("tabs"), type = "pills"), tabs)))
}

ext_topic_server <- function(tab, bus) moduleServer(tab, function(input, output, session) {
  x <- TOPIC_EXT[[tab]]
  observeEvent(TRUE, { ck <- setting_get(paste0("exit_", tab), ""); if (nzchar(ck)) updateCheckboxGroupInput(session, "ext_exit_ck", selected = strsplit(ck, ",")[[1]]) }, once = TRUE)
  observeEvent(input$ext_exit_ck, { setting_set(paste0("exit_", tab), paste(input$ext_exit_ck, collapse = ",")); bus$db_tick <- bus$db_tick + 1 }, ignoreNULL = FALSE, ignoreInit = TRUE)
  output$ext_mastery <- renderUI({ bus$db_tick; m <- topic_mastery_dsa(tab); p <- m$parts
    pct <- function(v) if (is.na(v)) "\u2014" else sprintf("%.0f%%", 100 * v)
    lvl <- if (is.na(m$mastery)) "Not started" else if (m$mastery >= 0.8) "Interview-ready" else if (m$mastery >= 0.5) "Getting there" else "Building foundations"
    col <- if (is.na(m$mastery)) COL$pri else if (m$mastery >= 0.8) COL$ok else if (m$mastery >= 0.5) COL$warn else COL$err
    nxt <- NULL; un <- m$pr[!m$pr$solved, , drop = FALSE]
    if (nrow(un)) { un <- un[order(match(un$difficulty, c("Easy", "Medium", "Hard"))), ]; nxt <- tags$button(class = "btn btn-dsa", onclick = js_set("open_problem", sprintf("'%s'", un$id[1])), sprintf("\u25B6 Solve next: %s (%s)", un$title[1], un$difficulty[1])) }
    lc_btn <- if (!is.null(m$lc) && any(!m$lc$done)) tags$button(class = "btn btn-dsa-outline", onclick = js_set("goto_tab", "'leetcode'"), sprintf("\U0001F3C6 LeetCode 150: %d left in this topic's groups", sum(!m$lc$done)), title = paste(x$lc, collapse = ", "))
    tips <- c(if (is.na(p[["quiz"]]) || p[["quiz"]] < 0.8) "Take the quiz on the Practise tab until you score 80% or more.",
              if (!is.na(p[["problems"]]) && p[["problems"]] < 0.6) "Solve more problems: the in-app judge and LeetCode 150 both count.",
              if (is.na(p[["exit"]]) || p[["exit"]] < 1) "Answer the exit question out loud and tick the points you covered.",
              "Use the Decide tab to name the technique before you open each problem.")
    tagList(tags$div(class = "mastery-head", style = sprintf("--mc:%s;", col), tags$div(class = "mastery-num", pct(m$mastery)), tags$div(tags$b(lvl), tags$div(class = "hint", "40% quiz \u00B7 40% problems \u00B7 20% exit question"))),
      tags$div(class = "mastery-bar", tags$div(style = sprintf("width:%s;background:%s;", if (is.na(m$mastery)) "0%" else pct(m$mastery), col))),
      kpi_row(kpi(pct(p[["quiz"]]), "best quiz score", COL$pri), kpi(sprintf("%d / %d", m$n_done, m$n_tot), "problems solved (judge + LeetCode 150)", COL$ok), kpi(sprintf("%d / %d", m$ticked, m$pts), "exit points covered", COL$warn)),
      tags$div(class = "stepper-btns", nxt, lc_btn), callout(paste0("<b>Next best actions</b><br>", paste(tips, collapse = "<br>")), "tip")) })
})

# Topic titles for the flow headings (filled from the catalogue in app.R; fallback to the tab id)
TAB_TITLE <- list(bigo = "Big-O", arrays = "Arrays & Strings", linkedlists = "Linked Lists", stacks = "Stacks & Queues", hashing = "Hash Tables", matrix = "Matrices & Intervals",
                  trees = "Trees & BSTs", heaps = "Heaps", graphs = "Graphs", advanced = "Tries & Union-Find", rangeq = "Range Queries", sorting = "Sorting & Searching",
                  recursion = "Recursion & Backtracking", dp = "Dynamic Programming", greedy = "Greedy", bits = "Bit Manipulation", random = "Randomised Algorithms",
                  systemdesign = "System Design", design = "Iterators & Class Design")

# Checks used by the test script: every flow spec is consistent.
ext_check_flows <- function() { P <- character(0)
  for (tab in names(TOPIC_EXT)) { x <- TOPIC_EXT[[tab]]; s <- decision_flow(tab, x$input, x$branches, x$fallback); ids <- vapply(s$nodes, `[[`, "", "id")
    ek <- vapply(s$edges, function(e) paste0(e$from, ">", e$to), "")
    for (e in s$edges) if (!(e$from %in% ids && e$to %in% ids)) P <- c(P, sprintf("%s: bad edge %s>%s", tab, e$from, e$to))
    for (st in s$steps) { bn <- setdiff(st$nodes, ids); be <- setdiff(st$edges, ek); if (length(bn) || length(be)) P <- c(P, sprintf("%s: step '%s' unknown %s", tab, st$title, paste(c(bn, be), collapse = ","))) }
    for (n in s$nodes) if (nchar(gsub("<[^>]+>", "", n$label)) > 48) P <- c(P, sprintf("%s: label too long: %s", tab, n$label))
    if (!all(x$refs %in% names(DSA_REFS))) P <- c(P, sprintf("%s: unknown refs %s", tab, paste(setdiff(x$refs, names(DSA_REFS)), collapse = ","))) }
  P }

# ── 11.0: String Algorithms topic ───────────────────────────────────────────
DSA_REFS$karp1987 <- hu("Karp, R.M. and Rabin, M.O. (1987) 'Efficient randomized pattern-matching algorithms', <i>IBM Journal of Research and Development</i>, 31(2), pp. 249\u2013260.", "https://doi.org/10.1147/rd.312.0249")
DSA_REFS$manacher1975 <- hu("Manacher, G. (1975) 'A new linear-time \u201Con-line\u201D algorithm for finding the smallest initial palindrome of a string', <i>Journal of the ACM</i>, 22(3), pp. 346\u2013351.", "https://doi.org/10.1145/321892.321896")
DSA_REFS$gusfield1997 <- "Gusfield, D. (1997) <i>Algorithms on strings, trees and sequences: computer science and computational biology</i>. Cambridge: Cambridge University Press."
DSA_REFS$aho1975 <- hu("Aho, A.V. and Corasick, M.J. (1975) 'Efficient string matching: an aid to bibliographic search', <i>Communications of the ACM</i>, 18(6), pp. 333\u2013340.", "https://doi.org/10.1145/360825.360855")
DSA_REFS$bellman1958 <- "Bellman, R. (1958) 'On a routing problem', <i>Quarterly of Applied Mathematics</i>, 16(1), pp. 87\u201390."

TOPIC_EXT$strings <- list(input = c("Find a pattern in text", "or palindromes / repeats"), lc = c("Array / String", "Trie"),
  refs = c("knuth1977", "karp1987", "manacher1975", "gusfield1997", "aho1975", "clrs2022"),
  branches = list(B("One pattern, one text?", "KMP / Z-algorithm", "O(n + m)", "The failure table means the text pointer never goes back (Knuth, Morris and Pratt, 1977).", ts = "lps / z-array"),
                  B("Compare many substrings?", "Rolling hash", "O(1) per window", "Hash windows of length m; confirm equal hashes (Karp and Rabin, 1987).", ts = "Rabin\u2013Karp"),
                  B("Many patterns at once?", "Trie + failure links", "O(n + matches)", "Aho\u2013Corasick runs every pattern in one pass (Aho and Corasick, 1975).", ts = "dictionary"),
                  B("Longest palindrome?", "Manacher / expand centre", "O(n) / O(n\u00B2)", "Mirror radii inside the right-most palindrome (Manacher, 1975).", ts = "centres"),
                  B("Repeated structure?", "Failure function of s", "O(n)", "n \u2212 lps[n\u22121] is the shortest period.", ts = "repeated substring")),
  fallback = c("Compare naively", "when n \u00B7 m is small", "For short inputs, Python's find / in is fine; say why it can be O(n\u00B7m)."),
  exit = list(q = "Find the first index of needle in haystack in linear time, and explain why your method is linear.",
              points = c("Name the naive O(n\u00B7m) bound and its bad input", "Build the failure table (lps) in O(m)", "On mismatch set j = lps[j\u22121]; i never moves back",
                         "Amortised argument: j rises at most n times, so falls at most n times", "Edge cases: empty needle, needle longer than haystack")))
TAB_TITLE$strings <- "String Algorithms"
