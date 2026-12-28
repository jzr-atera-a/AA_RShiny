# content/g7c_infer_interview.R — Integration of the "AI Engineering Prep" and "MTS Frontier AI Prep" apps, part 2:
#   g6 gains "LLM Inference Optimisation" (Huyen, 2025, ch. 9-10); g6 renamed "Production, Inference & Security".
#   g7 gains the "Interview Studio" (role maps, answer framework, timed mock interviews with scoring); g7 renamed
#   "Capstone, Career & Interviews". References are defined in content/g5b_aieng_research.R.

CONTENT$g6$title <- "Production, Inference & Security"
CONTENT$g7$title <- "Capstone, Career & Interviews"

INFER_TOPIC <- list(id = "g6_infer", short = "Inference Optimisation", title = "LLM Inference Optimisation", icon = "\u26A1", fa = "bolt",
  phase = "Phase 8 \u00B7 Huyen (2025) ch. 9\u201310",
  summary = "Prefill versus decode and their different bottlenecks, the KV cache and its memory, continuous batching, speculative decoding, prompt and semantic caching, model routing, and how to choose these levers per workflow.",
  learn = list(
    lead = "Huyen (2025, ch. 9) separates two phases of serving an LLM. <b>Prefill</b> processes the whole prompt in parallel and is compute-bound; it sets time to first token (TTFT). <b>Decode</b> generates one token at a time and is memory-bandwidth-bound, because every step reads all the weights and the KV cache; it sets time per output token (TPOT) (Pope <i>et al.</i>, 2023). The <b>KV cache</b> stores attention keys and values for every token in every sequence, and at long contexts it often uses more memory than the weights; paged allocation makes that memory usable (Kwon <i>et al.</i>, 2023). <b>Continuous batching</b> admits and evicts requests at every step, raising throughput (Yu <i>et al.</i>, 2022). <b>Speculative decoding</b> lets a small draft model propose tokens that the large model verifies in one pass (Leviathan, Kalman and Matias, 2023; Chen <i>et al.</i>, 2023). At the system level (ch. 10), <b>caching</b> and <b>routing</b> easy requests to small models often save more than any kernel optimisation (Ong <i>et al.</i>, 2024).",
    cards = list(
      list(icon = "\U0001F4E5", title = "Prefill", body = "All prompt tokens at once; compute-bound; TTFT grows with prompt length. Chunked prefill keeps decode steps flowing (Agrawal <i>et al.</i>, 2024)."),
      list(icon = "\U0001F4E4", title = "Decode", body = "One token per step for each sequence; bandwidth-bound. Batching many sequences shares each read of the weights."),
      list(icon = "\U0001F5C4", title = "KV cache", body = "2 \u00D7 layers \u00D7 KV heads \u00D7 head dim \u00D7 bytes per token. Grouped-query attention and FP8 KV shrink it; paging avoids fragmentation."),
      list(icon = "\U0001F3CE", title = "Speculative decoding", body = "A draft proposes k tokens; the target accepts a prefix. Speed-up depends on the acceptance rate \u03B1."),
      list(icon = "\U0001F4BE", title = "Caching", body = "Prompt (prefix) caching reuses KV for shared system prompts; exact and semantic response caches skip generation entirely."),
      list(icon = "\U0001F500", title = "Routing", body = "A classifier or learned router sends easy requests to a small model and hard ones to a frontier model.")),
    sections = list(
      list(h = "Different workflows, different levers", html = "<p>An interactive reply needs low TTFT and steady streaming: prefix caching, small batches, speculative decoding. A background, multi-step job needs throughput and low cost: large batches, batch APIs, a small model for routine steps. Huyen's advice is to choose inference strategy per workflow type rather than one setting for the whole product.</p>"),
      list(h = "Why decode is bandwidth-bound", html = "<p>For a 70B model in 16-bit weights, each decode step reads about 140 GB. With roughly 3.35 TB/s of memory bandwidth, one sequence alone gets at most about 24 tokens per second, whatever the FLOPs. Batching 32 sequences reads the weights once for all 32, which is why throughput rises with batch size until compute or KV memory runs out.</p>")),
    formulas = list(list(name = "KV cache per token", expr = "bytes = 2 \u00B7 L \u00B7 H<sub>kv</sub> \u00B7 d<sub>head</sub> \u00B7 b", note = "Keys and values for L layers; multiply by tokens and concurrent sequences."),
                    list(name = "Decode ceiling", expr = "tokens/s per sequence \u2264 bandwidth / (weight bytes + KV bytes read)", note = "Pope <i>et al.</i> (2023)."),
                    list(name = "Speculative decoding", expr = "E[tokens per target pass] = (1 \u2212 \u03B1<sup>k+1</sup>) / (1 \u2212 \u03B1)", note = "\u03B1 acceptance rate, k drafted tokens (Leviathan, Kalman and Matias, 2023).")),
    pitfalls = list("Sizing GPUs for the weights and forgetting the KV cache.", "One batching policy for interactive and background traffic.", "Speculative decoding with a draft model that rarely agrees with the target.", "Semantic caching without a similarity threshold tested for wrong hits."),
    takeaways = list("Prefill is compute-bound, decode is bandwidth-bound.", "The KV cache sets concurrency at long contexts.", "Caching and routing are usually the biggest system-level wins.")),
  diagram = ml_live(flow("An LLM serving stack, request to token stream", c(req = "Request", sys = "System layer", sched = "Scheduler", gpu = "Model execution", out = "Output"),
    nodes = list(N("q", "Request", "prompt + context", "actor", "req"), N("cache", "Response cache", "exact + semantic", "store", "sys"), N("rt", "Router", "small vs frontier", "guard", "sys"),
                 N("cb", "Continuous batching", "admit / evict per step", "process", "sched"), N("pc", "Prefix cache", "shared system prompt", "store", "sched"),
                 N("pre", "Prefill", "compute-bound \u2192 TTFT", "model", "gpu"), N("kv", "Paged KV cache", "", "store", "gpu"), N("dec", "Decode", "bandwidth-bound \u2192 TPOT", "model", "gpu"), N("draft", "Draft model", "speculative tokens", "model", "gpu"),
                 N("stream", "Token stream", "", "service", "out")),
    edges = list(E("q", "cache"), E("cache", "q", "hit", "control"), E("cache", "rt", "miss"), E("rt", "cb"), E("pc", "pre", "reuse KV"), E("cb", "pre"), E("pre", "kv"), E("kv", "dec"), E("draft", "dec", "verify k tokens"), E("dec", "kv", "append", "feedback"), E("dec", "stream")),
    steps = list(S("Try the cache first", "Exact and semantic hits skip generation.", c("q", "cache"), c("q>cache", "cache>q")),
                 S("Route by difficulty", "Easy requests to a small model.", c("cache", "rt"), "cache>rt"),
                 S("Batch continuously", "Requests join and leave the batch every step.", c("rt", "cb"), "rt>cb"),
                 S("Prefill the prompt", "Shared prefixes reuse cached KV; TTFT is set here.", c("cb", "pc", "pre", "kv"), c("cb>pre", "pc>pre", "pre>kv")),
                 S("Decode token by token", "Each step reads weights and KV; a draft model can propose several tokens.", c("kv", "dec", "draft"), c("kv>dec", "draft>dec", "dec>kv")),
                 S("Stream to the user", "TPOT sets how fast text appears.", c("dec", "stream"), "dec>stream")))),
  design_notes = list(list(icon = "\U0001F4CF", title = "Measure TTFT and TPOT", body = "Track both at p50 and p99, separately per workflow."),
                      list(icon = "\U0001F9EE", title = "Budget KV memory", body = "Max concurrency = free memory after weights / KV bytes per sequence."),
                      list(icon = "\U0001F9EA", title = "Test the cache", body = "Measure wrong-hit rate before turning semantic caching on.")),
  viz = c("llm_infer"),
  labs = list(
    list(id = "kv_cache", lang = "python", title = "KV-cache memory and concurrency",
      prompt = "Write <code>kv_plan(layers, kv_heads, head_dim, bytes_per, ctx, gpu_gb, weights_gb, reserve=0.1)</code>. KV bytes per token = 2 \u00D7 layers \u00D7 kv_heads \u00D7 head_dim \u00D7 bytes_per. Free memory = gpu_gb \u00D7 (1 \u2212 reserve) \u2212 weights_gb (in GB, 1e9 bytes). Return a dict with <code>kv_mb_per_token</code> (rounded to 4), <code>kv_gb_per_seq</code> (at ctx tokens, rounded to 2) and <code>max_seqs</code> (integer floor of free / per-seq; 0 if negative).",
      setup = "",
      starter = "def kv_plan(layers, kv_heads, head_dim, bytes_per, ctx, gpu_gb, weights_gb, reserve=0.1):\n    pass\n",
      solution = "def kv_plan(layers, kv_heads, head_dim, bytes_per, ctx, gpu_gb, weights_gb, reserve=0.1):\n    per_tok = 2 * layers * kv_heads * head_dim * bytes_per\n    per_seq = per_tok * ctx / 1e9\n    free = gpu_gb * (1 - reserve) - weights_gb\n    return {'kv_mb_per_token': round(per_tok / 1e6, 4), 'kv_gb_per_seq': round(per_seq, 2), 'max_seqs': max(0, int(free // per_seq))}\n",
      tests = list(list(name = "70B-class, GQA 8 heads, 8k context, 2\u00D780 GB", expr = "kv_plan(80, 8, 128, 2, 8192, 160, 140)"), list(name = "same with FP8 KV", expr = "kv_plan(80, 8, 128, 1, 8192, 160, 140)"), list(name = "8B-class, 32k context, one 80 GB GPU", expr = "kv_plan(32, 8, 128, 2, 32768, 80, 16)")),
      hints = list("Keys and values: the factor 2.", "Floor-divide free memory by memory per sequence."),
      takeaway = "With 8k contexts, a 70B model on two 80 GB GPUs fits only a couple of sequences; FP8 KV doubles that. KV memory, not weights, sets concurrency."),
    list(id = "spec_decode", lang = "python", title = "Is speculative decoding worth it?",
      prompt = "Write <code>spec_speedup(alpha, k, c)</code>: expected tokens per target pass E = (1 \u2212 alpha<sup>k+1</sup>) / (1 \u2212 alpha) (use k + 1 when alpha is 1). Each round costs one target pass plus k draft passes, each draft pass costing c of a target pass. Speed-up = E / (1 + k\u00B7c). Return <code>(round(E, 3), round(speedup, 3))</code>. Then write <code>best_k(alpha, c, k_max=10)</code> returning the k in 1..k_max with the largest speed-up.",
      setup = "",
      starter = "def spec_speedup(alpha, k, c):\n    pass\n\ndef best_k(alpha, c, k_max=10):\n    pass\n",
      solution = "def spec_speedup(alpha, k, c):\n    E = k + 1 if alpha == 1 else (1 - alpha ** (k + 1)) / (1 - alpha)\n    return round(E, 3), round(E / (1 + k * c), 3)\n\ndef best_k(alpha, c, k_max=10):\n    return max(range(1, k_max + 1), key=lambda k: (spec_speedup(alpha, k, c)[1], -k))\n",
      tests = list(list(name = "alpha 0.8, k 4, draft cost 5%", expr = "spec_speedup(0.8, 4, 0.05)"), list(name = "poor draft", expr = "spec_speedup(0.4, 4, 0.05)"), list(name = "best k for alpha 0.8", expr = "best_k(0.8, 0.05)"), list(name = "best k for alpha 0.5", expr = "best_k(0.5, 0.05)")),
      hints = list("Geometric series for the expected accepted tokens.", "Divide by the cost of a round."),
      takeaway = "A well-matched draft (\u03B1 = 0.8) gives about 2.8\u00D7; a poor one barely helps. Measure \u03B1 on your own traffic before adopting it."),
    list(id = "route_r", lang = "r", title = "Route requests between two models (R)",
      prompt = "Each request has a router score <code>s</code> (estimated difficulty, 0\u20131) and whether the small model would answer correctly (<code>ok_small</code>); the large model is always correct here. Write <code>route_eval(s, ok_small, thr, c_small, c_large)</code>: requests with s &gt;= thr go to the large model. Return a list with <code>large_share</code>, <code>accuracy</code> and <code>cost_per_req</code>, all rounded to 3. Then <code>best_thr(s, ok_small, c_small, c_large, min_acc)</code> returning the cheapest threshold in <code>seq(0, 1, 0.05)</code> whose accuracy is at least min_acc.",
      setup = "set.seed(6); S <- runif(500); OK <- runif(500) > S^1.5\n",
      starter = "route_eval <- function(s, ok_small, thr, c_small, c_large) {\n}\nbest_thr <- function(s, ok_small, c_small, c_large, min_acc) {\n}\n",
      solution = "route_eval <- function(s, ok_small, thr, c_small, c_large) {\n  big <- s >= thr\n  list(large_share = round(mean(big), 3), accuracy = round(mean(big | ok_small), 3), cost_per_req = round(mean(ifelse(big, c_large, c_small)), 3))\n}\nbest_thr <- function(s, ok_small, c_small, c_large, min_acc) {\n  th <- seq(0, 1, 0.05); r <- lapply(th, function(t) route_eval(s, ok_small, t, c_small, c_large))\n  ok <- vapply(r, function(x) x$accuracy >= min_acc, TRUE); cost <- vapply(r, function(x) x$cost_per_req, 0)\n  th[ok][which.min(cost[ok])]\n}\n",
      tests = list(list(name = "threshold 0.5", expr = "route_eval(S, OK, 0.5, 0.1, 1)"), list(name = "cheapest threshold for 95% accuracy", expr = "best_thr(S, OK, 0.1, 1, 0.95)")),
      hints = list("A request is answered correctly if it went to the large model or the small one was right.", "Filter thresholds by accuracy, then minimise cost."),
      takeaway = "Routing keeps 95% accuracy while sending only part of the traffic to the expensive model; the router's quality decides the saving.")),
  quiz = list(
    list(q = "Which phase is memory-bandwidth-bound?", options = c("Prefill", "Decode", "Tokenisation", "Routing"), answer = 2, why = "Each decode step reads all weights and the KV cache (Pope <i>et al.</i>, 2023)."),
    list(q = "Why does continuous batching raise throughput?", options = c("It skips tokens", "Requests join and leave each step, keeping the batch full", "It removes the KV cache", "It lowers precision"), answer = 2, why = "Yu <i>et al.</i> (2022)."),
    list(q = "What limits concurrency at long contexts?", options = c("CPU speed", "KV-cache memory per sequence", "Disk", "Tokenizer size"), answer = 2, why = "KV grows with tokens \u00D7 sequences."),
    list(q = "Speculative decoding helps most when\u2026", options = c("The draft rarely agrees with the target", "The draft's acceptance rate is high and it is cheap", "Batches are huge", "Prompts are short"), answer = 2, why = "Speed-up depends on \u03B1 and draft cost."),
    list(q = "A product has interactive chat and nightly summarisation. Best inference strategy?", options = c("One setting for both", "Low-latency settings for chat; large batches or batch APIs and a small model for the nightly job", "Only the largest model", "No caching"), answer = 2, why = "Huyen (2025, ch. 9).")),
  exit = list(list(q = "Halve the serving cost of an assistant without hurting quality.", points = c("Measure TTFT, TPOT and cost per workflow", "Prefix caching for shared system prompts; tested semantic cache", "Route easy steps to a small or distilled model", "Continuous batching; batch APIs for background work", "Speculative decoding if acceptance is high; KV budget with FP8 or GQA models"))),
  reading = list(books = list(list(ref = "huyen2025", ch = "9\u201310", why = "Inference optimisation; caching, routing and architecture.")), beyond = list("Kwon <i>et al.</i> (2023); Leviathan, Kalman and Matias (2023)."), refs = c("pope2023", "kwon2023", "yu2022orca", "agrawal2024", "leviathan2023", "chen2023spec", "ong2024")))
CONTENT$g6$topics <- append(CONTENT$g6$topics, list(INFER_TOPIC), after = 1)

INTERVIEW_TOPIC <- list(id = "g7_interview", short = "Interview Studio", title = "Interview Studio", icon = "\U0001F3A4", fa = "stopwatch", custom = "interview", no_mastery = TRUE,
  phase = "Career \u00B7 AI Engineering Prep + MTS Frontier AI Prep",
  summary = "Two target roles mapped onto the app's topics, the Frame \u2192 Evidence \u2192 Mechanism \u2192 Trade-offs \u2192 Decision answer structure, a bank of scenario questions, timed mock interviews with instant structure scoring and optional Claude grading, and your attempt history.",
  reading = list(books = list(list(ref = "huyen2025", ch = "1\u201310", why = "The chapter map behind the AI engineering role track.")), refs = c("minto2009", "miller2024")))
CONTENT$g7$topics <- append(CONTENT$g7$topics, list(INTERVIEW_TOPIC), after = length(CONTENT$g7$topics) - 1)
