# R/viz_g3.R — interactive visualisations for group 3 (Tools, MCP and Memory)

json_validate <- function(schema, args) {
  E <- character(0); props <- schema$properties %||% list()
  for (r in unlist(schema$required)) if (is.null(args[[r]])) E <- c(E, paste0("missing: ", r))
  tc <- function(v, t) switch(t, string = is.character(v) && length(v) == 1, boolean = is.logical(v) && length(v) == 1, integer = is.numeric(v) && length(v) == 1 && v == round(v),
                              number = is.numeric(v) && length(v) == 1, array = is.list(v) || length(v) > 1, object = is.list(v) && !is.null(names(v)), TRUE)
  for (n in sort(names(props))) { if (is.null(args[[n]])) next; p <- props[[n]]; v <- args[[n]]
    if (!is.null(p$type) && !tc(v, p$type)) { E <- c(E, sprintf("%s: expected %s", n, p$type)); next }
    if (!is.null(p$enum) && !(v %in% unlist(p$enum))) E <- c(E, sprintf("%s: not one of %s", n, paste(unlist(p$enum), collapse = ", ")))
    if (!is.null(p$minimum) && is.numeric(v) && v < p$minimum) E <- c(E, sprintf("%s: below minimum %s", n, p$minimum))
    if (!is.null(p$maximum) && is.numeric(v) && v > p$maximum) E <- c(E, sprintf("%s: above maximum %s", n, p$maximum))
    if (!is.null(p$pattern) && is.character(v) && !grepl(p$pattern, v, perl = TRUE)) E <- c(E, sprintf("%s: does not match pattern %s", n, p$pattern)) }
  if (isFALSE(schema$additionalProperties)) for (n in sort(setdiff(names(args), names(props)))) E <- c(E, paste0("unexpected: ", n))
  E
}
DEFAULT_SCHEMA <- '{\n  "name": "refund_order",\n  "description": "Refund part or all of an order. Use only after the customer has confirmed the amount. Amount is in pounds.",\n  "type": "object",\n  "required": ["order_id", "amount"],\n  "additionalProperties": false,\n  "properties": {\n    "order_id": {"type": "string", "pattern": "^A[0-9]{5}$", "description": "Order id, for example A10293"},\n    "amount": {"type": "number", "minimum": 0.01, "maximum": 500},\n    "reason": {"type": "string", "enum": ["damaged", "late", "wrong_item", "other"]},\n    "notify_customer": {"type": "boolean"}\n  }\n}'
VIZ$tool_schema <- list(title = "Tool-call validator: what the model sees, and what your code checks",
  desc = "Edit the tool's JSON Schema and a proposed call. The left shows the tool as the model sees it; the right validates the call and shows the error messages the model would get back. Try a wrong order id, an amount over 500 or an extra field.",
  ui = function(ns) fluidRow(
    column(6, textAreaInput(ns("ts_schema"), "Tool definition (JSON Schema)", DEFAULT_SCHEMA, rows = 16, width = "100%"), uiOutput(ns("ts_view"))),
    column(6, textAreaInput(ns("ts_args"), "Proposed tool call arguments (JSON)", '{"order_id": "A1029", "amount": 650, "reason": "broken", "coupon": "SAVE10"}', rows = 6, width = "100%"), uiOutput(ns("ts_res")))),
  server = function(input, output, session) {
    sc <- reactive(tryCatch(jsonlite::fromJSON(input$ts_schema %||% "{}", simplifyVector = FALSE), error = function(e) structure(list(), err = conditionMessage(e))))
    output$ts_view <- renderUI({ s <- sc(); if (!is.null(attr(s, "err"))) return(callout(paste("Schema is not valid JSON:", esc(attr(s, "err"))), "warn"))
      req <- unlist(s$required); p <- s$properties %||% list()
      af_card(paste("Tool:", s$name %||% "(no name)"), tags$p(tags$b("Description: "), s$description %||% tags$i("none \u2014 the model has to guess when to use it")),
        html_table(data.frame(Argument = names(p), Type = vapply(p, function(x) x$type %||% "", ""), Required = ifelse(names(p) %in% req, "yes", ""),
                              Rules = vapply(p, function(x) paste(c(if (!is.null(x$enum)) paste("one of", paste(unlist(x$enum), collapse = "/")), if (!is.null(x$minimum)) paste("\u2265", x$minimum), if (!is.null(x$maximum)) paste("\u2264", x$maximum), if (!is.null(x$pattern)) paste("pattern", x$pattern), x$description), collapse = "; "), ""),
                              check.names = FALSE, stringsAsFactors = FALSE)), icon_txt = "\U0001F441") })
    output$ts_res <- renderUI({ s <- sc(); a <- tryCatch(jsonlite::fromJSON(input$ts_args %||% "{}", simplifyVector = TRUE), error = function(e) NULL)
      if (is.null(a)) return(callout("The arguments are not valid JSON: the model would get a parse error back.", "warn"))
      e <- json_validate(s, a)
      if (!length(e)) return(tagList(callout("Valid: the call would run.", "ok"), tags$pre(class = "af-pre", jsonlite::toJSON(a, auto_unbox = TRUE, pretty = TRUE))))
      tagList(callout(sprintf("%d problem(s): the tool does not run, and this goes back to the model as the observation.", length(e)), "warn"),
              tags$pre(class = "af-pre", paste0("{\"error\": \"invalid_arguments\", \"details\": [\n  ", paste(sprintf("\"%s\"", e), collapse = ",\n  "), "\n]}"))) })
  })

