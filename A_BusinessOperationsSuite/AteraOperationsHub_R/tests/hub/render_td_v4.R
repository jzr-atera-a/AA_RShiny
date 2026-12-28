# 1.4.59: renders every built-in tech-design seed (ML, data, software patterns) into tests/hub/gallery_v4/td_<seed>.html
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); e <- BNS_ENV
css <- paste(readLines("www/bns/bns.css", warn = FALSE), collapse = "\n"); out <- "tests/hub/gallery_v4"; dir.create(out, showWarnings = FALSE)
for (s in names(e$td_seed_texts())) { r <- tryCatch(e$render_techdesign(e$td_seed_parsed(s)), error = function(x) shiny::tags$pre(conditionMessage(x)))
  writeLines(c("<html><head><meta charset='utf-8'><style>", css, "</style></head><body style='width:1240px;margin:16px;font-family:Segoe UI,Arial'><div class='bns-scope'>", as.character(r), "</div></body></html>"), file.path(out, paste0("td_", s, ".html")))
  cat(s, if (grepl("<pre>", as.character(r))) "ERROR" else "ok", "\n") }
