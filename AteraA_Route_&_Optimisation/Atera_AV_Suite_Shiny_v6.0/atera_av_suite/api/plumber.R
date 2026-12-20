# api/plumber.R
# Minimal scenario-bundle API: lets the CAV Risk Pathfinder Flutter app pull
# scenario bundles over HTTP instead of the manual export -> copy -> rebuild
# workflow. This is the one genuinely new piece of infrastructure called for
# in CAV_RiskPathfinder_Integration_Architecture.md section 4.4 -- everything
# else in that integration extends code that already existed in one app or
# the other.
#
# Run with (from the app's root directory, i.e. the one containing app.R):
#   Rscript api/run_api.R
#
# Scenarios are served straight from the directory the Shiny app's "Mobile
# Export" tab publishes to -- see R/utils_scenario_store.R. The API does not
# need the Shiny process to be running; it only reads whatever has already
# been published there.
#
# --- Auth ---------------------------------------------------------------
# If the CAV_API_KEY env var is set, every request must carry a matching
# `X-Api-Key` header or it is rejected with 401. If CAV_API_KEY is unset,
# the API is open -- fine for a laptop on a trusted LAN during a trial, not
# fine once this is reachable beyond that. This is a minimal starting point
# (one shared key), not real multi-user auth -- see the integration doc's
# open-questions section for what a production version would need
# (per-device keys / rotation / revocation, TLS termination, etc).

library(plumber)
library(jsonlite)

# plumber::plumb()/pr() sets the working directory to the directory
# containing this file (api/) while parsing it, not the app's root -- so the
# shared helper is sourced relative to *this* file's own location, not cwd
# (confirmed by actually running this with plumber; a plain
# source("R/utils_scenario_store.R") fails with "cannot open the connection"
# because plumber looks for api/R/..., not <app root>/R/...).
source("../R/utils_scenario_store.R")
source("../R/utils_sim_scenarios.R")

`%||%` <- function(a, b) if (is.null(a) || identical(a, "")) b else a

#* @apiTitle Atera AV Suite Scenario API
#* @apiDescription Serves scenario bundles published by EV_RouteOptimizer's
#*   "Mobile Export" Shiny tab to the CAV Risk Pathfinder Flutter app.

#* @filter auth
function(req, res) {
  required_key <- Sys.getenv("CAV_API_KEY", unset = "")
  if (nzchar(required_key)) {
    supplied <- req$HTTP_X_API_KEY %||% ""
    if (!identical(supplied, required_key)) {
      res$status <- 401
      return(list(error = "Missing or invalid X-Api-Key header"))
    }
  }
  plumber::forward()
}

#* Liveness / config check -- hit this first to confirm the API is up and
#* which scenario store directory it's reading from.
#* @serializer unboxedJSON
#* @get /health
function() {
  list(
    status = "ok",
    scenario_store = scenario_store_dir(),
    auth_required = nzchar(Sys.getenv("CAV_API_KEY", unset = "")),
    api_version = "6.0",
    counts = list(cav = length(list_published_scenarios()),
                  sim = length(list_sim_scenarios()),
                  ev = length(list_ev_routes())),
    time = as.character(Sys.time())
  )
}

#* List every published scenario's manifest (route_id, vehicles, risk_model,
#* file list, etc) -- one JSON object per route_id currently in the store.
#* @get /scenarios
function() {
  list_published_scenarios()
}

#* Download one scenario's full bundle as a zip (built fresh from whatever
#* is on disk right now, so it always matches the latest Shiny export for
#* that route_id).
#* @get /scenarios/<route_id>
function(route_id, res) {
  # route_id flows straight into a filesystem path lookup below -- reject
  # anything that isn't the same [a-z0-9_]+ shape the Shiny exporter itself
  # sanitizes route_id down to (modules/scenario_exporter.R), rather than
  # trusting published_scenario_dir()'s dir.exists() check alone to catch a
  # traversal attempt (e.g. route_id="..", which would resolve to the
  # scenario store's *parent* directory, and could exist).
  # Also reject a leading "_": the store's _sim/ and _ev/ folders live
  # beside the CAV route folders and must not be served as CAV bundles.
  if (!grepl("^[a-z0-9][a-z0-9_]*$", route_id)) {
    res$status <- 400
    return(list(error = "route_id must match ^[a-z0-9][a-z0-9_]*$"))
  }

  route_dir <- published_scenario_dir(route_id)
  if (is.null(route_dir)) {
    res$status <- 404
    return(list(error = paste("Unknown route_id:", route_id)))
  }

  tmp_zip <- tempfile(fileext = ".zip")
  old_wd <- getwd()
  setwd(dirname(route_dir))
  on.exit({
    setwd(old_wd)
    unlink(tmp_zip)
  }, add = TRUE)

  zip(tmp_zip, basename(route_dir))

  if (!file.exists(tmp_zip)) {
    res$status <- 500
    return(list(error = "Failed to build zip bundle"))
  }

  # Only this success path is binary -- the 404/500 branches above stay on
  # plumber's default JSON serializer, so the serializer is set here, per
  # response, rather than via a blanket @serializer annotation on the whole
  # endpoint (which would also force the error-path JSON through the octet
  # serializer and break it -- caught by actually downloading and unzipping
  # the result, not just by reading this code: an earlier version without
  # this line "worked" but silently base64-encoded the zip inside a JSON
  # string instead of sending real binary).
  res$serializer <- serializer_octet()
  as_attachment(
    readBin(tmp_zip, what = "raw", n = file.info(tmp_zip)$size),
    filename = paste0(route_id, ".zip")
  )
}


# ---------------------------------------------------------------------------
# v6: Isaac Sim scenarios and EV routes (single JSON documents)
# ---------------------------------------------------------------------------

serve_store_doc <- function(kind, id, res) {
  if (!grepl("^[a-z0-9_]+$", id)) {
    res$status <- 400
    return(list(error = "id must match ^[a-z0-9_]+$"))
  }
  path <- file.path(store_kind_dir(kind), paste0(id, ".json"))
  if (!file.exists(path)) {
    res$status <- 404
    return(list(error = paste("Unknown id:", id)))
  }
  # The stored file is sent byte-for-byte, so the app receives exactly what
  # Shiny published (no R parse / re-serialise round trip).
  res$setHeader("Content-Type", "application/json; charset=utf-8")
  res$body <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  res
}

#* Summaries of every published Isaac Sim scenario.
#* @serializer unboxedJSON
#* @get /sim-scenarios
function() {
  list_sim_scenarios()
}

#* One published Isaac Sim scenario (schema atera.sim_scenario.v1).
#* @get /sim-scenarios/<id>
function(id, res) {
  serve_store_doc("sim", id, res)
}

#* Summaries of every published EV route.
#* @serializer unboxedJSON
#* @get /ev-routes
function() {
  list_ev_routes()
}

#* One published EV route (schema atera.ev_route.v1).
#* @get /ev-routes/<id>
function(id, res) {
  serve_store_doc("ev", id, res)
}
