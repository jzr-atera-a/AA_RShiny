# modules/sapient.R -- M1 > SAPIENT
# Every sensor's registration, message rate and Dstl test-harness result.
# Demo: from the demo hub. Live: the hub's /api/sapient, or record harness
# runs by hand; the 12 February gate needs every sensor passing.

sapient_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("All sensors report through SAPIENT (BSI Flex 335 v2) to the fusion hub. The Dstl test harness is run from week one; fusion work starts once every sensor passes (gate, 12 February)."),
    section_box("Sensors on SAPIENT", icon_name = "network-wired", DTOutput(ns("table")),
      div(style = "margin-top:8px;", actionButton(ns("fetch"), "Fetch from the hub", icon = icon("sync")),
          actionButton(ns("pass"), "Record harness pass", icon = icon("check")), actionButton(ns("fail"), "Record harness fail", icon = icon("times")))),
    section_box("Harness runs recorded here", icon_name = "history", DTOutput(ns("runs"))))
}

sapient_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    runs <- reactiveVal(store_read("sapient_runs", list()))
    live <- reactiveVal(NULL)
    observeEvent(input$fetch, {
      if (hub$mode == "demo") { showNotification("Demo hub: status comes from the simulation"); return() }
      r <- tryCatch(fetch_sapient_status(hub$settings$hub_url, hub$settings$hub_token, settings = hub$settings), error = function(e) { app_log("SAPIENT", conditionMessage(e), level = "WARN"); NULL })
      if (is.null(r)) { showNotification("Could not reach the hub's SAPIENT status", type = "error"); return() }
      if (!is.null(cache_note(r))) showNotification(cache_note(r), type = "warning")
      live(r)
    })
    # With a Jetson connected, its links refresh every 10 s (pinned HTTPS); the button still fetches at once.
    observe({
      invalidateLater(10000)
      if (!jetson_connected(isolate(hub))) return()
      r <- tryCatch(fetch_sapient_status(hub$settings$hub_url, hub$settings$hub_token, settings = hub$settings), error = function(e) NULL)
      if (!is.null(r)) live(r)
    })
    status <- reactive({
      hub_tick(am); s <- hub$site; req(s)
      st <- if (hub$mode == "demo" && !is.null(hub$demo)) hub$demo$sapient_status() else live()
      rr <- runs()
      data.frame(Sensor = s$sensors$name, Id = s$sensors$id,
        Registered = vapply(s$sensors$id, function(i) { x <- Find(function(z) identical(z$id, i), st %||% list()); if (is.null(x)) "-" else if (isTRUE(x$registered)) "Yes" else "No" }, ""),
        `Messages/s` = vapply(s$sensors$id, function(i) { x <- Find(function(z) identical(z$id, i), st %||% list()); round(as.numeric(x$msg_rate_hz %||% NA), 2) }, 0),
        Harness = vapply(s$sensors$id, function(i) {
          mine <- Filter(function(z) identical(z$sensor, i), rr)
          if (length(mine)) (if (isTRUE(mine[[length(mine)]]$pass)) "Pass" else "Fail") else if (hub$mode == "demo") "Pass (demo)" else "Not run" }, ""),
        check.names = FALSE, stringsAsFactors = FALSE)
    })
    output$table <- renderDT(datatable(status(), rownames = FALSE, selection = "multiple", options = list(dom = "t")) |>
      formatStyle("Harness", color = styleEqual(c("Pass", "Fail", "Not run", "Pass (demo)"), c("#1E9E62", "#C0392B", "#5B6B7A", "#D68910"))))
    record <- function(pass) {
      sel <- input$table_rows_selected
      if (length(sel) == 0) { showNotification("Select the sensors first", type = "warning"); return() }
      rr <- runs()
      for (i in sel) rr[[length(rr) + 1]] <- list(sensor = status()$Id[i], pass = pass, by = am$who(), at = format(Sys.time(), "%Y-%m-%d %H:%M"))
      store_write("sapient_runs", rr); runs(rr)
    }
    observeEvent(input$pass, record(TRUE)); observeEvent(input$fail, record(FALSE))
    output$runs <- renderDT({
      rr <- runs(); req(length(rr) > 0)
      datatable(data.frame(Sensor = vapply(rr, `[[`, "", "sensor"), Result = ifelse(vapply(rr, function(z) isTRUE(z$pass), TRUE), "Pass", "Fail"),
                           By = vapply(rr, `[[`, "", "by"), At = vapply(rr, `[[`, "", "at"))[rev(seq_along(rr)), ], rownames = FALSE, options = list(dom = "tp"))
    })
  })
}
