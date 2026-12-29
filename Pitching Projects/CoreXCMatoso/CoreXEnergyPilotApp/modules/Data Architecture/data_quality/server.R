# modules/Data Architecture/data_quality/server.R

psi_stat <- function(ref, cur, bins = 10) {
  br <- unique(quantile(ref, probs = seq(0, 1, length.out = bins + 1)))
  br[1] <- -Inf; br[length(br)] <- Inf
  e <- as.numeric(table(cut(ref, br))) / length(ref); a <- as.numeric(table(cut(cur, br))) / length(cur)
  e <- pmax(e, 1e-4); a <- pmax(a, 1e-4)
  sum((a - e) * log(a / e))
}

drift_sim <- function(scen = "sensor", size = 1, seed = 7, start = 45, days = 90) {
  set.seed(seed)
  hrs <- expand.grid(h = 1:24, day = 1:days)
  m_true <- rep(rnorm(days, 25, 0.3), each = 24) + rnorm(nrow(hrs), 0, 1.2)
  o_true <- rep(rnorm(days, 3.8, 0.06), each = 24) + rnorm(nrow(hrs), 0, 0.25)
  after <- hrs$day > start
  ramp <- pmin(1, pmax(0, (hrs$day - start) / 20))
  m_meas <- m_true; o_meas <- o_true
  if (scen == "feed") { m_true <- m_true + after * size * 3; m_meas <- m_true }
  if (scen == "sensor") o_meas <- o_true + ramp * size * 1.0
  b0 <- 4.0; bm <- 0.03; bo <- 0.06
  true_i <- b0 + bm * (m_true - 25) + bo * (o_true - 3.8)
  if (scen == "real") true_i <- true_i * (1 - after * size * 0.015)
  agg <- function(x) as.numeric(tapply(x, hrs$day, mean))
  actual <- agg(true_i) + rnorm(days, 0, 0.035)
  pred <- b0 + bm * (agg(m_meas) - 25) + bo * (agg(o_meas) - 3.8)
  r <- actual - pred
  sd0 <- sd(r[1:30]); z <- (r - mean(r[1:30])) / sd0
  k <- 0.5; lo <- hi <- numeric(days)
  for (i in 31:days) { lo[i] <- max(0, lo[i - 1] - z[i] - k); hi[i] <- max(0, hi[i - 1] + z[i] - k) }   # monitoring starts after the reference month
  psi_o <- psi_m <- rep(NA_real_, days)
  ref_o <- o_meas[hrs$day <= 30]; ref_m <- m_meas[hrs$day <= 30]
  for (d in 37:days) { w <- hrs$day > d - 7 & hrs$day <= d
    psi_o[d] <- psi_stat(ref_o, o_meas[w]); psi_m[d] <- psi_stat(ref_m, m_meas[w]) }
  base_true <- b0 + bm * (agg(m_true) - 25) + bo * (agg(o_true) - 3.8)
  data.frame(day = 1:days, actual = actual, pred = pred, r = r, lo = lo, hi = hi, psi_o = psi_o, psi_m = psi_m,
             apparent = 100 * (pred - actual) / pred, true_saving = 100 * (base_true - agg(true_i)) / base_true)
}

