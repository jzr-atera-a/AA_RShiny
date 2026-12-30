# modules/Day Planner/goals_annual.R
# ---- module ----------------------------------------------
# id:           goals_annual
# name:         Annual Goals
# icon:         bullseye
# description:  Official annual goals (set by 31 January, then changed by annexes) and unofficial goals added during the year
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.69. Storage and rules: R/dpet/utils_goals.R (BigQuery tables goals_annual and goal_annexes).

goals_annual_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$style(HTML(paste0(GOALS_CSS, GOALS_CSS2, GOALS_CSS3, BX_CSS))),
    fluidRow(box(title = "Annual goals", status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(column(3, selectInput(ns("year"), "Year:", choices = 2026:2030, selected = goals_default_year())),
               column(9, uiOutput(ns("lock")))),
      htmlOutput(ns("load_status")))),
    # 1.4.71: are the 12 objectives linked, and do they cover the 20 areas?
    fluidRow(box(title = tagList(icon("seedling"), " Objectives and personal development"), status = "primary", solidHeader = TRUE, width = 12,
      p(style = "color:#4A5A63;margin-bottom:4px;", "Each official objective serves one or more of the 20 personal development areas (Health Tracker > Personal Development); an area can be served by several objectives. The aim: all 20 areas covered by the 12 objectives."),
      htmlOutput(ns("coverage")))),
    fluidRow(box(title = "Goals of the year", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE,
      h4(icon("flag"), " Official goals"), DT::DTOutput(ns("official")),
      h4(icon("lightbulb"), " Unofficial goals (added during the year)"), DT::DTOutput(ns("unofficial")))),
    fluidRow(
      box(title = "Add or change a goal", status = "info", solidHeader = TRUE, width = 6,
        selectInput(ns("pick"), "Goal:", choices = c("+ New goal" = "")),
        uiOutput(ns("pick_note")),
        radioButtons(ns("goal_type"), "Type:", inline = TRUE, choices = c("Official" = "official", "Unofficial" = "unofficial")),
        textInput(ns("title"), "Goal: *", width = "100%", placeholder = "e.g., Win 3 funded projects"),
        goals_area_picker(ns, "areas", "Personal development areas it serves:", "Official objectives: at least one. Tick every area the objective moves forward."),
        textAreaInput(ns("description"), "What it means and why it matters:", rows = 3, width = "100%"),
        fluidRow(column(6, selectInput(ns("area"), "Area:", choices = GOAL_AREAS)),
                 column(6, selectInput(ns("priority"), "Priority:", choices = c("High", "Medium", "Low"), selected = "Medium"))),
        fluidRow(column(6, textInput(ns("success_measure"), "How success is measured:", placeholder = "e.g., signed grant agreements")),
                 column(6, textInput(ns("target"), "Target:", placeholder = "e.g., 3 by 31 Dec"))),
        fluidRow(column(6, selectInput(ns("status"), "Status:", choices = GOAL_STATUS)),
                 column(6, textInput(ns("change_note"), "What changed (when editing):"))),
        actionButton(ns("save"), "Save goal to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"),
        htmlOutput(ns("save_status"))),
      box(title = "Annexes", status = "warning", solidHeader = TRUE, width = 6,
        p("After 31 January an official goal's words are fixed. Changes, and a new status, are added here as numbered annexes. Any goal can have annexes."),
        selectInput(ns("ax_goal"), "Goal:", choices = NULL, width = "100%"),
        textAreaInput(ns("ax_text"), "The change: *", rows = 3, width = "100%", placeholder = "e.g., EU co-funded projects count towards the target"),
        fluidRow(column(7, textInput(ns("ax_reason"), "Why:")),
                 column(5, selectInput(ns("ax_status"), "New status (optional):", choices = c("(keep)" = "", GOAL_STATUS)))),
        goals_area_picker(ns, "axa", "New personal development areas (optional):", "Leave all unticked to keep the current areas."),
        actionButton(ns("ax_add"), "Add annex", icon = icon("paperclip"), class = "btn-warning", style = "width:100%;"),
        htmlOutput(ns("ax_status_out")), br(), DT::DTOutput(ns("annexes")))),
    fluidRow(box(title = "How the year connects: annual goals > monthly plans > weekly plans", status = "primary", solidHeader = TRUE, width = 12,
      p(style = "color:#4A5A63;", "Every monthly plan serves at least one annual goal and every weekly plan at least one monthly plan. 'linked' counts the day plans, workouts, travel, events and commitments linked to them."),
      htmlOutput(ns("tree")))),
    # 1.4.74: balance between the objectives and the 20 areas
    fluidRow(box(title = tagList(icon("th"), " Objectives \u00d7 personal development areas"), status = "primary", solidHeader = TRUE, width = 12,
      p(style = "color:#4A5A63;", "Each row is an official objective, each column an area, grouped by category. The bottom row counts the objectives serving each area: red = not covered yet, orange = over-used. Aim for every area covered and no area carrying most of the year."),
      htmlOutput(ns("matrix")))),
    fluidRow(box(title = tagList(icon("chart-bar"), " Goals and areas: statistics"), status = "primary", solidHeader = TRUE, width = 12,
      htmlOutput(ns("stats"))))
  )
}

