# modules/hub_studio.R - 24 Dec 2026 (1.15.0): optional visual diagrams in each Trading Desk tab, saved to the Atera Hub.
# Each tab lists the diagrams that suit it in a dropdown. Nothing is drawn, read or sent until the user picks one and
# presses "Generate visual diagram". The diagram is then built (from the app's own figures, or by the Claude API with
# the app's facts in the Hub's own prompt), drawn with the Hub's own drawing code and saved to the Hub's table
# (atera-2.Wonderfulp_March by default) with Category "LAT Trading" and the chosen Domain ("News" in the News tab).

hubd_studio_ui <- function(id, tab) {
  ns <- NS(id); cat_ <- hubd_for_tab(tab)
  ch <- c("Choose a diagram..." = "", stats::setNames(cat_$key, sprintf("%s  (%s%s)", cat_$label, HUBD_TABLE_LABELS[cat_$group], ifelse(cat_$made_by == "claude", ", Claude API", ""))))
  dom <- if (tab == "news") tags$div(class = "form-group", tags$label("Domain"), tags$div(style = "padding:6px 10px; background:#E6F4F3; border-radius:6px; font-weight:700; color:#002C3C;", "News"))
         else selectizeInput(ns("dom"), "Domain", choices = unique(c(HUBD_DOMAIN_SUGGEST[[tab]], unname(HUBD_DOMAIN_SUGGEST[names(HUBD_DOMAIN_SUGGEST) != "news"]))), selected = HUBD_DOMAIN_SUGGEST[[tab]], options = list(create = TRUE))
  tags$div(class = "hubd-studio",
    tags$div(style = "font-weight:800; color:#002C3C; font-size:14.5px;", icon("diagram-project"), " Visual diagrams (optional, saved to the Atera Hub)"),
    tags$div(class = "hubd-note", sprintf("%d diagram%s available in this tab: %s. Nothing is drawn until you choose one and press Generate visual diagram.",
                                          nrow(cat_), if (nrow(cat_) == 1) "" else "s", paste(sub(":.*$", "", cat_$label), collapse = ", "))),
    fluidRow(column(5, selectInput(ns("key"), "Diagram", choices = ch, width = "100%")),
             column(2, selectizeInput(ns("cat"), "Category", choices = HUBD_CATEGORY, selected = HUBD_CATEGORY, options = list(create = TRUE))),
             column(2, dom), column(3, textInput(ns("topic"), "Topic", placeholder = "filled in for you"))),
    uiOutput(ns("opts")),
    # 25 Dec 2026 (1.16.0): the Atera Hub's content options, off unless ticked
    tags$div(class = "hubd-optrow", style = "display:flex; flex-wrap:wrap; gap:4px 26px; align-items:center; margin:2px 0 10px; padding:6px 12px; border:2px solid #00A39A; border-radius:8px; background:#F4FAF9;",
      tags$div(style = "font-weight:700; color:#002C3C;", checkboxInput(ns("anim"), tagList(icon("circle-play"), " Include animation"), FALSE, width = "auto")),
      conditionalPanel(sprintf("input['%s']", ns("anim")), radioButtons(ns("speed"), "Default speed", names(HUBD_SPEEDS), "1x", inline = TRUE)),
      tags$div(style = "font-weight:700; color:#002C3C;", checkboxInput(ns("latex"), tagList(icon("square-root-variable"), " Include LaTeX expressions"), FALSE, width = "auto")),
      tags$span(style = "font-size:12px; color:#4A5A63; flex:1 1 260px;", "Optional. Animation adds an Animate button above the diagram (it plays only when pressed); LaTeX adds the diagram's formulas under it. Both are saved with the diagram.")),
    tags$div(style = "display:flex; gap:8px; align-items:center; flex-wrap:wrap;",
             actionButton(ns("go"), "Generate visual diagram", icon = icon("wand-magic-sparkles"), class = "btn-primary", style = "color:#fff; background:#008A82; border-color:#00756e;"),
             uiOutput(ns("save_btn"), inline = TRUE)),
    uiOutput(ns("status")), tags$div(class = "hubd-out", uiOutput(ns("out"))),
    tags$details(class = "gd-more", tags$summary(icon("folder-open"), " Saved LAT Trading diagrams (read from the Hub's tables)"),
      tags$div(fluidRow(column(3, actionButton(ns("ls_go"), "List saved diagrams", icon = icon("list"))), column(6, selectInput(ns("ls_pick"), NULL, choices = c("(press List)" = ""), width = "100%")),
                        column(3, actionButton(ns("ls_show"), "Open", icon = icon("eye")))), uiOutput(ns("ls_out")))))
}

