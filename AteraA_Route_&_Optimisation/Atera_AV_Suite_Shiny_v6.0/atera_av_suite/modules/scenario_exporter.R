# modules/scenario_exporter.R
# Scenario Exporter Module
#
# Packages whatever is currently in api_manager (waypoints, OSM features,
# YOLO detections) into the exact JSON bundle shape the CAV Risk Pathfinder
# Flutter app reads from assets/scenarios/<route_id>/... :
#
#   <route_id>_manifest.json
#   <route_id>_route_metadata.json
#   <route_id>_route_polyline.json
#   <route_id>_road_only_heatmap_50m.json
#   <vehicle_id>/poi_minmax_road_minmax/
#     <route_id>_<vehicle_id>_poi_minmax_road_minmax_pois_enhanced.json
#     <route_id>_<vehicle_id>_poi_minmax_road_minmax_poi_only.json
#     <route_id>_<vehicle_id>_poi_minmax_road_minmax_heatmap_combined_50m.json
#
# This closes the loop described in the project's integration architecture
# doc: Shiny = authoring studio, this tab = the bridge, Flutter = field app.

# ============================================================================
# UI FUNCTION
# ============================================================================

scenario_exporter_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Mobile Scenario Export",
        status = "primary",
        solidHeader = TRUE,
        width = 4,

        tags$div(style = "background: #e8eaf6; padding: 15px; border-radius: 5px; margin-bottom: 15px;",
          tags$h5(style = "margin-top: 0; color: #3f51b5;",
                  icon("mobile-alt"), " CAV Risk Pathfinder Export"),
          tags$p(style = "margin-bottom: 0; font-size: 13px;",
                 "Packages this route's waypoints, detected features and YOLO ",
                 "detections into the JSON bundle the mobile app reads from assets/scenarios/.")
        ),

        textInput(ns("route_id"), "Route ID:",
                  placeholder = "e.g. cb224ps_cb246df (lowercase, underscores)"),
        tags$small(class = "text-muted",
                  "Used as the folder/file name prefix. Defaults to origin/destination postcodes."),

        br(), br(),

        checkboxGroupInput(ns("vehicles"), "Vehicle Profiles to Export:",
                           choices = setNames(
                             names(VEHICLE_PROFILES),
                             sapply(VEHICLE_PROFILES, function(v) v$label)
                           ),
                           selected = names(VEHICLE_PROFILES)),

        tags$small(class = "text-muted",
                  "Risk scores are vehicle-aware (Risk Engine v2): same route, different figures per vehicle."),

        br(), br(),

        actionButton(ns("build_bundle"), "Build Scenario Bundle",
                     class = "btn-success btn-block",
                     icon = icon("box")),

        br(), br(),

        uiOutput(ns("export_status")),

        br(),

        uiOutput(ns("download_ui"))
      ),

      box(
        title = "What Gets Exported",
        status = "info",
        solidHeader = TRUE,
        width = 8,

        tags$div(style = "background: #fff3e0; padding: 15px; border-radius: 5px; margin-bottom: 15px;",
          tags$h5(style = "margin-top: 0;", icon("sitemap"), " Source → Bundle Mapping"),
          tags$table(class = "table table-condensed",
            tags$thead(tags$tr(tags$th("Shiny data"), tags$th("Exported file"))),
            tags$tbody(
              tags$tr(tags$td("api_manager$cav_route_info"), tags$td(tags$code("route_metadata.json"))),
              tags$tr(tags$td("api_manager$cav_waypoints"), tags$td(tags$code("route_polyline.json"), " + road heatmap")),
              tags$tr(tags$td("api_manager$cav_features + cav_detections"), tags$td(tags$code("pois_enhanced.json"), " / ", tags$code("poi_only.json"))),
              tags$tr(tags$td("Risk Engine v2 (vehicle-aware)"), tags$td(tags$code("risk_assessment"), " block per POI"))
            )
          )
        ),

        fluidRow(
          column(4, valueBoxOutput(ns("export_poi_count"), width = NULL)),
          column(4, valueBoxOutput(ns("export_heatmap_count"), width = NULL)),
          column(4, valueBoxOutput(ns("export_vehicle_count"), width = NULL))
        ),

        tags$div(style = "margin-top: 15px; padding: 10px; border-left: 4px solid #ff9800; background: #fff8e1;",
          tags$strong(icon("triangle-exclamation"), " Modelled, not measured: "),
          "vehicle_dynamics and sensors figures in the export are estimates derived from ",
          "feature type + vehicle profile (Risk Engine v2), not real sensor hardware or a ",
          "physics simulator. The mobile app shows this bundle's ", tags$code("risk_model"),
          " tag so this is never mistaken for live telemetry."
        ),

        tags$div(style = "margin-top: 15px; padding: 10px; border-left: 4px solid #607d8b; background: #eceff1;",
          tags$strong(icon("server"), " Scenario API: "),
          "every build above is also published to the scenario store (",
          tags$code(textOutput(ns("store_path"), inline = TRUE)), "). Start ",
          tags$code("Rscript api/run_api.R"), " to serve ", tags$code("GET /scenarios"),
          " and ", tags$code("GET /scenarios/{route_id}"), " to the Flutter app over HTTP. ",
          "Set the ", tags$code("CAV_API_KEY"), " env var before exposing this beyond a trusted LAN -- ",
          "see ", tags$code("api/README.md"), "."
        )
      )
    )
  )
}

