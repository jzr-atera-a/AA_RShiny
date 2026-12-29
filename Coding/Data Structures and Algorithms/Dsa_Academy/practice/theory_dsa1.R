# practice/theory_dsa1.R — Maths & Theory pages (part 1): Big-O, arrays, strings, linked lists, stacks, hashing, matrices.
# Maths is LaTeX in raw strings; inline maths in prose is \( … \). See practice/theory_kit.R for the layout.

THEORY$bigo <- th_spec(
  idea = r"-(Big-O is a statement about how a cost function \(T(n)\) grows, ignoring constant factors and small inputs: \(T(n) = O(f(n))\) means some constant multiple of \(f\) eventually bounds \(T\) from above. With \(\Omega\) (lower bound) and \(\Theta\) (tight bound) it lets you compare algorithms before writing them, and turn input limits into a target complexity.)-",
  formulas = list(
    th_f("Big-O (upper bound)", r"-(T(n) = O(f(n)) \iff \exists\, c > 0,\ n_0:\ \forall n \ge n_0,\ 0 \le T(n) \le c\, f(n))-", "Constants and lower-order terms disappear: \\(3n^2 + 10n + 7 = O(n^2)\\)."),
    th_f("Big-Omega and Big-Theta", r"-(T = \Omega(f) \iff \exists\, c>0, n_0: T(n) \ge c f(n);\qquad T = \Theta(f) \iff T = O(f) \wedge T = \Omega(f))-", "Interviewers say \"O\" but usually mean \\(\\Theta\\): the tight growth rate."),
    th_f("Limit test", r"-(\lim_{n\to\infty} \frac{T(n)}{f(n)} = L \;\Rightarrow\; \begin{cases} T = \Theta(f) & 0 < L < \infty \\ T = O(f),\ T \ne \Theta(f) & L = 0 \end{cases})-", "Use L'Hôpital: \\(\\log n / n^{\\varepsilon} \\to 0\\) for every \\(\\varepsilon > 0\\), so logs grow slower than any power."),
    th_f("Master theorem", r"-(T(n) = a\,T(n/b) + \Theta(n^d) \Rightarrow T(n) = \begin{cases} \Theta(n^d) & d > \log_b a \\ \Theta(n^d \log n) & d = \log_b a \\ \Theta(n^{\log_b a}) & d < \log_b a \end{cases})-", "Merge sort: \\(a=2, b=2, d=1\\) gives \\(\\Theta(n\\log n)\\). Binary search: \\(a=1, b=2, d=0\\) gives \\(\\Theta(\\log n)\\)."),
    th_f("Amortised cost (aggregate)", r"-(\hat{c} = \frac{1}{m}\sum_{i=1}^{m} c_i \quad\text{e.g. doubling array: } \sum_{k=0}^{\lfloor\log_2 m\rfloor} 2^k < 2m \Rightarrow \hat c = O(1))-", "Some operations are expensive, but their total over any sequence is small."),
    th_f("Ordering of common classes", r"-(1 \prec \log n \prec \sqrt n \prec n \prec n\log n \prec n^2 \prec n^3 \prec 2^n \prec n! \prec n^n)-")),
  derive = list(
    th_d("Count the work as a sum", r"-(Write the cost as a sum over loops. A double loop over \(j < i\) does \(\sum_{i=1}^{n}(i-1) = \frac{n(n-1)}{2}\) steps, which is \(\Theta(n^2)\).)-", r"-(\sum_{i=1}^{n} i = \frac{n(n+1)}{2},\qquad \sum_{i=0}^{k} 2^i = 2^{k+1}-1,\qquad \sum_{i=1}^{n}\frac1i = \ln n + \gamma + O(1/n))-"),
    th_d("Halving gives a logarithm", r"-(If each step keeps a fraction \(1/b\) of the input, after \(k\) steps \(n/b^k\) remains. It reaches 1 when \(k = \log_b n\). The base only changes a constant: \(\log_b n = \ln n / \ln b\).)-", r"-(\frac{n}{2^k} = 1 \iff k = \log_2 n)-"),
    th_d("Recursion tree for divide and conquer", r"-(Level \(j\) of the tree has \(a^j\) subproblems of size \(n/b^j\), costing \(a^j (n/b^j)^d = n^d (a/b^d)^j\). The total is a geometric series in \(r = a/b^d\): dominated by the root (\(r<1\)), equal at every level (\(r=1\), giving the extra \(\log n\)), or dominated by the leaves (\(r>1\)).)-", r"-(T(n) = n^d \sum_{j=0}^{\log_b n} \left(\frac{a}{b^d}\right)^j)-"),
    th_d("From constraints to a target", r"-(A judge does roughly \(10^8\) simple operations per second (fewer in Python, about \(10^7\)). Solve \(f(n_{\max}) \le 10^8\): for \(n = 10^5\), \(n^2 = 10^{10}\) is too slow but \(n \log_2 n \approx 1.7\times 10^6\) is fine.)-")),
  cost = list(
    th_c("Constant: index, hash lookup (average)", r"-(\(O(1)\))-", r"-(\(O(1)\))-", "independent of n"),
    th_c("Binary search, balanced-tree operation", r"-(\(O(\log n)\))-", r"-(\(O(1)\) or \(O(\log n)\) stack)-", "halves the range each step"),
    th_c("Single pass, hashing all items", r"-(\(O(n)\))-", r"-(\(O(1)\)–\(O(n)\))-", "touch every item a constant number of times"),
    th_c("Comparison sort", r"-(\(O(n\log n)\))-", r"-(\(O(n)\) merge, \(O(\log n)\) quick)-", "matches the \\(\\log_2 n!\\) lower bound"),
    th_c("All pairs", r"-(\(O(n^2)\))-", r"-(\(O(1)\))-", "\\(\\binom n2\\) pairs"),
    th_c("All subsets / permutations", r"-(\(O(2^n)\) / \(O(n!)\))-", r"-(\(O(n)\) recursion depth)-", "the output itself is that large")),
  cost_note = r"-(Memory counts too: an int in a C array is 4–8 bytes, but a Python int object is about 28 bytes plus an 8-byte pointer in the list, so \(10^7\) Python ints take roughly 360 MB.)-",
  theory = list(
    th_s("Why constants are dropped", r"-(Machines differ by constant factors, so asymptotic notation describes the algorithm, not the computer. Constants still matter in practice: an \(O(n\log n)\) sort with a small constant can beat an \(O(n)\) radix sort for moderate \(n\).)-"),
    th_s("Lower bounds", r"-(A decision tree that sorts must have at least \(n!\) leaves, so its height is at least \(\log_2 n! = \Theta(n\log n)\) by Stirling's formula \(\ln n! = n\ln n - n + O(\log n)\). No comparison sort can do better in the worst case.)-"),
    th_s("Amortised versus average", r"-(<b>Amortised</b> is a worst-case guarantee over a sequence (dynamic array append is \(O(1)\) amortised, always). <b>Average</b> is an expectation over random inputs or random choices (quicksort is \(O(n\log n)\) expected but \(O(n^2)\) worst case).)-")),
  widget = th_w("operations and run time for growing n",
    inputs = list(th_i("logn", "input size n = 10<sup>x</sup>, x =", 5, 1, 9, 0.5), th_i("ops", "machine speed: 10<sup>y</sup> simple operations per second, y =", 8, 6, 10, 0.5)),
    out = function(v) { n <- 10^v$logn; s <- 10^v$ops
      f <- c("log₂ n" = log2(n), "n" = n, "n log₂ n" = n * log2(n), "n²" = n^2, "2ⁿ" = if (n <= 1000) 2^n else Inf)
      tt <- function(x) { t <- x / s; if (!is.finite(t)) "longer than the universe" else if (t < 1e-3) sprintf("%.1f µs", t * 1e6) else if (t < 1) sprintf("%.0f ms", t * 1e3) else if (t < 3600) sprintf("%.1f s", t) else if (t < 3.15e7) sprintf("%.1f h", t / 3600) else sprintf("%s years", th_fmt(t / 3.15e7)) }
      vapply(f, tt, "") },
    plot = function(v) { x <- 10^seq(1, 9, length.out = 60); list(x = x, series = list("log₂ n" = log2(x), "n" = x, "n log₂ n" = x * log2(x), "n²" = x^2), xlab = "n", ylab = "operations", logx = TRUE, logy = TRUE, mark = 10^v$logn) },
    note = "On a log-log chart a power n<sup>k</sup> is a straight line of slope k, which is why the Complexity Lab reads the slope of your timings."),
  example = r"-(<b>Problem:</b> \(n \le 2\times10^5\). Is \(O(n\sqrt n)\) safe? \(n^{1.5} = (2\times10^5)^{1.5} \approx 8.9\times10^7\): yes in C++, borderline in Python. \(O(n \log^2 n)\approx 2\times10^5 \cdot 17.6^2 \approx 6.2\times10^7\): similar. \(O(n^2) = 4\times10^{10}\): no.)-")

