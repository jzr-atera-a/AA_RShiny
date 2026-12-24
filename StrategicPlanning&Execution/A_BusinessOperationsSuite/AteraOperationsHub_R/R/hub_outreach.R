# ============================================================================================================
# R/hub_outreach.R  (1.4.30) - one backbone for everything the app sends to people
#
#   hub_utm_tag()            adds utm_source / utm_medium / utm_campaign to every atera-analytics.co.uk link in a
#                            text, so Google Analytics can show which email, post or invite brought visitors
#                            (Website: Audience > Acquisition > Outreach impact).
#   hub_send_mail()          ONE send step for Send Email, Send Invites (Titan) and the weekly summary:
#                            picks the mailbox (Titan when signed in, else the SMTP connection), tags the links,
#                            sends with the existing tested engines (titan_send_mail / send_email_with_curl),
#                            then logs the message and, when asked, creates a follow-up Commitment.
#   hub_comms_log()          records every sent message / post (email, invite, LinkedIn, Slack) in a local log and
#                            in the BigQuery communications table (new columns added once, nothing removed).
#   hub_follow_up()          a follow-up date becomes a Commitment (Plans & Calendar > Commitments).
#   comms_sent_by_campaign() messages sent per campaign (used by Outreach impact).
#   hub_contact_timeline()   what we sent to a contact and the follow-ups still open (Explore Contacts).
#   hub_mail_settings()      the one place the SMTP settings live: SMTP Settings (Communications) and
#                            API Settings > Email (SMTP) both read and write it. The password is never stored
#                            on disk by this file; it stays in memory for the session (or in the SecA keys folder).
# ============================================================================================================

HUB_SITE_HOSTS <- c("atera-analytics.co.uk", "www.atera-analytics.co.uk")
HUB_UTM <- list(email = c("email", "email"), invite = c("calendar_invite", "email"), linkedin = c("linkedin", "social"),
                slack = c("slack", "chat"), summary = c("weekly_summary", "email"))

hub_campaign_default <- function(channel) paste0(channel, "-", format(Sys.Date(), "%Y-%m"))
hub_campaign_clean <- function(x) { x <- tolower(trimws(as.character(x %||% ""))); x <- gsub("[^a-z0-9_-]+", "-", x); gsub("^-+|-+$", "", x) }

# Add campaign tags to every link to the website in `text` (plain text or HTML). Links that already carry
# utm_ parameters are left alone; the #fragment stays at the end.
hub_utm_tag <- function(text, channel = "email", campaign = "") {
  if (is.null(text) || !nzchar(text)) return(text)
  sm <- HUB_UTM[[channel]] %||% c(channel, "referral")
  camp <- hub_campaign_clean(campaign); if (!nzchar(camp)) camp <- hub_campaign_default(channel)
  rx <- "(https?://(?:www\\.)?atera-analytics\\.co\\.uk[^\\s\"'<>)\\]]*)"
  m <- gregexpr(rx, text, perl = TRUE)
  links <- regmatches(text, m)[[1]]
  if (!length(links)) return(text)
  tagged <- vapply(links, function(u) {
    if (grepl("[?&]utm_", u)) return(u)
    trail <- regmatches(u, regexpr("[.,;:!?]+$", u)); if (!length(trail)) trail <- ""
    core <- substr(u, 1, nchar(u) - nchar(trail))
    frag <- ""; if (grepl("#", core, fixed = TRUE)) { frag <- sub("^[^#]*", "", core); core <- sub("#.*$", "", core) }
    q <- sprintf("utm_source=%s&utm_medium=%s&utm_campaign=%s", sm[1], sm[2], utils::URLencode(camp, reserved = TRUE))
    paste0(core, if (grepl("?", core, fixed = TRUE)) "&" else "?", q, frag, trail)
  }, "")
  regmatches(text, m) <- list(unname(tagged))
  text
}

# ---- the local log (always written; BigQuery is added when connected) --------------------------------------
hub_comms_log_file <- function() file.path(content_root(), "_hub_data", "comms_log.json")
hub_comms_history <- function(days = 3650) {
  f <- hub_comms_log_file(); if (!file.exists(f)) return(list())
  x <- tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list())
  Filter(function(r) !is.null(r$date) && as.Date(r$date) >= Sys.Date() - days, x)
}

