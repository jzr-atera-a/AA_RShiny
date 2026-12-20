# tests/testthat.R
# Run with (from the app's root directory):  Rscript tests/testthat.R
#
# This app has no package structure (it's a Shiny app, not an R package), so
# testthat::test_dir() alone won't find the functions under test -- they
# have to be sourced first, same as global.R does for the real app. Only
# the plain-R / pure-function files are sourced here; shiny/shinydashboard
# do NOT need to be attached for this, because none of the UI-construction
# calls in modules/scenario_exporter.R execute until their enclosing
# functions are actually called (R parses/defines function bodies lazily).
library(testthat)

source("R/utils_common.R")
source("R/utils_risk_engine.R")
source("R/utils_scenario_store.R")
source("modules/scenario_exporter.R")

results <- test_dir("tests/testthat", reporter = "summary", stop_on_failure = FALSE)

failed <- sum(vapply(results, function(r) sum(r$failed) > 0, logical(1)))
if (failed > 0) {
  quit(status = 1)
}
