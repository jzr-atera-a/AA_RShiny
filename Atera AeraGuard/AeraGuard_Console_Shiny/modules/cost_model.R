# modules/cost_model.R -- M4 > Report and showcase > Cost per site (1.8.0)
# Whole-life cost per site from the siting planner's layout, and across the estate (125 prisons and YOIs in England
# and Wales). Inputs are editable; each says whether it is an assumption, a quote or agreed.

cost_model_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")), uiOutput(ns("rev")),
    fluidRow(
      column(4, section_box("Sensors per site", icon_name = "map-marked-alt",
               radioButtons(ns("basis"), NULL, c("From the siting planner (this site)" = "siting", "Set by hand" = "manual")),
               conditionalPanel(sprintf("input['%s'] == 'siting'", ns("basis")),
                 sliderInput(ns("target"), "Coverage target of the crossing band", 0.5, 0.98, 0.85, 0.01), uiOutput(ns("siting_out"))),
               conditionalPanel(sprintf("input['%s'] == 'manual'", ns("basis")),
                 fluidRow(column(6, numericInput(ns("n_cam"), "Camera nodes", 4, 1, 40)), column(6, numericInput(ns("n_ac"), "Acoustic / radar", 2, 0, 20))))),
             section_box("Estate roll-out", icon_name = "landmark",
               fluidRow(column(6, numericInput(ns("pilot"), "Pilot sites (first year)", 3, 1, 20)), column(6, numericInput(ns("per_year"), "Sites a year after", 30, 5, 125))),
               numericInput(ns("start"), "First year", 2028, 2027, 2035),
               tags$p(class = "help-block", "125 prisons and young offender institutions in England and Wales, sized small / medium / large by perimeter."))),
      column(8, section_box("Inputs", icon_name = "sliders-h",
               p(class = "help-block", "Edit Value and Basis (assumption, quote or agreed) in the table; changes are saved for everyone."),
               DTOutput(ns("inputs")), actionButton(ns("reset"), "Back to the defaults", icon = icon("undo"))))),
    fluidRow(column(6, section_box("One site, year by year", icon_name = "chart-bar", plotlyOutput(ns("flows"), height = 280), tableOutput(ns("breakdown")))),
             column(6, section_box("Estate", icon_name = "landmark", plotlyOutput(ns("estate"), height = 280), tableOutput(ns("by_type"))))),
    downloadButton(ns("dl"), "Download the cost model (CSV)"))
}