THEORY$arrays <- th_spec(
  idea = r"-(An array stores \(n\) items of size \(s\) in one contiguous block, so item \(i\) lives at address \(\text{base} + i\cdot s\): one multiplication and one addition give \(O(1)\) random access. Contiguity also means insertion in the middle must shift items, and growth requires copying, which doubling makes cheap on average.)-",
  formulas = list(
    th_f("Address of element i", r"-(\text{addr}(A[i]) = \text{base} + i \cdot s, \qquad \text{addr}(A[i][j]) = \text{base} + (i\cdot m + j)\cdot s)-", "Row-major layout (C, NumPy default). Walking along a row is sequential in memory; walking down a column jumps by \\(m\\cdot s\\) bytes."),
    th_f("Dynamic array growth (factor g)", r"-(\text{total copies after } N \text{ appends} \le \sum_{k\ge 0} \frac{N}{g^k} = \frac{g}{g-1}\,N \;\Rightarrow\; O(1) \text{ amortised})-", "Doubling (\\(g=2\\)) copies at most \\(2N\\) items; CPython grows lists by about 1.125, trading copies for less wasted space."),
    th_f("Binary search iterations", r"-(\text{iterations} \le \lfloor \log_2 n \rfloor + 1)-", "\\(n = 10^9\\) needs at most 30 comparisons."),
    th_f("Prefix sums", r"-(P_0 = 0,\quad P_{i+1} = P_i + a_i,\qquad \sum_{k=l}^{r} a_k = P_{r+1} - P_l)-", "One \\(O(n)\\) pass, then every range sum is \\(O(1)\\)."),
    th_f("Kadane's recurrence", r"-(E_i = \max(a_i,\ E_{i-1} + a_i),\qquad \text{best} = \max_i E_i)-", "\\(E_i\\) is the best sum of a subarray that ends at \\(i\\): either extend the previous one or start again."),
    th_f("Sliding window invariant", r"-(\forall\, r:\quad l(r) = \min\{\,l : \text{window}[l, r] \text{ is valid}\,\},\quad l(r) \text{ non-decreasing})-", "Because \\(l\\) only moves right, both pointers move at most \\(n\\) times: \\(O(n)\\) in total.")),
  derive = list(
    th_d("Why doubling is O(1) amortised", r"-(Resizes happen at sizes \(1, 2, 4, \dots, 2^k \le N\). The copies cost \(1 + 2 + \dots + 2^k = 2^{k+1} - 1 < 2N\). Adding the \(N\) writes, \(N\) appends cost under \(3N\): constant per append. With a potential function \(\Phi = 2\cdot\text{size} - \text{capacity}\), each append has amortised cost 3.)-", r"-(\hat c_i = c_i + \Phi_i - \Phi_{i-1} \le 3)-"),
    th_d("Binary search is correct by invariant", r"-(Keep the invariant \(A[lo-1] < x \le A[hi]\) (with sentinels). Each step sets \(mid = \lfloor (lo+hi)/2 \rfloor\) and keeps the half that preserves it. The interval length \(hi - lo\) at least halves, so the loop ends after \(\lceil \log_2(n+1)\rceil\) steps with \(lo\) at the first position \(\ge x\).)-"),
    th_d("Two pointers on sorted data", r"-(For a pair sum target \(t\) with \(i < j\): if \(A_i + A_j < t\), every pair \((i, j')\) with \(j' \le j\) is also too small, so \(i\) can be discarded. Each step discards a row or a column of the \(n\times n\) pair grid, so at most \(2n\) steps.)-")),
  cost = list(
    th_c("Read or write A[i]", r"-(\(O(1)\))-", r"-(\(n\cdot s\) total)-", "address arithmetic"),
    th_c("Append to a dynamic array", r"-(\(O(1)\) amortised, \(O(n)\) worst)-", r"-(up to \(g\times\) the live data)-", "occasional copy on resize"),
    th_c("Insert or delete at position i", r"-(\(O(n - i)\))-", r"-(\(O(1)\) extra)-", "shifts the tail"),
    th_c("Linear search / binary search", r"-(\(O(n)\) / \(O(\log n)\))-", r"-(\(O(1)\))-", "binary search needs sorted data"),
    th_c("Prefix-sum table", r"-(\(O(n)\) build, \(O(1)\) query)-", r"-(\(O(n)\))-", "one extra array"),
    th_c("Sliding window / two pointers", r"-(\(O(n)\))-", r"-(\(O(1)\) or \(O(k)\) for counts)-", "each pointer moves n times")),
  cost_note = r"-(Cache lines are 64 bytes, so a sequential scan of 4-byte ints loads 16 items per memory access; a random access pattern can be 10–100\(\times\) slower for the same Big-O.)-",
  theory = list(
    th_s("Lower bound for searching", r"-(Any comparison-based search in a sorted array needs \(\lceil\log_2(n+1)\rceil\) comparisons in the worst case: there are \(n+1\) possible answers and each comparison has two outcomes.)-"),
    th_s("Correctness of Kadane", r"-(By induction, \(E_i\) is the maximum over subarrays ending at \(i\): such a subarray is either \([a_i]\) or a subarray ending at \(i-1\) extended by \(a_i\). Every subarray ends somewhere, so \(\max_i E_i\) is the global answer.)-"),
    th_s("Space–time trade-off", r"-(Prefix sums trade \(O(n)\) memory for \(O(1)\) queries. With updates as well, a Fenwick tree keeps \(O(n)\) memory and makes both operations \(O(\log n)\).)-")),
  widget = th_w("dynamic array growth",
    inputs = list(th_i("n", "appends N", 1000, 10, 100000, 10), th_i("g", "growth factor g", 2, 1.1, 4, 0.05)),
    out = function(v) { cap <- 1; copies <- 0; for (k in seq_len(v$n)) if (k > cap) { copies <- copies + cap; cap <- max(cap + 1, ceiling(cap * v$g)) }
      c("copies made" = th_fmt(copies), "copies per append" = sprintf("%.2f", copies / v$n), "bound g/(g−1)" = sprintf("%.2f", v$g / (v$g - 1)), "final capacity" = th_fmt(cap), "unused slots" = sprintf("%.0f%%", 100 * (cap - v$n) / cap)) },
    plot = function(v) { gs <- seq(1.1, 4, by = 0.05); list(x = gs, series = list("copies per append (bound)" = gs / (gs - 1), "worst unused fraction" = 1 - 1 / gs), xlab = "growth factor g", ylab = "", mark = v$g) },
    note = "A bigger factor copies less but wastes more memory; that is the trade-off behind each language's choice."),
  example = r"-(<b>Range sums.</b> \(a = [3, -1, 4, 1, -5]\). \(P = [0, 3, 2, 6, 7, 2]\). The sum of \(a_1..a_3\) is \(P_4 - P_1 = 7 - 3 = 4\) \((= -1 + 4 + 1)\). Kadane on the same array: \(E = [3, 2, 6, 7, 2]\), best \(= 7\).)-")

