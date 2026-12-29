# v0.5 checks: sign-in links, partner access, deals, document requests, file storage. Run from the app folder.
unlink(list.files("data", "\\.csv$", full.names = TRUE)); Sys.setenv(CP_APP_URL = "https://example.shinyapps.io/cp", CP_UPLOAD_DIR = tempfile("up"))
suppressMessages(source("global.R"))
n_ok <- 0; n_fail <- 0
check <- function(label, cond) { if (isTRUE(cond)) { n_ok <<- n_ok + 1; cat("PASS", label, "\n") } else { n_fail <<- n_fail + 1; cat("FAIL", label, "\n") } }
adm <- "joseph.zr@atera-analytics.co.uk"
store_append("allowed_emails", data.frame(email = "pat@uni.ac.uk", role = "partner", name = "Pat", organisation = "Uni", interests = "", active = "TRUE",
  added_by = adm, added_date = today_chr(), notes = "", expires_on = "", reviewed_at = "", reviewed_by = "", stringsAsFactors = FALSE), adm)

u <- login_link("Pat@uni.ac.uk", "partners/my_deal", adm)
tok <- sub(".*login=([0-9a-f]+).*", "\\1", u)
check("link has token and go", grepl("^https://example.shinyapps.io/cp/\\?login=[0-9a-f]{48}&go=partners%2Fmy_deal$", u))
check("token not stored in plain text", !any(grepl(tok, unlist(store_read("login_links")))))
r <- check_login_token(tok); check("valid link signs in the right person", r$ok && r$email == "pat@uni.ac.uk" && r$go == "partners/my_deal")
check("tampered token refused", !check_login_token(paste0(substr(tok, 1, 47), ifelse(substr(tok, 48, 48) == "a", "b", "a")))$ok)
check("short token refused", !check_login_token("abc")$ok)
l <- store_read("login_links"); l$expires_at <- "2020-01-01 00:00:00"; store_append("login_links", l, adm)
check("expired link refused", !check_login_token(tok)$ok)
tok2 <- sub(".*login=([0-9a-f]+).*", "\\1", login_link("pat@uni.ac.uk", "home", adm))
revoke_links("pat@uni.ac.uk", adm); check("revoked link refused", !check_login_token(tok2)$ok)
tok3 <- sub(".*login=([0-9a-f]+).*", "\\1", login_link("pat@uni.ac.uk", "home", adm))
a <- store_read("allowed_emails", fresh = TRUE); a$active[a$email == "pat@uni.ac.uk"] <- "FALSE"; store_replace("allowed_emails", a, adm)
check("link refused once the person is deactivated", !check_login_token(tok3)$ok)
a$active[a$email == "pat@uni.ac.uk"] <- "TRUE"; store_replace("allowed_emails", a, adm)
check("bad go value dropped", !grepl("go=", login_link("pat@uni.ac.uk", "../admin", adm)))
check("link_line explains the link", grepl("no password needed", link_line("pat@uni.ac.uk")))

# opportunities, access
p <- map_programme_columns(data.frame(programme_name = c("Grid Pilot", "Secret bid"), funder = c("Innovate UK", "X"), closes_date = c(format(Sys.Date() + 30), ""),
  max_gbp = c("500000", ""), funding_rate_pct = c("70", ""), stringsAsFactors = FALSE), source = "test")
add_programmes(p, adm); o <- store_read("programmes", fresh = TRUE); gid <- o$programme_id[o$programme_name == "Grid Pilot"]; sid <- o$programme_id[o$programme_name == "Secret bid"]
update_opp(sid, list(sensitivity = "confidential"), adm)
grant_partner_access(gid, "pat@uni.ac.uk", adm, "test")
o <- store_read("programmes", fresh = TRUE)
check("access makes an Internal opportunity Shared", o$sensitivity[o$programme_id == gid] == "shared")
check("partner now sees it", gid %in% visible_opps(o, "partner", "pat@uni.ac.uk")$programme_id)
check("confidential cannot be given to a partner", inherits(tryCatch(grant_partner_access(sid, "pat@uni.ac.uk", adm), error = function(e) e), "error"))
check("second grant does not duplicate", { grant_partner_access(gid, "pat@uni.ac.uk", adm); sum(active_access()$programme_id == gid) == 1 })
add_partner_user("new@firm.co.uk", "New", "Firm", "AI", adm)
check("new partner user added with an end date", { r <- user_record("new@firm.co.uk"); !is.null(r) && r$role == "partner" && nzchar(r$expires_on) })

