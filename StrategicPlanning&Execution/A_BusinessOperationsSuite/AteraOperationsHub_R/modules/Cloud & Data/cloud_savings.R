# modules/Cloud & Data/cloud_savings.R
# Cloud & Data > Costs & Savings > Savings: Google's own recommendations (idle VMs, unattached disks, unused IPs and
# images, oversized machines, broad permissions, unattended projects), in every region / zone that holds a resource.

cloud_savings_ui <- function(id) {
  ns <- NS(id)
  tagList(box(title = "Savings and clean-up", status = "primary", solidHeader = TRUE, width = 12,
    p("Google's own recommendations: idle VMs, unattached disks, unused IP addresses and images, oversized machines, permissions broader than needed, unattended projects."),
    actionButton(ns("refresh"), "Refresh", icon = icon("rotate"), class = "btn-success"),
    uiOutput(ns("status")), uiOutput(ns("total")),
    DT::DTOutput(ns("table")),
    uiOutput(ns("errors")),
    text_save_ui(ns("save_list"), "Save list")))
}

cloud_savings_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    observeEvent(input$refresh, withProgress(message = "Asking the Recommender...", cloud_run(cs, "savings", function() {
      pr <- cloud_project(api_manager)
      if (is.null(cs$resources)) cs$resources <- gcp_resources(pr)
      s <- gcp_savings(pr, cs$resources$location); cs$recs <- s$recs; cs$rec_errors <- s$errors
    })))
    output$status <- renderUI(cloud_part_status(cs, "savings"))
    tbl <- reactive({ r <- cs$recs; if (is.null(r)) NULL else transform(r[, c("recommendation", "type", "location", "priority")],
      saving_per_month = ifelse(r$saving > 0, mapply(cloud_money, r$saving, r$currency), "")) })
    output$total <- renderUI({ r <- cs$recs; req(r)
      tags$h4(sprintf("%d recommendation(s): possible saving per month %s", nrow(r), cloud_money(sum(r$saving), r$currency[1] %||% ""))) })
    output$table <- DT::renderDT(DT::datatable(tbl() %||% data.frame(), rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE)))
    output$errors <- renderUI(if (length(cs$rec_errors)) tags$details(tags$summary(sprintf("Not checked (%d)", length(cs$rec_errors))),
      tags$p("Usually a missing Recommender Viewer role or the Recommender API switched off:"), tags$ul(lapply(cs$rec_errors, tags$li))))
    text_save_server("save_list", tab_id = id, spec = function() list(title = paste("Cloud savings -", cloud_project(api_manager)), data = tbl()))
  })
}
