# 1.4.86 (owner, 30 Dec 2026): LaTeX formulas reach every visual; a tailored design's formulas follow its shown title;
# the PDF puts the drawing whole on page 1 and the rest right under it (no empty half page), from ONE drawing capture.
library(testthat)
setwd(Sys.getenv("HUB_ROOT", getwd())); Sys.setenv(ATERA_SAVE_ROOT = file.path(tempdir(), "AteraHub")); suppressMessages(source("global.R"))
test_that("formulas only: one quick call, stored with the visual's title, sources kept", {
  unlink(hub_extras_file())
  hub_extras_put("Investor pitch body (S1)", data.frame(id = "S1", author = "A", year = "2024", title = "T", url = "https://x.org/a", quote = "q", supports = "s", ok = TRUE, check = "verified", stringsAsFactors = FALSE),
                 hub_empty_formulas(), opts = list(sources = TRUE))
  hub_extras_tag("Investor pitch body (S1)", "Attracting investors to Atera A.", save = FALSE)
  calls <- 0L
  fake <- function(p) { calls <<- calls + 1L; expect_match(p, "FORMULAS"); "|||FORMULAS|||\nF1 | Expected value | EV = p \\times V - C | p chance, V value, C cost\nF2 | Bad | x = {y | broken" }
  ex <- hub_formulas_run("Return and fit model, Ask discovery questions", "Arouse the Eager Want", "Attracting investors to Atera A.", fake)
  expect_equal(calls, 1L); expect_equal(nrow(ex$formulas), 1L); expect_equal(ex$formulas$latex, "EV = p \\times V - C")
  expect_equal(hub_sources_ok(ex$sources), 1L)
  expect_match(hub_visual_foot("Arouse the Eager Want", "Attracting investors to Atera A.", ex), "hub-formulas")
})
test_that("a tailored reply's extras follow the shown title (social tabs)", {
  unlink(hub_extras_file())
  hub_extras_put("Claude title here body", hub_empty_sources(), data.frame(id = "F1", label = "L", latex = "a=b", meaning = "m", stringsAsFactors = FALSE), opts = list(latex = TRUE))
  expect_null(hub_extras_find("My own title"))
  BNS_ENV$td_extras_retitle("Claude title here body", list(meta = list(title = "My own title")))
  expect_equal(nrow(hub_extras_find("My own title")$formulas), 1L)
  src <- paste(readLines("R/bns/utils_techdesign_social_module.R"), collapse = "\n"); expect_match(src, "td_extras_retitle(resp, dd)", fixed = TRUE)
})
test_that("PDF: drawing whole on page 1 and the rest right under it", {
  pic <- function(w, h) { im <- magick::image_blank(w, h, "white"); im <- magick::image_draw(im); rect(20, 20, w - 20, h - 20, border = "black", lwd = 6)
    for (y in seq(60, h - 60, by = 120)) rect(40, y, w - 40, y + 60, col = "grey80", border = NA); grDevices::dev.off(); magick::image_write(im, format = "png") }
  t <- tempfile(); dir.create(t); o <- file.path(t, "o.pdf")
  n <- std_pdf_drawing_first(list(pdf_split = 0.3, pdf_rest = pic(1600, 6000), bg = "#FFFFFF"), o, t, "A4", "T", list(pages = TRUE), png_raw = pic(4000, 8000))
  expect_equal(n, qpdf::pdf_length(o))
  n2 <- std_pdf_drawing_first(list(pdf_split = 0.3, pdf_rest = pic(1600, 300), bg = "#FFFFFF"), o, t, "A4", "T", list(pages = TRUE), png_raw = pic(4000, 8000))
  expect_equal(n2, 1L)   # a short rest fits under the drawing: one page, no empty half page
})
cat("test_1486: done\n")
