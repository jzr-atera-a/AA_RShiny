# modules/sapient_check.R -- M1 > SAPIENT and gate > SAPIENT check
# Builds real BSI Flex 335 v2.0 messages (official Dstl proto files, Apache-2.0) from the hub's sensors, recent
# detections and alerts; checks them against the rules of the Dstl SAPIENT Test Harness (mandatory fields from the
# schema, ULID / UUID ids, ICD version, confidences 0..1, the classification taxonomy, location or range-bearing);
# sends them, framed as the harness expects (4-byte little-endian length + protobuf), to a local test node, to the
# Dstl test harness on a Windows PC, or to any fusion node; and checks a capture of real messages from a node.

sapient_check_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("The 12 February gate needs every sensor talking SAPIENT. Check the messages here every day; then run the official Dstl test harness (Windows) once a week and before the gate. Real node messages can be captured and checked below."),
    fluidRow(
      column(5,
        section_box("Build and check", icon_name = "check-double",
          p("Builds a Registration and a StatusReport per sensor, a DetectionReport per recent detection (camera: location; acoustic: bearing) and the hub's alerts, then checks every message."),
          sliderInput(ns("n"), "Recent detections to include", 5, 100, 30, step = 5),
          actionButton(ns("build"), "Build and check", class = "btn-primary", icon = icon("cogs")),
          actionButton(ns("selftest"), "Build, check and send to a local test node", icon = icon("vial")),
          uiOutput(ns("summary")),
          downloadButton(ns("dl_bin"), "Messages (.bin)"), downloadButton(ns("dl_json"), "Messages (.json)")),
        section_box("Send to the Dstl test harness or a fusion node", icon_name = "paper-plane",
          p("Start the Dstl BSI Flex 335 v2 Test Harness on a Windows PC (github.com/dstl/BSI-Flex-335-v2-Test-Harness). Sensor nodes connect to its data agent, by default port 14000. Each sensor connects separately and registers first."),
          textInput(ns("host"), "Address", "127.0.0.1"), numericInput(ns("port"), "Port", 14000, min = 1, max = 65535),
          actionButton(ns("send"), "Send", icon = icon("paper-plane")), uiOutput(ns("send_out"))),
        section_box("Harness emulation (tasking included)", icon_name = "vial",
          hw_note("hw_harness"),
          p("Grades a node the way the Dstl harness does: registration first, valid messages, status reports on time, and four tasks (Get Status, a detection threshold, a look-at that a fixed camera must reject, an unknown mode that must be rejected), each answered with a TaskAck within 5 s."),
          actionButton(ns("hsim"), "Run against a simulated node", class = "btn-primary", icon = icon("play")),
          tags$details(tags$summary("Or listen for a real Jetson node"),
            p("Point the node's sapient endpoint at this PC and port, then press Listen (30 s)."),
            numericInput(ns("hport"), "Listen on port", 14100, min = 1024, max = 65535),
            actionButton(ns("hlisten"), "Listen 30 s", icon = icon("satellite-dish"))),
          uiOutput(ns("hout"))),
        section_box("Check a capture from a real node", icon_name = "file-import",
          p("A file of framed messages (4-byte little-endian length + protobuf), for example saved by the hub from a sensor's connection."),
          fileInput(ns("cap"), NULL, accept = c(".bin", ".dat")), uiOutput(ns("cap_out")))),
      column(7,
        section_box("Messages", icon_name = "list", DT::DTOutput(ns("table"))),
        section_box("Rules applied", icon_name = "book",
          tags$ul(
            tags$li("Every field the schema marks mandatory is present (read from the proto files' own options), and mandatory enums are not UNSPECIFIED."),
            tags$li("node_id is a UUID; report, object and alert ids are ULIDs (as the harness)."),
            tags$li("Registration: icd_version is exactly 'BSI Flex 335 v2.0'; every mode has a task with concurrent_tasks and a region definition."),
            tags$li("DetectionReport: a location or a range-bearing, not both; confidences 0 to 1; classes from the SAPIENT taxonomy (Air Vehicle > UAV Rotary Wing, Animal > Bird ...)."),
            tags$li("Alert: confidence and ranking 0 to 1.")),
          p(class = "suite-note", "These are the rules of the harness's validators that apply to our messages. The harness itself remains the authority: run it before the gate."))))
  )
}