VIZ$mcp_stateless <- list(title = "Stateless versus sticky sessions: how many conversations survive?",
  desc = "A conversation makes L tool calls. Each server instance is up with probability a at each call. With <b>sticky sessions</b> every call must reach the same instance; with the <b>stateless</b> 2026-07-28 core any of the k instances can answer (state lives in handles). The right panel shows one stateless request as it travels over HTTP.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("ms_a"), "Availability of one instance per call", 0.9, 0.9999, 0.995, step = 0.0005), sliderInput(ns("ms_k"), "Instances behind the load balancer", 1, 6, 3),
              sliderInput(ns("ms_L"), "Calls per conversation (max shown)", 5, 200, 60, step = 5), selectInput(ns("ms_m"), "Method for the example request", c("tools/call", "tools/list", "resources/read", "tasks/get")),
              textInput(ns("ms_name"), "Tool or resource name", "add_to_basket")),
    column(8, plotlyOutput(ns("ms_plot"), height = "300px"), tags$pre(class = "af-pre", textOutput(ns("ms_req"), inline = TRUE)))),
  server = function(input, output, session) {
    output$ms_plot <- renderPlotly({ L <- 1:input$ms_L; a <- input$ms_a; k <- input$ms_k
      plot_ly(x = L) %>% add_lines(y = a^L, name = "sticky session (one instance)", line = list(color = PAL$err, width = 3)) %>%
        add_lines(y = (1 - (1 - a)^k)^L, name = sprintf("stateless (any of %d)", k), line = list(color = PAL$ok, width = 3)) %>%
        af_layout(xt = "tool calls in the conversation", yt = "conversations with no failed call") %>% layout(yaxis = list(tickformat = ".1%")) })
    output$ms_req <- renderText({ m <- input$ms_m; nm <- input$ms_name %||% "x"
      params <- switch(m, "tools/call" = sprintf('{"name": "%s", "arguments": {"basket": "b-42", "item": "SKU-1182", "qty": 2}}', nm), "tools/list" = "{}", "resources/read" = sprintf('{"uri": "orders://%s"}', nm), "tasks/get" = '{"taskId": "t-7781"}')
      paste0("POST /mcp HTTP/1.1\nMCP-Protocol-Version: 2026-07-28\nMcp-Method: ", m, if (m %in% c("tools/call", "resources/read")) paste0("\nMcp-Name: ", nm) else "",
             "\nAuthorization: Bearer <short-lived OAuth token>\nContent-Type: application/json\n\n{\"jsonrpc\": \"2.0\", \"id\": 17, \"method\": \"", m, "\", \"params\": ", params, "}\n\n",
             "# Any instance can answer: no session id. State (basket b-42) is a handle the model passes back.") })
  })

