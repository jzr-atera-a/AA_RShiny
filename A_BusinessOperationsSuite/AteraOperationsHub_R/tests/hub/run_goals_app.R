# tests/hub/run_goals_app.R (1.4.69) - TEST ONLY: runs the app with the goals tables in memory instead of BigQuery,
# so the Goals tabs and the planners' "Link to my goals" box can be tried in a browser without a BigQuery key.
# The planners' own tables are not faked: their saves still need BigQuery.
# Run: HUB_ROOT=<app folder> Rscript tests/hub/run_goals_app.R [port]
setwd(Sys.getenv("HUB_ROOT", ".")); source("global.R")
GOALS_MEM <- new.env()
DPET_ENV$GOALS_IO <- list(ready = function(m) TRUE,
  read = function(m, k, year) { d <- GOALS_MEM[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
  append = function(m, k, df) { GOALS_MEM[[k]] <- rbind(DPET_ENV$goals_shape(GOALS_MEM[[k]], k), DPET_ENV$goals_shape(df, k)); cat("[test store]", k, "+", nrow(df), "\n"); invisible(TRUE) })
DPET_ENV$goals_connected <- function(m) TRUE   # the in-memory store is always "connected"
if (nzchar(Sys.getenv("GOALS_TODAY"))) {   # e.g. GOALS_TODAY=2027-02-05: two official goals made in January, then "today" moves on
  options(atera.goals_today = as.Date("2027-01-10")); fm <- list(bq_project_id = "p", bq_dataset_id = "d")
  DPET_ENV$goals_save_annual(fm, 2027, list(goal_type = "official", title = "Win 3 funded projects", target = "3", areas = "professional,economic"))
  DPET_ENV$goals_save_annual(fm, 2027, list(goal_type = "unofficial", title = "Run a half marathon", areas = "physical"))
  if (nzchar(Sys.getenv("GOALS_SEED_FULL"))) for (g in list(   # 1.4.71: a realistic year, 9 of 12 objectives, some areas still missing
    list("Sleep 7h and eat 5 a day", "rest_nutrition,health"), list("Run a sub-2h half marathon", "physical,character"),
    list("Meditate 10 minutes, 5 days a week", "meditation,selfworth"), list("Read 24 books and finish a data course", "learning,intelligence"),
    list("Family dinner 5 nights a week", "family,love"), list("Lead the AteraHub v2 launch", "influence,professional,focus"),
    list("Save 20% of income", "economic"), list("Two learning trips abroad", "travel,creativity")))
    DPET_ENV$goals_save_annual(fm, 2027, list(goal_type = "official", title = g[[1]], areas = g[[2]]))
  if (nzchar(Sys.getenv("GOALS_SEED_FULL"))) local({   # 1.4.74: January plans, weekly plans and linked activities for the calendars
    E <- DPET_ENV
    m1 <- E$goals_save_monthly(fm, 2027, list(month = "2027-01", title = "Kick off two funding bids", annual_goal_ids = "AG-2027-01"))
    m2 <- E$goals_save_monthly(fm, 2027, list(month = "2027-01", title = "Base training block", annual_goal_ids = "AG-2027-04"))
    m3 <- E$goals_save_monthly(fm, 2027, list(month = "2027-01", title = "Morning meditation habit", annual_goal_ids = "AG-2027-05", status = "In progress"))
    w1 <- E$goals_save_weekly(fm, list(week_start = "2027-01-11", title = "Draft the Smart bid sections", monthly_plan_ids = m1))
    w2 <- E$goals_save_weekly(fm, list(week_start = "2027-01-11", title = "3 runs + 2 gym sessions", monthly_plan_ids = m2))
    w3 <- E$goals_save_weekly(fm, list(week_start = "2027-01-18", title = "Partner calls for the bid", monthly_plan_ids = m1))
    act <- list(list("day_scheduler", "2027-01-11", "Deep work: Smart bid need section", w1), list("exercise_log", "2027-01-12", "Run 8 km easy", w2),
                list("day_scheduler", "2027-01-13", "Deep work: innovation section", w1), list("exercise_log", "2027-01-14", "Gym: strength A", w2),
                list("city_events", "2027-01-15", "Innovate UK briefing webinar", w1), list("exercise_log", "2027-01-16", "Long run 14 km", w2),
                list("monthly_commitments", "2027-01-19", "Call with partner Ana (Acme)", w3), list("plan_items", "2027-01-21", "Train to London: partner meeting", w3),
                list("day_scheduler", "2027-01-20", "Meditation 10 min + journal", NULL, m3))
    for (i in seq_along(act)) { a <- act[[i]]; E$goals_link_save(fm, a[[1]], paste0("k", i), a[[3]], a[[2]], weekly = a[[4]], monthly = if (length(a) > 4) a[[5]] else NULL) }
  })
  options(atera.goals_today = as.Date(Sys.getenv("GOALS_TODAY")))
}
port <- as.integer(commandArgs(TRUE)[1] %||% 8899)
shiny::runApp(shinyApp(ui = create_ui(), server = create_server()), port = port, launch.browser = FALSE)
