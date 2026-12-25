Sys.setenv(HUB_ROOT = getwd()); library(testthat); library(shiny); source("R/hub_content.R")
ok_fetch <- function(url, ...) list(status = 200L, final_url = url, text = "<p>Firms must have effective systems and controls for algorithmic trading activities at all times.</p>")
src_block <- function(ids) paste0("|||SOURCES|||\n", paste(sprintf("%s | FCA | 2024 | Page %s | https://www.fca.org.uk/p%s | Firms must have effective systems and controls for algorithmic trading activities at all times. | all", ids, ids, ids), collapse = "\n"))
exp_block <- "|||EXPLANATION|||\nWHAT | w\nHOW | h\nKEY | a\nKEY | b\nKEY | c\nACTION | d\nLIMIT | e"
tmp <- tempfile(); dir.create(tmp); options(hub.extras_dir = tmp)

test_that("LaTeX ticked: the rules require formulas and never allow NONE", {
  r <- hub_rules_text(TRUE, FALSE, "diagram", TRUE)
  expect_match(r, "FORMULAS \\(REQUIRED"); expect_false(grepl("write the single line NONE", r)); expect_match(r, "\\|\\|\\|FORMULAS\\|\\|\\|") })

test_that("LaTeX ticked and no formula in the reply: Claude is asked again and the formula is kept", {
  asked <- character(0)
  more <- function(p, search) { asked <<- c(asked, p); "|||FORMULAS|||\nF1 | Risk priority | RPN = S \\times O \\times D | S severity" }
  pr <- hub_process_reply(paste("Body text (S1)", src_block(c("S1", "S2")), exp_block, sep = "\n"),
                          list(latex = TRUE, sources = TRUE, explain = TRUE, n_src = 2L, kind = "diagram", tab = "t"), fetcher = ok_fetch, more = more)
  expect_equal(length(asked), 1L); expect_match(asked[1], "FORMULAS \\(REQUIRED"); expect_false(grepl("\\|\\|\\|SOURCES\\|\\|\\|", asked[1]))
  expect_equal(nrow(pr$formulas), 1L); expect_match(pr$formulas$latex[1], "RPN") })

test_that("Number of URLs: the prompt asks for that many, and a shortfall is asked for again", {
  expect_match(hub_rules_text(FALSE, TRUE, "diagram", TRUE, 5), "EXACTLY 5 sources"); expect_match(hub_rules_text(FALSE, TRUE, "diagram", TRUE, 1), "EXACTLY 1 source:")
  expect_equal(hub_nsrc_value(NULL), 2L); expect_equal(hub_nsrc_value(40), 10L)
  asked <- character(0)
  more <- function(p, search) { asked <<- c(asked, p); src_block(c("S3", "S4")) }
  pr <- hub_process_reply(paste("Body (S1)", src_block(c("S1", "S2")), exp_block, sep = "\n"),
                          list(latex = FALSE, sources = TRUE, explain = TRUE, n_src = 4L, kind = "diagram", tab = "t"), fetcher = ok_fetch, more = more)
  expect_equal(length(asked), 1L); expect_match(asked[1], "EXACTLY 2 sources"); expect_equal(hub_sources_ok(pr$sources), 4L) })

test_that("an old stored diagram is drawn without 'Title:' and without marks on headings", {
  e <- new.env(); assign("hub_clean_title", hub_clean_title, e)
  src <- readLines("R/bns/utils_common.R", warn = FALSE); a <- grep("^hub_clean_stored <- function", src); b <- grep("^render_diagram <- function", src)
  eval(parse(text = src[a:(b - 1)]), envir = e)
  df <- data.frame(component_type = c("title", "table_cell", "table_cell"), label_text = c("Title: FTSE 100 Test (S1)", "Win % (S1, S2)", "48 (S2)"),
                   grid_row = c(NA, 1, 2), diagram_name = "Title: FTSE 100 Test", stringsAsFactors = FALSE)
  r <- e$hub_clean_stored(df)
  expect_equal(r$label_text, c("FTSE 100 Test", "Win %", "48 (S2)")); expect_equal(r$diagram_name[1], "FTSE 100 Test") })
