# global.R - packages, sourcing order, start-up
# ============================================================
# DEPLOYMENT DEPENDENCIES - DO NOT REMOVE
# shinyapps.io only installs packages it can see as library() calls, so every package
# the app uses is listed here, including those only some tabs need.
# ============================================================
suppressPackageStartupMessages({
  library(shiny)
  library(xml2)
  library(bslib)
  library(DT)
  library(R6)
  library(yaml)
  library(httr)
  library(jsonlite)
  library(openssl)
  library(base64enc)
  library(curl)
})
# bigrquery is optional: without it the app runs on the Google Sheet or local CSV only.
# It is attached here (when installed) so shinyapps.io bundles it.
if (requireNamespace("bigrquery", quietly = TRUE)) suppressPackageStartupMessages(library(bigrquery))

cat("\n== Collaboration Planning: starting ==\n")

# Load .Renviron from the app folder when running locally (shinyapps.io uses its own settings)
if (file.exists(".Renviron")) readRenviron(".Renviron")

# Sourcing order matters: config and helpers first, then storage, then UI builders.
for (f in c("R/config.R", "R/utils.R", "R/google_sheets.R", "R/bigquery.R", "R/store.R",
            "R/seed.R", "R/programmes.R", "R/opportunities.R", "R/integrations.R", "R/claude.R", "R/notify.R", "R/titan.R", "R/qualify.R", "R/events.R", "R/collab.R", "R/decide.R", "R/stage_gate.R", "R/auth.R", "R/module_loader.R", "R/nav.R")) source(f, local = .GlobalEnv)

loader <- ModuleLoader$new("modules")
loader$print()
store_init()
titan_autoload()   # Titan sign-in from TITAN_EMAIL / TITAN_PASSWORD or authenticateT.R in the keys folder
log_debug("[Start] running on ", if (IS_WINDOWS) "Windows (admin code not needed)" else "Linux/macOS (admin code needed)")
