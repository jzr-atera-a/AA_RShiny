# R/events.R - calendar events, assignments, messages and reminders (0.4)
# fund_events  : dated events found by the Claude funding scan or added by hand (deadline, opens, briefing ...)
# assignments  : who an admin appointed to an event, with an action, a due date and a status (append, latest wins)
# messages     : every email the app sends to a person about an event (and replies typed in My actions)
# Derived events (closing dates, milestones, POC ends, monitoring meetings) have fixed ids, so they can be
# assigned too without being copied into fund_events.

ISO_DATE <- "^\\d{4}-\\d{2}-\\d{2}$"
OPEN_STATUS <- c("assigned", "accepted", "in_progress", "blocked")

events_latest <- function(ev = store_read("fund_events")) {
  ev <- latest_by(ev, "event_id"); ev[ev$status != "deleted" & grepl(ISO_DATE, ev$date), , drop = FALSE]
}
assignments_latest <- function(a = store_read("assignments")) latest_by(a, "assign_id")

empty_events <- function() data.frame(event_id = character(0), programme_id = character(0), title = character(0), kind = character(0),
  date = character(0), time = character(0), timezone = character(0), description = character(0), source_url = character(0),
  origin = character(0), stringsAsFactors = FALSE)

# Every dated event the person may see. opps = ctx$data$programmes() (already filtered for this person).
all_events <- function(opps, is_partner = FALSE, ev = store_read("fund_events"), milestones = store_read("milestones"),
                       docs = store_read("doc_requests")) {
  ids <- opps$programme_id
  e <- events_latest(ev)
  e <- e[(e$programme_id %in% ids) | (!nzchar(e$programme_id) & !is_partner), , drop = FALSE]
  out <- if (nrow(e)) data.frame(event_id = e$event_id, programme_id = e$programme_id, title = e$title, kind = e$kind, date = e$date,
                                 time = e$time, timezone = e$timezone, description = e$description, source_url = e$source_url,
                                 origin = ifelse(nzchar(e$found_by), e$found_by, "added"), stringsAsFactors = FALSE) else empty_events()
  # closing dates with no deadline event of their own
  o <- opps[grepl(ISO_DATE, opps$closes_date), , drop = FALSE]
  o <- o[!(paste(o$programme_id, o$closes_date) %in% paste(out$programme_id, out$date)), , drop = FALSE]
  if (nrow(o)) out <- rbind(out, data.frame(event_id = paste0("close-", o$programme_id), programme_id = o$programme_id,
    title = paste("Deadline:", o$programme_name), kind = "deadline", date = o$closes_date, time = "", timezone = "",
    description = paste(o$funder, o$amount_text), source_url = o$source_url, origin = "programme record", stringsAsFactors = FALSE))
  op <- opps[grepl(ISO_DATE, opps$opens_date) & opps$opens_date >= today_chr(), , drop = FALSE]
  op <- op[!(paste(op$programme_id, op$opens_date) %in% paste(out$programme_id, out$date)), , drop = FALSE]
  if (nrow(op)) out <- rbind(out, data.frame(event_id = paste0("open-", op$programme_id), programme_id = op$programme_id,
    title = paste("Opens:", op$programme_name), kind = "opens", date = op$opens_date, time = "", timezone = "",
    description = op$funder, source_url = op$source_url, origin = "programme record", stringsAsFactors = FALSE))
  m <- latest_by(milestones, "milestone_id"); m <- m[m$programme_id %in% ids & grepl(ISO_DATE, m$due_date) & m$status != "done", , drop = FALSE]
  if (nrow(m)) out <- rbind(out, data.frame(event_id = paste0("ms-", m$milestone_id), programme_id = m$programme_id,
    title = paste("Milestone:", m$title), kind = "internal", date = m$due_date, time = "", timezone = "",
    description = m$note, source_url = "", origin = "milestone", stringsAsFactors = FALSE))
  dr <- docs_latest(docs); dr <- dr[dr$programme_id %in% ids & grepl(ISO_DATE, dr$due_date) & !dr$status %in% DOC_DONE, , drop = FALSE]
  if (nrow(dr)) out <- rbind(out, data.frame(event_id = paste0("doc-", dr$request_id), programme_id = dr$programme_id,
    title = paste0("Document due: ", dr$title, " (", sub("@.*", "", dr$email), ")"), kind = "internal", date = dr$due_date, time = "", timezone = "",
    description = dr$detail, source_url = "", origin = "document request", stringsAsFactors = FALSE))
  d <- calendar_events(opps); d <- d[!grepl("^close-", d$uid), , drop = FALSE]
  if (nrow(d)) out <- rbind(out, data.frame(event_id = d$uid, programme_id = "", title = d$title, kind = "internal", date = d$date,
    time = "", timezone = "", description = d$detail, source_url = "", origin = "app", stringsAsFactors = FALSE))
  out$programme <- ifelse(nzchar(out$programme_id), opp_name(out$programme_id, opps), "")
  out$days_left <- as.integer(as.Date(out$date) - Sys.Date())
  out[order(out$date, out$time), , drop = FALSE]
}

