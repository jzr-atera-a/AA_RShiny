# modules/mod_complexity.R — Complexity Lab (10.0): measure how your own code grows, fit it to the usual complexity
# classes, compare two implementations, and extrapolate to interview-sized inputs. Runs practice/complexity_lab.py.

CL_PRESETS <- list(
  bubble = list(label = "Bubble sort (quadratic)", func = "bubble", gen = "random_list", max = 3000,
    code = "def bubble(a):\n    n = len(a)\n    for i in range(n):\n        swapped = False\n        for j in range(n - 1 - i):\n            if a[j] > a[j + 1]:\n                a[j], a[j + 1] = a[j + 1], a[j]\n                swapped = True\n        if not swapped:\n            break\n    return a\n"),
  merge = list(label = "Merge sort (n log n)", func = "merge_sort", gen = "random_list", max = 200000,
    code = "def merge_sort(a):\n    if len(a) <= 1:\n        return a\n    mid = len(a) // 2\n    left, right = merge_sort(a[:mid]), merge_sort(a[mid:])\n    out, i, j = [], 0, 0\n    while i < len(left) and j < len(right):\n        if left[i] <= right[j]:\n            out.append(left[i]); i += 1\n        else:\n            out.append(right[j]); j += 1\n    out.extend(left[i:]); out.extend(right[j:])\n    return out\n"),
  builtin = list(label = "Built-in sorted() (Timsort)", func = "timsort", gen = "random_list", max = 1000000, code = "def timsort(a):\n    return sorted(a)\n"),
  insertion_sorted = list(label = "Insertion sort on sorted input (best case)", func = "insertion", gen = "sorted_list", max = 200000,
    code = "def insertion(a):\n    for i in range(1, len(a)):\n        x, j = a[i], i - 1\n        while j >= 0 and a[j] > x:\n            a[j + 1] = a[j]; j -= 1\n        a[j + 1] = x\n    return a\n"),
  list_member = list(label = "Membership in a list (n lookups)", func = "count_hits", gen = "random_list", max = 6000,
    code = "def count_hits(a):\n    seen = []\n    hits = 0\n    for x in a:\n        if x in seen:        # O(len(seen)) each time\n            hits += 1\n        seen.append(x)\n    return hits\n"),
  set_member = list(label = "Membership in a set (n lookups)", func = "count_hits_set", gen = "random_list", max = 200000,
    code = "def count_hits_set(a):\n    seen = set()\n    hits = 0\n    for x in a:\n        if x in seen:        # O(1) on average\n            hits += 1\n        seen.add(x)\n    return hits\n"),
  bsearch = list(label = "Binary search, n queries on sorted data", func = "many_searches", gen = "sorted_list", max = 1000000,
    code = "import bisect\n\ndef many_searches(a):\n    # 1,000 searches, so the cost per search is visible as log n\n    found = 0\n    for k in range(1000):\n        x = a[(k * 7919) % len(a)] if a else 0\n        i = bisect.bisect_left(a, x)\n        found += i < len(a) and a[i] == x\n    return found\n"),
  fib_naive = list(label = "Naive Fibonacci (exponential)", func = "fib", gen = "int", max = 30,
    code = "def fib(n):\n    return n if n < 2 else fib(n - 1) + fib(n - 2)\n"),
  fib_memo = list(label = "Memoised Fibonacci (linear)", func = "fib_memo", gen = "int", max = 4000,
    code = "def fib_memo(n):\n    memo = {0: 0, 1: 1}\n    for i in range(2, n + 1):\n        memo[i] = memo[i - 1] + memo[i - 2]\n    return memo[n]\n"),
  concat = list(label = "String building with += vs join", func = "build", gen = "string", max = 400000,
    code = "def build(s):\n    parts = []\n    for ch in s:\n        parts.append(ch.upper())\n    return ''.join(parts)\n"),
  pop_front = list(label = "list.pop(0) in a loop (hidden quadratic)", func = "drain", gen = "random_list", max = 60000,
    code = "def drain(a):\n    total = 0\n    while a:\n        total += a.pop(0)     # shifts every element: O(n) per pop\n    return total\n"),
  deque_front = list(label = "deque.popleft() in a loop (linear)", func = "drain_deque", gen = "random_list", max = 200000,
    code = "from collections import deque\n\ndef drain_deque(a):\n    q = deque(a)\n    total = 0\n    while q:\n        total += q.popleft()   # O(1)\n    return total\n"))