THEORY$strings <- th_spec(
  idea = r"-(String search asks where a pattern \(p\) of length \(m\) occurs in a text \(t\) of length \(n\). Naively that is \(O(nm)\). KMP and the Z-algorithm reuse the structure of the pattern (its borders) so no text character is examined more than a constant number of times; Rabin–Karp compares fingerprints instead of characters.)-",
  formulas = list(
    th_f("Failure function (borders)", r"-(\pi[i] = \max\{\,k < i+1 : p[0..k-1] = p[i-k+1..i]\,\})-", "The longest proper prefix of \\(p[0..i]\\) that is also its suffix."),
    th_f("Period from the border", r"-(\text{shortest period of } s = n - \pi[n-1])-", "\\(s\\) is a repetition of a block exactly when this period divides \\(n\\) and is smaller than \\(n\\)."),
    th_f("Polynomial rolling hash", r"-(h(s_{i..i+m-1}) = \sum_{k=0}^{m-1} s_{i+k}\, B^{m-1-k} \bmod M,\quad h_{i+1} = \big(h_i - s_i B^{m-1}\big)B + s_{i+m} \bmod M)-", "One slide costs \\(O(1)\\)."),
    th_f("Collision probability", r"-(\Pr[h(x) = h(y)] \le \frac{m-1}{M} \text{ for random } B,\qquad \mathbb{E}[\text{false matches}] \le (n-m+1)\frac{m-1}{M})-", "Two different strings of length \\(m\\) give a polynomial of degree \\(< m\\) in \\(B\\) with at most \\(m-1\\) roots mod a prime \\(M\\)."),
    th_f("Z-array", r"-(Z[i] = \max\{\,k : s[0..k-1] = s[i..i+k-1]\,\})-", "On \\(p\\,\\$\\,t\\), every \\(Z[i] = m\\) marks a match."),
    th_f("Manacher radius", r"-(P[i] = \min\big(r - i,\ P[2c - i]\big) \text{ then expand},\qquad \text{palindromes} = \sum_i \lceil P[i]/2 \rceil)-", "Mirror inside the right-most palindrome \\([c - P[c],\\ r]\\).")),
  derive = list(
    th_d("Why a mismatch can reuse the border", r"-(Suppose \(p[0..j-1]\) matched \(t[i-j..i-1]\) and \(t[i] \ne p[j]\). Any shift that could still match must align a prefix of \(p\) with a suffix of the matched part, i.e. a border of \(p[0..j-1]\). The longest is \(\pi[j-1]\), so set \(j \leftarrow \pi[j-1]\) and keep \(i\).)-"),
    th_d("Linear time by a potential argument", r"-(Let \(\Phi = j\). Each text step raises \(j\) by at most 1, so \(\Phi\) increases at most \(n\) times in total. Each fallback lowers it by at least 1 and \(\Phi \ge 0\), so there are at most \(n\) fallbacks. Total comparisons \(\le 2n\); building \(\pi\) is the same argument on \(p\): \(\le 2m\).)-", r"-(\text{comparisons} \le 2n + 2m = O(n+m))-"),
    th_d("Choosing the modulus", r"-(With \(M \approx 10^9+7\) and a random base, one window collides with probability about \(m/M\). Over \(n = 10^6\) windows of length \(m=10\), the expected number of false matches is about \(10^{-2}\). Double hashing with two moduli squares the probability.)-")),
  cost = list(
    th_c("Naive search", r"-(\(O(nm)\) worst)-", r"-(\(O(1)\))-", "re-reads the text after each mismatch"),
    th_c("KMP: build \\(\\pi\\) + search", r"-(\(O(m) + O(n)\))-", r"-(\(O(m)\))-", "text pointer never moves back"),
    th_c("Z-algorithm on \\(p\\$t\\)", r"-(\(O(n+m)\))-", r"-(\(O(n+m)\))-", "the Z-box right edge only moves right"),
    th_c("Rabin–Karp", r"-(\(O(n+m)\) expected, \(O(nm)\) worst)-", r"-(\(O(1)\))-", "verify on equal hashes"),
    th_c("Manacher", r"-(\(O(n)\))-", r"-(\(O(n)\))-", "right edge only moves right"),
    th_c("Trie of k patterns (Aho–Corasick)", r"-(\(O(\sum m_i + n + \text{matches})\))-", r"-(\(O(\sigma \sum m_i)\))-", "\\(\\sigma\\) = alphabet size")),
  theory = list(
    th_s("Lower bound", r"-(Any algorithm must read every text character in the worst case, so \(\Omega(n)\) is necessary: KMP is optimal up to constants. Boyer–Moore can skip characters and is sublinear on average, but not in the worst case.)-"),
    th_s("Hashing as probability", r"-(Rabin–Karp is a Monte Carlo algorithm if it reports equal hashes without checking (fast, small error), and Las Vegas if it verifies (always right, expected time). Choosing the base at random is what makes the bound hold for every input, not only random ones.)-"),
    th_s("Borders form a chain", r"-(The borders of a string are exactly \(\pi[n-1], \pi[\pi[n-1]-1], \dots\): following the failure links enumerates them all. That is why one table answers 'longest happy prefix', 'shortest period' and 'shortest palindrome'.)-")),
  widget = th_w("naive versus KMP comparisons, and hash collisions",
    inputs = list(th_i("logn", "text length n = 10<sup>x</sup>", 5, 2, 8, 0.5), th_i("m", "pattern length m", 20, 2, 200, 1), th_i("logM", "hash modulus M = 10<sup>y</sup>", 9, 2, 18, 1)),
    out = function(v) { n <- 10^v$logn; m <- v$m
      c("naive worst case" = th_fmt((n - m + 1) * m), "KMP worst case (≤ 2n + 2m)" = th_fmt(2 * n + 2 * m), "speed-up" = sprintf("%s×", th_fmt(((n - m + 1) * m) / (2 * n + 2 * m))),
        "expected false hash matches" = th_fmt((n - m + 1) * (m - 1) / 10^v$logM)) },
    plot = function(v) { x <- 10^seq(2, 8, length.out = 40); m <- v$m; list(x = x, series = list("naive (n−m+1)·m" = pmax(1, (x - m + 1) * m), "KMP 2n + 2m" = 2 * x + 2 * m), xlab = "text length n", ylab = "character comparisons", logx = TRUE, logy = TRUE, mark = 10^v$logn) }),
  example = r"-(<b>\(\pi\) of ABABCABAB:</b> \([0,0,1,2,0,1,2,3,4]\). At index 4 ('C'), the border AB fails to extend; fall back to \(\pi[1] = 0\), then 'C' \(\ne\) 'A' gives 0. The last value 4 means 'ABAB' is both prefix and suffix, so the shortest period is \(9 - 4 = 5\) and the string is not a repetition (5 does not divide 9).)-")

