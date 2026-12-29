# 1.4.59: renders the new-format fixtures (tests/hub/fixtures_v4) and, for backward compatibility, the old fixtures of
# the same types (tests/hub/fixtures) into tests/hub/gallery_v4 (new_<type>.html / old_<type>.html).
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); e <- BNS_ENV
out <- "tests/hub/gallery_v4"; dir.create(out, showWarnings = FALSE, recursive = TRUE)
css <- paste(readLines("www/bns/bns.css", warn = FALSE), collapse = "\n")
only <- commandArgs(TRUE)
ss <- names(e$SIXSIGMA_TYPE_LABELS)
one <- function(f, tag) {
  id <- sub("\\.txt$", "", basename(f)); if (length(only) && !id %in% only) return(invisible())
  txt <- paste(readLines(f, warn = FALSE), collapse = "\n"); is_ss <- id %in% ss
  r <- tryCatch({
    p <- if (is_ss) e$parse_sixsigma_text(txt, "fx") else e$parse_diagram_text(txt, "fx")
    comps <- if (is.data.frame(p)) p else (p$components %||% p[[2]])
    v <- if (is_ss) e$render_sixsigma(comps, id) else e$render_diagram(comps, id)
    used <- if (id %in% e$RV4_TYPES && !is.null(tryCatch(e$rv4_render(e$hub_clean_stored(comps), id), error = function(x) NULL))) "v4" else "old"
    cat(sprintf("%-32s %-4s drawn by %s\n", id, tag, used)); v
  }, error = function(x) { cat(sprintf("%-32s %-4s ERROR %s\n", id, tag, conditionMessage(x))); shiny::tags$pre(conditionMessage(x)) })
  writeLines(c("<html><head><meta charset='utf-8'><style>", css, "</style></head><body style='width:1240px;margin:16px;font-family:Segoe UI,Arial'><div class='bns-scope'>", as.character(r), "</div></body></html>"),
             file.path(out, paste0(tag, "_", id, ".html")))
}
for (f in list.files("tests/hub/fixtures_v4", "\\.txt$", full.names = TRUE)) one(f, "new")
for (t in e$RV4_TYPES) { f <- file.path("tests/hub/fixtures", paste0(t, ".txt")); if (file.exists(f)) one(f, "old") }
