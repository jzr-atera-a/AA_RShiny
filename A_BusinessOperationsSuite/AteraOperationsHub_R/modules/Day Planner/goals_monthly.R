# modules/Day Planner/goals_monthly.R
# ---- module ----------------------------------------------
# id:           goals_monthly
# name:         Monthly Plans
# icon:         calendar
# description:  Monthly plans and objectives, each serving one or more annual goals
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.69. Storage and rules: R/dpet/utils_goals.R (BigQuery table goals_monthly).

goals_monthly_ui <- function(id) {
  ns <- NS(id); y0 <- goals_default_year(); m0 <- if (format(goals_today(), "%Y") == as.character(y0)) as.integer(format(goals_today(), "%m")) else 1L
  tagList(
    tags$style(HTML(GOALS_CSS)),
    fluidRow(box(title = "Monthly plans", status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(column(3, selectInput(ns("year"), "Year:", choices = 2026:2030, selected = y0)),
               column(3, selectInput(ns("month"), "Month:", choices = setNames(sprintf("%02d", 1:12), month.name), selected = sprintf("%02d", m0)))),
      DT::DTOutput(ns("plans")), htmlOutput(ns("load_status")))),
    fluidRow(
      box(title = "Add or change a monthly plan", status = "info", solidHeader = TRUE, width = 7,
        selectInput(ns("pick"), "Plan:", choices = c("+ New plan" = ""), width = "100%"),
        selectizeInput(ns("annual"), "Annual goals it serves: *", choices = NULL, multiple = TRUE, width = "100%", options = list(placeholder = "pick at least one")),
        selectizeInput(ns("subs"), "Personal development subcategories it serves (optional):", choices = NULL, multiple = TRUE, width = "100%",
                       options = list(placeholder = "your subcategories (Health Tracker > Personal Development)")),
        htmlOutput(ns("sub_hint")),
        textInput(ns("title"), "Objective for the month: *", width = "100%", placeholder = "e.g., Submit 2 Horizon bids"),
        textAreaInput(ns("description"), "Plan (key results, milestones):", rows = 4, width = "100%"),
        fluidRow(column(7, textInput(ns("success_measure"), "How success is measured:")), column(5, selectInput(ns("status"), "Status:", choices = GOAL_STATUS))),
        actionButton(ns("save"), "Save monthly plan to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"),
        htmlOutput(ns("save_status"))),
      box(title = "This month serves", status = "primary", solidHeader = TRUE, width = 5, htmlOutput(ns("serves")),
        h4("Weekly plans under this month"), htmlOutput(ns("weeks")))),
    # 1.4.74: the month as a calendar (Monday to Sunday), coloured by the annual objective each plan or activity serves
    fluidRow(box(title = tagList(icon("calendar-alt"), " Month calendar"), status = "primary", solidHeader = TRUE, width = 12,
      p(style = "color:#4A5A63;", "The monthly plans of the month on top, each week's plans as a bar over its week, and the day plans, workouts, trips, events and commitments linked to your goals on their day. Colours: the annual objective served."),
      htmlOutput(ns("calendar")))),
    fluidRow(box(title = tagList(icon("chart-bar"), " This month in numbers"), status = "primary", solidHeader = TRUE, width = 12, htmlOutput(ns("period_stats"))))
  )
}