THEORY$linkedlists <- th_spec(
  idea = r"-(A linked list stores each item in its own node with a pointer to the next one. Insertion and deletion at a known node are \(O(1)\) because only pointers change, but finding position \(i\) takes \(i\) hops, and every hop may be a cache miss. Fast and slow pointers turn questions about the shape of the list (middle, cycle) into arithmetic on distances.)-",
  formulas = list(
    th_f("Memory per node", r"-(\text{bytes} = n\,(s_{\text{value}} + p) \quad\text{(singly)},\qquad n\,(s_{\text{value}} + 2p) \quad\text{(doubly)})-", "With 8-byte pointers and 8-byte values a singly linked list uses 2\\(\\times\\) the memory of an array; a Python node object is about 56 bytes."),
    th_f("Access position i", r"-(T_{\text{access}}(i) = \Theta(i),\qquad \mathbb{E}[T] = \Theta(n/2) \text{ for a uniform } i)-"),
    th_f("Floyd: meeting point", r"-(\text{tail } \mu,\ \text{cycle } \lambda:\quad \text{meet after } t \text{ steps with } t \equiv 0 \pmod{\lambda},\ t \ge \mu,\ t \le \mu + \lambda)-", "The fast pointer gains one node per step, so it closes a gap of at most \\(\\lambda\\)."),
    th_f("Floyd: finding the entry", r"-(2t = t + k\lambda \Rightarrow t = k\lambda \Rightarrow \text{from head and meeting point, both reach the entry after } \mu \text{ steps})-"),
    th_f("Middle with two speeds", r"-(\text{slow} = \lfloor n/2 \rfloor \text{ when fast reaches the end})-")),
  derive = list(
    th_d("Why the slow pointer is at the middle", r"-(After \(k\) iterations slow is at index \(k\) and fast at \(2k\). Fast stops when \(2k \ge n-1\), i.e. \(k = \lceil (n-1)/2 \rceil\), which is the middle (the second middle for even \(n\)).)-"),
    th_d("Why Floyd's pointers meet", r"-(Once both are inside the cycle, the distance from slow to fast (going forward) shrinks by 1 each step modulo \(\lambda\). It hits 0 within \(\lambda\) steps, so they meet after at most \(\mu + \lambda\) steps: \(O(n)\) time, \(O(1)\) memory.)-"),
    th_d("Why reset to the head finds the entry", r"-(At the meeting point slow has walked \(t\) and fast \(2t\); their difference \(t\) is a multiple of \(\lambda\). Slow is \(t - \mu\) into the cycle; walking \(\mu\) more steps puts it at \(t \equiv 0\) relative to the entry, which is exactly where a pointer from the head arrives after \(\mu\) steps.)-", r"-((t - \mu) + \mu = t \equiv 0 \pmod{\lambda})-")),
  cost = list(
    th_c("Access / search by value", r"-(\(O(n)\))-", r"-(\(O(1)\))-", "follow next pointers"),
    th_c("Insert / delete after a known node", r"-(\(O(1)\))-", r"-(\(O(1)\))-", "rewire one or two pointers"),
    th_c("Delete a given node (singly)", r"-(\(O(n)\) to find the predecessor)-", r"-(\(O(1)\))-", "doubly linked: \\(O(1)\\)"),
    th_c("Reverse in place", r"-(\(O(n)\))-", r"-(\(O(1)\) iterative, \(O(n)\) recursive stack)-", "three pointers"),
    th_c("Cycle detection: hash set vs Floyd", r"-(\(O(n)\) / \(O(n)\))-", r"-(\(O(n)\) / \(O(1)\))-", "Floyd trades a set for arithmetic"),
    th_c("Merge two sorted lists", r"-(\(O(n+m)\))-", r"-(\(O(1)\))-", "splice nodes, no copies")),
  theory = list(
    th_s("Cache behaviour", r"-(Nodes allocated at different times are scattered in memory. A scan of \(n\) nodes can cost \(n\) cache misses (~100 ns each) versus \(n/16\) for an int array, which is why arrays often win even when Big-O says otherwise.)-"),
    th_s("Where lists win", r"-(LRU caches and schedulers need \(O(1)\) removal of an arbitrary item that a hash map already points to. A doubly linked list plus a hash map gives \(O(1)\) get, put and evict.)-"),
    th_s("Brent's alternative", r"-(Brent's cycle algorithm moves one pointer and teleports the other at powers of two. It finds \(\lambda\) directly and makes about 36% fewer function evaluations than Floyd on average.)-")),
  widget = th_w("memory and scan cost: list versus array",
    inputs = list(th_i("logn", "nodes n = 10<sup>x</sup>", 6, 2, 9, 0.5), th_i("val", "bytes per value", 8, 1, 64, 1), th_i("miss", "cache-miss cost (ns)", 80, 20, 200, 5)),
    out = function(v) { n <- 10^v$logn
      c("array memory" = th_bytes(n * v$val), "singly linked" = th_bytes(n * (v$val + 8)), "doubly linked" = th_bytes(n * (v$val + 16)),
        "scan: array (64-B lines)" = sprintf("%s ms", th_fmt(n / max(1, 64 / v$val) * v$miss / 1e6)), "scan: list (miss per node)" = sprintf("%s ms", th_fmt(n * v$miss / 1e6))) },
    plot = function(v) { x <- 10^seq(2, 9, length.out = 40); list(x = x, series = list("array scan (ms)" = x / max(1, 64 / v$val) * v$miss / 1e6, "list scan (ms)" = x * v$miss / 1e6), xlab = "n", ylab = "ms (worst case, cold cache)", logx = TRUE, logy = TRUE, mark = 10^v$logn) }),
  example = r"-(<b>Cycle example.</b> Tail \(\mu = 3\), cycle \(\lambda = 4\). Slow enters the cycle at step 3; fast is then 3 steps ahead in the cycle, i.e. 1 behind. They meet at step \(t = 4\) (a multiple of 4, at least 3). Reset one pointer to the head: after 3 more steps both are at the entry.)-")

