# R/notify.R - email (SMTP through curl), Slack posts (incoming webhook) and the weekly digest
# shinyapps.io has no scheduler, so the digest is sent from Admin > Notifications or by running
# scripts/send_digest.R on a schedule (for example Windows Task Scheduler on your own computer).

smtp_configured <- function() nzchar(cfg$smtp_host) && nzchar(cfg$smtp_from)
slack_configured <- function() nzchar(cfg$slack_webhook)

log_notification <- function(channel, recipient, subject, status, detail = "") {
  tryCatch(store_append("notifications_log", data.frame(timestamp = now_ts(), channel = channel, recipient = recipient,
                                                        subject = subject, status = status, detail = detail,
                                                        stringsAsFactors = FALSE), user = "system", log = FALSE),
           error = function(e) NULL)
}

# Which mailbox sends: "auto" = Titan when signed in, else the SMTP settings; or force "titan" / "smtp".
mail_route <- function() {
  r <- get_settings()$mail_route %||% "auto"
  if (r == "titan" || (r == "auto" && titan_signed_in())) "titan" else "smtp"
}
mail_ready <- function() if (mail_route() == "titan") titan_signed_in() else smtp_configured()
mail_from_address <- function() if (mail_route() == "titan") .titan$email else cfg$smtp_from

# One send step for everything the app emails. to/cc: vectors of addresses. calendar: list(text, method, filename).
send_email <- function(to, subject, body, cc = character(0), calendar = NULL) {
  to <- unique(trimws(to[nzchar(trimws(to))])); cc <- setdiff(unique(trimws(cc[nzchar(trimws(cc))])), to)
  bad <- c(to, cc)[!grepl("^[^@[:space:]<>]+@[^@[:space:]<>]+\\.[^@[:space:]<>]+$", c(to, cc))]
  if (!length(to)) stop("No recipient.")
  if (length(bad)) stop("These addresses do not look valid: ", paste(bad, collapse = ", "))
  route <- mail_route(); who <- paste(c(to, cc), collapse = ", ")
  res <- tryCatch({
    if (route == "titan") titan_send_mail(to, subject, body, cc, calendar)
    else {
      if (!smtp_configured()) stop("Email is not set up: sign in to Titan (Admin > Titan mail and calendar) or set SMTP_HOST and SMTP_FROM.")
      port <- cfg$smtp_port
      url <- paste0(if (port %in% c("465")) "smtps://" else "smtp://", cfg$smtp_host, ":", port)
      msg <- build_mail_message(cfg$smtp_from, to, subject, body, cc, calendar)
      curl::send_mail(mail_from = cfg$smtp_from, mail_rcpt = unique(c(to, cc)), message = msg, smtp_server = url,
                      username = if (nzchar(cfg$smtp_user)) cfg$smtp_user else NULL,
                      password = if (nzchar(cfg$smtp_password)) cfg$smtp_password else NULL,
                      use_ssl = if (port %in% c("587", "25")) "try" else "force", verbose = FALSE)
    }
    TRUE
  }, error = function(e) { log_notification(paste0("email (", route, ")"), who, subject, "failed", safe_error_text(e)); stop(e) })
  log_notification(paste0("email (", route, ")"), who, subject, "sent", if (!is.null(calendar)) "with calendar invitation" else "")
  invisible(res)
}

slack_post <- function(text) {
  if (!slack_configured()) return(invisible(FALSE))
  ok <- tryCatch({
    r <- httr::POST(cfg$slack_webhook, body = list(text = text), encode = "json", httr::timeout(15))
    httr::status_code(r) < 300
  }, error = function(e) FALSE)
  log_notification("slack", "channel", substr(text, 1, 80), if (ok) "sent" else "failed")
  invisible(ok)
}

# Post to Slack when the event type is switched on in settings (gate, funding, poc, request)
notify_event <- function(kind, text) {
  on <- trimws(strsplit(get_settings()$slack_events %||% "", ",")[[1]])
  if (kind %in% on) slack_post(paste0("*", APP_NAME, "*: ", text))
  log_debug("[Event] ", kind, ": ", text)
}

