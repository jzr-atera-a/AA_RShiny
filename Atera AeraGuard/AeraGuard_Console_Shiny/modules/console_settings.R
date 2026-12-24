# modules/console_settings.R -- Connections > Settings (1.9.1)
# The console's own settings in one place: simulated alerts on or off, alert sound, notifications and banner, how often
# tabs redraw, the first map layer, the name on acknowledgements. Saved for the whole console (every browser) and kept
# after a restart (DATA_DIR/console_settings.json). Hub address, tokens and keys stay in their own tabs.

console_settings_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(6,
        section_box("Alerts", icon_name = "bell",
          checkboxInput(ns("demo_alerts"), "Simulated alerts from the demo hub", FALSE),
          p(class = "help-block", "Off: the demo hub's drones still fly and are tracked, but raise no staff alerts. Turning it off also acknowledges the open simulated alerts. Alerts from a live hub or a Jetson always come through."),
          checkboxInput(ns("alert_banner"), "Red alert banner at the top of every page", TRUE),
          checkboxInput(ns("alert_sound"), "Beep on a new alert", FALSE),
          checkboxInput(ns("alert_notify"), "Browser notification on a new alert", FALSE),
          textInput(ns("person_name"), "Name written on acknowledgements", ""),
          uiOutput(ns("alert_state"))),
        section_box("Display", icon_name = "desktop",
          selectInput(ns("ui_refresh_s"), "Live tabs redraw at most every", c("0.5 s" = "0.5", "1 s" = "1", "2 s" = "2", "5 s" = "5"), "1"),
          p(class = "help-block", "Slower is lighter on a laptop; alerts still arrive at once."),
          selectInput(ns("scene_refresh_s"), "3D prison redraws every", c("1 s" = "1", "2 s" = "2", "3 s" = "3", "5 s" = "5"), "3"),
          selectInput(ns("map_default"), "First map layer", c(names(MAP_BASES_FREE), names(MAP_GOOGLE_TYPES)), "Satellite"),
          p(class = "help-block", "Every map also has a layers button (top right) to switch between Satellite, Satellite with labels, Street map, OpenStreetMap, Topographic and, with a Map Tiles key, the Google layers."))),
      column(6,
        section_box("Python (labs, simulations, detector)", icon_name = "terminal",
          textInput(ns("python_path"), "python.exe (empty: found automatically)", "", width = "100%",
                    placeholder = "C:\\Users\\you\\AppData\\Local\\Programs\\Python\\Python312\\python.exe"),
          actionButton(ns("py_find"), "Find Python", icon = icon("search")),
          actionButton(ns("py_check"), "Check the lab packages", icon = icon("check")),
          uiOutput(ns("py_out")),
          tags$details(tags$summary("Set up the lab packages (once, in this app's folder; does not touch the system Python)"),
            p(class = "help-block", "In a Command Prompt in the app folder (replace the first path with the python.exe found above). The console uses python_backend\\.venv automatically:"),
            tags$pre(style = "font-size:11px;white-space:pre-wrap;", uiOutput(ns("py_cmds"), inline = TRUE)))),
        section_box("Save", icon_name = "save",
          p("Settings apply to this console for every browser and are kept after a restart. Other open browsers pick up the map and redraw settings when they reload."),
          actionButton(ns("save"), "Save settings", class = "btn-primary", icon = icon("save")),
          actionButton(ns("reset"), "Back to defaults", icon = icon("undo")), uiOutput(ns("saved"))),
        section_box("Elsewhere", icon_name = "sliders-h",
          tags$ul(
            tags$li("Hub address, token and certificate pin: Connections > Links > Hub."),
            tags$li("Google project, Drive folder and Map Tiles key: Connections > Links > Google."),
            tags$li("Site loaded on every map and the test location: Plan · Hurn > Test site."),
            tags$li("Python for the labs and the detector: AI · Detector > Python and models."),
            tags$li("Records folder: the AERAGUARD_DATA_DIR environment variable; encryption: AERAGUARD_DATA_KEY."))))))
}