THEORY$stacks <- th_spec(
  idea = r"-(A stack (last in, first out) and a queue (first in, first out) restrict access to the ends, which makes every operation \(O(1)\). Restriction is power: a stack is exactly what you need to match nested structure, evaluate expressions and undo recursion; a monotonic stack keeps only the candidates that can still be an answer.)-",
  formulas = list(
    th_f("Monotonic stack: total work", r"-(\sum_{i=1}^{n} \text{pops}_i \le \sum_{i=1}^{n} \text{pushes}_i = n \Rightarrow T(n) = O(n))-", "Each index is pushed once and popped at most once."),
    th_f("Valid bracket sequences (Catalan)", r"-(C_k = \frac{1}{k+1}\binom{2k}{k} \sim \frac{4^k}{k^{3/2}\sqrt{\pi}})-", "The number of balanced strings of \\(k\\) pairs; generating them all costs \\(\\Theta(k\\,C_k)\\)."),
    th_f("Balance invariant", r"-(b_0 = 0,\quad b_{i} = b_{i-1} \pm 1,\qquad \text{valid} \iff b_i \ge 0\ \forall i \text{ and } b_n = 0)-"),
    th_f("Queue from two stacks (amortised)", r"-(\text{each item: } 1 \text{ push to in},\ \le 1 \text{ move to out},\ 1 \text{ pop} \Rightarrow O(1) \text{ amortised})-"),
    th_f("Little's law (queues in systems)", r"-(L = \lambda\, W)-", "Average items in a queue = arrival rate \\(\\times\\) average wait. 200 requests/s with 50 ms waits means 10 in flight.")),
  derive = list(
    th_d("Next greater element", r"-(Scan left to right with a stack of indices whose values are decreasing. When \(a_i\) arrives, every stacked value smaller than \(a_i\) has found its next greater element: pop and record \(i\). Then push \(i\). The stack stays decreasing, and each index is pushed and popped once.)-"),
    th_d("Why a stack matches brackets", r"-(The most recently opened unmatched bracket is the only one that may close next. That is the LIFO rule, so a stack holding open brackets accepts exactly the well-nested strings: \(O(n)\) time, \(O(n)\) memory worst case.)-"),
    th_d("Largest rectangle in a histogram", r"-(For each bar the widest rectangle of its height spans from the previous smaller bar to the next smaller bar. One monotonic increasing stack yields both boundaries: area \(= h_j\,(i - \text{stack.top} - 1)\) when \(j\) is popped at \(i\).)-", r"-(A = \max_j\ h_j \cdot (R_j - L_j - 1))-")),
  cost = list(
    th_c("Push / pop / peek", r"-(\(O(1)\) amortised)-", r"-(\(O(n)\))-", "dynamic array underneath"),
    th_c("Queue with deque / ring buffer", r"-(\(O(1)\))-", r"-(\(O(n)\))-", "never use list.pop(0): \\(O(n)\\)"),
    th_c("Monotonic stack pass", r"-(\(O(n)\))-", r"-(\(O(n)\))-", "push and pop each item once"),
    th_c("Bracket matching", r"-(\(O(n)\))-", r"-(\(O(n)\), or \(O(1)\) with one bracket type)-", "a counter suffices for one type"),
    th_c("Evaluate postfix expression", r"-(\(O(n)\))-", r"-(\(O(n)\))-", "operands wait on the stack")),
  theory = list(
    th_s("Recursion is a stack", r"-(Every recursive function can be made iterative with an explicit stack of frames; the call stack depth is the recursion depth. Python's default limit is 1000 frames, so deep DFS on \(10^5\) nodes needs an explicit stack.)-"),
    th_s("Monotonic queue", r"-(A deque kept decreasing gives the maximum of every window of size \(k\) in \(O(n)\) total: the front is the maximum, items leave the front when they fall out of the window and leave the back when a larger item arrives.)-"),
    th_s("Queueing theory in one line", r"-(For one server with arrival rate \(\lambda\) and service rate \(\mu\) (M/M/1), the average time in system is \(W = 1/(\mu - \lambda)\): latency explodes as utilisation \(\rho = \lambda/\mu\) approaches 1.)-")),
  widget = th_w("queue latency as utilisation rises (M/M/1)",
    inputs = list(th_i("mu", "service rate μ (requests/s)", 100, 10, 1000, 10), th_i("rho", "utilisation ρ = λ/μ", 0.7, 0.05, 0.98, 0.01)),
    out = function(v) { lam <- v$rho * v$mu; W <- 1 / (v$mu - lam)
      c("arrival rate λ" = sprintf("%s /s", th_fmt(lam)), "time in system W" = sprintf("%s ms", th_fmt(1000 * W)), "items in system L = λW" = th_fmt(lam * W), "waiting in queue" = th_fmt(v$rho^2 / (1 - v$rho))) },
    plot = function(v) { r <- seq(0.05, 0.98, by = 0.01); list(x = r, series = list("time in system (ms)" = 1000 / (v$mu * (1 - r))), xlab = "utilisation ρ", ylab = "ms", mark = v$rho) },
    note = "Little's law L = λW holds for any stable queue, whatever the distributions."),
  example = r"-(<b>Daily temperatures</b> \([73, 74, 75, 71, 69, 72, 76, 73]\): the stack holds indices with decreasing temperatures. At 72 (index 5) it pops 69 (answer 1) and 71 (answer 2). At 76 it pops 72, 75, ... Total pushes 8, total pops 6: linear.)-")

