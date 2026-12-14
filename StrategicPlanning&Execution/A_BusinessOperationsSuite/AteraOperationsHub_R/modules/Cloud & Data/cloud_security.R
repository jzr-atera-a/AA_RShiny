# modules/Cloud & Data/cloud_security.R
# Cloud & Data > Security & APIs > Security: public resources, owners of the project, service-account keys older than N days.

cloud_security_ui <- function(id) {
  ns <- NS(id)
  tagList(box(title = "Security checks", status = "primary", solidHeader = TRUE, width = 12,
    p("Public resources, owners of the project and service-account keys older than the limit. Read only."),
    fluidRow(column(3, numericInput(ns("days"), "Key age limit (days)", value = 90, min = 7)), column(9, br(), actionButton(ns("refresh"), "Refresh", icon = icon("rotate"), class = "btn-success"))),
    uiOutput(ns("status")), uiOutput(ns("view")), text_save_ui(ns("save_findings"), "Save findings")))
}

cloud_security_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    updateNumericInput(session, "days", value = cloud_settings()$key_days %||% 90)
    observeEvent(input$days, cloud_save(key_days = as.integer(input$days %||% 90)), ignoreInit = TRUE)
    observeEvent(input$refresh, withProgress(message = "Reading access and keys...", cloud_run(cs, "security", function() {
      pr <- cloud_project(api_manager)
      cs$public <- gcp_iam_policies(pr, "policy:(allUsers OR allAuthenticatedUsers)")
      o <- gcp_iam_policies(pr, "policy:roles/owner"); cs$owners <- o[o$role == "roles/owner", , drop = FALSE]
      cs$keys <- gcp_sa_keys(pr)
    })))
    output$status <- renderUI(cloud_part_status(cs, "security"))
    owners <- reactive(unique(trimws(unlist(strsplit(cs$owners$members %||% character(0), ",")))))
    output$view <- renderUI({
      req(!is.null(cs$keys)); lim <- input$days %||% 90; k <- cs$keys
      tagList(
        h4(sprintf("Public access (%d)", nrow(cs$public))),
        if (!nrow(cs$public)) p("Nothing is open to allUsers or allAuthenticatedUsers.") else tags$ul(lapply(seq_len(nrow(cs$public)), function(i) tags$li(sub("^.*/", "", cs$public$resource[i]), ": ", cs$public$role[i]))),
        h4(sprintf("Project owners (%d)", length(owners()))), if (length(owners()) > 2) p(class = "text-warning", "More than two owners: consider giving narrower roles."),
        tags$ul(lapply(owners(), tags$li)),
        h4(sprintf("Service-account keys (%d, %d older than %d days)", nrow(k), sum(k$age_days > lim), lim)),
        DT::datatable(k, rownames = FALSE, options = list(dom = "t", pageLength = 50)) |> DT::formatStyle("age_days", color = DT::styleInterval(lim, c("#2E7D32", "#C62828"))),
        if (any(k$age_days > lim)) p("Rotate old keys: make a new key, put it in the keys folder, then delete the old one in the console."))
    })
    text_save_server("save_findings", tab_id = id, spec = function() {
      k <- cs$keys; lim <- input$days %||% 90
      list(title = paste("Cloud security -", cloud_project(api_manager)), data = rbind(
        if (nrow(cs$public %||% data.frame())) data.frame(Check = "Public access", Item = sub("^.*/", "", cs$public$resource), Detail = cs$public$role),
        if (length(owners())) data.frame(Check = "Project owner", Item = owners(), Detail = ""),
        if (nrow(k %||% data.frame())) data.frame(Check = "Service-account key", Item = k$account, Detail = sprintf("%d days old%s", k$age_days, ifelse(k$age_days > lim, sprintf(" (older than %d days)", lim), "")))))
    })
  })
}
