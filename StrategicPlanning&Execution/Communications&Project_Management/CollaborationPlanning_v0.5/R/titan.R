# R/titan.R - Titan mailbox (GoDaddy Professional Email): CalDAV calendar and SMTP email
# Ported from Atera Operations Hub (R/dpet/utils_titan.R, modules/API Settings/titan_auth.R) so both apps
# sign in to Titan the same way:
#   * the sign-in is one email + mailbox password, from (in this order)
#       1. env vars TITAN_EMAIL and TITAN_PASSWORD (shinyapps.io > Settings > Variables),
#       2. authenticateT.R in the keys folder (CP_KEYS_DIR, on Windows C:/111_SecA/_q_api), read as PLAIN TEXT,
#       3. the file uploaded in Admin > Titan mail and calendar (deleted as soon as it is read).
#     The file has two lines:  e:name@domain.com  and  p:mailbox-password
#   * the password lives in server memory only (.titan): never in the Sheet, BigQuery, the browser or a log.
#   * the same sign-in sends email (smtpout.secureserver.net or smtp.titan.email, port 465) and saves
#     events to the Titan calendar (CalDAV PUT), with calendar invitations (text/calendar REQUEST).

.titan <- new.env(parent = emptyenv())
.titan$email <- ""; .titan$pass <- ""; .titan$source <- ""; .titan$server <- ""; .titan$calendars <- NULL
.titan$smtp_ok <- NA; .titan$log <- character(0)

TITAN_SERVERS <- c(
  "Auto-detect (try all below)"                                     = "auto",
  "GoDaddy Professional Email (Titan) - dav.myprofessionalmail.com" = "https://dav.myprofessionalmail.com",
  "Titan (global) - dav.titan.email"                                = "https://dav.titan.email",
  "Titan (EU) - dav-eu.titan.email"                                 = "https://dav-eu.titan.email")
TITAN_SERVER_URLS <- unname(TITAN_SERVERS[TITAN_SERVERS != "auto"])
TITAN_SMTP_SERVERS <- c(
  "Auto (match the calendar server)"                      = "auto",
  "GoDaddy Professional Email - smtpout.secureserver.net" = "smtpout.secureserver.net",
  "Titan - smtp.titan.email"                              = "smtp.titan.email")
TITAN_KEY_FILES <- c("authenticateT.R", "athenticateT.R")

titan_log <- function(...) {
  line <- paste0(format(Sys.time(), "%H:%M:%S"), " ", paste0(..., collapse = ""))
  .titan$log <- tail(c(.titan$log, line), 200)
  log_debug("[Titan] ", paste0(..., collapse = ""))
}

titan_keys_dir <- function() {
  d <- Sys.getenv("CP_KEYS_DIR", "")
  if (nzchar(d)) return(d)
  if (IS_WINDOWS) "C:/111_SecA/_q_api" else ""
}

# ---- authenticateT.R parser (plain text, never source()d) -------------------------------------
titan_parse_auth_file <- function(lines) {
  lines <- sub("\r$", "", sub("^\ufeff", "", as.character(lines)))
  unq <- function(v) { v <- trimws(v); if (nchar(v) >= 2 && substr(v, 1, 1) %in% c("\"", "'") &&
                         substr(v, 1, 1) == substr(v, nchar(v), nchar(v))) v <- substr(v, 2, nchar(v) - 1); v }
  grab <- function(l) { i <- grep(paste0("^\\s*[", l, toupper(l), "]\\s*:"), lines)
    if (!length(i)) NA_character_ else unq(sub(paste0("^\\s*[", l, toupper(l), "]\\s*:\\s*"), "", lines[i[1]])) }
  email <- grab("e"); pass <- grab("p")
  if (is.na(email) || !nzchar(email)) return(list(ok = FALSE, msg = "No email line found: the file needs a line starting with e:"))
  if (is.na(pass) || !nzchar(pass)) return(list(ok = FALSE, email = email, msg = "No password line found: the file needs a separate line starting with p:"))
  if (!grepl("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", email)) return(list(ok = FALSE, email = email, msg = "The text after e: is not an email address."))
  list(ok = TRUE, email = email, pass = pass, msg = "")
}