# Columns added to the communications table (once per connection). Existing columns are untouched.
hub_comms_bq_columns <- function(api_manager) {
  if (isTRUE(api_manager$bq_time_zone_ready[["comms_backbone"]])) return(invisible(TRUE))
  ok <- tryCatch({
    api_manager$bq_need("communications")
    bigrquery::bq_project_query(api_manager$bq_project_id, sprintf(paste(
      "ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS status STRING, ADD COLUMN IF NOT EXISTS subject STRING,",
      "ADD COLUMN IF NOT EXISTS recipients STRING, ADD COLUMN IF NOT EXISTS campaign STRING,",
      "ADD COLUMN IF NOT EXISTS follow_up_date STRING, ADD COLUMN IF NOT EXISTS commitment_id STRING,",
      "ADD COLUMN IF NOT EXISTS source STRING, ADD COLUMN IF NOT EXISTS source_ref STRING"), api_manager$bq_full_table_communications))
    TRUE }, error = function(e) { app_log_line("COMMS", paste("could not add the log columns:", conditionMessage(e))); FALSE })
  if (ok) api_manager$bq_time_zone_ready[["comms_backbone"]] <- TRUE
  invisible(ok)
}
app_log_line <- function(tag, msg) cat(sprintf("[%s] %s\n", tag, msg))

# The app has two managers per session: the main one (contacts, communications, SMTP) and the Plans & Calendar
# one (api_manager$dpet: commitments, events, Titan). These find the right one from either side.
hub_main_mgr <- function(am) {
  d <- tryCatch(shiny::getDefaultReactiveDomain(), error = function(e) NULL)
  m <- if (!is.null(d)) tryCatch(d$userData$hub_api, error = function(e) NULL) else NULL
  m %||% am
}
hub_commit_mgr <- function(am) {
  m <- hub_main_mgr(am)
  if (!is.null(m) && !is.null(tryCatch(m$dpet, error = function(e) NULL))) return(m$dpet)
  if (is.function(tryCatch(am$bq_insert_commitment, error = function(e) NULL))) return(am)
  NULL
}

hub_comms_log <- function(api_manager = NULL, channel, text, subject = "", recipients = character(0), contact_id = "",
                          campaign = "", follow_up = NA, commitment_id = "", url = "", status = "sent") {
  if (!is.null(api_manager)) api_manager <- hub_main_mgr(api_manager)
  rec <- list(date = format(Sys.Date()), time = format(Sys.time(), "%H:%M"), channel = channel, subject = subject,
              recipients = as.list(recipients), contact_id = contact_id %||% "", campaign = campaign %||% "",
              follow_up = if (is.na(follow_up)) "" else format(as.Date(follow_up)), commitment_id = commitment_id %||% "",
              url = url %||% "", status = status, chars = nchar(text %||% ""), text = substr(text %||% "", 1, 4000))
  f <- hub_comms_log_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  x <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
  x[[length(x) + 1]] <- rec
  tryCatch(writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE), f), error = function(e) NULL)
  bq <- FALSE
  if (!is.null(api_manager) && isTRUE(api_manager$bq_authenticated)) bq <- tryCatch({
    hub_comms_bq_columns(api_manager)
    api_manager$bq_insert_communication(data.frame(
      message_id = uuid::UUIDgenerate(), contact_id = contact_id %||% "", channel_type = channel,
      communication_purpose = "sent", language = "", message_length = as.character(nchar(text %||% "")),
      message_content = text %||% "", created_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
      status = status, subject = subject %||% "", recipients = paste(recipients, collapse = ", "),
      campaign = campaign %||% "", follow_up_date = rec$follow_up, commitment_id = as.character(commitment_id %||% ""),
      source = "app", source_ref = url %||% "", stringsAsFactors = FALSE))
    TRUE }, error = function(e) { app_log_line("COMMS", paste("BigQuery log failed (kept locally):", conditionMessage(e))); FALSE })
  invisible(list(local = TRUE, bigquery = bq))
}

