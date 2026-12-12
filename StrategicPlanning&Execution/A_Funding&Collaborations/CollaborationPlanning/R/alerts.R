# R/alerts.R - in-app notifications (the bell) and the daily alerts
#
# notify(): adds a notification for one or more people. Shown under the bell in the top bar and in Home > My alerts.
# alerts_run(): once a day (when the owner signs in, or by button) it finds
#   * deadlines 14 and 7 days away for programmes at Qualify or later (with partner documents still missing)
#   * programmes at Qualify or later not checked at source for longer than the verify_days setting (owner)
#   * new programmes matching each person's saved searches
#   * tasks due in the next 3 days (task owner)
# Each alert becomes a notification and one email digest per person (when email is set up). alert_log stops repeats.

notify <- function(emails, kind, title, detail = "", nav_group = "", nav_sub = "", ref_id = "", skip = "") {
  emails <- setdiff(unique(tolower(trimws(emails))), c(tolower(skip), "", "seed", "system", "everyone"))
  emails <- emails[valid_email(emails)]
  if (!length(emails)) return(invisible(0))
  store_append("notifications", data.frame(notif_id = vapply(emails, function(e) new_id("ntf"), ""), email = emails, kind = kind,
    title = substr(title, 1, 200), detail = substr(detail, 1, 500), nav_group = nav_group, nav_sub = nav_sub, ref_id = ref_id,
    created_at = now_ts(), read_at = "", stringsAsFactors = FALSE), user = "system", log = FALSE)
  invisible(length(emails))
}

# latest state of each notification (read marks are appended rows)
latest_notifications <- function(df = store_read("notifications")) latest_by(df, "notif_id", "read_at")

mark_read <- function(rows) {
  if (!nrow(rows)) return(invisible(0))
  rows$read_at <- now_ts(); store_append("notifications", rows[, SCHEMAS$notifications], user = "system", log = FALSE)
  invisible(nrow(rows))
}

team_emails <- function(u = get_users()) {
  u <- u[u$role %in% c("admin", "member") & !(toupper(u$active) %in% c("FALSE", "PENDING")), , drop = FALSE]
  unique(tolower(trimws(u$email)))
}

# ---- the daily run ------------------------------------------------------------------------------
already_alerted <- function(log, email, kind, ref) any(log$email == email & log$kind == kind & log$ref_id == ref)

alerts_collect <- function(s = get_settings(), today = Sys.Date()) {
  p <- store_read("programmes"); log <- store_read("alert_log"); out <- list()
  add <- function(email, kind, ref, title, detail, g, sub) {
    email <- tolower(trimws(email))
    if (valid_email(email) && !already_alerted(log, email, kind, ref))
      out[[length(out) + 1]] <<- data.frame(email = email, kind = kind, ref_id = ref, title = title, detail = detail, nav_group = g, nav_sub = sub, stringsAsFactors = FALSE)
  }
  owners <- cfg$admin_emails
  live <- p[p$stage %in% c("Qualify", "Team up", "Decide", "Plan", "Write"), , drop = FALSE]
  cons <- latest_consortium(); prio <- latest_by(store_read("priorities"), c("email", "programme_id"))
  # deadlines
  for (i in seq_len(nrow(live))) {
    d <- suppressWarnings(as.Date(live$closes_date[i])); if (is.na(d)) next
    left <- as.integer(d - today); if (left < 0 || left > 14) next
    kind <- if (left <= 7) "deadline7" else "deadline14"
    c_i <- cons[cons$programme_id == live$programme_id[i] & cons$status != "declined", , drop = FALSE]
    missing <- sum(vapply(seq_len(nrow(c_i)), function(k) length(setdiff(split_list(c_i$documents_owed[k]), split_list(c_i$documents_received[k]))), 1L))
    who <- unique(c(owners, prio$email[prio$programme_id == live$programme_id[i]], c_i$email))
    det <- sprintf("Closes %s (%d day%s left).%s", format(d, "%d %B %Y"), left, if (left == 1) "" else "s",
                   if (missing) sprintf(" %d partner document(s) still missing.", missing) else "")
    for (e in who) add(e, kind, live$programme_id[i], paste("Deadline:", live$programme_name[i]), det, "discover", "programmes_browse")
  }
  # checks due
  vd <- suppressWarnings(as.numeric(s$verify_days)); if (is.na(vd)) vd <- 30
  for (i in seq_len(nrow(live))) {
    v <- suppressWarnings(as.Date(substr(live$verified_at[i], 1, 10)))
    if (!is.na(v) && as.numeric(today - v) <= vd) next
    for (e in owners) add(e, paste0("check_", format(today, "%Y%m")), live$programme_id[i], paste("Check at source:", live$programme_name[i]),
                          if (is.na(v)) "Never checked against the funder's page." else paste("Last checked", format(v, "%d %B %Y"), "."), "discover", "programmes_browse")
  }
  # saved searches: programmes added since the search was made
  ss <- latest_by(store_read("saved_searches"), "search_id"); ss <- ss[is_true_vec(ss$active), , drop = FALSE]
  for (k in seq_len(nrow(ss))) {
    words <- tolower(split_list(gsub(",", ";", ss$keywords[k]))); cn <- tolower(split_list(gsub(",", ";", ss$countries[k]))); ct <- tolower(split_list(gsub(",", ";", ss$categories[k])))
    since <- ss$created_at[k]
    hit <- p[p$added_at >= since & p$stage != "Learn", , drop = FALSE]
    if (length(words)) hit <- hit[vapply(seq_len(nrow(hit)), function(i) any(vapply(words, function(w) grepl(w, tolower(paste(hit$programme_name[i], hit$summary[i], hit$themes[i], hit$funder[i])), fixed = TRUE), TRUE)), TRUE), , drop = FALSE]
    if (length(cn)) hit <- hit[tolower(hit$country) %in% cn, , drop = FALSE]
    if (length(ct)) hit <- hit[tolower(hit$category) %in% ct, , drop = FALSE]
    for (i in seq_len(nrow(hit))) add(ss$email[k], paste0("match_", ss$search_id[k]), hit$programme_id[i], paste("New match:", hit$programme_name[i]),
                                      paste0(hit$funder[i], ". Closes ", hit$closes_date[i] %|% hit$deadline_text[i] %|% "not stated", ". Matches your saved search \"", ss$keywords[k], "\"."),
                                      "discover", "programmes_browse")
  }
  # tasks due in 3 days
  t <- latest_tasks(); t <- t[t$status != "done" & valid_email(t$owner_email), , drop = FALSE]
  for (i in seq_len(nrow(t))) {
    d <- suppressWarnings(as.Date(t$end_date[i])); if (is.na(d) || d - today > 3 || d < today - 30) next
    add(t$owner_email[i], "task_due", paste0(t$task_id[i], "_", t$end_date[i]), paste("Task due:", t$task[i]),
        paste("Due", format(d, "%d %B %Y"), if (d < today) "(overdue)." else "."), "plan", "work_packages")
  }
  if (!length(out)) return(data.frame(email = character(0), kind = character(0), ref_id = character(0), title = character(0),
                                      detail = character(0), nav_group = character(0), nav_sub = character(0)))
  do.call(rbind, out)
}

