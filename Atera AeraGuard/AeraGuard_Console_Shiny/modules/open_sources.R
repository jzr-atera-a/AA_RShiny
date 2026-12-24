# modules/open_sources.R -- Lab · Open tools > Licences and set-up
# Every open-source tool and dataset the console uses or considered, with its licence, whether commercial use is
# allowed, what we must do (credit, keep notices), and the lab's Python check.

open_sources_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Only tools and data whose licence allows commercial use are built in. Datasets marked 'Not used' are research-only or non-commercial: keep them out of training sets for AeraGuard."),
    section_box("Python for the lab", icon_name = "code",
      p("Install once (in the same Python as the detector lab):", tags$code("pip install -r python_backend/requirements-lab.txt")),
      actionButton(ns("check"), "Check", icon = icon("stethoscope")), uiOutput(ns("check_out"))),
    section_box("Tools and datasets", icon_name = "balance-scale", DT::DTOutput(ns("table")))
  )
}

open_sources_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    output$table <- DT::renderDT({
      d <- open_sources()
      d$commercial_ok <- ifelse(is.na(d$commercial_ok), "Conditions", ifelse(d$commercial_ok, "Yes", "No"))
      names(d) <- c("Tool or dataset", "Use here", "Licence", "Commercial use", "What we must do", "Where")
      DT::datatable(d, rownames = FALSE, options = list(pageLength = 25, dom = "ftp", scrollX = TRUE)) |>
        DT::formatStyle("Commercial use", color = DT::styleEqual(c("Yes", "No", "Conditions"), c("#1E9E62", "#C0392B", "#D68910")), fontWeight = "bold")
    })
    chk <- reactiveVal(NULL)
    observeEvent(input$check, lab_run_async("check", cfg = am$cfg, timeout = 180, message = "Checking Python packages", done = function(r) chk(r)))
    output$check_out <- renderUI({ r <- chk(); req(r); if (!isTRUE(r$ok)) status_pill(r$error %||% "Python not found", "error") else tagList(
        kv_table(c(list(Python = r$python, SAPIENT = r$sapient_proto), lapply(r$packages, function(v) if (is.null(v)) status_pill("missing", "error") else v))),
        if (length(r$missing)) status_pill(paste("Missing:", paste(r$missing, collapse = ", ")), "warn") else status_pill("All lab packages found", "ok")) })
  })
}
