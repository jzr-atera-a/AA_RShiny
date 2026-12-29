# tests/test_app.R - the whole app server: all modules start, the poller runs a real
# background job through the app's own timer.  Rscript tests/test_app.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")
app <- source("app.R", local = new.env())$value
section("Whole app")
testServer(app, {
  check("server starts with an empty job list", length(st$jobs) == 0)
  id <- job_submit(st, "mock", "app job", list(sleep = 0.5), est = 0.05, provider = "local")
  check("header pill shows the active job", grepl("1 rendering", otext(output$head_status)))
  for (i in 1:20) { session$elapse(1600); Sys.sleep(0.3); if (st$jobs[[id]]$status == "done") break }
  check("the app's poller finished the job", st$jobs[[id]]$status == "done")
  check("spend logged", abs(spent_total(st$ledger) - 0.05) < 1e-9)
  ran <- FALSE
  st$confirm_over <- 0
  request_paid(st, list(usd = 0.3, credits = 3, unit = "seconds", free = FALSE, note = "n"), "Paid thing", function() ran <<- TRUE)
  session$flushReact()
  check("paid request waits", !ran)
  session$setInputs(confirm_ok = 1)
  check("pressing Run it in the dialog runs it", ran)
})
unlink(list.files(OUT_DIR, pattern = "^mock", full.names = TRUE)); unlink(file.path(PROJ_DIR, "autosave.json"))
finish()