goals_monthly_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- api_manager; rev <- goals_changed(session)
    say <- function(cls, txt) output$save_status <- renderUI(tags$div(class = cls, txt))
    data <- reactive({
      rev(); req(m$tab_open("goals_monthly")); y <- as.integer(input$year)
      if (!goals_connected(m)) return(structure(list(), err = "BigQuery is not connected yet (API Settings). Goals are stored there."))
      tryCatch(goals_tree(m, y), error = function(e) structure(list(), err = conditionMessage(e)))
    })
    month_key <- reactive(sprintf("%s-%s", input$year, input$month))
    output$calendar <- renderUI({ t <- data(); if (is.null(t$annual)) return(NULL); tagList(tags$style(HTML(paste0(GOALS_CSS3, GOALS_CSS4, BX_CSS))), HTML(goals_month_cal_html(t, input$year, input$month))) })
    output$period_stats <- renderUI({ t <- data(); if (is.null(t$annual)) return(NULL); f <- as.Date(paste0(month_key(), "-01")); l <- seq(f, by = "month", length.out = 2)[2] - 1
      HTML(goals_period_stats_html(t, f, l, "month")) })
    output$load_status <- renderUI({ e <- attr(data(), "err"); if (!is.null(e)) tags$div(class = "status-error", icon("exclamation-triangle"), " ", e) })
    observe({ t <- data(); if (is.null(t$subs)) return()   # 1.4.70
      updateSelectizeInput(session, "subs", choices = goals_sub_choices(t$subs), selected = isolate(input$subs)) })
    output$sub_hint <- renderUI({ t <- data(); h <- goals_sub_hint(t, input$subs, input$annual)
      if (nzchar(h)) tags$div(style = "font-size:12px;color:#9A5B0B;margin:-6px 0 8px;", icon("info-circle"), " ", h) })
    observe({ t <- data(); if (is.null(t$annual)) return()
      a <- t$annual[t$annual$status != "Dropped", , drop = FALSE]
      updateSelectizeInput(session, "annual", choices = goals_choices(a, "goal_id", "goal_type"), selected = isolate(input$annual))
      mm <- t$monthly[t$monthly$month == month_key(), , drop = FALSE]
      ch <- if (nrow(mm)) setNames(mm$plan_id, paste0(mm$plan_id, " - ", mm$title)) else character(0)
      updateSelectInput(session, "pick", choices = c("+ New plan" = "", ch), selected = if (isTRUE(isolate(input$pick) %in% ch)) isolate(input$pick) else "") })
    output$plans <- DT::renderDT({ t <- data(); if (is.null(t$monthly)) return(NULL); mm <- t$monthly[t$monthly$month == month_key(), , drop = FALSE]
      if (!nrow(mm)) return(DT::datatable(data.frame(Note = sprintf("No plans for %s yet.", format(as.Date(paste0(month_key(), "-01")), "%B %Y"))), rownames = FALSE, options = list(dom = "t")))
      ag <- vapply(mm$annual_goal_ids, function(x) paste(paste0(goals_ids(x), " ", t$annual$title[match(goals_ids(x), t$annual$goal_id)]), collapse = "; "), "")
      nw <- vapply(mm$plan_id, function(p) sum(vapply(t$weekly$monthly_plan_ids, function(x) p %in% goals_ids(x), TRUE)), 0L)
      DT::datatable(data.frame(ID = mm$plan_id, Objective = mm$title, Measure = mm$success_measure, Status = mm$status, `Serves annual goals` = unname(ag),
                               `Weekly plans` = nw, Linked = unname(t$n_links$monthly[mm$plan_id]), Version = mm$version, check.names = FALSE),
                    rownames = FALSE, options = list(dom = "t", pageLength = 50, scrollX = TRUE)) })
    observeEvent(input$pick, { t <- isolate(data()); p <- input$pick
      if (is.null(t$monthly) || !nzchar(p %||% "")) { for (f in c("title", "description", "success_measure")) updateTextInput(session, f, value = ""); updateSelectInput(session, "status", selected = "Not started"); updateSelectizeInput(session, "subs", selected = character(0)); return() }
      r <- t$monthly[t$monthly$plan_id == p, , drop = FALSE]; if (!nrow(r)) return()
      updateTextInput(session, "title", value = r$title); updateTextAreaInput(session, "description", value = r$description)
      updateTextInput(session, "success_measure", value = r$success_measure); updateSelectInput(session, "status", selected = r$status)
      updateSelectizeInput(session, "annual", selected = goals_ids(r$annual_goal_ids))
      updateSelectizeInput(session, "subs", selected = t$plan_subs[[paste0("monthly|", p)]] %||% character(0)) }, ignoreInit = TRUE)
    output$serves <- renderUI({ t <- data(); ids <- input$annual; if (is.null(t$annual) || !length(ids)) return(tags$p(class = "gl-empty", "Pick the annual goals this month's plan serves."))
      a <- t$annual[t$annual$goal_id %in% ids, , drop = FALSE]
      tags$ul(class = "gl-tree", lapply(seq_len(nrow(a)), function(i) tags$li(class = paste0("gl-", a$goal_type[i]), tags$b(a$goal_id[i]), " ", a$title[i],
        if (nzchar(a$target[i])) tags$span(class = "gl-lk", paste0(" target: ", a$target[i]))))) })
    output$weeks <- renderUI({ t <- data(); p <- input$pick %||% ""; if (is.null(t$weekly) || !nzchar(p)) return(tags$p(class = "gl-empty", "Pick a saved plan to see its weeks."))
      w <- t$weekly[vapply(t$weekly$monthly_plan_ids, function(x) p %in% goals_ids(x), TRUE), , drop = FALSE]
      if (!nrow(w)) return(tags$p(class = "gl-empty", "No weekly plan serves it yet (Weekly Plans tab)."))
      tags$ul(lapply(order(w$week_start), function(i) tags$li(tags$b(w$week_label[i]), " ", w$title[i], " - ", w$status[i]))) })
    observeEvent(input$save, {
      if (!goals_connected(m)) return(say("status-error", "Connect BigQuery first (API Settings)."))
      r <- tryCatch(goals_save_monthly(m, input$year, list(month = month_key(), title = input$title, description = input$description, success_measure = input$success_measure,
                    status = input$status, annual_goal_ids = input$annual, sub_ids = input$subs), plan_id = input$pick), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say("status-error", attr(r, "err")))
      say("status-success", sprintf("Saved %s to BigQuery (goals_monthly).", r)); rev(rev() + 1L); updateSelectInput(session, "pick", selected = r)
    })
  })
}