sapient_check_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    res <- reactiveVal(NULL); sent <- reactiveVal(NULL); cap <- reactiveVal(NULL)
    run <- function(extra = character()) {
      hub <- am$hub
      d <- lab_dir("sapient")
      inp <- file.path(d, "input.json")
      writeLines(jsonlite::toJSON(sapient_input(hub, input$n), auto_unbox = TRUE, digits = NA, null = "null"), inp)
      withProgress(message = "Building SAPIENT messages", {
        r <- lab_run(c("sapient-run", "--input", shQuote(inp), "--out", shQuote(d), extra), am$cfg, timeout = 120)
      })
      if (!isTRUE(r$ok)) { showNotification(r$error %||% "Failed", type = "error"); return(NULL) }
      audit_log("sapient_check", paste(r$messages, "messages"), paste(r$problems, "problems"))
      r
    }
    observeEvent(input$build, { r <- run(); if (!is.null(r)) { res(r); sent(NULL) } })
    observeEvent(input$selftest, { r <- run("--selftest"); if (!is.null(r)) { res(r); sent(r) } })
    observeEvent(input$send, {
      r <- run(c("--host", shQuote(input$host), "--port", as.integer(input$port), "--wait", 3))
      if (!is.null(r)) { res(r); sent(r) }
    })
    output$summary <- renderUI({
      r <- res(); req(r)
      tagList(br(), kv_table(list(Messages = r$messages,
        Problems = status_pill(if (r$problems == 0) "None: all messages pass" else paste(r$problems, "problem(s)"), if (r$problems == 0) "ok" else "error"),
        Framing = r$framing)))
    })
    output$table <- DT::renderDT({
      r <- res(); req(r)
      rows <- r$rows
      df <- data.frame(Kind = rows$kind, Sensor = rows$sensor, `Node id` = substr(rows$node_id, 1, 8), Bytes = rows$bytes,
                       Problems = vapply(rows$problems, function(p) if (length(p)) paste(p, collapse = "; ") else "-", ""), check.names = FALSE)
      DT::datatable(df, rownames = FALSE, options = list(pageLength = 15, dom = "tip"))
    })
    output$send_out <- renderUI({
      r <- sent(); req(r)
      if (!is.null(r$send_error)) return(div(status_pill("Not sent", "error"), p(r$send_error)))
      s <- r$sent
      tagList(p(tags$b("Target: "), r$target),
              tags$table(class = "ag-kv", lapply(seq_len(nrow(s)), function(i) tags$tr(tags$th(s$sensor[i]),
                tags$td(if (is.na(s$registration_accepted[i] %||% NA)) status_pill("No registration reply", "warn")
                        else if (isTRUE(s$registration_accepted[i])) status_pill("Registration accepted", "ok") else status_pill("Registration rejected", "error"),
                        " ", paste(unlist(s$ack_reasons[[i]]), collapse = "; "))))))
    })
    # Downloads exist once messages were built (testServer reads every output: guard the file).
    output$dl_bin <- downloadHandler(filename = function() "aeraguard_sapient_messages.bin",
                                     content = function(f) { src <- file.path(lab_dir("sapient"), "sapient_messages.bin"); if (file.exists(src)) file.copy(src, f) else writeBin(raw(0), f) })
    output$dl_json <- downloadHandler(filename = function() "aeraguard_sapient_messages.json",
                                      content = function(f) { src <- file.path(lab_dir("sapient"), "sapient_messages.json"); if (file.exists(src)) file.copy(src, f) else writeLines("[]", f) })
    hres <- reactiveVal(NULL)
    observeEvent(input$hsim, lab_run_async(c("harness-sim", "--seconds", 14), cfg = am$cfg, timeout = 90, message = "Harness emulation (about 14 s)",
      done = function(r) { hres(r)
        if (isTRUE(r$ok)) { store_write("harness_last", r); audit_log("harness_sim", if (isTRUE(r$pass)) "pass" else "fail", "simulated node") } }))
    observeEvent(input$hlisten, lab_run_async(c("harness-sim", "--port", as.integer(input$hport), "--seconds", 30), cfg = am$cfg, timeout = 90,
      message = "Listening for a node (30 s)", done = function(r) { hres(r)
        if (isTRUE(r$ok)) { store_write("harness_last", r); audit_log("harness_listen", if (isTRUE(r$pass)) "pass" else "fail", paste(length(r$nodes$node_id), "node(s)")) } }))
    output$hout <- renderUI({
      r <- hres(); req(r)
      if (!isTRUE(r$ok)) return(status_pill(r$error %||% "Failed", "error"))
      if (!length(r$nodes)) return(status_pill("No node connected", "warn"))
      n <- r$nodes
      tagList(br(), status_pill(if (isTRUE(r$pass)) "All tests pass" else "Some tests fail", if (isTRUE(r$pass)) "ok" else "error"),
        lapply(seq_len(nrow(n)), function(i) { t <- n$tests[[i]]
          tagList(h5(n$name[i], tags$small(substr(n$node_id[i], 1, 8))),
                  tags$table(class = "ag-kv", lapply(seq_len(nrow(t)), function(j) tags$tr(tags$th(t$name[j]),
                    tags$td(status_pill(if (t$pass[j]) "pass" else "fail", if (t$pass[j]) "ok" else "error"), " ", t$detail[j]))))) }))
    })
    observeEvent(input$cap, cap(lab_run(c("sapient-validate", "--file", shQuote(input$cap$datapath)), am$cfg)))
    output$cap_out <- renderUI({
      r <- cap(); req(r)
      if (!isTRUE(r$ok)) return(status_pill(r$error %||% "Could not read the file", "error"))
      bad <- r$rows[vapply(r$rows$problems, length, 0L) > 0, , drop = FALSE]
      tagList(kv_table(list(Messages = r$messages, `Trailing bytes` = r$trailing_bytes,
                            Problems = status_pill(if (r$problems == 0) "None" else r$problems, if (r$problems == 0) "ok" else "error"))),
              if (nrow(bad)) tags$ul(lapply(seq_len(nrow(bad)), function(i) tags$li(bad$kind[i], ": ", paste(bad$problems[[i]], collapse = "; ")))))
    })
  })
}