# ctx: list of functions - news() today's News & Context, closed() closed trades (hubd_closed), plan() plan settings,
# portfolios() data.frame(portfolio, holding, weight), claude(prompt) -> text, bq() -> backend, connected() -> TRUE/FALSE
hubd_studio_server <- function(id, tab, ctx) moduleServer(id, function(input, output, session) {
  last <- reactiveVal(NULL); dom_loaded <- reactiveVal(character(0))
  domain <- reactive(if (tab == "news") "News" else { d <- trimws(input$dom %||% ""); if (nzchar(d)) d else HUBD_DOMAIN_SUGGEST[[tab]] })
  category <- reactive({ x <- trimws(input$cat %||% ""); if (nzchar(x)) x else HUBD_CATEGORY })
  safe <- function(f, d = NULL) tryCatch(f(), error = function(e) d)
  markets <- reactive({ n <- safe(ctx$news); m <- n$markets; if (is.null(m) || !NROW(m)) character(0) else stats::setNames(m$code, m$label) })
  closed <- reactive(safe(ctx$closed))
  observeEvent(input$key, { k <- input$key %||% ""; if (!nzchar(k)) return(); i <- hubd_info(k)
    tp <- switch(k, spider = , wdm = "Markets today", swot = "Market SWOT", pestel = "Macro backdrop", mindmap = , kg = "Market drivers", dtree = "Trade or stand aside",
                 pareto = "Losing trades", fishbone = "Losing trades", five_whys = "One losing trade", fmea = "Process risks", control = "R per trade", sankey = "Trade flow",
                 hf_sankey = "Portfolio allocations", rules = "My trading plan", pdca = "Weekly review", qr_spider = , qr_wdm = "Strategies compared", qr_mindmap = "Research findings", i$label)
    updateTextInput(session, "topic", value = sprintf("%s - %s", tp, format(Sys.Date(), "%d %b %Y")))
    # the Domains already used under LAT Trading in this table, read once (only after a diagram is chosen)
    if (tab != "news" && isTRUE(safe(ctx$connected, FALSE)) && !i$group %in% dom_loaded()) {
      d <- safe(function() hubd_domains(i$group, category(), ctx$bq()), character(0)); dom_loaded(c(dom_loaded(), i$group))
      if (length(d)) updateSelectizeInput(session, "dom", choices = unique(c(input$dom, HUBD_DOMAIN_SUGGEST[[tab]], d, unname(HUBD_DOMAIN_SUGGEST))), selected = input$dom) } }, ignoreInit = TRUE)
  output$opts <- renderUI({ k <- input$key %||% ""; if (!nzchar(k)) return(NULL); ns <- session$ns; mk <- markets()
    need_news <- k %in% c("spider", "wdm", "swot", "pestel", "mindmap", "kg")
    tagList(
      if (need_news && !length(mk)) tags$div(style = "color:#92400e; font-size:12.5px;", icon("triangle-exclamation"), " Build today's News & Context first (tab A2): this diagram uses its figures."),
      if (k %in% c("spider", "wdm") && length(mk)) selectizeInput(ns("mk_multi"), "Markets to compare (2-6; empty = the strongest trends)", choices = mk, multiple = TRUE, width = "100%"),
      if (k %in% c("swot", "dtree")) selectInput(ns("mk_one"), "Market", choices = c(if (k == "dtree") c("All my trades" = ""), mk, if (k == "dtree") { cl <- closed(); if (!is.null(cl)) stats::setNames(unique(cl$epic), unique(cl$market)) }), width = "50%"),
      if (k == "pareto") radioButtons(ns("by"), "Group the losses by", c("Reason (deviation or exit reason)" = "cause", "Market" = "market", "Set-up" = "setup", "Session" = "session"), inline = TRUE),
      if (k == "five_whys") { cl <- closed(); l <- if (is.null(cl)) NULL else utils::tail(cl[cl$result == "Loss", , drop = FALSE], 30)
        selectInput(ns("trade"), "Losing trade", choices = if (is.null(l) || !nrow(l)) c("(no losing trades)" = "") else stats::setNames(rev(l$trade_id), rev(sprintf("%s %s %s: %s", format(l$entry_ts, "%d %b"), l$market, l$direction, nc_fmt(l$pnl)))), width = "60%") },
      if (hubd_info(k)$made_by == "claude") tags$div(class = "hubd-note", icon("circle-info"), " Written by the Claude API from the app's facts only, in the Hub's own diagram format (checked, and repaired once if needed); numbers stay the app's."),
      if (!hubd_info(k)$group %in% HUBD_ANIM_GROUPS) tags$div(class = "hubd-note", icon("circle-info"), " This diagram is drawn by the app (not by the Hub's renderer), so it has no Animate button; LaTeX formulas still work."))
  })

  # the app's facts given to the Claude API
  request_for <- function(k) { n <- safe(ctx$news); cl <- closed(); m <- n$markets
    mk_lines <- if (is.null(m) || !NROW(m)) "No News & Context built today." else paste(sprintf("- %s (%s): 2-week change %s%%, trend %s, ADX %s, weekly bias %s. News: %s Drivers: %s Risks: %s",
                     m$label, m$class, m$chg_pct, m$trend, m$adx, nc_dash(m$bias_line), nc_dash(m$news), nc_dash(m$drivers), nc_dash(m$risks)), collapse = "\n")
    th <- n$themes; th_lines <- if (is.null(th) || !NROW(th)) "" else paste(sprintf("- Theme %s: %s Markets: %s. Direction: %s", th$theme, th$what_happened, th$markets, th$direction), collapse = "\n")
    loss_lines <- function(x) if (is.null(x) || !nrow(x)) "No losing trades recorded." else paste(sprintf("- %s %s %s %s: P/L %s, R %s, set-up %s, reason %s, plan followed %s, lessons: %s %s",
                     format(x$entry_ts, "%d %b"), x$market, x$direction, x$session, nc_fmt(x$pnl), nc_fmt(x$r), x$setup, x$cause, nc_dash(x$plan_followed), nc_dash(x$lessons), nc_dash(x$deviation_note)), collapse = "\n")
    stats_line <- if (is.null(cl) || !nrow(cl)) "No closed trades yet." else sprintf("%d closed trades, %d wins, %d losses, average R %s.", nrow(cl), sum(cl$result == "Win"), sum(cl$result == "Loss"), nc_fmt(mean(cl$r, na.rm = TRUE)))
    p <- safe(ctx$plan, list()); rules <- paste(trimws(p$rules %||% character(0)), collapse = "; ")
    body <- switch(k,
      qr_mindmap = paste0("Build a mind map of what this research found: the strategies tested, which passed and why, the risks, what to check next. Use only these results.\n", hubd_qr_facts(safe(ctx$quant))),
      pestel = paste0("Build a PESTEL of the macro backdrop of the trader's markets over the last two weeks.\n", n$summary %||% "", "\n", mk_lines, "\n", th_lines),
      swot = { cd <- input$mk_one %||% ""; r <- if (!is.null(m)) m[m$code == cd, , drop = FALSE] else NULL; mine <- if (is.null(cl)) NULL else cl[toupper(cl$epic) == cd | cl$market == (r$label[1] %||% ""), , drop = FALSE]
        paste0("Build a SWOT of trading ", r$label[1] %||% cd, " today for this trader.\nMarket facts: ", if (is.null(r) || !nrow(r)) "none" else sprintf("2-week change %s%%, trend %s, ADX %s, position in range %s%%, volatility change %s%%, weekly bias %s, releases next 5 days: %s. News: %s Drivers: %s Risks: %s. App's fit: %s",
               r$chg_pct, r$trend, r$adx, r$range_pos, r$vol_chg, nc_dash(r$bias_line), r$events_text, nc_dash(r$news), nc_dash(r$drivers), nc_dash(r$risks), r$fit),
               "\nTrader's record on it: ", if (is.null(mine) || !nrow(mine)) "no closed trades on this market" else sprintf("%d trades, %d wins, average R %s", nrow(mine), sum(mine$result == "Win"), nc_fmt(mean(mine$r, na.rm = TRUE)))) },
      mindmap = paste0("Build a mind map of what drove the trader's markets over the last two weeks: root = the drivers, branches = themes, leaves = the markets they moved and how.\n", mk_lines, "\n", th_lines),
      kg = paste0("Build a knowledge graph linking the drivers (central banks, data, supply, geopolitics) to the trader's markets, with predicates such as 'lifts', 'weighs on', 'moves'.\n", mk_lines, "\n", th_lines),
      fishbone = paste0("Build a fishbone of the causes of this trader's losing trades. Use categories that fit trading (e.g. Method, Market, Mind, Money management, Measurement, Timing). ", stats_line, "\nLOSING TRADES:\n", loss_lines(if (is.null(cl)) NULL else utils::tail(cl[cl$result == "Loss", , drop = FALSE], 30))),
      five_whys = { x <- if (is.null(cl)) NULL else cl[cl$trade_id == (input$trade %||% ""), , drop = FALSE]; paste0("Build a Five Whys for this one losing trade, stopping when the root cause is in the trader's control. Use only these facts; where a fact is missing say 'not recorded'.\n", loss_lines(x)) },
      fmea = paste0("Build an FMEA of the trader's process: Morning Sheet, choosing the market, the ticket (stop, target, size), managing the open trade, the review. Score S/O/D 1-10 from this record. Plan rules: ", rules, ". Risk ", p$risk %||% "?", "%, cap ", p$cap %||% "?", "%, minimum R:R ", p$min_rrr %||% "?", ". ", stats_line, "\nLOSING TRADES:\n", loss_lines(if (is.null(cl)) NULL else utils::tail(cl[cl$result == "Loss", , drop = FALSE], 20))),
      pdca = paste0("Build the trader's weekly review loop as a PDCA cycle (Plan = Morning Sheet and weekly bias, Do = the planned trades, Check = the week's statistics, Act = one rule to change). ", stats_line, " Plan rules: ", rules, "\nLOSING TRADES:\n", loss_lines(if (is.null(cl)) NULL else utils::tail(cl[cl$result == "Loss", , drop = FALSE], 10))),
      "")
    paste0(HUBD_FACTS_RULE, "\n\n", body) }

  scores <- function() { n <- safe(ctx$news); m <- n$markets; if (is.null(m) || !NROW(m)) stop("Build today's News & Context first (tab A2): this diagram uses its figures.", call. = FALSE)
    sel <- input$mk_multi %||% character(0); if (length(sel) >= 2) m <- m[m$code %in% sel, , drop = FALSE]
    hubd_market_scores(m, hubd_win_rates(closed())) }

  make_text <- function(k, dom, topic) { i <- hubd_info(k)
    if (i$made_by == "data") return(switch(k,
      spider = hubd_spider_text(scores(), dom, topic), wdm = hubd_wdm_text(scores(), dom, topic),
      dtree = { mk <- input$mk_one %||% ""; p <- safe(ctx$plan, list()); hubd_dtree_text(closed(), if (nzchar(mk)) mk else NULL, risk_amount = suppressWarnings(as.numeric(p$risk_amount %||% NA)), domain = dom, topic = topic) },
      pareto = hubd_pareto_text(closed(), input$by %||% "cause", dom, topic), control = hubd_control_text(closed(), domain = dom, topic = topic),
      sankey = hubd_sankey_trades(closed(), dom), hf_sankey = hubd_sankey_portfolios(safe(ctx$portfolios), dom),
      rules = hubd_rules_text(safe(ctx$plan, list()), dom, topic), qr_spider = hubd_qr_spider_text(safe(ctx$quant), dom, topic), qr_wdm = hubd_qr_wdm_text(safe(ctx$quant), dom, topic)))
    if (k == "five_whys" && !nzchar(input$trade %||% "")) stop("Choose a losing trade first.", call. = FALSE)
    if (k %in% c("pestel", "swot", "mindmap", "kg") && is.null(safe(ctx$news)$markets)) stop("Build today's News & Context first (tab A2): this diagram uses its facts.", call. = FALSE)
    if (k == "swot" && !nzchar(input$mk_one %||% "")) stop("Choose a market first.", call. = FALSE)
    p <- hubd_prompt(k, dom, topic, topic, request_for(k)); p <- gsub("Category: LAT Trading", paste("Category:", category()), p, fixed = TRUE)
    p <- paste0(p, hubd_rules(isTRUE(input$latex)))   # the Hub's content options: explanation always, formulas when LaTeX is ticked, no URLs
    txt <- ctx$claude(p); if (is.null(txt) || !nzchar(txt)) stop("The Claude API returned no text.", call. = FALSE)
    if (i$group %in% c("diagram", "sixsigma")) { e <- hubd_env()   # the Hub's quality gate: check the reply, one automatic repair
      pf <- if (i$group == "diagram") function(t) e$parse_diagram_text(hubd_split(t)$body, diagram_id = "check", is_template = FALSE, created_by = "check") else function(t) e$parse_sixsigma_text(hubd_split(t)$body, diagram_id = "check", created_by = "check")
      txt <- tryCatch(e$hub_validate_repair(txt, i$hub_type, p, parse_fn = function(t) { r <- NULL; utils::capture.output(r <- pf(t)); r }, call_fn = function(pr) ctx$claude(pr)), error = function(x) txt) }
    txt }

  save_rows <- function(group, rows) {
    if (!isTRUE(safe(ctx$connected, FALSE))) return(list(ok = FALSE, msg = "Not saved yet: BigQuery is not connected (API Configuration > BigQuery). Press Save to BigQuery once it is."))
    r <- tryCatch(hubd_save(group, rows, ctx$bq()), error = function(e) e)
    if (inherits(r, "error")) return(list(ok = FALSE, msg = paste("Not saved:", conditionMessage(r))))
    list(ok = TRUE, msg = sprintf("Saved to the Atera Hub: %s, %d row%s (ids %d-%d). It also opens in the Hub under %s.", r$table, r$n, if (r$n == 1) "" else "s", r$first_id, r$last_id, HUBD_TABLE_LABELS[[group]])) }
  status <- function(msg, kind = "info") output$status <- renderUI(tags$div(style = sprintf("margin-top:8px; padding:7px 10px; border-radius:8px; font-size:12.5px; background:%s; color:%s;",
    c(info = "#eff6ff", ok = "#f0fdf4", warn = "#fffbeb", err = "#fef2f2")[[kind]], c(info = "#1e3a8a", ok = "#14532d", warn = "#78350f", err = "#7f1d1d")[[kind]]), msg))

  observeEvent(input$go, { k <- input$key %||% ""; if (!nzchar(k)) return(status("Choose a diagram first.", "warn")); i <- hubd_info(k)
    dom <- domain(); topic <- trimws(input$topic %||% ""); if (!nzchar(topic)) topic <- paste(i$label, format(Sys.Date(), "%d %b %Y"))
    withProgress(message = sprintf("%s...", i$label), value = 0.15, {
      if (i$made_by == "claude") setProgress(0.3, message = "The Claude API is writing the diagram in the Hub's format...")
      anim <- isTRUE(input$anim) && i$group %in% HUBD_ANIM_GROUPS; speed <- HUBD_SPEEDS[[input$speed %||% "1x"]] %||% 1; latex <- isTRUE(input$latex); ex <- NULL; fm <- NULL; probs <- character(0)
      r <- tryCatch({ txt <- make_text(k, dom, topic); probs <- attr(txt, "hub_problems") %||% character(0); setProgress(0.6, message = "Reading it with the Hub's own parser...")
        sp <- if (i$made_by == "claude") hubd_split(txt) else list(body = txt, formulas = NULL, explanation = NULL)
        rows <- hubd_rows(k, sp$body, domain = dom, topic = topic); rows$category <- category(); if ("topic" %in% names(rows)) rows$topic <- topic
        if (i$group %in% HUBD_ANIM_GROUPS) rows$anim_spec <- hubd_anim_spec(k, anim, speed)
        ex <- if (NROW(sp$explanation)) sp$explanation else hubd_data_explain(k, rows)
        fm <- if (!latex) NULL else if (NROW(sp$formulas)) sp$formulas else HUBD_FORMULAS[[k]]
        attr(rows, "body") <- sp$body; rows }, error = function(e) e)
      if (inherits(r, "error")) { last(NULL); output$out <- renderUI(NULL); output$save_btn <- renderUI(NULL); return(status(conditionMessage(r), "err")) }
      ttl <- as.character((r[[hubd_title_col[[i$group]]]] %||% topic)[1])
      show(i$group, r, k, ttl, fm, ex, anim, latex); setProgress(0.85, message = "Saving to the Atera Hub's table...")
      s <- save_rows(i$group, r)
      if (s$ok) { iid <- as.character(r[[hubd_id_col[[i$group]]]][1])
        try(ctx$save_event(hubd_extras_row(i$group, iid, k, ttl, fm, ex, anim, speed, cc_id("EV"))), silent = TRUE)
        hubd_hub_extras_put(paste(ttl, attr(r, "body")), fm, ex, latex, anim, speed) }
      if (length(probs)) s$msg <- paste0(s$msg, " Quality check: ", length(probs), " problem(s) remain after one automatic repair: ", paste(probs, collapse = "; "))
      last(list(group = i$group, rows = r, saved = s$ok, key = k, title = ttl, fm = fm, ex = ex, anim = anim, speed = speed, latex = latex)); status(s$msg, if (s$ok && !length(probs)) "ok" else "warn")
      output$save_btn <- renderUI(if (!s$ok) actionButton(session$ns("save"), "Save to BigQuery", icon = icon("database")) else NULL) }) })
  observeEvent(input$save, { l <- last(); if (is.null(l) || isTRUE(l$saved)) return(); s <- save_rows(l$group, l$rows); status(s$msg, if (s$ok) "ok" else "warn")
    if (s$ok) { l$saved <- TRUE; last(l); output$save_btn <- renderUI(NULL)
      try(ctx$save_event(hubd_extras_row(l$group, as.character(l$rows[[hubd_id_col[[l$group]]]][1]), l$key, l$title, l$fm, l$ex, l$anim, l$speed, cc_id("EV"))), silent = TRUE) } })
  # draw: the diagram, the Hub's caption (explanation, formulas), then ask the page for the animation engine / MathJax
  show <- function(group, rows, key, title, fm, ex, anim, latex, out = "out") {
    nonce <- paste0("h", as.integer(stats::runif(1, 1, 1e9)))   # the page waits for THIS drawing, not the one it replaces
    output[[out]] <- renderUI(tags$div(class = paste("hubd", if (anim) "hubd-anim"), `data-hubd-nonce` = nonce, hubd_render(group, rows), hubd_caption(key, title, fm, ex)))
    if (anim || (latex && NROW(fm))) session$sendCustomMessage("hubd-extras", list(id = session$ns(out), nonce = nonce, anim = anim, tex = isTRUE(latex && NROW(fm) > 0))) }

  # saved diagrams of the tables this tab uses
  observeEvent(input$ls_go, { if (!isTRUE(safe(ctx$connected, FALSE))) return(output$ls_out <- renderUI(tags$div(class = "hubd-note", "BigQuery is not connected.")))
    groups <- unique(hubd_for_tab(tab)$group); withProgress(message = "Reading the saved LAT Trading diagrams...", value = 0.3, {
      l <- do.call(rbind, lapply(groups, function(g) { x <- hubd_list_saved(g, category(), bq = ctx$bq()); if (is.null(x) || !nrow(x)) NULL else data.frame(g = g, x, stringsAsFactors = FALSE) })) })
    if (is.null(l) || !nrow(l)) return(updateSelectInput(session, "ls_pick", choices = c("(none saved yet)" = "")))
    l <- l[order(as.character(l$saved), decreasing = TRUE), , drop = FALSE]
    updateSelectInput(session, "ls_pick", choices = stats::setNames(paste(l$g, l$item_id, sep = "::"), sprintf("%s | %s | %s | %s", format(as.POSIXct(l$saved), "%d %b %H:%M"), HUBD_TABLE_LABELS[l$g], l$domain, l$title))) })
  observeEvent(input$ls_show, { v <- input$ls_pick %||% ""; if (!grepl("::", v)) return(); g <- sub("::.*$", "", v); id <- sub("^[^:]+::", "", v)
    rows <- tryCatch(hubd_read(g, id, ctx$bq()), error = function(e) NULL); if (is.null(rows) || !nrow(rows)) return(output$ls_out <- renderUI(tags$div(class = "hubd-note", "Could not read it.")))
    if (g == "flex") return(output$ls_out <- renderUI(nc_flex_html(rows)))
    rows <- as.data.frame(rows, stringsAsFactors = FALSE); x <- tryCatch(hubd_extras_find(ctx$events(), g, id), error = function(e) NULL)
    sp <- if (!is.null(rows$anim_spec)) tryCatch(jsonlite::fromJSON(rows$anim_spec[!is.na(rows$anim_spec)][1]), error = function(e) NULL) else NULL
    key <- x$key %||% { k <- HUBD_CATALOG$key[HUBD_CATALOG$group == g & (HUBD_CATALOG$hub_type == (rows$diagram_type[1] %||% "") | !g %in% c("diagram", "sixsigma"))]; if (length(k)) k[1] else HUBD_CATALOG$key[HUBD_CATALOG$group == g][1] }
    show(g, rows, key, x$title %||% as.character(rows[[hubd_title_col[[g]]]][1]), x$formulas, x$explanation, isTRUE(sp$on) && g %in% HUBD_ANIM_GROUPS, NROW(x$formulas) > 0, out = "ls_out") })
})
