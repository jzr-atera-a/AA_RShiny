# modules/jetson_link.R -- Jetson · Live > Connect
# Finds the AeraGuard Jetson node on the same Wi-Fi (its UDP beacon and a scan of port 8444), shows its certificate
# fingerprint to compare with the one printed on the Jetson, pins it and connects the console's live feed to it.
# The token is never sent during discovery and never written to disk (it comes from AERAGUARD_HUB_TOKEN or is typed
# here for this session). Address and pin are remembered in the console's records (data/store).

jetson_link_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("status")),
    fluidRow(
      column(7,
        section_box("1. Find the Jetson on this Wi-Fi", icon_name = "wifi",
          p("The console and the Jetson must be on the same network. The search listens for the Jetson's beacon and checks port 8444 on this computer's network; it sends no token."),
          fluidRow(column(4, numericInput(ns("port"), "Hub port", JETSON_PORT, 1, 65535)),
                   column(4, textInput(ns("subnet"), "Network to scan (optional)", placeholder = "192.168.1.0/24")),
                   column(4, br(), actionButton(ns("find"), "Find Jetsons", class = "btn-primary", icon = icon("search")))),
          DTOutput(ns("found")), uiOutput(ns("find_note"))),
        section_box("2. Check and trust its certificate", icon_name = "certificate",
          fluidRow(column(6, textInput(ns("host"), "Jetson address (IP or name)", placeholder = "192.168.1.50")),
                   column(3, br(), actionButton(ns("check"), "Check", icon = icon("stethoscope"))),
                   column(3, br(), checkboxInput(ns("plain"), "No TLS (lab only)", FALSE))),
          uiOutput(ns("probe")),
          passwordInput(ns("token"), "Hub token (same as AERAGUARD_HUB_TOKEN on the Jetson)", width = "100%"),
          checkboxInput(ns("fp_ok"), "I compared the fingerprint with the one the Jetson printed (make_cert.sh or `python3 -m aeraguard_node fingerprint`) and they match", FALSE),
          actionButton(ns("connect"), "Trust, pin and connect", class = "btn-success", icon = icon("link")),
          actionButton(ns("demo"), "Back to the demo hub", icon = icon("flask")),
          uiOutput(ns("saved")))),
      column(5,
        section_box("The connected Jetson", icon_name = "microchip", uiOutput(ns("node"))),
        section_box("Site geometry: console against Jetson", icon_name = "drafting-compass",
          uiOutput(ns("site_msg")), DTOutput(ns("site_diff")),
          actionButton(ns("adopt"), "Use the Jetson's sensor layout in this session", icon = icon("exchange-alt")),
          downloadButton(ns("dl_site"), "Download the console's site file (for the Jetson's sites/ folder)")))))
}

