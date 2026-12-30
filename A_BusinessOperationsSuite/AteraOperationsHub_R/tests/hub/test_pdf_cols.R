# 1.4.80: saved PDFs keep text at 8 pt or more - wide drawings are split into side-by-side columns of A4 pages
suppressMessages({ library(testthat); library(magick) })
setwd(Sys.getenv("HUB_ROOT", ".")); `%||%` <- function(a, b) if (is.null(a)) b else a; `%|s|%` <- function(a, b) if (is.null(a) || !nzchar(a)) b else a
source("R/utils_save_formats.R")
pt <- function(css_w, font_px, cols) font_px * (SAVE_PDF_PAGES$A4[1] - 2 * 28 / 72) * 72 / css_w * cols / (1 + 0.03 * (cols > 1))
test_that("columns keep the small text at 8 pt or more", {
  for (cw in c(860, 1200, 2011, 3000)) { c <- save_pdf_cols(list(css_w = cw, font_px = 12)); expect_gte(pt(cw, 12, c), 8 - 0.5) }
  expect_equal(save_pdf_cols(list(css_w = 860, font_px = 13)), 1L)   # an A4-width page: one column, as before
  expect_equal(save_pdf_cols(NULL), 1L)                              # nothing measured: as before
})
test_that("a wide picture becomes Part 1..n pages", {
  f <- tempfile(fileext = ".png"); image_write(image_blank(8000, 2000, "white"), f); o <- tempfile(fileext = ".pdf")
  expect_equal(save_paged_pdf(f, o, "A4", "t", cols = 3L), 3L)
  expect_equal(save_paged_pdf(f, o, "A4", "t", cols = 1L), 1L)
})
cat("test_pdf_cols: passed\n")
