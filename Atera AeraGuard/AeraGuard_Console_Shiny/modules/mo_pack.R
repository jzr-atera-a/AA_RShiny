# modules/mo_pack.R -- Project > Monitoring Officer > Evidence pack (1.8.0)
# Milestone status with its success criteria and payment, and the monthly evidence pack (timesheets, costs, RAID log,
# budget against actual, deliverables, items needing revision) as a zip for the Monitoring Officer.

mo_pack_ui <- function(id) {
  ns <- NS(id)
  tagList(revision_note("mo_pack"),
    fluidRow(column(7, section_box("Milestones and payments", icon_name = "flag-checkered", uiOutput(ns("ms")))),
             column(5, section_box("Monthly evidence pack", icon_name = "file-archive",
                      selectInput(ns("month"), "Month", c("February 2027" = "2027-02", "March 2027" = "2027-03")),
                      textAreaInput(ns("deliv"), "Deliverables this month (one a line)", rows = 6,
                                    value = "Two AI camera nodes built\nNon-RF sensor integrated\nSAPIENT messages validated on the Dstl harness\nFusion hub, prison digital twin, alerts and evidence log"),
                      downloadButton(ns("dl"), "Download the evidence pack (zip)"), uiOutput(ns("preview"))))))
}

mo_pack_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    status <- reactiveVal(store_read("milestone_status", list()))
    output$ms <- renderUI({
      st <- status()
      tagList(lapply(seq_len(nrow(MILESTONES_PLAN)), function(i) {
        m <- MILESTONES_PLAN[i, ]; s <- st[[m$id]]$status %||% "not started"
        div(class = "ag-item", style = "margin-bottom:10px;",
            tags$b(sprintf("%s %s", m$id, m$name)), " ", status_pill(s, switch(s, done = "ok", `in progress` = "brand", late = "error", "idle")),
            div(class = "ag-item-sub", sprintf("Due %s. Payment GBP %s incl. VAT (GBP %s excl.).", format(m$due, "%d %B %Y"), format(m$payment_inc_vat, big.mark = ","),
                                               format(m$payment_ex_vat, big.mark = ","))),
            div(class = "ag-item-sub", paste("Success criteria:", m$success)),
            selectInput(session$ns(paste0("st_", m$id)), NULL, c("not started", "in progress", "done", "late"), selected = s, width = "180px"))
      }))
    })
    lapply(MILESTONES_PLAN$id, function(k) observeEvent(input[[paste0("st_", k)]], {
      v <- input[[paste0("st_", k)]]; st <- status()
      if (!identical(st[[k]]$status, v)) { st[[k]] <- list(status = v, at = format(Sys.time()), by = am$who()); status(st); store_write("milestone_status", st); audit_log("milestone_status", k, detail = v) }
    }, ignoreInit = TRUE))
    month <- reactive(input$month %||% "2027-02")
    files <- function(dir) mo_pack_files(dir, month(), ts_df(store_read("timesheets", list())), costs_df(store_read("cost_register", list())), raid_load(),
                                         status(), strsplit(trimws(input$deliv %||% ""), "\n")[[1]], store_read("revision_status", list()))
    output$preview <- renderUI({
      d <- tempfile("mo"); f <- files(d); md <- readLines(f[grepl("\\.md$", f)])
      tagList(tags$label("Summary in the pack"), tags$pre(style = "max-height:260px;overflow:auto;font-size:11px;white-space:pre-wrap;", paste(utils::head(md, 40), collapse = "\n")))
    })
    output$dl <- downloadHandler(filename = function() sprintf("AeraGuard_MO_evidence_%s.zip", month()), content = function(zf) {
      d <- tempfile("mo"); f <- files(d)
      old <- setwd(d); on.exit(setwd(old)); utils::zip(zf, basename(f), flags = "-q")
      audit_log("mo_pack", month(), detail = sprintf("%d files", length(f)))
    })
  })
}
