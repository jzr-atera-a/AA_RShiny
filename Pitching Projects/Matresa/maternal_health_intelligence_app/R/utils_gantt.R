# R/utils_gantt.R
# ==============================================================================
# Gantt charts and the other scheduling and distribution-of-work plots.
#
# Drawn with thick plotly segments rather than bars, because a bar chart with a
# date axis needs a base offset that plotly handles inconsistently across
# versions, while a segment takes a start and an end directly and cannot drift.
# ==============================================================================

# ------------------------------------------------------------------ Gantt ----
# df needs: task, start (Date), end (Date), and optionally owner, stream,
# critical. Rows are drawn top to bottom in the order given.
gantt_plot <- function(df, colours = NULL, today = NULL,
                       milestones = NULL, title = NULL,
                       bar_width = 16, show_owner = TRUE) {
  stopifnot(all(c("task", "start", "end") %in% names(df)))
  if (nrow(df) == 0) return(empty_plot("No tasks to show"))

  df$start <- as.Date(df$start)
  df$end   <- as.Date(df$end)
  # Draw top to bottom: plotly puts the first category at the bottom, so the
  # factor levels are reversed.
  df$task  <- factor(df$task, levels = rev(unique(df$task)))

  if (is.null(df$stream)) df$stream <- "Task"
  if (is.null(colours)) {
    lv <- unique(df$stream)
    colours <- setNames(grDevices::colorRampPalette(
      c("#224B4D", "#D96A28", "#8F6E12", "#276B55"))(length(lv)), lv)
  }
  df$colour <- unname(colours[df$stream])
  df$colour[is.na(df$colour)] <- "#EE7159"
  df$days <- as.numeric(df$end - df$start) + 1

  hover <- paste0(
    "<b>", as.character(df$task), "</b><br>",
    format(df$start, "%d %b"), " to ", format(df$end, "%d %b %Y"),
    "  (", df$days, " days)",
    if (show_owner && !is.null(df$owner)) paste0("<br>Owner: ", df$owner) else "")

  p <- plotly::plot_ly()

  # One segment per task. Added individually so each keeps its own colour and
  # hover text; a single vectorised trace would share one colour.
  for (i in seq_len(nrow(df))) {
    p <- p %>% plotly::add_segments(
      x = df$start[i], xend = df$end[i],
      y = df$task[i], yend = df$task[i],
      line = list(color = df$colour[i], width = bar_width),
      hovertext = hover[i], hoverinfo = "text",
      showlegend = FALSE, inherit = FALSE)
  }

  # A marker at each end makes a one-day task visible, which a segment alone
  # would not be.
  p <- p %>% plotly::add_trace(
    x = df$start, y = df$task, type = "scatter", mode = "markers",
    marker = list(size = bar_width * 0.55, color = df$colour,
                  line = list(color = "rgba(0,0,0,0)", width = 0)),
    hovertext = hover, hoverinfo = "text", showlegend = FALSE, inherit = FALSE
  ) %>% plotly::add_trace(
    x = df$end, y = df$task, type = "scatter", mode = "markers",
    marker = list(size = bar_width * 0.55, color = df$colour,
                  line = list(color = "rgba(0,0,0,0)", width = 0)),
    hovertext = hover, hoverinfo = "text", showlegend = FALSE, inherit = FALSE)

  # Legend entries: one invisible trace per stream, so the key names the
  # streams rather than the tasks.
  for (s in names(colours)) {
    if (!s %in% df$stream) next
    p <- p %>% plotly::add_trace(
      x = df$start[1], y = df$task[1], type = "scatter", mode = "markers",
      marker = list(size = 10, color = unname(colours[s]), symbol = "square"),
      name = s, visible = "legendonly", hoverinfo = "skip", inherit = FALSE)
  }

  shapes <- list()
  anns <- list()

  if (!is.null(today)) {
    shapes <- c(shapes, list(list(
      type = "line", xref = "x", yref = "paper",
      x0 = today, x1 = today, y0 = 0, y1 = 1,
      line = list(color = "#9A5F12", width = 2, dash = "dash"))))
    anns <- c(anns, list(list(
      x = today, y = 1.03, xref = "x", yref = "paper", text = "today",
      showarrow = FALSE, font = list(color = "#9A5F12", size = 10),
      xanchor = "left")))
  }

  if (!is.null(milestones)) {
    for (i in seq_len(nrow(milestones))) {
      shapes <- c(shapes, list(list(
        type = "line", xref = "x", yref = "paper",
        x0 = milestones$date[i], x1 = milestones$date[i], y0 = 0, y1 = 1,
        line = list(color = milestones$colour[i], width = 1.5, dash = "dot"))))
      anns <- c(anns, list(list(
        x = milestones$date[i], y = -0.14, xref = "x", yref = "paper",
        text = milestones$label[i], showarrow = FALSE,
        font = list(color = milestones$colour[i], size = 9.5),
        xanchor = "center")))
    }
  }

  p %>%
    apply_plotly_theme(title = title, x_title = "", y_title = "",
                       simulated = FALSE, legend = TRUE,
                       annotations = if (length(anns)) anns else NULL) %>%
    plotly::layout(
      shapes = shapes,
      xaxis = list(type = "date", tickformat = "%d %b",
                   gridcolor = "rgba(34,64,62,0.12)",
                   tickfont = list(color = "#22403E", size = 10)),
      yaxis = list(title = "", automargin = TRUE,
                   gridcolor = "rgba(0,0,0,0)",
                   tickfont = list(color = "#22403E", size = 11)),
      margin = list(l = 10, r = 20, t = if (!is.null(title)) 50 else 34, b = 56))
}