titan_set_login <- function(email, pass, source) {
  .titan$email <- trimws(email); .titan$pass <- pass; .titan$source <- source
  .titan$calendars <- NULL; .titan$smtp_ok <- NA
  titan_log("sign-in loaded for ", .titan$email, " from ", source, " (password not logged)")
}
titan_sign_out <- function() { .titan$email <- ""; .titan$pass <- ""; .titan$source <- ""; .titan$calendars <- NULL; .titan$smtp_ok <- NA; titan_log("signed out") }
titan_signed_in <- function() nzchar(.titan$email) && nzchar(.titan$pass)

# Called once at start-up (global.R): env vars first, then the keys folder.
titan_autoload <- function() {
  e <- Sys.getenv("TITAN_EMAIL", ""); p <- Sys.getenv("TITAN_PASSWORD", "")
  if (nzchar(e) && nzchar(p)) { titan_set_login(e, p, "environment variables"); return(invisible(TRUE)) }
  d <- titan_keys_dir()
  if (nzchar(d) && dir.exists(d)) for (f in TITAN_KEY_FILES) {
    path <- file.path(d, f)
    if (file.exists(path)) {
      r <- titan_parse_auth_file(tryCatch(readLines(path, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0)))
      if (isTRUE(r$ok)) { titan_set_login(r$email, r$pass, paste("keys folder", f)); return(invisible(TRUE)) }
      titan_log("keys folder file ", f, ": ", r$msg)
    }
  }
  invisible(FALSE)
}

titan_smtp_default_host <- function(dav_server = .titan$server) {
  if (grepl("myprofessionalmail|secureserver", tolower(dav_server %||% ""))) "smtpout.secureserver.net" else "smtp.titan.email"
}
titan_smtp_host <- function(s = get_settings()) {
  h <- s$titan_smtp_host %||% "auto"
  if (!nzchar(h) || h == "auto") titan_smtp_default_host() else h
}
titan_smtp_url <- function(host, port) paste0(if (as.integer(port) == 465) "smtps://" else "smtp://", host, ":", as.integer(port))

# ---- iCalendar ---------------------------------------------------------------------------------
titan_ics_fold <- function(line) {
  if (nchar(line, type = "bytes") <= 75) return(line)
  chars <- strsplit(enc2utf8(line), "")[[1]]; out <- character(); cur <- ""; lim <- 75
  for (ch in chars) { if (nchar(cur, type = "bytes") + nchar(ch, type = "bytes") > lim) { out <- c(out, cur); cur <- ""; lim <- 74 }
    cur <- paste0(cur, ch) }
  paste0(c(out, cur)[1], if (length(c(out, cur)) > 1) paste0("\r\n ", c(out, cur)[-1], collapse = "") else "")
}
titan_ics_text <- function(x) { x <- ifelse(is.na(x), "", as.character(x)); x <- gsub("\\", "\\\\", x, fixed = TRUE)
  x <- gsub(";", "\\;", x, fixed = TRUE); x <- gsub(",", "\\,", x, fixed = TRUE); gsub("\r\n|\r|\n", "\\n", x) }

# One event as a VCALENDAR. date = "YYYY-MM-DD"; time = "HH:MM" or "" (all-day); tz = Olson name.
# attendees = emails; organiser = the Titan mailbox; method = "REQUEST" for an invitation, "" for a calendar copy.
titan_event_ics <- function(uid, title, date, time = "", tz = "Europe/London", minutes = 60, description = "",
                            location = "", attendees = character(0), organiser = "", method = "", alarms = c(10080, 1440),
                            sequence = 0) {
  stamp <- format(Sys.time(), "%Y%m%dT%H%M%SZ", tz = "UTC")
  if (nzchar(time %||% "") && grepl("^\\d{1,2}:\\d{2}$", time)) {
    st <- as.POSIXct(paste(date, time), tz = tz %||% "Europe/London", format = "%Y-%m-%d %H:%M")
    when <- c(paste0("DTSTART:", format(st, "%Y%m%dT%H%M%SZ", tz = "UTC")), paste0("DTEND:", format(st + minutes * 60, "%Y%m%dT%H%M%SZ", tz = "UTC")))
  } else {
    when <- c(paste0("DTSTART;VALUE=DATE:", gsub("-", "", date)), paste0("DTEND;VALUE=DATE:", format(as.Date(date) + 1, "%Y%m%d")))
  }
  L <- c("BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Collaboration Planning//Titan//EN", "CALSCALE:GREGORIAN",
         if (nzchar(method)) paste0("METHOD:", method), "BEGIN:VEVENT", paste0("UID:", uid), paste0("DTSTAMP:", stamp),
         paste0("SEQUENCE:", sequence), when, paste0("SUMMARY:", titan_ics_text(title)),
         if (nzchar(description)) paste0("DESCRIPTION:", titan_ics_text(description)),
         if (nzchar(location)) paste0("LOCATION:", titan_ics_text(location)),
         if (nzchar(organiser)) paste0("ORGANIZER;CN=", APP_NAME, ":mailto:", organiser),
         if (length(attendees)) paste0("ATTENDEE;ROLE=REQ-PARTICIPANT;PARTSTAT=NEEDS-ACTION;RSVP=TRUE:mailto:", attendees))
  for (m in sort(unique(as.integer(alarms))))
    L <- c(L, "BEGIN:VALARM", "ACTION:DISPLAY", paste0("DESCRIPTION:", titan_ics_text(title)), paste0("TRIGGER:-PT", m, "M"), "END:VALARM")
  L <- c(L, "END:VEVENT", "END:VCALENDAR")
  paste0(paste(vapply(L, titan_ics_fold, ""), collapse = "\r\n"), "\r\n")
}

