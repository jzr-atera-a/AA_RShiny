# modules/system_connections.R
# Every outside service, its light, the reason and when it was checked (same lights as the sidebar).

system_connections_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(class = "suite-note", "Each service is checked the first time you open the group that needs it, not when the suite starts,",
        " and keeps that result for this session. Check again for a fresh result. Addresses are in Connections > Hub and Connections > Google."),
    actionButton(ns("all"), "Check all", icon = icon("sync"), class = "btn-primary"),
    br(), br(),
    uiOutput(ns("table")),
    section_box("Hub certificate", icon_name = "certificate", uiOutput(ns("cert")),
      actionButton(ns("cert_check"), "Check the hub's certificate", icon = icon("search")),
      p(class = "suite-note", "Pin it by setting hub_cert_sha256 (or hub_cert_pem) in config/console_config.yml or AERAGUARD_HUB_CERT_SHA256.")))
}

system_connections_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$all, api_manager$check_conn(names(CONN_SERVICES), force = TRUE))
    for (sid in names(CONN_SERVICES)) local({
      s <- sid
      observeEvent(input[[paste0("re_", s)]], api_manager$check_conn(s, force = TRUE))
    })
    cert <- reactiveVal(NULL)
    observeEvent(input$cert_check, cert(hub_cert_check(isolate(api_manager$cfg)$hub_url, hub_pin(isolate(api_manager$cfg)))))
    output$cert <- renderUI({
      r <- cert() %||% api_manager$hub$cert
      if (is.null(r)) return(p("Not checked yet (checked automatically before a live hub link opens)."))
      kv_table(list(Result = status_pill(r$detail, if (isTRUE(r$ok)) "ok" else "error"), `SHA-256` = tags$code(r$fingerprint),
                    `Days to expiry` = if (is.na(r$days_left)) "-" else r$days_left))
    })
    output$table <- renderUI({
      res <- api_manager$conn
      tags$table(class = "table suite-conn-table",
        tags$thead(tags$tr(tags$th("Service"), tags$th("State"), tags$th("Reason"), tags$th("Checked"), tags$th(""))),
        tags$tbody(lapply(names(CONN_SERVICES), function(s) {
          r <- res[[s]] %||% conn_result("off", "Not checked yet")
          tags$tr(tags$td(tags$span(class = "suite-conn-dot", style = paste0("background:", conn_colour(r$status))), " ", CONN_SERVICES[[s]]$label),
                  tags$td(conn_word(r$status)), tags$td(r$detail),
                  tags$td(if (is.null(res[[s]])) "-" else format(r$at, "%H:%M:%S")),
                  tags$td(actionLink(session$ns(paste0("re_", s)), "Check again")))
        })))
    })
  })
}
