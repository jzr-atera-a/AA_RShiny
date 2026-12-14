# modules/Cloud & Data/automation.R
# Cloud & Data > Automation > Scheduled Tasks (same as the Android app): they run by themselves while the app is open
# (checked every minute; a task that was due while the app was closed runs on the next start).
#   backup   daily   BigQuery backup zip of the chosen datasets to <home>/AteraHub/Backups (+ Google Drive), keep N
#   cloud    daily   Cloud refresh; a notice when the cost forecast is over budget or a new security finding appears
#   summary  weekly  the Today summary by email (Titan)

AUTO_TASKS <- data.frame(stringsAsFactors = FALSE,
  id = c("backup", "cloud", "summary"), title = c("Daily BigQuery backup", "Daily cloud check", "Weekly summary email"), days = c(1, 1, 7),
  what = c("Backs up every table of the chosen datasets (CSV + load scripts) to the Backups folder, keeps the newest copies, and uploads to Google Drive if it is set up.",
           "Refreshes Cloud & Data; tells you when the month forecast is over the budget or a new security finding appears.",
           "Emails the Today summary (costs, alerts, Library items due, backups) through Titan."))

auto_backup_dir <- function() file.path(path.expand("~"), "AteraHub", "Backups")
auto_on <- function(id, s = cloud_settings()) isTRUE(s$auto[[id]])
auto_result <- function(id, s = cloud_settings()) s$auto_result[[id]] %||% ""
auto_due <- function(id, s = cloud_settings()) {
  if (!auto_on(id, s)) return(FALSE)
  l <- s$auto_last[[id]]; if (is.null(l) || !nzchar(l)) return(TRUE)
  t <- as.POSIXct(l, format = "%Y-%m-%d %H:%M"); is.na(t) || difftime(Sys.time(), t, units = "mins") >= AUTO_TASKS$days[AUTO_TASKS$id == id] * 1440 - 30
}
auto_mark <- function(id, result) {
  s <- cloud_settings(); s$auto_last[[id]] <- format(Sys.time(), "%Y-%m-%d %H:%M"); s$auto_result[[id]] <- paste(format(Sys.time(), "%Y-%m-%d %H:%M"), result)
  cloud_save(auto_last = s$auto_last, auto_result = s$auto_result)
}

auto_run_backup <- function(api_manager, session) {
  if (!isTRUE(api_manager$bq_authenticated)) stop("not ready: BigQuery is not connected yet")
  s <- cloud_settings(); pr <- api_manager$bq_project_id
  st <- bqb_stats(pr, s$auto_datasets)
  if (is.null(st$tables) || !nrow(st$tables)) stop("no tables found in ", paste(s$auto_datasets, collapse = ", "))
  dir.create(auto_backup_dir(), recursive = TRUE, showWarnings = FALSE)
  f <- file.path(auto_backup_dir(), sprintf("bigquery_backup_auto_%s.zip", format(Sys.time(), "%Y%m%d%H%M")))
  sm <- bqb_backup_zip(pr, st$tables[st$tables$type == "table", c("dataset", "table")], "csv", f)
  old <- list.files(auto_backup_dir(), "^bigquery_backup_auto_.*\\.zip$", full.names = TRUE)
  old <- old[order(file.mtime(old), decreasing = TRUE)]; unlink(old[-seq_len(min(length(old), max(1, s$auto_keep %||% 7)))])
  drv <- ""
  if (isTRUE(s$auto_drive)) {
    r <- std_deliver(session, list(list(ext = "zip", format = "zip", bytes = readBin(f, "raw", file.size(f)))), diagram_placement("automation", "BigQuery backup"), "drive")
    drv <- if (isTRUE(r$ok)) ", uploaded to Google Drive" else paste0(", Drive: ", r$text)
  }
  sprintf("OK: %d table(s), %s rows, %s%s", sum(sm$result == "OK"), format(sum(sm$rows, na.rm = TRUE), big.mark = ","), basename(f), drv)
}

auto_run_cloud <- function(api_manager, session) {
  tryCatch(gcp_sa_path(), error = function(e) stop("not ready: no Google key loaded yet"))
  cs <- cloud_state(session); before <- cloud_settings()$snapshot$findings %||% 0; pr <- cloud_project(api_manager)
  cloud_run(cs, "resources", function() cs$resources <- gcp_resources(pr))
  cloud_run(cs, "apis", function() cs$services <- gcp_services(pr))
  cloud_run(cs, "security", function() { cs$public <- gcp_iam_policies(pr, "policy:(allUsers OR allAuthenticatedUsers)")
    o <- gcp_iam_policies(pr, "policy:roles/owner"); cs$owners <- o[o$role == "roles/owner", , drop = FALSE]; cs$keys <- gcp_sa_keys(pr) })
  cloud_run(cs, "savings", function() { x <- gcp_savings(pr, cs$resources$location %||% character(0)); cs$recs <- x$recs; cs$rec_errors <- x$errors })
  tb <- cloud_settings()$billing_table
  if (nzchar(tb %||% "")) cloud_run(cs, "costs", function() cs$costs <- gcp_costs(pr, tb))
  cs$tick <- cs$tick + 1
  s <- cloud_settings(); sn <- s$snapshot; alerts <- character(0)
  if ((s$budget %||% 0) > 0 && (sn$forecast %||% 0) > s$budget) alerts <- c(alerts, sprintf("Month forecast %s is over the budget %s", cloud_money(sn$forecast, sn$currency %||% ""), cloud_money(s$budget, sn$currency %||% "")))
  if ((sn$findings %||% 0) > before) alerts <- c(alerts, sprintf("%d security finding(s) (was %d)", sn$findings, before))
  errs <- names(Filter(function(p) nzchar(p$error %||% ""), cs$parts))
  if (length(alerts)) showNotification(paste("Google Cloud alert:", paste(alerts, collapse = "; ")), type = "warning", duration = NULL, session = session)
  paste0(if (length(alerts)) paste("ALERT:", paste(alerts, collapse = "; ")) else "OK, no alerts", if (length(errs)) sprintf(" (not read: %s)", paste(errs, collapse = ", ")) else "")
}