# A follow-up date becomes a Commitment (Plans & Calendar > Commitments); returns its id or "".
hub_follow_up <- function(api_manager, date, who, subject, channel = "email", contact = "") {
  if (is.null(date) || length(date) == 0 || is.na(date)) return("")
  api_manager <- hub_commit_mgr(api_manager)
  if (is.null(api_manager) || !isTRUE(api_manager$bq_authenticated)) { app_log_line("COMMS", "follow-up not added: BigQuery (Plans) not connected"); return("") }
  tryCatch({
    df <- data.frame(category = "Communication", sector = "Follow-up", topic = substr(subject %||% channel, 1, 80),
                     commitment_date = format(Sys.Date()), deadline = format(as.Date(date)), status = "Not Started",
                     description = sprintf("Follow up: %s (%s sent %s)", subject %||% "", channel, format(Sys.Date(), "%d %b %Y")),
                     stakeholders = paste(c(contact, who), collapse = " "), value_of_delivery = "Keep the conversation moving",
                     consequences_of_failure = "The contact goes cold", trello_card_id = "N/A", trello_card_url = "N/A",
                     stringsAsFactors = FALSE)
    as.character(api_manager$bq_insert_commitment(df) %||% "")
  }, error = function(e) { app_log_line("COMMS", paste("follow-up not created:", conditionMessage(e))); "" })
}

# The contact (if any) that owns one of these e-mail addresses.
hub_contact_for <- function(api_manager, emails) {
  api_manager <- hub_main_mgr(api_manager)
  cc <- tryCatch(api_manager$contacts_cache, error = function(e) NULL)
  if (is.null(cc) || !nrow(cc) || !"email" %in% names(cc)) return("")
  k <- match(tolower(trimws(emails)), tolower(trimws(cc$email))); k <- k[!is.na(k)]
  if (length(k)) as.character(cc$contact_id[k[1]]) else ""
}

# ONE send step. account: "auto" (Titan when signed in, else SMTP), "titan" or "smtp".
hub_send_mail <- function(api_manager, to, subject, body, cc = NULL, attachments = NULL, calendar = NULL,
                          account = "auto", channel = if (is.null(calendar)) "email" else "invite",
                          campaign = "", tag_links = TRUE, contact_id = "", follow_up = NA) {
  body2 <- if (isTRUE(tag_links)) hub_utm_tag(body, channel, campaign) else body
  camp <- hub_campaign_clean(campaign); if (!nzchar(camp)) camp <- hub_campaign_default(channel)
  tc <- tryCatch(api_manager$dpet$titan_credentials(), error = function(e) list(user = "", pass = ""))
  use_titan <- identical(account, "titan") || (identical(account, "auto") && nzchar(tc$user %||% "") && !isTRUE(api_manager$smtp_connected))
  if (identical(account, "auto") && nzchar(tc$user %||% "") && isTRUE(api_manager$smtp_connected)) use_titan <- FALSE
  if (use_titan) {
    if (!nzchar(tc$user %||% "")) stop("Sign in to the Titan mailbox first (API Settings > Titan, or authenticateT.R in the keys folder).", call. = FALSE)
    sm <- shiny::isolate(api_manager$dpet$titan_smtp()) %||% list()
    host <- sm$host %||% ""; if (!nzchar(host)) host <- DPET_ENV$titan_smtp_default_host(shiny::isolate(api_manager$dpet$titan_state())$server %||% "")
    DPET_ENV$titan_send_mail(tc$user, tc$pass, host, sm$port %||% 465, to, subject, body2, cc = cc, attachments = attachments, calendar = calendar)
  } else {
    if (!isTRUE(api_manager$smtp_connected)) stop("No mailbox is open: open the connection in Communications > SMTP Settings, or sign in to Titan.", call. = FALSE)
    api_manager$send_email(to = to, subject = subject, body = body2, attachments = attachments, cc = cc, calendar = calendar)
  }
  if (!nzchar(contact_id %||% "")) contact_id <- hub_contact_for(api_manager, c(to, cc))
  cid <- hub_follow_up(api_manager, follow_up, paste(to, collapse = ", "), subject, channel)
  hub_comms_log(api_manager, channel, body2, subject, c(to, cc), contact_id, camp, follow_up, cid)
  invisible(list(mailbox = if (use_titan) "Titan" else "SMTP", campaign = camp, commitment_id = cid, body = body2))
}

# Messages sent per campaign (local log; used by Website: Audience > Acquisition > Outreach impact).
comms_sent_by_campaign <- function() {
  h <- hub_comms_history(); if (!length(h)) return(NULL)
  camp <- vapply(h, function(r) as.character(r$campaign %||% ""), ""); camp <- camp[nzchar(camp)]
  if (!length(camp)) return(NULL)
  t <- table(camp); data.frame(campaign = names(t), n = as.numeric(t), stringsAsFactors = FALSE)
}