# ============================================================================
# SERVER FUNCTION
# ============================================================================

scenario_exporter_server <- function(id, api_manager = NULL) {

  moduleServer(id, function(input, output, session) {

    bundle_dir <- reactiveVal(NULL)
    bundle_stats <- reactiveVal(list(pois = 0, heatmap = 0, vehicles = 0))

    output$store_path <- renderText({ scenario_store_dir() })

    # Pre-fill route_id from whatever route_info is already in api_manager
    observe({
      info <- if (!is.null(api_manager)) api_manager$cav_route_info else NULL
      if (!is.null(info) && (is.null(input$route_id) || input$route_id == "")) {
        guess <- tolower(gsub("[^A-Za-z0-9]", "", paste0(
          substr(info$origin, 1, 6), "_", substr(info$destination, 1, 6)
        )))
        updateTextInput(session, "route_id", value = guess)
      }
    })

    observeEvent(input$build_bundle, {

      if (is.null(api_manager) || is.null(api_manager$cav_waypoints)) {
        output$export_status <- renderUI({
          tags$div(class = "alert alert-danger",
                  "No waypoints available. Run Route Sampler first.")
        })
        return()
      }

      if (is.null(input$route_id) || trimws(input$route_id) == "") {
        output$export_status <- renderUI({
          tags$div(class = "alert alert-danger", "Enter a Route ID first.")
        })
        return()
      }

      if (length(input$vehicles) == 0) {
        output$export_status <- renderUI({
          tags$div(class = "alert alert-danger", "Select at least one vehicle profile.")
        })
        return()
      }

      withProgress(message = "Building scenario bundle...", value = 0, {

        tryCatch({

          route_id <- gsub("[^a-z0-9_]", "", tolower(trimws(input$route_id)))
          waypoints <- api_manager$cav_waypoints
          route_info <- api_manager$cav_route_info
          features <- api_manager$cav_features
          detections <- api_manager$cav_detections

          out_root <- file.path(tempdir(), "scenario_export", route_id)
          unlink(out_root, recursive = TRUE, force = TRUE)
          dir.create(out_root, recursive = TRUE)

          incProgress(0.1, detail = "Writing route metadata + polyline")

          origin_parts <- strsplit(route_info$origin %||% "Unknown, Unknown", ",")[[1]]
          dest_parts   <- strsplit(route_info$destination %||% "Unknown, Unknown", ",")[[1]]

          route_metadata <- list(
            route_id = route_id,
            origin = list(
              address = route_info$origin %||% "Unknown",
              postcode = toupper(gsub("[^A-Za-z0-9]", "", tail(origin_parts, 1))),
              lat = waypoints$lat[1],
              lng = waypoints$lng[1]
            ),
            destination = list(
              address = route_info$destination %||% "Unknown",
              postcode = toupper(gsub("[^A-Za-z0-9]", "", tail(dest_parts, 1))),
              lat = tail(waypoints$lat, 1),
              lng = tail(waypoints$lng, 1)
            ),
            distance_km = route_info$distance_km %||% NA,
            waypoint_count = nrow(waypoints),
            poi_count = (if (!is.null(features)) nrow(features) else 0) +
                        (if (!is.null(detections)) nrow(detections) else 0),
            road_sample_count = nrow(waypoints),
            vehicles = input$vehicles,
            normalization_type = "poi_minmax_road_minmax",
            buffer_widths_m = list(50),
            generated_date = as.character(Sys.time()),
            risk_model = "shiny_risk_engine_v2_modelled_estimates"
          )
          jsonlite::write_json(route_metadata,
            file.path(out_root, paste0(route_id, "_route_metadata.json")),
            auto_unbox = TRUE, pretty = TRUE)

          polyline <- lapply(seq_len(nrow(waypoints)), function(i) {
            list(lat = waypoints$lat[i], lng = waypoints$lng[i])
          })
          jsonlite::write_json(polyline,
            file.path(out_root, paste0(route_id, "_route_polyline.json")),
            auto_unbox = TRUE, pretty = FALSE)

          incProgress(0.25, detail = "Building road-only heatmap")

          road_heatmap <- build_road_heatmap(waypoints, "renault_hgv" %in% input$vehicles &&
                                                !("kia_niro" %in% input$vehicles))
          jsonlite::write_json(road_heatmap,
            file.path(out_root, paste0(route_id, "_road_only_heatmap_50m.json")),
            auto_unbox = TRUE, pretty = FALSE)

          # Combine OSM features + YOLO detections into one POI list
          all_pois <- combine_pois(features, detections)

          files_written <- list(
            list(path = paste0(route_id, "_route_metadata.json")),
            list(path = paste0(route_id, "_route_polyline.json")),
            list(path = paste0(route_id, "_road_only_heatmap_50m.json"))
          )

          for (i in seq_along(input$vehicles)) {
            vehicle_id <- input$vehicles[i]
            incProgress(0.25 + 0.5 * (i / length(input$vehicles)),
                        detail = paste("Scoring POIs for", get_vehicle_profile(vehicle_id)$label))

            vdir <- file.path(out_root, vehicle_id, "poi_minmax_road_minmax")
            dir.create(vdir, recursive = TRUE, showWarnings = FALSE)

            scored <- score_pois_for_vehicle(all_pois, vehicle_id, waypoints)

            jsonlite::write_json(scored$enhanced,
              file.path(vdir, sprintf("%s_%s_poi_minmax_road_minmax_pois_enhanced.json", route_id, vehicle_id)),
              auto_unbox = TRUE, pretty = FALSE)
            jsonlite::write_json(scored$only,
              file.path(vdir, sprintf("%s_%s_poi_minmax_road_minmax_poi_only.json", route_id, vehicle_id)),
              auto_unbox = TRUE, pretty = FALSE)

            heatmap_combined <- build_combined_heatmap(waypoints, all_pois, vehicle_id)
            jsonlite::write_json(heatmap_combined,
              file.path(vdir, sprintf("%s_%s_poi_minmax_road_minmax_heatmap_combined_50m.json", route_id, vehicle_id)),
              auto_unbox = TRUE, pretty = FALSE)

            files_written[[length(files_written) + 1]] <- list(
              path = file.path(vehicle_id, "poi_minmax_road_minmax",
                sprintf("%s_%s_poi_minmax_road_minmax_pois_enhanced.json", route_id, vehicle_id)))
          }

          incProgress(0.9, detail = "Writing manifest")

          manifest <- list(
            export_date = as.character(Sys.time()),
            route_id = route_id,
            origin_postcode = route_metadata$origin$postcode,
            destination_postcode = route_metadata$destination$postcode,
            vehicles = input$vehicles,
            normalization = "poi_minmax_road_minmax",
            buffer_width_m = 50,
            total_files = length(files_written),
            risk_model = route_metadata$risk_model,
            files = files_written
          )
          jsonlite::write_json(manifest,
            file.path(out_root, paste0(route_id, "_manifest.json")),
            auto_unbox = TRUE, pretty = TRUE)

          # Also write the shared vehicle profile registry, so a Flutter build
          # can read vehicle labels/weights from the same source as this app.
          jsonlite::write_json(VEHICLE_PROFILES,
            file.path(out_root, "vehicles.json"), auto_unbox = TRUE, pretty = TRUE)

          incProgress(0.95, detail = "Publishing to scenario store")

          publish_error <- NULL
          tryCatch({
            publish_scenario_bundle(out_root, route_id)
          }, error = function(e) {
            publish_error <<- e$message
          })

          bundle_dir(out_root)
          bundle_stats(list(
            pois = nrow(all_pois),
            heatmap = nrow(waypoints),
            vehicles = length(input$vehicles)
          ))

          output$export_status <- renderUI({
            tagList(
              tags$div(class = "alert alert-success",
                      tags$strong(icon("check-circle"), " Bundle built!"),
                      tags$p(sprintf("%d POIs scored for %d vehicle(s). Ready to download.",
                                     nrow(all_pois), length(input$vehicles)))),
              if (is.null(publish_error)) {
                tags$div(class = "alert alert-info", style = "margin-top: -5px;",
                        icon("cloud-upload-alt"), " ",
                        tags$strong("Published to scenario store: "),
                        tags$code(scenario_store_dir()),
                        tags$p(style = "margin-bottom: 0; margin-top: 6px; font-size: 12px;",
                               "If the scenario API (", tags$code("api/plumber.R"), ") is running, ",
                               "the Flutter app can now sync this route directly -- no manual zip/copy/rebuild needed."))
              } else {
                tags$div(class = "alert alert-warning", style = "margin-top: -5px;",
                        icon("triangle-exclamation"), " Bundle built but could not publish to the ",
                        "scenario store (", publish_error, "). The download below still works.")
              }
            )
          })

          output$download_ui <- renderUI({
            downloadButton(session$ns("download_zip"), "Download scenario .zip",
                           class = "btn-info btn-block")
          })

        }, error = function(e) {
          output$export_status <- renderUI({
            tags$div(class = "alert alert-danger", icon("exclamation-triangle"), " ", e$message)
          })
        })
      })
    })

    output$download_zip <- downloadHandler(
      filename = function() paste0(input$route_id, "_scenario_bundle.zip"),
      content = function(file) {
        dir <- bundle_dir()
        req(dir)
        old_wd <- getwd()
        setwd(dirname(dir))
        on.exit(setwd(old_wd))
        zip(file, basename(dir))
      },
      contentType = "application/zip"
    )

    output$export_poi_count <- renderValueBox({
      s <- bundle_stats()
      valueBox(s$pois, "POIs Scored", icon = icon("map-pin"), color = "purple")
    })
    output$export_heatmap_count <- renderValueBox({
      s <- bundle_stats()
      valueBox(s$heatmap, "Heatmap Cells", icon = icon("fire"), color = "orange")
    })
    output$export_vehicle_count <- renderValueBox({
      s <- bundle_stats()
      valueBox(s$vehicles, "Vehicle Profiles", icon = icon("car"), color = "blue")
    })
  })
}

