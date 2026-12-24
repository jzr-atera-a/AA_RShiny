# R/utils_queue.R
# Automatic BigQuery uploads, like the phone's offline queue: every minute
# (uploads.interval_s) the console sends alerts, evidence items and model
# evaluations it has not sent before. What was sent is remembered in
# data/upload_state.json, so a failed attempt (no network, expired sign-in)
# is simply retried next time. Off by default (uploads.auto_bigquery).

upload_state <- function() store_read("upload_state", list(alerts = list(), evidence = list(), evaluations = list(), last = "", last_error = "", sent_total = 0))

upload_pending <- function(hub) {
  s <- upload_state()
  ev <- ai_evaluations()
  list(alerts = hub$alerts[!(hub$alerts$id %in% unlist(s$alerts)), , drop = FALSE],
       evidence = Filter(function(i) !(i$id %in% unlist(s$evidence)), hub$evidence),
       evaluations = if (nrow(ev)) ev[!(paste(ev$model_version, ev$evaluated_at, ev$condition_label) %in% unlist(s$evaluations)), , drop = FALSE] else ev)
}

# One attempt. Returns a short status string.
upload_now <- function(hub, cfg) {
  s <- upload_state()
  g <- cfg$google
  if (!has_bigquery()) return("bigrquery not installed")
  if (!nzchar(g$project %||% "")) return("No Google project set")
  p <- upload_pending(hub)
  demo <- identical(hub$mode, "demo"); site <- hub$site$id %||% ""
  res <- tryCatch({
    n <- 0
    if (nrow(p$alerts)) { n <- n + bq_insert(g$project, g$dataset, "alerts", bq_rows_alerts(p$alerts, site, demo)); s$alerts <- c(s$alerts, as.list(p$alerts$id)) }
    if (length(p$evidence)) { n <- n + bq_insert(g$project, g$dataset, "evidence_items", bq_rows_evidence(p$evidence, site, demo)); s$evidence <- c(s$evidence, lapply(p$evidence, `[[`, "id")) }
    if (nrow(p$evaluations)) { n <- n + bq_insert(g$project, g$dataset, "model_evaluations", bq_rows_model_evaluations(p$evaluations))
      s$evaluations <- c(s$evaluations, as.list(paste(p$evaluations$model_version, p$evaluations$evaluated_at, p$evaluations$condition_label))) }
    s$sent_total <- (s$sent_total %||% 0) + n; s$last_error <- ""
    sprintf("%d rows sent", n)
  }, error = function(e) { s$last_error <- conditionMessage(e); paste("Failed, will retry:", conditionMessage(e)) })
  s$last <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  store_write("upload_state", s)
  res
}

# Started once from global.R; re-arms itself.
start_upload_loop <- function(hub, cfg_fun) {
  if (!requireNamespace("later", quietly = TRUE)) return(invisible(FALSE))
  tick <- function() {
    cfg <- cfg_fun()
    if (isTRUE(cfg$uploads$auto_bigquery)) {
      r <- upload_now(hub, cfg)
      if (!startsWith(r, "0 rows")) hub$note(paste("BigQuery upload:", r), if (startsWith(r, "Failed")) "warn" else "info")
    }
    later::later(tick, as.numeric(cfg$uploads$interval_s %||% 60))
  }
  later::later(tick, 10)
  invisible(TRUE)
}