# deals
store_append("budget", data.frame(budget_id = c("b1", "b2"), programme_id = gid, partner = c("us", "pat"), category = "labour",
  amount_gbp = c("300000", "100000"), funded_pct = c("70", "100"), note = "", updated_at = now_ts(), stringsAsFactors = FALSE), adm)
n <- deal_numbers(gid, 25)
check("deal numbers from the budget", n$total == 400000 && n$cost == 100000 && n$rate == 78 && n$grant == 78000)
check("deal numbers fall back to the programme maximum", { n2 <- deal_numbers(gid, 10, budget = store_read("budget")[0, ]); n2$total == 500000 && n2$rate == 70 })

# invitations
store_append("invitations", data.frame(invite_id = "inv1", programme_id = gid, code = "abcdef0123456789abcd", headline = "Partner wanted", pitch = "p",
  role_offered = "Partner", budget_share_pct = "25", grant_estimate_gbp = "78000", time_commitment = "2 days a month", what_we_bring = "", what_we_need = "",
  show_programme = "TRUE", expires_on = "", status = "open", created_by = adm, created_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), adm)
check("invitation found by code", !is.null(invitation_by_code("ABCDEF0123456789abcd")) && invite_open(invitation_by_code("abcdef0123456789abcd")))
check("unknown code gives nothing", is.null(invitation_by_code("ffffffffffffffffffff")))
check("public page renders", grepl("Partner wanted", as.character(invite_public_ui(invitation_by_code("abcdef0123456789abcd"), o[o$programme_id == gid, ]))))
check("public page hides the programme when asked", { i <- invitation_by_code("abcdef0123456789abcd"); i$show_programme <- "FALSE"; !grepl("Grid Pilot", as.character(invite_public_ui(i, o[o$programme_id == gid, ]))) })

# document requests
rid <- new_doc_request(gid, "pat@uni.ac.uk", "letter_of_support", "Letter of support", "On headed paper", format(Sys.Date() + 5), adm)
ev <- all_events(store_read("programmes"))
check("document due date is in the calendar", paste0("doc-", rid) %in% ev$event_id)
av <- assignment_view(ev); check("and an action for the partner", any(av$event_id == paste0("doc-", rid) & av$email == "pat@uni.ac.uk" & av$status == "assigned"))
tf <- tempfile(fileext = ".pdf"); writeBin(charToRaw("%PDF-1.4 test"), tf)
fp <- file_put(tf, "Letter (final)!.pdf", "application/pdf")
check("file kept locally with a safe name", fp$where == "local" && grepl("Letter _final__.pdf$", fp$ref))
d <- docs_latest(); update_doc(d[d$request_id == rid, ], list(status = "uploaded", file_ref = fp$ref, file_where = fp$where, file_name = "Letter.pdf"), "pat@uni.ac.uk")
check("upload closes the action", assignments_latest()$status[assignments_latest()$assign_id == paste0("asg-", rid)] == "done")
check("uploaded document leaves the calendar", !paste0("doc-", rid) %in% all_events(store_read("programmes"))$event_id)
out <- tempfile(); file_get(fp$ref, "local", out); check("file comes back intact", identical(readBin(out, "raw", 100), charToRaw("%PDF-1.4 test")))
check("path tricks stripped from file names", safe_file_name("../../etc/passwd") == "passwd")
d <- docs_latest(); update_doc(d[d$request_id == rid, ], list(status = "rejected", review_note = "Needs a signature"), adm)
check("sending back reopens the action", assignments_latest()$status[assignments_latest()$assign_id == paste0("asg-", rid)] == "assigned")

# emails carry a personal link
sent <- list(); set_setting("mail_route", "smtp", adm); cfg$smtp_host <- "smtp.test"; cfg$smtp_from <- "cp@test.org"
assignInNamespace("send_mail", function(mail_from, mail_rcpt, message, ...) { sent[[length(sent) + 1]] <<- message; invisible(TRUE) }, "curl")
a1 <- assignments_latest(); a1 <- a1[a1$assign_id == paste0("asg-", rid), ]; e1 <- ev[ev$event_id == paste0("doc-", rid), ]
ok <- email_assignee(a1, e1, "reminder", adm)
body <- rawToChar(base64enc::base64decode(paste(tail(strsplit(sent[[1]], "\r\n\r\n")[[1]], 1), collapse = "")))
check("reminder email has a personal sign-in link to Your documents", isTRUE(ok) && grepl("login=[0-9a-f]{48}&go=partners%2Fmy_documents", body))
g <- digest_text("Pat", list(x = "y"), "pat@uni.ac.uk"); check("digest has a personal link", grepl("login=", g))
cat(sprintf("\n%d passed, %d failed\n", n_ok, n_fail))
