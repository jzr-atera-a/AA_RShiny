# R/utils_ui.R
# Shared presentation: page headers, KPI cards, status pills, notes, the
# staff-alert banner shown on every page, and the Overview hero.

suite_page_header <- function(title, subtitle, group_label, colour, icon_name) {
  div(class = "suite-page-header", style = paste0("--group-colour:", colour, ";"),
      div(class = "suite-page-icon", icon(icon_name)),
      div(class = "suite-page-text",
          div(class = "suite-page-group", group_label),
          h2(title),
          if (nzchar(subtitle %||% "")) p(subtitle)))
}

kpi_card <- function(label, value, sub = NULL, icon_name = "circle", tone = "neutral") {
  div(class = paste("suite-kpi", paste0("tone-", tone)),
      div(class = "suite-kpi-icon", icon(icon_name)),
      div(class = "suite-kpi-body",
          div(class = "suite-kpi-value", value),
          div(class = "suite-kpi-label", label),
          if (!is.null(sub)) div(class = "suite-kpi-sub", sub)))
}

kpi_row <- function(...) div(class = "suite-kpi-row", ...)

status_pill <- function(text, tone = c("ok", "warn", "error", "idle", "brand")) {
  tone <- match.arg(tone)
  span(class = paste("suite-pill", paste0("pill-", tone)), text)
}

demo_pill <- function(on = TRUE) if (isTRUE(on)) span(class = "suite-pill pill-warn", icon("flask"), " DEMO") else NULL

data_note <- function(text, warn = FALSE) div(class = paste("ag-note", if (warn) "ag-note-warn"), icon(if (warn) "exclamation-triangle" else "info-circle"), span(text))

section_box <- function(title, ..., icon_name = NULL, width = 12, colour = NULL, collapsible = FALSE, collapsed = FALSE) {
  shinydashboard::box(title = tagList(if (!is.null(icon_name)) icon(icon_name), title), width = width, solidHeader = FALSE,
                      status = "primary", collapsible = collapsible || collapsed, collapsed = collapsed,
                      div(style = if (!is.null(colour)) paste0("--group-colour:", colour, ";"), ...))
}

kv_table <- function(rows) {
  tags$table(class = "ag-kv", lapply(names(rows), function(k) tags$tr(tags$th(k), tags$td(rows[[k]]))))
}

fmt_time <- function(t, fmt = "%H:%M:%S") {
  if (is.null(t) || length(t) == 0) return("-")
  if (is.numeric(t)) t <- as.POSIXct(t, origin = "1970-01-01", tz = "UTC")
  out <- format(as.POSIXct(t, tz = "UTC"), fmt, tz = "Europe/London")
  out[is.na(out)] <- "-"
  out
}

fmt_pct <- function(v) if (is.null(v) || is.na(v)) "-" else sprintf("%.0f%%", 100 * v)

# Staff alert banner (top of every page) and the JS that beeps and notifies.
alert_banner_ui <- function() {
  tagList(
    uiOutput("ag_alert_banner"),
    tags$script(src = "js/aeraguard.js")
  )
}

suite_home_ui <- function(groups, modules, info) {
  cards <- lapply(groups, function(g) {
    members <- Filter(function(m) identical(m$manifest$group, g$id), modules)
    if (length(members) == 0) return(NULL)
    column(width = 6, class = "col-lg-4",
      div(class = "suite-group-card", style = paste0("--group-colour:", g$colour, ";"),
        div(class = "suite-group-card-head",
            span(class = "suite-group-card-icon", icon(g$icon)),
            h4(g$label),
            uiOutput(paste0("home_status_", g$id), inline = TRUE)),
        uiOutput(paste0("home_body_", g$id)),
        div(class = "suite-group-steps",
            lapply(seq_along(members), function(i) {
              m <- members[[i]]
              actionLink(paste0("home_nav__", m$manifest$id),
                         label = tagList(span(class = "step-n", i), m$manifest$name),
                         class = "suite-step")
            }))))
  })
  tagList(
    div(class = "suite-hero",
        div(class = "suite-hero-text",
            h1(info$name),
            p(info$description),
            p(class = "suite-hero-meta", info$project %||% "", HTML("&middot;"), paste("Version", info$version))),
        uiOutput("home_kpis")),
    div(class = "suite-today-box",
        div(class = "suite-today-head", icon("calendar-day"), tags$b("Today"), uiOutput("home_today_count", inline = TRUE)),
        uiOutput("home_today")),
    fluidRow(Filter(Negate(is.null), cards))
  )
}

# A link that sends list(row, action, nonce) to input[[input_id]] (one
# observer handles every row; no per-row observers to pile up).
act_link <- function(input_id, row, action, label) {
  tags$a(href = "#", label, onclick = sprintf("Shiny.setInputValue('%s', {row: %d, action: '%s', nonce: Math.random()}); return false;", input_id, as.integer(row), action))
}
