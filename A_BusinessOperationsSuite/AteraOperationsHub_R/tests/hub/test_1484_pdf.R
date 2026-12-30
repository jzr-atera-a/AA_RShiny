# 1.4.84: saved PDFs of pages with formulas were laid out ~2,200 px wide and printed at ~4 pt (MathJax formulas counted as
# wide drawings; the caption's measure replaced the page's). Checked in Chromium with the SIPOC page (see the 1.4.84 notes):
# before 2,200 px / 1 column at 3 pt, after 774 px / 1 column at 8 pt on 3 A4 pages.
js <- paste(readLines("www/js/bos_save.js", warn = FALSE), collapse = "\n")
stopifnot(grepl("function bigDrawings", js), grepl("MathJax_SVG", js), grepl("smallTextPx(host) * PDF_PAGE_PT / PDF_MIN_PT", js, fixed = TRUE),
          grepl("measure: mainMeasure", js, fixed = TRUE), !grepl('host.querySelectorAll("svg[viewBox]")', js, fixed = TRUE))
`%||%` <- function(a, b) if (is.null(a)) b else a
eval(parse(text = readLines("R/utils_save_formats.R")))
stopifnot(save_pdf_cols(list(css_w = 774, font_px = 11.5)) == 1L, save_pdf_cols(list(css_w = 2200, font_px = 11.5)) == 3L)
cat("test_1484_pdf: passed\n")
