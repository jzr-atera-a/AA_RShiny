# theory_kit.R — the "Maths & Theory" sub-tab shared by DSA Academy and AgentForge Academy.
#
# Every concept topic gets one horizontal sub-tab with the same bands, top to bottom:
#   1. the idea in one line      2. key equations (typeset with KaTeX, bundled offline)
#   3. from first principles     4. cost of time and memory      5. convergence, bounds and guarantees
#   6. try the numbers (an interactive calculator with a live chart)      7. a worked example
# Content lives in plain R lists (see th_spec below); maths is LaTeX inside raw strings r"-(...)-".
# In prose, write inline maths as \( ... \) and display maths as \[ ... \]; KaTeX renders it in the browser.

th_f <- function(name, tex, note = NULL) list(name = name, tex = tex, note = note)                 # a key equation
th_d <- function(title, text, tex = NULL) list(title = title, text = text, tex = tex)              # one derivation step
th_c <- function(what, time, memory, note = "") list(what = what, time = time, memory = memory, note = note)  # a cost row
th_s <- function(h, html) list(h = h, html = html)                                                  # a theory section
th_i <- function(id, label, value, min, max, step = 1) list(id = id, label = label, value = value, min = min, max = max, step = step)
# A calculator: inputs; out(v) returns a named character vector of results; plot(v) returns
# list(x =, series = list(name = y, ...), xlab =, ylab =, logx =, logy =, mark = x value to highlight)
th_w <- function(title, inputs, out, plot = NULL, note = NULL) list(title = title, inputs = inputs, out = out, plot = plot, note = note)
th_spec <- function(idea, formulas = list(), derive = list(), cost = list(), theory = list(), widget = NULL, example = NULL, cost_note = NULL)
  list(idea = idea, formulas = formulas, derive = derive, cost = cost, theory = theory, widget = widget, example = example, cost_note = cost_note)

THEORY <- list()   # topic id -> th_spec(...), filled by the theory content files

th_fmt <- function(x, digits = 3) {
  if (!is.finite(x)) return(if (is.na(x)) "\u2014" else if (x > 0) "\u221E" else "\u2212\u221E")
  a <- abs(x)
  if (a >= 1e15 || (a > 0 && a < 1e-3)) return(gsub("e\\+?(-?)0*([0-9]+)", " \u00D7 10<sup>\\1\\2</sup>", formatC(x, digits = digits - 1, format = "e")))
  trimws(formatC(x, digits = digits, format = "fg", big.mark = ","))
}
th_bytes <- function(b) {
  u <- c("B", "KB", "MB", "GB", "TB", "PB"); k <- if (b <= 0 || !is.finite(b)) 1 else min(length(u), floor(log(b, 1024)) + 1)
  sprintf("%s %s", trimws(formatC(b / 1024^(k - 1), digits = 3, format = "fg")), u[k])
}

th_band <- function(n, title, ...) tags$section(class = "th-band", tags$div(class = "th-band-h", tags$span(class = "th-band-n", n), title), tags$div(class = "th-band-b", ...))

theory_tab_ui <- function(ns, key) {
  x <- THEORY[[key]]
  if (is.null(x)) return(tags$div(class = "th-empty", "No maths page for this topic yet."))
  n <- 0; nx <- function() { n <<- n + 1; n }
  tags$div(class = "th-wrap",
    th_band(nx(), "The idea in one line", tags$div(class = "th-idea th-prose", HTML(x$idea))),
    if (length(x$formulas)) th_band(nx(), "Key equations",
      tags$div(class = "th-grid th-grid-eq", lapply(x$formulas, function(f) tags$div(class = "th-formula",
        tags$div(class = "th-formula-n", f$name), tags$div(class = "th-tex", `data-tex` = f$tex, f$tex),
        if (!is.null(f$note)) tags$div(class = "th-formula-note th-prose", HTML(f$note)))))),
    if (length(x$derive)) th_band(nx(), "From first principles",
      tags$ol(class = "th-steps", lapply(x$derive, function(d) tags$li(tags$div(class = "th-step-t th-prose", HTML(d$title)), tags$div(class = "th-prose", HTML(d$text)),
        if (!is.null(d$tex)) tags$div(class = "th-tex", `data-tex` = d$tex, d$tex))))),
    if (length(x$cost)) th_band(nx(), "Cost: time and memory",
      tags$div(class = "th-table-wrap", tags$table(class = "th-table",
        tags$thead(tags$tr(tags$th("Operation / quantity"), tags$th("Time"), tags$th("Memory"), tags$th("Why"))),
        tags$tbody(lapply(x$cost, function(r) tags$tr(tags$td(class = "th-prose", HTML(r$what)), tags$td(class = "th-prose", HTML(r$time)),
                                                     tags$td(class = "th-prose", HTML(r$memory)), tags$td(class = "th-prose", HTML(r$note))))))),
      if (!is.null(x$cost_note)) tags$div(class = "th-note th-prose", HTML(x$cost_note))),
    if (length(x$theory)) th_band(nx(), "Convergence, bounds and guarantees",
      tags$div(class = "th-grid", lapply(x$theory, function(s) tags$div(class = "th-sec", tags$h5(s$h), tags$div(class = "th-prose", HTML(s$html)))))),
    if (!is.null(x$widget)) { w <- x$widget
      th_band(nx(), paste("Try the numbers \u2014", w$title),
        tags$div(class = "th-calc",
          tags$div(class = "th-calc-in", lapply(w$inputs, function(i) sliderInput(ns(paste0("th_", i$id)), HTML(i$label), min = i$min, max = i$max, value = i$value, step = i$step, width = "100%"))),
          tags$div(class = "th-calc-out", uiOutput(ns("th_out")), if (!is.null(w$plot)) plotlyOutput(ns("th_plot"), height = "300px"),
                   if (!is.null(w$note)) tags$div(class = "th-note th-prose", HTML(w$note))))) },
    if (!is.null(x$example)) th_band(nx(), "Worked example", tags$div(class = "th-prose th-example", HTML(x$example))))
}

