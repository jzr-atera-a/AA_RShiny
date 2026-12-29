# Install the packages Collaboration Planning needs (run once)
pkgs <- c("shiny", "bslib", "DT", "R6", "yaml", "httr", "jsonlite", "openssl", "base64enc", "htmltools", "curl", "xml2",
          "bigrquery")   # bigrquery is optional: without it the app uses the Google Sheet or local CSV only
missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(missing)) install.packages(missing)
cat("Ready. Run shiny::runApp()\n")
