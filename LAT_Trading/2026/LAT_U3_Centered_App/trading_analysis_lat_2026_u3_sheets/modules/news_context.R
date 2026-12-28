# modules/news_context.R - 24 Dec 2026 (1.15.0): Trading Desk tab A2. News & Context.
# A more complete look at the news of the last two weeks around the markets, the asset classes and the themes, and how
# it fits today's opportunities, shown as the Atera Hub's flex (comparison) tables. Go through it as a full grid or one
# market at a time. Saved to BigQuery: cc_events NEWS_CONTEXT and the Hub's flex_comparison_tables (Category
# "LAT Trading", Topic "News - <date>"). Diagrams that suit the news (spider, decision matrix, PESTEL, SWOT, mind map,
# knowledge graph) are offered below it and drawn only on request.

# a flex table (rows of the Hub's flex_comparison_tables, one table_title or several) as the Hub draws it: sticky
# first column, any number of columns, numeric columns shaded, the row being stepped through outlined
nc_flex_html <- function(rows, cols = NULL, current = NA_integer_) {
  rows <- as.data.frame(rows, stringsAsFactors = FALSE); if (!nrow(rows)) return(tags$div("No rows."))
  tagList(lapply(unique(rows$table_title), function(tt) { d <- rows[rows$table_title == tt, , drop = FALSE]; d <- d[order(suppressWarnings(as.integer(d$id %||% seq_len(nrow(d))))), , drop = FALSE]
    per <- lapply(d$columns_data, nc_unpack); hd <- unique(unlist(lapply(per, names))); if (!is.null(cols) && length(cols)) hd <- hd[hd %in% cols]
    M <- sapply(hd, function(h) vapply(per, function(p) if (h %in% names(p)) p[[h]] else "", "")); if (!is.matrix(M)) M <- matrix(M, nrow = nrow(d), dimnames = list(NULL, hd))
    N <- suppressWarnings(apply(M, 2, function(v) as.numeric(gsub("[,%]| \\(.*\\)$", "", v)))); if (!is.matrix(N)) N <- matrix(N, nrow = nrow(d))
    numc <- if (length(hd)) apply(N, 2, function(c) sum(is.finite(c)) >= max(2, ceiling(0.6 * length(c)))) else logical(0)
    shade <- function(i, j) { if (!numc[j] || !is.finite(N[i, j])) return(""); r <- range(N[, j], na.rm = TRUE); t <- if (diff(r) > 0) (N[i, j] - r[1]) / diff(r) else 0.5; sprintf("background:rgba(0,138,130,%.2f);", 0.06 + 0.3 * t) }
    lab <- d$row_dimension_label[1]; if (is.na(lab) || !nzchar(lab)) lab <- "Rows"
    tags$div(class = "nc-flex-outer",
      tags$div(style = "display:flex; justify-content:space-between; flex-wrap:wrap; gap:6px; margin-bottom:6px;",
               tags$div(style = "font-weight:800; color:#002C3C; font-size:14.5px;", tt),
               tags$div(style = "font-size:12px; color:#475569;", icon("tag"), sprintf(" %s \u203a %s \u00b7 %d rows \u00d7 %d columns", d$category[1], d$topic[1], nrow(d), length(hd)))),
      tags$div(class = "nc-flex-scroll", tags$table(class = "nc-flex",
        tags$thead(tags$tr(tags$th(class = "nc-row", lab), lapply(hd, tags$th), if (any(nzchar(d$notes %||% ""))) tags$th("Notes"))),
        tags$tbody(lapply(seq_len(nrow(d)), function(i) tags$tr(class = if (identical(i, current)) "nc-cur" else NULL, tags$th(class = "nc-row", d$row_index[i]),
          lapply(seq_along(hd), function(j) tags$td(style = shade(i, j), M[i, j])), if (any(nzchar(d$notes %||% ""))) tags$td(style = "color:#64748b; font-size:11.5px;", d$notes[i]))))))) })) }