# What we sent to a contact and the follow-ups still open.
hub_contact_timeline <- function(api_manager, contact) {
  id <- as.character(contact$contact_id %||% ""); em <- tolower(trimws(as.character(contact$email %||% "")))
  loc <- Filter(function(r) identical(as.character(r$contact_id %||% ""), id) ||
                  (nzchar(em) && em %in% tolower(trimws(unlist(r$recipients)))), hub_comms_history())
  rows <- lapply(loc, function(r) data.frame(when = paste(r$date, r$time %||% ""), channel = r$channel %||% "", subject = r$subject %||% "",
                                             campaign = r$campaign %||% "", follow_up = r$follow_up %||% "", stringsAsFactors = FALSE))
  d <- if (length(rows)) do.call(rbind, rows) else data.frame(when = character(0), channel = character(0), subject = character(0), campaign = character(0), follow_up = character(0))
  if (nzchar(id) && isTRUE(api_manager$bq_authenticated)) {
    b <- tryCatch(api_manager$bq_get_recent_messages(id, 50), error = function(e) NULL)
    if (!is.null(b) && nrow(b)) {
      g <- function(col) if (col %in% names(b)) as.character(b[[col]]) else rep("", nrow(b))
      bb <- data.frame(when = substr(g("created_at"), 1, 16), channel = g("channel_type"),
                       subject = ifelse(nzchar(g("subject")), g("subject"), paste0(substr(g("message_content"), 1, 60), "\u2026")),
                       campaign = g("campaign"), follow_up = g("follow_up_date"), stringsAsFactors = FALSE)
      bb$subject[g("status") %in% c("", NA) & g("communication_purpose") != "sent"] <- paste("(draft)", bb$subject[g("status") %in% c("", NA) & g("communication_purpose") != "sent"])
      d <- rbind(d, bb)
    }
  }
  d$follow_up[is.na(d$follow_up)] <- ""
  d <- d[!duplicated(paste(substr(d$when, 1, 16), d$channel, d$subject)), , drop = FALSE]
  d[order(d$when, decreasing = TRUE), , drop = FALSE]
}

# ---- the one SMTP settings store (no password on disk) ------------------------------------------------------
hub_mail_settings_file <- function() file.path(content_root(), "_hub_data", "mail_settings.json")
hub_mail_settings <- function() {
  f <- hub_mail_settings_file()
  d <- list(host = "smtpout.secureserver.net", port = 465, user = "", provider = "Titan / GoDaddy (smtpout.secureserver.net)")
  if (!file.exists(f)) return(d)
  x <- tryCatch(jsonlite::fromJSON(f), error = function(e) list()); utils::modifyList(d, x[c("host", "port", "user", "provider")[c("host", "port", "user", "provider") %in% names(x)]])
}
hub_mail_settings_save <- function(host, port, user, provider = NULL) {
  f <- hub_mail_settings_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  x <- list(host = host, port = as.integer(port), user = user, provider = provider %||% "")
  tryCatch(writeLines(jsonlite::toJSON(x, auto_unbox = TRUE), f), error = function(e) NULL); invisible(x)
}

# The outreach options shown under every sender: campaign name, tag links, follow-up date.
hub_outreach_options_ui <- function(ns, channel = "email") {
  shiny::div(class = "well", style = "padding:10px 14px;margin:8px 0;background:#F4FAF9;border-color:#D5E3E2;",
    shiny::tags$strong(shiny::icon("bullseye"), " Tracking and follow-up"),
    shiny::fluidRow(
      shiny::column(4, shiny::textInput(ns("ob_campaign"), "Campaign name (for Google Analytics)", value = "",
                                        placeholder = hub_campaign_default(channel))),
      shiny::column(4, shiny::checkboxInput(ns("ob_tag"), "Tag links to atera-analytics.co.uk", value = TRUE)),
      shiny::column(4, suppressWarnings(shiny::dateInput(ns("ob_follow"), "Follow up by (optional)", value = NA, min = Sys.Date())))),
    shiny::p(style = "font-size:12px;color:#4A5A63;margin:0;",
             "Tagged links show up in Website: Audience > Acquisition > Outreach impact. A follow-up date adds a Commitment (Plans & Calendar > Commitments)."))
}