CL_GENS <- c("Random integers" = "random_list", "Sorted integers" = "sorted_list", "Reversed integers" = "reversed_list", "Few distinct values" = "few_unique", "Random lowercase string" = "string", "The number n itself" = "int")
CL_CLASSES <- setNames(list(function(n) rep(1, length(n)), function(n) log2(n + 1), function(n) n, function(n) n * log2(n + 1), function(n) n^2, function(n) n^3, function(n) 2^pmin(n, 1000)),
                       c("O(1)", "O(log n)", "O(n)", "O(n log n)", "O(n\u00B2)", "O(n\u00B3)", "O(2\u207F)"))

cl_sizes <- function(gen, max_n) { if (gen == "int") return(unique(round(seq(max(2, max_n / 8), max_n, length.out = 9))))
  unique(round(10^seq(log10(max(10, max_n / 300)), log10(max_n), length.out = 12))) }

cl_run <- function(code, func, gen, sizes, repeats = 3, budget = 1.5) {
  info <- python_info(); if (!info$ok) return(list(error = "Python 3.8 or newer is required. See the banner on the Overview page."))
  job <- tempfile(fileext = ".json"); on.exit(unlink(job), add = TRUE)
  writeLines(jsonlite::toJSON(list(code = code, func = func, gen = gen, sizes = sizes, repeats = repeats, budget = budget), auto_unbox = TRUE), job, useBytes = TRUE)
  out <- tryCatch(suppressWarnings(system2(info$cmd, c(info$pre, shQuote(file.path(PRACTICE_DIR, "complexity_lab.py")), shQuote(job)), stdout = TRUE, stderr = TRUE, timeout = 45)), error = function(e) conditionMessage(e))
  out <- fix_utf8(out); d <- grep("^@@DONE ", out, value = TRUE)
  if (!length(d)) return(list(error = paste(c("The run did not finish (time limit 45 s).", tail(out, 6)), collapse = "\n")))
  r <- jsonlite::fromJSON(sub("^@@DONE ", "", d[length(d)])); r$sizes <- as.numeric(r$sizes); r$times <- as.numeric(r$times); r }

# 11.0: each class is fitted as t = c + a·f(n) with c, a >= 0. The constant c absorbs the fixed cost of a call (interpreter
# overhead, cache warm-up) that used to make fast linear code look like n log n. Error is measured in log space, so every
# size counts equally whatever its absolute time.
cl_fit <- function(n, t) { ok <- t > 2e-7 & n > 0; n <- n[ok]; t <- t[ok]; if (length(n) < 3) return(NULL)
  fit1 <- function(f) { w <- 1 / t^2
    if (length(unique(f)) == 1) return(c(c = sum(w * t) / sum(w), a = 0))
    X <- cbind(1, f); b <- tryCatch(solve(crossprod(X, X * w), crossprod(X, t * w)), error = function(e) c(-1, -1))
    if (!all(is.finite(b)) || b[1] < 0 || b[2] <= 0) b <- c(0, sum(w * t * f) / sum(w * f^2))
    c(c = max(0, b[1]), a = max(0, b[2])) }
  res <- do.call(rbind, lapply(names(CL_CLASSES), function(k) { f <- CL_CLASSES[[k]](n); if (any(!is.finite(f)) || any(f <= 0)) return(NULL)
    cf <- fit1(f); pr <- cf[["c"]] + cf[["a"]] * f; if (any(pr <= 0)) return(NULL)
    data.frame(class = k, c = cf[["c"]], a = cf[["a"]], err = mean((log(t) - log(pr))^2), stringsAsFactors = FALSE) }))
  res <- res[order(res$err), ]; h <- seq(ceiling(length(n) / 2), length(n)); sl <- if (length(h) >= 2) unname(coef(lm(log(t[h]) ~ log(n[h])))[2]) else NA
  b <- res[1, ]; pred <- function(x) b$c + b$a * CL_CLASSES[[b$class]](x)
  list(table = res, best = b$class, a = b$a, c = b$c, pred = pred, slope = sl, n = n, t = t) }

# 11.0: honest labels. n and n log n differ by a factor of about 1.5 over the sizes Python can time, which is the same size
# as cache and memory effects, so when the two are both plausible the lab says so instead of picking one.
cl_ambiguous <- function(f) { top2 <- f$table$class[1:2]
  all(c("O(n)", "O(n log n)") %in% c(top2, f$best)) && f$best %in% c("O(n)", "O(n log n)") && is.finite(f$slope) && f$slope > 0.8 && f$slope < 1.35 }
cl_label <- function(f) if (cl_ambiguous(f)) "O(n) \u2013 O(n log n)" else f$best
cl_label_note <- function(f, who) if (cl_ambiguous(f)) sprintf("linear-ish (%s): timing cannot separate n from n log n", who) else
  if (nrow(f$table) > 1 && f$table$err[2] < 1.6 * f$table$err[1] + 0.002) sprintf("best fit (%s); close to %s", who, f$table$class[2]) else sprintf("best-fitting class (%s)", who)

