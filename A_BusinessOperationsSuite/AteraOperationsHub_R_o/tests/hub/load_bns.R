if (!grepl("UTF-8", Sys.getlocale("LC_CTYPE"), ignore.case = TRUE)) invisible(suppressWarnings(Sys.setlocale("LC_CTYPE", "C.UTF-8")))   # 1.4.59: tests render non-ASCII like the PC (UTF-8)
# Test harness: loads the Knowledge Suite shared files (R/bns) the way R/suite_bns.R does, without the rest of the app.
suppressPackageStartupMessages({ library(shiny); library(htmltools); library(jsonlite); library(httr); library(plotly); library(dplyr) })
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a
HUB_ROOT <- normalizePath(Sys.getenv("HUB_ROOT", "."))
if (file.exists(file.path(HUB_ROOT, "R/hub_content.R"))) { source(file.path(HUB_ROOT, "R/hub_content.R")); if (file.exists(file.path(HUB_ROOT, "R/hub_layout.R"))) source(file.path(HUB_ROOT, "R/hub_layout.R")); if (file.exists(file.path(HUB_ROOT, "R/hub_progress.R"))) source(file.path(HUB_ROOT, "R/hub_progress.R")); if (file.exists(file.path(HUB_ROOT, "R/hub_quality.R"))) source(file.path(HUB_ROOT, "R/hub_quality.R")); source(file.path(HUB_ROOT, "R/hub_charts.R")) }
BNS_ENV <- new.env(parent = globalenv())
local({ pins <- list(validate = shiny::validate, need = shiny::need, req = shiny::req, layout = plotly::layout,
          config = plotly::config, filter = dplyr::filter, select = dplyr::select, lag = dplyr::lag)
        for (n in names(pins)) assign(n, pins[[n]], envir = BNS_ENV) })
src <- readLines(file.path(HUB_ROOT, "R/suite_bns.R"))
i0 <- grep("^BNS_FILES <-", src); i1 <- i0 + which(grepl("\\)\\s*$", src[i0:(i0 + 20)]))[1] - 1
files <- eval(parse(text = paste(src[i0:i1], collapse = "\n")))
for (f in files) sys.source(file.path(HUB_ROOT, "R", "bns", f), envir = BNS_ENV, keep.source = FALSE)
