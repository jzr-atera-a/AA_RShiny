# R/hub_bizexec.R - 1.4.72 Funding & Projects > Business Execution: one place for the business targets, the
# website, LinkedIn, e-mail and the grant applications.
#
#   * Targets are entered by hand (Targets tab). Each says where its actual value comes from: GA4 (the website),
#     the LinkedIn / e-mail queue and the communications log, the grant pipeline, or a number you enter. The dashboard
#     compares actual with target for the current month / quarter / year, paced by the days gone (red / amber / green).
#   * LinkedIn posts and e-mails go through one queue. Each item has a time and a mode:
#       auto    - approved once; sent by itself when due, in business hours (by the app while it is open, or by the
#                 scheduled job tools/hub_jobs.R that Windows Task Scheduler runs every 15 minutes)
#       confirm - when due it waits on the dashboard until you press Send.
#   * E-mail sequences: steps (day 0, day 3, ...) that become queue items per contact; Stop cancels what is left.
#   * Grant applications: a pipeline (Found > Drafting > Submitted > Successful / Unsuccessful), the questions and
#     word limits of each competition (entered from its brief - they differ between competitions), an answer library
#     to reuse good answers, and a Claude assessor check against the brief.
#
# Storage: BigQuery, the app's own dataset (the same as funding_programmes and communications), append-only like the
# goals tables: every save adds a version; the latest version wins. BX_IO can be replaced (tests, test launcher).
# Keys: none here. LinkedIn, Titan / SMTP and GA4 use the app's existing sign-ins (keys folder); nothing is logged.

BX_TABLES <- c(targets = "biz_targets", actuals = "biz_actuals", queue = "biz_queue", sequences = "biz_sequences",
               grants = "biz_grant_applications", answers = "biz_grant_answers")
BX_COLS <- list(
  targets   = c("target_id", "version", "created_at", "year", "name", "area", "source", "period", "target_value", "unit", "direction", "goal_id", "active", "note"),
  actuals   = c("link_id", "created_at", "target_id", "period_key", "value", "note"),
  queue     = c("item_id", "version", "created_at", "channel", "title", "body", "recipients", "subject", "campaign", "scheduled_at", "mode", "status",
                "sent_at", "result", "sequence_id", "step", "contact_id", "claim"),
  sequences = c("sequence_id", "version", "created_at", "name", "steps_json", "active"),
  grants    = c("app_id", "version", "created_at", "programme", "competition", "funder", "deadline", "stage", "submitted_on", "decided_on",
                "amount_requested", "amount_won", "questions_json", "brief", "notes", "goal_id", "active"),
  answers   = c("answer_id", "version", "created_at", "topic", "question", "text", "tags", "source_app", "active"))
BX_INT <- c("version", "year", "step")
BX_NUM <- c("target_value", "value", "amount_requested", "amount_won")
BX_BOOL <- c("active")
BX_IDCOL <- c(targets = "target_id", queue = "item_id", sequences = "sequence_id", grants = "app_id", answers = "answer_id")

BX_AREAS <- c("Website", "LinkedIn", "E-mail", "Grants", "Revenue", "Clients", "Delivery", "Other")
BX_PERIODS <- c("Monthly" = "month", "Quarterly" = "quarter", "Yearly" = "year")
BX_STAGES <- c("Found", "Drafting", "Submitted", "Successful", "Unsuccessful", "Withdrawn")
BX_STATUS <- c("draft", "approved", "sending", "sent", "failed", "cancelled")
# Where an actual value comes from. ga4:* are GA4 metrics of the website; ga4ev:<event> counts one site event.
BX_SOURCES <- c(
  "Entered by hand" = "manual",
  "Website: sessions (GA4)" = "ga4:sessions", "Website: users (GA4)" = "ga4:totalUsers", "Website: new users (GA4)" = "ga4:newUsers",
  "Website: key events / conversions (GA4)" = "ga4:keyEvents", "Website: enquiries, generate_lead events (GA4)" = "ga4ev:generate_lead",
  "Website: form submits (GA4)" = "ga4ev:form_submit", "Website: page views (GA4)" = "ga4:screenPageViews",
  "LinkedIn: posts published" = "linkedin:posts", "E-mail: e-mails sent" = "email:sent",
  "Grants: applications submitted" = "grants:submitted", "Grants: applications won" = "grants:won", "Grants: amount won (GBP)" = "grants:won_amount",
  "Grants: amount applied for (GBP)" = "grants:requested")

