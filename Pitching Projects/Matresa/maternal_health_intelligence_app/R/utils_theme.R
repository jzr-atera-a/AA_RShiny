# R/utils_theme.R
# ==============================================================================
# Shared look-and-feel helpers: plotly theme, colour scales, the SIMULATED
# marker, concept notes and the reference panel.
#
# SYNTHETIC-DATA LABELLING RULE (applies app-wide)
# ------------------------------------------------
# Every figure, KPI and table built from the simulated cohort carries a visible
# marker in the figure itself, not only in a caption. No simulated number may
# appear in a results or findings section of any deliverable. This rule exists
# because a plausible-looking trajectory plot built from fabricated records is
# indistinguishable from a real one at a glance.
# ==============================================================================

`%||%` <- function(x, y) if (is.null(x)) y else x

# -- Brand palette ------------------------------------------------------------
PAL <- list(
  cream     = "#FDFAF4",   # page ground
  card      = "#FFFFFF",
  warm      = "#F5EFE6",
  teal      = "#224B4D",   # structure: header, sidebar, bands
  teal_dp   = "#1B3A3C",
  accent    = "#EE7159",   # coral
  accent_lt = "#2E6F66",
  orange    = "#FF8849",
  mint      = "#B0D4CC",
  text      = "#22403E",
  muted     = "#55736E",
  faint     = "#5A726D",
  red       = "#B23B22",
  amber     = "#9A5F12",
  green     = "#276B55"
)

# -- Status colours used by the readiness module ------------------------------
STATUS_COLOURS <- c(
  have      = "#276B55",   # collected and usable today
  partial   = "#8F6E12",   # collected but sparse, defective or unscheduled
  missing   = "#C4452C",   # not collected at all
  deferred  = "#5A726D",   # deliberately out of scope for this phase
  gated     = "#7A6099"    # feasible but blocked behind governance
)

STATUS_LABELS <- c(
  have     = "Collected",
  partial  = "Partial / defective",
  missing  = "Not collected",
  deferred = "Deferred by decision",
  gated    = "Gated on governance"
)

status_badge <- function(status, label = NULL) {
  status <- as.character(status)
  txt <- label %||% (STATUS_LABELS[[status]] %||% status)
  tags$span(class = "risk-badge",
            style = paste0("background:", STATUS_COLOURS[[status]] %||% "#555", ";"),
            txt)
}

# -- Simulated marker ---------------------------------------------------------
# Inline pill. Put one on every chart box, KPI row and table built from
# simulate_cohort().
sim_badge <- function(note = NULL) {
  tags$span(class = "sim-badge",
            icon("flask"), " SIMULATED",
            if (!is.null(note)) tags$span(class = "sim-badge-note", paste0(" \u00B7 ", note)))
}

# Plotly annotation version, so the marker survives an exported PNG of a chart.
SIM_ANNOTATION <- list(
  text = "SIMULATED DATA",
  xref = "paper", yref = "paper", x = 0.99, y = 1.08,
  xanchor = "right", yanchor = "bottom", showarrow = FALSE,
  font = list(size = 10, color = "rgba(34,64,62,0.55)")
)

