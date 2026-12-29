# modules/Business Execution/biz_targets.R
# ---- module ----------------------------------------------
# id:           biz_targets
# name:         Targets
# icon:         bullseye
# description:  The business targets, entered by hand: what, how much, per month / quarter / year, and where the actual comes from
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.72. Engine: R/hub_bizexec.R (tables biz_targets, biz_actuals). A target can link to one of the 12 objectives.

biz_targets_ui <- function(id) {
  ns <- NS(id)
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(
      box(title = tagList(icon("bullseye"), " Add or change a target"), status = "primary", solidHeader = TRUE, width = 5,
        selectInput(ns("pick"), "Target:", choices = c("+ New target" = ""), width = "100%"),
        textInput(ns("name"), "Target: *", width = "100%", placeholder = "e.g., Website enquiries"),
        fluidRow(column(6, selectInput(ns("area"), "Area:", choices = BX_AREAS)), column(6, selectInput(ns("year"), "Year:", choices = 2026:2030, selected = format(bx_today(), "%Y")))),
        selectInput(ns("source"), "Actual value comes from: *", choices = BX_SOURCES, width = "100%"),
        fluidRow(column(4, selectInput(ns("period"), "Per:", choices = BX_PERIODS)), column(4, numericInput(ns("target_value"), "Target: *", value = NA, min = 0)),
                 column(4, textInput(ns("unit"), "Unit:", placeholder = "e.g., GBP"))),
        radioButtons(ns("direction"), "Better is:", inline = TRUE, choices = c("More" = "up", "Less" = "down")),
        selectInput(ns("goal_id"), "Serves the objective (optional):", choices = c("(none)" = ""), width = "100%"),
        textInput(ns("note"), "Note:", width = "100%"),
        fluidRow(column(8, actionButton(ns("save"), "Save target to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;")),
                 column(4, actionButton(ns("retire"), "Retire", icon = icon("archive"), style = "width:100%;"))),
        htmlOutput(ns("save_status"))),
      box(title = tagList(icon("pen"), " Enter an actual value"), status = "info", solidHeader = TRUE, width = 7,
        p(class = "bx-note", "Only for targets whose value is entered by hand (revenue, clients, ...). The others are counted by the app."),
        fluidRow(column(6, selectInput(ns("a_target"), "Target:", choices = NULL, width = "100%")), column(3, selectInput(ns("a_period"), "Period:", choices = NULL)),
                 column(3, numericInput(ns("a_value"), "Actual:", value = NA))),
        fluidRow(column(8, textInput(ns("a_note"), "Note:", width = "100%")), column(4, br(), actionButton(ns("a_save"), "Save actual", icon = icon("save"), class = "btn-success", style = "width:100%;"))),
        htmlOutput(ns("a_status")), hr(), htmlOutput(ns("load_status")), DT::DTOutput(ns("table"))))
  )
}

