# modules/qinetiq_answers.R -- Plan > QinetiQ answers
# The 16 questions for QinetiQ's open-range test plan, answered from the
# current kit and test set-up (word for word what the phone generates).
# Any answer can be rewritten and reset; "Download for email" gives the text.

qinetiq_answers_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Draft answers for QinetiQ's open-range test plan at Hurn. They are planning values: no equipment has been bought. Change the kit in Plan > Equipment or the set-up below and the answers follow."),
    div(style = "margin-bottom:12px;", downloadButton(ns("email"), "Download all 16 for email"),
        actionButton(ns("copy"), "Copy all", icon = icon("copy")), uiOutput(ns("reset_ui"), inline = TRUE)),
    fluidRow(
      column(4, section_box("Test set-up", icon_name = "sliders-h",
        numericInput(ns("personnel"), "People on site", NA, min = 1, max = 10),
        checkboxInput(ns("extra"), "Extra person on the install day"),
        numericInput(ns("install"), "Install, survey and calibration (h)", NA, min = 0, step = 0.5),
        numericInput(ns("packdown"), "Pack down (h)", NA, min = 0, step = 0.5),
        numericInput(ns("days"), "Test days (brief: up to 4)", NA, min = 1, max = 10),
        checkboxInput(ns("mains"), "Mains power from the range (off = Atera brings its own)"),
        checkboxInput(ns("internet"), "Internet needed (off = optional, log upload only)"),
        checkboxInput(ns("gnss"), "GNSS used (receive-only)"),
        checkboxInput(ns("own"), "Atera flies its own drones at Hurn (only if QinetiQ agrees)"),
        fluidRow(column(6, numericInput(ns("sw"), "Station width (m)", NA)), column(6, numericInput(ns("sd"), "Station depth (m)", NA))),
        numericInput(ns("mast"), "Mast base (m square)", NA),
        fluidRow(column(6, numericInput(ns("smin"), "Spacing min (m)", NA)), column(6, numericInput(ns("smax"), "Spacing max (m)", NA))),
        numericInput(ns("standoff"), "Acoustic stand-off from noise (m)", NA),
        numericInput(ns("access"), "Vehicle access within (m)", NA),
        textInput(ns("window"), "Test period"),
        actionButton(ns("save_cfg"), "Save set-up", class = "btn-primary"))),
      column(8, uiOutput(ns("answers"))))
  )
}

