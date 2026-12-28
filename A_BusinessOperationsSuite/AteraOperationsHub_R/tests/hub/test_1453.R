# tests/hub/test_1453.R - 1.4.53: ONE API call per diagram; sources 1-8 for the whole diagram, default 1
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat); library(shiny); e <- BNS_ENV

test_that("Market Matrix: one call, at most n_src sources for the whole matrix, unsupported cells are judgment", {
  rows <- '[{"id":"a","label":"Overconfidence","class":"Self"},{"id":"b","label":"Herding","class":"Social"},{"id":"c","label":"Anchoring","class":"Memory"}]'
  cols <- '[{"id":"x","label":"Bull market","category":"Regime"},{"id":"y","label":"Bear market","category":"Regime"},{"id":"z","label":"News","category":"Events"}]'
  cell <- function(r, c, s, src) sprintf('{"row":"%s","col":"%s","score":%d,"confidence":"%s","quote":"%s","source_ids":[%s],"rationale":"r"}',
                                          r, c, s, if (nzchar(src)) "sourced" else "judgment", if (nzchar(src)) "investors trade too much when confident" else "", if (nzchar(src)) sprintf('"%s"', src) else "")
  cells <- c(cell("a","x",90,"s1"), cell("a","y",35,"s2"), cell("a","z",45,"s3"), cell("b","x",80,""), cell("b","y",90,"s2"), cell("b","z",35,""),
             cell("c","x",35,""), cell("c","y",15,""), cell("c","z",80,"s1"))
  reply <- sprintf('{"title":"Biases vs Markets","subtitle":"s","row_axis":"Biases","col_axis":"Conditions","score_definition":"0 none, 100 severe","rows":%s,"cols":%s,"cells":[%s],"sources":[%s]}',
                   rows, cols, paste(cells, collapse = ","),
                   paste(sprintf('{"id":"s%d","title":"Paper %d","publisher":"P","url":"https://example.org/p%d"}', 1:3, 1:3, 1:3), collapse = ","))
  n <- 0; prompts <- character(0)
  api <- list(call_claude = function(prompt, ...) { n <<- n + 1; prompts <<- c(prompts, prompt); structure(reply, claude_stop_reason = "end_turn") })
  d <- e$tdm_run_pipeline(api, "biases", n_rows = 3, n_cols = 3, research = TRUE, verify = FALSE, n_src = 1L)
  expect_equal(n, 1)
  expect_match(prompts[1], "at most 1 source for the WHOLE matrix")
  expect_equal(nrow(d$sources), 1)
  expect_equal(sum(d$cells$confidence != "judgment"), 2)   # only the two cells citing s1 keep a source
  expect_equal(nrow(d$cells), 9)
})

test_that("Number of URLs: 1 to 8, default 1; the prompt asks for that number", {
  expect_equal(hub_nsrc_value(NULL), 1L); expect_equal(hub_nsrc_value(0), 1L); expect_equal(hub_nsrc_value(12), 8L)
  expect_match(hub_rules_text(FALSE, TRUE, "diagram", TRUE), "EXACTLY 1 source:")
})

test_that("hub_process_reply checks only the chosen number of sources and never calls again", {
  blk <- paste0("|||SOURCES|||\n", paste(sprintf("S%d | Author %d | Title %d | Site | https://example.org/%d", 1:4, 1:4, 1:4, 1:4), collapse = "\n"))
  asked <- 0; fetched <- 0
  pr <- hub_process_reply(paste("Body text (S1)", blk, sep = "\n"), list(latex = FALSE, sources = TRUE, explain = FALSE, n_src = 2L, kind = "diagram", tab = "t"),
                          fetcher = function(u) { fetched <<- fetched + 1; list(ok = TRUE, status = 200, text = "Title 1 Title 2 Author") },
                          more = function(p, s) { asked <<- asked + 1; "" })
  expect_equal(asked, 0); expect_lte(nrow(pr$sources), 2)
})

test_that("word / length checks report and never call", {
  n <- 0; ask <- function(p) { n <<- n + 1; "" }
  x <- hub_fit_words(structure("[content]: one two three four five", claude_stop_reason = "end_turn"), c("[content]" = 2), ask)
  expect_equal(n, 0); expect_length(attr(x, "over"), 1); expect_identical(attr(x, "claude_stop_reason"), "end_turn")
  expect_match(paste(readLines("R/utils_upload_gate.R"), collapse = "\n"), "CLAUDE_AUTO_CONTINUE <- 0L")
})

test_that("the guard refuses a second API call in the same action of a visual tab, allows a new action", {
  if (!exists("hub_call_guard")) source("R/hub_progress.R")
  res <- new.env()
  srv <- function(input, output, session) {
    observeEvent(input$go, {
      res$first <- tryCatch({ hub_call_guard(); "ok" }, error = function(e) conditionMessage(e))
      res$second <- tryCatch({ hub_call_guard(); "ok" }, error = function(e) conditionMessage(e))
    })
  }
  testServer(function(id) moduleServer(id, srv), args = list(id = "generate_mindmap"), {
    session$setInputs(go = 1)
    expect_identical(res$first, "ok"); expect_match(res$second, "Only one API call per diagram")
    session$setInputs(go = 2)
    expect_identical(res$first, "ok")
  })
})