# Events for this person: what all_events() allows, plus (for partners) any event they were appointed to,
# even when its opportunity is not shared with them (they see the event and their action, not the opportunity).
events_for <- function(ctx) {
  ev <- ctx$read("fund_events"); ms <- ctx$read("milestones"); dr <- ctx$read("doc_requests")
  e <- all_events(ctx$data$programmes(), isTRUE(ctx$is_partner()), ev, ms, dr)
  if (!isTRUE(ctx$is_partner())) return(e)
  a <- assignments_latest(ctx$read("assignments")); mine <- a$event_id[tolower(a$email) == tolower(ctx$user()) & a$status != "removed"]
  extra <- all_events(ctx$data$all_programmes(), FALSE, ev, ms, dr); extra <- extra[extra$event_id %in% mine & !extra$event_id %in% e$event_id, , drop = FALSE]
  if (nrow(extra)) { extra$description <- ""; extra$programme_id <- ""; e <- rbind(e, extra); e <- e[order(e$date, e$time), , drop = FALSE] }
  e
}

# Assignments joined to their events (for the follow-up board, my actions and charts)
assignment_view <- function(events, a = assignments_latest()) {
  a <- a[a$event_id %in% events$event_id & a$status != "removed", , drop = FALSE]
  if (!nrow(a)) return(cbind(a, title = character(0), date = character(0), kind = character(0), programme = character(0),
                             target = character(0), days_left = integer(0), overdue = logical(0), stale = logical(0)))
  i <- match(a$event_id, events$event_id)
  a$title <- events$title[i]; a$date <- events$date[i]; a$kind <- events$kind[i]; a$programme <- events$programme[i]
  a$target <- ifelse(grepl(ISO_DATE, a$due_date), a$due_date, a$date)
  a$days_left <- as.integer(as.Date(a$target) - Sys.Date())
  a$overdue <- a$status %in% OPEN_STATUS & a$days_left < 0
  chase <- num0(get_settings()$chase_after_days); if (!chase) chase <- 3
  a$stale <- a$status == "assigned" & as.numeric(Sys.Date() - as.Date(substr(a$assigned_at, 1, 10))) >= chase
  a[order(a$target), , drop = FALSE]
}

save_assignment <- function(row, changes, user) {
  r <- row[1, intersect(names(row), SCHEMAS$assignments), drop = FALSE]
  for (k in names(changes)) r[[k]] <- as.character(changes[[k]])
  r$updated_by <- user; r$updated_at <- now_ts()
  store_append("assignments", r, user = user, log = FALSE)
}

# ---- message templates --------------------------------------------------------------------
fill_template <- function(text, vals) {
  for (k in names(vals)) text <- gsub(paste0("{", k, "}"), as.character(vals[[k]] %||% ""), text, fixed = TRUE)
  text
}
MESSAGE_TEMPLATES <- list(
  assign = list(subject = "Action for {event} ({date})",
    body = paste0("Hello {name},\n\nYou have been appointed as {role} for:\n\n  {event}\n  Date: {date} ({days_left} days from today)\n",
                  "  Programme: {programme}\n\nYour action: {action}\nPlease complete it by {due}.\n\n{message}\n\n",
                  "Details: {description}\nSource: {url}\n\nPlease confirm in the app (Calendar > My actions) or reply to this email.\n{app_url}\n")),
  reminder = list(subject = "Reminder: {action} - due {due}",
    body = paste0("Hello {name},\n\nA reminder that your action for {event} is due on {due} ({days_left} days).\n\n",
                  "Action: {action}\nStatus now: {status}\n\nUpdate it in Calendar > My actions.\n{app_url}\n")),
  chase = list(subject = "Can you confirm? {event}",
    body = paste0("Hello {name},\n\nWe have not yet heard back about your action for {event} ({date}).\n\nAction: {action}\n",
                  "Due: {due}\n\nCould you confirm you can take it on, or tell us what is blocking it?\n{app_url}\n")),
  update = list(subject = "Update on {event}",
    body = "Hello {name},\n\n{message}\n\nEvent: {event} on {date}\n{app_url}\n"))

