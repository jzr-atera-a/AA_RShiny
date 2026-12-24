# Loads the console's plain-R core for the tests (same files global.R sources).
root <- normalizePath(file.path("..", ".."))
old <- setwd(root)
for (f in c("R/utils_config.R", "R/module_loader.R", "R/utils_geo.R", "R/utils_site.R", "R/utils_twin.R", "R/utils_live_feed.R",
            "R/utils_evidence.R", "R/utils_demo_hub.R", "R/utils_hub.R", "R/utils_metrics.R", "R/utils_equipment.R", "R/utils_store.R", "R/utils_google.R", "R/utils_yolo.R", "R/utils_safe.R", "R/utils_queue.R", "R/utils_auth.R",
            "R/app_log.R", "R/app_extras.R", "R/utils_nav.R", "R/utils_connections.R", "R/utils_offline_cache.R", "R/utils_audit.R", "R/utils_wrap.R", "R/utils_lab.R", "R/utils_jetson.R", "R/utils_drone.R", "R/utils_quest.R", "R/utils_story.R", "R/utils_revision.R", "R/utils_fusion.R", "R/utils_flightlogs.R", "R/utils_isaac.R", "R/utils_cost.R", "R/utils_project.R", "R/utils_simhw.R")) source(f)
options(atera.log.console = FALSE)
equipment_defaults(file.path(root, "config", "equipment_defaults.json"))
setwd(old)
site_demo <- load_site(file.path(root, "sites", "site_demo.json"))
site_hurn <- load_site(file.path(root, "sites", "hurn_test_range.json"))
ui_pkgs <- c("shiny", "shinydashboard", "DT", "plotly", "leaflet")
have_ui <- all(vapply(ui_pkgs, requireNamespace, TRUE, quietly = TRUE))
