# R/store.R — where progress and generated designs are kept.
# Every change is applied in memory at once, written to a local cache file (data/aia_store.rds) and queued for
# BigQuery. When BigQuery is connected (service-account key) the queue is appended to three tables:
#   <project>.<dataset>.aia_events   one row per learning event (quiz, lab run, exit check, checklist tick, visit)
#   <project>.<dataset>.aia_designs  one row per generated architecture design
#   <project>.<dataset>.aia_settings append-only key/value settings (the latest row per key wins)
# Defaults follow the other Atera apps: project atera-2, dataset business_strategy, keys in C:/111_SecA/_q_api
# (or LAT_CRED_DIR). Keys are read in place and never copied or stored. This is a single-user local app.

DATA_DIR <- local({
  d <- Sys.getenv("AIA_DATA_DIR", file.path(APP_DIR, "data"))
  ok <- tryCatch({ dir.create(d, showWarnings = FALSE, recursive = TRUE); file.access(d, 2) == 0 }, error = function(e) FALSE)
  if (!isTRUE(ok)) { d <- file.path(tempdir(), "aia_data"); dir.create(d, showWarnings = FALSE) }
  normalizePath(d)
})
CACHE_FILE <- file.path(DATA_DIR, "aia_store.rds")

ST_SCHEMA <- list(
  events   = c(id = "STRING", ts = "STRING", day = "STRING", kind = "STRING", group_id = "STRING", topic_id = "STRING",
               item = "STRING", score = "FLOAT", max_score = "FLOAT", detail = "STRING"),
  designs  = c(id = "STRING", ts = "STRING", title = "STRING", problem = "STRING", industry = "STRING", template = "STRING",
               source = "STRING", model = "STRING", spec_json = "STRING", narrative_json = "STRING"),
  settings = c(key = "STRING", value = "STRING", ts = "STRING"))

empty_df <- function(t) { s <- ST_SCHEMA[[t]]; as.data.frame(setNames(lapply(s, function(ty) if (ty == "FLOAT") numeric(0) else character(0)), names(s)), stringsAsFactors = FALSE) }

.st <- new.env()
local({
  .st$tables <- list(events = empty_df("events"), designs = empty_df("designs"), settings = empty_df("settings"))
  .st$queue <- list(events = empty_df("events"), designs = empty_df("designs"), settings = empty_df("settings"))
  .st$bq <- list(connected = FALSE, project = Sys.getenv("AIA_BQ_PROJECT", "atera-2"), dataset = Sys.getenv("AIA_BQ_DATASET", "business_strategy"),
                 prefix = Sys.getenv("AIA_BQ_PREFIX", "aia_"), key = NA, email = "", status = "not connected", last_sync = NA, last_error = "")
  .st$log <- character(0)
})
STORE_TICK <- reactiveVal(0)
st_note <- function(...) { m <- paste0(format(Sys.time(), "%H:%M:%S"), "  ", paste0(...)); .st$log <- tail(c(.st$log, m), 200); message("[store] ", paste0(...)) }
st_bump <- function() isolate(STORE_TICK(STORE_TICK() + 1))
new_id <- function() paste0(format(Sys.time(), "%Y%m%d%H%M%OS3"), "-", paste(sample(c(letters, 0:9), 6, TRUE), collapse = ""))

coerce_df <- function(df, t) {
  s <- ST_SCHEMA[[t]]; for (k in names(s)) { if (!k %in% names(df)) df[[k]] <- NA; df[[k]] <- if (s[[k]] == "FLOAT") suppressWarnings(as.numeric(df[[k]])) else as.character(df[[k]]) }
  df[, names(s), drop = FALSE]
}

st_save_local <- function() {
  tryCatch(saveRDS(list(tables = .st$tables, queue = .st$queue, saved = Sys.time()), CACHE_FILE), error = function(e) st_note("local save failed: ", conditionMessage(e)))
}
st_load_local <- function() {
  if (!file.exists(CACHE_FILE)) return(invisible(FALSE))
  x <- tryCatch(readRDS(CACHE_FILE), error = function(e) NULL); if (is.null(x)) return(invisible(FALSE))
  for (t in names(ST_SCHEMA)) { .st$tables[[t]] <- coerce_df(x$tables[[t]] %||% empty_df(t), t); .st$queue[[t]] <- coerce_df(x$queue[[t]] %||% empty_df(t), t) }
  st_note(sprintf("local cache loaded: %d events, %d designs, %d change(s) waiting for BigQuery", nrow(.st$tables$events), nrow(.st$tables$designs), sum(vapply(.st$queue, nrow, 1L))))
  invisible(TRUE)
}