assignment_vals <- function(a, ev, users = get_users(), message = "") {
  nm <- users$name[match(tolower(a$email), tolower(users$email))]
  list(name = ifelse(is.na(nm) | !nzchar(nm), sub("@.*", "", a$email), nm), event = ev$title, date = ev$date,
       days_left = as.integer(as.Date(ev$date) - Sys.Date()), programme = if (nzchar(ev$programme %||% "")) ev$programme else "-",
       role = names(ASSIGN_ROLES)[match(a$role, ASSIGN_ROLES)] %||% a$role, action = if (nzchar(a$action)) a$action else "see the event",
       due = if (grepl(ISO_DATE, a$due_date)) a$due_date else ev$date, status = names(ASSIGN_STATUS)[match(a$status, ASSIGN_STATUS)] %||% a$status,
       description = substr(ev$description %||% "", 1, 600), url = ev$source_url %||% "", message = message,
       app_url = if (nzchar(cfg$app_url)) paste("Open the app:", cfg$app_url) else "")
}

event_invite <- function(ev, attendees, method = "REQUEST") {
  list(text = titan_event_ics(uid = paste0(ev$event_id, "@collaboration-planning"), title = ev$title, date = ev$date,
                              time = ev$time %||% "", tz = if (nzchar(ev$timezone %||% "")) ev$timezone else get_settings()$timezone,
                              description = paste(c(ev$description, ev$source_url), collapse = "\n"),
                              attendees = attendees, organiser = mail_from_address(), method = method),
       method = method, filename = "event.ics")
}

log_message <- function(email, ev, channel, purpose, subject, content, user, status, detail = "", cc = "", direction = "out") {
  store_append("messages", data.frame(message_id = new_id("msg"), email = email, programme_id = ev$programme_id %||% "",
    channel = channel, purpose = purpose, content = content, created_by = user, created_at = now_ts(), event_id = ev$event_id,
    subject = subject, cc = cc, status = status, detail = detail, direction = direction, stringsAsFactors = FALSE), user = user, log = FALSE)
}

# Emails one assignee. kind = assign | reminder | chase | update. Returns TRUE/FALSE (never stops).
email_assignee <- function(a, ev, kind, user, message = "", subject = NULL, body = NULL, cc = character(0), invite = FALSE) {
  t <- MESSAGE_TEMPLATES[[kind]] %||% MESSAGE_TEMPLATES$update; v <- assignment_vals(a, ev, message = message)
  if (grepl("{app_url}", body %||% t$body, fixed = TRUE)) v$app_url <- link_line(a$email, if (grepl("^doc-", ev$event_id)) "partners/my_documents" else "calendar/my_actions", user)
  subj <- fill_template(subject %||% t$subject, v); txt <- fill_template(body %||% t$body, v)
  ok <- tryCatch({ send_email(a$email, subj, txt, cc = cc, calendar = if (invite) event_invite(ev, a$email) else NULL); TRUE },
                 error = function(e) { log_debug("[Mail] ", safe_error_text(e)); structure(FALSE, msg = safe_error_text(e)) })
  log_message(a$email, ev, "email", kind, subj, txt, user, if (isTRUE(ok)) "sent" else "failed", attr(ok, "msg") %||% "", paste(cc, collapse = ", "))
  ok
}

# Saves an event (fund_events or a derived one) to the Titan calendar, with the assignees as attendees.
push_event_to_titan <- function(ev, attendees = character(0)) {
  ics <- titan_event_ics(uid = paste0(ev$event_id, "@collaboration-planning"), title = ev$title, date = ev$date, time = ev$time %||% "",
                         tz = if (nzchar(ev$timezone %||% "")) ev$timezone else get_settings()$timezone,
                         description = paste(c(ev$programme, ev$description, ev$source_url), collapse = "\n"),
                         attendees = attendees, organiser = if (titan_signed_in()) .titan$email else "")
  titan_put_event(ics, paste0("cp-", ev$event_id))
}

# ---- reminders ----------------------------------------------------------------------------
# An open assignment gets a reminder when the days left to its target (due date, else the event date) is one of
# reminder_days, once per day; overdue ones get a chase every chase_after_days; "assigned" ones not confirmed
# after chase_after_days get one chase. Returns the rows that are due (with kind), without sending.
due_reminders <- function(av, s = get_settings(), today = Sys.Date()) {
  if (!nrow(av)) return(av[0, ])
  lead <- num0(trimws(strsplit(s$reminder_days %||% "14,7,2,0", ",")[[1]])); chase <- max(1, num0(s$chase_after_days))
  av <- av[av$status %in% OPEN_STATUS & av$role != "informed", , drop = FALSE]
  last <- as.Date(ifelse(grepl("^\\d{4}-\\d{2}-\\d{2}", av$last_reminder), substr(av$last_reminder, 1, 10), "1970-01-01"))
  left <- as.integer(as.Date(av$target) - today)
  kind <- ifelse(left %in% lead, "reminder", ifelse(left < 0 & as.numeric(today - last) >= chase, "chase",
           ifelse(av$stale & as.numeric(today - last) >= chase, "chase", "")))
  kind[last == today] <- ""
  av$send_kind <- kind
  av[nzchar(kind), , drop = FALSE]
}

