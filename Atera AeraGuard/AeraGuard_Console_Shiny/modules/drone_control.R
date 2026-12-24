# modules/drone_control.R -- Jetson · Live > Test flights > Drone control
# Connect a Tello / Tello EDU / RoboMaster TT (or the built-in simulator), set the launch point, geofence and no-fly
# zones, plan a test path (patterns or your own waypoints; A* round no-fly zones, smoothing, speed profile, battery
# with reserve), check before takeoff, fly the mission, take over by keyboard or on-screen sticks, return to launch,
# land, emergency stop. The drone's own position is drawn with the system's tracks so you see what the system sees.

drone_control_ui <- function(id) {
  ns <- NS(id)
  pad <- function(key, label, icon_name) tags$button(type = "button", class = "btn btn-default ag-pad", `data-key` = key, icon(icon_name), label)
  tagList(
    tags$style(HTML(".ag-pad{width:31%;margin:2px 1%;} .ag-estop{width:100%;font-weight:800;font-size:16px;padding:12px;}
                     .ag-fly .btn{margin:2px 2px 4px 0;}")),
    uiOutput(ns("kpis")), uiOutput(ns("banner")),
    fluidRow(
      column(4,
        section_box("1. Drone", icon_name = "paper-plane",
          fluidRow(column(7, selectInput(ns("drone"), "Controlling", c("Drone 1 (d1)" = "d1"))),
                   column(5, tags$label(HTML("&nbsp;")), actionButton(ns("add_drone"), "Add drone", icon = icon("plus"), class = "btn-block"))),
          radioButtons(ns("kind"), NULL, c("Simulator (no drone)" = "sim", "Tello on its own Wi-Fi (192.168.10.1)" = "tello_ap",
                                           "Tello EDU / RoboMaster TT on the site Wi-Fi" = "tello_sta")),
          conditionalPanel(sprintf("input['%s'] == 'tello_sta'", ns("kind")), textInput(ns("ip"), "Drone IP address on the site Wi-Fi", placeholder = "192.168.1.60")),
          conditionalPanel(sprintf("input['%s'] == 'sim'", ns("kind")),
            fluidRow(column(6, numericInput(ns("wind"), "Wind (m/s)", 0, 0, 8, 0.5)), column(6, numericInput(ns("wind_dir"), "From (deg)", 270, 0, 359, 10))),
            numericInput(ns("gust"), "Gusts (m/s)", 0, 0, 4, 0.2)),
          actionButton(ns("connect"), "Connect", class = "btn-primary", icon = icon("plug")),
          actionButton(ns("disconnect"), "Disconnect", icon = icon("unlink")),
          actionButton(ns("stop_ctl"), "Stop controller", icon = icon("power-off")),
          uiOutput(ns("conn_note"))),
        section_box("Which drone", icon_name = "info-circle", collapsible = TRUE,
          p("Any Tello speaks the same text SDK over UDP. The Tello EDU or RoboMaster TT can join the site Wi-Fi beside the Jetson (send it ",
            tags$code("ap <ssid> <password>"), " once from its own Wi-Fi) and read mission pads for position fixes. A plain Tello only offers its own Wi-Fi: this computer joins TELLO-xxxxxx, so use a second Wi-Fi adapter to stay on the site network."),
          tableOutput(ns("models")),
          p(tags$b("UK rules:"), " under 250 g, but it has a camera: the operator needs an Operator ID and the pilot a Flyer ID (CAA). Fly in the open category A1, in sight, away from people; the Hurn range is QinetiQ's to authorise."))),
      column(4,
        section_box("2. Launch point and limits", icon_name = "map-pin",
          fluidRow(column(4, numericInput(ns("lx"), "Launch E (m)", 0)), column(4, numericInput(ns("ly"), "Launch N (m)", -125)),
                   column(4, numericInput(ns("lh"), "Nose faces (deg)", 0, 0, 359))),
          checkboxInput(ns("pick_launch"), "Click the map to set the launch point", FALSE),
          fluidRow(column(4, numericInput(ns("radius"), "Geofence (m)", 150, 20, 500, 10)), column(4, numericInput(ns("ceiling"), "Ceiling (m)", 30, 5, 120, 5)),
                   column(4, numericInput(ns("rcfull"), "Full stick (m/s)", 2, 0.5, 8, 0.1))),
          fluidRow(column(4, numericInput(ns("rtl"), "Return at (%)", 25, 10, 60)), column(4, numericInput(ns("landp"), "Land at (%)", 12, 5, 30)),
                   column(4, numericInput(ns("reserve"), "Reserve (%)", 30, 10, 60))),
          checkboxGroupInput(ns("nofly"), "No-fly zones", c("Wings (below their roof + 5 m)" = "wings", "Inside the perimeter wall" = "inside"), selected = "wings"),
          numericInput(ns("wing_h"), "Wing roof height (m, until surveyed)", 12, 3, 40),
          actionButton(ns("apply"), "Apply limits", icon = icon("check")))),
      column(4,
        section_box("3. Path", icon_name = "route",
          selectInput(ns("pattern"), "Pattern", c("Perimeter orbit" = "orbit", "Wall crossing (alert test)" = "crossing", "Approach and retreat" = "radial",
                                                  "Lawnmower" = "lawnmower", "Ladder (rising heights)" = "ladder", "Figure of eight" = "figure8",
                                                  "My waypoints (click the map)" = "waypoints"), selected = "figure8"),
          uiOutput(ns("pattern_help")),
          fluidRow(column(6, numericInput(ns("alt"), "Height (m)", 15, 2, 120)), column(6, numericInput(ns("speed"), "Speed (m/s)", 2, 0.5, 8, 0.5))),
          conditionalPanel(sprintf("input['%s'] == 'orbit'", ns("pattern")), numericInput(ns("offset"), "Distance outside the wall (m)", 25, 5, 150)),
          conditionalPanel(sprintf("input['%s'] == 'figure8'", ns("pattern")), numericInput(ns("f8r"), "Loop radius (m)", 15, 5, 80)),
          conditionalPanel(sprintf("input['%s'] == 'lawnmower'", ns("pattern")), numericInput(ns("spacing"), "Line spacing (m)", 25, 5, 100)),
          conditionalPanel(sprintf("input['%s'] == 'radial'", ns("pattern")),
            fluidRow(column(4, numericInput(ns("rbrg"), "Bearing (deg)", 180, 0, 359)), column(4, numericInput(ns("rfar"), "Far (m)", 150)), column(4, numericInput(ns("rnear"), "Near (m)", 60)))),
          conditionalPanel(sprintf("input['%s'] == 'ladder'", ns("pattern")), textInput(ns("heights"), "Heights (m)", "8, 15, 22, 30")),
          conditionalPanel(sprintf("input['%s'] == 'waypoints'", ns("pattern")),
            checkboxInput(ns("pick_wp"), "Click the map to add waypoints", TRUE), actionButton(ns("clear_wp"), "Clear waypoints", icon = icon("eraser")), uiOutput(ns("wp_list"))),
          numericInput(ns("hover"), "Hover at each waypoint (s)", 0, 0, 60),
          actionButton(ns("plan"), "Plan and check", class = "btn-primary", icon = icon("project-diagram")),
          uiOutput(ns("plan_summary"))))),
    fluidRow(
      column(8,
        section_box("Flight", icon_name = "map", leafletOutput(ns("map"), height = 520),
          checkboxInput(ns("show_tracks"), "Show the system's tracks (what the cameras and acoustic node see)", TRUE),
          uiOutput(ns("map_note"))),
        section_box("Telemetry", icon_name = "chart-line", plotlyOutput(ns("telemetry"), height = 240))),
      column(4,
        section_box("4. Fly", icon_name = "plane-departure",
          div(class = "ag-fly",
            actionButton(ns("preflight"), "Preflight check", icon = icon("clipboard-check")),
            actionButton(ns("takeoff"), "Take off", class = "btn-success", icon = icon("plane-departure")),
            actionButton(ns("start"), "Start mission", class = "btn-primary", icon = icon("play")),
            actionButton(ns("pause"), "Hold", icon = icon("pause")),
            actionButton(ns("resume"), "Resume", icon = icon("play-circle")),
            actionButton(ns("rtl_btn"), "Return to launch", class = "btn-warning", icon = icon("home")),
            actionButton(ns("land"), "Land", class = "btn-warning", icon = icon("plane-arrival"))),
          uiOutput(ns("preflight_out")),
          actionButton(ns("estop"), "EMERGENCY STOP (motors off)", class = "btn-danger ag-estop", icon = icon("exclamation-triangle"))),
        section_box("Manual control", icon_name = "gamepad",
          checkboxInput(ns("manual"), "Take over (keyboard and pad)", FALSE),
          sliderInput(ns("stick"), "Stick (%)", 10, 100, 40, step = 10),
          div(pad("q", "Turn L", "undo"), pad("w", "Fwd", "arrow-up"), pad("e", "Turn R", "redo")),
          div(pad("a", "Left", "arrow-left"), pad("s", "Back", "arrow-down"), pad("d", "Right", "arrow-right")),
          div(pad("r", "Up", "angle-double-up"), pad(" ", "Stop", "stop"), pad("f", "Down", "angle-double-down")),
          p(class = "help-block", "Keys: W/S forward and back, A/D left and right, R/F up and down, Q/E turn. Release to stop; the controller zeroes the sticks 0.5 s after the last key."),
          fluidRow(column(6, numericInput(ns("jog_cm"), "Step (cm)", 100, 20, 500, 20)),
                   column(6, selectInput(ns("jog_dir"), "Step", c("forward", "back", "left", "right", "up", "down", "cw", "ccw")))),
          actionButton(ns("jog"), "Move one step", icon = icon("shoe-prints"))),
        section_box("Two drones at once", icon_name = "clone",
          p(class = "help-block", "The success criteria need two drones tracked at the same time. Add a second drone, connect it (Controlling: d2), then plan and fly a two-drone pattern. Both plans are checked against each other before take-off."),
          selectInput(ns("pair_kind"), "Two-drone pattern", c("Both circle over the wall, inner and outer ring" = "pair_orbit",
                                                             "Both cross the wall into two yards at the same time" = "pair_crossing",
                                                             "Same path, second drone behind" = "pair_trail",
                                                             "Same ring, opposite directions" = "pair_opposed")),
          fluidRow(column(4, numericInput(ns("pair_alt"), "Height d1 (m)", 12, 3, 30)), column(4, numericInput(ns("pair_step"), "d2 higher by (m)", 8, 0, 20)),
                   column(4, numericInput(ns("pair_delay"), "d2 starts after (s)", 0, 0, 120))),
          fluidRow(column(6, numericInput(ns("pair_r"), "Ring radius (m)", 25, 8, 80)), column(6, numericInput(ns("sep_min"), "Hold if closer than (m)", 8, 3, 30))),
          div(class = "ag-fly",
            actionButton(ns("pair_plan"), "Plan both and check", class = "btn-primary", icon = icon("project-diagram")),
            actionButton(ns("takeoff_all"), "Take off both", class = "btn-success", icon = icon("plane-departure")),
            actionButton(ns("start_all"), "Start both", class = "btn-primary", icon = icon("play")),
            actionButton(ns("resume_all"), "Resume both", icon = icon("play-circle")),
            actionButton(ns("land_all"), "Land both", class = "btn-warning", icon = icon("plane-arrival"))),
          uiOutput(ns("pair_out")),
          actionButton(ns("estop_all"), "EMERGENCY STOP ALL DRONES", class = "btn-danger ag-estop", icon = icon("exclamation-triangle")),
          revision_note("two_drones_kit")),
        section_box("Events", icon_name = "list", DTOutput(ns("events"))))),
    tags$script(HTML(sprintf("
(function(){
  var held = {}, timer = null, ns = '%s';
  function on(){ var e = document.getElementById(ns + 'manual'); return e && e.checked; }
  function send(){
    var s = parseInt((document.getElementById(ns + 'stick') || {}).value || 40);
    var lr = (held['d']?1:0) - (held['a']?1:0), fb = (held['w']?1:0) - (held['s']?1:0),
        ud = (held['r']?1:0) - (held['f']?1:0), yw = (held['e']?1:0) - (held['q']?1:0);
    Shiny.setInputValue(ns + 'sticks', {lr: lr*s, fb: fb*s, ud: ud*s, yaw: yw*s, t: Date.now()}, {priority: 'event'});
  }
  function start(){ if (!timer) timer = setInterval(send, 150); send(); }
  function stopIfIdle(){ if (!Object.keys(held).some(function(k){return held[k];})) { clearInterval(timer); timer = null; send(); } }
  var map = {'arrowup':'w','arrowdown':'s','arrowleft':'a','arrowright':'d','pageup':'r','pagedown':'f'};
  document.addEventListener('keydown', function(ev){
    if (!on() || /INPUT|TEXTAREA|SELECT/.test(ev.target.tagName)) return;
    var k = map[ev.key.toLowerCase()] || ev.key.toLowerCase();
    if ('wasdrfqe '.indexOf(k) < 0) return;
    ev.preventDefault(); if (k === ' ') { held = {}; send(); return; }
    held[k] = true; start();
  });
  document.addEventListener('keyup', function(ev){
    var k = map[ev.key.toLowerCase()] || ev.key.toLowerCase(); held[k] = false; stopIfIdle();
  });
  document.addEventListener('mousedown', function(ev){
    var b = ev.target.closest && ev.target.closest('.ag-pad'); if (!b || !on()) return;
    var k = b.getAttribute('data-key'); if (k === ' ') { held = {}; send(); return; } held[k] = true; start();
  });
  document.addEventListener('mouseup', function(){ if (Object.keys(held).length) { held = {}; stopIfIdle(); } });
})();", ns(""))))
  )
}

drone_control_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    # every call goes to the drone chosen in "Controlling" (d1 unless a second drone was added)
    drone_try <- function(path, body = NULL, timeout = 8) {
      d <- isolate(input$drone) %||% "d1"
      if (is.null(body)) get("drone_try", envir = globalenv())(drone_path_for(path, d), NULL, timeout)
      else get("drone_try", envir = globalenv())(path, c(body, if (!identical(d, "d1")) list(drone = d)), timeout)
    }
    fleet_try <- function(path, body = NULL, timeout = 25) get("drone_try", envir = globalenv())(path, body, timeout)
    pair <- reactiveVal(NULL)
    fleet <- reactive({
      invalidateLater(1000)
      if (!drone_running()) return(NULL)
      r <- fleet_try("/fleet", timeout = 3)
      if (!isTRUE(r$ok)) return(NULL)
      f <- r$value
      # every flying drone goes to the hub as its own target; the selected one is relayed by status() below
      for (k in setdiff(names(f$drones), isolate(input$drone) %||% "d1")) {
        v <- f$drones[[k]]
        drone_relay(isolate(hub), list(drone = k, mode = v$mode, position = v$position))
      }
      f
    })
    wps <- reactiveVal(list())
    plan <- reactiveVal(NULL)
    pre <- reactiveVal(NULL)
    msg <- reactiveVal(NULL)
    say <- function(r, ok_text = NULL) {
      if (isTRUE(r$ok)) { if (!is.null(ok_text)) showNotification(ok_text); msg(NULL) }
      else { showNotification(r$error, type = "error", duration = 8); msg(r$error) }
      r
    }

    status <- reactive({
      invalidateLater(500)
      if (!drone_running()) return(NULL)
      r <- drone_try("/status", timeout = 3)
      if (!isTRUE(r$ok)) return(list(.error = r$error))
      st <- r$value
      drone_relay(isolate(hub), st)
      for (f in unlist(st$saved)) if (file.exists(f)) drone_add_truth(isolate(hub), f)
      st
    })
    track <- reactive({
      invalidateLater(2000)
      st <- status()
      if (is.null(st) || !is.null(st$.error)) return(drone_rows_df(list()))
      r <- drone_try("/track?seconds=300", timeout = 3)
      if (isTRUE(r$ok)) drone_rows_df(r$value$rows) else drone_rows_df(list())
    })

    ensure <- function() {
      if (drone_running()) return(TRUE)
      r <- drone_start(am$cfg, hub$site)
      if (!isTRUE(r$ok)) { showNotification(r$error, type = "error", duration = 10); msg(r$error); return(FALSE) }
      apply_limits(); TRUE
    }
    limits <- function() {
      s <- hub$site
      nf <- list()
      if ("wings" %in% input$nofly) nf <- c(nf, lapply(s$wings, function(a) list(name = a$name, top_m = input$wing_h %||% 12,
                                                                                  points = lapply(seq_len(nrow(a$pts)), function(i) a$pts[i, ]))))
      if ("inside" %in% input$nofly) { w <- s$walls[[1]]; nf <- c(nf, list(list(name = "inside the perimeter", top_m = 1000, points = lapply(seq_len(nrow(w$pts)), function(i) w$pts[i, ])))) }
      list(launch_x = input$lx %||% 0, launch_y = input$ly %||% -125, launch_heading_deg = input$lh %||% 0, radius_m = input$radius %||% 150,
           ceiling_m = input$ceiling %||% 30, rc_full_ms = input$rcfull %||% 2, rtl_pct = input$rtl %||% 25, land_pct = input$landp %||% 12,
           reserve_pct = input$reserve %||% 30, no_fly = nf, speed_ms = input$speed %||% 2)
    }
    apply_limits <- function() say(drone_try("/config", limits()))
    observeEvent(input$apply, { if (ensure()) { apply_limits(); audit_log("drone_limits", hub$site$id, detail = jsonlite::toJSON(limits()[c("radius_m", "ceiling_m", "rtl_pct")], auto_unbox = TRUE)) } })

    observeEvent(input$connect, {
      if (!ensure()) return()
      body <- switch(input$kind,
        sim = { wd <- (input$wind_dir %||% 270) + 180; w <- input$wind %||% 0
                # wind blowing FROM wind_dir, in the drone's takeoff frame (x forward along the launch heading)
                a <- (wd - (input$lh %||% 0)) * pi / 180
                list(kind = "sim", sim_opts = list(wind_ms = c(w * cos(a), w * sin(a)), gust_ms = input$gust %||% 0)) },
        tello_ap = list(kind = "tello", ip = "192.168.10.1"),
        tello_sta = list(kind = "tello", ip = trimws(input$ip)))
      withProgress(message = "Connecting to the drone", value = 0.5, {
        r <- say(drone_try("/connect", body, timeout = 20), "Drone connected")
      })
      if (isTRUE(r$ok)) audit_log("drone_connect", input$kind, detail = body$ip %||% "simulator")
    })
    observeEvent(input$disconnect, say(drone_try("/disconnect", list()), "Disconnected"))
    observeEvent(input$stop_ctl, { r <- tryCatch({ drone_stop(); list(ok = TRUE) }, error = function(e) list(ok = FALSE, error = conditionMessage(e))); say(r, "Controller stopped") })

    observeEvent(input$add_drone, {
      if (!ensure()) return()
      r <- say(fleet_try("/fleet/add", list()), "Drone added")
      if (isTRUE(r$ok)) {
        ids <- names(r$value$drones)
        updateSelectInput(session, "drone", choices = setNames(ids, sprintf("Drone %s (%s)", sub("d", "", ids), ids)), selected = utils::tail(ids, 1))
        audit_log("drone_add", utils::tail(ids, 1))
      }
    })
    # switching drone loads that drone's own launch point and limits into the form, so "Apply limits" never moves
    # one drone onto another's pad
    observeEvent(input$drone, {
      pre(NULL); plan(NULL)
      r <- drone_try("/config", timeout = 3)
      if (isTRUE(r$ok)) { cf <- r$value
        updateNumericInput(session, "lx", value = cf$launch_x); updateNumericInput(session, "ly", value = cf$launch_y)
        updateNumericInput(session, "lh", value = cf$launch_heading_deg); updateNumericInput(session, "radius", value = cf$radius_m) }
    }, ignoreInit = TRUE)
    observeEvent(input$pair_plan, {
      if (!ensure()) return()
      fleet_try("/fleet/config", list(sep_min_m = input$sep_min %||% 8, sep_warn_m = max(15, 2 * (input$sep_min %||% 8))))
      body <- list(kind = input$pair_kind, alt = input$pair_alt, alt_step_m = input$pair_step, speed_ms = input$speed)
      if (input$pair_kind %in% c("pair_orbit", "pair_opposed")) body$radius_m <- input$pair_r
      if (input$pair_kind == "pair_trail" || (input$pair_delay %||% 0) > 0) body$delay_s <- input$pair_delay
      r <- fleet_try("/fleet/pair_plan", body, timeout = 40)
      if (isTRUE(r$ok)) { pair(r$value); audit_log("drone_pair_plan", input$pair_kind, detail = if (isTRUE(r$value$ok)) "ok" else paste(unlist(r$value$problems), collapse = "; ")) }
      else say(r)
    })
    output$pair_out <- renderUI({
      p <- pair(); f <- fleet()
      tagList(
        if (!is.null(p)) tagList(if (isTRUE(p$ok)) status_pill("Pair plan OK", "ok") else status_pill("Pair plan refused", "error"),
                                 lapply(unlist(p$problems), data_note, warn = TRUE),
                                 kv_table(list(Pattern = p$description, Heights = paste(sprintf("%s %.0f m", unlist(p$drones), unlist(p$alts)), collapse = ", "),
                                               `Closest approach (planned)` = sprintf("%.1f m (%.1f m across) at %.0f s", p$separation$min_3d_m, p$separation$min_h_m, p$separation$at_s %||% 0),
                                               Time = sprintf("%.0f s", p$duration_s)))),
        if (!is.null(f) && length(f$pairs)) kv_table(setNames(lapply(f$pairs, function(q) sprintf("%.1f m apart, %.1f m in height", q$h_m, q$v_m)),
                                                             vapply(f$pairs, function(q) paste(unlist(q$drones), collapse = " / "), ""))),
        if (!is.null(f$closest)) tags$p(class = "help-block", sprintf("Closest in flight so far: %.1f m (%s).", f$closest$d, paste(unlist(f$closest$drones), collapse = " / "))))
    })
    fact <- function(path, ok_text, body = list()) {
      r <- say(fleet_try(path, c(body, list(who = am$who())), timeout = 30), ok_text)
      audit_log(paste0("drone", gsub("/", "_", path)), hub$site$id, ok = isTRUE(r$ok), detail = if (isTRUE(r$ok)) "" else r$error)
      r
    }
    observeEvent(input$takeoff_all, fact("/fleet/takeoff_all", "Both drones taking off"))
    observeEvent(input$start_all, fact("/fleet/start_all", "Two-drone mission started"))
    observeEvent(input$resume_all, fact("/fleet/resume_all", "Resumed"))
    observeEvent(input$land_all, fact("/fleet/land_all", "Landing both"))
    observeEvent(input$estop_all, showModal(modalDialog(title = "Emergency stop, every drone", easyClose = TRUE,
      p(tags$b("The motors of EVERY connected drone stop at once and they fall."), " Use it only if a person is at risk or the drones are flying away."),
      footer = tagList(modalButton("Cancel"), actionButton(session$ns("estop_all_yes"), "ALL MOTORS OFF", class = "btn-danger")))))
    observeEvent(input$estop_all_yes, { removeModal(); fact("/fleet/emergency_all", "EMERGENCY STOP sent to every drone") })

    output$models <- renderTable(setNames(DRONE_MODELS, c("Model", "SDK", "Wi-Fi", "Mission pads", "Weight")), striped = TRUE, spacing = "xs")
    output$pattern_help <- renderUI({
      txt <- c(orbit = "A ring outside the wall: every camera sees the drone from the side.", crossing = "In over the wall to a yard, hover, and out: the staff-alert test.",
               radial = "Towards the centre and back on one bearing: detection range.", lawnmower = "Back and forth over the site: coverage.",
               ladder = "The same line at rising heights: elevation coverage.", figure8 = "Two loops near the launch point: tracker continuity.",
               waypoints = "Click the map to add points; the planner routes round the no-fly zones.")
      tags$p(class = "help-block", txt[[input$pattern %||% "orbit"]])
    })

    # map clicks: launch point or waypoints
    observeEvent(input$map_click, {
      s <- hub$site; p <- to_local(s$origin, input$map_click$lat, input$map_click$lng)
      if (isTRUE(input$pick_launch)) {
        updateNumericInput(session, "lx", value = round(p[[1]], 1)); updateNumericInput(session, "ly", value = round(p[[2]], 1))
        updateCheckboxInput(session, "pick_launch", value = FALSE)
        showNotification(sprintf("Launch point %.0f E, %.0f N: press Apply limits", p[[1]], p[[2]]))
      } else if (identical(input$pattern, "waypoints") && isTRUE(input$pick_wp)) {
        wps(c(wps(), list(c(round(p[[1]], 1), round(p[[2]], 1), input$alt %||% 15))))
      }
    })
    observeEvent(input$clear_wp, wps(list()))
    output$wp_list <- renderUI({ w <- wps(); if (!length(w)) return(tags$p("No waypoints yet."))
      tags$ol(lapply(w, function(x) tags$li(sprintf("%.0f E, %.0f N, %.0f m", x[1], x[2], x[3])))) })

    observeEvent(input$plan, {
      if (!ensure()) return()
      apply_limits()
      body <- list(kind = input$pattern, alt = input$alt, speed_ms = input$speed)
      if (input$hover > 0) body$hover_s <- setNames(as.list(rep(input$hover, 200)), as.character(0:199))
      body <- switch(input$pattern,
        orbit = c(body, offset_m = input$offset), figure8 = c(body, radius_m = input$f8r), lawnmower = c(body, spacing_m = input$spacing),
        radial = c(body, bearing_deg = input$rbrg, far_m = input$rfar, near_m = input$rnear),
        ladder = c(body, list(heights = as.numeric(strsplit(input$heights, "[, ]+")[[1]]))),
        waypoints = c(body, list(waypoints = wps())), body)
      if (identical(input$pattern, "waypoints") && !length(wps())) { showNotification("Add waypoints on the map first", type = "warning"); return() }
      r <- drone_try("/plan", body, timeout = 30)
      if (isTRUE(r$ok)) { plan(r$value); audit_log("drone_plan", input$pattern, detail = if (isTRUE(r$value$ok)) "ok" else paste(unlist(r$value$problems), collapse = "; ")) }
      else say(r)
    })
    output$plan_summary <- renderUI({
      p <- plan(); if (is.null(p)) return(NULL)
      s <- p$summary
      tagList(
        if (isTRUE(p$ok)) status_pill("Plan OK", "ok") else status_pill("Plan not flyable", "error"),
        lapply(unlist(p$problems), data_note, warn = TRUE), lapply(unlist(p$warnings), data_note),
        if (length(s)) kv_table(list(Length = sprintf("%.0f m", s$length_m), Time = sprintf("%.0f s (%.1f min)", s$duration_s, s$duration_s / 60),
                                     `Highest` = sprintf("%.0f m", s$max_alt_m), `Furthest from launch` = sprintf("%.0f m", s$max_range_m),
                                     Battery = sprintf("uses about %.0f %%, lands with %.0f %% (reserve %s %%)", s$battery_used_pct, s$battery_end_pct, s$reserve_pct),
                                     Speed = sprintf("%.1f m/s top", s$speed_ms))))
    })

    act <- function(path, ok_text, body = list()) {
      st <- isolate(status())
      r <- say(drone_try(path, c(body, list(who = am$who())), timeout = 25), ok_text)
      audit_log(paste0("drone", gsub("/", "_", path)), hub$site$id, ok = isTRUE(r$ok), detail = if (isTRUE(r$ok)) "" else r$error)
      r
    }
    observeEvent(input$preflight, { if (!ensure()) return(); r <- drone_try("/preflight", list()); if (isTRUE(r$ok)) pre(r$value) else say(r) })
    output$preflight_out <- renderUI({
      p <- pre(); if (is.null(p)) return(NULL)
      tagList(if (isTRUE(p$ok)) status_pill("Ready to take off", "ok") else status_pill("Not ready", "error"),
              tags$table(class = "ag-kv", lapply(p$checks, function(c) tags$tr(tags$th(c$item), tags$td(status_pill(if (isTRUE(c$ok)) "ok" else "no", if (isTRUE(c$ok)) "ok" else "warn"), " ", c$detail)))))
    })
    observeEvent(input$takeoff, { r <- drone_try("/preflight", list()); if (isTRUE(r$ok)) pre(r$value); act("/takeoff", "Taking off") })
    observeEvent(input$start, act("/mission/start", "Mission started"))
    observeEvent(input$pause, act("/mission/pause", "Holding"))
    observeEvent(input$resume, act("/mission/resume", "Resumed"))
    observeEvent(input$rtl_btn, act("/rtl", "Returning to the launch point"))
    observeEvent(input$land, act("/land", "Landing"))
    observeEvent(input$estop, showModal(modalDialog(title = "Emergency stop", easyClose = TRUE,
      p(tags$b("The motors stop at once and the drone falls."), " Use it only if a person is at risk or the drone is flying away. To bring it down normally, press Land."),
      footer = tagList(modalButton("Cancel"), actionButton(session$ns("estop_yes"), "MOTORS OFF", class = "btn-danger")))))
    observeEvent(input$estop_yes, { removeModal(); act("/emergency", "EMERGENCY STOP sent") })
    observeEvent(input$sticks, {
      if (!isTRUE(input$manual)) return()
      s <- input$sticks
      drone_try("/manual", list(lr = s$lr, fb = s$fb, ud = s$ud, yaw = s$yaw), timeout = 2)
    }, ignoreInit = TRUE)
    observeEvent(input$manual, if (isTRUE(input$manual)) {
      st <- status()
      if (is.null(st) || !(st$mode %in% c("hover", "manual"))) {
        showNotification("Manual control takes over when the drone is holding (press Hold first)", type = "warning")
        updateCheckboxInput(session, "manual", value = FALSE)
      } else audit_log("drone_manual", hub$site$id, detail = "take over")
    })
    observeEvent(input$jog, act("/jog", "Step done", list(direction = input$jog_dir, cm = input$jog_cm)))

    output$kpis <- renderUI({
      st <- status()
      if (is.null(st)) return(kpi_row(kpi_card("Controller", "Stopped", "press Connect", "power-off", "idle")))
      if (!is.null(st$.error)) return(kpi_row(kpi_card("Controller", "Error", st$.error, "exclamation-triangle", "error")))
      sst <- st$state %||% list(); p <- st$position %||% list()
      tone <- switch(st$mode, emergency = "error", mission = "brand", rtl = "warn", landing = "warn", hover = "ok", manual = "warn", "idle")
      kpi_row(kpi_card("Drone", st$mode, paste0(st$drone %||% "d1", " · ", if (identical(st$kind, "sim")) "SIMULATOR" else (st$sdk %||% "")), "paper-plane", tone),
              kpi_card("Battery", if (is.null(sst$bat)) "-" else sprintf("%d %%", sst$bat), NULL, "battery-half", if (!is.null(sst$bat) && sst$bat <= 25) "error" else "ok"),
              kpi_card("Height", sprintf("%.1f m", p$alt %||% 0), sprintf("%.1f m/s", p$speed %||% 0), "arrows-alt-v", "brand"),
              kpi_card("Position", sprintf("%.0f E, %.0f N", p$x %||% 0, p$y %||% 0), sprintf("+/- %.1f m (dead reckoning)", p$sigma_m %||% 0), "crosshairs", "brand"),
              kpi_card("Mission", if (is.null(st$mission$progress)) "-" else sprintf("%.0f %%", st$mission$progress),
                       if (is.null(st$mission$cross_track)) st$mission$pattern %||% "" else sprintf("%.1f m off the path", st$mission$cross_track), "route", "brand"),
              kpi_card("Link", if (is.null(st$state_age_s)) "-" else sprintf("%.1f s", st$state_age_s), "since the drone's last state", "wifi",
                       if (!is.null(st$state_age_s) && st$state_age_s < 1) "ok" else "warn"))
    })
    output$banner <- renderUI({
      st <- status(); m <- msg()
      tagList(if (!is.null(m)) data_note(m, warn = TRUE),
              hw_note("hw_drones", live = !is.null(st) && !identical(st$kind, "sim")),
              if (!is.null(st) && identical(st$kind, "sim")) data_note("SIMULATOR: the drone is simulated. Its position is passed to the demo hub, or to a Jetson running in simulate mode, so the detection chain sees it."),
              if (!is.null(st) && identical(st$mode, "emergency")) data_note("Emergency stop: motors are off. Recover the drone, then Disconnect and Connect again.", warn = TRUE))
    })
    output$conn_note <- renderUI({
      st <- status()
      if (is.null(st)) return(tags$p(class = "help-block", "Connect starts the drone controller on this computer (Python, port chosen at random, local only)."))
      if (!is.null(st$sdk)) tags$p(class = "help-block", sprintf("Connected: %s, SDK %s.", if (identical(st$kind, "sim")) "simulator" else "Tello", st$sdk))
    })

    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 17) })
    observe({
      s <- hub$site; req(s)
      tr <- track(); p <- plan(); st <- isolate(status())
      g <- site_geo(s, input$lx %||% 0, input$ly %||% -125)
      m <- leafletProxy("map") |> leaflet::clearGroup("Drone") |>
        leaflet::addCircles(g$lon, g$lat, radius = input$radius %||% 150, color = TONES$plan, fill = FALSE, dashArray = "6,6", group = "Drone",
                            label = "Geofence") |>
        leaflet::addCircleMarkers(g$lon, g$lat, radius = 7, color = "#000", fillColor = "#F1C40F", fillOpacity = 1, group = "Drone", label = "Launch point")
      if (!is.null(p) && length(p$geo)) {
        ll <- do.call(rbind, lapply(p$geo, unlist))
        m <- m |> leaflet::addPolylines(ll[, 2], ll[, 1], color = if (isTRUE(p$ok)) "#1F618D" else "#C0392B", weight = 3, dashArray = "4,4", group = "Drone", label = "Planned path")
      }
      w <- wps()
      if (length(w) && identical(isolate(input$pattern), "waypoints")) {
        gw <- lapply(w, function(x) site_geo(s, x[1], x[2]))
        m <- m |> leaflet::addCircleMarkers(vapply(gw, `[[`, 0, "lon"), vapply(gw, `[[`, 0, "lat"), radius = 5, color = "#8E44AD", group = "Drone",
                                            label = paste("Waypoint", seq_along(w)))
      }
      if (nrow(tr)) m <- m |> leaflet::addPolylines(tr$lon, tr$lat, color = "#E67E22", weight = 3, group = "Drone", label = "Drone (its own position)")
      if (!is.null(st$position$lat)) m <- m |> leaflet::addCircleMarkers(st$position$lon, st$position$lat, radius = 8, color = "#000", fillColor = "#E67E22",
                                                                          fillOpacity = 1, group = "Drone", label = sprintf("Test drone %.0f m", st$position$alt))
      f <- isolate(fleet())
      for (k in setdiff(names(f$drones %||% list()), isolate(input$drone) %||% "d1")) {
        v <- f$drones[[k]]
        if (!is.null(v$position$lat) && v$mode != "disconnected")
          m <- m |> leaflet::addCircleMarkers(v$position$lon, v$position$lat, radius = 8, color = "#000", fillColor = "#8E44AD", fillOpacity = 1,
                                              group = "Drone", label = sprintf("Test drone %s %.0f m (%s)", k, v$position$alt %||% 0, v$mode))
      }
      if (!is.null(st$sim_truth)) { gt <- site_geo(s, st$sim_truth$x, st$sim_truth$y)
        m <- m |> leaflet::addCircleMarkers(gt$lon, gt$lat, radius = 4, color = "#555", fillOpacity = 0.6, group = "Drone", label = "Simulator truth") }
      if (isTRUE(input$show_tracks)) {
        t <- hub$tracks()
        if (nrow(t)) m <- m |> leaflet::addCircleMarkers(t$lon, t$lat, radius = 6, color = ifelse(t$cls %in% DRONE_CLASSES, "#C0392B", "#1E9E62"), fillOpacity = 0.3,
                                                         group = "Drone", label = sprintf("System track %s (%s %.0f%%)", t$id, t$cls, 100 * t$confidence))
      }
      m
    })
    output$map_note <- renderUI(data_note("Orange: the drone's own position (dead reckoning, +/- shown above). Red / green circles: the system's tracks. A Tello has no GPS: for a precise truth use mission pads (EDU / TT) at known points, or fix the position over the launch point."))
    output$telemetry <- renderPlotly({
      tr <- track(); req(nrow(tr) > 1)
      plotly::plot_ly(tr, x = ~time) |> plotly::add_lines(y = ~alt, name = "Height (m)") |> plotly::add_lines(y = ~speed, name = "Speed (m/s)") |>
        plotly::add_lines(y = ~battery, name = "Battery (%)", yaxis = "y2") |>
        plotly::layout(yaxis2 = list(overlaying = "y", side = "right", range = c(0, 100), title = "%"), yaxis = list(title = ""), xaxis = list(title = ""),
                       legend = list(orientation = "h"), margin = list(t = 10)) |> plotly::config(displaylogo = FALSE)
    })
    output$events <- renderDT({
      st <- status(); ev <- st$events; req(length(ev))
      datatable(data.frame(Time = substr(vapply(ev, `[[`, "", "time"), 12, 19), Level = vapply(ev, `[[`, "", "level"), Event = vapply(ev, `[[`, "", "text")),
                rownames = FALSE, options = list(dom = "t", pageLength = 12, order = list(list(0, "desc")), scrollY = "260px", paging = FALSE)) |>
        DT::formatStyle("Level", color = DT::styleEqual(c("info", "warn", "error"), c("#5B6B7A", "#D68910", "#C0392B")))
    })
  })
}
