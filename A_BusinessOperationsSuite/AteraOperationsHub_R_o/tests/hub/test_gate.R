Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat)
pf <- function(t) BNS_ENV$parse_diagram_text(t, "x")
good <- paste(readLines("tests/hub/fixtures/swot.txt"), collapse = "\n")
test_that("clean fixtures pass", for (id in c("swot", "pestel", "bcg_matrix", "five_forces")) expect_length(hub_validate_components(pf(paste(readLines(sprintf("tests/hub/fixtures/%s.txt", id)), collapse = "\n")), id), 0))
bad <- gsub("\\{\\{s=[0-9]+\\}\\}", "", good)
test_that("unscored items are caught and one repair call fixes them", {
  expect_true(any(grepl("score", hub_validate_components(pf(bad), "swot"))))
  calls <- 0; r <- hub_validate_repair(bad, "swot", "PROMPT", pf, function(p) { calls <<- calls + 1; expect_match(p, "PREVIOUS REPLY HAD THESE PROBLEMS"); good })
  expect_equal(calls, 1); expect_length(attr(r, "hub_problems"), 0); expect_true(attr(r, "hub_repaired"))
})
test_that("a failed repair keeps the problems visible", {
  r <- hub_validate_repair(bad, "swot", "P", pf, function(p) bad); expect_gt(length(attr(r, "hub_problems")), 0)
})
test_that("CRT checks parent references", {
  crt <- paste(readLines("tests/hub/fixtures/current_reality_tree.txt"), collapse = "\n")
  expect_length(hub_validate_components(BNS_ENV$parse_sixsigma_text(crt, "x"), "current_reality_tree"), 0)
  expect_match(hub_validate_components(BNS_ENV$parse_sixsigma_text(sub("UDE1,UDE2", "UDE9", crt), "x"), "current_reality_tree"), "unknown node", all = FALSE)
})