SAMPLE_DOC <- "Refund policy. Refunds are issued to the original payment method. Once a return is approved, the refund appears within five working days. Partial refunds apply when items are returned without original packaging. Delivery. Standard delivery takes two to three working days to mainland addresses. Deliveries to the islands may take up to seven days. Express delivery is available before 2pm. Accounts. To reset your password, open settings, choose security and select reset password. Two-factor authentication can be enabled in the same menu. Support hours. Our team answers chat from 8am to 8pm Monday to Saturday and email within one working day."
VIZ$chunking <- list(title = "Chunking explorer",
  desc = "Split a document into word-based chunks with overlap. Overlapping words are highlighted; the KPIs show how many chunks you index and how much text is duplicated.",
  ui = function(ns) fluidRow(column(4, textAreaInput(ns("ck_text"), "Document", SAMPLE_DOC, rows = 12, width = "100%"), sliderInput(ns("ck_size"), "Chunk size (words)", 10, 120, 35, step = 5),
                                    sliderInput(ns("ck_ov"), "Overlap (words)", 0, 40, 8), uiOutput(ns("ck_kpi"))),
                             column(8, uiOutput(ns("ck_out")))),
  server = function(input, output, session) {
    ch <- reactive({ w <- strsplit(trimws(input$ck_text %||% ""), "\\s+")[[1]]; w <- w[nzchar(w)]; size <- input$ck_size; ov <- min(input$ck_ov, size - 1); step <- size - ov
      starts <- if (length(w)) seq(1, length(w), by = step) else integer(0); out <- list()
      for (s in starts) { e <- min(length(w), s + size - 1); out[[length(out) + 1]] <- list(s = s, e = e, w = w[s:e]); if (e >= length(w)) break }
      list(words = w, chunks = out, ov = ov) })
    output$ck_kpi <- renderUI({ c <- ch(); tot <- sum(vapply(c$chunks, function(x) length(x$w), 1))
      kpi_row(kpi(length(c$chunks), "chunks to index", GROUP_COL[["g3"]]), kpi(sprintf("%.0f%%", 100 * (tot / max(1, length(c$words)) - 1)), "duplicated text", PAL$warn)) })
    output$ck_out <- renderUI({ c <- ch(); tagList(lapply(seq_along(c$chunks), function(i) { x <- c$chunks[[i]]; n <- length(x$w)
      words <- lapply(seq_len(n), function(j) { o <- i > 1 && j <= c$ov; if (o) tags$span(style = "background:#FEF3C7;border-radius:4px;padding:0 2px;", x$w[j]) else x$w[j] })
      tags$div(class = "af-chunk", tags$b(sprintf("Chunk %d \u00B7 words %d\u2013%d", i, x$s, x$e)), tags$br(), lapply(words, function(z) tagList(z, " "))) })) })
  })

KB <- c(k1 = "Refunds go back to the original payment method within five working days of approval.", k2 = "Partial refunds apply to items returned without their original packaging.",
        k3 = "Standard delivery takes two to three working days to mainland UK addresses.", k4 = "Island deliveries such as Orkney and Shetland can take up to seven days.",
        k5 = "Express delivery is available for orders placed before 2pm on weekdays.", k6 = "Reset your password from settings, then security, then reset password.",
        k7 = "Two-factor authentication is switched on in the security menu.", k8 = "Chat support is open 8am to 8pm, Monday to Saturday.",
        k9 = "Email support replies within one working day.", k10 = "Order numbers start with A followed by five digits, for example A10293.",
        k11 = "Gift cards cannot be exchanged for cash and expire after 24 months.", k12 = "Damaged items must be reported within 48 hours with a photo.",
        k13 = "You can change the delivery address until the parcel is dispatched.", k14 = "Invoices can be downloaded as PDF from the orders page.",
        k15 = "Student discount of 10 percent needs a verified student email.", k16 = "Returns are free within 30 days using the prepaid label.")
KBQ <- data.frame(q = c("how long until my money comes back", "parcel to Orkney", "forgot my password", "when can I talk to someone", "order A10293",
                        "broken item what do I do", "PDF invoice", "express cutoff", "free returns label", "2FA setup"),
                  rel = c("k1", "k4", "k6", "k8", "k10", "k12", "k14", "k5", "k16", "k7"), stringsAsFactors = FALSE)
