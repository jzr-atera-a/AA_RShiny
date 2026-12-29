# R/collab.R - bringing partners in (0.5): sign-in links, invitations, partner deals, document requests, file storage
#
# * Sign-in links: a random token per email, stored only as its SHA-256 hash in `login_links`, valid for
#   `magic_link_days`. The link opens the app already signed in (it proves the person can read that mailbox), but only
#   while their entry in allowed_emails is active and not expired. Links need CP_APP_URL to be set.
# * Invitations: a public page per call (?invite=<code>), no account needed; replies go to `invite_responses`.
# * Deals: what each partner gets and is asked to do, offered by an admin, accepted or declined by the partner.
# * Document requests: an item a partner must upload by a date; also an assignment, so reminders and follow-up apply.

# ---- tokens and sign-in links ---------------------------------------------------------------
make_token <- function(bytes = 24) paste(as.character(openssl::rand_bytes(bytes)), collapse = "")
token_hash <- function(x) as.character(openssl::sha256(as.character(x)))
VALID_GO <- function(go) grepl("^[a-z_]+(/[a-z_]+)?$", go %||% "")

login_link <- function(email, go = "calendar/my_actions", user = "app") {
  email <- tolower(trimws(email))
  if (!nzchar(cfg$app_url) || !nzchar(email)) return("")
  if (!VALID_GO(go)) go <- ""
  tok <- make_token(); days <- max(1, num0(get_settings()$magic_link_days))
  store_append("login_links", data.frame(link_id = new_id("lnk"), email = email, token_hash = token_hash(tok), go = go,
    created_by = user, created_at = now_ts(), expires_at = format(Sys.time() + days * 86400, "%Y-%m-%d %H:%M:%S"),
    status = "active", stringsAsFactors = FALSE), user = user, log = FALSE)
  paste0(sub("/+$", "", cfg$app_url), "/?login=", tok, if (nzchar(go)) paste0("&go=", utils::URLencode(go, reserved = TRUE)))
}
link_line <- function(email, go = "calendar/my_actions", user = "app") {
  u <- login_link(email, go, user)
  if (nzchar(u)) paste0("Open it in the app (no password needed, works for ", get_settings()$magic_link_days, " days):\n", u)
  else if (nzchar(cfg$app_url)) paste("Open the app:", cfg$app_url) else ""
}

check_login_token <- function(tok) {
  tok <- gsub("[^0-9a-f]", "", tolower(tok %||% ""))
  if (nchar(tok) < 32) return(list(ok = FALSE, msg = "This sign-in link is not complete. Use the newest email, or sign in with your email."))
  l <- latest_by(store_read("login_links", fresh = TRUE), "link_id", "created_at")
  r <- l[l$token_hash == token_hash(tok), , drop = FALSE]
  if (!nrow(r)) return(list(ok = FALSE, msg = "This sign-in link is not valid. Sign in with your email instead."))
  r <- r[1, ]
  if (r$status != "active") return(list(ok = FALSE, msg = "This sign-in link has been switched off. Sign in with your email."))
  if (r$expires_at < now_ts()) return(list(ok = FALSE, msg = "This sign-in link has expired. Sign in with your email, or use a newer email."))
  rec <- user_record(r$email)
  if (is.null(rec) && !(r$email %in% cfg$admin_emails)) return(list(ok = FALSE, msg = "Your access has ended. Ask the team to renew it."))
  list(ok = TRUE, email = r$email, go = r$go, rec = rec)
}

revoke_links <- function(email, user) {
  l <- latest_by(store_read("login_links", fresh = TRUE), "link_id", "created_at")
  l <- l[tolower(l$email) == tolower(email) & l$status == "active", , drop = FALSE]
  if (nrow(l)) { l$status <- "revoked"; store_append("login_links", l, user = user, log = FALSE) }
  log_change(user, "revoke links", "login_links", email)
  nrow(l)
}

# ---- partners: user, access, contact ------------------------------------------------------------
add_partner_user <- function(email, name, organisation, interests, user, days = num0(get_settings()$partner_access_days)) {
  email <- tolower(trimws(email))
  rec <- user_record(email)
  if (!is.null(rec)) return(invisible(rec$role))
  store_append("allowed_emails", data.frame(email = email, role = "partner", name = name %||% "", organisation = organisation %||% "",
    interests = interests %||% "", active = "TRUE", added_by = user, added_date = today_chr(), notes = "joined from an invitation",
    expires_on = format(Sys.Date() + max(30, days)), reviewed_at = now_ts(), reviewed_by = user, stringsAsFactors = FALSE), user = user)
  invisible("partner")
}