# ---- MIME message (text + optional calendar invitation) ----------------------------------------
titan_b64_lines <- function(x) {
  raw <- if (is.raw(x)) x else charToRaw(enc2utf8(as.character(x)))
  b <- gsub("\n", "", base64enc::base64encode(raw)); if (!nzchar(b)) return("")
  substring(b, seq(1, nchar(b), 76), pmin(seq(76, nchar(b) + 75, 76), nchar(b)))
}
titan_mime_subject <- function(s) { s <- gsub("[\r\n]+", " ", as.character(s %||% ""))
  if (grepl("^[ -~]*$", s)) s else paste0("=?UTF-8?B?", gsub("\n", "", base64enc::base64encode(charToRaw(enc2utf8(s)))), "?=") }

build_mail_message <- function(from, to, subject, body, cc = character(0), calendar = NULL, from_name = APP_NAME) {
  bd <- function() paste0("=_cp_", paste(sample(c(letters, 0:9), 24, TRUE), collapse = ""))
  dom <- sub("^.*@", "", from)
  hdr <- c(paste0("From: ", from_name, " <", from, ">"), paste0("To: ", paste(to, collapse = ", ")),
           if (length(cc)) paste0("Cc: ", paste(cc, collapse = ", ")), paste0("Subject: ", titan_mime_subject(subject)),
           paste0("Date: ", format(Sys.time(), "%a, %d %b %Y %H:%M:%S +0000", tz = "UTC")),
           paste0("Message-ID: <", gsub("[^a-z0-9]", "", new_id("m")), "@", dom, ">"), "MIME-Version: 1.0")
  text_part <- c("Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: base64", "", titan_b64_lines(body %||% ""))
  if (is.null(calendar) || !nzchar(calendar$text %||% "")) return(paste0(paste(c(hdr, text_part), collapse = "\r\n"), "\r\n"))
  meth <- toupper(calendar$method %||% "REQUEST"); fn <- calendar$filename %||% "invite.ics"; outer <- bd(); alt <- bd()
  parts <- c(paste0('Content-Type: multipart/mixed; boundary="', outer, '"'), "",
             paste0("--", outer), paste0('Content-Type: multipart/alternative; boundary="', alt, '"'), "",
             paste0("--", alt), text_part, "",
             paste0("--", alt), paste0("Content-Type: text/calendar; charset=UTF-8; method=", meth), "Content-Transfer-Encoding: base64", "",
             titan_b64_lines(calendar$text), "", paste0("--", alt, "--"), "",
             paste0("--", outer), paste0('Content-Type: text/calendar; charset=UTF-8; method=', meth, '; name="', fn, '"'),
             "Content-Transfer-Encoding: base64", paste0('Content-Disposition: attachment; filename="', fn, '"'), "",
             titan_b64_lines(calendar$text), "", paste0("--", outer, "--"))
  paste0(paste(c(hdr, parts), collapse = "\r\n"), "\r\n")
}

