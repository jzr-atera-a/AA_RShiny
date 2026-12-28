dir.create("tests/hub/gallery", recursive = TRUE, showWarnings = FALSE)   # 1.4.21: the folder is not in the zip
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); library(testthat); e <- BNS_ENV
rows <- list(list(id="ig", label="IG", class="Broker"), list(id="cmc", label="CMC Markets", class="Broker"), list(id="plus", label="Plus500", class="Broker"), list(id="ibkr", label="Interactive Brokers", class="Broker"))
cols <- list(list(id="spread", label="FTSE spread", category="Cost"), list(id="tools", label="Risk tools", category="Safety"), list(id="edu", label="Education", category="Learning"), list(id="app", label="App quality", category="Learning"))
sc <- matrix(c(70,80,60,90, 85,75,55,70, 80,85,50,60, 75,80,70,65), 4, byrow=TRUE)
cells <- list(); for (i in 1:4) for (j in 1:4) cells[[length(cells)+1]] <- list(row=rows[[i]]$id, col=cols[[j]]$id, score=sc[i,j], confidence="judgment", note="illustrative", source_ids=list())
txt <- jsonlite::toJSON(list(meta=list(title="UK CFD Brokers for Retail Traders", row_axis="Broker", col_axis="Criterion", tree_mode="computed", category="Finance", domain="LAT U2", tax_topic="2.4 Trading strategies"), rows=rows, cols=cols, cells=cells, sources=list()), auto_unbox=TRUE)
test_that("matrix round trip used by save works and renders", {
  d <- e$parse_matrix_text(txt); expect_equal(nrow(d$rows), 4)
  d2 <- e$parse_matrix_text(e$matrix_to_text(d)); expect_equal(nrow(d2$cells), 16)
  row <- e$tdm_to_row(d2, "dm-test"); expect_true(is.list(row) || is.data.frame(row))
  v <- e$render_matrix(d2); h <- as.character(v); expect_true(nchar(h) > 2000)
  css <- paste(readLines("www/bns/bns.css"), collapse = "\n")
  writeLines(c("<html><head><style>", css, "</style></head><body style='width:1180px;margin:16px;font-family:Segoe UI,Arial'><div class='bns-scope'>", h, "</div></body></html>"), "tests/hub/gallery/market_matrix.html")
})