# Gives a partner access to one opportunity (and makes an Internal opportunity Shared, which partners need).
grant_partner_access <- function(opp_id, email, user, note = "") {
  email <- tolower(trimws(email))
  if (opp_id %in% active_access()$programme_id[tolower(active_access()$email) == email]) return(invisible(FALSE))
  o <- store_read("programmes", fresh = TRUE); s <- sens_of(o$sensitivity[o$programme_id == opp_id])
  if (identical(s, "confidential")) stop("This opportunity is Confidential: change its sharing label before giving a partner access.")
  if (identical(s, "internal")) update_opp(opp_id, list(sensitivity = "shared"), user, "shared with a partner")
  store_append("access", data.frame(access_id = new_id("acc"), programme_id = opp_id, email = email, level = "contribute",
    granted_by = user, granted_at = now_ts(), expires_on = format(Sys.Date() + num0(get_settings()$partner_access_days)), status = "active",
    reviewed_at = now_ts(), reviewed_by = user, note = note, stringsAsFactors = FALSE), user = user)
  invisible(TRUE)
}

add_contact <- function(email, name, organisation, interests, notes, user, source = "invitation") {
  p <- latest_by(store_read("people"), "person_id")
  if (tolower(email) %in% tolower(p$email)) return(invisible(FALSE))
  store_append("people", conform(data.frame(person_id = new_id("per"), email = tolower(email), name = name, organisation = organisation,
    role_title = "", type = "partner", interests = interests, past_projects = "", notes = notes, source = source,
    added_by = user, added_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), "people"), user = user)
  invisible(TRUE)
}

# ---- invitations ------------------------------------------------------------------------------
invite_url <- function(code) if (nzchar(cfg$app_url)) paste0(sub("/+$", "", cfg$app_url), "/?invite=", code) else paste0("?invite=", code)
invitation_by_code <- function(code) {
  code <- gsub("[^0-9a-f]", "", tolower(code %||% "")); if (nchar(code) < 12) return(NULL)
  i <- latest_by(store_read("invitations"), "invite_id"); i <- i[i$code == code, , drop = FALSE]
  if (nrow(i)) i[1, ] else NULL
}
invite_open <- function(inv) !is.null(inv) && inv$status == "open" && (!nzchar(inv$expires_on) || inv$expires_on >= today_chr())

track_record <- function() {
  o <- latest_by(store_read("outcomes"), "programme_id"); p <- store_read("programmes")
  won <- o[o$result == "won", , drop = FALSE]; decided <- o[o$result %in% c("won", "lost"), , drop = FALSE]
  list(won = nrow(won), decided = nrow(decided), funders = unique(p$funder[p$programme_id %in% won$programme_id & nzchar(p$funder)]),
       text = get_settings()$track_record %||% "")
}

money <- function(x) { x <- num0(x); if (!x) "" else paste0("\u00a3", format(round(x), big.mark = ",", scientific = FALSE)) }