# ============================================================================
# Helpers (pure functions, no Shiny reactivity — easy to unit test)
# ============================================================================

combine_pois <- function(features, detections) {
  rows <- list()
  next_id <- 0

  if (!is.null(features) && nrow(features) > 0) {
    for (i in seq_len(nrow(features))) {
      rows[[length(rows) + 1]] <- data.frame(
        poi_id = next_id,
        poi_type = features$feature_type[i],
        lat = features$lat[i],
        lng = features$lon[i],
        angle_change = if ("angle_change" %in% names(features)) features$angle_change[i] else NA,
        detection_confidence = NA_real_,
        stringsAsFactors = FALSE
      )
      next_id <- next_id + 1
    }
  }

  if (!is.null(detections) && nrow(detections) > 0) {
    lat_col <- if ("lat" %in% names(detections)) "lat" else NULL
    lon_col <- if ("lon" %in% names(detections)) "lon" else if ("lng" %in% names(detections)) "lng" else NULL
    for (i in seq_len(nrow(detections))) {
      rows[[length(rows) + 1]] <- data.frame(
        poi_id = next_id,
        poi_type = detections$feature_type[i] %||% "detection",
        lat = if (!is.null(lat_col)) detections[[lat_col]][i] else NA_real_,
        lng = if (!is.null(lon_col)) detections[[lon_col]][i] else NA_real_,
        angle_change = NA,
        detection_confidence = if ("confidence" %in% names(detections)) detections$confidence[i] else NA_real_,
        stringsAsFactors = FALSE
      )
      next_id <- next_id + 1
    }
  }

  if (length(rows) == 0) return(data.frame(poi_id = integer(0), poi_type = character(0),
                                            lat = numeric(0), lng = numeric(0),
                                            angle_change = numeric(0), detection_confidence = numeric(0)))
  do.call(rbind, rows)
}

