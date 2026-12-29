# R/project.R
# ------------------------------------------------------------------
# Projects: the storyboard, character reference, story settings, prices, endpoints and
# spend ledger, saved as JSON in projects/. Keys are never saved.
# autosave.json is rewritten whenever a background job finishes, so work survives a crash.
# ------------------------------------------------------------------

shots_empty <- function() {
  data.frame(id = character(), n = integer(), duration = numeric(), camera = character(),
             action = character(), prompt = character(), frame_path = character(),
             video_path = character(), remote_url = character(), status = character(),
             stringsAsFactors = FALSE)
}

shots_from_plan <- function(plan_df) {
  if (nrow(plan_df) == 0) return(shots_empty())
  data.frame(id = paste0("s", sprintf("%02d", plan_df$n), "_", sample.int(99999, nrow(plan_df))),
             n = plan_df$n, duration = plan_df$duration, camera = plan_df$camera,
             action = plan_df$action, prompt = plan_df$prompt,
             frame_path = "", video_path = "", remote_url = "", status = "planned",
             stringsAsFactors = FALSE)
}

project_to_list <- function(st) {
  led <- isolate(st$ledger)
  if (nrow(led) > 0) led$time <- format(led$time, "%Y-%m-%d %H:%M:%S")
  list(
    version = 2,
    saved = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    story = isolate(st$story),
    shots = isolate(st$shots),
    character_ref = isolate(st$character_ref) %||% "",
    last_cut = isolate(st$last_cut) %||% "",
    prices = isolate(st$prices),
    budget = isolate(st$budget),
    endpoints = isolate(st$endpoints),
    ledger = led
  )
}

save_project <- function(st, path) {
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  jsonlite::write_json(project_to_list(st), path, auto_unbox = TRUE, pretty = TRUE,
                       dataframe = "rows", null = "null", na = "string", digits = NA)
  invisible(path)
}

autosave_project <- function(st) save_project(st, file.path(PROJ_DIR, "autosave.json"))

list_projects <- function() {
  f <- list.files(PROJ_DIR, pattern = "\\.json$", full.names = FALSE)
  sub("\\.json$", "", f)
}

safe_project_name <- function(x) {
  x <- gsub("[^A-Za-z0-9 _-]", "", trimws(x))
  if (!nzchar(x)) "project" else x
}

# Reads a project file and writes it into the shared state
load_project <- function(st, path) {
  p <- jsonlite::fromJSON(path, simplifyVector = TRUE)
  sh <- p$shots
  if (is.null(sh) || length(sh) == 0 || !is.data.frame(sh)) sh <- shots_empty()
  for (col in names(shots_empty())) if (!col %in% names(sh)) sh[[col]] <- ""
  sh <- sh[, names(shots_empty())]
  sh$n <- as.integer(sh$n); sh$duration <- as.numeric(sh$duration)
  for (col in c("frame_path", "video_path", "remote_url")) sh[[col]][is.na(sh[[col]]) | sh[[col]] == "NA"] <- ""
  st$shots <- sh
  st$story <- p$story %||% list()
  st$character_ref <- if (nzchar(p$character_ref %||% "") && file.exists(p$character_ref)) p$character_ref else ""
  st$last_cut <- if (nzchar(p$last_cut %||% "") && file.exists(p$last_cut)) p$last_cut else ""
  if (!is.null(p$prices)) st$prices <- utils::modifyList(default_prices(), as.list(p$prices))
  if (!is.null(p$budget)) st$budget <- as.numeric(p$budget)
  if (!is.null(p$endpoints)) st$endpoints <- utils::modifyList(default_endpoints(), as.list(p$endpoints))
  led <- p$ledger
  if (is.data.frame(led) && nrow(led) > 0) {
    led$time <- as.POSIXct(led$time)
    for (col in setdiff(names(ledger_empty()), names(led))) led[[col]] <- if (col == "credits") 0 else ""
    st$ledger <- led[, names(ledger_empty())]
  }
  st$project_loaded <- (isolate(st$project_loaded) %||% 0) + 1
  invisible(TRUE)
}