titan_send_mail <- function(to, subject, body, cc = character(0), calendar = NULL, port = num0(get_settings()$titan_smtp_port %||% "465")) {
  if (!titan_signed_in()) stop("Titan is not signed in. An admin can sign in at Admin > Titan mail and calendar.")
  if (!port) port <- 465
  host <- titan_smtp_host(); url <- titan_smtp_url(host, port)
  msg <- build_mail_message(.titan$email, to, subject, body, cc, calendar)
  r <- tryCatch(curl::send_mail(mail_from = .titan$email, mail_rcpt = unique(c(to, cc)), message = msg, smtp_server = url,
                                username = .titan$email, password = .titan$pass, use_ssl = "force", verbose = FALSE),
                error = function(e) e)
  if (inherits(r, "error")) {
    m <- conditionMessage(r)
    hint <- if (grepl("535|auth|login|denied", m, ignore.case = TRUE)) " Check the mailbox password (not the GoDaddy account password)."
            else if (grepl("resolve|connect|timed out", m, ignore.case = TRUE)) paste0(" Could not reach ", host, ":", port, ".")
            else if (grepl("RCPT|550|553", m)) " The server refused a recipient address." else ""
    titan_log("send FAILED via ", host, ": ", m)
    stop("Sending through Titan failed: ", m, hint, call. = FALSE)
  }
  titan_log("sent '", substr(subject, 1, 60), "' to ", length(unique(c(to, cc))), " recipient(s) via ", host)
  invisible(TRUE)
}

# Logs in to the SMTP server only (no message is sent).
titan_smtp_test <- function(port = 465) {
  if (!titan_signed_in()) return(list(ok = FALSE, msg = "Not signed in."))
  host <- titan_smtp_host()
  h <- curl::new_handle(username = .titan$email, password = .titan$pass, timeout = 20, connecttimeout = 15,
                        use_ssl = 3L, customrequest = "NOOP", nobody = TRUE)
  r <- tryCatch(curl::curl_fetch_memory(titan_smtp_url(host, port), handle = h), error = function(e) e)
  ok <- !inherits(r, "error"); .titan$smtp_ok <- ok
  titan_log("SMTP test ", host, ":", port, if (ok) " OK" else paste0(" FAILED: ", conditionMessage(r)))
  list(ok = ok, msg = if (ok) sprintf("Logged in to %s:%s as %s.", host, port, .titan$email) else conditionMessage(r))
}

# ---- CalDAV ------------------------------------------------------------------------------------
titan_dav <- function(url, method, body = NULL, depth = NULL, headers = character(0), timeout = 30) {
  h <- c(headers, if (!is.null(depth)) c(Depth = depth),
         if (!is.null(body)) c(`Content-Type` = if (method == "PUT") "text/calendar; charset=utf-8" else "application/xml; charset=utf-8"))
  httr::VERB(method, url, httr::authenticate(.titan$email, .titan$pass, type = "basic"), httr::add_headers(.headers = h),
             body = body, httr::timeout(timeout), httr::user_agent("collaboration-planning/0.4"))
}
titan_propfind_body <- function(props) paste0('<?xml version="1.0" encoding="utf-8"?><d:propfind xmlns:d="DAV:" ',
  'xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop>', paste(props, collapse = ""), '</d:prop></d:propfind>')
titan_lx <- function(node, path) xml2::xml_find_first(node, paste0(".//", paste0("*[local-name()='", strsplit(path, "/")[[1]], "']", collapse = "/")))
titan_responses <- function(r) xml2::xml_find_all(xml2::read_xml(httr::content(r, "raw")), "//*[local-name()='response']")
titan_abs <- function(href, base) xml2::url_absolute(trimws(href), base)
titan_slash <- function(u) if (grepl("/$", u)) u else paste0(u, "/")

