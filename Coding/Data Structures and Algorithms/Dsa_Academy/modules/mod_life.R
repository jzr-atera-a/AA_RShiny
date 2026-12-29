# modules/mod_life.R — 13.0: "Algorithms to Live By" (Christian and Griffiths, 2016). One horizontal sub-tab per chapter:
# the computer-science problem, what the authors take from it for everyday life, a playable animation (slider with ▶),
# the key maths, rules of thumb, and how it connects to the rest of DSA Academy.

LIFE_REF <- "Christian, B. and Griffiths, T. (2016) <i>Algorithms to live by: the computer science of human decisions</i>. New York: Henry Holt and Company."

life_card <- function(title, ..., cls = "") tags$div(class = paste("life-card", cls), tags$div(class = "life-card-h", title), tags$div(class = "life-card-b", ...))
life_md <- function(x) tags$div(class = "th-prose", HTML(x))

life_chapter <- function(ns, key, n, title, subtitle, cs, life, rules, maths, controls, outputs, links) {
  tabPanel(sprintf("%d \u00B7 %s", n, title), value = key,
    tags$div(class = "life-head", tags$span(class = "life-n", n), tags$div(tags$h3(title), tags$p(subtitle))),
    fluidRow(
      column(6, life_card("\U0001F4BB The computer-science problem", life_md(cs)),
                life_card("\U0001F9ED What the authors take from it for life", life_md(life), cls = "life-life")),
      column(6, life_card("\u25B6 Play with it", tags$div(class = "life-controls", controls), outputs, cls = "life-anim"))),
    fluidRow(
      column(6, life_card("\U0001F39E General principle, step by step", tags$div(class = "la-host", `data-kind` = "flow",
                 `data-spec` = as.character(jsonlite::toJSON(LIFE_FLOWS[[key]], auto_unbox = TRUE))), cls = "life-flow")),
      column(6, life_card(sprintf("\U0001F3AC %s: the algorithm at work", title), tags$div(class = "la-host", `data-kind` = "scene", `data-scene` = key), cls = "life-scene"))),
    fluidRow(
      column(4, life_card("\U0001F4CF Rules of thumb", tags$ol(class = "life-rules", lapply(rules, function(r) tags$li(HTML(r)))))),
      column(4, life_card("\U0001F9EE The maths", life_md(maths))),
      column(4, life_card("\U0001F517 In DSA Academy", life_md(links), tags$hr(), tags$div(class = "harvard-box", HTML(LIFE_REF))))))
}

