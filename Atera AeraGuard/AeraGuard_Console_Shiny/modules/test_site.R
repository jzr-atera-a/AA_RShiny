# modules/test_site.R -- Plan > Test site
# The Hurn Proving Ground location QinetiQ gave, the proposed layout and
# Bournemouth Airport. Editing the location re-centres the Hurn layout.

test_site_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(8, section_box("Map", icon_name = "map", leafletOutput(ns("map"), height = 560),
                            div(style = "margin-top:8px;", actionButton(ns("show_airport"), "Show the airport too", icon = icon("plane")),
                                actionButton(ns("to_test"), "Back to the test location", icon = icon("crosshairs"))))),
      column(4,
        section_box("Site", icon_name = "layer-group",
          selectInput(ns("site"), "Site loaded on every map", choices = setNames(vapply(SITES, `[[`, "", "id"), vapply(SITES, `[[`, "", "label"))),
          uiOutput(ns("site_blurb"))),
        section_box("Test location", icon_name = "crosshairs",
          uiOutput(ns("loc_table")),
          numericInput(ns("lat"), "Latitude", value = NA, step = 1e-6),
          numericInput(ns("lon"), "Longitude", value = NA, step = 1e-6),
          actionButton(ns("save_loc"), "Use this location", class = "btn-primary"),
          actionButton(ns("reset_loc"), "QinetiQ's location")))
    ),
    section_box("Proposed layout", icon_name = "broadcast-tower", DTOutput(ns("layout"))),
    data_note("Map tiles: Google (Map Tiles API key in Connections > Google) or Esri imagery / OpenStreetMap. The airport point is approximate and for context only; QinetiQ will brief on airspace, flight corridors and the actual test area.")
  )
}

test_site_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    # 1.9.1: the selector shows the site the hub has loaded (shared by every browser), not this browser's setting
    observe({ am$site_key; sid <- hub$settings$site_id %||% am$cfg$site_id; updateSelectInput(session, "site", selected = sid) })
    observe({
      cfg <- am$plan$config
      updateNumericInput(session, "lat", value = as.numeric(cfg$test_lat))
      updateNumericInput(session, "lon", value = as.numeric(cfg$test_lon))
    })
    observeEvent(input$site, { if (!identical(input$site, hub$settings$site_id %||% am$cfg$site_id)) am$reload_site(input$site) }, ignoreInit = TRUE)
    output$site_blurb <- renderUI({ am$site_key; data_note(site_entry(hub$settings$site_id %||% am$cfg$site_id)$blurb) })

    set_loc <- function(lat, lon) {
      if (is.na(lat) || is.na(lon) || abs(lat) > 90 || abs(lon) > 180) { showNotification("Type latitude and longitude in decimal degrees", type = "error"); return() }
      p <- am$plan; p$config$test_lat <- lat; p$config$test_lon <- lon
      am$save_plan(p); am$reload_site()
    }
    observeEvent(input$save_loc, set_loc(input$lat, input$lon))
    observeEvent(input$reset_loc, set_loc(HURN_TEST_POINT[["lat"]], HURN_TEST_POINT[["lon"]]))

    test_pt <- reactive(c(lat = as.numeric(am$plan$config$test_lat), lon = as.numeric(am$plan$config$test_lon)))

    output$map <- renderLeaflet({
      am$site_key; am$cfg$google$maps_api_key
      s <- hub$site; req(s)
      tp <- test_pt()
      base_map(s, am$cfg, zoom = 16) |>
        leaflet::addCircles(lng = tp[["lon"]], lat = tp[["lat"]], radius = 12, color = TONES$plan, weight = 2, fillOpacity = 0.35, label = "QinetiQ test location") |>
        leaflet::addPolylines(lng = c(tp[["lon"]], BOURNEMOUTH_AIRPORT[["lon"]]), lat = c(tp[["lat"]], BOURNEMOUTH_AIRPORT[["lat"]]),
                              color = TONES$error, weight = 2, dashArray = "8,6", label = "To Bournemouth Airport (approximate)")
    })

    observeEvent(input$show_airport, {
      tp <- test_pt()
      leafletProxy("map") |> leaflet::fitBounds(min(tp[["lon"]], BOURNEMOUTH_AIRPORT[["lon"]]), min(tp[["lat"]], BOURNEMOUTH_AIRPORT[["lat"]]),
                                                max(tp[["lon"]], BOURNEMOUTH_AIRPORT[["lon"]]), max(tp[["lat"]], BOURNEMOUTH_AIRPORT[["lat"]]))
    })
    observeEvent(input$to_test, { tp <- test_pt(); leafletProxy("map") |> leaflet::setView(tp[["lon"]], tp[["lat"]], 16.5) })

    output$loc_table <- renderUI({
      cfg <- am$plan$config; tp <- test_pt(); s <- hub$site
      d <- haversine_m(tp[["lat"]], tp[["lon"]], BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]])
      b <- initial_bearing(tp[["lat"]], tp[["lon"]], BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]])
      kv_table(list(Facility = paste0(cfg$facility, " (", cfg$provider, ")"),
                    `Location for any Ofcom application` = sprintf("%.6f, %.6f", tp[["lat"]], tp[["lon"]]),
                    Period = cfg$test_window,
                    `Bournemouth Airport (approximate)` = sprintf("%.2f km, bearing %.0f deg (%s)", d / 1000, b, compass_name(b)),
                    `Site loaded` = s$name %||% "-"))
    })

    output$layout <- renderDT({
      am$site_key; s <- hub$site; req(s); tp <- test_pt()       # 1.9.1: not every hub tick (the table flickered)
      rows <- lapply(seq_len(nrow(s$sensors)), function(i) {
        x <- s$sensors[i, ]; g <- site_geo(s, x$x, x$y)
        data.frame(Item = x$name, Kind = x$type, Latitude = round(g$lat, 6), Longitude = round(g$lon, 6),
                   Detail = sprintf("%.0f m mast, facing %.0f deg, range %.0f m", x$height_m, x$heading_deg, x$range_m),
                   `From test point` = sprintf("%.0f m", haversine_m(tp[["lat"]], tp[["lon"]], g$lat, g$lon)), check.names = FALSE)
      })
      for (p in s$pois) {
        g <- poi_location(s, p); d <- haversine_m(tp[["lat"]], tp[["lon"]], g$lat, g$lon)
        rows[[length(rows) + 1]] <- data.frame(Item = p$name, Kind = p$kind, Latitude = round(g$lat, 6), Longitude = round(g$lon, 6),
          Detail = p$note, `From test point` = if (d >= 1000) sprintf("%.1f km", d / 1000) else sprintf("%.0f m", d), check.names = FALSE)
      }
      datatable(do.call(rbind, rows), rownames = FALSE, options = list(dom = "t", pageLength = 50))
    })
  })
}
