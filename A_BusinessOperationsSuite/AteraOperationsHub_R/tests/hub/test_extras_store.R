# 1.4.21: sources and formulas are kept in BigQuery with each item (hub_content_extras), written after the suite's
# upload and read back by the item's id - so another PC, the phone, a renamed item or a lost local file keep them.
# BigQuery is replaced by an in-memory table here.
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat)
tmp <- tempfile("hubroot"); dir.create(tmp); Sys.setenv(ATERA_SAVE_ROOT = tmp)
store <- new.env(); store$rows <- data.frame()
fake_upload <- function(ref, df, ...) { if (identical(ref$table, "hub_content_extras")) store$rows <- rbind(store$rows, df); invisible(TRUE) }
fake_query <- function(project, q) q
fake_download <- function(q, ...) {
  id <- sub(".*item_id = '([^']*)'.*", "\\1", q); r <- store$rows[store$rows$item_id == id, , drop = FALSE]
  if (nrow(r)) r[nrow(r), c("sources_json", "formulas_json")] else data.frame(sources_json = character(0), formulas_json = character(0))
}
assign("bq_table_upload", fake_upload, envir = BNS_ENV); assign("bq_project_query", fake_query, envir = BNS_ENV); assign("bq_table_download", fake_download, envir = BNS_ENV)
assign("bq_table", function(p, d, t) list(project = p, dataset = d, table = t), envir = BNS_ENV)

api <- BNS_ENV$APIManager$new()
api$bq_authenticated <- TRUE; api$bq_project_id <- "p"; api$bq_dataset_id <- "d"

# the reply of a generating call puts its sources in the local cache, as hub_process_reply() does
src <- data.frame(id = "S1", author = "Financial Conduct Authority", year = "2019", title = "PS19/18",
                  url = "https://www.fca.org.uk/publications/policy-statements/ps19-18", quote = "q", ok = TRUE, tier = "regulator",
                  check = "verified", stringsAsFactors = FALSE)
fm <- data.frame(id = "F1", label = "Weighted score", latex = "\\sum_i w_i s_i", meaning = "total", stringsAsFactors = FALSE)
hub_extras_put("[weighted_decision_matrix]\n[x]\n[Finance]\n[Retail trading]\n[T]\n[Which Platform Suits a Cautious UK Retail Trader?]", src, fm, "generate_diagram", list(sources = TRUE))

test_that("the upload of a diagram also stores its sources and formulas, by diagram id", {
  df <- data.frame(diagram_id = c("D1", "D1"), title = "Which Platform Suits a Cautious UK Retail Trader?", label_text = c("a", "b"), stringsAsFactors = FALSE)
  expect_equal(api$hub_extras_save("diagram", df), 1L)
  expect_equal(nrow(store$rows), 1L); expect_equal(store$rows$item_id, "D1"); expect_match(store$rows$sources_json, "fca.org.uk")
})
test_that("a later session (no cache, no local file) reads them back by id", {
  api2 <- BNS_ENV$APIManager$new(); api2$bq_authenticated <- TRUE; api2$bq_project_id <- "p"; api2$bq_dataset_id <- "d"
  unlink(file.path(tmp, "_hub_data"), recursive = TRUE)
  ex <- api2$hub_extras_load("D1")
  expect_equal(nrow(ex$sources), 1L); expect_equal(ex$sources$author, "Financial Conduct Authority"); expect_equal(ex$formulas$id, "F1")
  expect_null(api2$hub_extras_load("unknown-id"))
})
test_that("a dry run (Parse & Preview) stores nothing", {
  n0 <- nrow(store$rows); op <- options(bos.bq_dry_run = new.env()); on.exit(options(op))
  expect_equal(api$hub_extras_save("diagram", data.frame(diagram_id = "D2", title = "Which Platform Suits a Cautious UK Retail Trader?")), 0L)
  expect_equal(nrow(store$rows), n0)
})
test_that("the item id is found in each kind of meta", {
  expect_equal(BNS_ENV$hub_meta_item_id(data.frame(graph_id = "G7", entity_label = "x")), "G7")
  expect_equal(BNS_ENV$hub_meta_item_id(list(meta = list(design_id = "td-1"))), "td-1")
  expect_equal(BNS_ENV$hub_meta_item_id(NULL), "")
})
