# R/utils_config.R
# Suite configuration: config/suite_config.yml, overridden by environment
# variables. Replaces the addresses Atera v3/v4 hard-coded in module code
# (localhost:5000, 127.0.0.1:8443, 192.168.100.3, project "atera-2").

`%||%` <- function(x, y) if (is.null(x) || length(x) == 0 || identical(x, "")) y else x

.config_env_map <- c(
  isaac_flask_url  = "ATERA_ISAAC_URL",
  quest_server_url = "ATERA_QUEST_URL",
  osrm_url         = "ATERA_OSRM_URL",
  nominatim_url    = "ATERA_NOMINATIM_URL",
  overpass_url     = "ATERA_OVERPASS_URL"
)

load_suite_config <- function(path = file.path("config", "suite_config.yml")) {
  cfg <- if (file.exists(path)) yaml::read_yaml(path) else list()
  defaults <- list(
    isaac_flask_url  = "http://localhost:5000",
    quest_server_url = "https://192.168.100.10:8443",
    osrm_url         = "https://router.project-osrm.org",
    nominatim_url    = "https://nominatim.openstreetmap.org",
    overpass_url     = "https://overpass-api.de/api/interpreter",
    http_user_agent  = "AteraAVSuite/6.0",
    bigquery         = list(project = "", dataset = "", table = "")
  )
  cfg <- utils::modifyList(defaults, cfg)
  for (key in names(.config_env_map)) {
    v <- Sys.getenv(.config_env_map[[key]], unset = "")
    if (nzchar(v)) cfg[[key]] <- v
  }
  for (k in c("project", "dataset", "table")) {
    v <- Sys.getenv(paste0("ATERA_BQ_", toupper(k)), unset = "")
    if (nzchar(v)) cfg$bigquery[[k]] <- v
  }
  # Trailing slashes make paste0(url, "/status") produce "//status".
  for (key in names(.config_env_map)) cfg[[key]] <- sub("/+$", "", cfg[[key]])
  cfg
}
