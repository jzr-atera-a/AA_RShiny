# R/utils_ui.R
# Shared presentation pieces: page headers, KPI cards, status pills and the
# Overview (home) dashboard.

suite_page_header <- function(title, subtitle, group_label, colour, icon_name) {
  div(class = "suite-page-header", style = paste0("--group-colour:", colour, ";"),
      div(class = "suite-page-icon", icon(icon_name)),
      div(class = "suite-page-text",
          div(class = "suite-page-group", group_label),
          h2(title),
          if (nzchar(subtitle %||% "")) p(subtitle)))
}

kpi_card <- function(label, value, sub = NULL, icon_name = "circle", tone = "neutral") {
  div(class = paste("suite-kpi", paste0("tone-", tone)),
      div(class = "suite-kpi-icon", icon(icon_name)),
      div(class = "suite-kpi-body",
          div(class = "suite-kpi-value", value),
          div(class = "suite-kpi-label", label),
          if (!is.null(sub)) div(class = "suite-kpi-sub", sub)))
}

status_pill <- function(text, tone = c("ok", "warn", "error", "idle")) {
  tone <- match.arg(tone)
  span(class = paste("suite-pill", paste0("pill-", tone)), text)
}

suite_home_ui <- function(groups, modules, info) {
  cards <- lapply(groups, function(g) {
    members <- Filter(function(m) identical(m$manifest$group, g$id), modules)
    if (length(members) == 0) return(NULL)
    column(width = 6, class = "col-lg-4",
      div(class = "suite-group-card", style = paste0("--group-colour:", g$colour, ";"),
        div(class = "suite-group-card-head",
            span(class = "suite-group-card-icon", icon(g$icon)),
            h4(g$label),
            uiOutput(paste0("home_status_", g$id), inline = TRUE)),
        uiOutput(paste0("home_body_", g$id)),
        div(class = "suite-group-steps",
            lapply(seq_along(members), function(i) {
              m <- members[[i]]
              actionLink(paste0("home_nav__", m$manifest$id),
                         label = tagList(span(class = "step-n", i), m$manifest$name),
                         class = "suite-step")
            }))))
  })
  tagList(
    div(class = "suite-hero",
        div(class = "suite-hero-text",
            h1(info$name),
            p(info$description),
            p(class = "suite-hero-meta", info$project %||% "", HTML("&middot;"), paste("Version", info$version))),
        uiOutput("home_kpis")),
    fluidRow(Filter(Negate(is.null), cards))
  )
}

suite_home_server <- function(input, output, session, api_manager, module_loader) {
  # Navigation links on the group cards.
  for (m in module_loader$get_enabled_modules()) {
    local({
      id <- m$manifest$id
      observeEvent(input[[paste0("home_nav__", id)]], api_manager$navigate(id), ignoreInit = TRUE)
    })
  }

  store_counts <- reactive({
    invalidateLater(15000)
    list(cav = length(list_published_scenarios()),
         sim = length(list_sim_scenarios()),
         ev = length(list_ev_routes()))
  })

  output$home_kpis <- renderUI({
    sc <- store_counts()
    plan <- api_manager$ev_plan
    div(class = "suite-kpi-row",
        kpi_card("Charging points", format(nrow(api_manager$charging_points) %||% 0, big.mark = ","),
                 api_manager$charging_source %||% "not loaded", "plug",
                 if (isTRUE(api_manager$charging_ready)) "ok" else "neutral"),
        kpi_card("EV route", if (is.null(plan)) "-" else sprintf("%.0f km", plan$summary$distance_km),
                 if (is.null(plan)) "not planned" else sprintf("%d charging stop(s)", plan$summary$stops),
                 "route", if (is.null(plan)) "neutral" else "ok"),
        kpi_card("Simulated scenarios", length(api_manager$omniverse_scenarios %||% list()),
                 "in this session", "cube"),
        kpi_card("Published for mobile", sc$cav + sc$sim + sc$ev,
                 sprintf("%d risk / %d sim / %d EV", sc$cav, sc$sim, sc$ev), "mobile-alt", "brand"))
  })

  pill_for <- function(ok, ok_text, idle_text) if (isTRUE(ok)) status_pill(ok_text, "ok") else status_pill(idle_text, "idle")

  output$home_status_data_network <- renderUI(pill_for(api_manager$charging_ready, "Ready", "No data"))
  output$home_body_data_network <- renderUI({
    nd <- api_manager$network_data
    p(class = "suite-group-body",
      sprintf("%s charging points%s. Road network: %s.",
              format(nrow(api_manager$charging_points) %||% 0, big.mark = ","),
              if (!is.null(api_manager$charging_source)) paste0(" from ", api_manager$charging_source) else "",
              if (is.null(nd)) "not downloaded" else nd$location))
  })

  output$home_status_ev_routing <- renderUI(pill_for(!is.null(api_manager$ev_plan), "Planned", "Idle"))
  output$home_body_ev_routing <- renderUI({
    plan <- api_manager$ev_plan
    if (is.null(plan)) return(p(class = "suite-group-body", "Plan a battery-aware route with automatic charging stops."))
    s <- plan$summary
    p(class = "suite-group-body",
      sprintf("%s to %s: %.1f km, %d stop(s), %s total, arrives at %.0f%%.",
              plan$origin$label, plan$destination$label, s$distance_km, s$stops,
              format_minutes(s$total_min), 100 * s$arrival_soc))
  })

  output$home_status_cav_risk <- renderUI(pill_for(!is.null(api_manager$cav_detections) || !is.null(api_manager$cav_features),
                                                   "Analysed", "Idle"))
  output$home_body_cav_risk <- renderUI({
    wp <- api_manager$cav_waypoints
    p(class = "suite-group-body",
      if (is.null(wp)) "Sample a route, detect features and run YOLO to build a risk map."
      else sprintf("%d waypoints sampled; %d features; %d detections.",
                   nrow(wp), NROW(api_manager$cav_features), NROW(api_manager$cav_detections)))
  })

  output$home_status_av_simulation <- renderUI(pill_for(length(api_manager$omniverse_scenarios %||% list()) > 0, "Results", "Idle"))
  output$home_body_av_simulation <- renderUI({
    n <- length(api_manager$omniverse_scenarios %||% list())
    p(class = "suite-group-body",
      if (n == 0) "Run Kia Niro EV and Renault E-Tech T scenarios on the Isaac Sim server."
      else sprintf("%d scenario(s) loaded. Sensor values are modelled by the server, not measured.", n))
  })

  output$home_status_system <- renderUI(status_pill("Config", "idle"))
  output$home_body_system <- renderUI({
    p(class = "suite-group-body", "Isaac Sim, Quest 3 and routing service addresses.")
  })
}

format_minutes <- function(m) {
  m <- round(m)
  if (is.na(m)) return("-")
  if (m < 60) return(paste0(m, " min"))
  sprintf("%dh %02dm", m %/% 60, m %% 60)
}
