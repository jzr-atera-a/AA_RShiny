# tests/hub/run_cp5_app.R (1.4.76) - TEST ONLY: the app with CollaborationPlanning's tables kept as CSV files in a
# temporary folder (that app's own testing mode) instead of BigQuery, and two seeded programmes, so the 30 shared tabs in
# Funding & Projects can be tried in a browser. Run: HUB_ROOT=<app folder> Rscript tests/hub/run_cp5_app.R [port]
setwd(Sys.getenv("HUB_ROOT", ".")); source("global.R")
d <- tempfile("cp5app"); dir.create(d); cfg <- CP_ENV$cfg; cfg$data_dir <- d; assign("cfg", cfg, envir = CP_ENV)
CP_ENV$.store$bq_ok <- FALSE; CP_ENV$.store$sheet_ok <- FALSE; CP_ENV$store_clear_cache()
cp5_ensure <- function() invisible(TRUE)
cp5_owner <- function(api) "joseph.zr@atera-analytics.co.uk"
CP_ENV$store_append("allowed_emails", data.frame(email = "joseph.zr@atera-analytics.co.uk", role = "admin", name = "Joseph", active = "TRUE", stringsAsFactors = FALSE))
CP_ENV$add_programmes(CP_ENV$map_programme_columns(data.frame(programme_name = c("Smart Grants", "Frontier AI Discovery"), funder = c("Innovate UK", "UKRI"),
  amount_of_money = c("GBP 25,000 - 500,000", "GBP 50,000 - 100,000"), deadline = c("2027-03-15", "2027-02-20"), stringsAsFactors = FALSE), source = "Seed"), "joseph.zr@atera-analytics.co.uk")
local({ p <- CP_ENV$store_read("programmes", fresh = TRUE); CP5_ENV$update_opp(p$programme_id[p$programme_name == "Smart Grants"], list(stage = "Plan"), "joseph.zr@atera-analytics.co.uk") })   # past "go"
cat("[cp5 test] tables in", d, "\n")
port <- as.integer(commandArgs(TRUE)[1] %||% 8897)
shiny::runApp(shinyApp(ui = create_ui(), server = create_server()), port = port, launch.browser = FALSE)
