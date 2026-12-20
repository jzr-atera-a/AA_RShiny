# R/utils_api_manager.R
# The shared state every module receives as `api_manager`.
#
# This is the union of the fields used by the CAV modules (v5.2) and the
# Atera v4 modules, plus the helper functions Atera v4's route optimizer
# called but that were never defined anywhere in that suite
# (get_charging_points, trigger_route_update, route_to_scenario,
# get_scenarios, load_omniverse_scenarios) -- so its "Calculate route" and
# "Send to simulator" buttons failed with "attempt to apply non-function".

create_api_manager <- function(config, session = NULL, module_loader = NULL) {
  am <- shiny::reactiveValues(
    settings = config,

    # Charging data (Data & Network)
    charging_points = NULL,     # sf POINT layer, EPSG:4326
    charging_source = NULL,     # "osm" | "csv" | "bigquery"
    charging_ready = FALSE,
    bq_project_id = NULL, bq_dataset_id = NULL, bq_table_id = NULL,
    bq_authenticated = FALSE,   # kept for older modules; TRUE once charging data is loaded

    # Road network
    network_data = NULL,
    features = NULL,

    # EV routing
    ev_plan = NULL,
    route_info = NULL,          # Atera v4 shape, derived from ev_plan
    route_version = 0,
    ev_published = NULL,

    # CAV risk pipeline
    cav_waypoints = NULL, cav_route_info = NULL, cav_features = NULL,
    cav_images = NULL, cav_detections = NULL,

    # AV simulation
    omniverse_scenarios = list(),
    selected_scenario = NULL,
    vehicle_config = NULL, sensor_config = NULL, physics_config = NULL,
    isaac_prefill = NULL,
    sim_published = NULL
  )

  am$get_charging_points <- function() shiny::isolate(am$charging_points)

  am$trigger_route_update <- function() {
    am$route_version <- shiny::isolate(am$route_version) + 1
  }

  # Turns an EV route into a pre-filled Isaac Sim query (origin and
  # destination text, plus the conditions), which the Isaac Sim tab picks up.
  am$route_to_scenario <- function(route_info, conditions = list()) {
    if (is.null(route_info)) return(NULL)
    prefill <- list(
      origin = route_info$origin_address,
      destination = route_info$destination_address,
      weather = conditions$weather %||% "clear",
      vehicle = conditions$vehicle %||% NULL
    )
    am$isaac_prefill <- prefill
    prefill
  }

  am$get_scenarios <- function() shiny::isolate(am$omniverse_scenarios) %||% list()

  am$load_omniverse_scenarios <- function(scenarios) {
    am$omniverse_scenarios <- scenarios
  }

  # Adds scenarios, replacing any with the same scenario_id, newest first.
  am$add_scenarios <- function(new) {
    current <- shiny::isolate(am$omniverse_scenarios) %||% list()
    ids <- vapply(new, function(s) as.character(s$scenario_id %||% ""), "")
    keep <- Filter(function(s) !(as.character(s$scenario_id %||% "") %in% ids), current)
    am$omniverse_scenarios <- c(new, keep)
  }

  # Switch the sidebar to another module's tab, by module id.
  am$navigate <- function(module_id) {
    if (is.null(session) || is.null(module_loader)) return(invisible(FALSE))
    tab <- module_loader$tabname_for(module_id)
    if (!is.null(tab)) shinydashboard::updateTabItems(session, "sidebar_menu", tab)
    invisible(!is.null(tab))
  }

  am
}