st_add <- function(t, row) {
  df <- coerce_df(as.data.frame(row, stringsAsFactors = FALSE), t)
  .st$tables[[t]] <- rbind(.st$tables[[t]], df); .st$queue[[t]] <- rbind(.st$queue[[t]], df)
  st_save_local(); st_bump()
  if (isTRUE(.st$bq$connected)) later::later(function() bq_flush(), 2)
  invisible(df)
}

# Public API used by the pages
log_event <- function(kind, topic_id = "", item = "", score = NA, max_score = NA, detail = list(), group_id = NULL) {
  st_add("events", list(id = new_id(), ts = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), day = format(Sys.Date()), kind = kind,
                        group_id = group_id %||% (if (nzchar(topic_id) && exists("TOPIC_GROUP") && topic_id %in% names(TOPIC_GROUP)) TOPIC_GROUP[[topic_id]] else ""),
                        topic_id = topic_id, item = item, score = score, max_score = max_score,
                        detail = as.character(jsonlite::toJSON(detail, auto_unbox = TRUE, null = "null"))))
}
events <- function() { STORE_TICK(); .st$tables$events }
designs <- function() { STORE_TICK(); .st$tables$designs }
save_design <- function(d) st_add("designs", c(list(id = new_id(), ts = format(Sys.time(), "%Y-%m-%d %H:%M:%S")), d))
set_setting <- function(key, value) st_add("settings", list(key = key, value = as.character(value), ts = format(Sys.time(), "%Y-%m-%d %H:%M:%S")))
get_setting <- function(key, default = NULL) {
  s <- .st$tables$settings; s <- s[s$key == key, , drop = FALSE]
  if (!nrow(s)) default else s$value[order(s$ts)][nrow(s)]
}

# ── BigQuery ─────────────────────────────────────────────────────────────────
bq_available <- function() requireNamespace("bigrquery", quietly = TRUE) && "bq_auth" %in% getNamespaceExports("bigrquery")
key_dirs <- function() unique(Filter(nzchar, c(Sys.getenv("LAT_CRED_DIR", ""), "C:/111_SecA/_q_api", "C:/111_SecA")))
bq_find_key <- function() {
  for (v in c("AIA_BQ_KEY_FILE", "GOOGLE_APPLICATION_CREDENTIALS")) { k <- Sys.getenv(v, ""); if (nzchar(k) && file.exists(k)) return(list(path = k, from = v)) }
  for (d in key_dirs()) if (dir.exists(d)) for (f in list.files(d, pattern = "\\.json$", full.names = TRUE)) {
    j <- tryCatch(jsonlite::fromJSON(f), error = function(e) NULL)
    if (identical(j$type, "service_account")) return(list(path = f, from = d))
  }
  NULL
}
bq_tbl <- function(t) bigrquery::bq_table(.st$bq$project, .st$bq$dataset, paste0(.st$bq$prefix, t))