news_context_ui <- function(id) {
  ns <- NS(id); mk <- stats::setNames(NC_DEFAULT, vapply(NC_DEFAULT, nc_label, ""))
  tagList(
    tags$div(class = "gd-head", tags$div(tags$h4("A2. News & Context: the last two weeks, and how they fit today"),
      tags$div(class = "sub", "Markets, asset classes and themes as comparison tables (the Atera Hub's flex table). Prices, trend, ranges, volatility, weekly bias, releases and the Morning Sheet are the app's figures; the web research summary adds the news, drivers, risks and context with sources."))),
    uiOutput(ns("qr_react")),   # 26 Dec 2026 (1.19.0): typical reaction to releases, from Quant Research > Macro & News Lab
    tags$div(class = "gd-card", tags$div(class = "t", tags$span(class = "k", "1"), "Build or reload today's context"),
      fluidRow(column(6, selectizeInput(ns("codes"), "Markets", choices = mk, selected = NC_DEFAULT, multiple = TRUE, width = "100%", options = list(create = TRUE, plugins = list("remove_button")))),
               column(2, selectizeInput(ns("cat"), "Category", choices = HUBD_CATEGORY, selected = HUBD_CATEGORY, options = list(create = TRUE))),
               column(2, tags$div(class = "form-group", tags$label("Domain"), tags$div(style = "padding:6px 10px; background:#E6F4F3; border-radius:6px; font-weight:700; color:#002C3C;", "News"))),
               column(2, checkboxInput(ns("web"), "Web research (Claude API)", TRUE))),
      tags$div(style = "display:flex; gap:8px; flex-wrap:wrap;",
               actionButton(ns("go"), "Build today's news context", icon = icon("newspaper"), class = "btn-primary", style = "color:#fff; background:#008A82; border-color:#00756e;"),
               actionButton(ns("reload"), "Reload today's saved context", icon = icon("rotate"))),
      uiOutput(ns("status"))),
    uiOutput(ns("summary")),
    tags$div(class = "gd-card", tags$div(class = "t", tags$span(class = "k", "2"), "Go through it"),
      fluidRow(column(3, radioButtons(ns("tbl"), "Table", c("Markets" = "markets", "Asset classes" = "classes", "Themes" = "themes"), inline = TRUE)),
               column(3, radioButtons(ns("mode"), "View", c("Step through" = "step", "Full grid" = "grid"), inline = TRUE)),
               column(3, uiOutput(ns("class_ui"))), column(3, uiOutput(ns("cols_ui")))),
      uiOutput(ns("view"))),
    uiOutput(ns("sources")),
    hubd_studio_ui(paste0(id, "_diagrams"), "news"),
    tags$div(class = "gd-nav", tags$a(href = "#", class = "desk-go btn btn-default", `data-go` = "A. Morning Sheet", "\u2190 A. Morning Sheet"),
             tags$a(href = "#", class = "desk-go btn btn-success", `data-go` = "B. Analyse & Place", "Next: B. Analyse & Place \u2192")))
}

