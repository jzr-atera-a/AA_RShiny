# ============================================================================
# MI TESIS - PACKAGE INSTALLER
# Run this script once (from the app folder) to install all required packages
#   source("install_packages.R", encoding = "UTF-8")
# ============================================================================

cat("\n╔═══════════════════════════════════════════════════════════╗\n")
cat("║          MI TESIS - PACKAGE INSTALLATION SCRIPT           ║\n")
cat("╚═══════════════════════════════════════════════════════════╝\n\n")

required_packages <- c(
  # Core Shiny packages
  "shiny", "shinydashboard",
  # Utilities
  "R6", "yaml", "jsonlite", "fs",
  # Claude API (HTTP requests)
  "httr",
  # Folder browsing (Administrador → carpeta de trabajo)
  "shinyFiles",
  # Images for the thesis (Claude looks at the candidates)
  "base64enc",
  # Optional: export the full thesis to Word (.docx)
  "officer"
)

# Rscript (used by CREAR_ACCESO_DIRECTO.bat) has no CRAN mirror set: use the global cloud mirror
if (identical(getOption("repos")[["CRAN"]], "@CRAN@") || is.null(getOption("repos")[["CRAN"]])) {
  options(repos = c(CRAN = "https://cloud.r-project.org"))
}

# If R's own library cannot be written (R installed in Program Files), use the personal library
if (file.access(.libPaths()[1], 2) != 0) {
  lib <- Sys.getenv("R_LIBS_USER")
  dir.create(lib, recursive = TRUE, showWarnings = FALSE)
  .libPaths(c(lib, .libPaths()))
  cat("Installing into the personal library:", lib, "\n")
}

for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    cat("Installing:", pkg, "...\n")
    install.packages(pkg, dependencies = TRUE)
  } else {
    cat("✓", pkg, "already installed\n")
  }
}

cat("\n✅ Done. Start the app with:  shiny::runApp(launch.browser = TRUE)\n\n")
