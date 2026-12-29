# tests/hub/run_bizexec_app.R (1.4.72) - TEST ONLY: runs the app with the Business Execution tables in memory and
# fake senders (nothing is posted or e-mailed: each "send" is printed), so Funding & Projects > Business Execution can
# be tried in a browser without BigQuery, LinkedIn or a mailbox. GA4 shows its demo data. The goals tables are in
# memory too (as tests/hub/run_goals_app.R), with two official objectives.
# Run: HUB_ROOT=<app folder> Rscript tests/hub/run_bizexec_app.R [port]
setwd(Sys.getenv("HUB_ROOT", ".")); source("global.R")
BX_MEM <- new.env()
BX_IO <- list(ready = function(m) TRUE, read = function(m, k) BX_MEM[[k]],
              append = function(m, k, df) { BX_MEM[[k]] <- rbind(bx_shape(BX_MEM[[k]], k), bx_shape(df, k)); cat("[test store]", k, "+", nrow(df), "\n"); invisible(TRUE) })
bx_connected <- function(m) TRUE
bx_app_senders <- function(m) list(linkedin = function(text) { cat("[fake LinkedIn post]", substr(text, 1, 60), "\n"); "https://www.linkedin.com/feed/update/test/" },
                                   email = function(to, subject, body, campaign, contact_id) { cat("[fake e-mail]", paste(to, collapse = ","), "|", subject, "\n"); "test mailbox" })
GOALS_MEM <- new.env()
DPET_ENV$GOALS_IO <- list(ready = function(m) TRUE,
  read = function(m, k, year) { d <- GOALS_MEM[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
  append = function(m, k, df) { GOALS_MEM[[k]] <- rbind(DPET_ENV$goals_shape(GOALS_MEM[[k]], k), DPET_ENV$goals_shape(df, k)); invisible(TRUE) })
DPET_ENV$goals_connected <- function(m) TRUE
local({ fm <- list(bq_project_id = "p", bq_dataset_id = "d"); options(atera.goals_today = as.Date("2027-01-10"))
  DPET_ENV$goals_save_annual(fm, 2027, list(goal_type = "official", title = "Win 3 funded projects", areas = "professional,economic"))
  DPET_ENV$goals_save_annual(fm, 2027, list(goal_type = "official", title = "Grow Atera Analytics enquiries", areas = "influence,focus"))
  options(atera.goals_today = NULL) })
if (nzchar(Sys.getenv("BX_SEED"))) local({   # a realistic start: targets, a few posts and e-mails, two applications
  m <- list(); d <- bx_today(); y <- as.integer(format(d, "%Y")); ym <- format(d, "%Y-%m")
  bx_save_target(m, list(name = "Website enquiries", area = "Website", source = "ga4ev:generate_lead", period = "month", target_value = 12, year = y, goal_id = "AG-2027-02"))
  bx_save_target(m, list(name = "Website sessions", area = "Website", source = "ga4:sessions", period = "month", target_value = 1500, year = y))
  bx_save_target(m, list(name = "LinkedIn posts", area = "LinkedIn", source = "linkedin:posts", period = "month", target_value = 8, year = y, goal_id = "AG-2027-02"))
  bx_save_target(m, list(name = "Revenue", area = "Revenue", source = "manual", period = "quarter", target_value = 60000, unit = "GBP", year = y, goal_id = "AG-2027-01"))
  bx_save_target(m, list(name = "Grant funding won", area = "Grants", source = "grants:won_amount", period = "year", target_value = 300000, unit = "GBP", year = y, goal_id = "AG-2027-01"))
  bx_save_target(m, list(name = "Applications submitted", area = "Grants", source = "grants:submitted", period = "quarter", target_value = 2, year = y))
  bx_set_actual(m, "BT-004", bx_period_key("quarter", d), 9000)
  at <- function(days, hm) format(bx_next_open(as.POSIXct(paste(d + days, hm))), "%Y-%m-%d %H:%M")
  bx_queue_save(m, list(channel = "linkedin", title = "Case study: retail forecasting", body = "How we cut forecast error for a UK retailer...", scheduled_at = format(bx_now() - 3600, "%Y-%m-%d %H:%M"), mode = "confirm", status = "approved"))
  bx_queue_save(m, list(channel = "linkedin", title = "Innovate UK bid news", body = "We are bidding for Innovate UK Smart funding...", scheduled_at = at(2, "10:00"), mode = "auto", status = "approved"))
  bx_queue_save(m, list(channel = "email", title = "Partner intro", body = "Dear Ana, ...", subject = "Partnering on the Smart bid", recipients = "ana@example.com", scheduled_at = at(1, "09:30"), mode = "confirm", status = "approved"))
  bx_queue_save(m, list(channel = "linkedin", title = "Webinar invite (draft)", body = "Join our analytics webinar...", scheduled_at = at(3, "11:00"), mode = "auto", status = "draft"))
  qs <- list(list(q = "What is the need or challenge?", limit = 400, guidance = "Evidence of the problem and the market", answer = paste(rep("Retailers lose margin to poor forecasts.", 30), collapse = " ")),
             list(q = "What is the innovation?", limit = 400, guidance = "Novelty and IP", answer = ""), list(q = "Team and resources", limit = 300, guidance = "", answer = "Our team has 12 years of analytics delivery."))
  bx_save_grant(m, list(programme = "Innovate UK Smart Grants", competition = format(d, "Round %b %Y"), deadline = format(d + 24), stage = "Drafting", amount_requested = 180000, goal_id = "AG-2027-01",
                        brief = "Scope: game-changing, commercially viable innovation. Assessed on need, approach, innovation, team, market, risks, value for money.", questions_json = as.character(jsonlite::toJSON(qs, auto_unbox = TRUE))))
  bx_save_grant(m, list(programme = "Innovate UK Feasibility Study", deadline = format(d - 40), stage = "Submitted", amount_requested = 50000, submitted_on = format(d - 45)))
})
port <- as.integer(commandArgs(TRUE)[1] %||% 8898)
shiny::runApp(shinyApp(ui = create_ui(), server = create_server()), port = port, launch.browser = FALSE)
