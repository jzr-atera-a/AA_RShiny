# R/utils_offline_cache.R
# Offline answers cache (Atera Operations Hub's .cache/bigquery pattern): every successful answer from a web service
# is saved; when the same request later fails (no network, service down) the saved answer is returned instead and
# marked cached = TRUE, with its age, so the UI can say so. Applied to Nominatim (geocode_place), OSRM
# (route_geometry_osrm) and Overpass (fetch_osm_chargers) by wrapping them at the end of this file.
# Folder: ATERA_CACHE_DIR (default ./.cache/<service>/), newest 400 answers per service.

.cache_env <- new.env(parent = emptyenv())
.cache_env$served <- 0L  # answers served from the cache this run

cache_dir <- function(service) {
  d <- file.path(Sys.getenv("ATERA_CACHE_DIR", file.path(Sys.getenv("AERAGUARD_DATA_DIR", "data"), ".cache")), service)
  if (!dir.exists(d)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  d
}

cache_key <- function(...) digest::digest(list(...), algo = "md5")

cache_put <- function(service, key, value) {
  tryCatch({
    d <- cache_dir(service)
    saveRDS(value, file.path(d, paste0(key, ".rds")))
    f <- list.files(d, pattern = "\\.rds$", full.names = TRUE)
    if (length(f) > 400) {
      f <- f[order(file.info(f)$mtime, decreasing = TRUE)]
      suppressWarnings(file.remove(f[-seq_len(400)]))
    }
  }, error = function(e) NULL)
  invisible(value)
}

cache_get <- function(service, key) {
  f <- file.path(cache_dir(service), paste0(key, ".rds"))
  if (!file.exists(f)) return(NULL)
  v <- tryCatch(readRDS(f), error = function(e) NULL)
  if (is.null(v)) return(NULL)
  attr(v, "cached") <- TRUE
  attr(v, "cached_at") <- file.info(f)$mtime
  v
}

# Runs `expr`; saves the answer on success; on error returns the saved answer if there is one, else re-throws.
with_offline_cache <- function(service, key, expr) {
  res <- tryCatch(list(ok = TRUE, value = force(expr)), error = function(e) list(ok = FALSE, error = e))
  if (res$ok) return(cache_put(service, key, res$value))
  hit <- cache_get(service, key)
  if (is.null(hit)) stop(res$error)
  .cache_env$served <- .cache_env$served + 1L
  if (exists("app_log")) app_log("Cache", service, " unreachable (", conditionMessage(res$error),
                                 "); using the answer saved ", format(attr(hit, "cached_at"), "%d %b %H:%M"), level = "WARN")
  hit
}

cache_served_count <- function() .cache_env$served

cache_note <- function(x) {
  if (!isTRUE(attr(x, "cached"))) return(NULL)
  sprintf("Offline: showing the answer saved %s.", format(attr(x, "cached_at"), "%d %b %Y %H:%M"))
}