jetson_link_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    found <- reactiveVal(NULL); probe <- reactiveVal(NULL)
    saved <- reactiveVal(store_read("jetson_link", NULL))

    observe({
      c0 <- am$cfg
      if (nzchar(c0$hub_token %||% "")) updateTextInput(session, "token", value = c0$hub_token)
      s <- isolate(saved())
      if (!is.null(s$host)) { updateTextInput(session, "host", value = s$host); updateNumericInput(session, "port", value = s$port %||% JETSON_PORT) }
    })

    output$status <- renderUI({
      hub_tick(am)
      live <- identical(hub$mode, "live"); up <- identical(hub$link, "up")
      tm <- hub$timing
      kpi_row(kpi_card("Console feed", if (live) "Live" else "Demo", if (live) hub$settings$hub_url else "simulated drones, no Jetson", "satellite-dish", if (live && up) "ok" else if (live) "error" else "warn"),
              kpi_card("Link", hub$link, hub$link_message, "plug", if (up) "ok" else "warn"),
              kpi_card("Round trip", if (length(tm$rtt_ms)) sprintf("%.0f ms", stats::median(tm$rtt_ms)) else "-", "ping over the Wi-Fi (median)", "exchange-alt",
                       if (length(tm$rtt_ms) && stats::median(tm$rtt_ms) < 100) "ok" else "brand"),
              kpi_card("Certificate", if (nzchar(hub_pin(hub$settings))) "Pinned" else "Not pinned", if (!is.null(hub$cert)) hub$cert$detail else "", "lock",
                       if (nzchar(hub_pin(hub$settings)) && isTRUE(hub$cert$ok %||% TRUE)) "ok" else "warn"))
    })

    observeEvent(input$find, {
      withProgress(message = "Looking for Jetsons on the network", value = 0.3, {
        d <- jetson_discover(am$cfg, port = input$port, seconds = 4, subnet = trimws(input$subnet))
      })
      if (!isTRUE(d$ok)) showNotification(d$error, type = "error")
      audit_log("jetson_discover", sprintf("%d found", length(d$nodes %||% list())))
      found(d)
    })
    output$found <- renderDT({
      d <- found(); req(d)
      datatable(jetson_nodes_df(d), selection = "single", rownames = FALSE, options = list(dom = "t", pageLength = 20, scrollX = TRUE))
    })
    output$find_note <- renderUI({
      d <- found(); req(d)
      n <- length(d$nodes %||% list())
      tagList(data_note(sprintf("%d found (%d addresses checked on %s). Click a row to use it.", n, d$hosts_checked %||% 0,
                                paste(unlist(d$subnets %||% list("-")), collapse = ", ")), warn = n == 0),
              lapply(unlist(d$notes %||% list()), data_note, warn = TRUE),
              lapply(Filter(function(x) !is.null(x$warning), d$nodes %||% list()), function(x) data_note(paste(x$ip, x$warning), warn = TRUE)),
              if (n == 0) data_note("Nothing found: is the Jetson on and on this Wi-Fi? Some access points isolate clients (\"AP isolation\" / guest networks); then type its IP address below."))
    })
    observeEvent(input$found_rows_selected, {
      d <- found(); i <- input$found_rows_selected; req(d, i)
      n <- d$nodes[[i]]
      updateTextInput(session, "host", value = n$ip); updateNumericInput(session, "port", value = n$port)
      probe(NULL)
    })

    observeEvent(input$check, {
      h <- trimws(input$host); req(nzchar(h))
      if (isTRUE(input$plain)) { probe(list(plain = TRUE, url = jetson_live_url(h, input$port, FALSE))); return() }
      probe(jetson_probe(h, input$port))
    })
    output$probe <- renderUI({
      p <- probe(); req(p)
      if (isTRUE(p$plain)) return(data_note("No TLS: the token and everything else cross the Wi-Fi in clear. Use only on a closed lab network, never at a prison.", warn = TRUE))
      if (!nzchar(p$cert$fingerprint %||% "")) return(data_note(paste("No TLS certificate from that address:", p$cert$detail), warn = TRUE))
      tagList(kv_table(list(`Certificate SHA-256` = tags$code(fp_groups(p$cert$fingerprint)),
                            `Days left` = p$cert$days_left %||% "-",
                            `AeraGuard node` = if (p$aeraguard) "Yes (asks for the token)" else sprintf("Not recognised (HTTP %s)", p$health_code %||% "-"))),
              if (!p$aeraguard) data_note("This address does not answer like an AeraGuard Jetson node.", warn = TRUE))
    })

    do_connect <- function(url, token, pin) {
      c0 <- am$cfg
      c0$demo_mode <- FALSE; c0$hub_url <- url; c0$hub_token <- token; c0$hub_cert_sha256 <- pin
      am$cfg <- c0
      for (k in c("demo_mode", "hub_url", "hub_token", "hub_cert_sha256")) hub$settings[[k]] <- c0[[k]]
      jetson_forget_pins()
      am$reload_site(c0$site_id)
    }
    observeEvent(input$connect, {
      h <- trimws(input$host); tok <- trimws(input$token)
      if (!nzchar(h)) { showNotification("Type or pick the Jetson's address first", type = "warning"); return() }
      if (!nzchar(tok)) { showNotification("The hub token is needed (AERAGUARD_HUB_TOKEN on the Jetson)", type = "warning"); return() }
      if (isTRUE(input$plain)) { do_connect(jetson_live_url(h, input$port, FALSE), tok, ""); return() }
      p <- probe()
      if (is.null(p) || !identical(p$url, jetson_live_url(h, input$port, TRUE))) { p <- jetson_probe(h, input$port); probe(p) }
      if (!nzchar(p$cert$fingerprint %||% "")) { showNotification("No certificate from the Jetson: check the address", type = "error"); return() }
      if (!isTRUE(input$fp_ok)) { showNotification("Compare the fingerprint with the Jetson's and tick the box first", type = "warning"); return() }
      do_connect(p$url, tok, p$cert$fingerprint)
      s <- list(host = h, port = input$port, pin = p$cert$fingerprint, saved_at = format(Sys.time(), "%Y-%m-%d %H:%M"))
      store_write("jetson_link", s); saved(s)
      audit_log("jetson_connect", h, detail = paste("pinned", fp_short(p$cert$fingerprint)))
      showNotification(sprintf("Connecting to the Jetson at %s", h))
    })
    observeEvent(input$demo, {
      c0 <- am$cfg; c0$demo_mode <- TRUE; am$cfg <- c0; hub$settings$demo_mode <- TRUE; am$reload_site(c0$site_id)
      showNotification("Back on the demo hub")
    })
    output$saved <- renderUI({
      s <- saved(); if (is.null(s)) return(NULL)
      data_note(sprintf("Remembered: %s:%s, pinned %s (saved %s). The token is not stored: set AERAGUARD_HUB_TOKEN before starting the console, or type it above.",
                        s$host, s$port %||% JETSON_PORT, fp_short(s$pin), s$saved_at %||% ""))
    })

    health <- reactive({
      hub_tick(am); invalidateLater(5000)
      if (!jetson_connected(hub)) return(NULL)
      jetson_try(hub$settings, "/health", cache_s = 2)
    })
    output$node <- renderUI({
      h <- health()
      if (is.null(h)) return(data_note("Not connected to a Jetson. The console shows the demo hub until you connect."))
      if (!isTRUE(h$ok)) return(data_note(paste("Connected to the live feed, but the Jetson's /health did not answer:", h$error), warn = TRUE))
      v <- h$value
      tagList(if (identical(v$mode, "simulate")) data_note("The Jetson runs in SIMULATE mode: tracks are simulated drones and birds, not camera detections.", warn = TRUE),
        kv_table(list(Name = v$name, Version = v$version, Board = sprintf("%s (%s profile)", v$jetson$model %||% "-", v$board),
                      `L4T / JetPack` = v$jetson$l4t %||% "-", Mode = v$mode, Site = v$site, Status = status_pill(v$status, if (identical(v$status, "ok")) "ok" else "warn"),
                      Uptime = fmt_duration(v$uptime_s), `Clients on the hub` = v$clients, `Evidence items` = v$evidence_items,
                      Sensors = paste(sprintf("%s: %s", names(v$health), vapply(v$health, function(x) x$status %||% "-", "")), collapse = "; "))))
    })

    site_cmp <- reactive({
      h <- health(); req(h, isTRUE(h$ok)); s <- hub$site; req(s)
      r <- jetson_try(hub$settings, "/api/site", cache_s = 30); req(isTRUE(r$ok))
      jetson_site_diff(s, r$value)
    })
    output$site_msg <- renderUI({
      hub_tick(am)
      if (!jetson_connected(hub)) return(data_note("Connect to a Jetson to compare its site file with the console's."))
      d <- site_cmp(); data_note(d$message, warn = !d$ok)
    })
    output$site_diff <- renderDT({ d <- site_cmp(); req(d$rows)
      datatable(d$rows, rownames = FALSE, options = list(dom = "t", pageLength = 30, scrollX = TRUE)) |> DT::formatStyle("Match", color = DT::styleEqual(c("Yes", "NO"), c("#1E9E62", "#C0392B"))) })
    observeEvent(input$adopt, {
      d <- tryCatch(site_cmp(), error = function(e) NULL)
      if (is.null(d) || is.null(d$site)) { showNotification("Connect to a Jetson first", type = "warning"); return() }
      hub$site$sensors <- d$site$sensors; hub$bump()
      audit_log("jetson_adopt_layout", hub$site$id)
      showNotification("The console now uses the Jetson's sensor positions (this session only; save them in the Siting planner to keep them).")
    })
    output$dl_site <- downloadHandler(filename = function() paste0(hub$site$id %||% "site", ".json"),
      content = function(f) {
        p <- file.path("sites", paste0(hub$site$id, ".json"))
        if (file.exists(p)) file.copy(p, f) else writeLines("{}", f)
      })
  })
}
