# modules/revision_register.R -- Project > Monitoring Officer > Needs revision (1.8.0)
# Every item labelled NEEDS REVISION across the console, in one list, with an owner, what "done" means, and a tick.

revision_register_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    section_box("Items that need a person, data, hardware or a change of wording", icon_name = "exclamation-circle",
                p(class = "help-block", "These cannot be finished in software alone. Each shows the red NEEDS REVISION label where it appears in the console. Tick one when its 'done when' is met; the Monitoring Officer pack lists them."),
                DTOutput(ns("tbl")), actionButton(ns("toggle"), "Mark the selected item done / not done", icon = icon("check-square"))),
    section_box("Data that is simulated until the hardware exists", icon_name = "microchip",
                hw_note(text = "Each item below shows this purple legend on its tab. Tick one when the real device or test has replaced the simulated data.",
                        replace_with = "the hardware or the lab result named in each row."),
                DTOutput(ns("hw")), actionButton(ns("toggle_hw"), "Mark the selected item replaced / not replaced", icon = icon("check-square"))))
}

revision_register_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    st <- reactiveVal(store_read("revision_status", list()))
    output$kpis <- renderUI({ d <- revision_items_df(); done <- sum(vapply(d$id, function(k) isTRUE(st()[[k]]), TRUE))
      h <- hw_items_df(); hd <- sum(vapply(h$id, function(k) isTRUE(st()[[k]]), TRUE))
      kpi_row(kpi_card("Need revision", nrow(d) - done, sprintf("%d done of %d", done, nrow(d)), "exclamation-circle", if (done < nrow(d)) "warn" else "ok"),
              kpi_card("Simulated data", nrow(h) - hd, sprintf("%d replaced by hardware of %d", hd, nrow(h)), "microchip", if (hd < nrow(h)) "warn" else "ok")) })
    output$hw <- renderDT({
      d <- hw_items_df(); d$Replaced <- ifelse(vapply(d$id, function(k) isTRUE(st()[[k]]), TRUE), "yes", "")
      datatable(d[, c("Area", "Tab", "Simulated now", "Replace with", "Replaced")], rownames = FALSE, selection = "single",
                options = list(dom = "t", pageLength = 30)) |> DT::formatStyle("Replaced", backgroundColor = DT::styleEqual("yes", "#E8F6EE"))
    })
    observeEvent(input$toggle_hw, {
      i <- input$hw_rows_selected; if (!length(i)) { showNotification("Select an item first", type = "warning"); return() }
      k <- hw_items_df()$id[i]; s <- st(); s[[k]] <- !isTRUE(s[[k]]); st(s); store_write("revision_status", s)
      audit_log("hardware_status", k, detail = if (s[[k]]) "replaced" else "simulated")
    })
    output$tbl <- renderDT({
      d <- revision_items_df(); d$Done <- ifelse(vapply(d$id, function(k) isTRUE(st()[[k]]), TRUE), "yes", "")
      datatable(d[, c("Gap", "Area", "What needs revising", "Owner", "Done when", "Done")], rownames = FALSE, selection = "single",
                options = list(dom = "t", pageLength = 30)) |> DT::formatStyle("Done", backgroundColor = DT::styleEqual("yes", "#E8F6EE"))
    })
    observeEvent(input$toggle, {
      i <- input$tbl_rows_selected; if (!length(i)) { showNotification("Select an item first", type = "warning"); return() }
      k <- revision_items_df()$id[i]; s <- st(); s[[k]] <- !isTRUE(s[[k]]); st(s); store_write("revision_status", s)
      audit_log("revision_status", k, detail = if (s[[k]]) "done" else "reopened")
    })
  })
}