data_quality_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    TQ <- tag_quality()
    output$tag_head <- renderText(sprintf("%d of %d priority tags pass; %d need an owner before Phase 2 data is used",
                                          sum(TQ$issue == "OK"), nrow(TQ), sum(TQ$issue != "OK")))
    output$tag_plot <- plotly::renderPlotly({
      d <- TQ[order(TQ$issue != "OK", TQ$tag), ]
      col <- ifelse(d$issue == "OK", COL$green, COL$red)
      plotly::plot_ly(y = d$tag, x = 100 * d$completeness, type = "bar", orientation = "h", marker = list(color = col), name = "Completeness %",
                      hovertext = paste0(d$tag, "<br>completeness ", round(100 * d$completeness, 1), "%<br>stuck ", round(100 * d$stuck, 1),
                                         "%<br>out of range ", round(100 * d$out_of_range, 1), "%<br>", d$issue), hoverinfo = "text",
                      text = ifelse(d$issue == "OK", "", d$issue), textposition = "inside", insidetextanchor = "start") %>%
        apply_plotly_theme(x_title = "Hours present (%)", legend = FALSE, x_range = c(80, 101)) %>%
        plotly::layout(margin = list(l = 190), yaxis = list(categoryorder = "array", categoryarray = rev(d$tag)),
                       shapes = list(list(type = "line", x0 = 98, x1 = 98, yref = "paper", y0 = 0, y1 = 1, line = list(color = COL$amber, dash = "dash"))))
    })
    output$tag_table <- renderUI({
      d <- TQ[TQ$issue != "OK", ]
      owner <- c("Gap" = "Digital2win (feed) and Site (historian)", "Stuck value" = "Site instrument technician", "Out of range" = "Site process engineer",
                 "Step change (check units)" = "Site and Digital2win (unit map)")
      cx_table(data.frame(Tag = d$tag, Unit = d$unit, Issue = sprintf("<b style='color:#ffb3a7'>%s</b>", d$issue),
                          `Hours present` = fmt_pct(d$completeness), Stuck = fmt_pct(d$stuck), `Out of range` = fmt_pct(d$out_of_range),
                          Owner = owner[d$issue], check.names = FALSE, stringsAsFactors = FALSE))
    })

    sim <- reactive(drift_sim(input$scen, input$size, input$seed))
    first <- function(x) { i <- which(x); if (length(i)) i[1] else NA }
    det <- reactive({
      s <- sim(); thr <- input$psi_thr
      list(psi_o = first(!is.na(s$psi_o) & s$psi_o > thr & s$day > 30), psi_m = first(!is.na(s$psi_m) & s$psi_m > thr & s$day > 30),
           cus = first((s$lo > input$h | s$hi > input$h) & s$day > 30),
           app = mean(s$apparent[s$day > 60]) - mean(s$apparent[s$day <= 45]), tru = mean(s$true_saving[s$day > 60]))
    })
    dtxt <- function(x) if (is.na(x)) "none" else paste("day", x)
    output$kpis <- renderUI({ D <- det()
      psi1 <- suppressWarnings(min(c(D$psi_o, D$psi_m), na.rm = TRUE)); psi1 <- if (is.finite(psi1)) psi1 else NA
      fluidRow(stat_block(dtxt(psi1), "First input-drift alert (PSI)"), stat_block(dtxt(D$cus), "First residual alert (CUSUM)"),
               stat_block(paste0(formatC(D$app, format = "f", digits = 2), "%"), "Apparent saving, days 61\u201390"),
               stat_block(paste0(formatC(D$tru, format = "f", digits = 2), "%"), "True saving, days 61\u201390"))
    })
    output$verdict <- renderUI({ D <- det()
      conf <- function(d) if (is.na(d)) "no check is triggered" else sprintf("the calibration check on day %d", d + input$delay)
      txt <- switch(input$scen,
        none = "Nothing changed. Any alert here is a false alarm: raise the alert levels if they fire too often, lower them if real problems are missed.",
        sensor = sprintf("False saving: the baseline sees %.2f%% saved, the plant saved nothing. PSI on O2 alerts on %s; %s stops those days being counted. Without the input check the CUSUM alone (%s) would look like a real saving.",
                         D$app, dtxt(D$psi_o), conf(D$psi_o), dtxt(D$cus)),
        feed = sprintf("No saving and no false saving: the ore changed and the baseline followed it. PSI on moisture alerts on %s, a prompt to confirm the baseline still holds outside the range it was trained on.",
                       dtxt(D$psi_m)),
        real = sprintf("Real saving of about %.2f%%: CUSUM alerts on %s while the inputs stay stable (PSI on O2 %s). It is counted only if the Decision Log shows an Accepted Recommendation in use on those days.",
                       D$tru, dtxt(D$cus), if (is.na(D$psi_o)) "quiet" else paste("alerts on day", D$psi_o)))
      div(class = "concept-note", style = "font-size:13px; margin:6px 0;", icon("search"), " ", tags$strong("Verdict: "), txt)
    })
    output$psi <- plotly::renderPlotly({ s <- sim()
      plotly::plot_ly(s, x = ~day) %>%
        plotly::add_lines(y = ~psi_o, name = "PSI, O2 reading", line = list(color = COL$purple, width = 2.5)) %>%
        plotly::add_lines(y = ~psi_m, name = "PSI, ore moisture", line = list(color = COL$light, width = 2.5)) %>%
        apply_plotly_theme(title = "Input drift (PSI, 7-day window against days 1\u201330; log scale)", y_title = "PSI") %>%
        plotly::layout(xaxis = list(range = c(1, 90), title = ""), yaxis = list(type = "log", range = c(-2, 1.2)), shapes = list(
          list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = input$psi_thr, y1 = input$psi_thr, line = list(color = COL$red, dash = "dash")),  # log axis: shapes use data units
          list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = 45, x1 = 45, line = list(color = "rgba(255,255,255,0.5)", dash = "dot"))))
    })
    output$cusum <- plotly::renderPlotly({ s <- sim()
      plotly::plot_ly(s, x = ~day) %>%
        plotly::add_lines(y = ~lo, name = "Less energy than expected", line = list(color = COL$green, width = 2.5)) %>%
        plotly::add_lines(y = ~hi, name = "More energy than expected", line = list(color = COL$amber, width = 2.5)) %>%
        apply_plotly_theme(title = "Baseline residual (CUSUM)", y_title = "CUSUM") %>%
        plotly::layout(xaxis = list(range = c(1, 90), title = ""), shapes = list(
          list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = input$h, y1 = input$h, line = list(color = COL$red, dash = "dash")),
          list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = 45, x1 = 45, line = list(color = "rgba(255,255,255,0.5)", dash = "dot"))))
    })
    output$saving <- plotly::renderPlotly({ s <- sim()
      roll <- stats::filter(s$apparent, rep(1 / 7, 7), sides = 1)
      plotly::plot_ly(s, x = ~day) %>%
        plotly::add_lines(y = as.numeric(roll), name = "Apparent saving (7-day mean)", line = list(color = COL$bright, width = 2.5)) %>%
        plotly::add_lines(y = ~true_saving, name = "True saving", line = list(color = "#ffffff", width = 2, dash = "dash")) %>%
        apply_plotly_theme(title = "What the baseline says vs what really happened (day of the simulation)", y_title = "% saved") %>%
        plotly::layout(xaxis = list(range = c(1, 90), title = ""))
    })
  })
}
