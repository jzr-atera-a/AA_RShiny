Sys.setenv(ATERA_SAVE_ROOT = tempfile()); suppressPackageStartupMessages({ library(testthat); library(shiny) }); `%||%` <- function(a, b) if (is.null(a) || !length(a)) b else a
source("R/hub_content.R"); source("R/hub_comms.R"); source("R/hub_funding.R")
test_that("fences stripped, title and notes read", {
  r <- hub_fund_clean("TITLE: Work Plan for the AV Pilot\n```mermaid\nflowchart TD\nA-->B\n```\nNOTES: Shows the 3 work packages.", "mermaid")
  expect_equal(r$title, "Work Plan for the AV Pilot"); expect_equal(r$code, "flowchart TD\nA-->B"); expect_match(r$notes, "3 work packages"); expect_length(hub_fund_check(r$code, "mermaid"), 0)
  expect_match(hub_fund_theme(r$code, "mermaid"), "^%%\\{init")
})
test_that("broken SVG and fenced-less mermaid are caught", {
  expect_gt(length(hub_fund_check("<svg><g></svg>", "svg")), 0)
  expect_length(hub_fund_check(hub_fund_clean("```svg\n<svg xmlns='http://www.w3.org/2000/svg'><rect/></svg>\n```", "svg")$code, "svg"), 0)
  expect_gt(length(hub_fund_check("A-->B", "mermaid")), 0)
})
test_that("context comes from the application fields", {
  inp <- list(`project_details-project_summary` = "An autonomous shuttle pilot in Bristol", `business_case-feasibility` = "TRL 6")
  ctx <- hub_fund_context(inp); expect_equal(nrow(ctx), 2); expect_match(hub_fund_prompt("flowchart", "mermaid", "work plan", ctx), "autonomous shuttle")
})
