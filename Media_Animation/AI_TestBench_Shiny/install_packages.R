# install_packages.R - run once:  source("install_packages.R")
pkgs <- c("shiny", "shinydashboard", "httr", "jsonlite", "base64enc", "plotly", "DT",
          "callr", "processx", "R6", "yaml")
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) {
  message("Installing: ", paste(missing, collapse = ", "))
  install.packages(missing)
} else {
  message("All packages are already installed.")
}
ff <- Sys.which("ffmpeg")
message(if (nzchar(ff)) paste("ffmpeg found:", ff) else
  "ffmpeg not found. For assembly and shorts, run in PowerShell:  winget install Gyan.FFmpeg  (then restart RStudio)")