send_event_reminders <- function(user = "scheduler", opps = store_read("programmes")) {
  ev <- all_events(opps); av <- assignment_view(ev); due <- due_reminders(av)
  sent <- 0; failed <- 0
  for (i in seq_len(nrow(due))) {
    a <- due[i, ]; e <- ev[match(a$event_id, ev$event_id), ]
    ok <- email_assignee(a, e, a$send_kind, user)
    if (isTRUE(ok)) { sent <- sent + 1; save_assignment(a, list(last_reminder = now_ts(), reminders_sent = num0(a$reminders_sent) + 1), user) }
    else failed <- failed + 1
  }
  list(due = nrow(due), sent = sent, failed = failed)
}

# ---- Claude funding scan ------------------------------------------------------------------
SCAN_EXTRA_HELP <- paste(
  "[description]: two to four plain sentences: what it funds, who can apply, how much",
  "[opens_date]: YYYY-MM-DD or blank", "[closes_date]: YYYY-MM-DD or blank", "[deadline_time]: HH:MM (24h) or blank",
  "[time_zone]: e.g. Europe/London",
  "[key_dates]: one per line, as  YYYY-MM-DD | kind | title | HH:MM  where kind is one of deadline, opens, briefing, eoi, interview, decision",
  "[source_url]: the page the dates came from", sep = "\n")

scan_prompt <- function(categories, country, region, focus, months, n, profile = "") {
  paste0("Search the live web for up to ", n, " ", paste(categories, collapse = ", "), " for organisations in ", country,
    if (!region %in% c("", "All")) paste0(" (", region, ")") else "",
    if (nzchar(focus)) paste0(", focused on: ", focus) else "",
    " that are open now or open or close between ", today_chr(), " and ", format(Sys.Date() + 30 * months), ".\n",
    if (nzchar(profile)) paste0("The applicant: ", profile, "\n") else "",
    "Only include schemes you found on a live page in this search, never from memory. For each one give the description, ",
    "every key date you find (opening, briefing events or webinars, expression of interest, deadline with time, interview, ",
    "decision date) and the page each came from. Reply in exactly this format, one field per line, with no other text:\n",
    programme_format_help, "\n", SCAN_EXTRA_HELP)
}

# Parses the scan reply: programme fields plus description, dates and the key_dates list.
parse_scan_text <- function(text) {
  lines <- strsplit(text %||% "", "\n")[[1]]
  fields <- c(PROGRAMME_FIELDS, "description", "opens_date", "closes_date", "deadline_time", "time_zone", "key_dates")
  entries <- list(); cur <- list(); last <- NULL
  flush <- function() if (!is.null(cur$programme_name)) entries[[length(entries) + 1]] <<- cur
  for (line in trimws(lines)) {
    if (!nzchar(line)) next
    m <- regmatches(line, regexec("^[-*]?\\s*\\[([A-Za-z_ ]+)\\]:\\s*(.*)$", line))[[1]]
    if (length(m) == 3) {
      f <- gsub(" ", "_", tolower(trimws(m[2])))
      if (f %in% fields) { if (f == "programme_name") { flush(); cur <- list() }
        cur[[f]] <- trimws(m[3]); last <- f; next }
    }
    if (!is.null(last) && length(cur)) cur[[last]] <- paste(cur[[last]], line, sep = if (last == "key_dates") "\n" else " ")
  }
  flush()
  if (!length(entries)) return(list(programmes = data.frame(), dates = empty_scan_dates()))
  cols <- unique(unlist(lapply(entries, names)))
  p <- as.data.frame(lapply(setNames(cols, cols), function(c) vapply(entries, function(e) e[[c]] %||% "", "")), stringsAsFactors = FALSE)
  p$row <- seq_len(nrow(p))
  dates <- do.call(rbind, lapply(seq_len(nrow(p)), function(i) scan_dates_for(p[i, ], i)))
  list(programmes = p, dates = if (is.null(dates)) empty_scan_dates() else dates)
}
empty_scan_dates <- function() data.frame(row = integer(0), date = character(0), kind = character(0), title = character(0), time = character(0), stringsAsFactors = FALSE)

