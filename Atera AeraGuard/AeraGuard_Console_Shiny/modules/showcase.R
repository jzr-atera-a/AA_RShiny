# modules/showcase.R -- M4 > Showcase
# April 2027 Safer Streets showcase: the Quest 3 scenario (the phone serves
# the viewer; the console prepares the scenario JSON from the site and the
# recorded tracks) and short talking points from the records.

showcase_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(
    column(6, section_box("Quest 3 scenario", icon_name = "vr-cardboard",
      p("The phone's Quest server shows the site, walls, sensors, tracks and drop zones in WebXR. Download the scenario here and load it on the phone, or open the viewer on the phone's address."),
      downloadButton(ns("scenario"), "Download scenario (JSON)"), uiOutput(ns("quest_link")))),
    column(6, section_box("Talking points", icon_name = "bullhorn", uiOutput(ns("points"))))))
}

showcase_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    output$scenario <- downloadHandler(filename = function() "AeraGuard_showcase_scenario.json", content = function(f) {
      s <- hub$site; h <- utils::tail(hub$history, 5000)
      sc <- list(schema = "aeraguard.quest_scenario.v1", site = s$name, demo = hub$mode == "demo", origin = s$origin,
                 walls = lapply(s$walls, function(w) list(id = w$id, height_m = w$height_m, points = unname(split(w$pts, row(w$pts))))),
                 areas = lapply(site_areas(s), function(a) list(id = a$id, name = a$name, points = unname(split(a$pts, row(a$pts))))),
                 sensors = lapply(sensor_list(s), function(x) x[c("id", "name", "type", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")]),
                 tracks = lapply(split(h, h$track_id), function(t) list(id = t$track_id[1], cls = t$cls[nrow(t)], points = unname(split(as.matrix(t[, c("time", "x", "y", "alt_m")]), seq_len(nrow(t)))))))
      writeLines(jsonlite::toJSON(sc, auto_unbox = TRUE, digits = 7), f)
    })
    output$quest_link <- renderUI(p(tags$a(href = am$cfg$quest_server_url, target = "_blank", am$cfg$quest_server_url), " (needs the phone's token)"))
    output$points <- renderUI({
      p0 <- am$plan; k <- kit_summary(p0$items); m <- compute_metrics(hub$site, hub$history, hub$truth(), hub$alerts)
      tags$ul(tags$li("Sees drones by their airframe (thermal, daylight, acoustic), so fibre-optic, cellular and GPS-free drones are covered."),
              tags$li(sprintf("Nothing transmits: %s, no jamming, prison communications untouched.", if (length(k$rf_emitters) == 0) "no Ofcom licence" else "licence position agreed")),
              tags$li("Tells staff which wall was crossed, where the drone is heading and the likely drop."),
              tags$li(sprintf("Median crossing-to-alert time %s%s.", if (is.na(m$median_latency)) "-" else sprintf("%.1f s", m$median_latency), if (hub$mode == "demo") " (demo)" else "")),
              tags$li("Open SAPIENT design: prisons can reuse sensors they already own."),
              tags$li(sprintf("Trial kit about %s of equipment; the siting planner sets the fewest sensors per site.", gbp(k$materials_gbp))))
    })
  })
}
