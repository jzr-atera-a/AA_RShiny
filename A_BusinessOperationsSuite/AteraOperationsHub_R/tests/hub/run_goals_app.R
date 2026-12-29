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
  options(atera.goals_today = as.Date(Sys.getenv("GOALS_TODAY")))
}
port <- as.integer(commandArgs(TRUE)[1] %||% 8899)
shiny::runApp(shinyApp(ui = create_ui(), server = create_server()), port = port, launch.browser = FALSE)