score_pois_for_vehicle <- function(pois, vehicle_id, waypoints) {
  if (nrow(pois) == 0) return(list(enhanced = list(), only = list()))

  assessments <- lapply(seq_len(nrow(pois)), function(i) {
    compute_risk_assessment(
      feature_type = pois$poi_type[i],
      vehicle_id = vehicle_id,
      detection_confidence = if (is.na(pois$detection_confidence[i])) NULL else pois$detection_confidence[i],
      angle_change = if (is.na(pois$angle_change[i])) NULL else pois$angle_change[i]
    )
  })

  perc_raw <- sapply(assessments, function(a) a$perception_risk_raw)
  ctrl_raw <- sapply(assessments, function(a) a$control_risk_raw)
  env_raw  <- sapply(assessments, function(a) a$environmental_risk_raw)
  final_raw <- sapply(assessments, function(a) a$final_risk_raw)

  perc_norm  <- minmax_normalize_0_10(perc_raw)
  ctrl_norm  <- minmax_normalize_0_10(ctrl_raw)
  env_norm   <- minmax_normalize_0_10(env_raw)
  final_norm <- minmax_normalize_0_10(final_raw)

  enhanced <- vector("list", nrow(pois))
  only <- vector("list", nrow(pois))

  for (i in seq_len(nrow(pois))) {
    a <- assessments[[i]]
    category <- risk_category_for_score(final_norm[i])

    risk_assessment <- list(
      perception_risk_raw = a$perception_risk_raw,
      control_risk_raw = a$control_risk_raw,
      environmental_risk_raw = a$environmental_risk_raw,
      final_risk_raw = a$final_risk_raw,
      perception_risk = perc_norm[i],
      control_risk = ctrl_norm[i],
      environmental_risk = env_norm[i],
      final_risk = final_norm[i],
      category = category
    )

    enhanced[[i]] <- list(
      poi_id = pois$poi_id[i],
      poi_type = pois$poi_type[i],
      lat = pois$lat[i],
      lng = pois$lng[i],
      vehicle_dynamics = build_vehicle_dynamics(a, vehicle_id),
      sensors = build_sensor_block(a, if (is.na(pois$detection_confidence[i])) NULL else pois$detection_confidence[i]),
      risk_assessment = risk_assessment
    )

    only[[i]] <- list(
      poi_id = pois$poi_id[i],
      poi_type = pois$poi_type[i],
      lat = pois$lat[i],
      lng = pois$lng[i],
      risk_score = final_norm[i],
      risk_category = category
    )
  }

  list(enhanced = enhanced, only = only)
}