console_settings_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    show <- function(s) {
      for (k in c("demo_alerts", "alert_banner", "alert_sound", "alert_notify")) updateCheckboxInput(session, k, value = isTRUE(s[[k]]))
      updateTextInput(session, "person_name", value = s$person_name %||% "")
      updateSelectInput(session, "ui_refresh_s", selected = as.character(s$ui_refresh_s %||% 1))
      updateSelectInput(session, "scene_refresh_s", selected = as.character(s$scene_refresh_s %||% 3))
      updateSelectInput(session, "map_default", selected = s$map_default %||% "Satellite")
    }
    session$onFlushed(function() show(settings_read()), once = TRUE)
    msg <- reactiveVal(NULL)
    py_res <- reactiveVal(NULL)
    session$onFlushed(function() updateTextInput(session, "python_path", value = settings_read()$python_path %||% ""), once = TRUE)
    py_now <- function() { c0 <- isolate(am$cfg); if (nzchar(trimws(isolate(input$python_path) %||% ""))) c0$ai$python_path <- trimws(isolate(input$python_path)); ai_python(c0) }
    observeEvent(input$py_find, {
      .py_cache$launcher <- NULL
      c0 <- isolate(am$cfg); c0$ai$python_path <- ""
      cands <- unique(python_candidates(c0)); cands <- cands[!is.na(cands) & nzchar(cands)]
      ok <- cands[file.exists(cands) & !.is_store_alias(cands)]
      py_res(tagList(
        if (length(ok)) tagList(status_pill(paste("Found:", ok[1]), "ok"), if (length(ok) > 1) div(class = "ag-item-sub", paste("Also:", paste(ok[-1], collapse = "; "))))
        else status_pill("No python.exe found: install Python 3.10-3.12 from python.org, or type its path above", "error"),
        if (any(.is_store_alias(unname(Sys.which(c("python", "python3")))))) div(class = "ag-item-sub", "Skipped: the Microsoft Store shortcut for python (WindowsApps).")))
      if (length(ok) && !nzchar(trimws(input$python_path %||% ""))) updateTextInput(session, "python_path", value = ok[1])
    })
    observeEvent(input$py_check, {
      c0 <- isolate(am$cfg); if (nzchar(trimws(input$python_path %||% ""))) c0$ai$python_path <- trimws(input$python_path)
      py <- ai_python(c0)
      if (!nzchar(py)) { py_res(status_pill("Python not found: press Find Python or type the path", "error")); return() }
      py_run_async("check", cfg = c0, script = LAB_BACKEND, timeout = 180, message = "Checking the lab packages", done = function(r) {
        if (!isTRUE(r$ok)) { py_res(tagList(status_pill("The check failed", "error"), div(class = "ag-item-sub", r$error))); return() }
        miss <- unlist(r$missing)
        py_res(tagList(status_pill(sprintf("Python %s at %s", r$python, py), "ok"),
          if (length(miss)) div(class = "ag-item-sub", style = "color:#C0392B;", paste("Missing:", paste(miss, collapse = ", "), "- see 'Set up the lab packages' below."))
          else div(class = "ag-item-sub", "All lab packages are installed."))) })
    })
    output$py_out <- renderUI(py_res())
    output$py_cmds <- renderUI({
      input$py_find; py <- py_now(); base <- if (nzchar(py) && !grepl("[/\\\\]\\.venv[/\\\\]", py)) py else "C:\\path\\to\\python.exe"
      HTML(htmltools::htmlEscape(paste(sprintf('"%s" -m venv python_backend\\.venv', base),
        'python_backend\\.venv\\Scripts\\python.exe -m pip install -r python_backend\\requirements-lab.txt',
        'python_backend\\.venv\\Scripts\\python.exe -m pip install -r python_backend\\requirements.txt', sep = "\n")))
    })
    apply_now <- function(s) {
      settings_save(s)
      hub$set_demo_alerts(isTRUE(s$demo_alerts), by = am$who())
      c0 <- isolate(am$cfg); for (k in setdiff(names(s), "python_path")) c0[[k]] <- s[[k]]
      if (!is.null(s$python_path)) { c0$ai$python_path <- s$python_path; cc <- get("CONSOLE_CONFIG", envir = .GlobalEnv); cc$ai$python_path <- s$python_path; assign("CONSOLE_CONFIG", cc, envir = .GlobalEnv) }
      if (!nzchar(s$person_name %||% "")) c0$person_name <- CONSOLE_CONFIG$person_name %||% ""
      am$cfg <- c0
      audit_log("settings", paste(sprintf("%s=%s", names(s), vapply(s, function(v) paste(v, collapse = ","), "")), collapse = "; "))
    }
    observeEvent(input$save, {
      s <- list(demo_alerts = isTRUE(input$demo_alerts), alert_banner = isTRUE(input$alert_banner), alert_sound = isTRUE(input$alert_sound),
                alert_notify = isTRUE(input$alert_notify), person_name = trimws(input$person_name %||% ""),
                ui_refresh_s = as.numeric(input$ui_refresh_s), scene_refresh_s = as.numeric(input$scene_refresh_s), map_default = input$map_default,
                python_path = trimws(input$python_path %||% ""))
      apply_now(s); msg(status_pill(sprintf("Saved %s", format(Sys.time(), "%H:%M:%S")), "ok"))
    })
    # The alerts switch acts at once (it is the one people reach for when alerts get in the way)
    observeEvent(input$demo_alerts, {
      if (identical(isTRUE(input$demo_alerts), isTRUE(settings_read()$demo_alerts))) return()
      apply_now(list(demo_alerts = isTRUE(input$demo_alerts)))
      msg(status_pill(if (isTRUE(input$demo_alerts)) "Simulated alerts on" else "Simulated alerts off (open ones acknowledged)", "ok"))
    }, ignoreInit = TRUE)
    observeEvent(input$reset, { apply_now(SETTINGS_DEFAULTS); show(SETTINGS_DEFAULTS); msg(status_pill("Back to the defaults", "ok")) })
    output$saved <- renderUI(msg())
    output$alert_state <- renderUI({
      hub_tick(am)
      on <- isTRUE(hub$settings$demo_alerts)
      tagList(status_pill(if (hub$mode != "demo") "Live hub: alerts come from the hub" else if (on) "Demo hub: simulated alerts ON" else "Demo hub: simulated alerts OFF",
                          if (hub$mode != "demo" || on) "ok" else "warn"))
    })
  })
}