biz_targets_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session)
    open_id <- reactiveVal("")   # the item being edited (set when picked and when saved; the dropdown may lag behind)
    say <- function(out, ok, txt) output[[out]] <- renderUI(tags$div(class = if (ok) "status-success" else "status-error", icon(if (ok) "check-circle" else "exclamation-triangle"), " ", txt))
    tg <- reactive({ rev(); req(bx_opened(session, "biz_targets")); if (!bx_connected(m)) return(structure(data.frame(), err = "BigQuery is not connected yet (API Settings).")); tryCatch(bx_load(m, "targets", all = TRUE), error = function(e) structure(data.frame(), err = conditionMessage(e))) })
    output$load_status <- renderUI({ e <- attr(tg(), "err"); if (!is.null(e)) tags$div(class = "status-error", e) })
    observe({ t <- tg(); if (!NROW(t)) return(); a <- t[t$active %in% TRUE, ]
      updateSelectInput(session, "pick", choices = c("+ New target" = "", setNames(t$target_id, sprintf("%s - %s%s", t$target_id, t$name, ifelse(t$active, "", " (retired)")))), selected = isolate(open_id()))
      man <- a[a$source == "manual", ]; updateSelectInput(session, "a_target", choices = setNames(man$target_id, sprintf("%s - %s", man$target_id, man$name))) })
    observe({ rev(); req(bx_opened(session, "biz_targets")); dm <- tryCatch(api_manager$dpet %||% m$dpet, error = function(e) NULL)
      ch <- tryCatch({ a <- DPET_ENV$goals_load(dm, "annual", as.integer(input$year)); a <- a[a$status != "Dropped", ]; setNames(a$goal_id, sprintf("%s - %s (%s)", a$goal_id, a$title, a$goal_type)) }, error = function(e) character(0))
      updateSelectInput(session, "goal_id", choices = c("(none)" = "", ch), selected = isolate(input$goal_id)) })
    observeEvent(input$a_target, { t <- tg(); r <- t[t$target_id == input$a_target, ]; if (!nrow(r)) return()
      d <- bx_today(); keys <- unique(vapply(0:11, function(i) bx_period_key(r$period, seq(d, by = "-1 month", length.out = 12)[i + 1]), ""))
      updateSelectInput(session, "a_period", choices = keys) })
    observeEvent(input$pick, { open_id(input$pick %||% ""); t <- tg(); r <- t[t$target_id == input$pick, ]; new <- !nrow(r)
      updateTextInput(session, "name", value = if (new) "" else r$name); updateSelectInput(session, "area", selected = if (new) BX_AREAS[1] else r$area)
      updateSelectInput(session, "source", selected = if (new) "manual" else r$source); updateSelectInput(session, "period", selected = if (new) "month" else r$period)
      updateNumericInput(session, "target_value", value = if (new) NA else r$target_value); updateTextInput(session, "unit", value = if (new) "" else r$unit)
      updateRadioButtons(session, "direction", selected = if (new) "up" else r$direction); updateSelectInput(session, "goal_id", selected = if (new) "" else r$goal_id)
      updateTextInput(session, "note", value = if (new) "" else r$note); if (!new) updateSelectInput(session, "year", selected = r$year) }, ignoreInit = TRUE)
    observeEvent(input$save, {
      if (!bx_connected(m)) return(say("save_status", FALSE, "Connect BigQuery first (API Settings)."))
      r <- tryCatch(bx_save_target(m, list(name = input$name, area = input$area, year = input$year, source = input$source, period = input$period, target_value = input$target_value,
                     unit = input$unit, direction = input$direction, goal_id = input$goal_id, note = input$note), open_id()), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say("save_status", FALSE, attr(r, "err")))
      say("save_status", TRUE, sprintf("Saved %s to BigQuery (biz_targets).", r)); bx_bump(session); open_id(r); updateSelectInput(session, "pick", selected = r) })
    observeEvent(input$retire, { if (!nzchar(open_id())) return(say("save_status", FALSE, "Pick the target to retire."))
      r <- tryCatch({ bx_save(m, "targets", list(active = FALSE), open_id()); TRUE }, error = function(e) conditionMessage(e))
      if (isTRUE(r)) { say("save_status", TRUE, paste(open_id(), "retired (kept in the history).")); bx_bump(session) } else say("save_status", FALSE, r) })
    observeEvent(input$a_save, {
      r <- tryCatch({ bx_set_actual(m, input$a_target, input$a_period, input$a_value, input$a_note); TRUE }, error = function(e) conditionMessage(e))
      if (isTRUE(r)) { say("a_status", TRUE, sprintf("Saved %s for %s (biz_actuals).", input$a_value, input$a_period)); bx_bump(session) } else say("a_status", FALSE, r) })
    output$table <- DT::renderDT({ t <- tg(); if (!NROW(t)) return(DT::datatable(data.frame(Note = "No targets yet."), rownames = FALSE, options = list(dom = "t")))
      sc <- tryCatch(bx_scorecard(m, tryCatch(bx_ga_fun(session), error = function(e) NULL)), error = function(e) data.frame())
      t <- t[t$active %in% TRUE, ]; k <- if (NROW(sc)) match(t$target_id, sc$target_id) else rep(NA, nrow(t))
      df <- data.frame(ID = t$target_id, Target = t$name, Area = t$area, Year = t$year, Per = names(BX_PERIODS)[match(t$period, BX_PERIODS)],
                       Source = names(BX_SOURCES)[match(t$source, BX_SOURCES)], Target_value = vapply(seq_len(nrow(t)), function(i) bx_fmt(t$target_value[i], t$unit[i]), ""),
                       Now = if (NROW(sc)) vapply(seq_along(k), function(i) if (is.na(k[i])) "" else bx_fmt(sc$actual[k[i]], t$unit[i]), "") else "",
                       Status = if (NROW(sc)) ifelse(is.na(k), "", sc$state[k]) else "", Objective = t$goal_id, check.names = FALSE)
      names(df)[7] <- "Target value"
      DT::datatable(df, rownames = FALSE, options = list(dom = "tp", pageLength = 15)) |>
        DT::formatStyle("Status", color = DT::styleEqual(c("green", "amber", "red"), c("#1e7e4a", "#b9770e", "#b3261e")), fontWeight = "bold") })
  })
}
