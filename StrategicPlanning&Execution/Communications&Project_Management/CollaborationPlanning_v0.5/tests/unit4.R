unlink(list.files("data", "\\.csv$", full.names = TRUE))
suppressMessages(source("global.R"))
n_ok <- 0; n_fail <- 0
check <- function(label, cond) { if (isTRUE(cond)) { n_ok <<- n_ok + 1; cat("PASS", label, "\n") } else { n_fail <<- n_fail + 1; cat("FAIL", label, "\n") } }

# --- Titan sign-in file
r <- titan_parse_auth_file(c("\ufeffe: joe@atera-analytics.co.uk", "p:'s3cr3t;x'"))
check("auth file parsed (BOM, quotes)", r$ok && r$email == "joe@atera-analytics.co.uk" && r$pass == "s3cr3t;x")
check("auth file missing p: refused", !titan_parse_auth_file("e:joe@x.com")$ok)
check("auth file bad email refused", !titan_parse_auth_file(c("e:joe", "p:x"))$ok)
Sys.setenv(CP_KEYS_DIR = tempdir()); writeLines(c("e:keys@atera.co.uk", "p:pw1"), file.path(tempdir(), "authenticateT.R"))
titan_sign_out(); titan_autoload()
check("keys folder authenticateT.R loads", titan_signed_in() && .titan$email == "keys@atera.co.uk")
check("password never in the log", !any(grepl("pw1", .titan$log)))
check("SMTP host matches calendar server", titan_smtp_default_host("https://dav.myprofessionalmail.com") == "smtpout.secureserver.net" && titan_smtp_default_host("https://dav.titan.email") == "smtp.titan.email")

# --- ics and MIME
ics <- titan_event_ics("ev1@cp", "Deadline: Smart, Grid; fund", "2027-02-10", "11:00", "Europe/London", attendees = c("a@b.com"), organiser = "keys@atera.co.uk", method = "REQUEST")
check("ics escapes , and ;", grepl("SUMMARY:Deadline: Smart\\, Grid\\; fund", ics, fixed = TRUE))
check("ics time converted to UTC", grepl("DTSTART:20270210T110000Z", ics, fixed = TRUE))
check("ics has attendee and METHOD", grepl("ATTENDEE;", ics) && grepl("METHOD:REQUEST", ics))
check("ics all-day when no time", grepl("DTSTART;VALUE=DATE:20270210", titan_event_ics("u", "t", "2027-02-10")))
check("ics lines folded at 75", all(nchar(strsplit(titan_event_ics("u", strrep("x", 200), "2027-02-10"), "\r\n")[[1]], type = "bytes") <= 75))
m <- build_mail_message("keys@atera.co.uk", c("a@b.com"), "Caf\u00e9 action", "Body", calendar = list(text = ics, method = "REQUEST"))
check("MIME has text/calendar alternative + attachment", grepl("multipart/alternative", m) && length(gregexpr("text/calendar", m)[[1]]) == 2)
check("non-ASCII subject encoded", grepl("Subject: =?UTF-8?B?", m, fixed = TRUE))

# --- send_email routes through Titan (curl::send_mail mocked)
sent <- list()
assignInNamespace("send_mail", function(mail_from, mail_rcpt, message, smtp_server, ...) { sent[[length(sent) + 1]] <<- list(from = mail_from, rcpt = mail_rcpt, url = smtp_server, msg = message); invisible(TRUE) }, "curl")
send_email("a@b.com", "Hello", "Body", cc = "c@d.com", calendar = list(text = ics, method = "REQUEST"))
check("email went via Titan smtps:465", length(sent) == 1 && sent[[1]]$url == "smtps://smtp.titan.email:465" && sent[[1]]$from == "keys@atera.co.uk")
check("cc included in envelope", setequal(sent[[1]]$rcpt, c("a@b.com", "c@d.com")))
check("send logged without password", { l <- store_read("notifications_log"); nrow(l) == 1 && l$status == "sent" && !any(grepl("pw1", unlist(l))) })
check("bad address refused before sending", inherits(tryCatch(send_email("not-an-email", "x", "y"), error = function(e) e), "error"))

# --- CalDAV PUT (httr::VERB mocked)
set_setting("titan_calendar_url", "https://dav.titan.email/calendars/keys/default/", "test")
put <- NULL
assignInNamespace("VERB", function(verb, url, ...) { put <<- list(verb = verb, url = url); structure(list(status_code = 201L, url = url), class = "response") }, "httr")
r <- titan_put_event(ics, "cp-ev1")
check("Titan calendar PUT to calendar URL", r$ok && put$verb == "PUT" && grepl("/default/cp-ev1.ics$", put$url))