theory_server <- function(id, key = id) {
  x <- THEORY[[key]]; if (is.null(x) || is.null(x$widget)) return(invisible(NULL))
  w <- x$widget
  moduleServer(id, function(input, output, session) {
    vals <- reactive({ v <- lapply(w$inputs, function(i) input[[paste0("th_", i$id)]] %||% i$value); names(v) <- vapply(w$inputs, `[[`, "", "id"); v })
    output$th_out <- renderUI({ r <- tryCatch(w$out(vals()), error = function(e) c(Error = conditionMessage(e)))
      tags$div(class = "th-kpis", lapply(seq_along(r), function(k) tags$div(class = "th-kpi", tags$div(class = "th-kpi-v", HTML(r[[k]])), tags$div(class = "th-kpi-l", HTML(names(r)[k]))))) })
    if (!is.null(w$plot)) output$th_plot <- renderPlotly({
      p <- w$plot(vals()); cols <- c("#4F46E5", "#EF4444", "#10B981", "#F59E0B", "#06B6D4", "#A855F7")
      pl <- plot_ly()
      for (k in seq_along(p$series)) pl <- pl %>% add_lines(x = p$x, y = p$series[[k]], name = names(p$series)[k], line = list(color = cols[(k - 1) %% 6 + 1], width = 2.5))
      if (!is.null(p$mark)) pl <- pl %>% add_segments(x = p$mark, xend = p$mark, y = min(unlist(p$series), na.rm = TRUE), yend = max(unlist(p$series), na.rm = TRUE),
                                                       line = list(color = "#94A3B8", dash = "dot"), name = "your setting", showlegend = FALSE)
      pl %>% layout(xaxis = list(title = p$xlab %||% "", type = if (isTRUE(p$logx)) "log" else "-", gridcolor = "#E2E8F0", zeroline = FALSE),
                    yaxis = list(title = p$ylab %||% "", type = if (isTRUE(p$logy)) "log" else "-", gridcolor = "#E2E8F0", zeroline = FALSE),
                    legend = list(orientation = "h", y = -0.25), margin = list(l = 60, r = 20, t = 10, b = 50),
                    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", font = list(family = "Inter, sans-serif", size = 12)) %>%
        config(displaylogo = FALSE) })
  })
}

# Checks used by the test scripts: every spec is complete and every widget evaluates at its defaults.
theory_check <- function() {
  bad <- character(0)
  for (k in names(THEORY)) { x <- THEORY[[k]]
    if (!nzchar(x$idea %||% "")) bad <- c(bad, paste(k, "no idea"))
    if (length(x$formulas) < 3) bad <- c(bad, paste(k, "fewer than 3 formulas"))
    if (length(x$cost) < 2) bad <- c(bad, paste(k, "fewer than 2 cost rows"))
    if (length(x$derive) < 2) bad <- c(bad, paste(k, "fewer than 2 derivation steps"))
    if (length(x$theory) < 2) bad <- c(bad, paste(k, "fewer than 2 theory sections"))
    if (!is.null(x$widget)) { w <- x$widget; v <- lapply(w$inputs, `[[`, "value"); names(v) <- vapply(w$inputs, `[[`, "", "id")
      r <- tryCatch(w$out(v), error = function(e) e); if (inherits(r, "error")) bad <- c(bad, paste(k, "widget out:", conditionMessage(r)))
      if (!is.null(w$plot)) { p <- tryCatch(w$plot(v), error = function(e) e)
        if (inherits(p, "error")) bad <- c(bad, paste(k, "widget plot:", conditionMessage(p)))
        else if (any(vapply(p$series, length, 1L) != length(p$x))) bad <- c(bad, paste(k, "plot series length")) } }
    else bad <- c(bad, paste(k, "no widget")) }
  bad
}
