# R/utils_home.R
# Overview page (milestones and group cards), the header status and the
# staff-alert banner shown on every page.

alert_banner_server <- function(input, output, session, am) {
  hub <- am$hub
  last_seen <- reactiveVal(hub$alert_version)

  # New alert: beep and notify (once per browser session per alert).
  observeEvent(am$alert_version, {
    if (am$alert_version > last_seen() && nrow(hub$alerts) > 0) {
      a <- hub$alerts[1, ]
      session$sendCustomMessage("ag_alert", list(id = a$id, text = a$text, sound = isTRUE(am$cfg$alert_sound), notify = !identical(am$cfg$alert_notify, FALSE)))
    }
    last_seen(am$alert_version)
  }, ignoreInit = TRUE)

  # 1.9.1: redrawn only when the open alerts change (it redrew every tick before).
  banner_key <- reactiveVal("")
  observe({
    hub_tick(am); am$alert_version
    open <- hub$alerts[is.na(hub$alerts$ack_at), , drop = FALSE]
    k <- if (nrow(open)) paste(nrow(open), open$id[1], hub$mode) else ""
    if (!identical(k, isolate(banner_key()))) banner_key(k)
  })
  output$ag_alert_banner <- renderUI({
    banner_key(); if (identical(am$cfg$alert_banner, FALSE)) return(NULL)
    open <- isolate(hub$alerts[is.na(hub$alerts$ack_at), , drop = FALSE])
    if (nrow(open) == 0) return(NULL)
    a <- open[1, ]
    div(class = "ag-alert-banner",
        icon("exclamation-triangle", class = "fa-2x"),
        div(class = "ag-alert-text", a$text,
            div(style = "font-size:12px;font-weight:400;", sprintf("%s · track %s · %s · %d unacknowledged%s",
                a$id, a$track, fmt_time(a$sent_at), nrow(open), if (hub$mode == "demo") " · DEMO" else ""))),
        # 1.9.1: plain buttons that send the alert id with every click. The old actionButton was redrawn with the
        # banner, which reset its count, so after the first click the server saw no change and nothing happened.
        div(class = "ag-alert-actions",
          tags$button(type = "button", class = "btn btn-default ag-ack-btn",
                      onclick = sprintf("Shiny.setInputValue('ag_ack_click', {id: '%s', all: false, n: Date.now()}, {priority: 'event'})", a$id),
                      icon("check"), " Acknowledge"),
          if (nrow(open) > 1) tags$button(type = "button", class = "btn btn-default ag-ack-btn",
                      onclick = "Shiny.setInputValue('ag_ack_click', {id: '', all: true, n: Date.now()}, {priority: 'event'})",
                      icon("check-double"), sprintf(" Acknowledge all %d", nrow(open)))))
  })

  observeEvent(input$ag_ack_click, {
    x <- input$ag_ack_click
    open <- hub$alerts[is.na(hub$alerts$ack_at), , drop = FALSE]
    ids <- if (isTRUE(x$all)) open$id else intersect(x$id %||% "", open$id)
    if (!length(ids) && nrow(open)) ids <- open$id[1]
    for (id in ids) hub$acknowledge(id, am$who())
    banner_key(paste(banner_key(), "ack", length(ids)))
    if (length(ids) > 1) showNotification(sprintf("%d alerts acknowledged", length(ids)), duration = 4)
  })

  head_key <- reactiveVal("")
  observe({ hub_tick(am); k <- paste(hub$link, hub$mode, hub$level); if (!identical(k, isolate(head_key()))) head_key(k) })
  output$ag_header_status <- renderUI({
    head_key()
    tone <- switch(hub$link, up = "#1E9E62", connecting = "#D68910", "#C0392B")
    tags$span(style = paste0("color:", tone, ";font-weight:700;"),
              icon("circle"), sprintf(" %s · level %d (%.1f s)", if (hub$mode == "demo") "DEMO hub" else paste("Hub", hub$link),
                                       hub$level, interval_for_level(hub$level)))
  })
}

