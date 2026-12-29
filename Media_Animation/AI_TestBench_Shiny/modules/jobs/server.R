# modules/jobs/server.R - every background job: status, progress line, cost, cancel

jobs_frame <- function(jobs) {
  if (length(jobs) == 0) {
    return(data.frame(id = character(), Job = character(), Kind = character(), Status = character(),
                      Progress = character(), `Est. USD` = numeric(), `Elapsed (s)` = numeric(),
                      check.names = FALSE, stringsAsFactors = FALSE))
  }
  now <- Sys.time()
  data.frame(
    id = vapply(jobs, `[[`, "", "id"),
    Job = vapply(jobs, `[[`, "", "label"),
    Kind = vapply(jobs, `[[`, "", "kind"),
    Status = vapply(jobs, function(j) tb_status_chip(j$status), ""),
    Progress = vapply(jobs, function(j) htmltools::htmlEscape(substr(j$detail %||% "", 1, 160)), ""),
    `Est. USD` = round(vapply(jobs, function(j) j$est, 0), 3),
    `Elapsed (s)` = vapply(jobs, function(j) {
      if (is.na(j$started)) 0 else round(as.numeric(difftime(if (is.na(j$finished)) now else j$finished, j$started, units = "secs")))
    }, 0),
    check.names = FALSE, stringsAsFactors = FALSE
  )[rev(seq_along(jobs)), ]
}

jobs_server <- function(id, st, procs) {
  moduleServer(id, function(input, output, session) {
    frame <- reactive(jobs_frame(st$jobs))

    output$kpis <- renderUI({
      j <- st$jobs
      cnt <- function(s) sum(vapply(j, function(x) x$status %in% s, logical(1)))
      tb_kpi_row(
        tb_kpi(cnt("running"), "Running", sprintf("limit %d at once (Settings)", st$max_jobs), "#4F46E5", "spinner"),
        tb_kpi(cnt("queued"), "Queued", "start as slots free up", "#0284C7", "hourglass-half"),
        tb_kpi(cnt("done"), "Finished", "files are in outputs", "#059669", "circle-check"),
        tb_kpi(cnt(c("error", "cancelled")), "Failed or cancelled", "select one to see why", "#DC2626", "circle-exclamation"),
        tb_kpi(fmt_usd(reserved_total(j)), "Reserved", "held against the budget", "#D97706", "wallet"))
    })

    # Draw once, then swap the data in place so the selection survives progress updates
    output$table <- renderDT({
      DT::datatable(isolate(frame()), rownames = FALSE, selection = "single", escape = c(2, 3), class = "tb-dt compact hover",
                    options = list(pageLength = 15, dom = "tip", language = list(emptyTable = "No background jobs yet"),
                                   columnDefs = list(list(visible = FALSE, targets = 0), list(width = "34%", targets = 4))))
    })
    proxy <- dataTableProxy("table")
    observe(replaceData(proxy, frame(), rownames = FALSE, resetPaging = FALSE, clearSelection = "none"))

    observeEvent(input$cancel, {
      i <- input$table_rows_selected
      if (length(i) == 0) return(showNotification("Select a job first.", type = "warning"))
      jid <- frame()$id[i]
      if (job_cancel(st, jid, procs)) showNotification("Job cancelled.", type = "message")
      else showNotification("That job is not running.", type = "warning")
    })

    observeEvent(input$clear, {
      j <- st$jobs
      st$jobs <- j[vapply(j, function(x) x$status %in% ACTIVE_STATES, logical(1))]
    })

    output$error_box <- renderUI({
      i <- input$table_rows_selected
      if (length(i) == 0) return(tb_empty("hand-pointer", "Select a job", "Its full details and any error message appear here."))
      j <- st$jobs[[frame()$id[i]]]
      if (is.null(j)) return(NULL)
      tagList(
        tags$dl(class = "tb-kv",
          tags$dt("Job"), tags$dd(j$label), tags$dt("Kind"), tags$dd(j$kind), tags$dt("Status"), tags$dd(HTML(tb_status_chip(j$status))),
          tags$dt("Provider"), tags$dd(j$provider), tags$dt("Estimate"), tags$dd(sprintf("%s%s", fmt_usd(j$est, 3),
            if (isTRUE(j$credits > 0)) sprintf(" \u00B7 %s %s", fmt_n(j$credits), j$credit_unit) else "")),
          if (!is.null(j$result$path) && nzchar(j$result$path %||% "")) tagList(tags$dt("File"), tags$dd(tags$code(basename(j$result$path))))),
        if (nzchar(j$error)) tagList(tags$div(class = "tb-label", style = "margin-top:14px;", "Error"), tags$pre(class = "tb-pre", j$error)))
    })
  })
}
