dir.create("tests/hub/gallery", recursive = TRUE, showWarnings = FALSE)   # 1.4.21: the folder is not in the zip
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); e <- BNS_ENV
css <- paste(readLines("www/bns/bns.css"), collapse = "\n")
page <- function(v, f) writeLines(c("<html><head><meta charset='utf-8'><style>", css, "</style></head><body style='width:1180px;margin:16px;font-family:Segoe UI,Arial'><div class='bns-scope'>", as.character(v), "</div></body></html>"), f)
seeds <- names(e$td_seed_texts()); cat("seeds:", seeds, "\n")
pick <- intersect(c("strategy_pattern", "observer_pattern"), seeds)[1]
if (!is.na(pick)) { d <- e$td_seed_parsed(pick); cat("class kind:", d$meta$diagram_kind, nrow(d$components), "components\n"); page(e$render_techdesign(d), "tests/hub/gallery/td_class.html") }
sp <- e$SOC_SPECS[[1]]; d2 <- e$parse_techdesign_text(e$social_build_text(sp, "I")); cat("social:", sp$label, nrow(d2$components), "components", nrow(d2$steps), "steps\n")
page(e$render_techdesign(d2), "tests/hub/gallery/td_social.html")
