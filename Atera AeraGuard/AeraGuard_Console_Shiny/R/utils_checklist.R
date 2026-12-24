# R/utils_checklist.R
# Shared checklist panel (Gate, Pre-compliance, Install): pass / fail /
# open per item, who and when, a note, and a Markdown export.

checklist_panel_ui <- function(ns, title) {
  section_box(title, icon_name = "clipboard-check",
    uiOutput(ns("cl_summary")),
    DTOutput(ns("cl_table")),
    div(style = "margin-top:8px;",
        actionButton(ns("cl_pass"), "Pass", icon = icon("check"), class = "btn-success"),
        actionButton(ns("cl_fail"), "Fail", icon = icon("times"), class = "btn-danger"),
        actionButton(ns("cl_open"), "Reopen", icon = icon("undo")),
        actionButton(ns("cl_note"), "Add note", icon = icon("sticky-note")),
        actionButton(ns("cl_add"), "Add item", icon = icon("plus")),
        downloadButton(ns("cl_export"), "Export (Markdown)")))
}

checklist_panel_server <- function(input, output, session, am, list_id, title) {
  ns <- session$ns
  items <- reactive(am$checklists[[list_id]] %||% list())
  output$cl_summary <- renderUI({
    it <- items(); n <- length(it)
    pass <- sum(vapply(it, function(i) i$result == "pass", TRUE)); fail <- sum(vapply(it, function(i) i$result == "fail", TRUE))
    div(style = "margin-bottom:8px;", status_pill(sprintf("%d of %d passed", pass, n), if (pass == n && n > 0) "ok" else "idle"), " ",
        if (fail > 0) status_pill(sprintf("%d failed", fail), "error"))
  })
  output$cl_table <- renderDT({
    df <- checklist_df(items())
    if (nrow(df) == 0) return(datatable(data.frame()))
    df$result <- c(pass = "Pass", fail = "Fail", open = "Open")[df$result]
    datatable(df[, c("text", "result", "by", "at", "note")], rownames = FALSE, selection = "multiple",
              colnames = c("Check", "Result", "By", "When", "Note"), options = list(dom = "t", pageLength = 100, ordering = FALSE)) |>
      formatStyle("result", color = styleEqual(c("Pass", "Fail", "Open"), c("#1E9E62", "#C0392B", "#5B6B7A")), fontWeight = "bold")
  })
  set_result <- function(result, note = NULL) {
    sel <- input$cl_table_rows_selected
    if (length(sel) == 0) { showNotification("Select one or more checks first", type = "warning"); return() }
    all <- am$checklists; it <- all[[list_id]]
    for (i in sel) {
      it[[i]]$result <- result %||% it[[i]]$result
      if (!is.null(result)) { it[[i]]$by <- if (result == "open") "" else am$who(); it[[i]]$at <- if (result == "open") "" else format(Sys.time(), "%Y-%m-%d %H:%M") }
      if (!is.null(note)) it[[i]]$note <- note
    }
    all[[list_id]] <- it; am$save_checklists(all)
  }
  observeEvent(input$cl_pass, set_result("pass"))
  observeEvent(input$cl_fail, set_result("fail"))
  observeEvent(input$cl_open, set_result("open"))
  observeEvent(input$cl_note, showModal(modalDialog(title = "Note for the selected checks", textAreaInput(ns("cl_note_text"), NULL, width = "100%"),
    footer = tagList(modalButton("Cancel"), actionButton(ns("cl_note_save"), "Save", class = "btn-primary")))))
  observeEvent(input$cl_note_save, { set_result(NULL, input$cl_note_text); removeModal() })
  observeEvent(input$cl_add, showModal(modalDialog(title = "New check", textInput(ns("cl_new"), NULL, width = "100%"),
    footer = tagList(modalButton("Cancel"), actionButton(ns("cl_new_save"), "Add", class = "btn-primary")))))
  observeEvent(input$cl_new_save, {
    if (!nzchar(trimws(input$cl_new))) return()
    all <- am$checklists; it <- all[[list_id]]
    it[[length(it) + 1]] <- list(id = paste0(list_id, "_", length(it) + 1, "_", as.integer(Sys.time())), text = trimws(input$cl_new), result = "open", by = "", at = "", note = "")
    all[[list_id]] <- it; am$save_checklists(all); removeModal()
  })
  output$cl_export <- downloadHandler(filename = function() paste0("AeraGuard_", list_id, "_checklist.md"),
                                      content = function(f) writeLines(checklist_export_md(title, items()), f))
}