life_ui <- function(id) {
  ns <- NS(id)
  tagList(
    topic_hero("\U0001F4DA", "Algorithms to Live By",
      "Brian Christian and Tom Griffiths argue that many everyday dilemmas (when to stop looking, what to keep, how to spend your time, whom to trust) are the same problems computers face, and that the solutions computer scientists found, and the limits they proved, can guide human decisions. Each tab below takes one chapter: the algorithm, the authors' life lesson, and an animation you can play.",
      c("11 chapters", "Playable animations", "Rules of thumb", "The maths behind each lesson", "Computational kindness")),
    tags$div(class = "topic-tabs life-tabs", do.call(tabsetPanel, c(list(id = ns("tabs"), type = "pills"), list(
      tabPanel("0 \u00B7 Introduction", value = "intro",
        fluidRow(column(7, life_card("Why algorithms for life?", life_md(paste0(
          "<p>The book's starting point: an algorithm is simply a finite sequence of steps for solving a problem, and people have always used them: recipes, knitting patterns, rules for when to buy a house. Computer science studies problems where information is limited, time is short and uncertainty is unavoidable, which describes most human decisions.</p>",
          "<p>Two ideas run through every chapter. First, <b>some problems have provably optimal strategies</b> (stop after 37%, schedule by earliest deadline, cache by least recent use), and knowing them removes agonising. Second, for the hard problems that no one can solve exactly, computer science offers <b>good-enough methods</b> (relax the constraints, randomise, accept approximate answers) and shows that settling for them is not a failure but the rational choice.</p>",
          "<p>The conclusion adds an ethical idea, <b>computational kindness</b>: design choices and phrase requests so that other people have easier problems to solve. Offer two concrete times for a meeting instead of asking \u2018when are you free?\u2019; that small change turns an open search into a quick comparison.</p>")))),
          column(5, life_card("The eleven chapters", tags$ol(class = "life-rules",
            tags$li(tags$b("Optimal stopping:"), " when to stop looking"), tags$li(tags$b("Explore/exploit:"), " the latest vs the greatest"),
            tags$li(tags$b("Sorting:"), " making order"), tags$li(tags$b("Caching:"), " forget about it"), tags$li(tags$b("Scheduling:"), " first things first"),
            tags$li(tags$b("Bayes's rule:"), " predicting the future"), tags$li(tags$b("Overfitting:"), " when to think less"),
            tags$li(tags$b("Relaxation:"), " let it slide"), tags$li(tags$b("Randomness:"), " when to leave it to chance"),
            tags$li(tags$b("Networking:"), " how we connect"), tags$li(tags$b("Game theory:"), " the minds of others")),
            tags$div(class = "harvard-box", HTML(LIFE_REF)))))),

      life_chapter(ns, "stop", 1, "Optimal stopping", "When to stop looking and commit",
        "<p>The <b>secretary problem</b>: n applicants arrive in random order; after each interview you must hire or reject them on the spot, and you only learn how they rank against those already seen. Maximise the chance of hiring the very best.</p><p>The optimal strategy is <b>look, then leap</b>: reject the first r applicants whatever their quality, using them only to set a standard; then hire the first one better than all of them. The best cut-off is r \u2248 n/e, about <b>37%</b>, and it succeeds about 37% of the time, however large n is.</p><p>Variants change the answer: if you can measure applicants on an absolute scale (full information), use a <b>threshold rule</b> that falls as options run out; if you can return to a rejected option with some probability, or may be turned down, look for longer or shorter accordingly.</p>",
        "<p>The authors apply it to apartment hunting, to dating (they tell of a mathematician who applied the 37% rule to his own search for a partner), and to selling a house, where each extra offer has a cost and the full-information version gives a threshold price you should accept.</p><p>The deeper lesson is about <b>regret and comfort</b>: following the optimal rule still fails most of the time, and that is not your fault. Studies they cite suggest people tend to stop searching <b>too early</b>, possibly because searching itself costs time. When the clock is part of the cost, stopping sooner is rational.</p>",
        c("With no way to score options absolutely, spend about <b>37%</b> of your search (by time or by count) only looking.", "After that, take the first option better than everything you saw.", "If you <b>can</b> score options (percentiles, prices), use a threshold that lowers as fewer options remain.", "If you can go back to earlier options, look longer; if offers can be refused, look less.", "A good strategy can still fail: judge the process, not the outcome."),
        "<p>With cut-off r, the chance of picking the best of n is</p>\\[ P(r) = \\frac{r}{n}\\sum_{i=r+1}^{n}\\frac{1}{i-1} \\approx -x\\ln x,\\quad x = \\tfrac{r}{n}, \\]<p>maximised at \\(x = 1/e \\approx 0.368\\), where \\(P = 1/e\\).</p>",
        tagList(sliderInput(ns("st_n"), "Applicants n", 5, 200, 40, 1), sliderInput(ns("st_r"), "Look-only phase (% of n)", 0, 100, 37, 1),
                sliderInput(ns("st_t"), "Interview number (press \u25B6)", 1, 40, 1, 1, animate = animationOptions(400)),
                actionButton(ns("st_new"), "\u21BB New random order", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("st_plot"), height = "250px"), uiOutput(ns("st_note")), plotlyOutput(ns("st_curve"), height = "210px")),
        "<p>The full-information version is a dynamic programme like those in <b>Dynamic Programming</b>; the threshold for each remaining option comes from backward induction.</p><p>See <b>Randomised Algorithms</b> for the expectation arguments, and <b>Heaps</b> for keeping a running best.</p>"),

      life_chapter(ns, "bandit", 2, "Explore/exploit", "The latest vs the greatest",
        "<p>The <b>multi-armed bandit</b>: several slot machines pay off with unknown probabilities. Each pull either <b>explores</b> (learns about an arm) or <b>exploits</b> (uses the best arm so far). The goal is the most reward over the whole session.</p><p>Solutions: the <b>Gittins index</b> (optimal for discounted rewards, gives each arm a single score that includes the value of information), <b>Upper Confidence Bound</b> (play the arm whose plausible best case is highest: \u2018optimism in the face of uncertainty\u2019), and <b>Thompson sampling</b>. Regret, the reward lost versus always playing the best arm, can grow only logarithmically with time, and no strategy can do better (Lai and Robbins).</p>",
        "<p>The key variable is <b>how much time you have left</b>. Early on, explore: a new restaurant might become a favourite for years. Near the end of a stay, exploit: go to the place you know you love. The authors connect this to age: young children explore widely, while older adults narrow their social circles to close friends, which fits a shorter remaining horizon rather than a loss of curiosity (the work of Laura Carstensen).</p><p>They also discuss <b>clinical trials</b>, where adaptive designs that shift patients towards the better treatment as evidence comes in can save lives compared with fixed 50/50 allocation, and the \u2018win-stay, lose-shift\u2019 rule as a simple, sensible heuristic.</p>",
        c("Explore more when you have a <b>long horizon</b>; exploit more as the end approaches.", "Be optimistic about options you know little about: give them the benefit of the doubt (UCB).", "Win-stay, lose-shift is a reasonable rule when you must decide quickly.", "Regret grows with time whatever you do; good strategies keep it growing slowly.", "Novelty has value: something new could become your new favourite."),
        "<p>UCB1 plays the arm maximising</p>\\[ \\bar x_a + \\sqrt{\\frac{2\\ln t}{n_a}}, \\]<p>with regret \\(O\\big(\\sum_a \\ln T/\\Delta_a\\big)\\). A fixed 50/50 test has regret \\(T\\Delta/2\\), linear in \\(T\\).</p>",
        tagList(sliderInput(ns("bd_p1"), "Arm A payout rate", 0, 1, 0.45, 0.01), sliderInput(ns("bd_p2"), "Arm B payout rate", 0, 1, 0.55, 0.01),
                sliderInput(ns("bd_eps"), "\u03B5 for \u03B5-greedy", 0, 0.5, 0.1, 0.01),
                sliderInput(ns("bd_t"), "Pulls so far (press \u25B6)", 10, 2000, 10, 10, animate = animationOptions(250)), actionButton(ns("bd_new"), "\u21BB New run", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("bd_plot"), height = "260px"), uiOutput(ns("bd_note"))),
        "<p>The same maths drives online A/B tests and recommenders: see the AgentForge release and recommender pages, and <b>Randomised Algorithms</b> for Chernoff bounds.</p>"),

      life_chapter(ns, "sort", 3, "Sorting", "Making order, and when not to",
        "<p>Sorting n items by comparison needs at least \\(\\log_2 n! \\approx n\\log_2 n\\) comparisons. Bubble and insertion sort take \\(O(n^2)\\); merge sort reaches \\(O(n\\log n)\\); bucket sorts can beat that when only rough order is needed.</p><p>The other half of the chapter is <b>the trade-off between sorting and searching</b>: sorting is an investment that pays off only if you will search the result often. Google sorts the web because billions of searches follow; your bookshelf may not need it.</p><p>The authors also treat <b>tournaments as sorting algorithms</b>: single elimination finds the champion with few games but can't fairly rank second place (the true second-best may lose early to the winner, as Lewis Carroll complained about tennis); round robin is fair but needs \\(O(n^2)\\) games.</p>",
        "<p>Mess is not always a failure: if you rarely search, sorting wastes more time than it saves, so <b>err on the side of messiness</b>. A pile of papers can even be efficient (see Caching).</p><p>In social life, <b>dominance hierarchies</b> are sorting: animals fight to establish order, and the cost of the fights is the cost of comparisons. A shared, objective measure (a race instead of a fight, a benchmark instead of a debate) lets a group sort itself with far less conflict. Pecking orders and rankings among people work the same way.</p>",
        c("Sort only if you will search often enough to repay the effort.", "When you must sort, use an n log n method (split, sort halves, merge), not repeated comparisons.", "Single-elimination brackets find a winner cheaply but rank everyone else poorly.", "Replace fights with races: an objective scale removes most pairwise conflicts.", "Rough order (buckets) is often enough and much cheaper."),
        "<p>Comparisons needed: lower bound \\(\\log_2 n!\\); merge sort \\(\\le n\\lceil\\log_2 n\\rceil\\); bubble sort \\(\\binom{n}{2}\\). A single-elimination tournament of n players has exactly \\(n-1\\) games; round robin has \\(\\binom{n}{2}\\).</p>",
        tagList(selectInput(ns("so_alg"), "Algorithm", c("Bubble sort", "Insertion sort", "Merge sort")), sliderInput(ns("so_n"), "Items", 6, 40, 16, 1),
                sliderInput(ns("so_t"), "Step (press \u25B6)", 1, 400, 1, 1, animate = animationOptions(120)), actionButton(ns("so_new"), "\u21BB Shuffle", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("so_plot"), height = "240px"), uiOutput(ns("so_note")), plotlyOutput(ns("so_cmp"), height = "190px")),
        "<p>The <b>Sorting</b> topic animates these algorithms step by step and proves the n log n bound in its Maths & Theory tab.</p>"),

      life_chapter(ns, "cache", 4, "Caching", "Forget about it",
        "<p>A cache is a small fast memory in front of a large slow one. When it is full, which item should be evicted? <b>Belady's algorithm</b> (evict the item needed furthest in the future) is optimal but needs to see the future. In practice, <b>Least Recently Used</b> (LRU) comes close, because recent use predicts future use; random eviction and FIFO do worse.</p><p>Computer memory is a <b>hierarchy</b> of caches (registers, L1, L2, RAM, disk), each larger and slower than the last.</p>",
        "<p>The authors use caching to tidy closets (keep what you used recently close at hand; store things near where you use them, as computer architects place caches near processors), and to defend the <b>pile of papers</b>: always putting the item you just used on top of the pile is LRU, and Yukio Noguchi's filing system does exactly that, a self-organising list that is near-optimal.</p><p>Most strikingly, they argue that what looks like <b>memory decline with age</b> may partly be the cost of searching a much larger store: older people have more to search through, so retrieval takes longer (they cite work by Michael Ramscar). Human memory's forgetting curve matches the statistics of how often things come up again in the world.</p>",
        c("Keep close what you used recently; that is LRU, and it is nearly optimal.", "Store things near where they are used.", "A pile with the last-used item on top is a near-optimal filing system.", "When you forget a name, it may be a full cache, not a failing brain.", "Ask what you will need next, not what you might someday need."),
        "<p>Hit ratio \\(h\\) gives average access time \\(h\\,t_{\\text{cache}} + (1-h)\\,t_{\\text{slow}}\\). LRU is \\(k\\)-competitive: on any sequence it misses at most \\(k\\) times as often as Belady's optimum with the same cache size (Sleator and Tarjan, 1985).</p>",
        tagList(sliderInput(ns("ca_k"), "Cache size (slots)", 1, 8, 3, 1), sliderInput(ns("ca_len"), "Requests", 10, 60, 30, 1), sliderInput(ns("ca_skew"), "Locality (higher = more repeats)", 0, 2, 1, 0.1),
                sliderInput(ns("ca_t"), "Request number (press \u25B6)", 1, 60, 1, 1, animate = animationOptions(350)), actionButton(ns("ca_new"), "\u21BB New requests", class = "btn-dsa-outline")),
        tagList(uiOutput(ns("ca_vis")), plotlyOutput(ns("ca_plot"), height = "220px")),
        "<p>The <b>Data-Structure Design</b> topic builds an O(1) LRU cache (hash map + doubly linked list), LeetCode 146.</p>"),

      life_chapter(ns, "sched", 5, "Scheduling", "First things first",
        "<p>Single-machine scheduling has exact answers once you say what you are minimising:</p><ul><li><b>Maximum lateness</b>: do tasks in order of <b>earliest due date</b>.</li><li><b>Number of late tasks</b>: <b>Moore's algorithm</b>: go by due date, and whenever a task would be late, drop the longest task scheduled so far.</li><li><b>Sum of completion times</b>: <b>shortest processing time</b> first; with priorities, order by importance divided by time.</li></ul><p>Add dependencies, release times or several machines and most of these become NP-hard. Computers also face <b>priority inversion</b> (a low-priority task blocks a high-priority one, as on NASA's Mars Pathfinder), <b>context-switching</b> costs, and <b>thrashing</b>: so much switching that no work gets done.</p>",
        "<p>The first lesson is to <b>decide what you are optimising</b> before ordering a to-do list. Getting the most tasks done fast favours small tasks, which can look like procrastination: doing easy things first minimises the number of open tasks, not their importance. Weight tasks by importance per unit of time instead.</p><p>Second, <b>responsiveness costs throughput</b>. Every switch has an overhead; checking email constantly is thrashing. The authors recommend <b>interrupt coalescing</b>: batch interruptions (one email session a day, set hours) and decide the minimum time slice that keeps you productive.</p>",
        c("Choose the goal first: lateness, number of late tasks, or total waiting.", "Deadlines that matter: earliest due date first.", "As many done as possible: shortest first, dropping the longest when you fall behind.", "Weight by importance ÷ time to avoid doing only the easy things.", "Batch interruptions; switching has a real cost."),
        "<p>SPT is optimal for \\(\\sum C_j\\) by an exchange argument: swapping adjacent tasks with \\(p_a > p_b\\) lowers the total by \\(p_a - p_b\\). Weighted version: sort by \\(w_j/p_j\\) descending (Smith's rule).</p>",
        tagList(selectInput(ns("sc_rule"), "Order tasks by", c("Earliest due date", "Shortest processing time", "Importance ÷ time", "Moore's algorithm (fewest late)", "Arrival order")),
                sliderInput(ns("sc_n"), "Tasks", 3, 12, 7, 1), actionButton(ns("sc_new"), "\u21BB New tasks", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("sc_plot"), height = "260px"), uiOutput(ns("sc_note"))),
        "<p>Greedy exchange arguments like these are taught in the <b>Greedy Algorithms</b> topic; Moore's algorithm uses a max-heap of durations (see <b>Heaps</b>).</p>"),

      life_chapter(ns, "bayes", 6, "Bayes's rule", "Predicting the future",
        "<p>Bayes's rule updates beliefs with evidence: posterior \u221D likelihood \u00D7 prior. With almost no data, <b>Laplace's rule of succession</b> estimates the chance of success after \\(w\\) wins in \\(n\\) tries as \\((w+1)/(n+2)\\).</p><p>The <b>Copernican principle</b> (J. Richard Gott): if you see something at a random moment of its life, expect it to last about as long again as it already has. With better priors, predictions follow the shape of the distribution:</p><ul><li><b>Power-law</b> quantities (city sizes, box-office takes): the <b>multiplicative rule</b>, multiply what you have seen by a constant.</li><li><b>Normal</b> quantities (lifespans, film lengths): the <b>average rule</b>, predict near the average, and a bit beyond your current value if you are past it.</li><li><b>Erlang / memoryless</b> quantities (waiting for a call back): the <b>additive rule</b>, always expect a constant amount more.</li></ul>",
        "<p>The authors report experiments by Griffiths and Tenenbaum showing that people's everyday predictions (how long a cake will bake, how long a reign will last) closely match Bayesian predictions with the right prior: our intuitions already encode real-world statistics.</p><p>The catch is that our priors come from what we hear, and the news over-represents rare events, so <b>protect your priors</b>. They also reinterpret the famous marshmallow test: children who stopped waiting may have been reasoning sensibly about unreliable adults, since when the promised reward never seems to arrive, the additive rule says to give up.</p>",
        c("Little data: estimate (wins + 1) / (tries + 2).", "Know your prior's shape: power law → multiply, normal → average, memoryless → add.", "Seen something last t? With no other information expect about t more.", "Beware priors shaped by news; rare events are over-reported.", "Patience is rational only if the reward is reliable."),
        "<p>\\[ P(H\\mid D) = \\frac{P(D\\mid H)\\,P(H)}{P(D)},\\qquad \\hat p = \\frac{w+1}{n+2}. \\]<p>Under Gott's argument, the total lifetime \\(T\\) given current age \\(t\\) satisfies \\(P(T > 2t) = 1/2\\).</p>",
        tagList(selectInput(ns("by_prior"), "What kind of quantity?", c("Power law (e.g. box-office takes)", "Normal (e.g. lifespans)", "Memoryless (e.g. waiting times)")),
                sliderInput(ns("by_t"), "Observed so far t", 1, 100, 20, 1), sliderInput(ns("by_w"), "Rule of succession: wins", 0, 20, 3, 1), sliderInput(ns("by_n"), "… out of tries", 0, 20, 3, 1)),
        tagList(plotlyOutput(ns("by_plot"), height = "260px"), uiOutput(ns("by_note"))),
        "<p>The Maths & Theory tab of <b>Randomised Algorithms</b> covers expectation and tail bounds; the AgentForge evaluation pages use Bayesian corrections for noisy judges.</p>"),

      life_chapter(ns, "overfit", 7, "Overfitting", "When to think less",
        "<p>A model with too many parameters fits the noise in its data, not the signal: it describes the past perfectly and predicts the future badly. Training error keeps falling with complexity; test error falls then rises. Defences: <b>cross-validation</b> (hold some data back to test), <b>regularisation</b> (penalise complexity, as the Lasso does), and <b>early stopping</b> (stop training before the model memorises).</p>",
        "<p>The authors' surprising conclusion is that <b>thinking more is not always better</b>. When data is noisy or the future uncertain, a simpler decision rule generalises better: Darwin's famous pro-and-con list about marriage was short, and that was enough. Over-optimising for a measurable proxy leads to absurd results (they discuss incentive schemes and gaming of metrics), and evolution itself works like a regulariser, keeping organisms from over-fitting to one environment.</p><p>In practice: the more uncertain the situation, the earlier you should stop deliberating, and a quick first impression can beat a long analysis.</p>",
        c("When data is scarce or noisy, prefer simpler explanations.", "Test ideas on cases you didn't use to form them.", "Penalise complexity: each extra factor must earn its place.", "Stop deliberating earlier when the future is very uncertain.", "Beware optimising a measurable proxy instead of the real goal."),
        "<p>Expected test error = bias\\(^2\\) + variance + noise. Ridge regression minimises \\(\\|y - X\\beta\\|^2 + \\lambda\\|\\beta\\|^2\\); the Lasso uses \\(\\lambda\\|\\beta\\|_1\\), which sets weak coefficients exactly to zero.</p>",
        tagList(sliderInput(ns("of_deg"), "Polynomial degree (press \u25B6)", 0, 12, 1, 1, animate = animationOptions(700)), sliderInput(ns("of_noise"), "Noise", 0, 1, 0.3, 0.05),
                sliderInput(ns("of_n"), "Data points", 8, 60, 15, 1), actionButton(ns("of_new"), "\u21BB New data", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("of_plot"), height = "240px"), plotlyOutput(ns("of_err"), height = "200px"), uiOutput(ns("of_note"))),
        "<p>AgentForge's ML pages cover cross-validation, regularisation and early stopping in depth.</p>"),

      life_chapter(ns, "relax", 8, "Relaxation", "Let it slide",
        "<p>Many real problems (the <b>travelling salesman</b>, seating plans, scheduling with constraints) are NP-hard: no known algorithm solves them exactly in reasonable time. <b>Relaxation</b> drops or softens constraints to get an easier problem whose answer guides the real one:</p><ul><li><b>Constraint relaxation</b>: solve without some rules (a minimum spanning tree is a relaxed tour and gives a lower bound).</li><li><b>Continuous relaxation</b>: allow fractional answers (half a fire truck), then round.</li><li><b>Lagrangian relaxation</b>: turn hard rules into penalties you may pay.</li></ul>",
        "<p>The authors apply it to a wedding seating plan (a real example of an exact solution that took a computer a long time) and to life plans: when stuck, ask <b>\u2018what would I do if I couldn't fail / if money were no object?\u2019</b>, a constraint relaxation that shows what you really want, then add the constraints back. Treating some rules as costs rather than absolute limits (breaking a minor commitment for a much bigger gain) is Lagrangian relaxation.</p><p>Good-enough solutions found quickly are often better than perfect ones found too late.</p>",
        c("Stuck? Drop a constraint and solve the easier problem first.", "Use the relaxed answer as a bound: how good could it possibly be?", "Allow fractions, then round sensibly.", "Turn some rules into prices you are willing to pay.", "A good answer now often beats a perfect one later."),
        "<p>For a metric TSP, MST weight \\(\\le\\) optimal tour \\(\\le 2\\times\\) MST (the tree-doubling tour). Lagrangian: \\(\\min_x f(x) + \\lambda\\,(g(x) - b)\\) gives a lower bound for every \\(\\lambda \\ge 0\\).</p>",
        tagList(sliderInput(ns("rl_n"), "Cities", 5, 40, 14, 1), sliderInput(ns("rl_k"), "2-opt improvement passes (press \u25B6)", 0, 30, 0, 1, animate = animationOptions(500)),
                actionButton(ns("rl_new"), "\u21BB New map", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("rl_plot"), height = "300px"), uiOutput(ns("rl_note"))),
        "<p>Minimum spanning trees (Kruskal, Prim) are in the <b>Graphs</b> topic; approximation and greedy bounds in <b>Greedy Algorithms</b>.</p>"),

      life_chapter(ns, "random", 9, "Randomness", "When to leave it to chance",
        "<p>Randomised algorithms use chance to solve problems that are hard to solve deterministically. <b>Monte Carlo</b> methods (named by Stanislaw Ulam, who thought of them while playing solitaire) estimate a quantity by sampling instead of computing it exactly; <b>Miller\u2013Rabin</b> tests primality with a tiny, controllable error.</p><p>For optimisation, <b>hill climbing</b> gets stuck on local peaks; adding randomness helps: <b>random restarts</b>, <b>jitter</b>, and <b>simulated annealing</b>, which accepts worse moves with a probability that falls as the \u2018temperature\u2019 cools, so it explores widely early and settles later.</p>",
        "<p>Sampling is often the best way to understand something too complex to analyse: try it and count. The authors note that serendipity and creativity have been described as a random search with selection, and suggest deliberately adding <b>random jitter</b> to your routines (a random restaurant, a random book) to escape local optima in life. Early in a search, be willing to make moves that look worse; as time runs out, be more conservative, like annealing.</p>",
        c("When analysis is hard, sample: simulate and count.", "If you're stuck at a local best, jump randomly and try again.", "Accept worse moves early, fewer later (annealing).", "A little randomness in routines finds better options.", "Randomness with known error rates is reliable, not reckless."),
        "<p>Monte Carlo error falls as \\(\\sigma/\\sqrt{N}\\). Annealing accepts a worse move of size \\(\\Delta\\) with probability \\(e^{-\\Delta/T}\\).</p>",
        tagList(sliderInput(ns("rn_T0"), "Starting temperature", 0, 5, 2, 0.1), sliderInput(ns("rn_t"), "Steps (press \u25B6)", 1, 300, 1, 1, animate = animationOptions(60)),
                sliderInput(ns("rn_N"), "Monte Carlo samples for \u03C0", 50, 5000, 500, 50), actionButton(ns("rn_new"), "\u21BB New run", class = "btn-dsa-outline")),
        tagList(plotlyOutput(ns("rn_plot"), height = "230px"), uiOutput(ns("rn_note")), plotlyOutput(ns("rn_pi"), height = "220px")),
        "<p>The <b>Randomised Algorithms</b> topic covers reservoir sampling, Fisher\u2013Yates, Monte Carlo error and Chernoff bounds.</p>"),

      life_chapter(ns, "net", 10, "Networking", "How we connect",
        "<p>The internet sends messages as small <b>packets</b> over unreliable links. TCP confirms delivery with <b>acknowledgements</b>, and controls speed with <b>additive increase, multiplicative decrease</b> (AIMD): grow the sending rate by a little each round while things work, halve it when a packet is lost. The result is a sawtooth that shares bandwidth fairly. When many senders collide, <b>exponential backoff</b> (wait twice as long after each failure, with randomness) prevents everyone retrying at once.</p><p><b>Bufferbloat</b>: large buffers that queue packets instead of dropping them make the network slower, because senders never get the loss signal and latency balloons.</p>",
        "<p>The authors find these ideas in human communication. <b>Exponential backoff</b> is a humane way to handle unreliable people or offenders: a probation programme in Hawaii (HOPE) used swift, certain, escalating consequences rather than rare harsh ones. <b>AIMD</b> suggests how organisations might promote and demote: gradual increases, sharp corrections, an alternative to the Peter principle.</p><p>Listeners' small acknowledgements (\u2018mm-hmm\u2019, nods) are <b>backchannels</b> that keep stories flowing; without them speakers falter. And a constantly growing inbox is bufferbloat: it is better to <b>drop</b> some requests openly than to queue them all with ever-growing delay.</p>",
        c("Increase slowly while things go well; cut back sharply when they don't.", "After repeated failures, wait longer each time, with some randomness.", "Acknowledge what you receive; feedback keeps communication flowing.", "Don't let queues grow without limit: say no early instead of answering very late.", "Escalating, predictable responses work better than rare drastic ones."),
        "<p>AIMD: \\(w \\leftarrow w + a\\) per round, \\(w \\leftarrow b\\,w\\) on loss (TCP: \\(a = 1, b = 1/2\\)). Exponential backoff waits a random time in \\([0, 2^k)\\) slots after the \\(k\\)-th collision.</p>",
        tagList(sliderInput(ns("nt_cap"), "Link capacity", 10, 100, 40, 1), sliderInput(ns("nt_n"), "Senders sharing the link", 1, 4, 2, 1),
                sliderInput(ns("nt_t"), "Rounds (press \u25B6)", 5, 200, 5, 1, animate = animationOptions(120))),
        tagList(plotlyOutput(ns("nt_plot"), height = "260px"), uiOutput(ns("nt_note"))),
        "<p>Queues, Little's law and utilisation are in the Maths & Theory tabs of <b>Stacks & Queues</b> and <b>System Design</b>; AgentForge's architecture page covers retries with jittered back-off.</p>"),

      life_chapter(ns, "games", 11, "Game theory", "The minds of others",
        "<p>When others also choose, the best move depends on theirs. A <b>Nash equilibrium</b> is a set of strategies where no one gains by changing alone; every finite game has one, but finding it can be computationally hard. In the <b>prisoner's dilemma</b>, defecting is each player's best response, so both defect and both end up worse off than if they had cooperated. The <b>price of anarchy</b> measures how much worse selfish equilibria are than the best cooperative outcome.</p><p><b>Mechanism design</b> changes the game itself so that selfish play leads to good outcomes: in a <b>Vickrey (second-price) auction</b>, bidding your true value is the best strategy, so no one needs to out-think anyone.</p>",
        "<p>The authors' examples: \u2018unlimited vacation\u2019 policies can lead everyone to take less leave, because no one wants to look less committed, a tragedy of the commons that a mandatory minimum fixes. <b>Information cascades</b>: when people act on what others did rather than on their own information, bubbles and stampedes follow, so share your private information and treat crowds' actions with care.</p><p>The big lesson: rather than trying to out-think others (the recursion \u2018I think that you think\u2026\u2019 has no end), <b>change the game</b> so that honest, simple strategies are best. This connects to the book's closing theme of <b>computational kindness</b>.</p>",
        c("If everyone's best move leads to a bad outcome, change the rules, not the players.", "Prefer mechanisms where telling the truth is the best strategy.", "Set minimums (vacation, effort) to stop races to the bottom.", "Don't follow the crowd blindly; share your own information.", "Be computationally kind: give others easy, clear choices."),
        "<p>Prisoner's dilemma payoffs satisfy \\(T > R > P > S\\) (temptation, reward, punishment, sucker); defect is dominant. In a second-price auction, bidding your value \\(v\\) weakly dominates any other bid.</p>",
        tagList(selectInput(ns("gm_a"), "Strategy A", c("Tit for tat", "Always cooperate", "Always defect", "Random", "Grudger")),
                selectInput(ns("gm_b"), "Strategy B", c("Always defect", "Tit for tat", "Always cooperate", "Random", "Grudger"), selected = "Always defect"),
                sliderInput(ns("gm_t"), "Rounds played (press \u25B6)", 1, 50, 1, 1, animate = animationOptions(250)), sliderInput(ns("gm_noise"), "Mistake rate", 0, 0.3, 0, 0.01)),
        tagList(plotlyOutput(ns("gm_plot"), height = "240px"), uiOutput(ns("gm_note")), uiOutput(ns("gm_tour"))),
        "<p>Equilibria and repeated games relate to the stock-trading state machines in <b>Dynamic Programming</b>; AgentForge's multi-agent page discusses coordination and incentives between agents.</p>")
    ))))
  )
}

