dir.create("tests/hub/gallery", recursive = TRUE, showWarnings = FALSE)   # 1.4.21: the folder is not in the zip
# Renders every fixture through the app's own parser and renderer, inside the export wrapper (caption included),
# and writes one HTML page per type to tests/hub/gallery/ for screenshots.
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); options(hub.latex = TRUE)
out <- "tests/hub/gallery"; dir.create(out, showWarnings = FALSE, recursive = TRUE)
fx <- list.files("tests/hub/fixtures", pattern = "\\.txt$", full.names = TRUE)
only <- commandArgs(TRUE); if (length(only)) fx <- fx[sub("\\.txt$", "", basename(fx)) %in% only]
fx <- fx[sub("\\.txt$", "", basename(fx)) %in% c(names(BNS_ENV$DIAGRAM_TYPE_LABELS), names(BNS_ENV$SIXSIGMA_TYPE_LABELS))]
ss_types <- names(BNS_ENV$SIXSIGMA_TYPE_LABELS)
css <- paste(readLines("www/bns/bns.css", warn = FALSE), collapse = "\n")
status <- list()
for (f in fx) {
  id <- sub("\\.txt$", "", basename(f)); txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
  is_ss <- id %in% ss_types && !(id %in% names(BNS_ENV$DIAGRAM_TYPE_LABELS))
  res <- tryCatch({
    p <- if (is_ss) BNS_ENV$parse_sixsigma_text(txt, "fx") else BNS_ENV$parse_diagram_text(txt, "fx")
    comps <- if (is.data.frame(p)) p else (p$components %||% p[[2]])
    vis <- if (is_ss) BNS_ENV$render_sixsigma(comps, id) else BNS_ENV$render_diagram(comps, id)
    meta <- list(category = comps$category[1], domain = comps$domain[1], topic = comps$topic[1], title = comps$title[1])
    ttl <- comps$title[1] %||% id
    BNS_ENV$export_capture_wrapper(shiny::NS("g"), vis, ttl, meta, type = if (is_ss) BNS_ENV$SIXSIGMA_TYPE_LABELS[[id]] else BNS_ENV$DIAGRAM_TYPE_LABELS[[id]])
  }, error = function(e) shiny::tags$pre(class = "status-error", paste("ERROR:", conditionMessage(e))))
  page <- htmltools::tags$html(htmltools::tags$head(htmltools::tags$meta(charset = "utf-8"), htmltools::tags$style(htmltools::HTML(css)),
            htmltools::tags$style("body{font-family:'Segoe UI',Arial,sans-serif;background:#fff;margin:16px;width:1180px}")),
            htmltools::tags$body(htmltools::div(class = "bns-scope", res)))
  htmltools::save_html(page, file.path(out, paste0(id, ".html")), libdir = "lib")
  status[[id]] <- if (inherits(res, "shiny.tag") && identical(res$name, "pre")) "ERROR" else "ok"
}
print(table(unlist(status))); bad <- names(status)[unlist(status) != "ok"]; if (length(bad)) cat("Errors:", bad, "\n")