# ------------------------------------------------------------ Risk matrix ----
# A 3 x 3 grid. Likelihood on the vertical, impact on the horizontal, exactly
# as the advisory paper plots it. Several risks can share a cell, so they are
# stacked inside it rather than drawn on top of one another.
risk_matrix_plot <- function(risks) {
  cells <- expand.grid(impact = 1:3, likelihood = 1:3)
  cells$action <- risk_needs_action(cells$likelihood, cells$impact)
  cells$fill <- ifelse(cells$action, "rgba(196,69,44,0.20)", "rgba(34,64,62,0.045)")

  shapes <- lapply(seq_len(nrow(cells)), function(i) list(
    type = "rect", xref = "x", yref = "y",
    x0 = cells$impact[i] - 0.5, x1 = cells$impact[i] + 0.5,
    y0 = cells$likelihood[i] - 0.5, y1 = cells$likelihood[i] + 0.5,
    fillcolor = cells$fill[i],
    line = list(color = "rgba(34,64,62,0.22)", width = 1)))

  # Stack the ids within a cell.
  risks$key <- paste(risks$likelihood, risks$impact)
  risks$slot <- ave(seq_len(nrow(risks)), risks$key, FUN = seq_along)
  n_in_cell <- ave(seq_len(nrow(risks)), risks$key, FUN = length)
  risks$y <- risks$likelihood + 0.17 * ((n_in_cell + 1) / 2 - risks$slot)
  risks$colour <- ifelse(risk_needs_action(risks$likelihood, risks$impact),
                         "#C4452C", "#22403E")

  plotly::plot_ly() %>%
    plotly::add_trace(
      x = risks$impact, y = risks$y, type = "scatter", mode = "text",
      text = risks$id,
      textfont = list(size = 13, color = risks$colour, family = "Arial Black"),
      hovertext = paste0("<b>", risks$id, " ", risks$risk, "</b><br>",
                         "Likelihood: ", RISK_LEVEL_LABELS[risks$likelihood],
                         " \u00B7 Impact: ", RISK_LEVEL_LABELS[risks$impact],
                         "<br>Owner: ", risks$owner),
      hoverinfo = "text", showlegend = FALSE) %>%
    apply_plotly_theme(x_title = "Impact", y_title = "Likelihood",
                       legend = FALSE, simulated = FALSE) %>%
    plotly::layout(
      shapes = shapes,
      xaxis = list(tickmode = "array", tickvals = 1:3, ticktext = RISK_LEVEL_LABELS,
                   range = c(0.4, 3.6), gridcolor = "rgba(0,0,0,0)",
                   zeroline = FALSE, tickfont = list(color = "#22403E")),
      yaxis = list(tickmode = "array", tickvals = 1:3, ticktext = RISK_LEVEL_LABELS,
                   range = c(0.4, 3.6), gridcolor = "rgba(0,0,0,0)",
                   zeroline = FALSE, tickfont = list(color = "#22403E")))
}