`%bx%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a
if (!exists("BX_STATE", inherits = FALSE)) BX_STATE <- new.env()
bx_now <- function() { o <- getOption("atera.bx_now"); if (is.function(o)) o() else Sys.time() }
bx_today <- function() as.Date(format(bx_now(), "%Y-%m-%d"))
bx_id <- function(prefix) { ms <- floor(as.numeric(bx_now()) * 1000); last <- BX_STATE$last_ms %bx% 0; if (ms <= last) ms <- last + 1; BX_STATE$last_ms <- ms
  sprintf("%s-%015.0f", prefix, ms) }

bx_shape <- function(df, k) {
  cols <- BX_COLS[[k]]
  if (is.null(df) || !NROW(df)) { df <- as.data.frame(setNames(replicate(length(cols), character(0), simplify = FALSE), cols), stringsAsFactors = FALSE) }
  df <- as.data.frame(df, stringsAsFactors = FALSE)
  for (c in setdiff(cols, names(df))) df[[c]] <- if (nrow(df)) NA else character(0)
  df <- df[, cols, drop = FALSE]
  for (c in cols) {
    v <- df[[c]]
    df[[c]] <- if (c %in% BX_INT) suppressWarnings(as.integer(v)) else if (c %in% BX_NUM) suppressWarnings(as.numeric(v))
               else if (c %in% BX_BOOL) (as.character(v) %in% c("TRUE", "true", "1")) else { v <- as.character(v); v[is.na(v)] <- ""; v }
  }
  df
}
bx_row <- function(k, x) { x$created_at <- format(bx_now(), "%Y-%m-%d %H:%M:%S"); bx_shape(as.data.frame(lapply(x, function(v) if (is.null(v)) NA else v), stringsAsFactors = FALSE), k) }

bx_connected <- function(m) isTRUE(tryCatch(m$bq_authenticated, error = function(e) FALSE))
bx_full <- function(m, k) sprintf("%s.%s.%s", m$bq_project_id, m$bq_dataset_id, BX_TABLES[[k]])
bx_ddl <- function(m, k) {
  ty <- function(c) if (c %in% BX_INT) "INT64" else if (c %in% BX_NUM) "FLOAT64" else if (c %in% BX_BOOL) "BOOL" else if (c == "created_at") "TIMESTAMP" else "STRING"
  sprintf("CREATE TABLE IF NOT EXISTS `%s` (%s)", bx_full(m, k), paste(sprintf("%s %s", BX_COLS[[k]], vapply(BX_COLS[[k]], ty, "")), collapse = ", "))
}
BX_IO <- list(
  ready = function(m) {   # the six tables, created once per connection (never altered)
    key <- paste(m$bq_project_id, m$bq_dataset_id); if (isTRUE(BX_STATE$ready[[key]])) return(invisible(TRUE))
    for (k in names(BX_TABLES)) bigrquery::bq_project_query(m$bq_project_id, bx_ddl(m, k))
    BX_STATE$ready[[key]] <- TRUE; invisible(TRUE)
  },
  read = function(m, k) { BX_IO$ready(m); as.data.frame(bigrquery::bq_table_download(bigrquery::bq_project_query(m$bq_project_id, sprintf("SELECT * FROM `%s`", bx_full(m, k))))) },
  append = function(m, k, df) {
    BX_IO$ready(m); df$created_at <- as.POSIXct(df$created_at, tz = "UTC")
    bigrquery::bq_table_upload(bigrquery::bq_table(m$bq_project_id, m$bq_dataset_id, BX_TABLES[[k]]), df, write_disposition = "WRITE_APPEND", create_disposition = "CREATE_NEVER")
    invisible(TRUE)
  })
# Latest version per id (versioned tables) or latest row per target|period (actuals).
bx_load <- function(m, k, all = FALSE) {
  df <- bx_shape(BX_IO$read(m, k), k); if (!nrow(df)) return(df)
  idc <- BX_IDCOL[k]
  if (!is.na(idc)) { df <- df[order(df[[idc]], -df$version), , drop = FALSE]; df <- df[!duplicated(df[[idc]]), , drop = FALSE]
    if (!all && "active" %in% names(df)) df <- df[df$active %in% TRUE, , drop = FALSE] }
  if (k == "actuals") { df <- df[order(df$target_id, df$period_key, df$link_id, decreasing = TRUE), , drop = FALSE]; df <- df[!duplicated(paste(df$target_id, df$period_key)), , drop = FALSE] }
  rownames(df) <- NULL; df
}
bx_next_id <- function(ids, prefix) { n <- suppressWarnings(as.integer(sub(paste0("^", prefix), "", ids[startsWith(ids, prefix)]))); sprintf("%s%03d", prefix, max(c(0L, n), na.rm = TRUE) + 1L) }
bx_save <- function(m, k, x, id = NULL, prefix) {   # new (id NULL) or a new version of id; returns the id
  idc <- BX_IDCOL[[k]]; cur <- bx_load(m, k, all = TRUE)
  if (is.null(id) || !nzchar(id)) { id <- bx_next_id(cur[[idc]], prefix); ver <- 1L; old <- list() }
  else { o <- cur[cur[[idc]] == id, , drop = FALSE]; if (!nrow(o)) stop("Not found: ", id, call. = FALSE); ver <- o$version + 1L; old <- as.list(o) }
  row <- utils::modifyList(old[setdiff(names(old), c("created_at"))], x); row[[idc]] <- id; row$version <- ver
  if ("active" %in% BX_COLS[[k]] && is.null(row$active)) row$active <- TRUE
  BX_IO$append(m, k, bx_row(k, row)); id
}

# ---- periods and pacing ------------------------------------------------------------------------------------------
bx_period_key <- function(period, d = bx_today()) switch(period, month = format(d, "%Y-%m"), quarter = sprintf("%s-Q%d", format(d, "%Y"), (as.integer(format(d, "%m")) - 1) %/% 3 + 1), year = format(d, "%Y"))
bx_period_range <- function(key) {
  if (grepl("^\\d{4}-\\d{2}$", key)) { s <- as.Date(paste0(key, "-01")); e <- seq(s, by = "month", length.out = 2)[2] - 1 }
  else if (grepl("^\\d{4}-Q[1-4]$", key)) { y <- substr(key, 1, 4); q <- as.integer(substr(key, 7, 7)); s <- as.Date(sprintf("%s-%02d-01", y, 3 * q - 2)); e <- seq(s, by = "3 months", length.out = 2)[2] - 1 }
  else { s <- as.Date(paste0(key, "-01-01")); e <- as.Date(paste0(key, "-12-31")) }
  c(start = s, end = e)
}
bx_elapsed <- function(key, d = bx_today()) { r <- bx_period_range(key); if (d >= r[["end"]]) return(1); if (d < r[["start"]]) return(0)
  as.numeric(d - r[["start"]] + 1) / as.numeric(r[["end"]] - r[["start"]] + 1) }
# On track? ratio of actual to where it should be by now. "up": more is better; "down": less is better (e.g. cost).
bx_rag <- function(actual, target, elapsed, direction = "up") {
  if (is.na(actual) || is.na(target) || target <= 0) return(list(state = "none", ratio = NA_real_, expected = NA_real_))
  if (identical(direction, "down")) { r <- if (actual <= 0) Inf else target / actual; return(list(state = if (r >= 1) "green" else if (r >= 0.9) "amber" else "red", ratio = r, expected = target)) }
  exp <- target * max(elapsed, 1e-9); r <- actual / exp
  list(state = if (actual >= target || r >= 1) "green" else if (r >= 0.8) "amber" else "red", ratio = r, expected = exp)
}

# ---- actual values -----------------------------------------------------------------------------------------------
# ga: a function(mets, start, end, event = NULL) -> number, or NULL when GA4 is not available (then the value is NA).
bx_actual <- function(m, t, key, ga = NULL, data = list()) {
  r <- bx_period_range(key); s <- r[["start"]]; e <- min(r[["end"]], bx_today()); src <- t$source
  in_r <- function(x) { d <- as.Date(substr(x, 1, 10), format = "%Y-%m-%d"); !is.na(d) & d >= s & d <= e }
  if (identical(src, "manual")) { a <- data$actuals %bx% bx_load(m, "actuals"); v <- a$value[a$target_id == t$target_id & a$period_key == key]; return(if (length(v)) v[1] else NA_real_) }
  if (startsWith(src, "ga4:")) { if (is.null(ga) || e < s) return(NA_real_); return(ga(sub("^ga4:", "", src), s, e)) }
  if (startsWith(src, "ga4ev:")) { if (is.null(ga) || e < s) return(NA_real_); return(ga("eventCount", s, e, event = sub("^ga4ev:", "", src))) }
  if (identical(src, "linkedin:posts")) { q <- data$queue %bx% bx_load(m, "queue", all = TRUE); n <- sum(q$channel == "linkedin" & q$status == "sent" & in_r(q$sent_at))
    lg <- data$post_log %bx% tryCatch(hub_post_history(400), error = function(e) list())
    n2 <- sum(vapply(lg, function(h) identical(h$channel %bx% "", "linkedin_post") && isTRUE(in_r(h$date %bx% "")) && !isTRUE(h$from_queue), TRUE)); return(n + n2) }
  if (identical(src, "email:sent")) { lg <- data$comms_log %bx% tryCatch(hub_comms_history(400), error = function(e) list())
    return(sum(vapply(lg, function(h) (h$channel %bx% "") %in% c("email", "invite") && isTRUE(in_r(h$date %bx% "")), TRUE))) }
  if (startsWith(src, "grants:")) { g <- data$grants %bx% bx_load(m, "grants")
    sub_in <- in_r(g$submitted_on); won <- g$stage == "Successful" & in_r(g$decided_on)
    return(switch(src, "grants:submitted" = sum(sub_in), "grants:won" = sum(won), "grants:won_amount" = sum(g$amount_won[won], na.rm = TRUE),
                  "grants:requested" = sum(g$amount_requested[sub_in], na.rm = TRUE), NA_real_)) }
  NA_real_
}
bx_scorecard <- function(m, ga = NULL, d = bx_today()) {
  t <- bx_load(m, "targets"); t <- t[t$year == as.integer(format(d, "%Y")), , drop = FALSE]
  if (!nrow(t)) return(data.frame())
  data <- list(actuals = bx_load(m, "actuals"), queue = bx_load(m, "queue", all = TRUE), grants = bx_load(m, "grants"))
  out <- lapply(seq_len(nrow(t)), function(i) { r <- t[i, ]; key <- bx_period_key(r$period, d)
    a <- tryCatch(bx_actual(m, r, key, ga, data), error = function(e) NA_real_); el <- bx_elapsed(key, d); g <- bx_rag(a, r$target_value, el, r$direction)
    data.frame(target_id = r$target_id, name = r$name, area = r$area, source = r$source, period = r$period, period_key = key, target = r$target_value,
               unit = r$unit, direction = r$direction, actual = a, expected = g$expected, state = g$state, elapsed = el, goal_id = r$goal_id, stringsAsFactors = FALSE) })
  do.call(rbind, out)
}

# ---- targets -----------------------------------------------------------------------------------------------------
bx_save_target <- function(m, f, id = NULL) {
  nm <- trimws(f$name %bx% ""); if (!nzchar(nm)) stop("Give the target a name.", call. = FALSE)
  tv <- suppressWarnings(as.numeric(f$target_value)); if (is.na(tv) || tv <= 0) stop("The target must be a number above 0.", call. = FALSE)
  if (!(f$source %bx% "") %in% BX_SOURCES) stop("Pick where the actual value comes from.", call. = FALSE)
  if (!(f$period %bx% "") %in% BX_PERIODS) stop("Pick monthly, quarterly or yearly.", call. = FALSE)
  bx_save(m, "targets", list(year = as.integer(f$year %bx% format(bx_today(), "%Y")), name = nm, area = f$area %bx% "Other", source = f$source, period = f$period,
          target_value = tv, unit = trimws(f$unit %bx% ""), direction = if (identical(f$direction, "down")) "down" else "up", goal_id = f$goal_id %bx% "",
          note = trimws(f$note %bx% ""), active = !isFALSE(f$active)), id, "BT-")
}
bx_set_actual <- function(m, target_id, key, value, note = "") {
  v <- suppressWarnings(as.numeric(value)); if (is.na(v)) stop("The actual value must be a number.", call. = FALSE)
  BX_IO$append(m, "actuals", bx_row("actuals", list(link_id = bx_id("BA"), target_id = target_id, period_key = key, value = v, note = note))); invisible(TRUE)
}

# ---- business hours (this computer; the scheduled job reads the same file) ---------------------------------------
bx_settings_file <- function() file.path(tryCatch(content_root(), error = function(e) getwd()), "_hub_data", "bizexec_settings.json")
bx_settings <- function() {
  d <- list(days = 1:5, start = "09:00", end = "18:00", default_mode = "confirm", job_enabled = TRUE)
  f <- bx_settings_file(); if (!file.exists(f)) return(d)
  x <- tryCatch(jsonlite::fromJSON(f), error = function(e) list()); utils::modifyList(d, x[intersect(names(x), names(d))])
}
bx_settings_save <- function(x) { f <- bx_settings_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(utils::modifyList(bx_settings(), x), auto_unbox = TRUE, pretty = TRUE), f); invisible(TRUE) }
bx_in_hours <- function(t = bx_now(), s = bx_settings()) {
  wd <- as.integer(format(t, "%u")); hm <- format(t, "%H:%M"); wd %in% as.integer(s$days) && hm >= s$start && hm < s$end
}
# The next business-hours moment at or after t (used when a step lands outside hours).
bx_next_open <- function(t, s = bx_settings()) {
  for (i in 0:14) { d <- as.Date(format(t, "%Y-%m-%d")) + i
    if (!as.integer(format(d, "%u")) %in% as.integer(s$days)) next
    open <- as.POSIXct(paste(d, s$start), tz = ""); close <- as.POSIXct(paste(d, s$end), tz = "")
    if (i == 0 && t >= close) next
    return(max(t, open)) }
  t
}

# ---- the queue (LinkedIn posts and e-mails) ----------------------------------------------------------------------
bx_check_item <- function(f) {
  ch <- f$channel %bx% ""; if (!ch %in% c("linkedin", "email")) stop("Channel must be linkedin or email.", call. = FALSE)
  if (!nzchar(trimws(f$body %bx% ""))) stop("Write the text first.", call. = FALSE)
  if (ch == "email") { to <- trimws(strsplit(f$recipients %bx% "", "[,;]")[[1]]); to <- to[nzchar(to)]
    if (!length(to)) stop("Add at least one recipient.", call. = FALSE)
    bad <- to[!grepl("^[^@\\s<>]+@[^@\\s<>]+\\.[A-Za-z]{2,}$", to, perl = TRUE)]; if (length(bad)) stop("Not valid e-mail address(es): ", paste(bad, collapse = ", "), call. = FALSE)
    if (!nzchar(trimws(f$subject %bx% ""))) stop("An e-mail needs a subject.", call. = FALSE) }
  if (ch == "linkedin" && nchar(f$body) > 3000) stop("LinkedIn posts are limited to 3,000 characters.", call. = FALSE)
  if (is.na(suppressWarnings(as.POSIXct(f$scheduled_at %bx% "", format = "%Y-%m-%d %H:%M")))) stop("Give a date and time (YYYY-MM-DD HH:MM).", call. = FALSE)
  if (!(f$mode %bx% "") %in% c("auto", "confirm")) stop("Pick a mode: auto or confirm.", call. = FALSE)
  invisible(TRUE)
}
bx_queue_save <- function(m, f, id = NULL) {
  if (!is.null(id) && nzchar(id)) { o <- bx_load(m, "queue", all = TRUE); o <- o[o$item_id == id, ]; if (nrow(o) && o$status %in% c("sent", "sending")) stop("Already sent; it cannot be changed.", call. = FALSE) }
  bx_check_item(f)
  bx_save(m, "queue", list(channel = f$channel, title = trimws(f$title %bx% ""), body = f$body, recipients = f$recipients %bx% "", subject = f$subject %bx% "",
          campaign = f$campaign %bx% "", scheduled_at = f$scheduled_at, mode = f$mode, status = f$status %bx% "draft", sent_at = "", result = "",
          sequence_id = f$sequence_id %bx% "", step = as.integer(f$step %bx% 0L), contact_id = f$contact_id %bx% "", claim = ""), id, "BQ-")
}
bx_queue_set <- function(m, id, status, result = NULL, sent_at = NULL, claim = "") {
  o <- bx_load(m, "queue", all = TRUE); o <- o[o$item_id == id, ]; if (!nrow(o)) stop("Not found: ", id, call. = FALSE)
  if (status %in% c("approved", "cancelled", "draft") && o$status %in% c("sent", "sending")) stop("Already sent.", call. = FALSE)
  bx_save(m, "queue", list(status = status, result = result %bx% o$result, sent_at = sent_at %bx% o$sent_at, claim = claim), id)
}
bx_due <- function(q, t = bx_now()) { at <- suppressWarnings(as.POSIXct(q$scheduled_at, format = "%Y-%m-%d %H:%M")); q$status == "approved" & !is.na(at) & at <= t }

# Send one item. senders: list(linkedin = function(text) -> url/urn, email = function(to, subject, body, campaign, contact_id) -> mailbox)
# Claims the item first (a "sending" version with a claim id) so the app and the scheduled job never both send it.
bx_send_item <- function(m, id, senders, who = "app") {
  claim <- bx_id(paste0("CL", substr(who, 1, 1)))
  o <- bx_load(m, "queue", all = TRUE); o <- o[o$item_id == id, ]
  if (!nrow(o) || o$status != "approved") return(list(ok = FALSE, msg = sprintf("%s is %s, not approved.", id, if (nrow(o)) o$status else "missing")))
  bx_queue_set(m, id, "sending", claim = claim)
  o2 <- bx_load(m, "queue", all = TRUE); o2 <- o2[o2$item_id == id, ]
  if (!identical(o2$claim, claim)) return(list(ok = FALSE, msg = paste(id, "is being sent by the other runner.")))
  r <- tryCatch({
    res <- if (o$channel == "linkedin") senders$linkedin(o$body) else senders$email(trimws(strsplit(o$recipients, "[,;]")[[1]]), o$subject, o$body, o$campaign, o$contact_id)
    list(ok = TRUE, msg = paste("sent", res %bx% ""))
  }, error = function(e) list(ok = FALSE, msg = conditionMessage(e)))
  bx_save(m, "queue", list(status = if (r$ok) "sent" else "failed", result = substr(r$msg, 1, 500), sent_at = if (r$ok) format(bx_now(), "%Y-%m-%d %H:%M") else "", claim = claim), id)
  r
}
# The runner: auto items that are due, only in business hours. confirm items are never sent here.
bx_run_due <- function(m, senders, who = "app", t = bx_now()) {
  if (!bx_in_hours(t)) return(list(sent = 0L, failed = 0L, note = "outside business hours"))
  q <- bx_load(m, "queue", all = TRUE); d <- q[bx_due(q, t) & q$mode == "auto", , drop = FALSE]
  res <- lapply(d$item_id, function(i) bx_send_item(m, i, senders, who))
  list(sent = sum(vapply(res, function(r) isTRUE(r$ok), TRUE)), failed = sum(vapply(res, function(r) !isTRUE(r$ok) && !grepl("other runner|not approved", r$msg), TRUE)),
       note = paste(vapply(res, function(r) r$msg, ""), collapse = "; "))
}

# ---- e-mail sequences --------------------------------------------------------------------------------------------
bx_steps_parse <- function(js) { s <- tryCatch(jsonlite::fromJSON(js %bx% "[]", simplifyDataFrame = FALSE), error = function(e) list()); s }
bx_save_sequence <- function(m, name, steps, id = NULL) {
  if (!nzchar(trimws(name %bx% ""))) stop("Give the sequence a name.", call. = FALSE)
  if (!length(steps)) stop("Add at least one step.", call. = FALSE)
  for (i in seq_along(steps)) { s <- steps[[i]]
    if (!nzchar(trimws(s$subject %bx% "")) || !nzchar(trimws(s$body %bx% ""))) stop(sprintf("Step %d needs a subject and a text.", i), call. = FALSE)
    if (is.na(suppressWarnings(as.integer(s$day))) || as.integer(s$day) < 0) stop(sprintf("Step %d: the day must be 0 or more.", i), call. = FALSE) }
  days <- vapply(steps, function(s) as.integer(s$day), 0L); if (is.unsorted(days, strictly = TRUE)) stop("Steps must be in order of day, each later than the one before.", call. = FALSE)
  bx_save(m, "sequences", list(name = trimws(name), steps_json = as.character(jsonlite::toJSON(steps, auto_unbox = TRUE)), active = TRUE), id, "BS-")
}
bx_fill <- function(txt, ct) { for (k in c("first_name", "full_name", "company", "job_title")) txt <- gsub(sprintf("{%s}", k), ct[[k]] %bx% "", txt, fixed = TRUE); txt }
# Enrol contacts (rows with email, full_name, company, job_title, contact_id): one queue item per step and contact.
bx_enrol <- function(m, sequence_id, contacts, start = bx_now(), mode = "confirm", campaign = "") {
  sq <- bx_load(m, "sequences"); sq <- sq[sq$sequence_id == sequence_id, ]; if (!nrow(sq)) stop("Sequence not found.", call. = FALSE)
  steps <- bx_steps_parse(sq$steps_json); if (!NROW(contacts)) stop("Pick at least one contact.", call. = FALSE)
  q <- bx_load(m, "queue", all = TRUE); ids <- character(0); s <- bx_settings()
  for (i in seq_len(nrow(contacts))) { ct <- as.list(contacts[i, , drop = FALSE]); ct$first_name <- sub("\\s.*$", "", ct$full_name %bx% "")
    if (!nzchar(ct$email %bx% "")) next
    if (any(q$sequence_id == sequence_id & q$contact_id == (ct$contact_id %bx% "") & q$recipients == ct$email & !q$status %in% c("cancelled", "failed"))) next   # already enrolled
    for (j in seq_along(steps)) { st <- steps[[j]]; at <- bx_next_open(start + as.integer(st$day) * 86400, s)
      ids <- c(ids, bx_queue_save(m, list(channel = "email", title = sprintf("%s - step %d - %s", sq$name, j, ct$full_name %bx% ct$email), body = bx_fill(st$body, ct),
        subject = bx_fill(st$subject, ct), recipients = ct$email, campaign = if (nzchar(campaign)) campaign else hub_campaign_clean(sq$name),
        scheduled_at = format(at, "%Y-%m-%d %H:%M"), mode = mode, status = "approved", sequence_id = sequence_id, step = j, contact_id = ct$contact_id %bx% ""))) } }
  ids
}
# Stop: cancel the steps not yet sent (e.g. the person replied).
bx_stop <- function(m, sequence_id, email) {
  q <- bx_load(m, "queue", all = TRUE); k <- q$item_id[q$sequence_id == sequence_id & tolower(q$recipients) == tolower(email) & q$status %in% c("draft", "approved", "failed")]
  for (i in k) bx_queue_set(m, i, "cancelled", result = "sequence stopped"); length(k)
}

# ---- grant applications ------------------------------------------------------------------------------------------
bx_words <- function(x) { x <- trimws(x %bx% ""); if (!nzchar(x)) 0L else length(strsplit(x, "\\s+")[[1]]) }
bx_questions <- function(js) { q <- tryCatch(jsonlite::fromJSON(js %bx% "[]", simplifyDataFrame = FALSE), error = function(e) list()); q }
bx_save_grant <- function(m, f, id = NULL) {
  if (!nzchar(trimws(f$programme %bx% ""))) stop("Give the programme or competition name.", call. = FALSE)
  st <- f$stage %bx% "Found"; if (!st %in% BX_STAGES) stop("Unknown stage.", call. = FALSE)
  dl <- trimws(f$deadline %bx% ""); if (nzchar(dl) && is.na(as.Date(dl, format = "%Y-%m-%d"))) stop("Deadline must be a date (YYYY-MM-DD).", call. = FALSE)
  num <- function(x) { v <- suppressWarnings(as.numeric(gsub("[^0-9.]", "", x %bx% ""))); if (length(v) && !is.na(v)) v else NA_real_ }
  cur <- if (!is.null(id) && nzchar(id)) { o <- bx_load(m, "grants", all = TRUE); o[o$app_id == id, ] } else NULL
  sub_on <- f$submitted_on %bx% (if (!is.null(cur) && nrow(cur)) cur$submitted_on else ""); dec_on <- f$decided_on %bx% (if (!is.null(cur) && nrow(cur)) cur$decided_on else "")
  if (st %in% c("Submitted", "Successful", "Unsuccessful") && !nzchar(sub_on)) sub_on <- format(bx_today())
  if (st %in% c("Successful", "Unsuccessful") && !nzchar(dec_on)) dec_on <- format(bx_today())
  bx_save(m, "grants", list(programme = trimws(f$programme), competition = trimws(f$competition %bx% ""), funder = trimws(f$funder %bx% "Innovate UK"), deadline = dl, stage = st,
          submitted_on = sub_on, decided_on = dec_on,
          # 1.4.82: a field the form did not send keeps its saved value (changing only the stage kept no amount)
          amount_requested = if (!is.null(f$amount_requested)) num(f$amount_requested) else if (!is.null(cur) && nrow(cur)) cur$amount_requested else NA_real_,
          amount_won = if (st == "Successful") num(f$amount_won %bx% (f$amount_requested %bx% (if (!is.null(cur) && nrow(cur)) cur$amount_requested else NA))) else NA_real_,
          questions_json = f$questions_json %bx% (if (!is.null(cur) && nrow(cur)) cur$questions_json else "[]"), brief = f$brief %bx% (if (!is.null(cur) && nrow(cur)) cur$brief else ""),
          notes = f$notes %bx% "", goal_id = f$goal_id %bx% "", active = TRUE), id, "GA-")
}
# How ready an application is: answered questions within their limits.
bx_readiness <- function(qs) {
  if (!length(qs)) return(list(n = 0L, done = 0L, over = 0L, pct = 0))
  w <- vapply(qs, function(q) bx_words(q$answer), 0L); lim <- vapply(qs, function(q) suppressWarnings(as.integer(q$limit %bx% NA)), 0L)
  over <- !is.na(lim) & w > lim; done <- w > 0 & !over
  list(n = length(qs), done = sum(done), over = sum(over), pct = round(100 * sum(done) / length(qs)))
}
bx_save_answer <- function(m, f, id = NULL) {
  if (!nzchar(trimws(f$text %bx% ""))) stop("The answer is empty.", call. = FALSE)
  bx_save(m, "answers", list(topic = trimws(f$topic %bx% "General"), question = trimws(f$question %bx% ""), text = f$text, tags = trimws(f$tags %bx% ""),
          source_app = f$source_app %bx% "", active = TRUE), id, "AL-")
}
bx_assess_prompt <- function(app, q) paste0(
  "You are an experienced Innovate UK assessor. Score this answer to one question of a funding application from 1 to 10 against the ",
  "competition brief and the question's guidance, as an assessor would. Then give the 3 most important improvements, each one line, concrete ",
  "and specific to this answer. Do not invent facts about the applicant; say what evidence is missing instead.\n\n",
  "Return exactly:\nSCORE: <1-10>\nSTRENGTHS: <one line>\nIMPROVE:\n- ...\n- ...\n- ...\n\n",
  "COMPETITION: ", app$programme, if (nzchar(app$competition)) paste0(" - ", app$competition) else "", "\n",
  "BRIEF (scope and assessment criteria, as given by the applicant):\n", substr(app$brief %bx% "", 1, 6000), "\n\n",
  "QUESTION: ", q$q, "\nGUIDANCE: ", q$guidance %bx% "", "\nWORD LIMIT: ", q$limit %bx% "none", "\n\nANSWER (", bx_words(q$answer), " words):\n", q$answer)

# ---- the runners' log (the app and tools/hub_jobs.R) ---------------------------------------------------------
bx_job_log_file <- function() file.path(tryCatch(content_root(), error = function(e) getwd()), "_hub_data", "bizexec_jobs.log")
bx_job_log <- function(who, res) { f <- bx_job_log_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  cat(sprintf("%s\t%s\t%d\t%d\t%s\n", format(Sys.time(), "%Y-%m-%d %H:%M"), who, as.integer(res$sent %||% 0), as.integer(res$failed %||% 0), gsub("[\t\n]", " ", substr(res$note %||% "", 1, 300))), file = f, append = TRUE) }


# ---- the dashboard's other numbers -------------------------------------------------------------------------------
bx_pipeline <- function(g, d = bx_today()) {
  g <- g[g$active %in% TRUE, , drop = FALSE]
  dl <- as.Date(g$deadline, format = "%Y-%m-%d"); open <- g$stage %in% c("Found", "Drafting")
  list(by_stage = setNames(vapply(BX_STAGES, function(s) sum(g$stage == s), 0L), BX_STAGES),
       due60 = g[open & !is.na(dl) & dl >= d & dl <= d + 60, , drop = FALSE][order(dl[open & !is.na(dl) & dl >= d & dl <= d + 60]), , drop = FALSE],
       overdue = g[open & !is.na(dl) & dl < d, , drop = FALSE],
       requested = sum(g$amount_requested[g$stage %in% c("Submitted", "Successful", "Unsuccessful")], na.rm = TRUE),
       won = sum(g$amount_won[g$stage == "Successful"], na.rm = TRUE),
       decided = sum(g$stage %in% c("Successful", "Unsuccessful")), success = sum(g$stage == "Successful"))
}
bx_queue_summary <- function(q, t = bx_now()) {
  at <- suppressWarnings(as.POSIXct(q$scheduled_at, format = "%Y-%m-%d %H:%M")); m0 <- format(t, "%Y-%m")
  this_m <- !is.na(at) & format(at, "%Y-%m") == m0
  f <- function(ch) list(planned = sum(q$channel == ch & this_m & q$status != "cancelled"), sent = sum(q$channel == ch & q$status == "sent" & substr(q$sent_at, 1, 7) == m0),
                         failed = sum(q$channel == ch & q$status == "failed"), draft = sum(q$channel == ch & q$status == "draft"),
                         waiting = sum(q$channel == ch & bx_due(q, t) & q$mode == "confirm"),
                         upcoming = q[q$channel == ch & q$status == "approved" & !is.na(at) & at > t, , drop = FALSE][order(at[q$channel == ch & q$status == "approved" & !is.na(at) & at > t]), , drop = FALSE])
  list(linkedin = f("linkedin"), email = f("email"), waiting = q[bx_due(q, t) & q$mode == "confirm", , drop = FALSE], failed = q[q$status == "failed", , drop = FALSE])
}

BX_CSS <- "
.bx-kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px;margin-bottom:14px}
.bx-kpi{background:#fff;border-radius:12px;padding:12px 14px;box-shadow:0 4px 14px rgba(0,44,60,.10);border-top:4px solid var(--bx-c,#008A82)}
.bx-kpi-l{font-size:12.5px;color:#6b7a86;font-weight:600;text-transform:uppercase;letter-spacing:.3px}
.bx-kpi-v{font-size:26px;font-weight:800;color:#002C3C;line-height:1.15;margin-top:2px}.bx-kpi-s{font-size:12.5px;color:#6b7a86;margin-top:2px}
.bx-up{color:#1e7e4a;font-weight:700}.bx-down{color:#b3261e;font-weight:700}
.bx-panel{background:#fff;border-radius:12px;padding:12px 14px;box-shadow:0 4px 14px rgba(0,44,60,.08);margin-bottom:12px}
.bx-h{font-weight:700;color:#002C3C;font-size:15px;margin:0 0 8px}.bx-h .bx-sub{font-weight:400;color:#6b7a86;font-size:12.5px;margin-left:6px}
.bx-row{display:flex;align-items:center;gap:10px;padding:7px 0;border-bottom:1px dashed #eef2f2}.bx-row:last-child{border-bottom:0}
.bx-dot{width:12px;height:12px;border-radius:50%;flex:0 0 12px}.bx-green{background:#1e9e5a}.bx-amber{background:#f39c12}.bx-red{background:#c0392b}.bx-none{background:#cfd8dc}
.bx-name{flex:1;min-width:0;color:#22313f;font-size:13.5px}.bx-name small{color:#6b7a86;display:block;font-size:11.5px}
.bx-bar{flex:0 0 170px;height:9px;border-radius:5px;background:#eef2f2;position:relative;overflow:hidden}
.bx-bar>span{position:absolute;left:0;top:0;bottom:0;border-radius:5px}.bx-bar>i{position:absolute;top:-2px;bottom:-2px;width:2px;background:#002C3C;opacity:.55}
.bx-num{flex:0 0 120px;text-align:right;font-size:13px;color:#22313f;font-variant-numeric:tabular-nums}
.bx-grid2{display:grid;grid-template-columns:1fr 1fr;gap:12px}@media(max-width:1100px){.bx-grid2{grid-template-columns:1fr}}
.bx-stages{display:grid;grid-template-columns:repeat(auto-fit,minmax(64px,1fr));gap:6px;margin-bottom:8px}.bx-stage{text-align:center;border-radius:10px;padding:8px 2px;background:#F2F8F8}
.bx-stage b{display:block;font-size:20px;color:#002C3C}.bx-stage span{font-size:11.5px;color:#6b7a86}
.bx-item{display:flex;gap:8px;align-items:flex-start;padding:6px 0;border-bottom:1px dashed #eef2f2;font-size:13px}.bx-item:last-child{border-bottom:0}
.bx-tag{font-size:11px;border-radius:10px;padding:1px 7px;color:#fff;background:#008A82;white-space:nowrap}.bx-tag-li{background:#0A66C2}.bx-tag-em{background:#8E44AD}
.bx-tag-auto{background:#1e7e4a}.bx-tag-confirm{background:#E67E22}.bx-tag-warn{background:#c0392b}
.bx-empty{color:#90a4ae;font-style:italic;font-size:13px}.bx-note{font-size:12.5px;color:#6b7a86}
.bx-demo{background:#fff3cd;border-left:4px solid #f39c12;border-radius:8px;padding:6px 10px;font-size:12.5px;margin-bottom:10px;color:#6e4c06}
"

# ---- shared by the Business Execution tabs (Shiny) -----------------------------------------------------------
# A shared revision counter: a save in any Business Execution tab refreshes the others.
bx_root <- function(session) tryCatch(session$rootScope(), error = function(e) session)
bx_rev <- function(session) { s <- bx_root(session); if (is.null(s$userData$bx_rev)) s$userData$bx_rev <- reactiveVal(0L); s$userData$bx_rev }
bx_bump <- function(session) { r <- bx_rev(session); r(isolate(r()) + 1L) }
bx_main <- function(api_manager) tryCatch(hub_main_mgr(api_manager), error = function(e) api_manager)
# GA4 through the Website tabs' connection: function(metric, start, end, event = NULL) -> total; attr "mode".
bx_ga_fun <- function(session) {
  ga <- bx_root(session)$userData$ga; if (is.null(ga)) return(NULL)
  src <- isolate(ga$ctx$src()); E <- GA_ENV
  f <- function(met, s, e, event = NULL) {
    df <- if (is.null(event)) E$ga_query(src, character(0), met, s, e) else E$ga_query(src, "eventName", met, s, e, filter = list(field = "eventName", value = event, match = "EXACT"))
    if (!NROW(df)) 0 else sum(as.numeric(df[[met]]), na.rm = TRUE)
  }
  attr(f, "mode") <- src$mode %||% "demo"; f
}
bx_fmt <- function(x, unit = "") { if (is.na(x)) return("\u2014"); u <- trimws(unit %||% "")
  v <- if (abs(x) >= 1e6) sprintf("%.2fm", x / 1e6) else if (x == round(x)) formatC(x, format = "d", big.mark = ",") else formatC(x, format = "f", digits = 1, big.mark = ",")
  if (u %in% c("GBP", "\u00a3")) paste0("\u00a3", v) else if (nzchar(u)) paste(v, u) else v }

# Tables are read the first time a Business Execution tab is opened (like every tab group); tests: always open.
BX_TABS <- c("biz_dashboard", "biz_targets", "biz_queue", "biz_sequences", "biz_grants", "biz_automation")
bx_opened <- function(session, tabs = BX_TABS) {   # 1.4.78: depends only on these tabs' own open state (see DPET gate_flag)
  root <- tryCatch(bx_root(session), error = function(e) NULL); rv <- tryCatch(root$userData$tabs_opened, error = function(e) NULL)
  if (is.null(rv)) return(TRUE)
  cache <- root$userData$bx_flags; if (is.null(cache)) { cache <- new.env(); root$userData$bx_flags <- cache }
  key <- paste(sort(tabs), collapse = ","); f <- cache[[key]]
  if (is.null(f)) { f <- shiny::reactiveVal(any(tabs %in% shiny::isolate(rv()))); cache[[key]] <- f
    shiny::observe(f(any(tabs %in% rv())), domain = root) }
  f()
}

# The app's senders: LinkedIn with the keys-folder sign-in; e-mail through the app's one send step (Titan or SMTP).
bx_app_senders <- function(m) list(
  linkedin = function(text) { cred <- li_cred_read(); if (!li_ready(cred)) stop("LinkedIn is not set up (linkedin_cred.txt in the keys folder).", call. = FALSE)
    r <- li_post(cred, text); tryCatch(hub_comms_log(m, "linkedin", text, substr(text, 1, 80), character(0), "", "", NA, ""), error = function(e) NULL)
    if (nzchar(r)) paste0("https://www.linkedin.com/feed/update/", r, "/") else "" },
  email = function(to, subject, body, campaign, contact_id) { r <- hub_send_mail(m, to, subject, body, campaign = campaign, contact_id = contact_id); r$mailbox })
