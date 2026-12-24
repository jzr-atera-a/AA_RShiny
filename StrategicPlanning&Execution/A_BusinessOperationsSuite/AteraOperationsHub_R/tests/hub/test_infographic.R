Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat); e <- BNS_ENV
plan <- '{"title":"Trading biases","subtitle":"s","theme":"sky","sections":[{"type":"steps","heading":"Rules"},{"type":"callout","heading":"Key point"},{"type":"icon_row","heading":"Biases"}]}'
sec <- function(id, type) switch(type, steps = sprintf('{"id":"%s","type":"steps","heading":"Rules","items":[{"label":"Plan","text":"Write the plan"},{"label":"Stop","text":"Lock the stop"},{"label":"Review","text":"Weekly"}]}', id),
  callout = sprintf('{"id":"%s","type":"callout","heading":"Key point","text":"Losses feel twice as painful as gains."}', id),
  icon_row = sprintf('{"id":"%s","type":"icon_row","heading":"Biases","items":[{"label":"Anchoring","text":"Fixing on entry price","icon":"anchor"},{"label":"Herding","text":"Following the crowd","icon":"users"},{"label":"Overconfidence","text":"After wins","icon":"star"}]}', id))
calls <- 0
api <- list(call_claude = function(prompt, ...) { calls <<- calls + 1
  if (calls == 1) return(plan)
  if (calls == 2) return(sprintf('{"sections":[%s,%s]}', sec("s1", "steps"), sec("s2", "callout")))   # s3 left out
  sprintf('{"sections":[%s]}', sec("s3", "icon_row")) })
test_that("a missing section is written again, and nothing is dropped", {
  d <- e$ig_run_pipeline(api, "trading biases", n_sections = 3, research = FALSE, allowed = e$IG_ALL_TYPES)
  expect_equal(length(d$sections), 3); expect_false(isTRUE(d$meta$incomplete)); expect_equal(calls, 3)
})
calls <- 0
api2 <- list(call_claude = function(prompt, ...) { calls <<- calls + 1; if (calls == 1) plan else sprintf('{"sections":[%s]}', sec("s1", "steps")) })
test_that("a section that never arrives marks the infographic incomplete with a clear warning", {
  d <- e$ig_run_pipeline(api2, "trading biases", n_sections = 3, research = FALSE, allowed = e$IG_ALL_TYPES)
  expect_true(isTRUE(d$meta$incomplete)); expect_match(paste(d$warnings, collapse = " "), "Only 1 of the 3 sections"); expect_equal(calls, 4)
})
