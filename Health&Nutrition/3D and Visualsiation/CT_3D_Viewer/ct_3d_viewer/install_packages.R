# Run once: installs what the app needs and is not already there
need <- c("shiny", "shinydashboard", "plotly", "DT", "Matrix")
miss <- need[!vapply(need, requireNamespace, TRUE, quietly = TRUE)]
if (length(miss)) install.packages(miss, repos = "https://cloud.r-project.org")
message("Ready. Start the app with: shiny::runApp()")