goals_annual_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- api_manager; rev <- goals_changed(session)
    say <- function(out, cls, txt) output[[out]] <- renderUI(tags$div(class = cls, txt))
    tree <- reactive({
      rev(); req(m$tab_open("goals_annual")); y <- as.integer(input$year)
      if (!goals_connected(m)) return(structure(list(), err = "BigQuery is not connected yet (API Settings). Goals are stored there."))
      tryCatch(goals_tree(m, y), error = function(e) structure(list(), err = conditionMessage(e)))
    })
    output$load_status <- renderUI({ t <- tree(); e <- attr(t, "err"); if (!is.null(e)) tags$div(class = "status-error", icon("exclamation-triangle"), " ", e) })
    output$matrix <- renderUI({ t <- tree(); if (is.null(t$annual)) return(tags$p(class = "gl-empty", "Connect BigQuery to see the matrix.")); HTML(goals_matrix_html(t)) })
    output$stats <- renderUI({ t <- tree(); if (is.null(t$annual)) return(NULL); HTML(goals_stats_html(t)) })
    output$coverage <- renderUI({ t <- tree(); if (is.null(t$annual)) return(tags$p(class = "gl-empty", "Connect BigQuery to see the coverage of your objectives.")); HTML(goals_status_html(t)) })
    output$lock <- renderUI({
      y <- as.integer(input$year); ld <- goals_lock_date(y); left <- as.integer(ld - goals_today())
      if (left >= 0) tags$div(class = "gl-lock gl-open", icon("unlock"), sprintf(" Official %d goals can be added and changed until %s (%d day%s left). After that, changes are annexes.", y, format(ld, "%d %B %Y"), left, if (left == 1) "" else "s"))
      else tags$div(class = "gl-lock gl-closed", icon("lock"), sprintf(" Official %d goals were fixed on %s. Change them with annexes; new goals are unofficial.", y, format(ld, "%d %B %Y")))
    })
    tbl <- function(type) DT::renderDT({
      t <- tree(); if (is.null(t$annual)) return(NULL); a <- t$annual[t$annual$goal_type == type, , drop = FALSE]
      if (!nrow(a)) return(DT::datatable(data.frame(Note = if (type == "official") "No official goals yet." else "No unofficial goals yet."), rownames = FALSE, options = list(dom = "t")))
      nm <- vapply(a$goal_id, function(g) sum(vapply(t$monthly$annual_goal_ids, function(x) g %in% goals_ids(x), TRUE)), 0L)
      df <- data.frame(ID = a$goal_id, Goal = a$title, Area = a$area, Measure = a$success_measure, Target = a$target, Priority = a$priority, Status = a$status,
                       Areas = vapply(a$goal_id, function(g) paste(unname(goals_dev_areas()[t$areas[[g]] %||% character(0)]), collapse = ", "), ""),
                       Annexes = vapply(a$goal_id, function(g) sum(t$annexes$goal_id == g), 0L), `Monthly plans` = nm, Linked = unname(t$n_links$annual[a$goal_id]),
                       Version = a$version, check.names = FALSE)
      DT::datatable(df[order(df$ID), ], rownames = FALSE, options = list(dom = "t", pageLength = 50, scrollX = TRUE))
    })
    output$official <- tbl("official"); output$unofficial <- tbl("unofficial")
    observe({
      t <- tree(); a <- t$annual; if (is.null(a)) return()
      ch <- if (nrow(a)) setNames(a$goal_id, paste0(a$goal_id, " - ", a$title, " (", a$goal_type, ")")) else character(0)
      updateSelectInput(session, "pick", choices = c("+ New goal" = "", ch), selected = if (isTRUE(isolate(input$pick) %in% ch)) isolate(input$pick) else "")
      updateSelectInput(session, "ax_goal", choices = ch, selected = if (isTRUE(isolate(input$ax_goal) %in% ch)) isolate(input$ax_goal) else NULL)
    })
    observeEvent(input$pick, {   # fill the form from the chosen goal
      t <- isolate(tree()); a <- t$annual; g <- input$pick
      if (is.null(a) || !nzchar(g %||% "")) { for (f in c("title", "description", "success_measure", "target", "change_note")) updateTextInput(session, f, value = "")
        updateSelectInput(session, "status", selected = "Not started"); goals_picker_set(session, "areas", character(0)); return() }
      r <- a[a$goal_id == g, , drop = FALSE]; if (!nrow(r)) return()
      updateRadioButtons(session, "goal_type", selected = r$goal_type); updateTextInput(session, "title", value = r$title)
      updateTextAreaInput(session, "description", value = r$description); updateSelectInput(session, "area", selected = r$area)
      updateSelectInput(session, "priority", selected = r$priority); updateTextInput(session, "success_measure", value = r$success_measure)
      updateTextInput(session, "target", value = r$target); updateSelectInput(session, "status", selected = r$status); updateTextInput(session, "change_note", value = "")
      goals_picker_set(session, "areas", t$areas[[g]] %||% character(0))   # 1.4.70
    }, ignoreInit = TRUE)
    locked_now <- reactive({ t <- tree(); g <- input$pick %||% ""; if (is.null(t$annual) || !nzchar(g)) return(FALSE)
      r <- t$annual[t$annual$goal_id == g, , drop = FALSE]; nrow(r) > 0 && goals_locked(r$goal_type, as.integer(input$year)) })
    output$pick_note <- renderUI(if (isTRUE(locked_now())) tags$div(class = "gl-lock gl-closed", icon("lock"), " This official goal is fixed: add the change as an annex (right)."))
    observe({ lk <- isTRUE(locked_now())
      for (f in c("goal_type", "title", goals_picker_ids("areas"), "description", "area", "priority", "success_measure", "target", "status", "change_note", "save")) shinyjs::toggleState(f, condition = !lk) })
    observeEvent(input$save, {
      if (!goals_connected(m)) return(say("save_status", "status-error", "Connect BigQuery first (API Settings)."))
      r <- tryCatch(goals_save_annual(m, input$year, list(goal_type = input$goal_type, title = input$title, description = input$description, area = input$area,
                    priority = input$priority, success_measure = input$success_measure, target = input$target, status = input$status, change_note = input$change_note, areas = goals_picked(input, "areas")),
                    goal_id = input$pick), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say("save_status", "status-error", attr(r, "err")))
      say("save_status", "status-success", sprintf("Saved %s to BigQuery (goals_annual).", r)); rev(rev() + 1L)
      updateSelectInput(session, "pick", selected = r)
    })
    observeEvent(input$ax_add, {
      if (!goals_connected(m)) return(say("ax_status_out", "status-error", "Connect BigQuery first (API Settings)."))
      r <- tryCatch(goals_add_annex(m, input$year, input$ax_goal, input$ax_text, input$ax_reason, input$ax_status, new_areas = goals_picked(input, "axa")), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say("ax_status_out", "status-error", attr(r, "err")))
      say("ax_status_out", "status-success", sprintf("Annex %s added.", r)); updateTextAreaInput(session, "ax_text", value = ""); updateTextInput(session, "ax_reason", value = "")
      updateSelectInput(session, "ax_status", selected = ""); goals_picker_set(session, "axa", character(0)); rev(rev() + 1L)
    })
    output$annexes <- DT::renderDT({ t <- tree(); x <- t$annexes; if (is.null(x) || !nrow(x)) return(NULL)
      if (nzchar(input$ax_goal %||% "")) x <- x[x$goal_id == input$ax_goal, , drop = FALSE]; if (!nrow(x)) return(NULL)
      DT::datatable(data.frame(Annex = x$annex_id, Date = x$annex_date, Change = x$change_text, Why = x$reason, `New status` = x$new_status, check.names = FALSE)[order(x$annex_id), ],
                    rownames = FALSE, options = list(dom = "t", pageLength = 50)) })
    output$tree <- renderUI({ t <- tree(); if (is.null(t$annual)) return(NULL); HTML(goals_tree_html(t)) })
  })
}