complexity_ui <- function(id) { ns <- NS(id)
  tagList(topic_hero("\u23F1\uFE0F", "Complexity Lab", "Big-O on paper is a prediction; this lab measures it. Write a function, choose an input generator, and the lab times it on growing inputs, fits the usual complexity classes, compares two implementations and extrapolates to interview-sized inputs.",
                     c("Your own code, timed", "Fit to 7 complexity classes", "Log-log slope", "A vs B comparison", "12 presets with hidden costs")),
    fluidRow(
      box(title = "1 \u00B7 Code under test (A)", status = "primary", solidHeader = TRUE, width = 6,
        fluidRow(column(6, selectInput(ns("preset"), "Start from a preset", setNames(names(CL_PRESETS), vapply(CL_PRESETS, `[[`, "", "label")), "list_member")),
                 column(6, textInput(ns("func"), "Function to time", "count_hits"))),
        ace_editor(ns("code"), CL_PRESETS$list_member$code, height = "280px"),
        fluidRow(column(6, selectInput(ns("gen"), "Input generator", CL_GENS, "random_list")), column(6, numericInput(ns("maxn"), "Largest n", 6000, min = 10))),
        fluidRow(column(6, selectInput(ns("cmp"), "Compare with (B)", c("Nothing" = "", setNames(names(CL_PRESETS), vapply(CL_PRESETS, `[[`, "", "label"))), "set_member")),
                 column(6, sliderInput(ns("reps"), "Repeats per size (best of)", 1, 7, 3))),
        actionButton(ns("run"), "\u25B6 Measure", class = "btn-dsa"), tags$span(class = "hint", style = "margin-left:10px;", "Runs locally with your Python; each call is limited to 1.5 s and the whole run to 20 s.")),
      box(title = "2 \u00B7 What the measurements say", status = "success", solidHeader = TRUE, width = 6, uiOutput(ns("kpi")), plotlyOutput(ns("plot"), height = "330px"))),
    fluidRow(
      box(title = "3 \u00B7 How well each class fits", status = "info", solidHeader = TRUE, width = 6, plotlyOutput(ns("fit"), height = "260px"),
          hint("Each class is fitted as t = c + a\u00B7f(n): c is the fixed cost of a call, a the growth. The bar is the mean squared error in log-time. Linear and n log n differ by only about 1.5\u00D7 over these sizes, the same size as cache effects, so the lab reports \u2018O(n) \u2013 O(n log n)\u2019 when it cannot tell them apart. Quadratic and exponential code stands out clearly.")),
      box(title = "4 \u00B7 Extrapolate to interview sizes", status = "warning", solidHeader = TRUE, width = 6, uiOutput(ns("extra")))),
    fluidRow(box(title = "Why measure?", status = "primary", solidHeader = TRUE, width = 12,
      insight_cards(when = c("You are unsure what a built-in costs (in, slicing, pop(0), +=).", "Two solutions are both 'O(n log n)' but one is much slower.", "You want to check a complexity claim before an interview."),
                    pitfalls = c("Timing tiny inputs: fixed costs dominate below ~1 ms.", "Changing the input distribution changes the case you measure (sorted input is insertion sort's best case).", "Exponential code: keep n small or it never finishes."),
                    tips = c("Read the log-log slope: \u2248 1 linear, \u2248 2 quadratic; n log n sits a little above 1.", "Compare A and B on the same generator and sizes.", "Hidden quadratics in Python are the most common interview performance bug.")))))
}