auto_run_summary <- function(api_manager, session) {
  if (!isTRUE(api_manager$smtp_connected)) stop("not ready: Titan mail is not set up")
  to <- trimws(cloud_settings()$auto_email %||% ""); if (!grepl("@", to)) stop("no email address to send to")
  api_manager$send_email(to, "Atera Hub weekly summary", today_summary(api_manager))
  paste("sent to", to)
}

# Runs what is due. Returns TRUE if anything ran.
auto_tick <- function(api_manager, session, only = NULL) {
  ran <- FALSE
  for (id in AUTO_TASKS$id) {
    if (!is.null(only) && id != only) next
    if (is.null(only) && !auto_due(id)) next
    r <- tryCatch(switch(id, backup = auto_run_backup(api_manager, session), cloud = auto_run_cloud(api_manager, session), auto_run_summary(api_manager, session)),
                  error = function(e) e)
    if (inherits(r, "error")) {
      if (grepl("^not ready", conditionMessage(r)) && is.null(only)) next   # try again on the next tick, once the keys are loaded
      cat(sprintf("[Automation] %s failed: %s\n", id, conditionMessage(r)))
      auto_mark(id, paste("Failed:", conditionMessage(r)))
      showNotification(sprintf("Atera Hub: %s failed: %s", AUTO_TASKS$title[AUTO_TASKS$id == id], conditionMessage(r)), type = "error", duration = 20, session = session)
    } else { cat(sprintf("[Automation] %s: %s\n", id, r)); auto_mark(id, r) }
    ran <- TRUE
  }
  ran
}

automation_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Scheduled tasks", status = "primary", solidHeader = TRUE, width = 12,
      p("They run by themselves while the app is open (checked every minute). A task that was due while the app was closed runs soon after the next start."),
      uiOutput(ns("tasks"))),
    box(title = "Settings", status = "info", solidHeader = TRUE, width = 12,
      fluidRow(column(6, selectizeInput(ns("datasets"), "Datasets to back up", choices = c("business_strategy", "Wonderfulp_March"), multiple = TRUE, options = list(create = TRUE), width = "100%")),
               column(2, numericInput(ns("keep"), "Backups to keep", value = 7, min = 1, max = 60)),
               column(4, br(), checkboxInput(ns("drive"), "Also upload backups to Google Drive"))),
      fluidRow(column(6, textInput(ns("email"), "Send the weekly summary to", width = "100%")),
               column(6, br(), actionButton(ns("save"), "Save settings", icon = icon("floppy-disk"), class = "btn-success"))),
      p(class = "text-muted", "Backups go to: ", tags$code(auto_backup_dir()))))
}

automation_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0)
    s0 <- cloud_settings()
    updateSelectizeInput(session, "datasets", choices = unique(c("business_strategy", "Wonderfulp_March", s0$auto_datasets)), selected = s0$auto_datasets)
    updateNumericInput(session, "keep", value = s0$auto_keep %||% 7); updateCheckboxInput(session, "drive", value = isTRUE(s0$auto_drive))
    updateTextInput(session, "email", value = s0$auto_email %||% "")
    observeEvent(input$save, { cloud_save(auto_datasets = as.list(input$datasets %||% character(0)), auto_keep = as.integer(input$keep %||% 7),
                                          auto_drive = isTRUE(input$drive), auto_email = trimws(input$email %||% ""))
      showNotification("Scheduled task settings saved.", type = "message") })
    output$tasks <- renderUI({
      tick(); s <- cloud_settings()
      tagList(lapply(seq_len(nrow(AUTO_TASKS)), function(i) { t <- AUTO_TASKS[i, ]
        tags$div(style = "border:1px solid #d7e6e6;border-radius:8px;padding:10px 12px;margin-bottom:10px",
          fluidRow(column(8, tags$b(t$title), tags$div(class = "text-muted", t$what),
                          tags$div(style = "margin-top:4px", if (auto_on(t$id, s)) (auto_result(t$id, s) %|g|% "not run yet") else paste0("off", if (nzchar(auto_result(t$id, s))) paste(" - last run:", auto_result(t$id, s)) else ""))),
                   column(4, checkboxInput(session$ns(paste0("on_", t$id)), "On", value = auto_on(t$id, s)),
                          actionButton(session$ns(paste0("run_", t$id)), "Run now", icon = icon("play")))))
      }))
    })
    for (tid in AUTO_TASKS$id) local({
      t <- tid
      observeEvent(input[[paste0("on_", t)]], { s <- cloud_settings(); if (!identical(isTRUE(s$auto[[t]]), isTRUE(input[[paste0("on_", t)]]))) {
        s$auto[[t]] <- isTRUE(input[[paste0("on_", t)]]); cloud_save(auto = s$auto); cat(sprintf("[Automation] %s %s\n", t, if (s$auto[[t]]) "on" else "off")) } }, ignoreInit = TRUE)
      observeEvent(input[[paste0("run_", t)]], { withProgress(message = paste("Running:", AUTO_TASKS$title[AUTO_TASKS$id == t]), auto_tick(api_manager, session, only = t)); tick(tick() + 1) })
    })
    # the clock: every minute while this page is open in a browser
    observe({ invalidateLater(60000); if (isolate(auto_tick(api_manager, session))) isolate(tick(tick() + 1)) })
  })
}
