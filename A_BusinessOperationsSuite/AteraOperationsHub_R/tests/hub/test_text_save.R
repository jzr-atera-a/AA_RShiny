Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat); `%|g|%` <- function(a, b) if (is.null(a) || !length(a) || is.na(a[1]) || !nzchar(a[1])) b else a
source("R/utils_std_save.R", local = TRUE)
test_that("strategy replies give folders and title by position", {
  t <- paste(readLines("tests/hub/fixtures/swot.txt"), collapse = "\n")
  expect_equal(save_text_folders(t), c("Finance", "LAT U2", "2.1 Psychological bias", "Retail Trader Psychology: SWOT"))
  sp <- save_text_spec(t, "Strategic analysis (generated)"); expect_equal(sp$title, "Retail Trader Psychology: SWOT"); expect_equal(sp$type, "SWOT Analysis")
  expect_equal(content_file_name(sp$type, sp$title, "txt"), "SWOT Analysis - Retail Trader Psychology - SWOT.txt")
})
test_that("Six Sigma and Sankey orders", {
  t <- paste(readLines("tests/hub/fixtures/current_reality_tree.txt"), collapse = "\n"); expect_equal(save_text_folders(t)[3], "2.1 Psychological bias")
  expect_equal(save_text_bracket_meta("[3]\n[5]\n[Finance]\n[LAT U2]\n[Flows]\n[Money flow]\n\n[x]: y")$title, "Money flow")
})
