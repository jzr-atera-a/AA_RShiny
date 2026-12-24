library(testthat)
`%||%` <- function(a, b) if (is.null(a)) b else a
source(file.path(Sys.getenv("HUB_ROOT", "."), "R/hub_content.R"))
pk <- paste(c("Step one {{s=2}}", "Step two {{s=9}}", "Step three {{s=5}}"), collapse = "|||DIAGITEM|||")
test_that("sequences keep their order, importance types are ranked", {
  hub_item_log_reset(data.frame(diagram_type = "dmaic_cycle", items_packed = NA, label_text = NA))
  expect_match(hub_strip_marks(hub_items(pk, "\\|\\|\\|DIAGITEM\\|\\|\\|"))[1], "^Step one")
  hub_item_log_reset(data.frame(diagram_type = "swot", items_packed = NA, label_text = NA))
  expect_match(hub_strip_marks(hub_items(pk, "\\|\\|\\|DIAGITEM\\|\\|\\|"))[1], "^Step two")
})
test_that("repairs run without hub options", {
  expect_null(hub_quiet(hub_active_opts(list(input = list()))))
  expect_false(isTRUE(getOption("hub.off")))
})
test_that("link checks stop at the time limit", {
  src <- data.frame(id = paste0("S", 1:5), author = "a", year = "2024", title = "t", url = sprintf("https://www.gov.uk/p%d", 1:5), quote = "", stringsAsFactors = FALSE)
  r <- hub_verify_sources(src, function(u, timeout = 10) list(status = 200L, final_url = u, text = "", pdf = TRUE), max_links = 2)
  expect_equal(sum(grepl("not checked", r$check)), 3)
})
test_that("Technical Designs use the stronger model, other tabs keep theirs", {
  s <- list(input = list(sidebar_menu = "sec_td_studio")); s2 <- list(input = list(sidebar_menu = "sec_bns_sixsigma"))
  expect_equal(hub_model_for(s, "claude-sonnet-5-5"), HUB_STRONG_MODEL)
  expect_equal(hub_model_for(s2, "claude-sonnet-5-5"), "claude-sonnet-5-5")
  op <- options(hub.strong_model = ""); expect_equal(hub_model_for(s, "m"), "m"); options(op)
})
