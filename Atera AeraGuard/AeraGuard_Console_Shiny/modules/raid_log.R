# modules/raid_log.R -- Project > Records > RAID log (1.8.0)
# The live log of risks, actions, issues and decisions the CEO reviews weekly (Q10). Starts with the eight risks of
# the Q10 register and the 12 February go / no-go gate.

raid_log_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    fluidRow(column(4, section_box("Add or update", icon_name = "plus",
                      selectInput(ns("type"), "Type", c("Risk", "Action", "Issue", "Decision")),
                      textInput(ns("title"), "Title"), textAreaInput(ns("mit"), "Mitigation, action or note", rows = 3),
                      fluidRow(column(6, selectInput(ns("l"), "Likelihood", c("", "L", "M", "H"))), column(6, selectInput(ns("i"), "Impact", c("", "L", "M", "H")))),
                      fluidRow(column(6, textInput(ns("owner"), "Owner")), column(6, dateInput(ns("due"), "Due", value = Sys.Date() + 7))),
                      actionButton(ns("add"), "Add", class = "btn-primary", icon = icon("plus")),
                      hr(), p(class = "help-block", "Select a row in the log, then:"),
                      actionButton(ns("close"), "Close it", icon = icon("check")), actionButton(ns("reopen"), "Reopen", icon = icon("undo")))),
             column(8, section_box("Log", icon_name = "clipboard-list", DTOutput(ns("tbl")), downloadButton(ns("dl"), "Download (CSV)")))))
}

raid_log_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    items <- reactiveVal(raid_load())
    save <- function(x) { items(x); store_write("raid_log", x) }
    output$kpis <- renderUI({
      d <- raid_df(items()); open <- d[d$status != "closed", , drop = FALSE]
      high <- sum(open$type == "Risk" & open$likelihood == "H" & open$impact == "H")
      overdue <- sum(nzchar(open$due) & suppressWarnings(as.Date(open$due)) < Sys.Date(), na.rm = TRUE)
      kpi_row(kpi_card("Open risks", sum(open$type == "Risk"), sprintf("%d high likelihood and impact", high), "exclamation-triangle", if (high) "warn" else "ok"),
              kpi_card("Open actions", sum(open$type == "Action"), NULL, "tasks", "brand"), kpi_card("Open issues", sum(open$type == "Issue"), NULL, "bug", if (sum(open$type == "Issue")) "warn" else "ok"),
              kpi_card("Decisions", sum(d$type == "Decision"), sprintf("%d open", sum(open$type == "Decision")), "gavel", "brand"),
              kpi_card("Overdue", overdue, "open items past their due date", "clock", if (overdue) "error" else "ok"))
    })
    output$tbl <- renderDT({
      d <- raid_df(items())
      datatable(d[, c("id", "type", "title", "likelihood", "impact", "owner", "status", "due", "mitigation")], rownames = FALSE, selection = "single",
                colnames = c("Id", "Type", "Title", "L", "I", "Owner", "Status", "Due", "Mitigation / note"),
                options = list(dom = "ftp", pageLength = 12, order = list(list(6, "desc")))) |>
        DT::formatStyle("status", color = DT::styleEqual(c("open", "closed"), c("#C0392B", "#5B6B7A")))
    })
    observeEvent(input$add, {
      if (!nzchar(trimws(input$title))) { showNotification("A title, please", type = "warning"); return() }
      x <- items()
      x[[length(x) + 1]] <- list(id = raid_next_id(x, input$type), type = input$type, title = trimws(input$title), likelihood = input$l, impact = input$i,
                                 owner = trimws(input$owner), status = "open", mitigation = trimws(input$mit), raised = format(Sys.Date()),
                                 due = if (length(input$due) && !is.na(input$due)) format(input$due) else "", by = am$who())
      save(x); audit_log("raid_add", x[[length(x)]]$id, detail = input$title)
      updateTextInput(session, "title", value = ""); updateTextAreaInput(session, "mit", value = "")
    })
    set_status <- function(st) { i <- input$tbl_rows_selected; if (!length(i)) { showNotification("Select a row first", type = "warning"); return() }
      x <- items(); x[[i]]$status <- st; x[[i]]$updated <- format(Sys.Date()); save(x); audit_log("raid_status", x[[i]]$id, detail = st) }
    observeEvent(input$close, set_status("closed")); observeEvent(input$reopen, set_status("open"))
    output$dl <- downloadHandler(filename = function() sprintf("aeraguard_raid_%s.csv", Sys.Date()), content = function(f) utils::write.csv(raid_df(items()), f, row.names = FALSE))
  })
}
