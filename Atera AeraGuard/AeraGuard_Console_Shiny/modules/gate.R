# modules/gate.R -- M1 > Gate
# The 12 February go or no-go gate: checklist, then sign-off. Fusion work
# (M2) starts only when every sensor passes the SAPIENT harness.

gate_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("banner")), checklist_panel_ui(ns, "Gate checklist, 12 February 2027"),
          section_box("Evidence on file for the gate", icon_name = "folder-open", uiOutput(ns("evidence"))),
          section_box("Sign-off", icon_name = "signature", uiOutput(ns("signed")),
                      actionButton(ns("sign"), "Sign the gate as GO", class = "btn-success", icon = icon("thumbs-up")),
                      actionButton(ns("unsign"), "Withdraw sign-off")))
}

gate_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    checklist_panel_server(input, output, session, am, "gate", "Gate checklist, 12 February 2027")
    all_pass <- reactive(all(vapply(am$checklists$gate, function(i) i$result == "pass", TRUE)))
    output$banner <- renderUI({
      d <- as.integer(as.Date("2027-02-12") - Sys.Date())
      data_note(sprintf("Gate on 12 February 2027 (%s). Every check must pass before the gate is signed.", if (d >= 0) paste(d, "days left") else "date passed"), warn = !all_pass())
    })
    output$evidence <- renderUI({
      h <- store_read("harness_last", NULL); f <- store_read("footage_check_last", NULL)
      sim <- (!is.null(h) && length(h$nodes) && any(grepl("Simulated", unlist(lapply(h$nodes, function(n) n$name))))) || (!is.null(f) && isTRUE(f$simulated))
      tagList(if (is.null(h) && is.null(f)) p("No harness run or footage check yet (Lab > SAPIENT check, AI > Detector)."),
        if (sim || is.null(h) || is.null(f)) hw_note(text = "The SAPIENT harness result and the footage check shown here come from the emulator and the simulated clips until the real runs are done.",
                                                       replace_with = "the Dstl harness log for each node and the February recordings checked with the trained model."),
        kv_table(list(`SAPIENT harness` = if (is.null(h)) "not run" else status_pill(if (isTRUE(h$pass)) "pass" else "fail", if (isTRUE(h$pass)) "ok" else "error"),
                      `Footage, day` = if (is.null(f)) "not checked" else sprintf("%.0f%% of drone frames", 100 * f$day_rate),
                      `Footage, night` = if (is.null(f)) "not checked" else sprintf("%.0f%% of drone frames", 100 * f$night_rate))))
    })
    output$signed <- renderUI({ g <- am$gate; if (nzchar(g$by %||% "")) status_pill(sprintf("GO, signed by %s on %s", g$by, g$at), "ok") else status_pill("Not signed", "idle") })
    observeEvent(input$sign, {
      if (!all_pass()) { showNotification("Not every check has passed yet", type = "error"); return() }
      am$save_gate(list(by = am$who(), at = format(Sys.time(), "%Y-%m-%d %H:%M")))
    })
    observeEvent(input$unsign, am$save_gate(list()))
  })
}
