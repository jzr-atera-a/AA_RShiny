# global.R - AI Video Studio
# Loads packages, configuration, the service layer in R/ and every page module listed in
# modules/_module_registry.yml. Shiny sources this file once, before app.R.

if (!grepl("UTF-8", Sys.getlocale("LC_CTYPE"), ignore.case = TRUE))
  invisible(suppressWarnings(Sys.setlocale("LC_CTYPE", if (.Platform$OS.type == "windows") "English_United Kingdom.utf8" else "C.UTF-8")))

local({
  need <- c("shiny", "shinydashboard", "httr", "jsonlite", "base64enc", "plotly", "DT", "callr", "processx", "R6", "yaml")
  miss <- need[!vapply(need, requireNamespace, logical(1), quietly = TRUE)]
  if (length(miss)) stop("Please install the missing packages first:\n  install.packages(c(",
                         paste(sprintf('"%s"', miss), collapse = ", "), "))", call. = FALSE)
})
suppressPackageStartupMessages({
  library(shiny); library(shinydashboard); library(httr); library(jsonlite); library(base64enc)
  library(plotly); library(DT); library(callr)
})

options(shiny.maxRequestSize = 300 * 1024^2)   # uploads up to 300 MB (music, your own clips)

APP_DIR  <- normalizePath(getwd())
OUT_DIR  <- normalizePath(file.path(APP_DIR, "outputs"), mustWork = FALSE)
PROJ_DIR <- normalizePath(file.path(APP_DIR, "projects"), mustWork = FALSE)
SS_DIR   <- normalizePath(file.path(APP_DIR, "shorts_studio"), mustWork = FALSE)
dir.create(OUT_DIR, showWarnings = FALSE, recursive = TRUE)
dir.create(PROJ_DIR, showWarnings = FALSE, recursive = TRUE)
addResourcePath("outputs", OUT_DIR)

# Service layer: providers, prices, HTTP, API clients, media tools, jobs, projects, design kit
for (f in c("providers.R", "costs.R", "http.R", "api_claude.R", "api_openai.R", "api_gemini.R", "api_fal.R",
            "ffmpeg.R", "voice.R", "captions.R", "shorts_studio.R", "ledger.R", "jobs.R", "project.R",
            "state.R", "ui_kit.R", "module_loader.R"))
  source(file.path("R", f), local = environment(), encoding = "UTF-8")

# Page modules, from the registry
LOADER <- ModuleLoader$new("modules/_module_registry.yml")
LOADER$source_modules(environment())
APP <- LOADER$app

num_or <- function(x, default) if (is.null(x) || length(x) == 0 || is.na(x)) default else x

# Web path for a file in outputs/ (for <img>, <video>, <audio>); the query string defeats caching
out_url <- function(path) {
  if (is.null(path) || length(path) == 0 || !nzchar(path) || !file.exists(path)) return(NULL)
  paste0("outputs/", utils::URLencode(basename(path)), "?t=", as.integer(file.mtime(path)))
}

# mp4 files in outputs/, newest first, named for a select box
output_videos <- function() {
  f <- list.files(OUT_DIR, pattern = "\\.mp4$", full.names = TRUE)
  if (length(f) == 0) return(character())
  f <- f[order(file.mtime(f), decreasing = TRUE)]
  stats::setNames(f, basename(f))
}

recent_outputs <- function(n = 8) {
  f <- list.files(OUT_DIR, pattern = "\\.(mp4|png|jpg|jpeg|webp)$", full.names = TRUE, ignore.case = TRUE)
  f <- f[!grepl("^(reference|story_ref|character_upload|start_frame|music|short_music|mock|test_)", basename(f))]
  if (length(f) == 0) return(character())
  utils::head(f[order(file.mtime(f), decreasing = TRUE)], n)
}

message(sprintf("%s %s: %d modules loaded. Outputs: %s", APP$name, APP$version, length(LOADER$modules), OUT_DIR))
