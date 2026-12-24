# modules/quest_xr.R -- Meta Quest · 3D > Quest 3D
# The whole console in 3D for the Meta Quest 3: the prison and every map as layers on a table in the room (walls,
# wings, yards, sensors and their fields of view, the restricted zone, LiDAR terrain, coverage and detection
# heatmaps), the live tracks and alerts, and the test drone (geofence, no-fly volumes, planned path with replay,
# flown path, live position, detection check). Dashboards from across the console float round the table; the
# headset user picks them from the menu panel. The preview on this tab is the same page with the same data.

quest_xr_ui <- function(id) {
  ns <- NS(id)
  grp <- function(g) { l <- QUEST_LAYERS[QUEST_LAYERS$group == g, ]; setNames(l$id, l$label) }
  d <- quest_default_opts()
  tagList(
    tags$style(HTML(".ag-quest-url{font:600 15px ui-monospace,Menlo,Consolas,monospace;word-break:break-all;background:#0B1A24;color:#7FE3D3;padding:10px 12px;border-radius:8px;margin:6px 0;}
                     .ag-quest-frame{width:100%;height:700px;border:0;border-radius:10px;background:#0B1A24;display:block;}
                     .ag-quest-steps li{margin-bottom:4px;}")),
    uiOutput(ns("kpis")),
    fluidRow(
      column(4,
        section_box("1. Headset server", icon_name = "vr-cardboard",
          fluidRow(column(6, numericInput(ns("port"), "Port", 8450, 1024, 65535)), column(6, br(), uiOutput(ns("srv_pill")))),
          actionButton(ns("start"), "Start", class = "btn-primary", icon = icon("play")),
          actionButton(ns("stop"), "Stop", icon = icon("stop")),
          actionButton(ns("newtoken"), "New token", icon = icon("key")),
          uiOutput(ns("address")),
          tags$ol(class = "ag-quest-steps",
            tags$li("Put the Quest 3 on the same Wi-Fi as this computer."),
            tags$li("In the Quest Browser, type the address above (all of it, with the part after #)."),
            tags$li("The first time, the browser warns about the certificate: check the fingerprint matches, then Advanced > Proceed. It is this computer's own certificate."),
            tags$li("Press Enter AR (the room shows through) or Enter VR."),
            tags$li("The table appears in front of where you stand. Trigger or pinch: select. Grip: turn the table. Thumbstick: turn and zoom. The menu panel on the left chooses layers and dashboards; select a dashboard to bring it closer.")),
          data_note("The page holds no data; every data request needs the token, which stays in the address after # (never sent in requests or written in logs). Use New token to cut off a headset.")),
        section_box("2. What the headset shows", icon_name = "layer-group",
          tags$b("Maps"), checkboxGroupInput(ns("layers_maps"), NULL, grp("Maps"), selected = intersect(d$layers, grp("Maps"))),
          tags$b("Live"), checkboxGroupInput(ns("layers_live"), NULL, grp("Live"), selected = intersect(d$layers, grp("Live"))),
          tags$b("Test drone"), checkboxGroupInput(ns("layers_drone"), NULL, grp("Test drone"), selected = intersect(d$layers, grp("Test drone"))),
          selectizeInput(ns("panels"), sprintf("Dashboards round the table (up to %d)", QUEST_MAX_PANELS), setNames(QUEST_PANELS$id, QUEST_PANELS$title),
                         selected = d$panels, multiple = TRUE, options = list(maxItems = QUEST_MAX_PANELS, plugins = list("remove_button"))),
          fluidRow(column(6, selectInput(ns("exag"), "Heights", c("True scale" = 1, "x2" = 2, "x4" = 4), selected = d$exaggeration)),
                   column(6, sliderInput(ns("table_m"), "Table size (m)", 0.6, 1.6, d$table_m, step = 0.1))),
          fluidRow(column(6, sliderInput(ns("replay"), "Path replay speed", 1, 10, d$replay_speed, step = 1, post = "x")),
                   column(6, sliderInput(ns("trail"), "Track trails (s)", 10, 300, d$trail_s, step = 10))),
          numericInput(ns("wing_h"), "Wing roof height (m, until surveyed)", d$wing_h, 3, 40),
          p(class = "help-block", "These are the starting choices. The headset user can change layers and dashboards from the menu panel; the headset remembers them."))),
      column(8,
        section_box("Preview (the same page and data as the headset)", icon_name = "cube",
          uiOutput(ns("frame")),
          div(style = "margin-top:6px;", actionButton(ns("reload"), "Reload preview", icon = icon("sync")), " ",
              uiOutput(ns("open_new"), inline = TRUE)),
          data_note("Drag to turn, scroll to zoom, click the menu or a dashboard. Heights are exaggerated by default: the 5.2 m wall would be 13 mm on a 1.1 m table.")),
        fluidRow(
          column(6, section_box("Dashboards and where they come from", icon_name = "th-large", tableOutput(ns("catalogue")))),
          column(6, section_box("Built from the earlier Quest work", icon_name = "graduation-cap",
            tags$ul(
              tags$li("The table and dashboards are placed from a fixed spot in the room (local-floor), never from the head position: that put the robot project's grid in random places."),
              tags$li("three.js is bundled with the page, so the headset needs only the site Wi-Fi."),
              tags$li("The page asks the computer that served it for data: no IP address written into the page."),
              tags$li("Text is drawn inside the 3D scene (page text is not shown in the headset)."),
              tags$li("Trigger selects and grip turns, as on the AV Suite tabletop viewer."),
              tags$li("HTTPS with a certificate made on this computer, as WebXR needs; nothing secret is shipped in the app."),
              tags$li("DEMO and SIMULATOR labels carry through to the headset."))))))
    )
  )
}

quest_xr_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    me <- session$token
    reload <- reactiveVal(0)

    # options -> shared console state (one headset view per console)
    opts <- reactive({
      layers <- c(input$layers_maps, input$layers_live, input$layers_drone)
      list(layers = if (is.null(input$layers_maps) && is.null(input$layers_live) && is.null(input$layers_drone)) quest_default_opts()$layers else layers,
           panels = input$panels %||% quest_default_opts()$panels, exaggeration = as.numeric(input$exag %||% 2), table_m = input$table_m %||% 1.1,
           replay_speed = input$replay %||% 4, trail_s = input$trail %||% 60, wing_h = input$wing_h %||% 12)
    }) |> debounce(600)
    observeEvent(opts(), {
      QUEST$opts <- utils::modifyList(quest_opts(), opts())
      QUEST$writer <- me
      tryCatch(quest_refresh(hub, am, c("live", "panels", "scene")), error = function(e) app_log("Quest", conditionMessage(e), level = "WARN"))
    }, ignoreInit = FALSE)

    # the writer: refresh while the headset server runs or this tab is on screen; one session writes
    tick <- reactiveVal(0)
    observe({
      invalidateLater(1000)
      open <- isTRUE(tryCatch(am$is_open("quest_xr"), error = function(e) FALSE))
      if (!quest_running() && !open) return()
      stale <- is.null(QUEST$last_write) || difftime(Sys.time(), QUEST$last_write, units = "secs") > 3
      if (!(identical(QUEST$writer, me) || is.null(QUEST$writer) || stale)) return()
      QUEST$writer <- me
      n <- isolate(tick()) + 1; tick(n)
      kinds <- c("live", if (n %% 3 == 0) "panels", if (n %% 5 == 0) "scene")
      tryCatch(quest_refresh(hub, am, kinds), error = function(e) app_log("Quest", conditionMessage(e), level = "WARN"))
    })
    session$onSessionEnded(function() if (identical(QUEST$writer, me)) QUEST$writer <- NULL)

    # the preview reads the same JSON through this session (no token: it is this console)
    serve <- function(name) session$registerDataObj(paste0("quest_", name), name, function(data, req) {
      js <- QUEST$cache[[data]] %||% "{}"
      shiny::httpResponse(200, "application/json", enc2utf8(as.character(js)))
    })
    # the page is at quest/index.html, so the session's data addresses are one folder up
    urls <- lapply(list(scene = "scene", live = "live", panels = "panels"), function(n) paste0("../", serve(n)))
    preview_src <- reactive({
      reload()
      sprintf("quest/index.html?preview=1&scene=%s&live=%s&panels=%s&r=%d", utils::URLencode(urls$scene, TRUE), utils::URLencode(urls$live, TRUE),
              utils::URLencode(urls$panels, TRUE), reload())
    })
    output$frame <- renderUI(tags$iframe(id = session$ns("viewer"), class = "ag-quest-frame", src = preview_src(), allow = "xr-spatial-tracking; fullscreen"))
    output$open_new <- renderUI(tags$a(href = preview_src(), target = "_blank", class = "btn btn-default", icon("external-link-alt"), " Open in a new window"))
    observeEvent(input$reload, reload(reload() + 1))

    observeEvent(input$start, {
      r <- quest_start(am$cfg, input$port %||% 8450)
      if (isTRUE(r$ok)) {
        showNotification("Quest server started")
        quest_refresh(hub, am, c("live", "panels", "scene"))
        audit_log("quest_start", sprintf("port %s", r$port), detail = paste(r$addresses, collapse = ", "))
      } else showNotification(r$error, type = "error", duration = 10)
    })
    observeEvent(input$stop, { quest_stop(); audit_log("quest_stop", ""); showNotification("Quest server stopped") })
    observeEvent(input$newtoken, {
      was <- quest_running(); quest_stop(); quest_token(new = TRUE)
      if (was) quest_start(am$cfg, input$port %||% 8450)
      audit_log("quest_token", "new token"); showNotification("New token: headsets need the new address")
    })

    stats <- reactive({ invalidateLater(3000); if (quest_running()) quest_stats() else NULL })
    output$srv_pill <- renderUI({ stats(); if (quest_running()) status_pill(sprintf("Running on %s", QUEST$port), "ok") else status_pill("Stopped", "idle") })
    output$address <- renderUI({
      stats()
      if (!quest_running()) return(p(class = "help-block", "Start the server to get the address for the headset."))
      u <- quest_urls(TRUE)
      tagList(tags$b("Type this in the Quest Browser:"), lapply(u, function(x) div(class = "ag-quest-url", x)),
              p(tags$b("Certificate fingerprint (SHA-256): "), tags$code(fp_groups(QUEST$fingerprint))))
    })
    output$kpis <- renderUI({
      st <- stats(); tick()
      v <- st$viewers %||% list()
      sc <- QUEST$cache$scene
      kpi_row(kpi_card("Headset server", if (quest_running()) "Running" else "Stopped", if (quest_running()) sprintf("port %s", QUEST$port) else "press Start", "vr-cardboard",
                       if (quest_running()) "ok" else "idle"),
              kpi_card("Headsets watching", length(v), if (length(v)) paste(names(v), collapse = ", ") else "none in the last 30 s", "eye", if (length(v)) "ok" else "idle"),
              kpi_card("Map layers", length(quest_opts()$layers), sprintf("of %d", nrow(QUEST_LAYERS)), "layer-group", "brand"),
              kpi_card("Dashboards", length(quest_opts()$panels), sprintf("of %d, up to %d at once", nrow(QUEST_PANELS), QUEST_MAX_PANELS), "th-large", "brand"),
              kpi_card("Scene", if (is.null(sc)) "-" else sprintf("%.0f kB", nchar(sc) / 1024), if (is.null(QUEST$last_write)) "" else paste("updated", format(QUEST$last_write, "%H:%M:%S")), "cube", "brand"))
    })
    output$catalogue <- renderTable(data.frame(Dashboard = QUEST_PANELS$title, From = QUEST_PANELS$from), striped = TRUE, spacing = "xs")
  })
}
