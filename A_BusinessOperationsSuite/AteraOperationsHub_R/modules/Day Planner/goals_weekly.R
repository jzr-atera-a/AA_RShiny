# modules/Day Planner/goals_weekly.R
# ---- module ----------------------------------------------
# id:           goals_weekly
# name:         Weekly Plans
# icon:         calendar-week
# description:  Weekly plans, each serving one or more monthly plans; the day plans, workouts, travel, events and commitments linked to the week
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.69. Storage and rules: R/dpet/utils_goals.R (BigQuery tables goals_weekly and goal_links).

goals_weekly_ui <- function(id) {
  ns <- NS(id); d0 <- max(goals_today(), as.Date(sprintf("%d-01-01", goals_default_year())))
  tagList(
    tags$style(HTML(GOALS_CSS)),
    fluidRow(box(title = "Weekly plans", status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(column(3, dateInput(ns("week"), "Week of:", value = d0, weekstart = 1)), column(9, uiOutput(ns("week_info")))),
      DT::DTOutput(ns("plans")), htmlOutput(ns("load_status")))),
    fluidRow(
      box(title = "Add or change a weekly plan", status = "info", solidHeader = TRUE, width = 7,
        selectInput(ns("pick"), "Plan:", choices = c("+ New plan" = ""), width = "100%"),
        selectizeInput(ns("monthly"), "Monthly plans it serves: *", choices = NULL, multiple = TRUE, width = "100%", options = list(placeholder = "pick at least one")),
        selectizeInput(ns("subs"), "Personal development subcategories it serves (optional):", choices = NULL, multiple = TRUE, width = "100%",
                       options = list(placeholder = "your subcategories (Health Tracker > Personal Development)")),
        htmlOutput(ns("sub_hint")),
        textInput(ns("title"), "Focus for the week: *", width = "100%", placeholder = "e.g., Draft bid 1 and book the info day"),
        textAreaInput(ns("description"), "Plan (outcomes, key tasks):", rows = 4, width = "100%"),
        fluidRow(column(7, textInput(ns("success_measure"), "Done when:")), column(5, selectInput(ns("status"), "Status:", choices = GOAL_STATUS))),
        actionButton(ns("save"), "Save weekly plan to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"),
        htmlOutput(ns("save_status"))),
      box(title = "This week serves", status = "primary", solidHeader = TRUE, width = 5, htmlOutput(ns("serves")))),
    fluidRow(box(title = "Linked to this week: day plans, workouts, travel, events and commitments", status = "primary", solidHeader = TRUE, width = 12,
      p(style = "color:#4A5A63;", "Link them when you save them in Plan the Day, Workouts, Travel Planning, Events or Commitments (optional box 'Link ... to my goals')."),
      DT::DTOutput(ns("linked")))),
    # 1.4.74: the week as a calendar, Monday to Sunday, coloured by the annual objective served
    fluidRow(box(title = tagList(icon("calendar-week"), " Week calendar"), status = "primary", solidHeader = TRUE, width = 12, htmlOutput(ns("calendar")))),
    fluidRow(box(title = tagList(icon("chart-bar"), " This week in numbers"), status = "primary", solidHeader = TRUE, width = 12, htmlOutput(ns("period_stats"))))
  )
}

