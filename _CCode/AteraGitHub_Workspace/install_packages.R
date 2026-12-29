# ============================================================================
# ATERA GITHUB WORKSPACE - package installer (run once; CREATE_DESKTOP_SHORTCUT.bat offers it)
#   source("install_packages.R")
# ============================================================================
required <- c("shiny", "bslib", "processx", "jsonlite", "httr", "shinyFiles", "fs", "gargle")

if (identical(getOption("repos")[["CRAN"]], "@CRAN@") || is.null(getOption("repos")[["CRAN"]]))
  options(repos = c(CRAN = "https://cloud.r-project.org"))

# R in Program Files is read-only: use the personal library
if (file.access(.libPaths()[1], 2) != 0) {
  lib <- Sys.getenv("R_LIBS_USER"); dir.create(lib, recursive = TRUE, showWarnings = FALSE)
  .libPaths(c(lib, .libPaths())); cat("Installing into the personal library:", lib, "\n")
}
for (p in required) {
  if (!requireNamespace(p, quietly = TRUE)) { cat("Installing", p, "...\n"); install.packages(p) }
  else cat("OK", p, "\n")
}
cat("\nDone.\n")
