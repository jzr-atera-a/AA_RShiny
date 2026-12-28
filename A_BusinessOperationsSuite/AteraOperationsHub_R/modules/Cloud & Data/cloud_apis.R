# modules/Cloud & Data/cloud_apis.R
# Cloud & Data > Security & APIs > APIs: every API switched on in the project; switch off what is not used
# (APIs this app needs are marked and cannot be switched off from here).

CLOUD_CORE_APIS <- c("bigquery.googleapis.com", "bigquerystorage.googleapis.com", "iam.googleapis.com", "iamcredentials.googleapis.com",
                     "serviceusage.googleapis.com", "cloudasset.googleapis.com", "cloudresourcemanager.googleapis.com", "drive.googleapis.com",
                     "analyticsdata.googleapis.com", "analyticsadmin.googleapis.com", "recommender.googleapis.com", "logging.googleapis.com", "monitoring.googleapis.com")

cloud_apis_ui <- function(id) {
  ns <- NS(id)
  tagList(box(title = "Enabled APIs", status = "primary", solidHeader = TRUE, width = 12,
    p("Every API switched on in the project. Switch off what you do not use (fewer ways in, fewer surprise costs). APIs this app needs are marked."),
    actionButton(ns("refresh"), "Refresh", icon = icon("rotate"), class = "btn-success"), uiOutput(ns("status")),
    DT::DTOutput(ns("table")),
    fluidRow(column(6, selectInput(ns("off"), "Switch off", choices = NULL, width = "100%")), column(6, br(), actionButton(ns("disable"), "Switch off the API", icon = icon("power-off"), class = "btn-danger"))),
    text_save_ui(ns("save_list"), "Save list")))
}

cloud_apis_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    load <- function() withProgress(message = "Reading the enabled APIs...", cloud_run(cs, "apis", function() cs$services <- gcp_services(cloud_project(api_manager))))
    observeEvent(input$refresh, load())
    output$status <- renderUI(cloud_part_status(cs, "apis"))
    tbl <- reactive({ s <- cs$services; if (is.null(s)) NULL else data.frame(API = ifelse(nzchar(s$title), s$title, s$name), Name = s$name,
                                                                                `Used by this app` = ifelse(s$name %in% CLOUD_CORE_APIS, "yes", ""), check.names = FALSE) })
    observe({ s <- cs$services; if (!is.null(s)) updateSelectInput(session, "off", choices = setdiff(s$name, CLOUD_CORE_APIS)) })
    output$table <- DT::renderDT(DT::datatable(tbl() %||% data.frame(), rownames = FALSE, options = list(pageLength = 50)))
    observeEvent(input$disable, {
      req(nzchar(input$off %||% ""))
      showModal(modalDialog(title = paste("Switch off", input$off, "?"), "Anything that uses it will stop working until it is switched on again. Google refuses if other APIs depend on it or it was used recently.",
                            footer = tagList(modalButton("Cancel"), actionButton(session$ns("confirm"), "Switch off", class = "btn-danger"))))
    })
    observeEvent(input$confirm, {
      removeModal()
      r <- tryCatch({ gcp_disable_service(cloud_project(api_manager), input$off); NULL }, error = function(e) conditionMessage(e))
      if (is.null(r)) { showNotification(paste(input$off, "switched off."), type = "message"); load() } else showNotification(r, type = "error", duration = 15)
    })
    text_save_server("save_list", tab_id = id, spec = function() list(title = paste("Enabled APIs -", cloud_project(api_manager)), data = tbl()))
  })
}