goals_weekly_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- api_manager; rev <- goals_changed(session)
    say <- function(cls, txt) output$save_status <- renderUI(tags$div(class = cls, txt))
    ws <- reactive(goals_monday(input$week %||% goals_today())); wl <- reactive(goals_week_label(ws()))
    cal_tree <- reactive({ x <- data(); if (is.null(x$annual)) return(NULL)   # the same pieces as a goals tree
      list(annual = x$annual, monthly = x$monthly, weekly = x$weekly, links = x$links) })
    output$calendar <- renderUI({ t <- cal_tree(); if (is.null(t)) return(NULL); tagList(tags$style(HTML(paste0(GOALS_CSS3, GOALS_CSS4, BX_CSS))), HTML(goals_week_cal_html(t, ws()))) })
    output$period_stats <- renderUI({ t <- cal_tree(); if (is.null(t)) return(NULL); HTML(goals_period_stats_html(t, ws(), ws() + 6, "week")) })
    data <- reactive({
      rev(); req(m$tab_open("goals_weekly"))
      if (!goals_connected(m)) return(structure(list(), err = "BigQuery is not connected yet (API Settings). Goals are stored there."))
      tryCatch({ ys <- unique(c(as.integer(substr(goals_week_months(ws()), 1, 4)), as.integer(substr(wl(), 1, 4))))
        M <- do.call(rbind, lapply(ys, function(y) goals_load(m, "monthly", y))); A <- do.call(rbind, lapply(ys, function(y) goals_load(m, "annual", y)))
        W <- goals_load(m, "weekly", as.integer(substr(wl(), 1, 4))); L <- do.call(rbind, lapply(ys, function(y) goals_load(m, "links", y)))
        D <- do.call(rbind, lapply(ys, function(y) goals_load(m, "dev", y))); PS <- goals_load(m, "plan_subs", as.integer(substr(wl(), 1, 4)))   # 1.4.70
        S <- goals_subs(m)
        list(monthly = M, annual = A, weekly = W, links = L, areas = goals_areas_map(D), subs = S,
             plan_subs = setNames(lapply(PS$sub_ids, function(x) intersect(goals_ids(x), S$sub_id)), paste(PS$plan_table, PS$plan_id, sep = "|"))) }, error = function(e) structure(list(), err = conditionMessage(e)))
    })
    output$week_info <- renderUI(tags$div(class = "gl-lock gl-open", style = "margin-top:22px;", icon("calendar-week"),
      sprintf(" %s: Monday %s to Sunday %s. Monthly plans of %s can be served.", wl(), format(ws(), "%d %b"), format(ws() + 6, "%d %b %Y"),
              paste(format(as.Date(paste0(goals_week_months(ws()), "-01")), "%B"), collapse = " and "))))
    output$load_status <- renderUI({ e <- attr(data(), "err"); if (!is.null(e)) tags$div(class = "status-error", icon("exclamation-triangle"), " ", e) })
    observe({ t <- data(); if (is.null(t$subs)) return()   # 1.4.70
      updateSelectizeInput(session, "subs", choices = goals_sub_choices(t$subs), selected = isolate(input$subs)) })
    output$sub_hint <- renderUI({ t <- data(); h <- goals_sub_hint(t, input$subs, unique(unlist(lapply(input$monthly, function(p) goals_ids(t$monthly$annual_goal_ids[t$monthly$plan_id == p])))))
      if (nzchar(h)) tags$div(style = "font-size:12px;color:#9A5B0B;margin:-6px 0 8px;", icon("info-circle"), " ", h) })
    observe({ t <- data(); if (is.null(t$monthly)) return()
      mm <- t$monthly[t$monthly$month %in% goals_week_months(ws()) & t$monthly$status != "Dropped", , drop = FALSE]
      updateSelectizeInput(session, "monthly", choices = goals_choices(mm, "plan_id", "month"), selected = isolate(input$monthly))
      w <- t$weekly[t$weekly$week_label == wl(), , drop = FALSE]; ch <- if (nrow(w)) setNames(w$plan_id, paste0(w$plan_id, " - ", w$title)) else character(0)
      updateSelectInput(session, "pick", choices = c("+ New plan" = "", ch), selected = if (isTRUE(isolate(input$pick) %in% ch)) isolate(input$pick) else "") })
    output$plans <- DT::renderDT({ t <- data(); if (is.null(t$weekly)) return(NULL); w <- t$weekly[t$weekly$week_label == wl(), , drop = FALSE]
      if (!nrow(w)) return(DT::datatable(data.frame(Note = sprintf("No plan for %s yet.", wl())), rownames = FALSE, options = list(dom = "t")))
      sv <- vapply(w$monthly_plan_ids, function(x) paste(paste0(goals_ids(x), " ", t$monthly$title[match(goals_ids(x), t$monthly$plan_id)]), collapse = "; "), "")
      nl <- vapply(w$plan_id, function(p) sum(vapply(t$links$weekly_plan_ids, function(x) p %in% goals_ids(x), TRUE)), 0L)
      DT::datatable(data.frame(ID = w$plan_id, Focus = w$title, `Done when` = w$success_measure, Status = w$status, `Serves monthly plans` = unname(sv), Linked = nl,
                               Version = w$version, check.names = FALSE), rownames = FALSE, options = list(dom = "t", pageLength = 50, scrollX = TRUE)) })
    observeEvent(input$pick, { t <- isolate(data()); p <- input$pick
      if (is.null(t$weekly) || !nzchar(p %||% "")) { for (f in c("title", "description", "success_measure")) updateTextInput(session, f, value = ""); updateSelectInput(session, "status", selected = "Not started"); updateSelectizeInput(session, "subs", selected = character(0)); return() }
      r <- t$weekly[t$weekly$plan_id == p, , drop = FALSE]; if (!nrow(r)) return()
      updateTextInput(session, "title", value = r$title); updateTextAreaInput(session, "description", value = r$description)
      updateTextInput(session, "success_measure", value = r$success_measure); updateSelectInput(session, "status", selected = r$status)
      updateSelectizeInput(session, "monthly", selected = goals_ids(r$monthly_plan_ids))
      updateSelectizeInput(session, "subs", selected = t$plan_subs[[paste0("weekly|", p)]] %||% character(0)) }, ignoreInit = TRUE)
    output$serves <- renderUI({ t <- data(); ids <- input$monthly
      if (is.null(t$monthly) || !length(ids)) return(tags$p(class = "gl-empty", "Pick the monthly plans this week serves. Their annual goals follow."))
      mm <- t$monthly[t$monthly$plan_id %in% ids, , drop = FALSE]
      tags$ul(class = "gl-tree", lapply(seq_len(nrow(mm)), function(i) { ag <- goals_ids(mm$annual_goal_ids[i])
        tags$li(tags$b(mm$plan_id[i]), " ", mm$title[i], tags$ul(lapply(ag, function(g) tags$li(tags$b(g), " ", t$annual$title[match(g, t$annual$goal_id)] %||% "")))) })) })
    output$linked <- DT::renderDT({ t <- data(); if (is.null(t$links)) return(NULL); w <- t$weekly$plan_id[t$weekly$week_label == wl()]
      L <- t$links[vapply(t$links$weekly_plan_ids, function(x) any(goals_ids(x) %in% w), TRUE) | (t$links$source_date >= format(ws()) & t$links$source_date <= format(ws() + 6)), , drop = FALSE]
      if (!nrow(L)) return(DT::datatable(data.frame(Note = "Nothing linked to this week yet."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(data.frame(Date = L$source_date, What = unname(GOAL_SOURCES[L$source_table]), Item = L$source_label, `Weekly plans` = L$weekly_plan_ids,
                               `Monthly plans` = L$monthly_plan_ids, `Annual goals` = L$annual_goal_ids, check.names = FALSE)[order(L$source_date), ],
                    rownames = FALSE, options = list(dom = "t", pageLength = 100, scrollX = TRUE)) })
    observeEvent(input$save, {
      if (!goals_connected(m)) return(say("status-error", "Connect BigQuery first (API Settings)."))
      r <- tryCatch(goals_save_weekly(m, list(week_start = ws(), title = input$title, description = input$description, success_measure = input$success_measure,
                    status = input$status, monthly_plan_ids = input$monthly, sub_ids = input$subs), plan_id = input$pick), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say("status-error", attr(r, "err")))
      say("status-success", sprintf("Saved %s to BigQuery (goals_weekly).", r)); rev(rev() + 1L); updateSelectInput(session, "pick", selected = r)
    })
  })
}
