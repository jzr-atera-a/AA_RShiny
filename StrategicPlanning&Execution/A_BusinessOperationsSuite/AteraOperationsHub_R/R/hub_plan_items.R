# ============================================================================================================
# R/hub_plan_items.R  (1.4.30) - keep what the Plans & Calendar tabs produce that used to be lost after the session
#   Travel itineraries (Travel Planning), Zoom invitations read (Zoom Schedule) and events put in the Titan
#   calendar (Events to Calendar) are saved to:
#     * a local log  <content root>/_hub_data/plan_items.json   (always)
#     * BigQuery     <project>.<dataset>.plan_items           (when Plans & Calendar is connected; created once,
#                                                              CREATE TABLE IF NOT EXISTS - nothing else is touched)
#   hub_plan_items() reads them back (Generate Schedule uses them as fixed points for the day).
# ============================================================================================================

hub_plan_file <- function() file.path(content_root(), "_hub_data", "plan_items.json")

hub_plan_items <- function(kind = NULL, from = NULL, to = NULL) {
  f <- hub_plan_file(); if (!file.exists(f)) return(data.frame())
  x <- tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list())
  if (!length(x)) return(data.frame())
  d <- do.call(rbind, lapply(x, function(r) data.frame(id = r$id %||% "", kind = r$kind %||% "", title = r$title %||% "",
    item_date = r$item_date %||% "", start = r$start %||% "", ref = r$ref %||% "", saved = r$saved %||% "", stringsAsFactors = FALSE)))
  if (!is.null(kind)) d <- d[d$kind %in% kind, , drop = FALSE]
  dd <- suppressWarnings(as.Date(d$item_date))
  if (!is.null(from)) d <- d[!is.na(dd) & dd >= as.Date(from), , drop = FALSE]
  dd <- suppressWarnings(as.Date(d$item_date))
  if (!is.null(to)) d <- d[!is.na(dd) & dd <= as.Date(to), , drop = FALSE]
  d
}

hub_plan_bq <- function(api_manager, row) {
  m <- tryCatch(hub_commit_mgr(api_manager), error = function(e) NULL) %||% api_manager
  if (is.null(m) || !isTRUE(m$bq_authenticated) || is.null(m$bq_project_id)) return(FALSE)
  tbl <- paste0(m$bq_project_id, ".", m$bq_dataset_id %||% "business_strategy", ".plan_items")
  tryCatch({
    bigrquery::bq_project_query(m$bq_project_id, sprintf(paste(
      "CREATE TABLE IF NOT EXISTS `%s` (id STRING, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(), kind STRING,",
      "title STRING, item_date STRING, start_time STRING, ref STRING, details STRING, payload STRING)"), tbl))
    bigrquery::bq_table_upload(bigrquery::as_bq_table(tbl), as.data.frame(row[c("id", "kind", "title", "item_date", "start_time", "ref", "details", "payload")]),
                               write_disposition = "WRITE_APPEND", create_disposition = "CREATE_NEVER")
    TRUE
  }, error = function(e) { cat("[PLANS] BigQuery save failed (kept locally):", conditionMessage(e), "\n"); FALSE })
}

# kind: "travel" | "zoom" | "calendar". Returns list(local = TRUE, bigquery = TRUE/FALSE).
hub_plan_save <- function(api_manager, kind, title, item_date = "", start = "", ref = "", details = "", payload = "") {
  id <- if (requireNamespace("uuid", quietly = TRUE)) uuid::UUIDgenerate() else paste0(kind, "-", format(Sys.time(), "%Y%m%d%H%M%OS3"))
  d <- suppressWarnings(as.Date(as.character(item_date)[1])); item_date <- if (is.na(d)) "" else format(d)
  row <- list(id = id, kind = kind, title = substr(as.character(title %||% "")[1], 1, 300), item_date = item_date,
              start_time = as.character(start %||% "")[1], ref = as.character(ref %||% "")[1],
              details = substr(as.character(details %||% "")[1], 1, 20000), payload = substr(as.character(payload %||% "")[1], 1, 900000))
  f <- hub_plan_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  x <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
  x[[length(x) + 1]] <- list(id = id, kind = kind, title = row$title, item_date = item_date, start = row$start_time, ref = row$ref,
                             saved = format(Sys.time(), "%Y-%m-%d %H:%M"), details = substr(row$details, 1, 2000))
  tryCatch(writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE), f), error = function(e) NULL)
  invisible(list(local = TRUE, bigquery = hub_plan_bq(api_manager, row), id = id))
}