titan_calendars_in <- function(r) {
  out <- lapply(titan_responses(r), function(n) {
    rt <- titan_lx(n, "resourcetype"); if (inherits(rt, "xml_missing")) return(NULL)
    kinds <- xml2::xml_name(xml2::xml_children(rt))
    url <- titan_abs(xml2::xml_text(titan_lx(n, "href")), r$url)
    nm <- xml2::xml_text(titan_lx(n, "displayname")); if (is.na(nm) || !nzchar(nm)) nm <- utils::URLdecode(basename(sub("/$", "", url)))
    comps <- xml2::xml_attr(xml2::xml_find_all(n, ".//*[local-name()='comp']"), "name")
    data.frame(name = nm, url = url, is_calendar = "calendar" %in% kinds && (!length(comps) || "VEVENT" %in% comps),
               is_collection = "collection" %in% kinds, stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

# Finds the calendars on one server. Returns data.frame(name, url) or stops with a readable message.
titan_discover_on <- function(server) {
  user <- .titan$email; server <- sub("/+$", "", server)
  codes <- character(0)
  try_pf <- function(url, body, depth) {
    r <- tryCatch(titan_dav(url, "PROPFIND", body, depth), error = function(e) NULL)
    codes <<- c(codes, if (is.null(r)) "none" else as.character(httr::status_code(r)))
    if (!is.null(r) && httr::status_code(r) == 207) r else NULL
  }
  href_of <- function(r, path) { h <- tryCatch(xml2::xml_text(titan_lx(titan_responses(r)[[1]], path)), error = function(e) NA)
    if (is.na(h) || !nzchar(trimws(h))) NULL else titan_abs(h, r$url) }
  principal <- NULL
  for (u in unique(c(paste0(server, "/principals/", user, "/"), paste0(server, "/principals/", utils::URLencode(user, reserved = TRUE), "/"),
                     paste0(server, "/.well-known/caldav"), paste0(server, "/")))) {
    r <- try_pf(u, titan_propfind_body("<d:current-user-principal/>"), "0")
    if (!is.null(r)) { principal <- href_of(r, "current-user-principal/href") %||% r$url; break }
  }
  homes <- character(0)
  if (!is.null(principal)) { r <- try_pf(principal, titan_propfind_body("<c:calendar-home-set/>"), "0")
    if (!is.null(r)) homes <- c(homes, href_of(r, "calendar-home-set/href")); homes <- c(homes, principal) }
  homes <- unique(c(homes, paste0(server, "/principals/", user, "/calendar/")))
  body <- titan_propfind_body(c("<d:displayname/>", "<d:resourcetype/>", "<c:supported-calendar-component-set/>"))
  for (h in homes) {
    r <- try_pf(titan_slash(h), body, "1"); if (is.null(r)) next
    it <- tryCatch(titan_calendars_in(r), error = function(e) NULL); if (is.null(it)) next
    f <- it[it$is_calendar, c("name", "url"), drop = FALSE]; if (nrow(f)) return(f[!duplicated(f$url), , drop = FALSE])
  }
  if (all(codes == "none")) stop("Could not reach ", server, ".")
  if (any(codes == "401") && !any(codes == "207")) stop("The server rejected the email or password (HTTP 401). Use the mailbox password, not the GoDaddy account password.")
  stop("No calendars found on ", server, " (answers: ", paste(unique(codes), collapse = ", "), ").")
}

titan_connect_calendar <- function(server = get_settings()$titan_server %||% "auto") {
  if (!titan_signed_in()) stop("Titan is not signed in.")
  servers <- if (!nzchar(server) || server == "auto") TITAN_SERVER_URLS else server
  errs <- character(0)
  for (s in servers) {
    r <- tryCatch(titan_discover_on(s), error = function(e) e)
    if (!inherits(r, "error")) { .titan$server <- s; .titan$calendars <- r
      titan_log("calendar connected on ", s, ": ", nrow(r), " calendar(s)"); return(r) }
    errs <- c(errs, paste0(sub("^https://", "", s), ": ", conditionMessage(r)))
  }
  titan_log("calendar connection failed: ", paste(errs, collapse = " | "))
  stop(paste(errs, collapse = "\n"))
}

titan_calendar_url <- function(s = get_settings()) {
  u <- s$titan_calendar_url %||% ""
  if (nzchar(u)) return(u)
  if (!is.null(.titan$calendars) && nrow(.titan$calendars)) .titan$calendars$url[1] else ""
}

# Creates or updates one event in the Titan calendar. Returns list(ok, message).
titan_put_event <- function(ics, uid, calendar_url = titan_calendar_url()) {
  if (!titan_signed_in()) return(list(ok = FALSE, message = "Titan is not signed in."))
  if (!nzchar(calendar_url)) return(list(ok = FALSE, message = "No Titan calendar chosen: connect it in Admin > Titan mail and calendar."))
  url <- paste0(titan_slash(calendar_url), gsub("[^A-Za-z0-9._-]", "_", uid), ".ics")
  r <- tryCatch(titan_dav(url, "PUT", body = ics), error = function(e) e)
  if (inherits(r, "error")) return(list(ok = FALSE, message = conditionMessage(r)))
  s <- httr::status_code(r)
  msg <- switch(as.character(s), "201" = "Created in the Titan calendar", "204" = "Updated in the Titan calendar",
                "401" = "Titan rejected the sign-in", "403" = "Titan did not allow this", paste("Titan answered HTTP", s))
  titan_log("calendar PUT ", uid, ": ", s)
  list(ok = s %in% c(200, 201, 204), message = msg)
}