# -------------------------------------------------------------- RACI grid ----
# A heatmap would imply an order the codes do not have (R is not "more" than
# C), so the grid is drawn as coloured cells with the code written in each.
raci_plot <- function(mat = RACI_MATRIX) {
  tasks <- rownames(mat)
  actors <- colnames(mat)
  n_t <- length(tasks); n_a <- length(actors)

  long <- expand.grid(task_i = seq_len(n_t), actor_i = seq_len(n_a))
  long$code <- mapply(function(ti, ai) mat[ti, ai], long$task_i, long$actor_i)
  long$colour <- unname(RACI_COLOURS[long$code])
  # Row 1 at the top.
  long$y <- n_t - long$task_i + 1

  shapes <- lapply(seq_len(nrow(long)), function(i) list(
    type = "rect", xref = "x", yref = "y",
    x0 = long$actor_i[i] - 0.46, x1 = long$actor_i[i] + 0.46,
    y0 = long$y[i] - 0.42, y1 = long$y[i] + 0.42,
    fillcolor = long$colour[i],
    line = list(color = "rgba(27,58,60,0.85)", width = 1.5)))

  plotly::plot_ly() %>%
    plotly::add_trace(
      x = long$actor_i, y = long$y, type = "scatter", mode = "text",
      text = ifelse(long$code == "-", "", long$code),
      textfont = list(size = 12.5,
                      color = ifelse(long$code == "C", "#F7E7CC", "#ffffff"),
                      family = "Arial Black"),
      hovertext = paste0("<b>", tasks[long$task_i], "</b><br>",
                         actors[long$actor_i], ": ",
                         unname(RACI_CODES[long$code])),
      hoverinfo = "text", showlegend = FALSE) %>%
    apply_plotly_theme(x_title = "", y_title = "", legend = FALSE,
                       simulated = FALSE) %>%
    plotly::layout(
      shapes = shapes,
      xaxis = list(tickmode = "array", tickvals = seq_len(n_a),
                   ticktext = gsub(" \\(", "<br>(", actors),
                   range = c(0.3, n_a + 0.7), gridcolor = "rgba(0,0,0,0)",
                   zeroline = FALSE, side = "top",
                   tickfont = list(color = "#22403E", size = 10)),
      yaxis = list(tickmode = "array", tickvals = seq_len(n_t),
                   ticktext = rev(tasks),
                   range = c(0.3, n_t + 0.7), gridcolor = "rgba(0,0,0,0)",
                   zeroline = FALSE, automargin = TRUE,
                   tickfont = list(color = "#22403E", size = 10.5)),
      margin = list(l = 10, r = 20, t = 70, b = 20))
}

# ------------------------------------------------- Workload distribution ----
# How many tasks each person holds, split by the kind of involvement.
raci_load_plot <- function() {
  ld <- raci_load()
  ld <- ld[ld$n > 0, , drop = FALSE]
  if (nrow(ld) == 0) return(empty_plot())
  ld$actor <- factor(ld$actor, levels = rev(RACI_ACTORS))

  p <- plotly::plot_ly()
  for (k in c("R", "A", "Rv", "C", "I")) {
    sub <- ld[ld$code == k, , drop = FALSE]
    if (nrow(sub) == 0) next
    p <- p %>% plotly::add_trace(
      x = sub$n, y = sub$actor, type = "bar", orientation = "h",
      name = paste0(k, " \u00B7 ", RACI_CODES[[k]]),
      marker = list(color = unname(RACI_COLOURS[k]),
                    line = list(color = "#FDFAF4", width = 0.5)),
      hovertemplate = paste0("%{y}<br>", RACI_CODES[[k]],
                             ": %{x} tasks<extra></extra>"))
  }
  p %>%
    apply_plotly_theme(x_title = "Tasks", y_title = "", barmode = "stack",
                       simulated = FALSE) %>%
    plotly::layout(
      yaxis = list(title = "", automargin = TRUE, gridcolor = "rgba(0,0,0,0)",
                   tickfont = list(color = "#22403E", size = 10.5)),
      margin = list(l = 10, r = 20, t = 28, b = 40))
}

# ------------------------------------------------------- Issue burn-down ----
# How many issues remain open against each deadline, assuming none is closed
# early. The shape is the point: four deadlines carry the whole load.
issue_deadline_plot <- function(issues = REDACTION_ISSUES) {
  tab <- as.data.frame(table(issues$needed_by), stringsAsFactors = FALSE)
  names(tab) <- c("date", "n")
  tab$date <- as.Date(tab$date)
  tab <- tab[order(tab$date), ]
  tab$blocking <- vapply(tab$date, function(d)
    sum(issues$needed_by == d & issues$blocks_live_text), integer(1))
  tab$other <- tab$n - tab$blocking

  plotly::plot_ly() %>%
    plotly::add_trace(x = tab$date, y = tab$blocking, type = "bar",
                      name = "Blocks live text",
                      marker = list(color = "#C4452C"),
                      hovertemplate = "%{x|%d %b}<br>%{y} blocking<extra></extra>") %>%
    plotly::add_trace(x = tab$date, y = tab$other, type = "bar",
                      name = "Can close in parallel",
                      marker = list(color = "#224B4D"),
                      hovertemplate = "%{x|%d %b}<br>%{y} other<extra></extra>") %>%
    apply_plotly_theme(x_title = "Needed by", y_title = "Issues due",
                       barmode = "stack", simulated = FALSE) %>%
    plotly::layout(xaxis = list(type = "date", tickformat = "%d %b",
                                tickfont = list(color = "#22403E", size = 10)))
}