# -- Shared plotly theme ------------------------------------------------------
# Every chart sits on this app's dark navy glass card, so gridlines, ticks and
# fonts are light. `simulated = TRUE` stamps the figure itself.
apply_plotly_theme <- function(p, title = NULL, x_title = NULL, y_title = NULL,
                               legend = TRUE, hovermode = "closest",
                               x_range = NULL, y_range = NULL, barmode = NULL,
                               simulated = TRUE, annotations = NULL) {
  axis_base <- function(ttl, rng) {
    ax <- list(title = ttl,
               gridcolor = "rgba(34,64,62,0.12)",
               zerolinecolor = "rgba(34,64,62,0.25)",
               showline = TRUE, linecolor = "rgba(34,64,62,0.25)",
               tickfont = list(color = "#22403E"),
               titlefont = list(color = "#55736E"))
    if (!is.null(rng)) ax$range <- rng
    ax
  }

  anns <- annotations %||% list()
  if (isTRUE(simulated)) anns <- c(anns, list(SIM_ANNOTATION))

  p <- p %>% plotly::layout(
    title = if (!is.null(title)) list(text = title, font = list(size = 14, color = "#ffffff")) else NULL,
    paper_bgcolor = "rgba(0,0,0,0)",
    plot_bgcolor  = "rgba(0,0,0,0)",
    font = list(family = "Helvetica Neue, Arial, sans-serif", size = 12, color = "#22403E"),
    hovermode = hovermode,
    hoverlabel = list(bgcolor = "#FDFAF4", font = list(color = "#ffffff", size = 12),
                      bordercolor = "#EE7159"),
    xaxis = axis_base(x_title, x_range),
    yaxis = axis_base(y_title, y_range),
    barmode = barmode,
    annotations = anns,
    legend = if (legend) list(orientation = "h", y = -0.22,
                              font = list(size = 11, color = "#22403E")) else list(),
    margin = list(t = if (!is.null(title)) 46 else 28, b = 40, l = 55, r = 20)
  ) %>% plotly::config(displaylogo = FALSE,
                       modeBarButtonsToRemove = c("select2d", "lasso2d", "autoScale2d"))
  p
}

# An empty-state figure, so a filtered-to-nothing chart never throws.
empty_plot <- function(message = "No data for this selection") {
  plotly::plot_ly() %>%
    plotly::layout(
      paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
      xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
      annotations = list(list(text = message, xref = "paper", yref = "paper",
                              x = 0.5, y = 0.5, showarrow = FALSE,
                              font = list(color = "#55736E", size = 13)))
    ) %>% plotly::config(displayModeBar = FALSE)
}

# -- Small UI helpers ---------------------------------------------------------
concept_note <- function(...) {
  div(class = "concept-note", icon("info-circle"), " ", ...)
}

# A stronger note for things that block the project, not just explain a chart.
blocker_note <- function(...) {
  div(class = "blocker-note", icon("triangle-exclamation"), " ", ...)
}

kpi_tile <- function(value, label, colour = PAL$accent_lt, sub = NULL) {
  div(class = "kpi-tile",
      div(class = "kpi-value", style = paste0("color:", colour, ";"), value),
      div(class = "kpi-label", label),
      if (!is.null(sub)) div(class = "kpi-sub", sub))
}

reference_panel_ui <- function(ids) {
  items <- lapply(ids, function(id) {
    ref <- REFERENCES[[id]]
    if (is.null(ref)) return(NULL)
    tags$li(style = "margin-bottom:4px;", ref$text)
  })
  items <- Filter(Negate(is.null), items)
  div(class = "reference-panel",
      tags$span(class = "reference-panel-title", icon("book"), " References"),
      tags$ol(style = "margin:6px 0 0 0; padding-left:18px; font-size:11.5px; color:rgba(34,64,62,0.85);",
              items))
}

# Build a plain HTML table from a data frame, with optional per-row status
# badges. Used where DT would be heavier than the content warrants.
simple_table <- function(df, headers = names(df), status_col = NULL,
                         widths = NULL, class = "table table-condensed") {
  head_cells <- lapply(seq_along(headers), function(i) {
    tags$th(style = if (!is.null(widths)) paste0("width:", widths[i], ";") else NULL,
            headers[i])
  })
  body_rows <- lapply(seq_len(nrow(df)), function(r) {
    cells <- lapply(names(df), function(cn) {
      val <- df[[cn]][r]
      if (!is.null(status_col) && cn == status_col) {
        tags$td(status_badge(as.character(val)))
      } else {
        tags$td(HTML(as.character(val)))
      }
    })
    do.call(tags$tr, cells)
  })
  tags$table(class = class,
             tags$thead(do.call(tags$tr, head_cells)),
             do.call(tags$tbody, body_rows))
}
