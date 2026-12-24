# modules/live_status.R -- Overview > Live status
# Hub link, the feed level and why, node health and today's counts.

live_status_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    fluidRow(column(6, section_box("Feed", icon_name = "stream", uiOutput(ns("feed")), plotlyOutput(ns("levels"), height = 220))),
             column(6, section_box("Node health", icon_name = "heartbeat", DTOutput(ns("health"))))),
    section_box("Milestones", icon_name = "flag", DTOutput(ns("milestones"))))
}

live_status_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    level_hist <- reactiveVal(data.frame(t = numeric(), level = integer()))
    observe({ hub_tick(am); h <- isolate(level_hist()); now <- as.numeric(Sys.time())
      # 1.9.1: a point when the level changes or every 5 s (it redrew the chart every tick)
      if (!nrow(h) || h$level[nrow(h)] != hub$level || now - h$t[nrow(h)] >= 5)
        level_hist(utils::tail(rbind(h, data.frame(t = now, level = hub$level)), 600)) })
    output$kpis <- renderUI({
      hub_tick(am)
      kpi_row(kpi_card("Hub", if (hub$mode == "demo") "Demo" else hub$link, hub$link_message, "server", if (hub$link == "up") "ok" else "error"),
              kpi_card("Feed level", hub$level, sprintf("every %.1f s: %s", interval_for_level(hub$level), LEVEL_REASONS[hub$level]), "tachometer-alt", "brand"),
              kpi_card("Tracks", nrow(hub$tracks()), sprintf("%d drone, %d bird", sum(hub$tracks()$cls %in% DRONE_CLASSES), sum(hub$tracks()$cls == "bird")), "crosshairs"),
              kpi_card("Evidence items", length(hub$evidence), "hash-chained", "shield-alt"))
    })
    output$feed <- renderUI({ hub_tick(am); kv_table(list(Mode = if (hub$mode == "demo") "Demo hub (simulated)" else "Live hub",
      Site = hub$site$name %||% "-", `Last snapshot` = fmt_time(hub$snapshot$hub_time), `Snapshot number` = hub$snapshot$seq %||% "-",
      `Fixed level` = if (is.null(hub$settings$fixed_level)) "auto" else hub$settings$fixed_level)) })
    output$levels <- renderPlotly({
      h <- level_hist(); req(nrow(h) > 1)
      plot_ly(h, x = ~as.POSIXct(t, origin = "1970-01-01"), y = ~level, type = "scatter", mode = "lines", line = list(shape = "hv", color = TONES$overview)) |>
        layout(yaxis = list(title = "Level (1 = fastest)", autorange = "reversed", dtick = 1), xaxis = list(title = ""), margin = list(t = 10))
    })
    health_df <- changes({
      hub_tick(am); h <- hub$snapshot$health; s <- hub$site; req(s)
      data.frame(Node = s$sensors$name, Type = s$sensors$type,
        Status = vapply(s$sensors$id, function(i) h[[i]]$status %||% "no report", ""),
        `Temp (C)` = vapply(s$sensors$id, function(i) round(as.numeric(h[[i]]$temp_c %||% NA), 1), 0),
        Tamper = vapply(s$sensors$id, function(i) if (isTRUE(h[[i]]$tamper)) "TAMPER" else "", ""), check.names = FALSE)
    })
    output$health <- renderDT({ df <- health_df(); req(df); datatable(df, rownames = FALSE, options = list(dom = "t")) })
    output$milestones <- renderDT({
      df <- MILESTONES; df$days <- as.integer(df$due - Sys.Date())
      datatable(data.frame(Milestone = df$id, Deliverable = df$title, Due = format(df$due, "%d %b %Y"), Payment = df$payment, `Days left` = df$days, check.names = FALSE),
                rownames = FALSE, options = list(dom = "t"))
    })
  })
}
