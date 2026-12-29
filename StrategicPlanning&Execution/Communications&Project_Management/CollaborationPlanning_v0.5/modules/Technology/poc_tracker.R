# ---- module ----------------------------------------------
# id:           poc_tracker
# name:         Proofs of concept
# icon:         list-check
# description:  Proofs of concept with scope, success criteria, a fixed end date and a decision
# packages:     shiny, DT
# -----------------------------------------------------------

poc_tracker_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Every proof of concept has a fixed end date and ends with a decision: adopt, extend or stop. ",
         "One that ends without a decision is flagged on Home and in the weekly digest."),
    card("New proof of concept",
      layout_columns(col_widths = c(6, 6),
        selectInput(ns("opp"), "Technology or opportunity", ""),
        textInput(ns("title"), "Title", width = "100%")),
      layout_columns(col_widths = c(6, 6),
        textAreaInput(ns("in"), "In scope", rows = 2, width = "100%"),
        textAreaInput(ns("out"), "Out of scope", rows = 2, width = "100%")),
      textAreaInput(ns("criteria"), "Success criteria (measurable)", rows = 2, width = "100%"),
      layout_columns(col_widths = c(2, 2, 3, 3, 2),
        dateInput(ns("start"), "Start", Sys.Date()), dateInput(ns("end"), "End", Sys.Date() + 42),
        textInput(ns("owner"), "Owner (email)"), textInput(ns("partner"), "Partner"),
        numericInput(ns("cost"), "Cost GBP", 0, min = 0)),
      actionButton(ns("add"), "Save", class = "btn-brand")),
    card("Proofs of concept", DTOutput(ns("list")), uiOutput(ns("close_box"))))
}

poc_tracker_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe(updateTextInput(session, "owner", value = ctx$user()))
    pocs <- reactive({ p <- ctx$read("pocs"); p <- p[p$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]; p[order(p$end_date), , drop = FALSE] })
    output$list <- renderDT({
      p <- pocs()
      flag <- ifelse(p$status == "ended" & !nzchar(p$decision), "NO DECISION",
                     ifelse(p$status != "ended" & p$end_date < today_chr(), "PAST END DATE", ""))
      datatable(data.frame(POC = p$title, For = opp_name(p$programme_id, ctx$data$all_programmes()), Ends = p$end_date,
                           Owner = p$owner, Partner = p$partner, Status = p$status, Result = p$result, Decision = p$decision,
                           Flag = flag), rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
    picked <- reactive({ i <- input$list_rows_selected; if (length(i)) pocs()[i, , drop = FALSE] else NULL })
    output$close_box <- renderUI({
      r <- picked(); req(r, !ctx$is_partner())
      tagList(hr(), p(tags$b(r$title), ": ", tags$i(r$success_criteria)),
        layout_columns(col_widths = c(3, 5, 4),
          selectInput(ns("st"), "Status", c("planned", "running", "ended"), selected = r$status),
          textInput(ns("res"), "Result", r$result, width = "100%"),
          selectInput(ns("dec"), "Decision", c("Not yet" = "", "Adopt" = "adopt", "Extend" = "extend", "Stop" = "stop"), selected = r$decision)),
        actionButton(ns("upd"), "Update", class = "btn-brand"))
    })
    observeEvent(input$upd, {
      team_only(ctx); r <- picked(); req(r)
      update_row("pocs", "poc_id", r$poc_id, list(status = input$st, result = input$res, decision = input$dec), ctx$user(), "poc update")
      if (identical(input$st, "ended")) notify_event("poc", sprintf("POC '%s' ended: %s (decision: %s)", r$title, input$res, if (nzchar(input$dec)) input$dec else "none yet"))
      ctx$bump(); showNotification("Updated.", type = "message")
    })
    observeEvent(input$add, {
      team_only(ctx)
      if (blank(input$opp) || blank(input$title) || blank(input$criteria)) return(showNotification("Choose what it is for, a title and success criteria.", type = "warning"))
      store_append("pocs", data.frame(poc_id = new_id("poc"), programme_id = input$opp, title = input$title, scope_in = input[["in"]],
        scope_out = input$out, success_criteria = input$criteria, start_date = format(input$start), end_date = format(input$end),
        owner = tolower(trimws(input$owner)), partner = input$partner, cost_gbp = as.character(input$cost %||% 0), status = "planned",
        result = "", decision = "", created_by = ctx$user(), created_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Proof of concept saved.", type = "message")
    })
  })
}