# --- scan parsing
txt <- paste("[programme_name]: Smart Grid Pilot", "[funder]: Innovate UK", "[description]: Funds pilots of AI for grids.",
             "[opens_date]: 2027-01-05", "[closes_date]: 2027-03-01", "[deadline_time]: 11:00",
             "[key_dates]: 2027-01-20 | briefing | Online briefing | 10:00", "2027-02-01 | eoi | Expression of interest",
             "[source_url]: https://apply.example.org/x", "[programme_name]: Second scheme", "[funder]: F2", "[deadline]: Rolling", sep = "\n")
p <- parse_scan_text(txt)
check("scan: two programmes", nrow(p$programmes) == 2)
check("scan: four dates for first (briefing, eoi, deadline, opens)", sum(p$dates$row == 1) == 4 && all(c("briefing", "eoi", "deadline", "opens") %in% p$dates$kind))
check("scan: deadline time kept", p$dates$time[p$dates$kind == "deadline"] == "11:00")
check("scan: rolling scheme has no dates", sum(p$dates$row == 2) == 0)
r1 <- save_scan(p$programmes, p$dates, "joseph.zr@atera-analytics.co.uk")
r2 <- save_scan(p$programmes, p$dates, "joseph.zr@atera-analytics.co.uk")
check("scan save: 2 programmes, 4 events", r1$programmes == 2 && r1$events == 4)
check("scan save again adds nothing", r2$programmes == 0 && r2$events == 0)

# --- events, assignments, reminders
opps <- store_read("programmes"); ev <- all_events(opps)
check("all_events: no duplicate deadline from closes_date", sum(ev$kind == "deadline" & grepl("Smart Grid", ev$title)) == 1)
dl <- ev[ev$kind == "deadline", ][1, ]
a <- data.frame(assign_id = "asg1", event_id = dl$event_id, email = "pat@uni.ac.uk", role = "lead", action = "Draft", due_date = format(Sys.Date() + 7),
                status = "assigned", note = "", assigned_by = "joseph.zr@atera-analytics.co.uk", assigned_at = format(Sys.time() - 5 * 86400, "%Y-%m-%d %H:%M:%S"),
                updated_by = "", updated_at = now_ts(), last_reminder = "", reminders_sent = "0", stringsAsFactors = FALSE)
store_append("assignments", a, "test")
av <- assignment_view(ev); d <- due_reminders(av)
check("reminder due at 7 days", nrow(d) == 1 && d$send_kind == "reminder")
save_assignment(av, list(last_reminder = now_ts()), "test")
check("no second reminder the same day", nrow(due_reminders(assignment_view(ev))) == 0)
save_assignment(av, list(due_date = format(Sys.Date() - 4), last_reminder = ""), "test")
check("overdue gets a chaser", { d <- due_reminders(assignment_view(ev)); nrow(d) == 1 && d$send_kind == "chase" })
check("assignment flagged overdue", assignment_view(ev)$overdue[1])
sent <- list(); r <- send_event_reminders("test", opps)
check("send_event_reminders sends one and records it", r$sent == 1 && length(sent) == 1 && assignments_latest()$reminders_sent == "1")
check("message logged against the event", { m <- store_read("messages"); any(m$event_id == dl$event_id & m$purpose == "chase" & m$status == "sent") })
check("template filled, no braces left", !grepl("\\{[a-z_]+\\}", rawToChar(base64enc::base64decode(paste(tail(strsplit(sent[[1]]$msg, "\r\n\r\n")[[1]], 1), collapse = "")))))
check("digest lists the action", { g <- build_digest("pat@uni.ac.uk", "member", 30); !is.null(g[["Your actions"]]) })
save_assignment(assignments_latest(), list(status = "done"), "test")
check("done actions get no reminders", nrow(due_reminders(assignment_view(ev))) == 0)
check("email checks block placeholders", any(vapply(local({ e <- new.env(); sys.source("modules/Calendar/comms_log.R", e); e$email_checks("a@b.com", character(0), "Hi [Name]", "x") }), function(r) r$level == "block", TRUE)))
cat(sprintf("\n%d passed, %d failed\n", n_ok, n_fail))
