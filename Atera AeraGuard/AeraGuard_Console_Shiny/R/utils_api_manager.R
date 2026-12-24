# R/utils_api_manager.R
# What every module receives as `api_manager`: the shared hub (one for the
# whole console), the settings, the project records, and helpers to save
# them and to move between tabs. `hub_tick()` is a reactive that changes
# whenever the hub has news; modules read it to refresh.

create_api_manager <- function(hub, config, session = NULL, module_loader = NULL) {
  am <- shiny::reactiveValues(
    cfg = config,
    hub_version = 0,
    alert_version = 0,
    plan = load_plan(),
    checklists = load_checklists(),
    test_days = store_read("test_days", list()),
    report = store_read("report", list()),
    trial_results = store_read("trial_results", list()),
    flights = store_read("flights", list()),
    gate = store_read("gate", list()),
    siting_layout = NULL,
    cloud_status = "Not signed in",
    records_version = 0,
    site_key = ""
  )
  am$hub <- hub

  # One timer per browser session: advances the demo hub and publishes the
  # hub's version so outputs that depend on it refresh (at most 2 a second).
  # 1.9.1: the hub is still pumped twice a second, but tabs are told to redraw at most every ui_refresh_s (default
  # 1 s): at 2 Hz every visible output redrew twice a second and a slower PC spent its time redrawing.
  ui_every <- max(0.5, as.numeric(config$ui_refresh_s %||% 1))
  last_pub <- 0
  am$start_ticker <- function() {
    shiny::observe({
      shiny::invalidateLater(500)
      hub$pump()
      now <- as.numeric(Sys.time())
      ui_every <- max(0.5, as.numeric(shiny::isolate(am$cfg$ui_refresh_s) %||% 1))
      if (!identical(shiny::isolate(am$hub_version), hub$version) && now - last_pub >= ui_every - 0.05) {
        am$hub_version <- hub$version; last_pub <<- now }
      if (!identical(shiny::isolate(am$alert_version), hub$alert_version)) am$alert_version <- hub$alert_version
      key <- site_key(hub$site)
      if (!identical(shiny::isolate(am$site_key), key)) am$site_key <- key
    })
  }

  am$save_plan <- function(plan) { save_plan(plan); am$plan <- plan }
  am$save_checklists <- function(x) { store_write("checklists", x); am$checklists <- x }
  am$save_test_days <- function(x) { store_write("test_days", x); am$test_days <- x }
  am$save_report <- function(x) { store_write("report", x); am$report <- x }
  am$save_trial_results <- function(x) { store_write("trial_results", x); am$trial_results <- x }
  am$save_flights <- function(x) { store_write("flights", x); am$flights <- x }
  am$save_gate <- function(x) { store_write("gate", x); am$gate <- x }

  am$who <- function() who(shiny::isolate(am$cfg))

  # Re-loads the site (after a site switch or a new test location) and restarts the hub.
  am$reload_site <- function(site_id = NULL) {
    cfg <- shiny::isolate(am$cfg)
    if (!is.null(site_id)) { cfg$site_id <- site_id; hub$settings$site_id <- site_id; am$cfg <- cfg }
    plan <- shiny::isolate(am$plan)
    hub$load_site(cfg$site_id, origin = list(lat = as.numeric(plan$config$test_lat), lon = as.numeric(plan$config$test_lon)))
    hub$start()
  }

  # TRUE while the module's section is the one on screen (reactive: reads the sidebar input)
  am$is_open <- function(module_id) {
    if (is.null(session) || is.null(module_loader)) return(FALSE)
    identical(session$input$sidebar_menu, module_loader$tabname_for(module_id))
  }

  am$navigate <- function(module_id) {
    if (is.null(session) || is.null(module_loader)) return(invisible(FALSE))
    tab <- module_loader$tabname_for(module_id)
    if (is.null(tab)) return(invisible(FALSE))
    shinydashboard::updateTabItems(session, "sidebar_menu", tab)
    invisible(TRUE)
  }

  am
}

site_key <- function(site) if (is.null(site)) "" else sprintf("%s|%.7f|%.7f", site$id, site$origin$lat, site$origin$lon)

# Reads inside a reactive context: depends on the hub's version.
hub_tick <- function(am) am$hub_version