# The public page. inv = invitation row, opp = programme row, state = "form" | "sent" | "closed" | "missing"
invite_public_ui <- function(inv, opp, state = "form", error = NULL) {
  s <- get_settings(); org <- s$org_name %||% APP_NAME
  if (state == "missing" || is.null(inv)) return(div(class = "wrap", div(class = "lock-card", h3("This invitation link is not valid"),
    p("Check the link you were sent, or contact the person who sent it."))))
  show <- is_true(inv$show_programme)
  days <- if (grepl(ISO_DATE, opp$closes_date %||% "")) as.integer(as.Date(opp$closes_date) - Sys.Date()) else NA
  rec <- track_record()
  fact <- function(label, value) if (nzchar(value %||% "")) div(class = "inv-fact", div(class = "inv-fact-l", label), div(class = "inv-fact-v", value))
  div(class = "wrap inv-page",
    div(class = "inv-hero",
      div(class = "eyebrow", org, " invites you to collaborate"),
      h1(inv$headline),
      if (show) p(class = "inv-sub", opp$programme_name, if (nzchar(opp$funder)) paste0(" - ", opp$funder)),
      div(class = "inv-facts",
        fact("Funding available", if (show) (if (num0(opp$max_gbp)) paste("Up to", money(opp$max_gbp)) else opp$amount_text) else ""),
        fact("Funding rate", if (show && num0(opp$funding_rate_pct)) paste0(num0(opp$funding_rate_pct), "%") else ""),
        fact("Your role", inv$role_offered),
        fact("Your share of the budget", if (num0(inv$budget_share_pct)) paste0(num0(inv$budget_share_pct), "%") else ""),
        fact("Grant to you (estimate)", money(inv$grant_estimate_gbp)),
        fact("Time it needs", inv$time_commitment),
        fact("Deadline", if (!is.na(days) && show) sprintf("%s (%d days)", opp$closes_date, days) else if (!is.na(days)) sprintf("in %d days", days) else ""))),
    layout_columns(col_widths = c(7, 5),
      div(class = "inv-body",
        h3("The opportunity"), div(class = "inv-text", inv$pitch),
        if (nzchar(inv$what_we_bring)) tagList(h3("What we bring"), div(class = "inv-text", inv$what_we_bring)),
        if (nzchar(inv$what_we_need)) tagList(h3("What we are looking for"), div(class = "inv-text", inv$what_we_need)),
        if (rec$won > 0 || nzchar(rec$text)) tagList(h3("Our track record"),
          if (rec$won > 0) p(sprintf("%d bid(s) won%s.", rec$won, if (rec$decided) sprintf(" out of %d decided", rec$decided) else ""),
                             if (length(rec$funders)) paste0(" Funders: ", paste(head(rec$funders, 6), collapse = ", "), ".")),
          if (nzchar(rec$text)) div(class = "inv-text", rec$text)),
        if (show && grepl("^https?://", opp$source_url %||% "")) p(class = "small", "Funder's page: ",
          tags$a(href = opp$source_url, target = "_blank", rel = "noopener", opp$source_url))),
      div(class = "inv-form card-like",
        if (state == "sent") tagList(h3(icon("circle-check"), " Thank you"),
          p("We have your details and will be in touch within a few working days. If you are a good fit we will send you a link ",
            "to the shared workspace, with no password needed."))
        else if (state == "closed" || !invite_open(inv)) tagList(h3("This invitation has closed"), p("Thank you for your interest. Contact us if you would still like to talk."))
        else tagList(
          h3("I'm interested"),
          p(class = "small muted", "Two minutes. No account needed."),
          textInput("inv_name", "Your name", width = "100%"),
          textInput("inv_email", "Work email", width = "100%"),
          textInput("inv_org", "Organisation", width = "100%"),
          selectInput("inv_org_type", "Type of organisation", c("Company (SME)", "Large company", "University or research body",
                      "Public sector", "Charity or non-profit", "Freelancer", "Other"), width = "100%"),
          textInput("inv_country", "Country", "United Kingdom", width = "100%"),
          textAreaInput("inv_skills", "What you could bring (skills, facilities, data, past projects)", rows = 3, width = "100%"),
          textAreaInput("inv_msg", "Anything else? (optional)", rows = 2, width = "100%"),
          div(class = "hp", textInput("inv_website", "Leave this empty")),
          div(class = "small privacy", tags$b("Your details. "), s$privacy_notice, " ",
              "Questions or deletion requests: ", privacy_contact(), "."),
          checkboxInput("inv_consent", "I agree to you keeping these details to discuss this collaboration.", FALSE),
          uiOutput("inv_error"),
          actionButton("inv_submit", "Send", class = "btn-brand", icon = icon("paper-plane")))))
  )
}
privacy_contact <- function() { x <- get_settings()$privacy_contact %||% ""; if (nzchar(x)) x else (cfg$admin_emails[1] %||% "") }

