# R/utils_scenario_store.R
# Shared definition of "where published scenario bundles live on disk", used
# by both the Shiny app (modules/scenario_exporter.R, which writes here) and
# the plumber API (api/plumber.R, which serves from here). Keeping this in
# one file means the two never disagree about the path.
#
# This is what closes the "no live backend for Flutter" / manual
# export-copy-rebuild gap described in CAV_RiskPathfinder_Integration_Architecture.md
# section 2.3 and section 4.4: the exporter tab now publishes straight to this
# store, and the API serves straight from it -- no manual copy step anymore
# between "built in Shiny" and "servable to the Flutter app".

# Directory scenario bundles are published to / served from. Override with
# the CAV_SCENARIO_STORE env var (e.g. to point at a shared network path or
# a mounted cloud-storage bucket); defaults to ./scenario_store under
# whatever directory the Shiny app / plumber API is run from.
scenario_store_dir <- function() {
  Sys.getenv("CAV_SCENARIO_STORE", unset = file.path(getwd(), "scenario_store"))
}

# Copies a built bundle directory (e.g. tempdir()/scenario_export/<route_id>)
# into the scenario store as scenario_store_dir()/<route_id>, replacing
# anything already published under that route_id. Returns the destination
# path invisibly.
publish_scenario_bundle <- function(bundle_dir, route_id) {
  if (!dir.exists(bundle_dir)) {
    stop("publish_scenario_bundle: bundle_dir does not exist: ", bundle_dir)
  }
  store <- scenario_store_dir()
  dir.create(store, recursive = TRUE, showWarnings = FALSE)

  dest <- file.path(store, route_id)
  unlink(dest, recursive = TRUE, force = TRUE)

  ok <- file.copy(bundle_dir, store, recursive = TRUE, overwrite = TRUE)
  if (!isTRUE(ok)) {
    stop("publish_scenario_bundle: failed to copy ", bundle_dir, " into ", store)
  }

  # file.copy(bundle_dir, store, recursive=TRUE) creates store/<basename(bundle_dir)>.
  # Guard against a caller passing a bundle_dir whose basename isn't route_id.
  copied_as <- file.path(store, basename(bundle_dir))
  if (!identical(copied_as, dest) && dir.exists(copied_as)) {
    file.rename(copied_as, dest)
  }

  invisible(dest)
}

# Every manifest currently published to the store, parsed, newest-route-id
# first by directory listing order. Used by the plumber API's GET /scenarios
# and reusable from Shiny (e.g. a future "Published Scenarios" status panel).
list_published_scenarios <- function() {
  store <- scenario_store_dir()
  if (!dir.exists(store)) return(list())

  manifest_paths <- list.files(store, pattern = "_manifest\\.json$",
                                recursive = TRUE, full.names = TRUE)
  out <- lapply(manifest_paths, function(p) {
    tryCatch(jsonlite::fromJSON(p, simplifyVector = TRUE), error = function(e) NULL)
  })
  Filter(Negate(is.null), out)
}

# Path to one published route's directory, or NULL if not published.
published_scenario_dir <- function(route_id) {
  dest <- file.path(scenario_store_dir(), route_id)
  if (dir.exists(dest)) dest else NULL
}



# ---------------------------------------------------------------------------
# Atera AV Suite (v6): simulation scenarios and EV routes.
# Stored as single JSON documents beside the CAV route bundles:
#   <store>/_sim/<scenario_id>.json   (schema atera.sim_scenario.v1)
#   <store>/_ev/<route_id>.json       (schema atera.ev_route.v1)
# The leading underscore keeps them out of the CAV listing, and the API
# rejects CAV route ids that start with "_".
# ---------------------------------------------------------------------------

store_kind_dir <- function(kind = c("sim", "ev")) {
  kind <- match.arg(kind)
  file.path(scenario_store_dir(), paste0("_", kind))
}

store_safe_id <- function(x) {
  x <- tolower(as.character(x))
  x <- gsub("[^a-z0-9]+", "_", x)
  x <- gsub("^_+|_+$", "", x)
  x <- substr(x, 1, 120)
  if (!nzchar(x)) stop("store_safe_id: empty id")
  x
}

store_write_doc <- function(kind, id, doc) {
  dir <- store_kind_dir(kind)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  id <- store_safe_id(id)
  path <- file.path(dir, paste0(id, ".json"))
  tmp <- paste0(path, ".tmp")
  jsonlite::write_json(doc, tmp, auto_unbox = TRUE, digits = NA, null = "null", na = "null", pretty = FALSE)
  file.rename(tmp, path)
  invisible(path)
}

store_read_doc <- function(kind, id) {
  if (!grepl("^[a-z0-9_]+$", id)) return(NULL)
  path <- file.path(store_kind_dir(kind), paste0(id, ".json"))
  if (!file.exists(path)) return(NULL)
  jsonlite::fromJSON(path, simplifyVector = FALSE)
}

store_list_docs <- function(kind) {
  dir <- store_kind_dir(kind)
  if (!dir.exists(dir)) return(list())
  files <- list.files(dir, pattern = "\\.json$", full.names = TRUE)
  files <- files[order(file.info(files)$mtime, decreasing = TRUE)]
  docs <- lapply(files, function(f) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) NULL))
  Filter(Negate(is.null), docs)
}

store_delete_doc <- function(kind, id) {
  if (!grepl("^[a-z0-9_]+$", id)) return(FALSE)
  path <- file.path(store_kind_dir(kind), paste0(id, ".json"))
  file.exists(path) && file.remove(path)
}
