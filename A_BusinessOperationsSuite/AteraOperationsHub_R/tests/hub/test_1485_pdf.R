# 1.4.85 (owner, 30 Dec 2026): a PDF never cuts a drawing in half or into side-by-side parts. Page 1: the drawing whole;
# the rest after it at a readable width. LaTeX ticked: a visual without formulas gets them before it is saved.
suppressMessages(library(magick))
`%||%` <- function(a, b) if (is.null(a)) b else a; `%|s|%` <- function(a, b) if (is.null(a) || !nzchar(a)) b else a
`%|g|%` <- function(a, b) if (is.null(a) || !length(a) || !nzchar(a[1])) b else a
eval(parse(text = readLines("R/utils_save_formats.R")))
src <- readLines("R/utils_std_save.R"); i <- grep("^std_prep_png <- function", src); j <- grep("^\\.std_build_files_once <- function", src) - 1
eval(parse(text = src[i:j]))
pic <- function(w, h, f) { im <- image_blank(w, h, "white"); im <- image_draw(im); rect(20, 20, w - 20, h - 20, border = "black", lwd = 6)
  for (y in seq(60, h - 60, by = 120)) rect(40, y, w - 40, y + 60, col = "grey80", border = NA); dev.off(); image_write(im, f, format = "png"); readBin(f, "raw", file.size(f)) }
t <- tempfile(); dir.create(t)
spec <- list(pdf_top = pic(4000, 2600, file.path(t, "a.png")), pdf_rest = pic(1700, 9000, file.path(t, "b.png")), bg = "#FFFFFF")
o <- file.path(t, "o.pdf"); n <- std_pdf_drawing_first(spec, o, t, "A4", "Test", list(pages = TRUE))
stopifnot(n == qpdf::pdf_length(o), n >= 3)
spec$pdf_rest <- NULL; n1 <- std_pdf_drawing_first(spec, o, t, "A4", "Test", list(pages = TRUE)); stopifnot(n1 == 1L, qpdf::pdf_length(o) == 1L)
js <- paste(readLines("www/js/bos_save.js", warn = FALSE), collapse = "\n"); hv <- paste(readLines("www/js/hub_visual.js", warn = FALSE), collapse = "\n")
us <- paste(src, collapse = "\n")
stopifnot(grepl("function keepPart", js), grepl('pdf_split: pdfSplit', js, fixed = TRUE), grepl("pdf_top: pdfTop", js, fixed = TRUE), grepl("hubEnrichWait", js),
          grepl("window.hubEnrichWait", hv), grepl("hubopt_latex__", hv), !grepl("cols = save_pdf_cols", us, fixed = TRUE))
cat("test_1485_pdf: passed (drawing whole on page 1:", n, "pages; drawing only: 1 page)\n")