# Server part of the public page (runs in app.R before sign-in).
invite_public_server <- function(input, output, session, code_r) {
  st <- reactiveValues(state = "form", error = NULL, sent = 0, viewed = FALSE)
  observe({
    code <- code_r(); req(nzchar(code), !st$viewed)
    inv <- invitation_by_code(code)
    if (!is.null(inv)) log_view("public", "invitation", inv$invite_id, "view", "shared")
    st$viewed <- TRUE
  })
  observeEvent(input$inv_submit, {
    inv <- invitation_by_code(code_r()); if (!invite_open(inv)) { st$state <- "closed"; return() }
    if (nzchar(input$inv_website %||% "")) { st$state <- "sent"; return() }          # bot filled the hidden field
    if (st$sent >= 3) { st$error <- "Thank you: we already have your reply."; return() }
    email <- tolower(trimws(input$inv_email %||% "")); name <- trimws(input$inv_name %||% "")
    if (!nzchar(name)) { st$error <- "Please give your name."; return() }
    if (!grepl("^[^@\\s<>]+@[^@\\s<>]+\\.[A-Za-z]{2,}$", email, perl = TRUE)) { st$error <- "Please give a valid email address."; return() }
    if (!isTRUE(input$inv_consent)) { st$error <- "Please tick the box so we can keep your details."; return() }
    clip <- function(x, n) substr(trimws(x %||% ""), 1, n)
    store_append("invite_responses", data.frame(response_id = new_id("rsp"), invite_id = inv$invite_id, programme_id = inv$programme_id,
      name = clip(name, 120), email = email, organisation = clip(input$inv_org, 160), org_type = clip(input$inv_org_type, 60),
      country = clip(input$inv_country, 60), skills = clip(input$inv_skills, 2000), message = clip(input$inv_msg, 2000), consent = "TRUE",
      consent_version = substr(token_hash(get_settings()$privacy_notice), 1, 12), status = "new", reviewed_by = "", reviewed_at = "",
      created_at = now_ts(), stringsAsFactors = FALSE), user = email)
    st$sent <- st$sent + 1; st$state <- "sent"; st$error <- NULL
    msg <- sprintf("New reply to the invitation '%s': %s (%s, %s).", inv$headline, name, input$inv_org %||% "", email)
    notify_event("assign", msg)
    admins <- unique(c(cfg$admin_emails, get_users()$email[get_users()$role == "admin"]))
    if (mail_ready() && length(admins)) tryCatch(send_email(admins, paste("New collaborator interest:", name),
      paste0(msg, "\n\nWhat they could bring: ", input$inv_skills %||% "", "\n\nReview it in Team up > Invitations.\n", cfg$app_url)), error = function(e) NULL)
  })
  output$inv_error <- renderUI(if (!is.null(st$error)) note("bad", st$error))
  list(state = reactive(st$state), error = reactive(NULL))
}

# ---- deals ----------------------------------------------------------------------------------
# Suggested numbers for a partner: their share of the bid's budget, and the grant at the programme's funding rate.
deal_numbers <- function(opp_id, share_pct, opps = store_read("programmes"), budget = store_read("budget")) {
  b <- latest_by(budget, "budget_id"); b <- b[b$programme_id == opp_id & b$category != "deleted", , drop = FALSE]
  o <- opps[opps$programme_id == opp_id, , drop = FALSE]
  total <- sum(num0(b$amount_gbp)); if (!total && nrow(o)) total <- num0(o$max_gbp[1])
  rate <- if (nrow(b) && sum(num0(b$amount_gbp))) round(100 * sum(num0(b$amount_gbp) * num0(b$funded_pct) / 100) / sum(num0(b$amount_gbp))) else num0(o$funding_rate_pct[1])
  cost <- round(total * num0(share_pct) / 100)
  list(total = total, rate = rate, cost = cost, grant = round(cost * rate / 100))
}
deals_latest <- function(d = store_read("deals")) latest_by(d, "deal_id")

# ---- document requests --------------------------------------------------------------------------
docs_latest <- function(d = store_read("doc_requests")) { d <- latest_by(d, "request_id"); d[d$status != "cancelled", , drop = FALSE] }
DOC_DONE <- c("uploaded", "accepted")

