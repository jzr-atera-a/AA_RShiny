# R/utils_google.R
# Google Cloud for the console, on Atera Analytics' project (the same one the
# phones write to): BigQuery through `bigrquery`, Drive through `googledrive`,
# map tiles through the Map Tiles API. All three packages are optional; each
# only gates its own features, so the console starts without them.

BQ_SCHEMA <- NULL
bq_schema <- function() {
  if (is.null(BQ_SCHEMA)) BQ_SCHEMA <<- jsonlite::fromJSON(file.path("config", "bigquery_schema.json"), simplifyVector = FALSE)
  BQ_SCHEMA
}

DRIVE_FOLDERS <- c("01 Gate and M1", "02 Prototype M2", "03 Self-verification M3", "04 Trials M4",
                   "05 Monitoring Officer packs", "06 Evidence exports")

has_bigquery <- function() requireNamespace("bigrquery", quietly = TRUE)
has_drive <- function() requireNamespace("googledrive", quietly = TRUE)

bq_ddl <- function(project, dataset) {
  vapply(bq_schema()$ddl, function(s) gsub("{dataset}", paste0("`", project, ".", dataset, "`"), s, fixed = TRUE), "")
}

# Signs in once per R process (browser or GCE/Workload credentials).
bq_auth <- function(email = NULL) {
  if (!has_bigquery()) stop("Install the 'bigrquery' package to use BigQuery")
  bigrquery::bq_auth(email = email %||% gargle::gargle_oauth_email())
  TRUE
}

bq_create_tables <- function(project, dataset, location = "europe-west2") {
  if (!has_bigquery()) stop("Install the 'bigrquery' package to use BigQuery")
  ds <- bigrquery::bq_dataset(project, dataset)
  if (!bigrquery::bq_dataset_exists(ds)) bigrquery::bq_dataset_create(ds, location = location)
  n <- 0
  for (sql in bq_ddl(project, dataset)) { bigrquery::bq_project_query(project, sql); n <- n + 1 }
  n
}

bq_insert <- function(project, dataset, table, df) {
  if (!has_bigquery()) stop("Install the 'bigrquery' package to use BigQuery")
  if (nrow(df) == 0) return(0)
  bigrquery::bq_table_upload(bigrquery::bq_table(project, dataset, table), df, write_disposition = "WRITE_APPEND")
  nrow(df)
}

bq_query <- function(project, dataset, sql, params = list()) {
  if (!has_bigquery()) stop("Install the 'bigrquery' package to use BigQuery")
  sql <- gsub("FROM v_", paste0("FROM `", project, ".", dataset, "`.v_"), sql, fixed = TRUE)
  sql <- gsub("JOIN sensors", paste0("JOIN `", project, ".", dataset, "`.sensors"), sql, fixed = TRUE)
  sql <- gsub("FROM model_evaluations", paste0("FROM `", project, ".", dataset, "`.model_evaluations"), sql, fixed = TRUE)
  bigrquery::bq_table_download(bigrquery::bq_project_query(project, sql, parameters = params))
}

# Rows the console sends to BigQuery from the hub records (demo rows flagged).
bq_rows_alerts <- function(alerts, site_id, demo) {
  if (nrow(alerts) == 0) return(data.frame())
  data.frame(alert_id = alerts$id, site_id = site_id, track_id = alerts$track, text = alerts$text,
             crossed_at = alerts$crossed_at, sent_at = alerts$sent_at, ack_by = alerts$ack_by, ack_at = alerts$ack_at, demo = demo)
}

bq_rows_evidence <- function(items, site_id, demo) {
  if (length(items) == 0) return(data.frame())
  data.frame(evidence_id = vapply(items, `[[`, "", "id"), time = as.POSIXct(vapply(items, function(i) as.numeric(parse_time(i$time)), 0), origin = "1970-01-01", tz = "UTC"),
             site_id = site_id, track_id = vapply(items, `[[`, "", "track"), sensor_id = vapply(items, `[[`, "", "sensor"),
             class = vapply(items, `[[`, "", "cls"), confidence = vapply(items, function(i) i$confidence, 0),
             lat = vapply(items, function(i) i$lat, 0), lon = vapply(items, function(i) i$lon, 0), image_path = NA_character_,
             prev_hash = vapply(items, `[[`, "", "prev_hash"), hash = vapply(items, `[[`, "", "hash"), demo = demo)
}

drive_ensure_folders <- function(root_id) {
  if (!has_drive()) stop("Install the 'googledrive' package to use Drive")
  root <- googledrive::as_id(root_id)
  have <- googledrive::drive_ls(root, type = "folder")$name
  made <- 0
  for (f in setdiff(DRIVE_FOLDERS, have)) { googledrive::drive_mkdir(f, path = root); made <- made + 1 }
  made
}

drive_upload_text <- function(root_id, folder, name, text) {
  if (!has_drive()) stop("Install the 'googledrive' package to use Drive")
  sub <- googledrive::drive_ls(googledrive::as_id(root_id), type = "folder")
  target <- sub[sub$name == folder, ]
  if (nrow(target) == 0) stop("Folder not found: ", folder)
  tmp <- file.path(tempdir(), name); writeLines(text, tmp)
  googledrive::drive_upload(tmp, path = googledrive::as_id(target$id[1]), name = name, overwrite = TRUE)
  invisible(TRUE)
}

drive_list <- function(root_id, folder) {
  if (!has_drive()) return(data.frame())
  sub <- googledrive::drive_ls(googledrive::as_id(root_id), type = "folder")
  target <- sub[sub$name == folder, ]
  if (nrow(target) == 0) return(data.frame())
  f <- googledrive::drive_ls(googledrive::as_id(target$id[1]))
  data.frame(name = f$name, id = f$id, stringsAsFactors = FALSE)
}

# Google Map Tiles API: a session per process, then the 2D tile template.
.tile_cache <- new.env()
# map_type: roadmap (the usual Google map), satellite, hybrid (satellite with roads and labels) or terrain.
google_tile_url <- function(key, map_type = "satellite") {
  if (!nzchar(key %||% "")) return(NULL)
  ck <- paste(key, map_type)
  if (!is.null(.tile_cache[[ck]])) return(.tile_cache[[ck]])
  # 1.9.1: a refused or offline session is not asked again for 10 minutes (each try waited up to 10 s per map).
  fk <- paste0("fail:", ck)
  if (!is.null(.tile_cache[[fk]]) && difftime(Sys.time(), .tile_cache[[fk]], units = "secs") < 600) return(NULL)
  body <- switch(map_type,
    hybrid  = list(mapType = "satellite", layerTypes = list("layerRoadmap")),
    terrain = list(mapType = "terrain", layerTypes = list("layerRoadmap")),
    list(mapType = if (map_type %in% c("roadmap", "satellite")) map_type else "satellite"))
  body <- c(body, list(language = "en-GB", region = "GB"))
  r <- tryCatch(httr::POST(paste0("https://tile.googleapis.com/v1/createSession?key=", key), encode = "json",
                           body = body, httr::timeout(6)),
                error = function(e) NULL)
  if (is.null(r) || httr::status_code(r) != 200) { .tile_cache[[fk]] <- Sys.time(); return(NULL) }
  session <- httr::content(r)$session
  url <- paste0("https://tile.googleapis.com/v1/2dtiles/{z}/{x}/{y}?session=", session, "&key=", key)
  .tile_cache[[ck]] <- url
  url
}