THEORY$hashing <- th_spec(
  idea = r"-(A hash table maps a key to a bucket with a hash function \(h\). If \(h\) spreads keys evenly, the expected number of keys per bucket is the load factor \(\alpha = n/m\), so lookups take \(O(1+\alpha)\) on average. Keep \(\alpha\) bounded by resizing and the table answers 'have I seen this?' in constant expected time.)-",
  formulas = list(
    th_f("Load factor", r"-(\alpha = \frac{n}{m}\qquad (n \text{ keys},\ m \text{ buckets}))-", "Python dicts resize at \\(\\alpha = 2/3\\); Java's HashMap at 0.75."),
    th_f("Chaining: expected probes", r"-(\mathbb{E}[\text{unsuccessful}] = 1 + \alpha,\qquad \mathbb{E}[\text{successful}] = 1 + \frac{\alpha}{2} - \frac{1}{2m})-"),
    th_f("Linear probing (Knuth)", r"-(\mathbb{E}[\text{successful}] \approx \tfrac12\Big(1 + \frac{1}{1-\alpha}\Big),\qquad \mathbb{E}[\text{unsuccessful}] \approx \tfrac12\Big(1 + \frac{1}{(1-\alpha)^2}\Big))-", "Clusters grow, so cost explodes as \\(\\alpha \\to 1\\)."),
    th_f("Birthday bound for collisions", r"-(\Pr[\text{some collision}] \approx 1 - e^{-n^2/(2m)},\qquad \mathbb{E}[\text{colliding pairs}] = \binom{n}{2}\frac1m)-", "With \\(m = 365\\), 23 keys already give a 50% chance."),
    th_f("Universal hashing", r"-(h_{a,b}(x) = \big((a x + b) \bmod p\big) \bmod m,\qquad \Pr_{a,b}[h(x) = h(y)] \le \frac1m)-", "Random \\(a, b\\) defeat adversarial inputs."),
    th_f("Bloom filter false positives", r"-(p \approx \big(1 - e^{-kn/m}\big)^k,\qquad k^* = \frac{m}{n}\ln 2,\qquad m = -\frac{n \ln p}{(\ln 2)^2})-", "About 9.6 bits per key give 1% false positives.")),
  derive = list(
    th_d("Expected chain length", r"-(Let \(X_j = 1\) if key \(j\) lands in the bucket of \(x\). With simple uniform hashing \(\mathbb{E}[X_j] = 1/m\). The chain length is \(\sum_j X_j\), so by linearity of expectation \(\mathbb{E} = n/m = \alpha\). An unsuccessful search reads the whole chain plus the bucket: \(1 + \alpha\).)-", r"-(\mathbb{E}\Big[\sum_{j} X_j\Big] = \sum_j \mathbb{E}[X_j] = \frac{n}{m})-"),
    th_d("Resizing keeps O(1) amortised", r"-(Double \(m\) when \(\alpha\) passes a threshold. Rehashing \(n\) keys costs \(O(n)\), but it happens after \(\Theta(n)\) inserts since the last resize, so each insert pays \(O(1)\) on average, exactly like a dynamic array.)-"),
    th_d("Optimal number of Bloom hashes", r"-(Write \(p = e^{k \ln(1 - e^{-kn/m})}\) and minimise the exponent over \(k\). Setting the derivative to 0 gives \(e^{-kn/m} = 1/2\), i.e. \(k = (m/n)\ln 2\), where \(p = 2^{-k} \approx 0.6185^{m/n}\).)-")),
  cost = list(
    th_c("Insert / lookup / delete", r"-(\(O(1)\) expected, \(O(n)\) worst)-", r"-(\(O(n)\))-", "worst case when all keys collide"),
    th_c("Resize (rehash all)", r"-(\(O(n)\), \(O(1)\) amortised)-", r"-(\(O(n)\) during the copy)-", "geometric growth"),
    th_c("Python dict entry", "—", "≈ 50–100 bytes per key", "hash, key and value pointers plus slack"),
    th_c("Group anagrams (sorted key)", r"-(\(O(n\,k\log k)\))-", r"-(\(O(nk)\))-", "\\(k\\) = word length; a count key gives \\(O(nk)\\)"),
    th_c("Bloom filter", r"-(\(O(k)\))-", r"-(\(\approx 1.44 \log_2(1/p)\) bits per key)-", "no false negatives")),
  theory = list(
    th_s("Worst case and attacks", r"-(If an attacker knows \(h\), they can send keys that all collide, turning \(O(1)\) into \(O(n)\) and a server into a denial of service. Languages randomise string hashing per process (Python's SipHash with a random seed) to prevent this.)-"),
    th_s("Perfect and cuckoo hashing", r"-(For a fixed key set, FKS perfect hashing gives worst-case \(O(1)\) lookups in \(O(n)\) space. Cuckoo hashing gives worst-case \(O(1)\) lookups for dynamic sets with two hash functions and expected \(O(1)\) inserts.)-"),
    th_s("Why hash maps solve so many interview problems", r"-(They turn 'search the past' from \(O(n)\) into \(O(1)\). Two Sum, subarray sum equals \(k\) (prefix sums seen) and longest consecutive sequence all go from \(O(n^2)\) or \(O(n\log n)\) to \(O(n)\).)-")),
  widget = th_w("probes per lookup as the table fills",
    inputs = list(th_i("alpha", "load factor α", 0.7, 0.05, 0.98, 0.01), th_i("bits", "Bloom filter bits per key m/n", 10, 1, 24, 1)),
    out = function(v) { a <- v$alpha; k <- max(1, round(v$bits * log(2)))
      c("chaining hit" = sprintf("%.2f", 1 + a / 2), "chaining miss" = sprintf("%.2f", 1 + a), "linear probing hit" = sprintf("%.2f", 0.5 * (1 + 1 / (1 - a))), "linear probing miss" = sprintf("%.2f", 0.5 * (1 + 1 / (1 - a)^2)),
        "Bloom: best k" = as.character(k), "Bloom false-positive rate" = sprintf("%.3f%%", 100 * (1 - exp(-k / v$bits))^k)) },
    plot = function(v) { a <- seq(0.05, 0.95, by = 0.01); list(x = a, series = list("chaining miss 1+α" = 1 + a, "linear probing hit" = 0.5 * (1 + 1 / (1 - a)), "linear probing miss" = 0.5 * (1 + 1 / (1 - a)^2)), xlab = "load factor α", ylab = "expected probes", logy = TRUE, mark = v$alpha) }),
  example = r"-(<b>Subarray sum equals k.</b> Keep a map from prefix sum to count. At each \(P_r\), the number of subarrays ending at \(r\) with sum \(k\) is the count of earlier prefixes equal to \(P_r - k\). One pass, \(n\) expected-\(O(1)\) lookups: \(O(n)\) instead of \(O(n^2)\).)-")