suite_home_server <- function(input, output, session, am, module_loader) {
  hub <- am$hub
  for (m in module_loader$get_enabled_modules()) {
    local({
      id <- m$manifest$id
      observeEvent(input[[paste0("home_nav__", id)]], am$navigate(id), ignoreInit = TRUE)
    })
  }

  output$home_kpis <- renderUI({
    hub_tick(am)
    k <- kit_summary(am$plan$items)
    next_ms <- MILESTONES[MILESTONES$due >= Sys.Date(), ][1, ]
    kpi_row(
      kpi_card("Next milestone", if (is.na(next_ms$id)) "Done" else next_ms$id,
               if (is.na(next_ms$id)) "all milestones past" else sprintf("%s, %s (%s)", format(next_ms$due, "%d %b"), next_ms$payment,
                                                                      paste(as.integer(next_ms$due - Sys.Date()), "days")), "flag", "brand"),
      kpi_card("Tracks now", nrow(hub$tracks()), sprintf("level %d, every %.1f s", hub$level, interval_for_level(hub$level)), "broadcast-tower",
               if (nrow(hub$tracks()) > 0) "warn" else "neutral"),
      kpi_card("Alerts", nrow(hub$alerts), sprintf("%d unacknowledged", hub$unacknowledged()), "bell", if (hub$unacknowledged() > 0) "error" else "ok"),
      kpi_card("Trial kit", gbp(k$materials_gbp), sprintf("of %s materials; %d transmitters", gbp(materials_budget()), length(k$rf_emitters)), "boxes",
               if (k$over_budget) "error" else "ok"))
  })

  body <- function(text) p(class = "suite-group-body", text)
  output$home_status_overview <- renderUI({ hub_tick(am); if (hub$link == "up") status_pill(if (hub$mode == "demo") "Demo" else "Live", if (hub$mode == "demo") "warn" else "ok") else status_pill(hub$link, "error") })
  output$home_body_overview <- renderUI({ hub_tick(am); body(hub$link_message) })
  output$home_status_plan <- renderUI({ k <- kit_summary(am$plan$items); if (k$over_budget) status_pill("Over budget", "error") else status_pill("Planning", "brand") })
  output$home_body_plan <- renderUI({
    k <- kit_summary(am$plan$items); cfg <- am$plan$config
    body(sprintf("%s, %s. %d sensor positions, %d masts, about %.0f W, %s.", cfg$facility, cfg$test_window, as.integer(k$sensor_positions),
                 as.integer(k$masts), k$typical_power_w, if (length(k$rf_emitters) == 0) "no transmitters, no Ofcom licence" else "transmitters to declare"))
  })
  ms_card <- function(id) {
    ms <- MILESTONES[MILESTONES$id == id, ]
    list(status = renderUI({
      d <- as.integer(ms$due - Sys.Date())
      if (d < 0) status_pill("Due date passed", "idle") else status_pill(sprintf("%d days", d), if (d <= 7) "warn" else "idle")
    }), body = renderUI(body(sprintf("%s. Due %s, %s.", ms$title, format(ms$due, "%d %B %Y"), ms$payment))))
  }
  for (g in c("m1", "m2", "m3", "m4")) local({
    gg <- g
    c0 <- ms_card(toupper(gg))
    output[[paste0("home_status_", gg)]] <- c0$status
    output[[paste0("home_body_", gg)]] <- c0$body
  })
  output$home_status_connections <- renderUI(status_pill(if (has_bigquery()) "BigQuery ready" else "Local only", if (has_bigquery()) "ok" else "idle"))
  output$home_body_connections <- renderUI(body(sprintf("Hub: %s. Google: %s. Records kept in the console's data folder.",
                                                        am$cfg$hub_url, if (nzchar(am$cfg$google$project)) am$cfg$google$project else "not set")))
}
