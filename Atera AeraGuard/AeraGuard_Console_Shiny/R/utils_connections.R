# R/utils_connections.R
# Connection lights (Atera AV Suite 6.1 / Ops Hub pattern): every outside
# service the console uses, checked the first time a group that needs it is
# opened (never all at start-up), kept for the session, with the reason.

CONN_SERVICES <- list(
  hub      = list(label = "Site hub"),
  bigquery = list(label = "BigQuery"),
  drive    = list(label = "Google Drive"),
  maps     = list(label = "Google maps"),
  python   = list(label = "Detector lab (Python)"),
  quest    = list(label = "Quest server (phone)"),
  records  = list(label = "Records folder")
)

CONN_GROUP_NEEDS <- list(
  home = c("records", "hub"), overview = c("hub"), jetson = c("hub", "python"), quest = c("hub", "python"), plan = c("maps", "records"), m1 = c("hub"), ai = c("python", "records"), lab = c("python", "records"),
  m2 = c("hub", "maps"), m3 = c("bigquery", "records"), m4 = c("drive", "quest"), project = c("records"), connections = names(CONN_SERVICES))

conn_result <- function(status, detail) list(status = status, detail = detail, at = Sys.time())

.conn_http <- function(url, path = "", verify = TRUE) {
  if (is.null(url) || !nzchar(url)) return(conn_result("off", "No address set"))
  t0 <- Sys.time()
  r <- tryCatch(httr::GET(paste0(sub("/+$", "", url), path), httr::timeout(3),
                          if (!verify) httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE)), error = function(e) e)
  if (inherits(r, "error")) return(conn_result("fail", conditionMessage(r)))
  ms <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")) * 1000)
  code <- httr::status_code(r)
  if (code < 500) conn_result(if (code < 400 || code %in% c(401, 404)) "ok" else "warn", sprintf("HTTP %d in %d ms", code, ms))
  else conn_result("fail", sprintf("HTTP %d", code))
}

conn_check <- function(id, cfg, hub = NULL) {
  tryCatch(switch(id,
    hub = {
      if (is.null(hub)) conn_result("off", "No hub")
      else if (identical(hub$mode, "demo")) conn_result("ok", "Demo hub (simulated)")
      else if (identical(hub$link, "up")) conn_result("ok", hub$link_message)
      else conn_result(if (identical(hub$link, "connecting")) "warn" else "fail", hub$link_message %||% hub$link)
    },
    bigquery = {
      if (!has_bigquery()) conn_result("off", "Package bigrquery not installed")
      else if (!nzchar(cfg$google$project %||% "")) conn_result("off", "No Google project set (Connections > Google)")
      else if (isTRUE(tryCatch(bigrquery::bq_has_token(), error = function(e) FALSE))) conn_result("ok", paste("Signed in;", cfg$google$project))
      else conn_result("warn", "Not signed in yet (Connections > Google > Sign in)")
    },
    drive = {
      if (!has_drive()) conn_result("off", "Package googledrive not installed")
      else if (!nzchar(cfg$google$drive_root_id %||% "")) conn_result("off", "No shared folder set")
      else if (isTRUE(tryCatch(googledrive::drive_has_token(), error = function(e) FALSE))) conn_result("ok", "Signed in")
      else conn_result("warn", "Not signed in yet")
    },
    maps = {
      if (!nzchar(cfg$google$maps_api_key %||% "")) conn_result("ok", "No Map Tiles key: Esri imagery and OpenStreetMap")
      else if (!is.null(google_tile_url(cfg$google$maps_api_key, cfg$google$map_type %||% "satellite"))) conn_result("ok", "Google Map Tiles session open")
      else conn_result("fail", "Map Tiles key refused or offline; using Esri / OpenStreetMap")
    },
    python = {
      r <- ai_check_cached(cfg)
      if (is.null(r)) conn_result("checking", "Checking Python in the background")
      else if (!isTRUE(r$python_found)) conn_result("off", "Python not found (AI · Detector > Python and models)")
      else if (isTRUE(r$can_train)) conn_result("ok", sprintf("Ultralytics %s, %s", r$ultralytics, if (isTRUE(r$cuda)) "GPU" else "CPU"))
      else conn_result("warn", "Python found; install python_backend/requirements.txt to train")
    },
    quest = {
      # 1.9.1: optional. Not set: off. Set but not answering: "Attention", not a failure (it waited 5 s and logged a WARN
      # every time the group opened).
      r <- .conn_http(cfg$quest_server_url, "/", verify = FALSE)
      if (identical(r$status, "fail")) conn_result("warn", paste("Not reachable (optional):", r$detail)) else r
    },
    records = {
      d <- DATA_DIR; ok <- dir.exists(d) || dir.create(d, recursive = TRUE, showWarnings = FALSE)
      if (ok && file.access(d, 2) == 0) conn_result("ok", paste("Writable:", normalizePath(d, mustWork = FALSE))) else conn_result("fail", paste("Not writable:", d))
    },
    conn_result("off", "Unknown service")),
    error = function(e) conn_result("fail", conditionMessage(e)))
}

conn_colour <- function(status) switch(status, ok = "#1E9E62", warn = "#D68910", fail = "#C0392B", checking = "#00A39A", "#8A99A6")
conn_word <- function(status) switch(status, ok = "Connected", warn = "Attention", fail = "Failed", checking = "Checking", "Off")

conn_lights_ui <- function(results) {
  tags$div(class = "suite-conn",
    tags$div(class = "suite-conn-title", "CONNECTIONS"),
    lapply(names(CONN_SERVICES), function(id) {
      r <- results[[id]] %||% conn_result("off", "Not checked yet (opens with its group)")
      tags$div(class = "suite-conn-row", title = paste0(conn_word(r$status), ": ", r$detail),
               tags$span(class = "suite-conn-dot", style = paste0("background:", conn_colour(r$status))),
               CONN_SERVICES[[id]]$label)
    }),
    actionLink("conn_details", "Details", class = "suite-conn-link"))
}