complexity_server <- function(id, progress = NULL) moduleServer(id, function(input, output, session) {
  res <- reactiveVal(NULL)
  observeEvent(input$preset, { p <- CL_PRESETS[[input$preset]]; req(p)
    session$sendCustomMessage("dsa-set-code", list(id = session$ns("code"), code = p$code))
    updateTextInput(session, "func", value = p$func); updateSelectInput(session, "gen", selected = p$gen); updateNumericInput(session, "maxn", value = p$max) }, ignoreInit = TRUE)
  observeEvent(input$run, {
    code <- input$code_code$code %||% CL_PRESETS[[input$preset]]$code; sizes <- cl_sizes(input$gen, input$maxn)
    withProgress(message = "Timing your code\u2026", value = 0.2, {
      a <- cl_run(code, input$func, input$gen, sizes, input$reps); b <- NULL
      if (nzchar(input$cmp %||% "")) { p <- CL_PRESETS[[input$cmp]]; incProgress(0.4, message = "Timing the comparison\u2026"); b <- cl_run(p$code, p$func, input$gen, sizes, input$reps); b$label <- p$label } })
    res(list(a = a, b = b, fa = if (is.null(a$error)) cl_fit(a$sizes, a$times), fb = if (!is.null(b) && is.null(b$error)) cl_fit(b$sizes, b$times))) })
  output$kpi <- renderUI({ r <- res(); if (is.null(r)) return(callout("Pick a preset or write your own function, then press <b>Measure</b>. Try <i>Membership in a list</i> against <i>Membership in a set</i> first.", "info"))
    if (!is.null(r$a$error)) return(callout(paste("<b>Your code failed.</b>", htmltools::htmlEscape(r$a$error)), "warning"))
    f <- r$fa; if (is.null(f)) return(callout("Too few measurable sizes (each call must take more than a few microseconds). Raise the largest n.", "warning"))
    tagList(kpi_row(kpi(cl_label(f), cl_label_note(f, "A"), COL$pri), kpi(sprintf("%.2f", f$slope), "log-log slope (top half)", COL$acc), kpi(format(max(r$a$sizes), big.mark = ","), "largest n timed", COL$ok),
                    kpi(sprintf("%.1f ms", 1000 * max(r$a$times)), "time at largest n", COL$warn), if (!is.null(r$fb)) kpi(cl_label(r$fb), cl_label_note(r$fb, "B"), COL$sec)),
            if (!is.null(r$a$stopped)) callout(htmltools::htmlEscape(r$a$stopped), "warning")) })
  output$plot <- renderPlotly({ r <- res(); req(r, is.null(r$a$error), length(r$a$sizes))
    p <- plot_ly() %>% add_markers(x = r$a$sizes, y = 1000 * r$a$times, name = "A measured", marker = list(color = COL$pri, size = 9))
    if (!is.null(r$fa)) { nn <- exp(seq(log(min(r$fa$n)), log(max(r$fa$n)), length.out = 60)); p <- p %>% add_lines(x = nn, y = 1000 * r$fa$pred(nn), name = paste("A fit:", r$fa$best), line = list(color = COL$pri, dash = "dot")) }
    if (!is.null(r$b) && is.null(r$b$error) && length(r$b$sizes)) { p <- p %>% add_markers(x = r$b$sizes, y = 1000 * r$b$times, name = paste("B:", r$b$label), marker = list(color = COL$sec, size = 9, symbol = "diamond"))
      if (!is.null(r$fb)) { nn <- exp(seq(log(min(r$fb$n)), log(max(r$fb$n)), length.out = 60)); p <- p %>% add_lines(x = nn, y = 1000 * r$fb$pred(nn), name = paste("B fit:", r$fb$best), line = list(color = COL$sec, dash = "dot")) } }
    dsa_layout(p, xt = "input size n (log scale)", yt = "time per call, ms (log scale)", legend = TRUE) %>% layout(xaxis = list(type = "log"), yaxis = list(type = "log")) })
  output$fit <- renderPlotly({ r <- res(); req(r, r$fa); d <- r$fa$table
    plot_ly(x = d$err, y = factor(d$class, levels = rev(d$class)), type = "bar", orientation = "h", marker = list(color = ifelse(d$class == r$fa$best, COL$ok, "#cbd5e1")), text = sprintf("%.3f", d$err), textposition = "outside") %>%
      dsa_layout(xt = "misfit, log scale (lower is better)") %>% layout(xaxis = list(type = "log")) })
  output$extra <- renderUI({ r <- res(); req(r, r$fa); f <- r$fa; targets <- c(1e3, 1e4, 1e5, 1e6, 1e7)
    sec <- f$pred(targets); fmt <- function(s) if (!is.finite(s) || s > 3.15e7) "longer than a year" else if (s > 3600) sprintf("%.1f h", s / 3600) else if (s > 1) sprintf("%.1f s", s) else sprintf("%.2f ms", 1000 * s)
    tb <- data.frame(n = format(targets, big.mark = ",", scientific = FALSE), A = vapply(sec, fmt, ""), stringsAsFactors = FALSE)
    if (!is.null(r$fb)) tb$B <- vapply(r$fb$pred(targets), fmt, "")
    tagList(cplx_table(tb), callout(sprintf("At n = 10\u2075 a typical judge allows about 1 s. A's fitted %s predicts %s.", f$best, fmt(sec[3])), if (sec[3] > 1) "warning" else "success"),
            hint("Extrapolation assumes the fitted class holds beyond the measured sizes; memory and caches can change that.")) })
})