new_doc_request <- function(opp_id, email, doc_type, title, detail, due, user) {
  id <- new_id("doc")
  store_append("doc_requests", data.frame(request_id = id, programme_id = opp_id, email = tolower(email), doc_type = doc_type, title = title,
    detail = detail, due_date = due, status = "requested", file_name = "", file_ref = "", file_where = "", file_size = "", uploaded_at = "",
    reviewed_by = "", reviewed_at = "", review_note = "", requested_by = user, requested_at = now_ts(), updated_at = now_ts(),
    stringsAsFactors = FALSE), user = user)
  # an assignment too, so it is in the calendar, My actions, reminders and the follow-up board
  store_append("assignments", data.frame(assign_id = paste0("asg-", id), event_id = paste0("doc-", id), email = tolower(email), role = "lead",
    action = paste("Upload:", title), due_date = due, status = "assigned", note = "", assigned_by = user, assigned_at = now_ts(),
    updated_by = user, updated_at = now_ts(), last_reminder = "", reminders_sent = "0", stringsAsFactors = FALSE), user = user, log = FALSE)
  id
}
update_doc <- function(row, changes, user) {
  r <- row[1, intersect(names(row), SCHEMAS$doc_requests), drop = FALSE]
  for (k in names(changes)) r[[k]] <- as.character(changes[[k]]); r$updated_at <- now_ts()
  store_append("doc_requests", r, user = user)
  # keep the matching assignment in step
  a <- assignments_latest(); a <- a[a$assign_id == paste0("asg-", r$request_id), , drop = FALSE]
  if (nrow(a) && "status" %in% names(changes)) {
    st <- switch(changes$status, uploaded = "done", accepted = "done", rejected = "assigned", cancelled = "removed", NULL)
    if (!is.null(st)) save_assignment(a, list(status = st, note = changes$review_note %||% a$note), user)
  }
  invisible(r)
}

# ---- file storage (Google Drive shared-drive folder, else a local folder) ------------------------
uploads_dir <- function() { d <- Sys.getenv("CP_UPLOAD_DIR", "uploads"); dir.create(d, showWarnings = FALSE, recursive = TRUE); d }
drive_ready <- function() nzchar(get_settings()$drive_folder_id %||% "") && sa_key_available()
safe_file_name <- function(x) { x <- gsub("[^A-Za-z0-9._ -]", "_", basename(x %||% "file")); substr(x, 1, 120) }

file_put <- function(path, name, mime = "application/octet-stream") {
  name <- safe_file_name(name)
  if (drive_ready()) {
    tok <- google_token("https://www.googleapis.com/auth/drive")
    meta <- jsonlite::toJSON(list(name = name, parents = list(get_settings()$drive_folder_id)), auto_unbox = TRUE)
    bd <- paste0("cp", make_token(8))
    body <- c(charToRaw(paste0("--", bd, "\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n", meta, "\r\n--", bd,
                               "\r\nContent-Type: ", mime, "\r\n\r\n")), readBin(path, "raw", file.info(path)$size), charToRaw(paste0("\r\n--", bd, "--")))
    r <- httr::POST("https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&supportsAllDrives=true&fields=id",
                    httr::add_headers(Authorization = paste("Bearer", tok), `Content-Type` = paste0("multipart/related; boundary=", bd)),
                    body = body, httr::timeout(120))
    if (httr::status_code(r) >= 300) stop("Google Drive refused the upload (HTTP ", httr::status_code(r), "): ",
                                          substr(httr::content(r, "text", encoding = "UTF-8"), 1, 200))
    return(list(ref = httr::content(r)$id, where = "drive"))
  }
  ref <- paste0(make_token(8), "_", name)
  if (!file.copy(path, file.path(uploads_dir(), ref))) stop("Could not save the file.")
  list(ref = ref, where = "local")
}

file_get <- function(ref, where, dest) {
  if (identical(where, "drive")) {
    tok <- google_token("https://www.googleapis.com/auth/drive")
    r <- httr::GET(sprintf("https://www.googleapis.com/drive/v3/files/%s?alt=media&supportsAllDrives=true", utils::URLencode(ref, reserved = TRUE)),
                   httr::add_headers(Authorization = paste("Bearer", tok)), httr::write_disk(dest, overwrite = TRUE), httr::timeout(120))
    if (httr::status_code(r) >= 300) stop("Google Drive answered HTTP ", httr::status_code(r))
    return(invisible(dest))
  }
  src <- file.path(uploads_dir(), basename(ref))
  if (!file.exists(src)) stop("The file is no longer on this server (files kept on shinyapps.io are lost when it restarts: set a Drive folder in Admin > Storage).")
  file.copy(src, dest, overwrite = TRUE); invisible(dest)
}
