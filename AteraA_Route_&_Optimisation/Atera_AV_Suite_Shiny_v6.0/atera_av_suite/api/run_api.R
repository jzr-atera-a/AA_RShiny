# api/run_api.R
# Entry point for the scenario API. Run with:
#
#   Rscript api/run_api.R
#
# ...from anywhere -- this script locates the app's root directory itself
# (two ways, since Rscript's own working-directory/args handling differs by
# how it's invoked) and sets it as the working directory before plumbing
# api/plumber.R, so CAV_SCENARIO_STORE's default (./scenario_store) resolves
# to the same directory the Shiny app's Mobile Export tab publishes to --
# not api/scenario_store, which is what you get if plumber.R's working
# directory (api/, while plumber parses it) leaks into the server directory
# too.
#
# Configure before running:
#   CAV_SCENARIO_STORE   -- where published scenario bundles live (default: ./scenario_store)
#   CAV_API_KEY           -- if set, every request needs a matching X-Api-Key header
#   CAV_API_PORT          -- port to listen on (default 8000)
#   CAV_API_HOST          -- host to bind (default 0.0.0.0, i.e. every interface --
#                            narrow this if you don't want this reachable beyond localhost)

find_app_root <- function() {
  # When run as `Rscript api/run_api.R`, the invoked path is in commandArgs.
  args <- commandArgs(trailingOnly = FALSE)
  file_arg <- sub("^--file=", "", args[grepl("^--file=", args)])
  if (length(file_arg) == 1 && nzchar(file_arg)) {
    return(normalizePath(file.path(dirname(file_arg), "..")))
  }
  # Fallback: assume we're already being run from the app root.
  normalizePath(".")
}

app_root <- find_app_root()
setwd(app_root)
cat("→ Scenario API starting. App root:", app_root, "\n")

pr <- plumber::plumb(file.path(app_root, "api", "plumber.R"))

pr$run(
  host = Sys.getenv("CAV_API_HOST", unset = "0.0.0.0"),
  port = as.integer(Sys.getenv("CAV_API_PORT", unset = "8000"))
)
