# ---- module ----------------------------------------------
# id:           decisions
# name:         Decisions
# icon:         scale-balanced
# description:  Written decisions with a Driver and Approver: options, views in your own time, then a recorded outcome
# packages:     shiny
# -----------------------------------------------------------

decisions_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Decide in writing and in your own time. Add your view to each open decision: support, concern or object. ",
         "Views are hidden until you add yours. If nobody objects by the deadline, the recommendation stands; any objection asks for a short meeting."),
    layout_columns(col_widths = c(5, 7),
      tagList(card("Open decisions", uiOutput(ns("list"))), uiOutput(ns("new_box"))),
      uiOutput(ns("detail"))))
}

decisions_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    sel <- reactiveVal(NULL)
    decs <- reactive({ d <- latest_by(ctx$read("decisions"), "decision_id")
      vis <- d$programme_id %in% ctx$data$programmes()$programme_id
      d[vis | (!nzchar(d$programme_id) & !ctx$is_partner()), , drop = FALSE] })
    inputs <- reactive(ctx$read("decision_inputs"))
    output$list <- renderUI({
      d <- decs(); d <- d[!d$status %in% c("decided", "withdrawn"), , drop = FALSE]
      if (!nrow(d)) return(p(class = "muted", "No open decisions."))
      d <- d[order(d$deadline), , drop = FALSE]; i <- inputs()
      tagList(lapply(seq_len(nrow(d)), function(k) { x <- d[k, ]; st <- decision_status(x, i, ctx$settings())
        mine <- any(i$decision_id == x$decision_id & tolower(i$email) == tolower(ctx$user()))
        div(class = "gate-item", actionLink(ns(paste0("o_", k)), tags$b(x$title),
              onclick = sprintf("Shiny.setInputValue('%s','%s',{priority:'event'})", ns("open"), x$decision_id)),
            div(class = "small muted", "Driver ", x$driver, ", by ", x$deadline, " - ", st, if (!mine) span(class = "pill pill-example", "needs your view"))) }))
    })
    observeEvent(input$open, sel(input$open))
    output$new_box <- renderUI({ req(!ctx$is_partner())
      card("New decision",
        textInput(ns("title"), "What needs deciding", width = "100%"), selectInput(ns("opp"), "About (optional)", ""),
        textAreaInput(ns("context"), "Context", rows = 3, width = "100%"),
        textAreaInput(ns("options"), "Options, one per line (first = recommended)", rows = 3, width = "100%"),
        layout_columns(col_widths = c(6, 6), textInput(ns("approver"), "Approver (email)"), numericInput(ns("days"), "Days to weigh in", num0(isolate(ctx$settings())$decision_days), min = 1)),
        actionButton(ns("create"), "Open decision", class = "btn-brand")) })
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observeEvent(input$create, {
      team_only(ctx); opts <- trimws(strsplit(input$options %||% "", "\n")[[1]]); opts <- opts[nzchar(opts)]
      if (blank(input$title) || length(opts) < 2) return(showNotification("Add a title and at least two options.", type = "warning"))
      id <- new_decision(input$opp %||% "", input$title, input$context, setNames(opts, opts), 1, ctx$user(), tolower(trimws(input$approver)), num0(input$days))
      sel(id); ctx$bump(); showNotification("Decision opened.", type = "message")
    })
    output$detail <- renderUI({
      id <- sel(); req(id); d <- decs(); x <- d[d$decision_id == id, ]; req(nrow(x))
      o <- ctx$read("decision_options"); o <- o[o$decision_id == id, , drop = FALSE]
      i <- latest_by(inputs()[inputs()$decision_id == id, , drop = FALSE], "email")
      mine <- i[tolower(i$email) == tolower(ctx$user()), , drop = FALSE]
      blind <- is_true(ctx$settings()$blind_input) && !nrow(mine)
      can_record <- tolower(ctx$user()) %in% tolower(c(x$driver, x$approver)) || ctx$is_admin()
      card(x$title,
        p(class = "small muted", "Driver ", x$driver, if (nzchar(x$approver)) paste0(", approver ", x$approver), ", weigh in by ", x$deadline,
          " - status: ", decision_status(x, inputs(), ctx$settings())),
        if (nzchar(x$programme_id)) p(class = "small", "About: ", opp_name(x$programme_id, ctx$data$all_programmes())),
        p(x$context),
        tags$ol(lapply(seq_len(nrow(o)), function(k) tags$li(tags$b(o$label[k]), if (o$option_id[k] == x$recommended_option) span(class = "pill pill-ok", "recommended"),
                                                          if (!identical(o$detail[k], o$label[k])) span(class = "small muted", " ", o$detail[k])))),
        if (x$status == "decided") note("ok", "Decided: ", tags$b(o$label[o$option_id == x$outcome_option]), ". ", x$outcome_rationale)
        else tagList(
          hr(), h5("Your view"),
          layout_columns(col_widths = c(5, 7),
            radioButtons(ns("stance"), NULL, c("Support" = "support", "Concern" = "concern", "Object" = "object"), selected = if (nrow(mine)) mine$stance else "support", inline = TRUE),
            selectInput(ns("opt"), NULL, setNames(o$option_id, o$label), selected = if (nrow(mine)) mine$option_id else x$recommended_option)),
          textInput(ns("comment"), NULL, if (nrow(mine)) mine$comment else "", width = "100%", placeholder = "Why (one line)"),
          actionButton(ns("weigh"), if (nrow(mine)) "Update my view" else "Add my view", class = "btn-brand"),
          hr(), h5("Views"),
          if (blind) p(class = "muted", sprintf("%d view(s). Add yours to see them.", nrow(i)))
          else tags$ul(lapply(seq_len(nrow(i)), function(k) tags$li(tags$b(i$email[k]), ": ", i$stance[k], " - ", o$label[match(i$option_id[k], o$option_id)], ". ", i$comment[k]))),
          if (can_record) tagList(hr(), h5("Record the outcome"),
            layout_columns(col_widths = c(4, 8), selectInput(ns("final"), NULL, setNames(o$option_id, o$label), selected = x$recommended_option),
                           textInput(ns("why"), NULL, placeholder = "Rationale", width = "100%")),
            textInput(ns("revisit"), "Revisit if...", width = "100%"),
            actionButton(ns("record"), "Record decision", class = "btn-brand"))))
    })
    observeEvent(input$weigh, { id <- sel(); req(id)
      if (ctx$is_partner()) { d <- decs(); req(id %in% d$decision_id) }   # partners only on their shared opportunities
      store_append("decision_inputs", data.frame(decision_id = id, email = ctx$user(), option_id = input$opt, stance = input$stance,
        comment = input$comment %||% "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("View saved.", type = "message") })
    observeEvent(input$record, { id <- sel(); req(id); d <- decs(); x <- d[d$decision_id == id, ]
      req(tolower(ctx$user()) %in% tolower(c(x$driver, x$approver)) || ctx$is_admin())
      label <- record_decision(x, input$final, input$why %||% "", input$revisit %||% "", ctx$user())
      ctx$bump(); showNotification(paste("Recorded:", label, if (grepl("^Bid for", x$title) && label == "Go") "- moved to 5 Plan and a project was opened." else ""), type = "message", duration = 8) })
  })
}
