# modules/Home/today.R
# Start Here > Today (same as the Android app): what needs attention, Google Cloud, the website, connections and
# scheduled tasks, and the recent tabs, on one page. Save the summary as Word / Markdown / Text.

today_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$div(style = "display:flex;align-items:center;justify-content:space-between;background:#fff;border-radius:10px;padding:8px 14px;margin-bottom:14px",
             tags$h3(style = "margin:0;color:#002C3C;font-weight:600", textOutput(ns("date"), inline = TRUE)),
             tags$span(tags$button(class = "btn btn-default", title = "Search tabs", onclick = "document.getElementById('hub_search_btn').click()", icon("magnifying-glass")),
                       actionButton(ns("refresh"), "Refresh", icon = icon("rotate")))),
    fluidRow(
      box(title = tagList(icon("bell"), " Needs attention"), status = "danger", solidHeader = TRUE, width = 6, uiOutput(ns("attention"))),
      box(title = tagList(icon("cloud"), " Google Cloud"), status = "primary", solidHeader = TRUE, width = 6, uiOutput(ns("cloud")))),
    fluidRow(
      box(title = tagList(icon("chart-line"), " Website"), status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("web"))),
      box(title = tagList(icon("plug"), " Connections and tasks"), status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("conn")))),
    fluidRow(box(title = tagList(icon("clock-rotate-left"), " Recent tabs"), status = "info", solidHeader = TRUE, width = 12, uiOutput(ns("recent")))),
    fluidRow(box(title = "Save this summary", status = "success", solidHeader = TRUE, width = 12, text_save_ui(ns("save_summary"), "Save summary"))))
}