THEORY$matrix <- th_spec(
  idea = r"-(A matrix is an array of arrays; an interval is a pair on a line. Both reward thinking in coordinates: an index map tells you where element \((i, j)\) goes after a rotation, and sorting intervals by an endpoint turns overlap questions into a single sweep.)-",
  formulas = list(
    th_f("Rotate 90° clockwise", r"-((i, j) \mapsto (j,\ n - 1 - i) \;=\; \text{transpose } (i,j)\mapsto(j,i) \text{ then reverse each row})-", "Doing it in place visits each 4-cycle of cells once: \\(O(n^2)\\) time, \\(O(1)\\) memory."),
    th_f("Anti-diagonals", r"-(\text{cells with } i + j = d,\quad d = 0, \dots, m + n - 2)-", "Main diagonals have constant \\(i - j\\)."),
    th_f("Interval overlap", r"-([a_1, b_1] \cap [a_2, b_2] \ne \emptyset \iff \max(a_1, a_2) \le \min(b_1, b_2))-"),
    th_f("Sweep line: maximum overlap", r"-(\text{depth}(x) = \#\{\text{starts} \le x\} - \#\{\text{ends} < x\},\qquad \text{rooms} = \max_x \text{depth}(x))-", "Sort the \\(2n\\) events once: \\(O(n\\log n)\\)."),
    th_f("2-D prefix sums", r"-(S_{i,j} = a_{i,j} + S_{i-1,j} + S_{i,j-1} - S_{i-1,j-1},\quad \text{sum}(r_1..r_2, c_1..c_2) = S_{r_2 c_2} - S_{r_1-1, c_2} - S_{r_2, c_1-1} + S_{r_1-1,c_1-1})-", "Inclusion–exclusion on rectangles.")),
  derive = list(
    th_d("Why transpose plus reverse rotates", r"-(Transpose sends \((i,j)\) to \((j,i)\). Reversing a row sends column \(c\) to \(n-1-c\), so \((j, i) \mapsto (j, n-1-i)\), which is the clockwise rotation formula.)-"),
    th_d("Greedy sweep for merging intervals", r"-(Sort by start. Keep the current merged interval \([s, e]\). The next interval either starts after \(e\) (no later interval can overlap \([s, e]\) because starts are sorted) or overlaps it and extends \(e\). Each interval is handled once after the sort.)-"),
    th_d("Counting rooms with two sorted lists", r"-(Sort starts and ends separately. Walking both with two pointers, a start before the next end opens a room and an end frees one. The maximum number open at once is the answer; this is the sweep-line depth.)-")),
  cost = list(
    th_c("Traverse m×n (spiral, diagonal)", r"-(\(O(mn)\))-", r"-(\(O(1)\) extra)-", "every cell once"),
    th_c("Rotate n×n in place", r"-(\(O(n^2)\))-", r"-(\(O(1)\))-", "4-cycles of swaps"),
    th_c("Matrix multiplication (naive)", r"-(\(O(n^3)\))-", r"-(\(O(n^2)\))-", "Strassen \\(O(n^{2.807})\\)"),
    th_c("Merge / insert intervals", r"-(\(O(n\log n)\) / \(O(n)\))-", r"-(\(O(n)\))-", "sort dominates"),
    th_c("Meeting rooms (heap or sweep)", r"-(\(O(n\log n)\))-", r"-(\(O(n)\))-", "heap of end times"),
    th_c("2-D prefix sums", r"-(\(O(mn)\) build, \(O(1)\) query)-", r"-(\(O(mn)\))-", "one extra matrix")),
  cost_note = r"-(A dense \(10^4 \times 10^4\) matrix of 8-byte floats is 800 MB. Sparse formats store only non-zeros: CSR uses about \(12\cdot\text{nnz} + 4m\) bytes.)-",
  theory = list(
    th_s("Memory layout matters", r"-(In row-major storage, the loop order <code>for i: for j</code> reads memory sequentially; swapping the loops on a large matrix can be several times slower for the same \(O(mn)\) work. Blocking (tiling) is how fast matrix multiplication keeps data in cache.)-"),
    th_s("Interval graphs", r"-(Overlapping intervals form an interval graph. Its chromatic number (minimum rooms) equals its largest clique (maximum overlap), and both are found by the sweep: a rare case where a hard graph problem is easy.)-"),
    th_s("Lower bound for meeting rooms", r"-(Deciding whether any two of \(n\) intervals overlap needs \(\Omega(n\log n)\) comparisons in the algebraic decision-tree model (it contains element distinctness), so sorting is not wasted work.)-")),
  widget = th_w("dense versus sparse matrix memory",
    inputs = list(th_i("logn", "matrix side n = 10<sup>x</sup>", 4, 2, 6, 0.25), th_i("dens", "density of non-zeros (%)", 1, 0.01, 100, 0.01)),
    out = function(v) { n <- 10^v$logn; nnz <- n * n * v$dens / 100
      c("non-zeros" = th_fmt(nnz), "dense float64" = th_bytes(8 * n * n), "CSR (values + col idx + row ptr)" = th_bytes(12 * nnz + 4 * (n + 1)), "dense mat-vec flops" = th_fmt(2 * n * n), "sparse mat-vec flops" = th_fmt(2 * nnz)) },
    plot = function(v) { d <- 10^seq(-4, 2, length.out = 50); n <- 10^v$logn; list(x = d, series = list("dense (GB)" = rep(8 * n * n / 2^30, 50), "CSR (GB)" = (12 * n * n * d / 100 + 4 * (n + 1)) / 2^30), xlab = "density (%)", ylab = "GB", logx = TRUE, logy = TRUE, mark = v$dens) },
    note = "CSR wins below about two-thirds density (12 bytes per non-zero against 8 per cell)."),
  example = r"-(<b>Meeting rooms</b> \([0,30], [5,10], [15,20]\): events \(0^+, 5^+, 10^-, 15^+, 20^-, 30^-\). Depth goes 1, 2, 1, 2, 1, 0, so 2 rooms.)-")
