# tests/testthat.R
# Run from the app's root folder:  Rscript tests/testthat.R
# Core tests need only base packages plus jsonlite, yaml, R6, digest and
# testthat. UI and module tests also need shiny, shinydashboard, DT, plotly
# and leaflet; they are skipped when any is missing.
library(testthat)
results <- test_dir("tests/testthat", reporter = "summary", stop_on_failure = FALSE)
failed <- sum(vapply(results, function(r) sum(r$failed) > 0 || isTRUE(r$error), logical(1)))
if (failed > 0) quit(status = 1)
