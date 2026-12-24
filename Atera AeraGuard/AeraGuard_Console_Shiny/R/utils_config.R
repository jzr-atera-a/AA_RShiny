# R/utils_config.R
# Console settings: config/console_config.yml, overridden by environment
# variables, editable for the running console. Same fields as the phone's
# Connections tabs.

`%||%` <- function(x, y) if (is.null(x) || length(x) == 0 || (length(x) == 1 && is.character(x) && identical(x, ""))) y else x

.env_map <- c(site_id = "AERAGUARD_SITE", hub_url = "AERAGUARD_HUB_URL", hub_token = "AERAGUARD_HUB_TOKEN",
              person_name = "AERAGUARD_PERSON", quest_server_url = "AERAGUARD_QUEST_URL",
              hub_cert_sha256 = "AERAGUARD_HUB_CERT_SHA256", hub_cert_pem = "AERAGUARD_HUB_CERT_PEM")
.env_google <- c(project = "AERAGUARD_GCP_PROJECT", dataset = "AERAGUARD_BQ_DATASET", drive_root_id = "AERAGUARD_DRIVE_ROOT",
                 maps_api_key = "AERAGUARD_MAPS_KEY")

load_console_config <- function(path = file.path("config", "console_config.yml")) {
  defaults <- list(demo_mode = TRUE, site_id = "hurn_test_range", hub_url = "wss://192.168.100.30:8444/live", hub_token = "", hub_cert_sha256 = "", hub_cert_pem = "",
                   fixed_level = NULL, person_name = "", alert_sound = FALSE, quest_server_url = "",
                   google = list(project = "", dataset = "aeraguard", location = "europe-west2", drive_root_id = "",
                                 maps_api_key = "", map_type = "satellite"),
                   ai = list(python_path = "", base_model = "yolo11n.pt"),
                   auth = list(enabled = FALSE, users = list()),
                   uploads = list(auto_bigquery = FALSE, interval_s = 60))
  cfg <- if (file.exists(path)) yaml::read_yaml(path) else list()
  cfg <- utils::modifyList(defaults, cfg %||% list())
  for (k in names(.env_map)) { v <- Sys.getenv(.env_map[[k]], ""); if (nzchar(v)) cfg[[k]] <- v }
  for (k in names(.env_google)) { v <- Sys.getenv(.env_google[[k]], ""); if (nzchar(v)) cfg$google[[k]] <- v }
  d <- Sys.getenv("AERAGUARD_DEMO", "")
  if (nzchar(d)) cfg$demo_mode <- tolower(d) %in% c("1", "true", "yes")
  a <- Sys.getenv("AERAGUARD_AUTO_BQ", "")
  if (nzchar(a)) cfg$uploads$auto_bigquery <- tolower(a) %in% c("1", "true", "yes")
  py <- Sys.getenv("AERAGUARD_PYTHON", "")
  if (nzchar(py)) cfg$ai$python_path <- py
  if (!is.null(cfg$fixed_level) && !(cfg$fixed_level %in% 1:8)) cfg$fixed_level <- NULL
  cfg
}

who <- function(cfg) if (nzchar(cfg$person_name %||% "")) cfg$person_name else "AeraGuard console"

# ---- 1.9.1: console settings kept between restarts (Connections > Settings) ------------------------------------------
# Only settings with no secret in them. They are kept in DATA_DIR/console_settings.json and laid over
# config/console_config.yml when the console starts.
SETTINGS_DEFAULTS <- list(
  demo_alerts = FALSE,       # the demo hub raises staff alerts (off when the console starts: switch on in Settings)
  alert_sound = FALSE,       # beep on a new alert
  alert_notify = FALSE,      # browser notification on a new alert
  alert_banner = TRUE,       # the red banner at the top of every page
  ui_refresh_s = 1,          # tabs redraw at most this often
  scene_refresh_s = 3,       # Jetson · Live > 3D prison redraw
  map_default = "Satellite", # first base layer on every map
  python_path = "",          # python.exe for the labs and the detector (empty: found automatically)
  person_name = "")          # name written on acknowledgements

settings_read <- function() utils::modifyList(SETTINGS_DEFAULTS, store_read("console_settings", list()) %||% list())

settings_save <- function(x) {
  cur <- store_read("console_settings", list()) %||% list()
  x <- x[names(x) %in% names(SETTINGS_DEFAULTS)]
  store_write("console_settings", utils::modifyList(cur, x))
  if (exists("CONSOLE_CONFIG", envir = .GlobalEnv)) assign("CONSOLE_CONFIG", utils::modifyList(get("CONSOLE_CONFIG", envir = .GlobalEnv), x), envir = .GlobalEnv)
  invisible(x)
}

apply_saved_settings <- function(cfg) {
  s <- store_read("console_settings", list()) %||% list()
  s <- s[names(s) %in% names(SETTINGS_DEFAULTS)]
  for (k in names(SETTINGS_DEFAULTS)) if (is.null(cfg[[k]])) cfg[[k]] <- SETTINGS_DEFAULTS[[k]]
  if (!nzchar(s$person_name %||% "")) s$person_name <- NULL
  if (nzchar(s$python_path %||% "")) cfg$ai$python_path <- s$python_path
  s$python_path <- NULL
  utils::modifyList(cfg, s)
}