today_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0)
    observeEvent(input$refresh, tick(tick() + 1))
    clock <- reactive({ tick(); invalidateLater(60000); cs <- cloud_state(session); cs$tick; cs$parts; Sys.time() })
    output$date <- renderText({ clock(); format(Sys.Date(), "%A %d/%m/%Y") })
    go <- function(tab, label, sub = "", icn = "chevron-right", colour = "#008A82") tags$div(style = "margin:6px 0",
      tags$span(style = sprintf("color:%s", colour), icon(icn)), " ",
      if (is.null(tab)) tags$b(label) else tags$a(href = "#", tags$b(label), onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority:'event'}); return false;", session$ns("goto"), tab)),
      if (nzchar(sub)) tags$div(class = "text-muted", style = "margin-left:20px", sub))
    observeEvent(input$goto, nav_goto(session, input$goto))

    output$attention <- renderUI({
      clock(); s <- cloud_settings(); sn <- s$snapshot; cur <- sn$currency %||% ""; due <- library_due(); errs <- session_error_count()
      over <- (s$budget %||% 0) > 0 && (sn$forecast %||% 0) > s$budget
      failed <- AUTO_TASKS$id[vapply(AUTO_TASKS$id, function(t) auto_on(t, s) && grepl("Failed", auto_result(t, s)), TRUE)]
      x <- tagList(
        if (over) go("cloud_costs", sprintf("Cloud cost forecast %s is over the budget %s", cloud_money(sn$forecast, cur), cloud_money(s$budget, cur)), icn = "triangle-exclamation", colour = "#C62828"),
        if ((sn$findings %||% 0) > 0) go("cloud_security", sprintf("%d security finding(s) in Google Cloud", sn$findings), sprintf("public: %s, old keys: %s", sn$public %||% 0, sn$old_keys %||% 0), "shield-halved", "#C62828"),
        if (due$cards + due$decisions > 0) go("lib_review", sprintf("%d card(s) to review, %d decision(s) to check", as.integer(due$cards), as.integer(due$decisions)), "Knowledge Library", "layer-group", "#E08E45"),
        if (errs > 0) go("session_logs", sprintf("%d error line(s) in this session's log", errs), "API Settings > Debug Console", "bug", "#E08E45"),
        lapply(failed, function(t) go("automation", paste(AUTO_TASKS$title[AUTO_TASKS$id == t], "failed"), auto_result(t, s), "circle-xmark", "#C62828")))
      if (!over && (sn$findings %||% 0) == 0 && due$cards + due$decisions == 0 && errs == 0 && !length(failed)) go(NULL, "Nothing needs attention", icn = "circle-check", colour = "#2E7D32") else x
    })
    output$cloud <- renderUI({
      clock(); s <- cloud_settings(); sn <- s$snapshot; cur <- sn$currency %||% ""
      if (!nzchar(sn$at %||% "")) return(go("cloud_overview", "Not read yet", "Open Cloud & Data > Overview and press Refresh all", "cloud", "#888"))
      over <- (s$budget %||% 0) > 0 && (sn$forecast %||% 0) > s$budget
      tagList(go("cloud_costs", sprintf("This month %s - forecast %s", cloud_money(sn$month, cur), cloud_money(sn$forecast, cur)), paste("last month", cloud_money(sn$last_month, cur)), "sterling-sign", if (over) "#C62828" else "#008A82"),
              go("cloud_resources", sprintf("%s resources - %s APIs on", sn$resources %||% 0, sn$apis %||% 0), sprintf("%s without labels", sn$unlabelled %||% 0), "boxes-stacked"),
              go("cloud_savings", sprintf("%s saving recommendation(s)", sn$recs %||% 0), paste(cloud_money(sn$savings, cur), "per month"), "piggy-bank", if ((sn$recs %||% 0) > 0) "#E08E45" else "#2E7D32"),
              tags$div(class = "text-muted", "Last refresh ", sn$at))
    })
    output$web <- renderUI({
      tick(); ga <- session$userData$ga$app
      if (is.null(ga) || !identical(ga$mode, "live")) return(go("settings", "Website Analytics not connected", "API Settings > Website Analytics", "link-slash", "#888"))
      r <- tryCatch(GA_ENV$ga_run_report(ga$conn, ga$property_id, character(0), c("activeUsers", "sessions", "screenPageViews"), Sys.Date() - 6, Sys.Date()), error = function(e) e)
      if (inherits(r, "error")) return(go("overview", "Not read", conditionMessage(r), "circle-xmark", "#C62828"))
      v <- function(k) { x <- suppressWarnings(as.numeric(r[[k]][1])); if (is.na(x)) "-" else format(x, big.mark = ",") }
      go("overview", sprintf("%s visitors, %s sessions, %s page views in the last 7 days", v("activeUsers"), v("sessions"), v("screenPageViews")), icn = "users")
    })
    output$conn <- renderUI({
      clock(); s <- cloud_settings()
      ok <- function(b) if (isTRUE(b)) list("circle-check", "#2E7D32") else list("circle-xmark", "#C62828")
      tagList(
        { o <- ok(api_manager$bq_authenticated); go("bq_config", "BigQuery", if (isTRUE(api_manager$bq_authenticated)) api_manager$bq_project_id %||% "" else "not connected", o[[1]], o[[2]]) },
        { o <- ok(api_manager$claude_authenticated); go("claude_config", "Claude", if (isTRUE(api_manager$claude_authenticated)) "connected" else "no key", o[[1]], o[[2]]) },
        lapply(seq_len(nrow(AUTO_TASKS)), function(i) go("automation", AUTO_TASKS$title[i], if (auto_on(AUTO_TASKS$id[i], s)) (auto_result(AUTO_TASKS$id[i], s) %|g|% "not run yet") else "off",
                                                       "clock", if (auto_on(AUTO_TASKS$id[i], s)) "#008A82" else "#888")))
    })
    output$recent <- renderUI({
      r <- setdiff(session$userData$recent() %||% character(0), id)
      if (!length(r)) return(tags$div(class = "text-muted", "The tabs you open appear here."))
      tags$div(lapply(r, function(m) tags$button(class = "btn btn-default btn-sm", style = "margin:3px", hub_tab_label(m),
                                                  onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority:'event'})", session$ns("goto"), m))))
    })
    text_save_server("save_summary", tab_id = id, spec = function() list(title = "Today", text = today_summary(api_manager)))
  })
}