rtok <- function(x) { w <- regmatches(tolower(x), gregexpr("[a-z0-9-]+", tolower(x)))[[1]]; w[!w %in% c("the", "a", "to", "my", "of", "and", "is", "i", "can", "do", "what", "for", "from", "then", "until", "with", "on", "be", "are", "you", "when", "how")] }
# A stand-in for an embedding model: words map to concepts, so paraphrases match; like real embeddings it is weak on rare names and exact codes it never learned.
CONCEPT <- c(refund = "refund", refunds = "refund", money = "refund", reimbursed = "refund", back = "refund", delivery = "delivery", deliveries = "delivery", parcel = "delivery", shipping = "delivery",
             dispatched = "delivery", express = "delivery", island = "island", islands = "island", shetland = "island", days = "time", long = "time", hours = "time", working = "time", weekdays = "time",
             password = "password", reset = "password", forgot = "password", login = "password", security = "security", "two-factor" = "security", authentication = "security", "2fa" = "security",
             support = "support", chat = "support", team = "support", someone = "support", talk = "support", email = "support", damaged = "damaged", broken = "damaged", faulty = "damaged",
             invoice = "invoice", invoices = "invoice", receipt = "invoice", return = "return", returns = "return", returned = "return", label = "return", gift = "gift", cards = "gift",
             student = "student", discount = "student", address = "address", packaging = "packaging", order = "order", orders = "order", numbers = "order", setup = "security", photo = "damaged")
bm25_scores <- function(q, docs, k1 = 1.5, b = 0.75) { D <- lapply(docs, rtok); N <- length(D); avg <- mean(lengths(D)); qt <- unique(rtok(q))
  vapply(D, function(d) sum(vapply(qt, function(t) { n <- sum(vapply(D, function(x) t %in% x, TRUE)); if (!n) return(0); idf <- log((N - n + 0.5) / (n + 0.5) + 1); f <- sum(d == t); idf * f * (k1 + 1) / (f + k1 * (1 - b + b * length(d) / avg)) }, 0)), 0) }
sem_scores <- function(q, docs) { cv <- function(x) { c0 <- CONCEPT[rtok(x)]; c0[!is.na(c0)] }; qc <- cv(q); if (!length(qc)) return(setNames(rep(0, length(docs)), names(docs)))
  vocab <- unique(c(qc, unlist(lapply(docs, cv)))); vec <- function(w) as.numeric(table(factor(w, levels = vocab))); qv <- vec(qc)
  vapply(docs, function(d) { dv <- vec(cv(d)); sum(qv * dv) / (sqrt(sum(qv^2)) * sqrt(sum(dv^2)) + 1e-9) }, 0) }
rank_ids <- function(s) { s <- s[s > 1e-9]; names(s)[order(-s, names(s))] }   # only passages that match are returned
rrf_ids <- function(rs, k = 60) { ids <- unique(unlist(rs)); s <- setNames(vapply(ids, function(d) sum(vapply(rs, function(r) { i <- match(d, r); if (is.na(i)) 0 else 1 / (k + i) }, 0)), 0), ids); rank_ids(s) }
VIZ$retrieval <- list(title = "Retrieval bench: BM25, semantic and hybrid on labelled questions",
  desc = "Sixteen help-centre passages and ten labelled questions. <b>BM25</b> matches keywords; <b>semantic</b> is a small stand-in for embeddings (words mapped to concepts, cosine similarity): good at paraphrase, blind to rare names and codes; <b>hybrid</b> fuses both rankings with reciprocal rank fusion. Compare recall@k and MRR, then try your own question.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("rt_k"), "k for recall@k", 1, 5, 2), textInput(ns("rt_q"), "Try a question", "my parcel is going to Orkney", width = "100%"), uiOutput(ns("rt_try"))),
                             column(8, plotlyOutput(ns("rt_plot"), height = "300px"), tableOutput(ns("rt_tab")))),
  server = function(input, output, session) {
    res <- reactive({ k <- input$rt_k
      R <- lapply(seq_len(nrow(KBQ)), function(i) { q <- KBQ$q[i]; b <- rank_ids(bm25_scores(q, KB)); s <- rank_ids(sem_scores(q, KB)); list(b = b, s = s, h = rrf_ids(list(b, s))) })
      rk <- function(m) vapply(seq_along(R), function(i) { x <- match(KBQ$rel[i], R[[i]][[m]]); if (is.na(x)) Inf else x }, 1)
      list(R = R, rb = rk("b"), rs = rk("s"), rh = rk("h"), k = k) })
    output$rt_plot <- renderPlotly({ r <- res(); rec <- function(x) mean(x <= r$k); mrr <- function(x) mean(ifelse(is.finite(x), 1 / x, 0))
      d <- data.frame(method = rep(c("BM25", "Semantic", "Hybrid (RRF)"), 2), metric = rep(c(sprintf("recall@%d", r$k), "MRR"), each = 3),
                      v = c(rec(r$rb), rec(r$rs), rec(r$rh), mrr(r$rb), mrr(r$rs), mrr(r$rh)))
      plot_ly(d, x = ~metric, y = ~v, color = ~method, colors = SERIES[1:3], type = "bar", text = ~sprintf("%.2f", v), textposition = "outside") %>% af_layout(yt = "score") %>% layout(yaxis = list(range = c(0, 1.15)), barmode = "group") })
    output$rt_tab <- renderTable({ r <- res(); data.frame(Question = KBQ$q, `Right passage` = KBQ$rel, `BM25 rank` = ifelse(is.finite(r$rb), r$rb, "not found"), `Semantic rank` = ifelse(is.finite(r$rs), r$rs, "not found"), `Hybrid rank` = ifelse(is.finite(r$rh), r$rh, "not found"), check.names = FALSE) }, striped = TRUE, spacing = "xs")
    output$rt_try <- renderUI({ q <- input$rt_q %||% ""; if (!nzchar(q)) return(NULL); b <- rank_ids(bm25_scores(q, KB)); s <- rank_ids(sem_scores(q, KB)); h <- rrf_ids(list(b, s))
      tagList(tags$b("Hybrid top 3 for your question"), lapply(head(h, 3), function(id) tags$div(class = "af-chunk", tags$b(id), " ", KB[[id]]))) })
  })

