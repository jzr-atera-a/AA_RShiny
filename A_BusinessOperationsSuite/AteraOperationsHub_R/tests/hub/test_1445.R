Sys.setenv(HUB_ROOT = getwd()); library(testthat); suppressMessages(library(shiny))
`%|g|%` <- function(a, b) if (is.null(a) || !length(a) || (length(a) == 1 && is.na(a))) b else a
source("tests/hub/load_bns.R"); e <- BNS_ENV
for (f in c("R/utils_save_formats.R")) sys.source(f, envir = globalenv())
src <- readLines("R/utils_std_save.R")
grab <- function(name) { a <- grep(paste0("^", name, " <- function"), src); b <- a + grep("^}", src[a:length(src)])[1] - 1; eval(parse(text = src[a:b]), envir = globalenv()) }
grab("std_video_file"); grab("std_open_drive_button")

test_that("Technical Designs: one set of controls, nothing interactive in the saved files", {
  sp <- e$SOC_SPECS[[1]]; d <- e$parse_techdesign_text(e$social_build_text(sp, "I")); h0 <- as.character(e$render_techdesign(d)); h <- gsub("(?s)<script[^>]*>.*?</script>", "", h0, perl = TRUE)
  expect_false(grepl("td-play|td-reset|td-speed|click a step, or press Play", h))
  expect_equal(lengths(regmatches(h, gregexpr('class="btn btn-sm btn-primary tds-play"', h))), 1L)
  expect_false(grepl("tds-restart|Story mode", h))
  expect_match(h, 'class="td-section tds" data-story="1" data-html2canvas-ignore="true" data-bos-skip="1"', fixed = TRUE)
  expect_match(h, 'class="td-detail" data-html2canvas-ignore="true"', fixed = TRUE)
  expect_match(h, 'type="checkbox" class="tds-rec"', fixed = TRUE)
  expect_false(grepl('data-bos-keep', h0)) })

test_that("a recorded MP4 is kept as it is; Drive saves get an Open the folder button", {
  m <- as.raw(1:200); r <- std_video_file(paste0("data:video/mp4;base64,", openssl::base64_encode(m)), "mp4")
  expect_equal(r$files[[1]]$ext, "mp4"); expect_identical(r$files[[1]]$bytes, m)
  b <- std_open_drive_button("abc123"); expect_match(b, "https://drive.google.com/drive/folders/abc123", fixed = TRUE); expect_match(b, "Open the folder")
  expect_equal(std_open_drive_button(NULL), "") })

test_that("PowerPoint: a one-slide picture starts at the top of the slide", {
  f <- tempfile(fileext = ".png"); png::writePNG(array(1, c(300, 900, 3)), f); o <- tempfile(fileext = ".pptx")
  save_paged_pptx(f, o, "t"); d <- tempfile(); utils::unzip(o, exdir = d)
  x <- paste(readLines(file.path(d, "ppt/slides/slide1.xml"), warn = FALSE), collapse = "")
  m <- regmatches(x, regexpr('<a:off x="[0-9]+" y="[0-9]+"', x)); y <- as.numeric(sub('.*y="([0-9]+)"', "\\1", m))
  expect_true(length(y) == 1 && y < 400000) })   # the top margin, not the middle of a 6858000-EMU slide