bq_connect <- function(key = NULL, project = NULL, dataset = NULL) {
  if (!bq_available()) { .st$bq$status <- "bigrquery is not installed"; .st$bq$last_error <- "install.packages('bigrquery')"; st_bump(); return(FALSE) }
  key <- key %||% bq_find_key()$path
  if (is.null(key) || !file.exists(key)) { .st$bq$status <- "no service-account key found"; .st$bq$last_error <- "Put the key in C:/111_SecA/_q_api, set AIA_BQ_KEY_FILE, or choose a file."; st_bump(); return(FALSE) }
  if (!is.null(project) && nzchar(project)) .st$bq$project <- project
  if (!is.null(dataset) && nzchar(dataset)) .st$bq$dataset <- dataset
  ok <- tryCatch({
    bigrquery::bq_auth(path = key)
    .st$bq$email <- tryCatch(jsonlite::fromJSON(key)$client_email, error = function(e) "")
    ds <- bigrquery::bq_dataset(.st$bq$project, .st$bq$dataset)
    if (!bigrquery::bq_dataset_exists(ds)) bigrquery::bq_dataset_create(ds)
    for (t in names(ST_SCHEMA)) {
      tb <- bq_tbl(t)
      if (!bigrquery::bq_table_exists(tb)) {
        flds <- bigrquery::as_bq_fields(lapply(names(ST_SCHEMA[[t]]), function(k) bigrquery::bq_field(k, ST_SCHEMA[[t]][[k]])))
        bigrquery::bq_table_create(tb, fields = flds); st_note("created table ", paste0(.st$bq$prefix, t))
      }
    }
    # read what BigQuery holds and merge with the local copy (by id; settings by key + ts)
    for (t in names(ST_SCHEMA)) {
      remote <- coerce_df(tryCatch(as.data.frame(bigrquery::bq_table_download(bq_tbl(t), quiet = TRUE)), error = function(e) empty_df(t)), t)
      key_col <- if (t == "settings") paste(remote$key, remote$ts) else remote$id
      local_key <- if (t == "settings") paste(.st$tables[[t]]$key, .st$tables[[t]]$ts) else .st$tables[[t]]$id
      .st$tables[[t]] <- rbind(remote, .st$tables[[t]][!(local_key %in% key_col), , drop = FALSE])
    }
    .st$bq$connected <- TRUE; .st$bq$key <- key; .st$bq$status <- "connected"; .st$bq$last_error <- ""
    st_note("connected to ", .st$bq$project, ".", .st$bq$dataset, " as ", .st$bq$email)
    TRUE
  }, error = function(e) { .st$bq$connected <- FALSE; .st$bq$status <- "connection failed"; .st$bq$last_error <- conditionMessage(e); st_note("connect failed: ", conditionMessage(e)); FALSE })
  if (ok) bq_flush()
  st_save_local(); st_bump(); ok
}

bq_flush <- function() {
  if (!isTRUE(.st$bq$connected)) return(invisible(FALSE))
  n <- 0
  for (t in names(ST_SCHEMA)) {
    q <- .st$queue[[t]]; if (!nrow(q)) next
    ok <- tryCatch({ bigrquery::bq_table_upload(bq_tbl(t), q, write_disposition = "WRITE_APPEND", create_disposition = "CREATE_NEVER", quiet = TRUE); TRUE },
                   error = function(e) { .st$bq$last_error <- conditionMessage(e); st_note("sync failed for ", t, ": ", conditionMessage(e)); FALSE })
    if (ok) { n <- n + nrow(q); .st$queue[[t]] <- empty_df(t) }
  }
  if (n) { .st$bq$last_sync <- Sys.time(); st_note(sprintf("synced %d row(s) to BigQuery", n)) }
  st_save_local(); st_bump(); invisible(TRUE)
}

bq_list_tables <- function(dataset = NULL) {
  if (!isTRUE(.st$bq$connected)) return(character(0))
  tryCatch(vapply(bigrquery::bq_dataset_tables(bigrquery::bq_dataset(.st$bq$project, dataset %||% .st$bq$dataset)), function(x) x$table, ""), error = function(e) character(0))
}
bq_table_schema <- function(dataset, table) {
  tryCatch({ f <- bigrquery::bq_table_fields(bigrquery::bq_table(.st$bq$project, dataset, table)); vapply(f, function(x) paste0(x$name, " ", x$type), "") }, error = function(e) character(0))
}
pending_count <- function() sum(vapply(.st$queue, nrow, 1L))

store_light <- function() {
  STORE_TICK(); b <- .st$bq; pend <- pending_count()
  col <- if (b$connected && !pend) PAL$ok else if (b$connected) PAL$warn else "#94A3B8"
  txt <- if (b$connected && !pend) "BigQuery: all saved" else if (b$connected) sprintf("BigQuery: %d syncing", pend) else sprintf("Saved on this computer \u00B7 %d waiting for BigQuery", pend)
  tags$div(class = "af-light", tags$span(class = "af-dot", style = paste0("background:", col)), txt)
}

st_load_local()
