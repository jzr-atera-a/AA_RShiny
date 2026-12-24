# R/utils_wrap.R
# Offline answers for the services the console reads (R/utils_offline_cache.R):
# BigQuery queries, the Google Map Tiles session and the hub's SAPIENT status.
# A failed call returns the last saved answer, labelled as cached.

install_cache_hooks <- function() {
  .wrap_once("bq_query", function(f) function(project, dataset, sql, params = list())
    with_offline_cache("bigquery", cache_key(project, dataset, sql, params), f(project, dataset, sql, params)))
  .wrap_once("google_tile_url", function(f) function(key, map_type = "satellite") {
    # NULL means the session could not be opened: treat as a failure so a saved URL is used.
    tryCatch(with_offline_cache("maptiles", cache_key(key, map_type), { u <- f(key, map_type); if (is.null(u)) stop("Map Tiles session not opened"); u }),
             error = function(e) NULL)
  })
  invisible(TRUE)
}

# The hub's SAPIENT status (used by M1 > SAPIENT), cached.
fetch_sapient_status <- function(hub_url, token, settings = NULL) {
  # The Jetson hub has a self-signed certificate: the call pins its public key with the same pin as the live feed.
  st <- utils::modifyList(settings %||% list(), list(hub_url = hub_url, hub_token = token))
  url <- paste0(jetson_base_url(hub_url), "/api/sapient")
  with_offline_cache("hub_sapient", cache_key(url), {
    jetson_get(st, "/api/sapient", timeout = 8)$sensors
  })
}