VIZ$context_budget <- list(title = "Context budget planner",
  desc = "Plan what goes into the window each turn. Output is reserved first; the bar shows how the rest is used and warns when the plan overflows. Cost per call uses your input price.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("cb_win"), "Context window", c("8k" = 8192, "32k" = 32768, "128k" = 131072, "200k" = 200000, "1M" = 1000000), 131072),
                                    sliderInput(ns("cb_out"), "Reserved for the answer", 256, 16000, 4000, step = 256), sliderInput(ns("cb_sys"), "System rules and tool schemas", 200, 12000, 3500, step = 100),
                                    sliderInput(ns("cb_k"), "Retrieved passages", 0, 40, 8), sliderInput(ns("cb_ch"), "Tokens per passage", 100, 2000, 450, step = 50),
                                    sliderInput(ns("cb_mem"), "Recalled memories (tokens)", 0, 6000, 800, step = 100), sliderInput(ns("cb_turns"), "Recent turns kept in full", 0, 60, 12),
                                    sliderInput(ns("cb_tt"), "Tokens per turn", 50, 2000, 350, step = 50), numericInput(ns("cb_price"), "Input price per million tokens ($)", 3, min = 0.01)),
                             column(8, uiOutput(ns("cb_kpi")), plotlyOutput(ns("cb_plot"), height = "260px"))),
  server = function(input, output, session) {
    parts <- reactive(c(System = input$cb_sys, Retrieved = input$cb_k * input$cb_ch, Memories = input$cb_mem, History = input$cb_turns * input$cb_tt, `Reserved output` = input$cb_out))
    output$cb_plot <- renderPlotly({ p <- parts(); W <- as.numeric(input$cb_win); p <- plot_ly()
      v <- parts(); for (i in seq_along(v)) p <- p %>% add_bars(y = "window", x = v[i], name = names(v)[i], orientation = "h", marker = list(color = SERIES[i]))
      p %>% add_trace(x = c(W, W), y = c(-0.5, 0.5), type = "scatter", mode = "lines", name = "window limit", line = list(color = PAL$err, dash = "dash", width = 3), yaxis = "y2") %>%
        af_layout(xt = "tokens") %>% layout(barmode = "stack", yaxis = list(showticklabels = FALSE), yaxis2 = list(overlaying = "y", range = c(-0.5, 0.5), visible = FALSE)) })
    output$cb_kpi <- renderUI({ v <- parts(); W <- as.numeric(input$cb_win); used <- sum(v); inp <- used - v[["Reserved output"]]
      tagList(kpi_row(kpi(sprintf("%.0f%%", 100 * used / W), "of the window planned", if (used > W) PAL$err else GROUP_COL[["g3"]]), kpi(format(inp, big.mark = ","), "input tokens per call", PAL$warn),
                      kpi(sprintf("$%.4f", inp / 1e6 * (input$cb_price %||% 3)), "input cost per call", PAL$ok)),
        if (used > W) callout(sprintf("Over by %s tokens: compact the history, retrieve fewer passages, or shorten tool schemas.", format(used - W, big.mark = ",")), "warn") else NULL) })
  })
