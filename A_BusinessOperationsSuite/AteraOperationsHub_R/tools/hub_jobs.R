# tools/hub_jobs.R - 1.4.72 the scheduled job of Funding & Projects > Business Execution.
# Sends the AUTO posts and e-mails that are due, in business hours only, with the app closed. Windows Task Scheduler
# runs it every 15 minutes (the command is shown in Business Execution > Automation):
#   Rscript.exe "<app folder>\tools\hub_jobs.R" "<app folder>"
# It uses the keys folder like the app (the BigQuery service-account key, linkedin_cred.txt, authenticateT.R for the
# Titan mailbox) and reads them as plain text; it never prints or logs a key. It sends only items that are approved,
# in auto mode and due, and claims each item before sending, so the app and this job never send the same one twice.
# Confirm-mode items are never sent here. Output: one line per run in <save folder>/_hub_data/bizexec_jobs.log.

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) args[1] else Sys.getenv("HUB_ROOT", getwd())
setwd(root); Sys.setenv(HUB_ROOT = root)
suppressPackageStartupMessages({ library(jsonlite); library(httr); library(bigrquery) })
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

# Only the named functions of an app file are taken (the files are not run: no Shiny, no start-up).
take <- function(file, names) {
  ex <- parse(file.path(root, file), keep.source = FALSE)
  for (e in ex) if (is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) && as.character(e[[2]]) %in% names) eval(e, globalenv())
}
take("R/hub_content.R", "content_root")
take("R/utils_local_creds.R", c("cred_dir_default", "cred_dir_file", "cred_dir_saved", "cred_dir", "cred_local"))
take("R/utils_auto_keys.R", c("AUTO_KEY_FILES", "AUTO_KEY_PATTERNS", "auto_key_path", "auto_key_lines", "auto_kv_read", "auto_keys_extra"))
take("R/utils_linkedin.R", c("%|li|%", "LI_CRED_FILE", "li_cred_path", "li_cred_read", "li_version", "li_ready", "li_author", "li_headers", "li_stop", "li_escape", "li_refresh", "li_post"))
take("R/hub_outreach.R", c("hub_campaign_default", "hub_campaign_clean", "hub_utm_tag", "hub_comms_log_file", "hub_comms_history", "hub_main_mgr", "app_log_line", "hub_comms_log"))
titan <- new.env(); local({ ex <- parse(file.path(root, "R/dpet/utils_titan.R"), keep.source = FALSE); for (e in ex) if (is.call(e) && identical(e[[1]], as.name("<-"))) try(eval(e, titan), silent = TRUE) })
source(file.path(root, "R/hub_bizexec.R"))   # the engine (plain functions; the Shiny helpers at its end are not called)

log_run <- function(res) bx_job_log("scheduled job", res)
s <- bx_settings()
if (!bx_in_hours(bx_now(), s)) quit(save = "no", status = 0)   # outside business hours: nothing to do, no log line

res <- tryCatch({
  lc <- cred_local(project = "atera-2"); if (is.na(lc$json_path %||% NA)) stop("No BigQuery service-account key in the keys folder.")
  bigrquery::bq_auth(path = lc$json_path, cache = FALSE)
  m <- list(bq_authenticated = TRUE, bq_project_id = Sys.getenv("ATERA_BQ_PROJECT", "atera-2"), bq_dataset_id = Sys.getenv("ATERA_BQ_DATASET", "business_strategy"))
  senders <- list(
    linkedin = function(text) { cred <- li_cred_read(); if (!li_ready(cred)) stop("LinkedIn is not set up (linkedin_cred.txt).")
      r <- li_post(cred, text); hub_comms_log(NULL, "linkedin", text, substr(text, 1, 80)); if (nzchar(r)) paste0("https://www.linkedin.com/feed/update/", r, "/") else "" },
    email = function(to, subject, body, campaign, contact_id) {
      p <- auto_key_path("titan"); if (!nzchar(p)) stop("No authenticateT.R (Titan mailbox) in the keys folder.")
      a <- titan$titan_parse_auth_file(readLines(p, warn = FALSE)); if (!isTRUE(a$ok)) stop("authenticateT.R: ", a$msg)
      ex <- tryCatch(auto_keys_extra(), error = function(e) NULL)
      host <- Sys.getenv("ATERA_SMTP_HOST", titan$titan_smtp_default_host(ex$server %||% "")); port <- as.integer(Sys.getenv("ATERA_SMTP_PORT", "465"))
      camp <- hub_campaign_clean(campaign); if (!nzchar(camp)) camp <- hub_campaign_default("email"); b2 <- hub_utm_tag(body, "email", camp)
      titan$titan_send_mail(a$email, a$pass, host, port, to, subject, b2)
      hub_comms_log(NULL, "email", b2, subject, to, contact_id, camp); "Titan" })
  bx_run_due(m, senders, "job")
}, error = function(e) list(sent = 0L, failed = 1L, note = paste("job error:", conditionMessage(e))))
if ((res$sent %||% 0) + (res$failed %||% 0) > 0) log_run(res)
