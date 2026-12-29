# ---- module ----------------------------------------------
# id:           calendar_charts
# name:         Charts
# icon:         chart-gantt
# description:  Deadline timeline, weekly load, readiness against deadlines, workload by person and the follow-up funnel
# packages:     shiny
# -----------------------------------------------------------

calendar_charts_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, layout_columns(col_widths = c(3, 9),
      numericInput(ns("months"), "Months ahead", 6, min = 1, max = 18),
      p(class = "small muted", "Computed from the calendar and the appointed actions. Red = deadline; colours as in the Calendar legend."))),
    card("Timeline of key dates by opportunity", plotOutput(ns("timeline"), height = "420px")),
    layout_columns(col_widths = c(6, 6),
      card("Events per week", plotOutput(ns("weekly"), height = "300px")),
      card("Readiness: share of actions done against days to the deadline", plotOutput(ns("ready"), height = "300px"))),
    layout_columns(col_widths = c(6, 6),
      card("Workload by person (open actions by status)", plotOutput(ns("load"), height = "320px")),
      card("Follow-up funnel", plotOutput(ns("funnel"), height = "320px"))))
}

calendar_charts_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ev <- reactive({
      e <- events_for(ctx)
      e[as.Date(e$date) >= Sys.Date() - 7 & as.Date(e$date) <= Sys.Date() + 30 * max(1, num0(input$months)), , drop = FALSE]
    })
    av <- reactive(assignment_view(ev(), assignments_latest(ctx$read("assignments"))))
    empty <- function(msg) { par(mar = c(0, 0, 0, 0)); plot.new(); text(.5, .5, msg, col = "#5b6b77") }
    col_of <- function(k) unname(ifelse(is.na(EVENT_KIND_COLOURS[k]), "#9aa8b2", EVENT_KIND_COLOURS[k]))

    output$timeline <- renderPlot(res = 96, {
      e <- ev(); if (!nrow(e)) return(empty("No dated events in this period."))
      e$row <- ifelse(nzchar(e$programme), e$programme, "Other dates")
      rows <- unique(e$row[order(e$date)]); rows <- head(rows, 18); e <- e[e$row %in% rows, , drop = FALSE]
      y <- match(e$row, rev(rows)); d <- as.Date(e$date)
      par(mar = c(4, 16, 1, 1), family = "sans")
      xl <- range(c(Sys.Date(), d)); plot(d, y, xlim = xl + c(-3, 3), ylim = c(.5, length(rows) + .5), type = "n", yaxt = "n", xaxt = "n", xlab = "", ylab = "", bty = "n")
      if (diff(xl) < 75) { ticks <- seq(xl[1] - as.integer(format(xl[1], "%u")) + 1, xl[2] + 7, by = "week"); lab <- format(ticks, "%d %b") }
      else { ticks <- seq(as.Date(format(xl[1], "%Y-%m-01")), xl[2] + 31, by = "month"); lab <- format(ticks, "%b %y") }
      axis(1, ticks, lab, cex.axis = .8, col = "#9aa8b2")
      abline(v = ticks, col = "#eef1f3"); abline(h = seq_along(rows), col = "#f4f6f7")
      axis(2, seq_along(rows), substr(rev(rows), 1, 34), las = 1, cex.axis = .75, tick = FALSE)
      abline(v = Sys.Date(), col = "#0f4a5c", lty = 2); text(Sys.Date(), length(rows) + .45, "today", cex = .7, col = "#0f4a5c", pos = 4)
      for (r in unique(y)) { dd <- sort(d[y == r]); if (length(dd) > 1) segments(min(dd), r, max(dd), r, col = "#cfd8dc", lwd = 3) }
      points(d, y, pch = ifelse(e$kind == "deadline", 18, 16), cex = ifelse(e$kind == "deadline", 2.2, 1.5), col = col_of(e$kind))
      n <- table(av()$event_id); has <- e$event_id %in% names(n)
      nb <- e$kind == "deadline" & !has
      if (any(nb)) text(d[nb], y[nb], "nobody", col = "#c0392b", pos = 3, cex = .7, font = 2)
    })
    output$weekly <- renderPlot(res = 96, {
      e <- ev(); if (!nrow(e)) return(empty("No dated events."))
      wk <- as.Date(cut(as.Date(e$date), "week")); weeks <- seq(min(wk), max(wk), by = "week")
      m <- table(factor(wk, levels = as.character(weeks)), factor(ifelse(e$kind == "deadline", "deadline", "other"), levels = c("deadline", "other")))
      par(mar = c(5, 4, 2.5, 1))
      top <- max(rowSums(m)); barplot(t(m), col = c("#c0392b", "#1a9aa8"), border = NA, names.arg = format(weeks, "%d %b"), las = 2, cex.names = .75,
                                      ylab = "events", yaxt = "n", ylim = c(0, top * 1.05))
      axis(2, at = unique(round(pretty(c(0, top)))), las = 1, cex.axis = .8)
      legend("top", c("deadlines", "other dates"), fill = c("#c0392b", "#1a9aa8"), border = NA, bty = "n", cex = .8, horiz = TRUE, inset = c(0, -0.12), xpd = TRUE)
    })
    output$ready <- renderPlot(res = 96, {
      e <- ev(); e <- e[e$kind == "deadline" & e$days_left >= -7, , drop = FALSE]; a <- av()
      if (!nrow(e)) return(empty("No deadlines in this period."))
      share <- vapply(e$event_id, function(x) { z <- a[a$event_id == x & a$status != "declined", , drop = FALSE]; if (!nrow(z)) NA_real_ else mean(z$status == "done") * 100 }, 0)
      par(mar = c(4, 4, 1, 1))
      plot(NA, xlim = c(max(e$days_left, 30), -7), ylim = c(0, 100), xlab = "days to the deadline", ylab = "% of actions done", bty = "n")
      polygon(c(14, 0, 0, 14), c(0, 0, 50, 50), col = rgb(.75, .22, .17, .12), border = NA); text(7, 45, "at risk", col = "#c0392b", cex = .8)
      abline(v = 0, col = "#0f4a5c", lty = 2)
      ok <- !is.na(share); points(e$days_left[ok], share[ok], pch = 19, cex = 1.6, col = ifelse(share[ok] < 50 & e$days_left[ok] <= 14, "#c0392b", "#1a9aa8"))
      if (any(!ok)) points(e$days_left[!ok], rep(2, sum(!ok)), pch = 4, cex = 1.4, col = "#c0392b", lwd = 2)
      text(e$days_left, ifelse(ok, share, 2), substr(e$programme, 1, 18), pos = 3, cex = .65, col = "#5b6b77")
      legend("topleft", c("actions on track", "at risk", "nobody appointed"), pch = c(19, 19, 4), col = c("#1a9aa8", "#c0392b", "#c0392b"), bty = "n", cex = .75)
    })
    output$load <- renderPlot(res = 96, {
      a <- av(); a <- a[a$status %in% OPEN_STATUS, , drop = FALSE]; if (!nrow(a)) return(empty("No open actions."))
      st <- c("assigned", "accepted", "in_progress", "blocked"); cols <- c("#9aa8b2", "#22c3d6", "#1a9aa8", "#c0392b")
      m <- table(factor(a$status, levels = st), a$email); m <- m[, order(colSums(m)), drop = FALSE]
      par(mar = c(4.5, 13, 2.5, 1))
      top <- max(colSums(m)); barplot(m, horiz = TRUE, col = cols, border = NA, las = 1, cex.names = .75, xlab = "", xaxt = "n", xlim = c(0, top * 1.05))
      axis(1, at = unique(round(pretty(c(0, top)))), cex.axis = .8)
      legend("top", names(ASSIGN_STATUS)[match(st, ASSIGN_STATUS)], fill = cols, border = NA, bty = "n", cex = .68, horiz = TRUE, inset = c(0, -0.1), xpd = TRUE)
      late <- tapply(a$overdue, a$email, sum)[colnames(m)]; if (any(late > 0, na.rm = TRUE)) mtext(paste("Overdue:", paste(names(late)[late > 0], late[late > 0], collapse = ", ")), side = 1, line = 2.8, cex = .7, col = "#c0392b")
    })
    output$funnel <- renderPlot(res = 96, {
      a <- av(); if (!nrow(a)) return(empty("Nobody appointed yet."))
      n <- c(Appointed = nrow(a), Confirmed = sum(a$status %in% c("accepted", "in_progress", "blocked", "done")),
             `In progress or done` = sum(a$status %in% c("in_progress", "done")), Done = sum(a$status == "done"))
      par(mar = c(2, 11, 1, 4))
      b <- barplot(rev(n), horiz = TRUE, col = rev(c("#0f4a5c", "#1a9aa8", "#22c3d6", "#2f9e6e")), border = NA, las = 1, xlim = c(0, max(n) * 1.45), cex.names = .85)
      text(rev(n), b, paste0(rev(n), " (", round(100 * rev(n) / max(1, n[1])), "%)"), pos = 4, cex = .8)
    })
  })
}
