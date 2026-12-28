# tests/hub/test_open_folder.R - "Open the folder" (1.4.40): button only for saved files, right command per system, missing files
library(testthat); library(shiny); source("R/utils_std_save.R")
test_that("open the folder", {
  s <- new.env(); s$userData <- new.env()
  expect_identical(std_open_button(s, character(0)), "")
  b1 <- std_open_button(s, c(a = "/x/a.html")); b2 <- std_open_button(s, "/x/b.pdf")
  expect_match(b1, "id:1,"); expect_match(b2, "id:2,"); expect_false(grepl("/x/", b1)); expect_identical(s$userData$std_saved[[2]], "/x/b.pdf")
  w <- std_open_command("G:/My Drive/AteraHub/Risk & Return, 2025/Año 1.html", "G:/My Drive", "windows", "Windows")
  expect_identical(w$cmd, "explorer"); expect_identical(w$args, "/select,\"G:\\My Drive\\AteraHub\\Risk & Return, 2025\\Año 1.html\"")
  expect_identical(std_open_command(character(0), "C:/a b", "windows", "Windows")$args, "\"C:\\a b\"")
  expect_identical(std_open_command("/a b/c.png", "/a b", "unix", "Darwin")$args, c("-R", "'/a b/c.png'"))
  d <- tempfile("of "); dir.create(d); f <- file.path(d, c("1.html", "1.pdf")); writeLines("x", f[1]); writeLines("x", f[2]); got <- NULL
  utils::capture.output(m <- std_open_saved(f, function(cmd, args) got <<- args)); expect_identical(m, ""); expect_length(got, 1)
  unlink(f[2]); utils::capture.output(m <- std_open_saved(f, function(...) 1)); expect_match(m, "no longer there: 1.pdf")
  expect_match(std_open_saved(f, function(...) stop("nope")), "could not be opened: nope")
  unlink(d, recursive = TRUE); expect_match(std_open_saved(f), "folder is no longer there")
})
