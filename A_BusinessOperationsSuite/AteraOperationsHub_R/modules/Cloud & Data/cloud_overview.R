# modules/Cloud & Data/cloud_overview.R
# Cloud & Data > Cloud Overview > Overview (same as the Android app): the project, an access check per Google API with
# "switch on" links, the summary tiles of the last refresh, and the one-time setup.

cloud_tile <- function(label, value, colour = "#008A82") tags$div(class = "col-sm-4 col-xs-6",
  tags$div(style = sprintf("border-left:5px solid %s;background:#f7fbfb;border-radius:8px;padding:10px 12px;margin-bottom:10px", colour),
           tags$div(style = "font-size:12px;color:#5b6475", label), tags$div(style = "font-size:20px;font-weight:700;color:#002C3C", value)))

cloud_part_status <- function(cs, part) {
  p <- cs$parts[[part]]
  if (is.null(p)) return(tags$div(class = "text-muted", "Not read yet: press Refresh."))
  tagList(if (nzchar(p$error %||% "")) tags$div(class = "alert alert-danger", style = "white-space:pre-wrap", p$error,
                                                  if (!is.na(p$enable_url %||% NA)) tags$a(href = p$enable_url, target = "_blank", " Switch the API on")),
          if (nzchar(p$at %||% "")) tags$div(class = "text-muted", sprintf("Last read %s (%.1f s)", p$at, p$seconds %||% 0)))
}

cloud_overview_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Google Cloud project", status = "primary", solidHeader = TRUE, width = 12,
      p("Everything in the project, summarised. Read only when you press a button; uses the BigQuery service-account key."),
      fluidRow(column(4, textInput(ns("project"), "Project ID", width = "100%")),
               column(8, br(), actionButton(ns("all"), "Refresh all", icon = icon("rotate"), class = "btn-success"),
                      actionButton(ns("check"), "Check access", icon = icon("user-shield")))),
      uiOutput(ns("tiles")),
      text_save_ui(ns("save_summary"), "Save summary")),
    box(title = "Access check", status = "info", solidHeader = TRUE, width = 12, uiOutput(ns("checks"))),
    box(title = "One-time setup", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
      tags$ol(
        tags$li("Google Cloud console > IAM: give the service account these roles on the project: Cloud Asset Viewer, Security Reviewer, Service Usage Viewer (Service Usage Admin to switch APIs off from the app), the Recommender Viewer roles (Compute, IAM, Cloud SQL, Project Utilization), and BigQuery Data Viewer + Job User for the billing dataset."),
        tags$li("Switch on the APIs: Cloud Asset, Recommender, IAM, Service Usage, Cloud Resource Manager (\"Check access\" gives links)."),
        tags$li("Billing > Billing export > BigQuery export: switch on Standard (or Detailed) usage cost into a dataset of this project. Costs are recorded from that day on."))))
}

cloud_overview_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    updateTextInput(session, "project", value = cloud_project(api_manager))
    observeEvent(input$project, if (nzchar(trimws(input$project))) cloud_save(project = trimws(input$project)), ignoreInit = TRUE)
    observeEvent(input$check, {
      pr <- cloud_project(api_manager)
      cs$checks <- withProgress(message = "Checking each Google API...", setNames(lapply(names(GCP_APIS), function(a) gcp_check(pr, a)), names(GCP_APIS)))
    })
    observeEvent(input$all, withProgress(message = "Reading the project...", {
      pr <- cloud_project(api_manager)
      incProgress(0.1, detail = "resources"); cloud_run(cs, "resources", function() cs$resources <- gcp_resources(pr))
      incProgress(0.2, detail = "APIs"); cloud_run(cs, "apis", function() cs$services <- gcp_services(pr))
      incProgress(0.2, detail = "security"); cloud_run(cs, "security", function() {
        cs$public <- gcp_iam_policies(pr, "policy:(allUsers OR allAuthenticatedUsers)")
        o <- gcp_iam_policies(pr, "policy:roles/owner"); cs$owners <- o[o$role == "roles/owner", , drop = FALSE]
        cs$keys <- gcp_sa_keys(pr) })
      incProgress(0.2, detail = "savings"); cloud_run(cs, "savings", function() { s <- gcp_savings(pr, cs$resources$location %||% character(0)); cs$recs <- s$recs; cs$rec_errors <- s$errors })
      tb <- cloud_settings()$billing_table
      if (nzchar(tb %||% "")) { incProgress(0.2, detail = "costs"); cloud_run(cs, "costs", function() cs$costs <- gcp_costs(pr, tb)) }
      cs$tick <- cs$tick + 1
    }))
    snap <- reactive({ cs$tick; cs$parts; cloud_settings()$snapshot })
    output$tiles <- renderUI({
      s <- snap(); cur <- s$currency %||% ""; b <- cloud_settings()$budget %||% 0
      tagList(fluidRow(
        cloud_tile("Cost this month", cloud_money(s$month, cur)),
        cloud_tile("Month forecast", cloud_money(s$forecast, cur), if (b > 0 && (s$forecast %||% 0) > b) "#C62828" else "#008A82"),
        cloud_tile("Resources", s$resources %||% 0), cloud_tile("Enabled APIs", s$apis %||% 0),
        cloud_tile("Security findings", s$findings %||% 0, if ((s$findings %||% 0) > 0) "#C62828" else "#2E7D32"),
        cloud_tile("Possible savings / month", cloud_money(s$savings, cur), if ((s$recs %||% 0) > 0) "#E08E45" else "#2E7D32")),
        if (nzchar(s$at %||% "")) tags$div(class = "text-muted", "Last refresh: ", s$at))
    })
    output$checks <- renderUI({
      ch <- cs$checks
      if (is.null(ch)) return(tags$div(class = "text-muted", "Press \"Check access\"."))
      tags$ul(class = "list-unstyled", lapply(names(GCP_APIS), function(a) {
        e <- ch[[a]]
        tags$li(style = "margin:4px 0", if (is.null(e)) tags$span(style = "color:#2E7D32", icon("circle-check")) else tags$span(style = "color:#C62828", icon("circle-xmark")),
                " ", tags$b(GCP_APIS[[a]]), " ", if (is.null(e)) "OK" else tags$span(e$message),
                if (!is.null(e) && !is.na(e$enable_url %||% NA)) tags$a(href = e$enable_url, target = "_blank", " Switch the API on"))
      }))
    })
    text_save_server("save_summary", tab_id = id, spec = function() {
      s <- cloud_settings()$snapshot; cur <- s$currency %||% ""
      list(title = paste("Google Cloud summary -", cloud_project(api_manager)), subtitle = paste("Last refresh:", s$at %||% "-"),
           data = data.frame(Item = c("Cost this month", "Month forecast", "Last month", "Budget", "Resources", "Enabled APIs", "Security findings", "Possible savings / month"),
                             Value = c(cloud_money(s$month, cur), cloud_money(s$forecast, cur), cloud_money(s$last_month, cur),
                                       if ((cloud_settings()$budget %||% 0) > 0) cloud_money(cloud_settings()$budget, cur) else "not set",
                                       s$resources %||% 0, s$apis %||% 0, s$findings %||% 0, cloud_money(s$savings, cur)), stringsAsFactors = FALSE))
    })
  })
}
