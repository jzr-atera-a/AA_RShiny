# R/sims.R - interactive engineering simulators (the "Simulador" tab), after the Plotly simulators of AgentForge Academy.
# A simulator is data plus one function: sliders (P), and f(p) -> list(plot = plotly, stats = character, warn = optional).
# The tab shows the sliders, the chart, a "Computed by the app" panel and a "C\u00f3mo leerlo" panel.

P <- function(id, label, min, max, value, step = NULL, unit = "") list(id = id, label = label, min = min, max = max, value = value, step = step %||% signif((max - min) / 100, 2), unit = unit)
SIM <- function(id, title, desc, params, f, notes = character(0)) list(id = id, title = title, desc = desc, params = params, f = f, notes = notes)
SB <- "#3E8CCA"; SD <- "#324CA0"; SG <- "#8E99AB"; SL <- "#9DBFE4"; SA <- "#D97706"
sl <- function(p, xt, yt, ...) plotly::layout(p, xaxis = list(title = xt, gridcolor = "#E2E6EC", zeroline = FALSE), yaxis = list(title = yt, gridcolor = "#E2E6EC", zeroline = FALSE),
  font = list(family = "Inter, system-ui, sans-serif", size = 12, color = SD), legend = list(orientation = "h", y = -0.2), margin = list(l = 60, r = 20, t = 20, b = 50),
  paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", hovermode = "x unified", ...) |> plotly::config(displaylogo = FALSE)
sfmt <- function(x, d = 3) trimws(formatC(signif(x, d), format = "fg", big.mark = " ", digits = d))
lines_plot <- function(x, ys, cols = c(SB, SD, SL, SG, SA), dash = NULL, xt = "", yt = "") {
  p <- plotly::plot_ly()
  for (k in seq_along(ys)) p <- plotly::add_lines(p, x = x, y = ys[[k]], name = names(ys)[k], line = list(color = cols[(k - 1) %% length(cols) + 1], width = 2.6, dash = dash[k] %||% "solid"))
  sl(p, xt, yt)
}
step_info <- function(t, y) { yf <- tail(y, 1); pk <- max(y); os <- if (yf != 0) max(0, 100 * (pk - yf) / abs(yf)) else 0
  out <- abs(y - yf) > 0.02 * abs(yf); ts <- if (any(out)) t[max(which(out))] else 0
  tr <- tryCatch(t[which(y >= 0.9 * yf)[1]] - t[which(y >= 0.1 * yf)[1]], error = function(e) NA); list(yf = yf, os = os, ts = ts, tr = tr) }

SIMS <- list()   # the simulators of this app are in R/z_sims_bayes.R

# minimal sum of products for 3 variables (Quine-McCluskey on a tiny scale, by brute force over implicants)
logic_min <- function(mins) {
  if (!length(mins)) return("0"); if (length(mins) == 8) return("1")
  terms <- expand.grid(A = c(0, 1, NA), B = c(0, 1, NA), C = c(0, 1, NA)); covers <- function(r) { m <- 0:7; bits <- cbind(m %/% 4, (m %/% 2) %% 2, m %% 2)
    m[apply(bits, 1, function(b) all(is.na(r) | b == r))] }
  imp <- list(); for (i in seq_len(nrow(terms))) { r <- unlist(terms[i, ]); cv <- covers(r); if (length(cv) && all(cv %in% mins)) imp[[length(imp) + 1]] <- list(r = r, cv = cv) }
  best <- NULL; bc <- Inf
  for (k in 1:4) { cmb <- utils::combn(length(imp), k, simplify = FALSE)
    for (cb in cmb) if (all(mins %in% unlist(lapply(imp[cb], `[[`, "cv")))) { cost <- sum(vapply(imp[cb], function(x) sum(!is.na(x$r)), 0)); if (cost < bc) { bc <- cost; best <- imp[cb] } }
    if (!is.null(best)) break }
  lit <- function(r) { s <- paste0(c("A", "B", "C")[!is.na(r)], ifelse(r[!is.na(r)] == 0, "'", "")); if (!length(s)) "1" else paste(s, collapse = "") }
  paste(vapply(best, function(x) lit(x$r), ""), collapse = " + ")
}

sim_ui <- function(s, inst) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(tags$div(class = "tip-box", "Simulator not found: ", s$id))
  ns <- function(x) paste0("sim_", inst, "_", x)
  tags$div(class = "sim-card",
    tags$div(class = "sim-h", icon("sliders-h"), " ", s$title %||% S$title), tags$p(class = "muted", HTML(md_inline(s$desc %||% S$desc))),
    tags$div(class = "sim-grid",
      tags$div(class = "sim-ctl", lapply(S$params, function(q) { v <- s$values[[q$id]] %||% q$value
        sliderInput(ns(q$id), paste0(q$label, if (nzchar(q$unit)) paste0(" (", q$unit, ")") else ""), min = q$min, max = q$max, value = v, step = q$step, width = "100%") })),
      tags$div(class = "sim-plot", plotly::plotlyOutput(ns("plot"), height = s$height %||% "420px"))),
    tags$div(class = "hc-panel", tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("calculator"), " Computed by the app"), uiOutput(ns("stats"))),
             tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("book-reader"), " How to read it"), lapply(c(unlist(s$notes), S$notes), function(n) tags$div(class = "hc-li muted", HTML(md_inline(n)))))))
}
sim_server <- function(s, inst, input, output) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(invisible())
  ns <- function(x) paste0("sim_", inst, "_", x)
  res <- reactive({ p <- lapply(S$params, function(q) input[[ns(q$id)]] %||% (s$values[[q$id]] %||% q$value)); names(p) <- vapply(S$params, `[[`, "", "id")
    tryCatch(S$f(p), error = function(e) list(plot = NULL, stats = paste("No se pudo calcular:", conditionMessage(e)))) })
  output[[ns("plot")]] <- plotly::renderPlotly({ r <- res(); req(r$plot); r$plot })
  output[[ns("stats")]] <- renderUI(tagList(lapply(Filter(Negate(is.null), as.list(res()$stats)), function(x) tags$div(class = "hc-li", x))))
}