alerts_run <- function(user = "system", s = get_settings(), send_email = TRUE) {
  a <- alerts_collect(s)
  sent <- 0; mailed <- 0
  for (e in unique(a$email)) {
    x <- a[a$email == e, , drop = FALSE]
    for (i in seq_len(nrow(x))) notify(e, x$kind[i], x$title[i], x$detail[i], x$nav_group[i], x$nav_sub[i], x$ref_id[i])
    channel <- "app"
    if (send_email && smtp_ready(s)) {
      body <- paste0("Hello,\n\nHere is what needs your attention in ", APP_NAME, ":\n\n",
                     paste(sprintf("- %s\n  %s", x$title, x$detail), collapse = "\n"), "\n\nOpen the app to see them under the bell icon.\n")
      ok <- tryCatch({ send_mail(e, sprintf("%s: %d alert(s)", APP_NAME, nrow(x)), body, conf = smtp_config(s)); TRUE }, error = function(err) {
        log_debug("[Alerts] email to ", e, " failed: ", safe_error_text(err)); FALSE })
      if (ok) { channel <- "app+email"; mailed <- mailed + 1 }
    }
    store_append("alert_log", data.frame(alert_id = vapply(seq_len(nrow(x)), function(i) new_id("al"), ""), email = e, kind = x$kind,
      ref_id = x$ref_id, detail = x$title, sent_at = now_ts(), channel = channel, stringsAsFactors = FALSE), user = user, log = FALSE)
    sent <- sent + nrow(x)
  }
  set_setting("alerts_last_run", now_ts(), user)
  if (sent) log_change(user, "alerts", "alert_log", sprintf("%d alert(s) to %d people, %d email(s)", sent, length(unique(a$email)), mailed))
  list(alerts = sent, people = length(unique(a$email)), emails = mailed)
}

alerts_run_if_due <- function(user, s = get_settings()) {
  last <- parse_ts(s$alerts_last_run)
  if (!is.na(last) && difftime(Sys.time(), last, units = "hours") < 20) return(invisible(NULL))
  r <- tryCatch(alerts_run(user, s), error = function(e) { log_debug("[Alerts] run failed: ", safe_error_text(e)); NULL })
  if (!is.null(r)) log_debug(sprintf("[Alerts] daily run: %d alert(s) to %d people", r$alerts, r$people))
  invisible(r)
}
