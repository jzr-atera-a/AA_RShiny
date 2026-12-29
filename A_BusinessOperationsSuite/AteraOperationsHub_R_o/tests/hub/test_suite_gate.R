Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat)
ent <- function(c, s) sprintf("[chapter]: %s\n[section]: %s\n[main_details]: Details.\n[formula]: N/A\n", c, s)
head <- "[Thinking, Fast and Slow]\n[Daniel Kahneman]\n[Psychology]\n[Biases]\n\n"
two <- paste0(head, ent(1, "A"), "\n", ent(2, "B")); three <- paste0(two, "\n", ent(3, "C"))
test_that("summary needs 3 entries; 1.4.53 - no repair call, the problems are reported", {
  expect_length(hub_suite_check("summary", three), 0); expect_gt(length(hub_suite_check("summary", two)), 0)
  n <- 0; out <- hub_gate(two, "summary", "P", function(p) { n <<- n + 1; three })
  expect_equal(n, 0); expect_equal(out, two)
})
test_that("mind map and technical design references pass", {
  expect_length(hub_suite_check("mindmap", paste(readLines("tests/hub/fixtures/message_hierarchy.txt"), collapse = "\n")), 0)
  expect_length(hub_suite_check("techdesign", paste(readLines("tests/hub/fixtures_td_rag.txt"), collapse = "\n")), 0)
  bad <- sub("from: user\nto: api", "from: user\nto: nowhere", paste(readLines("tests/hub/fixtures_td_rag.txt"), collapse = "\n"))
  expect_gt(length(hub_suite_check("techdesign", bad)), 0)
})
