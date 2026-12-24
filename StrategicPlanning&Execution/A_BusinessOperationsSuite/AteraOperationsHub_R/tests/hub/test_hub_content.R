library(testthat)
source(file.path(Sys.getenv("HUB_ROOT", "."), "R/hub_content.R"))
test_that("reply blocks are cut off and parsed", {
  txt <- paste("[Finance]", "[LAT U2]", "body line (S1)", "|||SOURCES|||",
    "S1 | Bank of England | 2024 | Monetary Policy Report | https://www.bankofengland.co.uk/monetary-policy-report/2024/may-2024 | The MPC voted to maintain Bank Rate at 5.25%. | rows 1-3",
    "|||FORMULAS|||", "F1 | Pivot point | P = \\frac{H + L + C}{3} | H high, L low, C close", sep = "\n")
  s <- hub_split_reply(txt)
  expect_equal(s$body, "[Finance]\n[LAT U2]\nbody line (S1)")
  expect_equal(nrow(s$sources), 1); expect_match(s$sources$url, "^https://www.bankofengland")
  expect_equal(s$sources$quote, "The MPC voted to maintain Bank Rate at 5.25%.")
  expect_equal(nrow(s$formulas), 1); expect_equal(s$formulas$latex, "P = \\frac{H + L + C}{3}")
  expect_true(hub_latex_ok(s$formulas$latex)); expect_false(hub_latex_ok("\\frac{a}{b"))
})
test_that("a reply without blocks is unchanged", { expect_equal(hub_split_reply("abc")$body, "abc") })
test_that("verification refuses bad pages and keeps good ones", {
  src <- data.frame(id = c("S1","S2","S3","S4","S5"), author = "", year = "2024", title = "t",
    url = c("https://www.reddit.com/r/x", "https://www.cmegroup.com/education/straddle.html", "https://www.cmegroup.com/",
            "https://www.cboe.com/x", "https://example.org/a"), quote = "a long straddle profits from a large move in either direction",
    supports = "", stringsAsFactors = FALSE)
  fake <- function(u) switch(u,
    "https://www.cmegroup.com/education/straddle.html" = list(status = 200, final_url = u, text = "<p>A long straddle profits from a large move in either direction of the market.</p>"),
    "https://www.cmegroup.com/" = list(status = 200, final_url = u, text = "home"),
    "https://www.cboe.com/x" = list(status = 404, final_url = u, text = ""),
    "https://example.org/a" = list(status = 200, final_url = u, text = "unrelated words only here today"))
  v <- hub_verify_sources(src, fetcher = fake)
  expect_equal(v$ok, c(FALSE, TRUE, FALSE, FALSE, FALSE))
  expect_match(v$check[1], "reputable"); expect_match(v$check[3], "home page"); expect_match(v$check[4], "404"); expect_match(v$check[5], "quoted")
  expect_equal(v$tier[2], "trusted")
})
test_that("Harvard reference", {
  expect_equal(hub_harvard("CME Group", "2023", "Options straddle", "https://www.cmegroup.com/a.html", as.Date("2026-12-20")),
               "CME Group (2023) Options straddle. Available at: https://www.cmegroup.com/a.html (Accessed: 20 December 2026).")
})
test_that("file names: type - title, no stamp, Windows-safe", {
  expect_equal(content_file_name("Rules Table", "Trading Rules: Pivot Points, Straddles and the Holy Grail", "html"),
               "Rules Table - Trading Rules - Pivot Points, Straddles and the Holy Grail.html")
  expect_equal(content_file_name("Knowledge Graph (D3)", "Trading Biases: Theory, Behaviour and Effects", "PDF"),
               "Knowledge Graph (D3) - Trading Biases - Theory, Behaviour and Effects.pdf")
  expect_false(grepl("\\d{8}", content_file_name("Mind Map", "Chart Patterns", "png")))
  long <- content_file_name("Infographic", paste(rep("word", 60), collapse = " "), "pdf"); expect_false(grepl("wor\\.pdf$", long))
})
test_that("folders follow the drop-down choices only (1.4.21)", {
  f <- content_folders("Knowledge & Library", "Knowledge Graphs", c("Finance", "LAT U2", "2.1 Psychological bias"), "Trading Biases: Theory")
  expect_equal(f, c("Knowledge & Library", "Knowledge Graphs", "Finance", "LAT U2", "2.1 Psychological bias"))
  expect_equal(content_folders("Strategy & Analysis", "Strategic Analysis", c("Finance", "", "N/A"), "X"), c("Strategy & Analysis", "Strategic Analysis", "Finance"))
  expect_equal(content_folders("Funding & Projects", "Funding & Projects", c("Grants", "grants", "UKRI")), c("Funding & Projects", "Grants", "UKRI"))
})
test_that("one palette: every hint resolves", {
  expect_equal(hub_hint("accent_blue"), "#2E86C1"); expect_equal(hub_hint("neutral_grey"), HUB_HINT[["neutral_light"]])
  expect_true(all(grepl("^#", vapply(1:20, function(i) hub_hint("", i), ""))))
})
test_that("prompt rules", {
  r <- hub_rules_text(latex = TRUE, sources = TRUE); expect_match(r, "\\|\\|\\|SOURCES\\|\\|\\|"); expect_match(r, "\\|\\|\\|FORMULAS\\|\\|\\|")
  r2 <- hub_rules_text(latex = FALSE, sources = FALSE); expect_match(r2, "do not write any URL"); expect_false(grepl("FORMULAS\\|\\|\\|", r2))
  expect_false(grepl("FORMULAS", hub_rules_text(TRUE, TRUE, kind = "post")))
})