risk_color_hex <- function(score_0_10) {
  # green (#1a9850) -> yellow (#fee08b) -> red (#d73027)
  stops <- list(c(0x1a, 0x98, 0x50), c(0xfe, 0xe0, 0x8b), c(0xd7, 0x30, 0x27))
  t <- max(0, min(1, score_0_10 / 10))
  seg <- if (t < 0.5) 1 else 2
  local_t <- if (t < 0.5) t / 0.5 else (t - 0.5) / 0.5
  c1 <- stops[[seg]]; c2 <- stops[[seg + 1]]
  rgb <- round(c1 + (c2 - c1) * local_t)
  sprintf("#%02x%02x%02x", rgb[1], rgb[2], rgb[3])
}

generate_circle_polygon <- function(lat, lng, radius_m = 50, n_points = 16) {
  m_per_deg_lat <- 111320
  m_per_deg_lng <- 111320 * cos(lat * pi / 180)
  angles <- seq(0, 2 * pi, length.out = n_points + 1)[-(n_points + 1)]
  lapply(angles, function(a) {
    list(
      lat = lat + (radius_m * sin(a)) / m_per_deg_lat,
      lng = lng + (radius_m * cos(a)) / m_per_deg_lng
    )
  })
}

# Baseline road risk: constant low/medium, slightly higher for the HGV-only
# case (longer braking distances raise ambient road risk even with no nearby
# feature), sampled at ~every 4th waypoint to keep file size reasonable.
build_road_heatmap <- function(waypoints, hgv_bias = FALSE) {
  idx <- seq(1, nrow(waypoints), by = max(1, round(nrow(waypoints) / 300)))
  base <- if (hgv_bias) 3.5 else 2.5

  lapply(seq_along(idx), function(i) {
    wp <- idx[i]
    score <- min(10, base + stats::runif(1, -0.5, 1.0))
    list(
      sample_index = i - 1,
      risk_score = round(score, 2),
      color_hex = risk_color_hex(score),
      polygon_coords = generate_circle_polygon(waypoints$lat[wp], waypoints$lng[wp])
    )
  })
}

# Combined heatmap: road baseline blended with proximity to scored POIs.
build_combined_heatmap <- function(waypoints, pois, vehicle_id) {
  idx <- seq(1, nrow(waypoints), by = max(1, round(nrow(waypoints) / 300)))
  vp <- get_vehicle_profile(vehicle_id)
  base <- 2.5 * vp$control_multiplier

  lapply(seq_along(idx), function(i) {
    wp <- idx[i]
    lat <- waypoints$lat[wp]; lng <- waypoints$lng[wp]

    proximity_bonus <- 0
    if (nrow(pois) > 0) {
      d <- sqrt((pois$lat - lat)^2 + (pois$lng - lng)^2) * 111320
      nearby <- d < 150
      if (any(nearby)) proximity_bonus <- max(0, 4 - min(d[nearby]) / 50)
    }

    score <- min(10, base + proximity_bonus + stats::runif(1, -0.3, 0.3))
    list(
      sample_index = i - 1,
      risk_score = round(score, 2),
      color_hex = risk_color_hex(score),
      polygon_coords = generate_circle_polygon(lat, lng)
    )
  })
}

cat("✓ Scenario Exporter module loaded\n")
