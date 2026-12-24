# modules/siting_planner.R -- M2 > Siting planner
# Coverage of the crossing band (60 m outside to 20 m inside the wall) by the
# current sensors, the greedy planner (best gain per pound) and editing of
# sensor positions. Saved positions are used by every map and the demo hub.

siting_planner_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Coverage is a planning model at the drone height chosen, from the twin's walls and wings. Camera node GBP 2,350, acoustic node GBP 1,700 (Q12)."),
    uiOutput(ns("kpis")),
    fluidRow(column(8, section_box("Coverage", icon_name = "map", leafletOutput(ns("map"), height = 560),
                                   radioButtons(ns("show"), NULL, c("Current layout" = "current", "Planner's layout" = "plan"), inline = TRUE))),
             column(4, section_box("Planner", icon_name = "magic",
               sliderInput(ns("alt"), "Drone height (m)", 10, 80, 30), sliderInput(ns("target"), "Target coverage", 0.5, 0.99, 0.85, step = 0.01),
               numericInput(ns("min_cam"), "At least this many camera nodes (acoustic and radar cannot start a track)", 2, 0, 10),
               sliderInput(ns("max"), "Most sensors", 1, 12, 6), actionButton(ns("run"), "Plan", class = "btn-primary", icon = icon("play")),
               plotlyOutput(ns("curve"), height = 200)))),
    section_box("Sensor positions (edit cells, then save)", icon_name = "edit", DTOutput(ns("sensors")),
      div(style = "margin-top:8px;", actionButton(ns("save"), "Save positions", class = "btn-primary"), actionButton(ns("use_plan"), "Use the planner's layout"),
          actionButton(ns("revert"), "Back to the site file's positions"))))
}

siting_planner_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    edited <- reactiveVal(NULL); plan <- reactiveVal(NULL)
    observe({ am$site_key; edited(hub$site$sensors) })
    current <- reactive({ s <- hub$site; req(s, edited(), input$alt); cells <- crossing_band_cells(s); score_layout(s, edited(), cells, input$alt) })
    observeEvent(input$run, {
      s <- hub$site; req(s)
      withProgress(message = "Planning sensor positions", plan(plan_siting(s, target = input$target, max_sensors = input$max, alt_m = input$alt, min_cameras = input$min_cam %||% 2)))
      updateRadioButtons(session, "show", selected = "plan")
    })
    output$kpis <- renderUI({
      cur <- current(); pl <- plan()
      kpi_row(kpi_card("Current coverage", fmt_pct(cur$coverage), sprintf("%d sensors", nrow(edited())), "shield-alt", if (cur$coverage >= 0.85) "ok" else "warn"),
              kpi_card("Planner", if (is.null(pl)) "-" else fmt_pct(pl$coverage), if (is.null(pl)) "press Plan" else sprintf("%d sensors, %s", nrow(pl$layout), gbp(pl$cost_gbp)), "magic", "brand"))
    })
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 16) |> leaflet::clearGroup("Sensors") })
    observe({
      s <- hub$site; req(s)
      show_plan <- identical(input$show, "plan") && !is.null(plan())
      cells <- if (show_plan) plan()$cells else current()$cells
      sens <- if (show_plan) plan()$layout else edited()
      leafletProxy("map") |> leaflet::clearGroup("Heat") |> leaflet::clearGroup("Sensors") |>
        add_heat_cells(s, cells, coverage_palette, 0.55) |> add_sensor_layers(s, sens)
    })
    output$curve <- renderPlotly({
      pl <- plan(); req(pl, length(pl$curve) > 0)
      plot_ly(x = seq_along(pl$curve), y = pl$curve, type = "scatter", mode = "lines+markers", line = list(color = TONES$m2)) |>
        layout(xaxis = list(title = "Sensors", dtick = 1), yaxis = list(title = "Coverage", range = c(0, 1)), margin = list(t = 10))
    })
    output$sensors <- renderDT({
      e <- edited(); req(e)
      datatable(e[, c("id", "name", "type", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")], rownames = FALSE,
                editable = list(target = "cell", disable = list(columns = c(0, 2))), options = list(dom = "t", pageLength = 50))
    })
    observeEvent(input$sensors_cell_edit, {
      info <- input$sensors_cell_edit; e <- edited()
      cols <- c("id", "name", "type", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")
      col <- cols[info$col + 1]
      e[info$row, col] <- if (col %in% c("name")) info$value else as.numeric(info$value)
      edited(e)
    })
    save_sensors <- function(df) {
      store_write(paste0("site_sensors_", hub$site$id), lapply(seq_len(nrow(df)), function(i) as.list(df[i, ])))
      am$reload_site(); showNotification("Sensor positions saved; maps and the demo hub use them")
    }
    observeEvent(input$save, save_sensors(edited()))
    observeEvent(input$use_plan, { pl <- plan(); req(pl); df <- pl$layout; df$note <- "From the siting planner"; save_sensors(df) })
    observeEvent(input$revert, { f <- store_path(paste0("site_sensors_", hub$site$id)); if (file.exists(f)) file.remove(f); am$reload_site() })
  })
}
