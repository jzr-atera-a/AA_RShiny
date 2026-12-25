Sys.setenv(HUB_ROOT = getwd()); library(testthat); library(shiny); source("R/hub_content.R"); source("R/utils_save_formats.R")
test_that("a typed 'Title:' prefix is dropped", {
  expect_equal(hub_clean_title("Title: FTSE 100 Test"), "FTSE 100 Test"); expect_equal(hub_clean_title("diagram title - A"), "A")
  expect_equal(hub_clean_title("Title Insurance Market"), "Title Insurance Market"); expect_equal(hub_clean_title(NULL), "")
  expect_equal(content_file_name("DOE Table", "Title: X", "pdf"), "DOE Table - X.pdf") })
test_that("no source marks on headings, marks kept elsewhere", {
  b <- "[component_type]: title\n[label_text]: T (S1)\n\n[component_type]: table_cell\n[grid_row]: 1\n[label_text]: Win % (illustrative) (S1, S2)\n\n[component_type]: table_cell\n[grid_row]: 2\n[label_text]: Fact (S2)\n\n| A (S1) | B |\n|---|---|\n| x (S1) | y |"
  r <- hub_clean_heading_marks(b)
  expect_match(r, "label_text\\]: T\n"); expect_match(r, "Win % \\(illustrative\\)\n"); expect_match(r, "Fact \\(S2\\)")
  expect_match(r, "\\| A \\| B \\|"); expect_match(r, "x \\(S1\\)") })
test_that("a page is cut in the gap between two boxes, not through one", {
  img <- magick::image_blank(400, 1000, "white")
  d <- magick::image_draw(img); graphics::rect(10, 20, 390, 600, border = "grey60"); graphics::rect(10, 640, 390, 980, border = "grey60")
  for (y in seq(660, 960, 40)) graphics::text(200, y, "formula line"); grDevices::dev.off()
  b <- save_page_bands(d, 800); expect_true(b[[1]][2] > 601 && b[[1]][2] < 640); expect_equal(b[[length(b)]][2], 1000) })
test_that("a saved page with an icon carries the icon font", {
  h <- '<style>@font-face{font-family:"Font Awesome 6 Free";src: url("../webfonts/fa-solid-900.woff2") format("woff2"), url("../webfonts/fa-solid-900.ttf") format("truetype");}</style><i class="fa fa-table"></i>'
  expect_match(hub_inline_fa(h), "data:font/woff2;base64,"); expect_equal(hub_inline_fa("<p>plain</p>"), "<p>plain</p>") })