# ---- weekly digest ---------------------------------------------------------------------------
# What needs this person: gates to approve, funding rounds to decide, closing dates,
# POCs ending or ended without a decision, tests past their end date, open requests, expiring access.
build_digest <- function(email, role, days = num0(get_settings()$digest_days_ahead)) {
  email <- tolower(email); soon <- format(Sys.Date() + days); today <- today_chr()
  opps <- visible_opps(store_read("programmes"), role, email)
  ids <- opps$programme_id
  items <- list()
  add <- function(section, lines) if (length(lines)) items[[section]] <<- lines
  if (role == "admin") {
    g <- store_read("gate_reviews"); g <- g[g$decision == "pending", , drop = FALSE]
    add("Stage gates waiting for approval", sprintf("%s: %s to %s (asked by %s)", opp_name(g$programme_id), g$from_stage, g$to_stage, g$requested_by))
    f <- store_read("funding_rounds"); f <- f[f$status == "requested", , drop = FALSE]
    add("Funding rounds to decide", sprintf("%s: round %s, GBP %s for %s days", opp_name(f$programme_id), f$round_no, f$amount_gbp, f$days))
    a <- active_access(); a <- a[nzchar(a$expires_on) & a$expires_on <= soon, , drop = FALSE]
    add("Partner access ending soon", sprintf("%s on %s ends %s", a$email, opp_name(a$programme_id), a$expires_on))
    u <- get_users(); u <- u[nzchar(u$expires_on) & u$expires_on <= soon & toupper(u$active) != "FALSE", , drop = FALSE]
    add("Sign-in access ending soon", sprintf("%s (%s) ends %s", u$email, u$role, u$expires_on))
  }
  c1 <- opps[grepl("^\\d{4}-", opps$closes_date) & opps$closes_date >= today & opps$closes_date <= soon, , drop = FALSE]
  add("Closing soon", sprintf("%s closes %s (%s)", c1$programme_name, c1$closes_date, c1$stage))
  p <- store_read("pocs"); p <- p[p$programme_id %in% ids, , drop = FALSE]
  pe <- p[p$status != "ended" & grepl("^\\d{4}-", p$end_date) & p$end_date <= soon, , drop = FALSE]
  add("Proofs of concept ending", sprintf("%s ends %s (owner %s)", pe$title, pe$end_date, pe$owner))
  pn <- p[p$status == "ended" & !nzchar(p$decision), , drop = FALSE]
  add("Proofs of concept ended with no decision", sprintf("%s (owner %s)", pn$title, pn$owner))
  t <- store_read("test_cards"); t <- t[t$programme_id %in% ids & t$status != "done" & grepl("^\\d{4}-", t$end_date) & t$end_date < today, , drop = FALSE]
  add("Tests past their end date: add a learning card", sprintf("%s: %s (owner %s)", opp_name(t$programme_id), substr(t$hypothesis, 1, 70), t$owner))
  r <- store_read("requests"); r <- r[r$status == "open", , drop = FALSE]
  if (role == "partner") r <- r[vapply(r$audience, function(a) email %in% tolower(trimws(strsplit(a, "[,;]")[[1]])), TRUE), , drop = FALSE]
  add("Open requests and challenges", sprintf("%s (closes %s)", r$title, ifelse(nzchar(r$deadline), r$deadline, "no date")))
  ev <- all_events(opps, role == "partner"); av <- assignment_view(ev)
  mine <- av[tolower(av$email) == email & av$status %in% OPEN_STATUS & av$target <= soon, , drop = FALSE]
  add("Your actions", sprintf("%s: %s (due %s%s)", mine$title, mine$action, mine$target, ifelse(mine$overdue, ", OVERDUE", "")))
  if (role == "admin") {
    nobody <- ev[ev$kind == "deadline" & ev$date >= today & ev$date <= soon & !ev$event_id %in% av$event_id, , drop = FALSE]
    add("Deadlines with nobody appointed", sprintf("%s on %s", nobody$title, nobody$date))
    late <- av[av$overdue | av$stale, , drop = FALSE]
    add("Actions overdue or not confirmed", sprintf("%s: %s (%s, due %s)", late$email, late$action, late$status, late$target))
  }
  items
}

digest_text <- function(name, items, email = "") {
  if (!length(items)) return(NULL)
  paste0("Hello ", name, ",\n\nThis week in ", APP_NAME, ":\n\n",
         paste(vapply(names(items), function(s) paste0(s, "\n", paste0("  - ", items[[s]], collapse = "\n")), ""), collapse = "\n\n"),
         if (nzchar(email)) paste0("\n\n", link_line(email, "home", "digest")) else if (nzchar(cfg$app_url)) paste0("\n\nOpen the app: ", cfg$app_url) else "",
         "\n\nYou get this because you are on the approved list. Ask an admin to change it.\n")
}

send_all_digests <- function() {
  u <- get_users(); u <- u[toupper(u$active) != "FALSE" & (!nzchar(u$expires_on) | u$expires_on >= today_chr()), , drop = FALSE]
  sent <- 0; skipped <- 0; failed <- 0
  for (i in seq_len(nrow(u))) {
    role <- if (is_admin_email(u$email[i])) "admin" else (if (nzchar(u$role[i])) u$role[i] else "member")
    txt <- digest_text(if (nzchar(u$name[i])) u$name[i] else sub("@.*", "", u$email[i]), build_digest(u$email[i], role), u$email[i])
    if (is.null(txt)) { skipped <- skipped + 1; next }
    ok <- tryCatch({ send_email(u$email[i], paste(APP_NAME, "weekly digest"), txt); TRUE }, error = function(e) FALSE)
    if (ok) sent <- sent + 1 else failed <- failed + 1
  }
  list(sent = sent, skipped = skipped, failed = failed)
}