# ---- the day's fixed points for Generate Schedule (1.4.30) ---------------------------------------------------
# include: any of "events" (saved events on that date), "commitments" (deadline that day or overdue, not done),
#          "followups" (follow-ups from sent messages, due that day or overdue), "plans" (Zoom / calendar / travel
#          items saved for that date). Returns a data.frame(kind, when, what).
hub_day_fixed_points <- function(api_manager, date, include = c("events", "commitments", "followups", "plans")) {
  date <- as.Date(date); out <- data.frame(kind = character(0), when = character(0), what = character(0), stringsAsFactors = FALSE)
  add <- function(k, w, x) if (length(x)) out <<- rbind(out, data.frame(kind = k, when = w, what = x, stringsAsFactors = FALSE))
  m <- tryCatch(hub_commit_mgr(api_manager), error = function(e) NULL) %||% api_manager
  bq <- !is.null(m) && isTRUE(m$bq_authenticated)
  if ("events" %in% include && bq) tryCatch({
    m$bq_need("events")
    e <- m$bq_query(sprintf("SELECT event_name, event_time, venue_name, city FROM `%s` WHERE STARTS_WITH(CAST(event_date AS STRING), '%s') LIMIT 20",
                            m$bq_full_table_events, format(date)))
    if (!is.null(e) && nrow(e)) add("Event", as.character(e$event_time %||% ""), paste0(e$event_name, ifelse(nzchar(paste(e$venue_name)), paste0(" (", e$venue_name, ", ", e$city, ")"), "")))
  }, error = function(e) cat("[PLAN] events not read:", conditionMessage(e), "\n"))
  if (any(c("commitments", "followups") %in% include) && bq) tryCatch({
    c0 <- m$bq_get_commitments(500)
    if (!is.null(c0) && nrow(c0)) {
      dl <- suppressWarnings(as.Date(substr(as.character(c0$deadline), 1, 10)))
      open <- !tolower(as.character(c0$status)) %in% c("done", "completed", "complete", "cancelled")
      due <- !is.na(dl) & dl <= date & open
      fu <- tolower(as.character(c0$sector)) == "follow-up"
      if ("commitments" %in% include) { k <- due & !fu; add("Commitment", ifelse(dl[k] < date, paste("overdue since", format(dl[k], "%d %b")), "due today"), as.character(c0$description[k])) }
      if ("followups" %in% include) { k <- due & fu; add("Follow-up", ifelse(dl[k] < date, paste("overdue since", format(dl[k], "%d %b")), "due today"), as.character(c0$description[k])) }
    }
  }, error = function(e) cat("[PLAN] commitments not read:", conditionMessage(e), "\n"))
  if ("plans" %in% include) {
    p <- tryCatch(hub_plan_items(c("zoom", "calendar", "travel"), date, date), error = function(e) data.frame())
    # trips cover several days: ref is "YYYY-MM-DD to YYYY-MM-DD"
    tr <- tryCatch(hub_plan_items("travel"), error = function(e) data.frame())
    if (nrow(tr)) { a <- suppressWarnings(as.Date(substr(tr$ref, 1, 10))); b <- suppressWarnings(as.Date(substr(tr$ref, 15, 24)))
      k <- !is.na(a) & !is.na(b) & a <= date & b >= date
      if (any(k)) { tr$title[k] <- paste0(tr$title[k], " (day ", as.integer(date - a[k]) + 1, " of ", as.integer(b[k] - a[k]) + 1, ")"); p <- if (nrow(p)) rbind(p, tr[k, names(p), drop = FALSE]) else tr[k, , drop = FALSE] } }
    if (nrow(p)) p <- p[!duplicated(p$id), , drop = FALSE]
    if (nrow(p)) add(c(zoom = "Zoom meeting", calendar = "Calendar", travel = "Travel")[p$kind], p$start, p$title)
  }
  out[!duplicated(paste(out$kind, out$what)), , drop = FALSE]
}
hub_day_fixed_points_text <- function(fp) {
  if (is.null(fp) || !nrow(fp)) return("")
  paste0("\n\nFIXED POINTS ALREADY KNOWN FOR THIS DAY (plan around them; keep their times; fit overdue items in early):\n",
         paste(sprintf("- %s%s: %s", fp$kind, ifelse(nzchar(fp$when), paste0(" (", fp$when, ")"), ""), fp$what), collapse = "\n"))
}
