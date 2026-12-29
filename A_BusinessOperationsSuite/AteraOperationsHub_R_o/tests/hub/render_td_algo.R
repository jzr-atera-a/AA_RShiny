# 1.4.59: algorithm designs with a worked example (tests/hub/fixtures_td) - parse, save-row round trip, render
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); e <- BNS_ENV
css <- paste(readLines("www/bns/bns.css", warn = FALSE), collapse = "\n"); out <- "tests/hub/gallery_v4"
for (f in list.files("tests/hub/fixtures_td", "\\.txt$", full.names = TRUE)) { id <- sub("\\.txt$", "", basename(f))
  d <- e$parse_techdesign_text(paste(readLines(f), collapse = "\n"))
  row <- e$techdesign_to_row(d, "x1", "n"); d2 <- e$techdesign_from_row(row)
  ok <- identical(d2$meta$example_kind, d$meta$example_kind) && nrow(d2$traces) == nrow(d$traces) && grepl("@trace", e$techdesign_to_text(d))
  r <- e$render_techdesign(d2)
  writeLines(c("<html><head><meta charset='utf-8'><style>", css, "</style></head><body style='width:1240px;margin:16px'><div class='bns-scope'>", as.character(r), "</div></body></html>"), file.path(out, paste0("algo_", id, ".html")))
  cat(sprintf("%-26s traces %d  round-trip %s  example drawn %s\n", id, nrow(d$traces), ok, grepl("Worked example", as.character(r)))) }