life_server <- function(id, progress = NULL) moduleServer(id, function(input, output, session) {
  pl <- function(p, xt = "", yt = "", ...) p %>% layout(xaxis = list(title = xt, gridcolor = "#E2E8F0", zeroline = FALSE), yaxis = list(title = yt, gridcolor = "#E2E8F0", zeroline = FALSE),
    legend = list(orientation = "h", y = -0.38), margin = list(l = 50, r = 10, t = 10, b = 60), paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", ...) %>% config(displaylogo = FALSE)
  note <- function(x) tags$div(class = "life-note th-prose", HTML(x))
  C <- list(a = "#4F46E5", b = "#10B981", c = "#F59E0B", d = "#EF4444", g = "#94A3B8")

  # 1 Optimal stopping
  st_seed <- reactiveVal(1); observeEvent(input$st_new, st_seed(st_seed() + 1))
  observeEvent(input$st_n, updateSliderInput(session, "st_t", max = input$st_n, value = 1))
  st <- reactive({ set.seed(st_seed()); n <- input$st_n; list(v = sample(n), n = n, r = floor(n * input$st_r / 100)) })
  output$st_plot <- renderPlotly({ s <- st(); t <- min(input$st_t, s$n); r <- s$r
    best_look <- if (r > 0) max(s$v[seq_len(r)]) else 0
    pick <- which(seq_len(s$n) > r & s$v > best_look)[1]
    col <- ifelse(seq_len(s$n) > t, "#E2E8F0", ifelse(seq_len(s$n) <= r, C$g, C$a))
    if (!is.na(pick) && pick <= t) col[pick] <- C$b
    plot_ly(x = seq_len(s$n), y = s$v, type = "bar", marker = list(color = col), hoverinfo = "text", text = sprintf("applicant %d: rank score %d", seq_len(s$n), s$v)) %>%
      add_segments(x = 0.5, xend = s$n + 0.5, y = best_look, yend = best_look, line = list(color = C$c, dash = "dot"), inherit = FALSE, name = "best in look phase", showlegend = FALSE) %>%
      pl("applicants in order of arrival", "quality (n = best)") })
  output$st_note <- renderUI({ s <- st(); t <- min(input$st_t, s$n); r <- s$r
    best_look <- if (r > 0) max(s$v[seq_len(r)]) else 0
    pick <- which(seq_len(s$n) > r & s$v > best_look)[1]
    msg <- if (t <= r) sprintf("Interview %d of %d: still in the <b>look</b> phase (first %d). Best seen so far: %d.", t, s$n, r, max(s$v[seq_len(t)]))
           else if (is.na(pick) || pick > t) sprintf("Interview %d: <b>leap</b> phase. Waiting for someone better than %d.", t, best_look)
           else sprintf("Hired applicant %d with quality %d (best possible %d): <b>%s</b>.", pick, s$v[pick], s$n, if (s$v[pick] == s$n) "the very best" else "not the best this time")
    if (is.na(pick) && t >= s$n) msg <- "Nobody beat the look phase's best: you end up with the last applicant (a failure for this rule)."
    note(msg) })
  output$st_curve <- renderPlotly({ n <- input$st_n; r <- 0:(n - 1)
    P <- vapply(r, function(k) if (k == 0) 1 / n else (k / n) * sum(1 / (k:(n - 1))), 1)
    plot_ly(x = 100 * r / n, y = P, type = "scatter", mode = "lines", line = list(color = C$a, width = 3), name = "chance of the best") %>%
      add_markers(x = input$st_r, y = P[min(length(P), floor(n * input$st_r / 100) + 1)], marker = list(color = C$c, size = 11), name = "your cut-off") %>%
      pl("look-only phase (% of n)", "P(pick the best)") })

  # 2 Explore / exploit
  bd_seed <- reactiveVal(1); observeEvent(input$bd_new, bd_seed(bd_seed() + 1))
  bd <- reactive({ set.seed(bd_seed()); T <- 2000; p <- c(input$bd_p1, input$bd_p2); R <- matrix(runif(T * 2) < rep(p, each = T), T, 2)
    run <- function(choose) { n <- c(0, 0); s <- c(0, 0); reg <- numeric(T); got <- 0
      for (t in 1:T) { a <- choose(t, n, s); r <- R[t, a]; n[a] <- n[a] + 1; s[a] <- s[a] + r; reg[t] <- t * max(p) - (got <- got + p[a]) }
      reg }
    eps <- input$bd_eps
    list(p = p,
      greedy = run(function(t, n, s) if (any(n == 0)) which(n == 0)[1] else if (runif(1) < eps) sample(2, 1) else which.max(s / n)),
      ucb = run(function(t, n, s) if (any(n == 0)) which(n == 0)[1] else which.max(s / n + sqrt(2 * log(t) / n))),
      ts = run(function(t, n, s) which.max(rbeta(2, 1 + s, 1 + n - s))),
      ab = run(function(t, n, s) if (t <= 1000) (t %% 2) + 1 else which.max(s / pmax(n, 1)))) })
  output$bd_plot <- renderPlotly({ b <- bd(); t <- 1:input$bd_t
    plot_ly(x = t, y = b$greedy[t], type = "scatter", mode = "lines", name = "\u03B5-greedy", line = list(color = C$c)) %>%
      add_lines(y = b$ucb[t], name = "UCB", line = list(color = C$a)) %>% add_lines(y = b$ts[t], name = "Thompson", line = list(color = C$b)) %>%
      add_lines(y = b$ab[t], name = "50/50 test, then commit", line = list(color = C$d, dash = "dot")) %>% pl("pulls", "regret (expected payouts lost)") })
  output$bd_note <- renderUI({ b <- bd(); t <- input$bd_t
    note(sprintf("After %d pulls the expected payouts lost are: \u03B5-greedy %.1f, UCB %.1f, Thompson %.1f, fixed 50/50 test %.1f. Adaptive strategies stop wasting pulls on the worse arm as evidence builds up; their regret flattens, while a fixed test keeps paying until it ends.", t, b$greedy[t], b$ucb[t], b$ts[t], b$ab[t])) })

  # 3 Sorting
  so_seed <- reactiveVal(1); observeEvent(input$so_new, so_seed(so_seed() + 1))
  so <- reactive({ set.seed(so_seed()); a <- sample(input$so_n); frames <- list(list(a = a, hi = integer(0), cmp = 0)); cmp <- 0
    add <- function(a, hi) frames[[length(frames) + 1]] <<- list(a = a, hi = hi, cmp = cmp)
    alg <- input$so_alg
    if (alg == "Bubble sort") { n <- length(a); for (i in 1:(n - 1)) for (j in 1:(n - i)) { cmp <- cmp + 1; if (a[j] > a[j + 1]) { tmp <- a[j]; a[j] <- a[j + 1]; a[j + 1] <- tmp }; add(a, c(j, j + 1)) } }
    else if (alg == "Insertion sort") { for (i in 2:length(a)) { j <- i; while (j > 1) { cmp <- cmp + 1; if (a[j - 1] > a[j]) { tmp <- a[j]; a[j] <- a[j - 1]; a[j - 1] <- tmp; add(a, c(j - 1, j)); j <- j - 1 } else { add(a, c(j - 1, j)); break } } } }
    else { ms <- function(lo, hi) { if (lo >= hi) return(); mid <- (lo + hi) %/% 2; ms(lo, mid); ms(mid + 1, hi); L <- a[lo:mid]; R <- a[(mid + 1):hi]; k <- lo; i <- 1; j <- 1
        while (i <= length(L) && j <= length(R)) { cmp <<- cmp + 1; if (L[i] <= R[j]) { a[k] <<- L[i]; i <- i + 1 } else { a[k] <<- R[j]; j <- j + 1 }; add(a, k); k <- k + 1 }
        while (i <= length(L)) { a[k] <<- L[i]; i <- i + 1; k <- k + 1 }; while (j <= length(R)) { a[k] <<- R[j]; j <- j + 1; k <- k + 1 }; add(a, lo:hi) }
      ms(1, length(a)) }
    frames })
  observeEvent(so(), updateSliderInput(session, "so_t", max = length(so()), value = 1))
  output$so_plot <- renderPlotly({ f <- so(); k <- min(input$so_t, length(f)); fr <- f[[k]]
    col <- rep(C$a, length(fr$a)); col[fr$hi] <- C$c; if (k == length(f)) col[] <- C$b
    plot_ly(x = seq_along(fr$a), y = fr$a, type = "bar", marker = list(color = col)) %>% pl("position", "value") })
  output$so_note <- renderUI({ f <- so(); k <- min(input$so_t, length(f)); n <- input$so_n
    note(sprintf("Step %d of %d \u00B7 comparisons so far: <b>%d</b>. For n = %d the lower bound is \u2308log\u2082 n!\u2309 = %d; bubble sort always makes n(n\u22121)/2 = %d.",
      k, length(f), f[[k]]$cmp, n, ceiling(lgamma(n + 1) / log(2)), n * (n - 1) / 2)) })
  output$so_cmp <- renderPlotly({ n <- 2:200
    plot_ly(x = n, y = n * (n - 1) / 2, type = "scatter", mode = "lines", name = "bubble n(n\u22121)/2", line = list(color = C$d)) %>%
      add_lines(y = n * ceiling(log2(n)), name = "merge \u2264 n\u2308log\u2082 n\u2309", line = list(color = C$a)) %>% add_lines(y = lgamma(n + 1) / log(2), name = "lower bound log\u2082 n!", line = list(color = C$b, dash = "dot")) %>%
      add_lines(y = n - 1, name = "single-elimination games n\u22121", line = list(color = C$c)) %>% pl("items or players n", "comparisons / games") })

  # 4 Caching
  ca_seed <- reactiveVal(1); observeEvent(input$ca_new, ca_seed(ca_seed() + 1))
  observeEvent(input$ca_len, updateSliderInput(session, "ca_t", max = input$ca_len, value = 1))
  ca <- reactive({ set.seed(ca_seed()); m <- 10; w <- (1:m)^(-input$ca_skew); req <- sample(m, input$ca_len, TRUE, prob = w); k <- input$ca_k
    sim <- function(policy) { cache <- integer(0); last <- c(); hits <- logical(length(req)); states <- list()
      for (t in seq_along(req)) { x <- req[t]
        if (x %in% cache) { hits[t] <- TRUE } else if (length(cache) < k) { cache <- c(cache, x) } else {
          v <- switch(policy,
            LRU = cache[which.min(vapply(cache, function(c) max(which(req[1:(t - 1)] == c)), 1))],
            FIFO = cache[1],
            Belady = cache[which.max(vapply(cache, function(c) { f <- which(req[-(1:t)] == c); if (length(f)) f[1] else Inf }, 1))])
          cache <- c(setdiff(cache, v), x) }
        states[[t]] <- cache }
      list(hits = hits, states = states) }
    list(req = req, LRU = sim("LRU"), FIFO = sim("FIFO"), Belady = sim("Belady")) })
  output$ca_vis <- renderUI({ s <- ca(); t <- min(input$ca_t, length(s$req))
    row <- function(nm) { st <- s[[nm]]; tags$div(class = "life-cache-row", tags$b(nm), lapply(sort(st$states[[t]]), function(v) tags$span(class = "life-slot", v)),
      tags$span(class = if (st$hits[t]) "life-hit" else "life-miss", if (st$hits[t]) "hit" else "miss"), tags$span(class = "hint", sprintf(" %d hits so far", sum(st$hits[1:t])))) }
    tags$div(tags$div(class = "life-reqs", lapply(seq_along(s$req), function(i) tags$span(class = paste("life-req", if (i == t) "now" else if (i < t) "past" else ""), s$req[i]))),
      row("Belady"), row("LRU"), row("FIFO")) })
  output$ca_plot <- renderPlotly({ s <- ca(); t <- seq_along(s$req)
    plot_ly(x = t, y = cumsum(s$Belady$hits), type = "scatter", mode = "lines", name = "Belady (sees the future)", line = list(color = C$b)) %>%
      add_lines(y = cumsum(s$LRU$hits), name = "LRU", line = list(color = C$a)) %>% add_lines(y = cumsum(s$FIFO$hits), name = "FIFO", line = list(color = C$d)) %>% pl("request", "hits so far") })

  # 5 Scheduling
  sc_seed <- reactiveVal(1); observeEvent(input$sc_new, sc_seed(sc_seed() + 1))
  sc_tasks <- reactive({ set.seed(sc_seed()); n <- input$sc_n; p <- sample(1:6, n, TRUE); d <- sort(sample(3:(3 * n), n)); w <- sample(1:5, n, TRUE)
    data.frame(task = LETTERS[1:n], p = p, due = sample(d), w = w) })
  sc_order <- reactive({ d <- sc_tasks(); r <- input$sc_rule
    if (r == "Earliest due date") order(d$due) else if (r == "Shortest processing time") order(d$p) else if (r == "Importance ÷ time") order(-d$w / d$p)
    else if (r == "Arrival order") seq_len(nrow(d)) else {
      o <- order(d$due); keep <- integer(0); late <- integer(0); tt <- 0
      for (i in o) { keep <- c(keep, i); tt <- tt + d$p[i]; if (tt > d$due[i]) { j <- keep[which.max(d$p[keep])]; keep <- setdiff(keep, j); tt <- tt - d$p[j]; late <- c(late, j) } }
      c(keep, late) } })
  output$sc_plot <- renderPlotly({ d <- sc_tasks(); o <- sc_order(); end <- cumsum(d$p[o]); start <- end - d$p[o]; late <- end > d$due[o]
    plot_ly() %>% add_bars(x = d$p[o], y = d$task[o], base = start, orientation = "h", marker = list(color = ifelse(late, C$d, C$b)),
        text = sprintf("%s: %d long, due %d, importance %d%s", d$task[o], d$p[o], d$due[o], d$w[o], ifelse(late, " (late)", "")), hoverinfo = "text", name = "task") %>%
      add_markers(x = d$due[o], y = d$task[o], marker = list(symbol = "line-ns-open", size = 16, color = "#0F172A"), name = "due date") %>%
      layout(yaxis = list(categoryorder = "array", categoryarray = rev(d$task[o]))) %>% pl("time", "") })
  output$sc_note <- renderUI({ d <- sc_tasks(); o <- sc_order(); end <- cumsum(d$p[o]); late <- pmax(0, end - d$due[o])
    note(sprintf("Order: <b>%s</b> \u00B7 late tasks: <b>%d</b> \u00B7 maximum lateness: <b>%d</b> \u00B7 sum of completion times: <b>%d</b> \u00B7 weighted completion: <b>%d</b>. Each rule wins on its own goal: try them all.",
      paste(d$task[o], collapse = " \u2192 "), sum(late > 0), max(late), sum(end), sum(end * d$w[o]))) })

  # 6 Bayes
  output$by_plot <- renderPlotly({ t <- input$by_t; ts <- 1:100; k <- input$by_prior
    pred <- function(t) if (grepl("^Power", k)) 2 * t else if (grepl("^Normal", k)) max(75, t + 5 * exp(-(t - 75) / 20) * (t > 75)) else t + 30
    y <- vapply(ts, pred, 1)
    plot_ly(x = ts, y = y, type = "scatter", mode = "lines", line = list(color = C$a, width = 3), name = "predicted total") %>%
      add_lines(y = ts, name = "observed so far", line = list(color = C$g, dash = "dot")) %>% add_markers(x = t, y = pred(t), marker = list(color = C$c, size = 12), name = "your case") %>%
      pl("observed so far t", "predicted total") })
  output$by_note <- renderUI({ t <- input$by_t; k <- input$by_prior; w <- min(input$by_w, input$by_n); n <- input$by_n
    rule <- if (grepl("^Power", k)) sprintf("<b>Multiplicative rule</b>: about %d (roughly double what you've seen, Gott's Copernican estimate).", 2 * t)
            else if (grepl("^Normal", k)) sprintf("<b>Average rule</b>: about %d (stay near the average of about 75; past it, expect only a little more).", round(max(75, t + 5 * exp(-(t - 75) / 20) * (t > 75))))
            else sprintf("<b>Additive rule</b>: about %d (always a constant amount more, here 30, however long you've waited).", t + 30)
    note(paste0(rule, sprintf("<br>Rule of succession: after %d successes in %d tries, the chance the next one succeeds is (%d + 1)/(%d + 2) = <b>%.2f</b>.", w, n, w, n, (w + 1) / (n + 2)))) })

  # 7 Overfitting
  of_seed <- reactiveVal(1); observeEvent(input$of_new, of_seed(of_seed() + 1))
  of <- reactive({ set.seed(of_seed()); n <- input$of_n; x <- sort(runif(n, -1, 1)); f <- function(x) sin(2.5 * x); y <- f(x) + rnorm(n, 0, input$of_noise)
    xt <- runif(200, -1, 1); yt <- f(xt) + rnorm(200, 0, input$of_noise); list(x = x, y = y, xt = xt, yt = yt, f = f) })
  fitp <- function(d, deg) { if (deg == 0) return(function(z) rep(mean(d$y), length(z))); m <- lm(d$y ~ poly(d$x, min(deg, length(d$x) - 2), raw = TRUE)); function(z) as.numeric(cbind(1, outer(z, 1:min(deg, length(d$x) - 2), `^`)) %*% ifelse(is.na(coef(m)), 0, coef(m))) }
  output$of_plot <- renderPlotly({ d <- of(); g <- seq(-1, 1, length.out = 200); h <- fitp(d, input$of_deg); yy <- pmin(3, pmax(-3, h(g)))
    plot_ly(x = d$x, y = d$y, type = "scatter", mode = "markers", marker = list(color = C$a, size = 8), name = "data") %>%
      add_lines(x = g, y = yy, name = sprintf("degree %d fit", input$of_deg), line = list(color = C$c, width = 3)) %>% add_lines(x = g, y = d$f(g), name = "true pattern", line = list(color = C$b, dash = "dot")) %>%
      layout(yaxis = list(range = c(-2.5, 2.5))) %>% pl("x", "y") })
  errs <- reactive({ d <- of(); t(vapply(0:12, function(k) { h <- fitp(d, k); c(mean((h(d$x) - d$y)^2), mean((h(d$xt) - d$yt)^2)) }, c(0, 0))) })
  output$of_err <- renderPlotly({ e <- errs()
    plot_ly(x = 0:12, y = e[, 1], type = "scatter", mode = "lines+markers", name = "error on the data used to fit", line = list(color = C$a)) %>%
      add_lines(y = pmin(e[, 2], 5), name = "error on new data", line = list(color = C$d)) %>% add_markers(x = input$of_deg, y = min(5, e[input$of_deg + 1, 2]), marker = list(size = 12, color = C$c), name = "your degree") %>%
      layout(yaxis = list(type = "log")) %>% pl("polynomial degree (complexity)", "mean squared error") })
  output$of_note <- renderUI({ e <- errs(); best <- which.min(e[, 2]) - 1
    note(sprintf("Degree %d: fitting error %.3f, error on new data %.3f. The best degree here is <b>%d</b>; beyond it the curve starts fitting the noise. Fewer data points or more noise push the best choice simpler.", input$of_deg, e[input$of_deg + 1, 1], e[input$of_deg + 1, 2], best)) })

  # 8 Relaxation (TSP)
  rl_seed <- reactiveVal(1); observeEvent(input$rl_new, rl_seed(rl_seed() + 1))
  rl <- reactive({ set.seed(rl_seed()); n <- input$rl_n; P <- matrix(runif(2 * n), n); D <- as.matrix(dist(P))
    inT <- c(TRUE, rep(FALSE, n - 1)); edges <- NULL; best <- D[1, ]; from <- rep(1, n)          # Prim's MST
    for (k in 2:n) { best[inT] <- Inf; j <- which.min(best); edges <- rbind(edges, c(from[j], j)); inT[j] <- TRUE; upd <- D[j, ] < best & !inT; best[upd] <- D[j, upd]; from[upd] <- j }
    tour <- 1; left <- 2:n; while (length(left)) { j <- left[which.min(D[tail(tour, 1), left])]; tour <- c(tour, j); left <- setdiff(left, j) }   # nearest neighbour
    len <- function(t) sum(D[cbind(t, c(t[-1], t[1]))]); tours <- list(tour)
    for (pass in 1:30) { improved <- FALSE; for (i in 2:(n - 1)) for (j in (i + 1):n) { t2 <- tour; t2[i:j] <- rev(t2[i:j]); if (len(t2) < len(tour) - 1e-9) { tour <- t2; improved <- TRUE } }; tours[[pass + 1]] <- tour; if (!improved) { for (q in (pass + 2):31) tours[[q]] <- tour; break } }
    list(P = P, edges = edges, mst = sum(D[edges]), tours = tours, len = len) })
  output$rl_plot <- renderPlotly({ r <- rl(); t <- r$tours[[min(input$rl_k + 1, length(r$tours))]]; tc <- c(t, t[1])
    p <- plot_ly() %>% add_paths(x = r$P[tc, 1], y = r$P[tc, 2], line = list(color = C$a, width = 3), name = "tour")
    for (e in seq_len(nrow(r$edges))) p <- p %>% add_segments(x = r$P[r$edges[e, 1], 1], xend = r$P[r$edges[e, 2], 1], y = r$P[r$edges[e, 1], 2], yend = r$P[r$edges[e, 2], 2], line = list(color = C$c, dash = "dot", width = 2), showlegend = e == 1, name = "relaxation: minimum spanning tree")
    p %>% add_markers(x = r$P[, 1], y = r$P[, 2], marker = list(size = 9, color = "#0F172A"), name = "cities") %>% layout(xaxis = list(showticklabels = FALSE), yaxis = list(showticklabels = FALSE, scaleanchor = "x")) %>% pl("", "") })
  output$rl_note <- renderUI({ r <- rl(); t <- r$tours[[min(input$rl_k + 1, length(r$tours))]]; L <- r$len(t)
    note(sprintf("Tour length <b>%.3f</b> after %d improvement passes; the relaxed problem (a spanning tree, no need to return) has length <b>%.3f</b>, so the best tour is at least that. This tour is within <b>%.0f%%</b> of that bound, and the true optimum lies between them.", L, input$rl_k, r$mst, 100 * (L / r$mst - 1))) })

  # 9 Randomness
  rn_seed <- reactiveVal(1); observeEvent(input$rn_new, rn_seed(rn_seed() + 1))
  f_land <- function(x) sin(3 * x) + 0.6 * sin(9 * x) + 0.3 * x
  rn <- reactive({ set.seed(rn_seed()); x <- -2.5; xs <- x; T0 <- input$rn_T0
    for (s in 1:300) { T <- T0 * (1 - s / 300) + 1e-6; y <- x + rnorm(1, 0, 0.35); y <- max(-3, min(3, y)); d <- f_land(y) - f_land(x)
      if (d > 0 || runif(1) < exp(d / T)) x <- y; xs <- c(xs, x) }
    list(xs = xs) })
  output$rn_plot <- renderPlotly({ r <- rn(); k <- min(input$rn_t + 1, length(r$xs)); g <- seq(-3, 3, length.out = 300)
    plot_ly(x = g, y = f_land(g), type = "scatter", mode = "lines", line = list(color = C$g), name = "landscape (higher is better)") %>%
      add_markers(x = r$xs[1:k], y = f_land(r$xs[1:k]), marker = list(color = C$a, size = 4, opacity = 0.35), name = "visited") %>%
      add_markers(x = r$xs[k], y = f_land(r$xs[k]), marker = list(color = C$c, size = 14), name = "now") %>% pl("choice", "value") })
  output$rn_note <- renderUI({ r <- rn(); k <- min(input$rn_t + 1, length(r$xs)); T <- input$rn_T0 * (1 - (k - 1) / 300)
    note(sprintf("Step %d \u00B7 temperature %.2f \u00B7 current value %.2f (best possible about %.2f). With temperature 0 this is plain hill climbing and usually gets stuck on the nearest peak; a warmer start lets it cross valleys before settling.", k - 1, max(T, 0), f_land(r$xs[k]), max(f_land(seq(-3, 3, length.out = 3000))))) })
  output$rn_pi <- renderPlotly({ set.seed(rn_seed() + 99); N <- input$rn_N; x <- runif(N); y <- runif(N); inside <- x^2 + y^2 <= 1
    plot_ly(x = x, y = y, type = "scatter", mode = "markers", marker = list(size = 4, color = ifelse(inside, C$b, C$d)), showlegend = FALSE) %>%
      layout(title = list(text = sprintf("Monte Carlo: \u03C0 \u2248 4 \u00D7 %d / %d = %.4f (error about %.3f)", sum(inside), N, 4 * mean(inside), 4 * sqrt(mean(inside) * (1 - mean(inside)) / N)), font = list(size = 12)),
             yaxis = list(scaleanchor = "x")) %>% pl("", "") })

  # 10 Networking (AIMD)
  output$nt_plot <- renderPlotly({ cap <- input$nt_cap; n <- input$nt_n; Tm <- input$nt_t; w <- matrix(1, Tm, n); w[1, ] <- seq(1, 10, length.out = n)
    for (t in 2:Tm) { tot <- sum(w[t - 1, ]); w[t, ] <- if (tot > cap) pmax(1, w[t - 1, ] / 2) else w[t - 1, ] + 1 }
    p <- plot_ly(); cols <- c(C$a, C$b, C$c, C$d)
    for (i in 1:n) p <- p %>% add_lines(x = 1:Tm, y = w[, i], name = sprintf("sender %d", i), line = list(color = cols[i]))
    p %>% add_lines(x = 1:Tm, y = rowSums(w), name = "total", line = list(color = "#0F172A", dash = "dot")) %>% add_lines(x = c(1, Tm), y = c(cap, cap), name = "capacity", line = list(color = C$g)) %>% pl("round", "sending rate") })
  output$nt_note <- renderUI({ note(sprintf("Each sender adds 1 per round while the total fits, and halves when the link (capacity %d) overflows. Start them unequal and watch: the halving shrinks the larger rate more, so the senders drift towards an equal, fair share, the classic AIMD sawtooth.", input$nt_cap)) })

  # 11 Game theory (iterated prisoner's dilemma)
  strat <- function(name, mine, theirs) { k <- length(theirs)
    switch(name, "Always cooperate" = "C", "Always defect" = "D", "Random" = sample(c("C", "D"), 1), "Tit for tat" = if (k == 0) "C" else theirs[k], "Grudger" = if ("D" %in% theirs) "D" else "C") }
  pay <- function(a, b) if (a == "C" && b == "C") c(3, 3) else if (a == "C") c(0, 5) else if (b == "C") c(5, 0) else c(1, 1)
  play <- function(A, B, n, noise, seed = 1) { set.seed(seed); ha <- hb <- character(0); sa <- sb <- numeric(0)
    for (t in 1:n) { a <- strat(A, ha, hb); b <- strat(B, hb, ha); if (runif(1) < noise) a <- setdiff(c("C", "D"), a); if (runif(1) < noise) b <- setdiff(c("C", "D"), b)
      p <- pay(a, b); ha <- c(ha, a); hb <- c(hb, b); sa <- c(sa, p[1]); sb <- c(sb, p[2]) }
    list(ha = ha, hb = hb, sa = sa, sb = sb) }
  gm <- reactive(play(input$gm_a, input$gm_b, 50, input$gm_noise))
  output$gm_plot <- renderPlotly({ g <- gm(); t <- 1:input$gm_t
    plot_ly(x = t, y = cumsum(g$sa)[t], type = "scatter", mode = "lines+markers", name = paste("A:", input$gm_a), line = list(color = C$a), marker = list(color = ifelse(g$ha[t] == "C", C$b, C$d))) %>%
      add_trace(y = cumsum(g$sb)[t], name = paste("B:", input$gm_b), line = list(color = C$c), marker = list(color = ifelse(g$hb[t] == "C", C$b, C$d))) %>% pl("round", "total points (dots: green = cooperate, red = defect)") })
  output$gm_note <- renderUI({ g <- gm(); t <- input$gm_t
    note(sprintf("After %d rounds: A has %d, B has %d. Payoffs per round: both cooperate 3 each, both defect 1 each, a lone defector 5 and the sucker 0. Defecting wins any single round, yet mutual cooperation earns the most over time.", t, sum(g$sa[1:t]), sum(g$sb[1:t]))) })
  output$gm_tour <- renderUI({ S <- c("Tit for tat", "Always cooperate", "Always defect", "Random", "Grudger")
    tot <- setNames(numeric(5), S); for (a in S) for (b in S) tot[a] <- tot[a] + sum(play(a, b, 50, input$gm_noise, seed = 7)$sa)
    o <- order(-tot)
    tags$div(class = "life-tour", tags$b("Round-robin tournament (each strategy meets every strategy, 50 rounds): "),
             paste(sprintf("%s %d", S[o], tot[o]), collapse = " \u00B7 "),
             tags$p(class = "hint", "Nice, retaliating, forgiving strategies such as tit for tat tend to do well, as in Robert Axelrod's famous tournaments.")) })
})
