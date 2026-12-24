# R/utils_audit.R
# Write audit (Atera AV Suite 6.1 / Ops Hub [Audit] trace): one JSON line per
# change the console makes, in data/_audit.log: BigQuery uploads and table
# creation, Drive uploads and folders, saved records (plan, checklists, gate,
# test days, report, results, flights), alert acknowledgements, training and
# export jobs. Hooked by wrapping functions, so modules did not change.
# Viewed in Connections > System > Audit.

audit_path <- function() { dir.create(DATA_DIR, showWarnings = FALSE, recursive = TRUE); file.path(DATA_DIR, "_audit.log") }

audit_user <- function() {
  u <- tryCatch(shiny::getDefaultReactiveDomain()$userData$who, error = function(e) NULL)
  u %||% Sys.getenv("USER", Sys.getenv("USERNAME", ""))
}

audit_log <- function(action, target, ok = TRUE, detail = "") {
  tryCatch({
    line <- jsonlite::toJSON(list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), action = action, target = target,
                                  ok = isTRUE(ok), detail = detail, user = audit_user()), auto_unbox = TRUE)
    cat(line, "\n", file = audit_path(), append = TRUE, sep = "")
    if (exists("app_log")) app_log("Audit", action, " ", target, if (nzchar(detail)) paste0(" - ", detail), level = if (isTRUE(ok)) "INFO" else "WARN")
  }, error = function(e) NULL)
  invisible(NULL)
}

audit_read <- function(n = 500) {
  p <- audit_path()
  empty <- data.frame(time = character(), action = character(), target = character(), ok = logical(), detail = character(), user = character(), stringsAsFactors = FALSE)
  if (!file.exists(p)) return(empty)
  lines <- utils::tail(readLines(p, warn = FALSE), n)
  rows <- lapply(rev(lines), function(l) tryCatch(as.data.frame(jsonlite::fromJSON(l), stringsAsFactors = FALSE), error = function(e) NULL))
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(empty)
  do.call(rbind, lapply(rows, function(r) r[, intersect(names(empty), names(r)), drop = FALSE]))
}

.wrap_once <- function(name, wrapper) {
  if (!exists(name, envir = .GlobalEnv)) return(invisible(FALSE))
  f <- get(name, envir = .GlobalEnv)
  if (isTRUE(attr(f, "atera_wrapped"))) return(invisible(FALSE))
  w <- wrapper(f); attr(w, "atera_wrapped") <- TRUE
  assign(name, w, envir = .GlobalEnv)
  invisible(TRUE)
}

install_audit_hooks <- function() {
  .wrap_once("store_write", function(f) function(name, value) {
    r <- f(name, value)
    if (!name %in% c("upload_state")) audit_log("save", name)
    r
  })
  .wrap_once("bq_insert", function(f) function(project, dataset, table, df) {
    r <- tryCatch(f(project, dataset, table, df), error = function(e) { audit_log("bigquery_insert", table, FALSE, conditionMessage(e)); stop(e) })
    if (r > 0) audit_log("bigquery_insert", paste0(dataset, ".", table), detail = paste(r, "rows"))
    r
  })
  .wrap_once("bq_create_tables", function(f) function(project, dataset, location = "europe-west2") {
    r <- f(project, dataset, location); audit_log("bigquery_create_tables", paste0(project, ".", dataset), detail = paste(r, "statements")); r
  })
  .wrap_once("drive_upload_text", function(f) function(root_id, folder, name, text) {
    r <- f(root_id, folder, name, text); audit_log("drive_upload", paste0(folder, "/", name)); r
  })
  .wrap_once("drive_ensure_folders", function(f) function(root_id) { r <- f(root_id); audit_log("drive_folders", root_id, detail = paste(r, "created")); r })
  # Pass every other argument through (script = ... for the lab backend), so the wrapper never narrows the API.
  .wrap_once("ai_start_job", function(f) function(kind, args, cfg = NULL, label = kind, ...) {
    r <- f(kind, args, cfg, label, ...)
    audit_log(paste0("job_", kind), label, ok = isTRUE(r$ok), detail = r$job$id %||% r$error %||% "")
    r
  })
  invisible(TRUE)
}