cost_model_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    rv <- reactiveVal(cost_inputs(store_read("cost_inputs", list())))
    save <- function(inp) { rv(inp); store_write("cost_inputs", lapply(inp, function(x) list(value = x$value, basis = x$basis, source = x$source))); audit_log("cost_inputs", "saved") }
    sp <- reactive({ req(input$basis == "siting"); s <- hub$site; req(s); tryCatch(plan_siting_cached(s, target = input$target, max_sensors = 10), error = function(e) NULL) })
    counts <- reactive({
      if (identical(input$basis, "siting")) { p <- sp(); if (is.null(p)) return(c(4, 2)); c(sum(p$layout$type == "camera"), sum(p$layout$type != "camera")) }
      else c(input$n_cam %||% 4, input$n_ac %||% 2)
    })
    site <- reactive({ n <- counts(); site_whole_life(n[1], n[2], rv()) })
    estate <- reactive(estate_rollout(site(), rv(), pilot = input$pilot %||% 3, per_year = input$per_year %||% 30, start_year = input$start %||% 2028))
    output$siting_out <- renderUI({ p <- sp(); if (is.null(p)) return(data_note("Siting planner did not run for this site.", warn = TRUE))
      kv_table(list(`Camera nodes` = sum(p$layout$type == "camera"), `Acoustic / radar` = sum(p$layout$type != "camera"), Coverage = fmt_pct(p$coverage))) })
    output$kpis <- renderUI({
      s <- site(); e <- estate()
      kpi_row(kpi_card("Upfront per site", gbp0(s$upfront), sprintf("%d cameras, %d acoustic / radar", s$n_camera, s$n_acoustic), "tools", "brand"),
              kpi_card("Each year per site", gbp0(s$annual), "subscription, support, power", "redo", "brand"),
              kpi_card(sprintf("Whole-life (%d years)", s$years), gbp0(s$npv), sprintf("discounted; %s a year", gbp0(s$per_year)), "coins", "brand"),
              kpi_card("Estate", gbp0(e$npv_all), sprintf("%d sites, whole-life, discounted", e$sites), "landmark", "brand"))
    })
    output$rev <- renderUI({ a <- cost_assumptions(rv()); if (length(a)) tagList(revision_note("cost_assumptions"),
      tags$p(class = "help-block", paste("Still assumptions:", paste(gsub("_", " ", a), collapse = ", ")))) })
    output$inputs <- renderDT({
      d <- cost_inputs_df(rv())
      datatable(d[, c("Value", "Unit", "Basis", "Source")], rownames = d$key, selection = "none",
                editable = list(target = "cell", disable = list(columns = c(2, 4))), options = list(dom = "t", pageLength = 30, scrollY = "320px", paging = FALSE)) |>
        DT::formatStyle("Basis", color = DT::styleEqual(c("assumption", "quote", "agreed"), c("#C0392B", "#1F618D", "#1E9E62")), fontWeight = "bold")
    })
    observeEvent(input$inputs_cell_edit, {
      e <- input$inputs_cell_edit; inp <- rv(); k <- names(inp)[e$row]
      if (e$col == 1) { v <- suppressWarnings(as.numeric(e$value)); if (is.na(v)) { showNotification("A number, please", type = "warning"); return() }; inp[[k]]$value <- v }
      if (e$col == 3) { b <- tolower(trimws(e$value)); if (!b %in% c("assumption", "quote", "agreed")) { showNotification("Basis is assumption, quote or agreed", type = "warning"); return() }; inp[[k]]$basis <- b }
      save(inp)
    })
    observeEvent(input$reset, save(cost_inputs(list())))
    output$flows <- renderPlotly({
      f <- site()$flows
      plot_ly(f, x = ~year) |> add_bars(y = ~upfront, name = "Upfront") |> add_bars(y = ~recurring, name = "Each year") |> add_bars(y = ~replacement, name = "Replacement") |>
        layout(barmode = "stack", yaxis = list(title = "GBP"), xaxis = list(title = "Year"), margin = list(t = 10), legend = list(orientation = "h")) |> plotly::config(displaylogo = FALSE)
    })
    output$breakdown <- renderTable({ s <- site(); data.frame(Item = c("Hardware (after reuse)", "Survey and siting plan", "Install", "Each year", "of which power"),
      GBP = c(gbp0(s$hardware), gbp0(s$survey), gbp0(s$install), gbp0(s$annual), gbp0(s$power))) }, striped = TRUE, spacing = "s")
    output$estate <- renderPlotly({
      y <- estate()$schedule
      plot_ly(y, x = ~year) |> add_bars(y = ~capital, name = "Install (capital)") |> add_bars(y = ~recurring, name = "Running") |>
        layout(barmode = "stack", yaxis = list(title = "GBP a year"), xaxis = list(title = ""), margin = list(t = 10), legend = list(orientation = "h")) |> plotly::config(displaylogo = FALSE)
    })
    output$by_type <- renderTable({ b <- estate()$by_type; data.frame(Type = b$type, Sites = b$sites, Sensors = sprintf("%d + %d", b$cameras, b$acoustic),
      Upfront = gbp0(b$upfront), `Each year` = gbp0(b$annual), `Whole-life` = gbp0(b$npv), check.names = FALSE) }, striped = TRUE, spacing = "s")
    output$dl <- downloadHandler(filename = function() sprintf("aeraguard_cost_model_%s.csv", Sys.Date()), content = function(f) {
      s <- site(); e <- estate()
      utils::write.csv(rbind(data.frame(section = "input", key = names(rv()), value = vapply(rv(), function(x) as.numeric(x$value), 0), note = vapply(rv(), `[[`, "", "basis")),
                             data.frame(section = "site", key = c("cameras", "acoustic", "upfront", "annual", "npv", "years"), value = c(s$n_camera, s$n_acoustic, s$upfront, s$annual, s$npv, s$years), note = ""),
                             data.frame(section = "estate", key = paste0("year_", e$schedule$year), value = e$schedule$total, note = sprintf("%d live sites", e$schedule$live_sites))), f, row.names = FALSE)
    })
  })
}