qinetiq_answers_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; ns <- session$ns
    observe({
      c0 <- am$plan$config
      updateNumericInput(session, "personnel", value = as.numeric(c0$personnel)); updateCheckboxInput(session, "extra", value = isTRUE(c0$extra_person_install_day))
      updateNumericInput(session, "install", value = as.numeric(c0$install_hours)); updateNumericInput(session, "packdown", value = as.numeric(c0$packdown_hours))
      updateNumericInput(session, "days", value = as.numeric(c0$test_days)); updateCheckboxInput(session, "mains", value = isTRUE(c0$mains_from_range))
      updateCheckboxInput(session, "internet", value = isTRUE(c0$internet_needed)); updateCheckboxInput(session, "gnss", value = isTRUE(c0$gnss_used))
      updateCheckboxInput(session, "own", value = isTRUE(c0$own_drones_at_range)); updateNumericInput(session, "sw", value = as.numeric(c0$station_width_m))
      updateNumericInput(session, "sd", value = as.numeric(c0$station_depth_m)); updateNumericInput(session, "mast", value = as.numeric(c0$mast_base_m))
      updateNumericInput(session, "smin", value = as.numeric(c0$spacing_min_m)); updateNumericInput(session, "smax", value = as.numeric(c0$spacing_max_m))
      updateNumericInput(session, "standoff", value = as.numeric(c0$acoustic_standoff_m)); updateNumericInput(session, "access", value = as.numeric(c0$vehicle_access_m))
      updateTextInput(session, "window", value = c0$test_window)
    })
    observeEvent(input$save_cfg, {
      p <- am$plan; c0 <- p$config
      num <- function(v, d) if (is.null(v) || is.na(v)) d else v
      c0$personnel <- as.integer(num(input$personnel, c0$personnel)); c0$extra_person_install_day <- isTRUE(input$extra)
      c0$install_hours <- num(input$install, c0$install_hours); c0$packdown_hours <- num(input$packdown, c0$packdown_hours)
      c0$test_days <- as.integer(num(input$days, c0$test_days)); c0$mains_from_range <- isTRUE(input$mains)
      c0$internet_needed <- isTRUE(input$internet); c0$gnss_used <- isTRUE(input$gnss); c0$own_drones_at_range <- isTRUE(input$own)
      c0$station_width_m <- num(input$sw, c0$station_width_m); c0$station_depth_m <- num(input$sd, c0$station_depth_m)
      c0$mast_base_m <- num(input$mast, c0$mast_base_m); c0$spacing_min_m <- num(input$smin, c0$spacing_min_m)
      c0$spacing_max_m <- num(input$smax, c0$spacing_max_m); c0$acoustic_standoff_m <- num(input$standoff, c0$acoustic_standoff_m)
      c0$vehicle_access_m <- num(input$access, c0$vehicle_access_m); if (nzchar(input$window)) c0$test_window <- input$window
      p$config <- c0; am$save_plan(p); showNotification("Set-up saved; answers updated")
    })

    answers <- reactive(plan_answers(am$plan))
    output$reset_ui <- renderUI({
      n <- sum(vapply(am$plan$answer_overrides, function(v) nzchar(trimws(v %||% "")), TRUE))
      if (n == 0) NULL else actionButton(ns("reset_all"), sprintf("Reset %d edited answer%s", n, if (n == 1) "" else "s"), icon = icon("undo"))
    })
    observeEvent(input$reset_all, { p <- am$plan; p$answer_overrides <- list(); am$save_plan(p) })

    output$answers <- renderUI({
      a <- answers(); edited <- names(Filter(function(v) nzchar(trimws(v %||% "")), am$plan$answer_overrides))
      section <- ""; out <- list()
      for (q in test_questions()) {
        if (!identical(q$section, section)) { section <- q$section; out[[length(out) + 1]] <- div(class = "ag-section-title", section) }
        k <- as.character(q$number)
        out[[length(out) + 1]] <- div(class = "ag-answer",
          h5(paste0(q$number, ". ", q$text), " ", if (k %in% edited) status_pill("Edited", "warn") else status_pill("From the plan", "ok")),
          p(a[[k]]),
          div(style = "text-align:right;font-size:12px;", act_link(ns("act"), q$number, "edit", "Edit"),
              if (k %in% edited) tagList(" · ", act_link(ns("act"), q$number, "reset", "Back to the generated answer"))))
      }
      tagList(out)
    })
    observeEvent(input$act, {
      k <- as.character(input$act$row)
      if (identical(input$act$action, "reset")) { p <- am$plan; p$answer_overrides[[k]] <- NULL; am$save_plan(p); return() }
      showModal(modalDialog(title = paste("Answer", k), size = "l",
        textAreaInput(ns("edit_text"), NULL, answers()[[k]], rows = 8, width = "100%"),
        footer = tagList(modalButton("Cancel"), actionButton(ns("edit_save"), "Save", class = "btn-primary"))))
      session$userData$editing_q <- k
    })
    observeEvent(input$edit_save, {
      p <- am$plan; p$answer_overrides[[session$userData$editing_q]] <- input$edit_text; am$save_plan(p); removeModal()
    })
    email <- reactive(test_plan_email_text(answers(), am$plan$config))
    output$email <- downloadHandler(filename = function() "AeraGuard_QinetiQ_test_plan_answers.txt", content = function(f) writeLines(email(), f))
    observeEvent(input$copy, { session$sendCustomMessage("ag_copy", list(text = email())); showNotification("All 16 answers copied") })
  })
}