# deps: api (Claude), store (cc_store), client (Capital.com), records (records_store), bq() Hub backend, connected()
news_context_server <- function(id, api = NULL, store = NULL, client = NULL, records = NULL, bq = function() hubd_bq(), connected = function() FALSE, now_fn = Sys.time,
                                yahoo = function(s) tr_yahoo_fetch(s, "3mo", "1d")$bars, ff_fn = function() tr_ff_load()$ff, studio_ctx = list()) {
  ctx_val <- reactiveVal(NULL)
  moduleServer(id, function(input, output, session) {
    output$qr_react <- renderUI({ f <- studio_ctx$reaction; sm <- if (is.function(f)) f() else NULL; if (is.null(sm) || !NROW(sm)) return(NULL)
      tags$div(style = "background:#f8fafc; border-left:5px solid #008A82; border-radius:6px; padding:8px 12px; margin:6px 0 10px 0; font-size:12.5px;", tags$b("Typical reaction to releases (Quant Research > Macro & News Lab). "),
        tags$ul(style = "margin:4px 0 0 0;", lapply(unique(sm$market), function(m) tags$li(qr_reaction_line(sm, m))))) })
    pos <- reactiveVal(1L); say <- function(msg, kind = "info") output$status <- renderUI(tags$div(style = sprintf("margin-top:8px; padding:7px 10px; border-radius:8px; font-size:12.5px; background:%s; color:%s;",
      c(info = "#eff6ff", ok = "#f0fdf4", warn = "#fffbeb", err = "#fef2f2")[[kind]], c(info = "#1e3a8a", ok = "#14532d", warn = "#78350f", err = "#7f1d1d")[[kind]]), HTML(msg)))
    events <- function() tryCatch(store$current("events"), error = function(e) NULL)
    load_saved <- function(quiet = FALSE) { x <- tryCatch(nc_from_events(events(), as.Date(format(now_fn(), "%Y-%m-%d", tz = "Europe/London"))), error = function(e) NULL)
      if (!is.null(x)) { ctx_val(x); pos(1L); if (!quiet) say(sprintf("Today's context reloaded (built %s).", x$made_at %||% ""), "ok") } else if (!quiet) say("No context saved today yet: press Build today's news context.", "warn"); invisible(x) }
    session$onFlushed(function() isolate(load_saved(TRUE)), once = TRUE)
    observeEvent(input$reload, load_saved())

    observeEvent(input$go, { codes <- unique(toupper(trimws(input$codes %||% character(0)))); if (!length(codes)) return(say("Choose at least one market.", "warn"))
      now <- now_fn(); msgs <- character(0)
      withProgress(message = "News & Context: reading two weeks of daily prices...", value = 0.05, {
        cc <- if (!is.null(client) && isTRUE(tryCatch(client$connected(), error = function(e) FALSE))) function(cd) { b <- cc_fetch_bars(client, cc_code_epic(cd), "DAY", now - 120 * 86400, now, max_calls = 2, log = function(...) NULL); b } else NULL
        st <- list(); for (k in seq_along(codes)) { cd <- codes[k]; setProgress(0.05 + 0.35 * k / length(codes), detail = nc_label(cd))
          b <- nc_bars(cd, yahoo = yahoo, cc = cc); s <- nc_stats(b, now); if (is.null(s)) { msgs <- c(msgs, sprintf("%s: no daily prices", cd)); next }; s$source <- attr(b, "source"); st[[cd]] <- s }
        if (!length(st)) return(say(paste("No prices could be read:", paste(msgs, collapse = "; ")), "err"))
        setProgress(0.45, message = "Weekly bias, Morning Sheet and the calendar...")
        wb <- tryCatch(wb_from_events(events(), now = now), error = function(e) NULL)
        ms <- tryCatch({ m <- records$current("morning_sheets"); d <- format(as.Date(format(now, "%Y-%m-%d", tz = "Europe/London"))); m <- m[as.character(as.Date(m$sheet_date)) == d, , drop = FALSE]
                         if (nrow(m)) as.list(m[order(as.character(m$saved_at), decreasing = TRUE), , drop = FALSE][1, ]) else NULL }, error = function(e) NULL)
        ff <- tryCatch(ff_fn(), error = function(e) { msgs <<- c(msgs, paste("calendar:", conditionMessage(e))); NULL })
        mk0 <- do.call(rbind, lapply(names(st), function(cd) { s <- st[[cd]]; r <- if (!is.null(wb)) wb_market_row(wb, cd, nc_label(cd)) else NULL
          data.frame(code = cd, label = nc_label(cd), class = nc_class(cd), last = s$last, last_day = s$last_day, chg_pct = s$chg_pct, trend = s$trend, adx = s$adx, bias = if (is.null(r)) "" else r$bias[1], stringsAsFactors = FALSE) }))
        rs <- NULL
        if (isTRUE(input$web) && !is.null(api)) { setProgress(0.55, message = "Web research summary: the news of the last two weeks (Claude API + web search)...")
          rs <- tryCatch({ x <- api$call_claude_web(nc_prompt(mk0, now, wb, ms), max_tokens = 9000, max_searches = 8); nc_parse(x$text, x$sources) }, error = function(e) { msgs <<- c(msgs, paste("web research:", conditionMessage(e))); NULL })
          if (is.null(rs)) msgs <- c(msgs, "web research: no usable reply (the tables keep the app's figures)") }
        nc <- nc_build(st, names(st), rs, wb, ms, ff, now); ctx_val(nc); pos(1L)
        setProgress(0.85, message = "Saving to BigQuery (cc_events and the Atera Hub's flex table)...")
        ok1 <- tryCatch({ store$write("events", nc_event_row(nc, cc_id("EV"))); TRUE }, error = function(e) { msgs <<- c(msgs, paste("cc_events:", conditionMessage(e))); FALSE })
        cat_ <- trimws(input$cat %||% ""); if (!nzchar(cat_)) cat_ <- HUBD_CATEGORY
        hub <- if (isTRUE(tryCatch(connected(), error = function(e) FALSE))) tryCatch(hubd_save("flex", nc_flex_rows(nc, "News", cat_), bq()), error = function(e) { msgs <<- c(msgs, paste("Hub flex table:", conditionMessage(e))); NULL }) else { msgs <- c(msgs, "Hub flex table: BigQuery not connected"); NULL }
        say(paste0(sprintf("Built for %d market%s. ", nrow(nc$markets), if (nrow(nc$markets) == 1) "" else "s"),
                   if (ok1) "Saved to cc_events. " else "", if (!is.null(hub)) sprintf("Saved to the Atera Hub: %s, %d rows (ids %d-%d), Category %s, Topic %s.", hub$table, hub$n, hub$first_id, hub$last_id, cat_, nc_topic(nc)) else "",
                   if (length(msgs)) paste0("<br>Notes: ", htmltools::htmlEscape(paste(msgs, collapse = "; "))) else ""), if (length(msgs) && is.null(hub)) "warn" else "ok") }) })

    output$summary <- renderUI({ nc <- ctx_val(); if (is.null(nc)) return(NULL)
      m <- nc$markets; up <- sum(m$trend == "Up"); dn <- sum(m$trend == "Down")
      tags$div(class = "gd-card", tags$div(class = "t", icon("compass"), sprintf(" Today, %s: %d markets, %d trending up, %d down, %d sideways", format(as.Date(nc$day), "%A %d %B %Y"), nrow(m), up, dn, nrow(m) - up - dn)),
        if (nzchar(nc$summary %||% "")) tags$div(style = "font-size:13px; color:#0f172a; margin:4px 0;", tags$b("Web research summary: "), nc$summary),
        tags$div(style = "font-size:12px; color:#475569;", sprintf("Weekly bias: %s. Morning Sheet: %s. Calendar: %s.%s", if (nzchar(nc$week_of %||% "")) paste("week of", nc$week_of) else "none saved this week",
                 if (isTRUE(nc$morning_sheet)) "today's sheet used" else "none saved today", if (isTRUE(nc$calendar)) "Forex Factory, next 5 days" else "not loaded",
                 if (isTRUE(nc$stand_aside)) " The Morning Sheet says STAND ASIDE today." else ""))) })

    rows_now <- reactive({ nc <- ctx_val(); if (is.null(nc)) return(NULL); fr <- nc_flex_rows(nc, "News", trimws(input$cat %||% HUBD_CATEGORY)); if (is.null(fr)) return(NULL)
      tb <- nc_tables(nc)[[input$tbl %||% "markets"]]; if (is.null(tb)) return(NULL); d <- fr[fr$table_title == tb$title, , drop = FALSE]
      if (identical(input$tbl, "markets") && length(input$cls)) { k <- nc$markets$class %in% input$cls; d <- d[k, , drop = FALSE] }
      d$id <- seq_len(nrow(d)); d })
    output$class_ui <- renderUI({ nc <- ctx_val(); if (is.null(nc) || !identical(input$tbl %||% "markets", "markets")) return(NULL)
      selectizeInput(session$ns("cls"), "Asset class", choices = unique(nc$markets$class), multiple = TRUE, options = list(placeholder = "all")) })
    output$cols_ui <- renderUI({ nc <- ctx_val(); if (is.null(nc)) return(NULL); tb <- nc_tables(nc)[[input$tbl %||% "markets"]]; if (is.null(tb)) return(NULL)
      selectizeInput(session$ns("cols"), "Columns", choices = names(tb$cols[[1]]), multiple = TRUE, options = list(placeholder = "all columns", plugins = list("remove_button"))) })
    observeEvent(list(input$tbl, input$cls), pos(1L), ignoreInit = TRUE)
    observeEvent(input$prev, { d <- rows_now(); if (!is.null(d)) pos(max(1L, pos() - 1L)) })
    observeEvent(input$nxt, { d <- rows_now(); if (!is.null(d)) pos(min(nrow(d), pos() + 1L)) })
    observeEvent(input$jump, { v <- suppressWarnings(as.integer(input$jump)); if (is.finite(v)) pos(v) }, ignoreInit = TRUE)

    output$view <- renderUI({ d <- rows_now(); if (is.null(d) || !nrow(d)) return(tags$div(class = "hubd-note", "Build or reload today's context first."))
      if (identical(input$mode, "grid")) return(nc_flex_html(d, input$cols))
      i <- min(pos(), nrow(d)); kv <- nc_unpack(d$columns_data[i]); if (length(input$cols)) kv <- kv[names(kv) %in% input$cols]; ns <- session$ns
      tr <- kv[["2-week trend"]] %||% ""; pill <- if (nzchar(tr)) tags$span(class = paste("nc-pill", c(Up = "nc-up", Down = "nc-down", Sideways = "nc-side")[[tr]] %||% "nc-side"), tr) else NULL
      tagList(
        tags$div(style = "display:flex; align-items:center; gap:8px; margin:4px 0 8px 0; flex-wrap:wrap;",
          actionButton(ns("prev"), "\u2190 Previous", class = "btn-sm"), tags$b(sprintf("%s %d of %d", d$row_dimension_label[1], i, nrow(d))), actionButton(ns("nxt"), "Next \u2192", class = "btn-sm"),
          selectInput(ns("jump"), NULL, choices = stats::setNames(seq_len(nrow(d)), d$row_index), selected = i, width = "220px")),
        fluidRow(column(if (identical(input$tbl %||% "markets", "markets")) 7 else 12,
                        tags$div(class = "nc-card", tags$h4(d$row_index[i], " ", pill), tags$div(class = "nc-kv", lapply(names(kv), function(k) tagList(tags$div(class = "k", k), tags$div(kv[[k]])))),
                                 if (nzchar(d$notes[i] %||% "")) tags$div(class = "hubd-note", style = "margin-top:6px;", d$notes[i]))),
                 if (identical(input$tbl %||% "markets", "markets")) column(5, plotly::plotlyOutput(ns("spark"), height = "300px"))),
        tags$details(class = "gd-more", tags$summary("The whole table (the row you are on is outlined)"), tags$div(nc_flex_html(d, input$cols, current = i)))) })
    output$spark <- plotly::renderPlotly({ d <- rows_now(); nc <- ctx_val(); req(d, nc); i <- min(pos(), nrow(d)); m <- nc$markets; if (length(input$cls)) m <- m[m$class %in% input$cls, , drop = FALSE]; req(i <= nrow(m))
      y <- suppressWarnings(as.numeric(strsplit(m$closes[i] %||% "", ",")[[1]])); x <- as.Date(strsplit(m$days[i] %||% "", ",")[[1]]); req(length(y) > 1, length(x) == length(y))
      col <- c(Up = "#16a34a", Down = "#dc2626", Sideways = "#475569")[[m$trend[i]]] %||% "#008A82"
      p <- plotly::plot_ly(x = x, y = y, type = "scatter", mode = "lines+markers", line = list(color = col, width = 2.5), marker = list(size = 5, color = col), hovertemplate = "%{x|%d %b}: %{y}<extra></extra>")
      plotly::layout(p, title = list(text = sprintf("%s: last 15 daily closes", m$label[i]), font = list(size = 13, color = "#002C3C")),
                     shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = m$high[i], y1 = m$high[i], line = list(color = "#94a3b8", dash = "dot")),
                                   list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = m$low[i], y1 = m$low[i], line = list(color = "#94a3b8", dash = "dot"))),
                     xaxis = list(title = ""), yaxis = list(title = ""), margin = list(l = 50, r = 10, t = 40, b = 30)) |> plotly::config(displayModeBar = FALSE) })
    output$sources <- renderUI({ nc <- ctx_val(); s <- nc$sources; if (is.null(s) || !NROW(s)) return(NULL); s <- s[nzchar(s$url %||% ""), , drop = FALSE]; if (!nrow(s)) return(NULL)
      tags$details(class = "gd-more", tags$summary(icon("link"), sprintf(" Sources of the web research summary (%d)", nrow(s))),
        tags$div(tags$ol(style = "font-size:12.5px;", lapply(seq_len(min(nrow(s), 40)), function(i) tags$li(tags$a(href = s$url[i], target = "_blank", if (nzchar(s$title[i] %||% "")) s$title[i] else s$url[i])))))) })
  })
  hubd_studio_server(paste0(id, "_diagrams"), "news", utils::modifyList(studio_ctx, list(news = function() ctx_val())))
  invisible(ctx_val)
}