scan_dates_for <- function(r, i) {
  nm <- r$programme_name; out <- empty_scan_dates()
  add <- function(d, k, t, tm = "") if (grepl(ISO_DATE, d %||% "")) out <<- rbind(out, data.frame(row = i, date = d, kind = k, title = t, time = tm, stringsAsFactors = FALSE))
  kd <- strsplit(r$key_dates %||% "", "\n|;\\s*(?=\\d{4}-)", perl = TRUE)[[1]]
  for (x in trimws(kd)) {
    p <- trimws(strsplit(x, "|", fixed = TRUE)[[1]]); if (length(p) < 1 || !grepl(ISO_DATE, p[1])) next
    k <- tolower(p[2] %||% "other"); if (!k %in% EVENT_KINDS) k <- "other"
    tm <- if (length(p) >= 4 && grepl("^\\d{1,2}:\\d{2}$", p[4])) p[4] else ""
    add(p[1], k, paste0(if (length(p) >= 3 && nzchar(p[3])) p[3] else names(EVENT_KINDS)[match(k, EVENT_KINDS)], ": ", nm), tm)
  }
  cl <- if (grepl(ISO_DATE, r$closes_date %||% "")) r$closes_date else r$deadline %||% ""
  if (!any(out$kind == "deadline" & out$date == cl)) add(cl, "deadline", paste("Deadline:", nm), if (grepl("^\\d{1,2}:\\d{2}$", r$deadline_time %||% "")) r$deadline_time else "")
  op <- if (grepl(ISO_DATE, r$opens_date %||% "")) r$opens_date else r$start_date_for_applying %||% ""
  if (!any(out$kind == "opens" & out$date == op)) add(op, "opens", paste("Opens:", nm))
  out[!duplicated(paste(out$date, out$kind)), , drop = FALSE]
}

# Saves chosen programmes (dedup by funder + name) and their dates (dedup by programme + kind + date).
save_scan <- function(p, dates, user, query = "", model = "") {
  if (!nrow(p)) return(list(programmes = 0, events = 0))
  raw <- p; raw$summary <- raw$description %||% ""
  raw$opens_date <- ifelse(grepl(ISO_DATE, raw$opens_date %||% ""), raw$opens_date, "")
  raw$closes_date <- ifelse(grepl(ISO_DATE, raw$closes_date %||% ""), raw$closes_date, "")
  m <- map_programme_columns(raw, source = "Claude funding scan")
  has <- grepl("^https?://", m$source_url) | grepl("https?://", m$verified_urls)
  m$verified_at[has] <- now_ts(); m$verified_by[has] <- "Claude web search"; m$opp_type <- "programme"; m$sensitivity <- "internal"
  r <- add_programmes(m, user)
  all <- store_read("programmes", fresh = TRUE); key <- programme_key(all)
  pid <- all$programme_id[match(programme_key(m), key)]
  have <- events_latest(store_read("fund_events", fresh = TRUE)); have_k <- paste(have$programme_id, have$kind, have$date)
  d <- dates[dates$row %in% p$row, , drop = FALSE]
  if (nrow(d)) {
    d$programme_id <- pid[match(d$row, p$row)]
    d <- d[!is.na(d$programme_id) & !(paste(d$programme_id, d$kind, d$date) %in% have_k), , drop = FALSE]
  }
  if (nrow(d)) {
    pc <- function(col) { v <- if (col %in% names(p)) p[[col]][match(d$row, p$row)] else rep("", nrow(d)); v[is.na(v)] <- ""; v }
    src <- pc("source_url"); desc <- pc("description"); tz <- pc("time_zone")
    store_append("fund_events", data.frame(event_id = vapply(seq_len(nrow(d)), function(i) new_id("ev"), ""), programme_id = d$programme_id,
      title = d$title, kind = d$kind, date = d$date, time = d$time, timezone = ifelse(nzchar(tz) & tz %in% OlsonNames(), tz, get_settings()$timezone),
      description = desc, source_url = src, found_by = "Claude scan", status = "active",
      created_by = user, created_at = now_ts(), updated_at = now_ts(), titan_status = "", stringsAsFactors = FALSE), user = user)
  }
  store_append("scan_log", data.frame(scan_id = new_id("scan"), query = substr(query, 1, 400), model = model, found = nrow(p),
    saved_programmes = r$added, saved_events = nrow(d), run_by = user, run_at = now_ts(), stringsAsFactors = FALSE), user = user, log = FALSE)
  list(programmes = r$added, skipped = r$skipped, events = nrow(d))
}
