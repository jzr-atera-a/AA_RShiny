# Tests for R/utils_scenario_store.R -- the shared store the Mobile Export
# tab publishes to and the plumber API (api/plumber.R) serves from.

make_scratch_store <- function() {
  store <- file.path(tempdir(), paste0("scenario_store_test_", as.integer(Sys.time()), "_", sample(1e6, 1)))
  old_val <- Sys.getenv("CAV_SCENARIO_STORE", unset = NA)
  Sys.setenv(CAV_SCENARIO_STORE = store)
  list(
    path = store,
    cleanup = function() {
      unlink(store, recursive = TRUE, force = TRUE)
      if (is.na(old_val)) Sys.unsetenv("CAV_SCENARIO_STORE") else Sys.setenv(CAV_SCENARIO_STORE = old_val)
    }
  )
}

make_fake_bundle <- function(route_id) {
  bundle_dir <- file.path(tempdir(), "scenario_export_test", route_id)
  unlink(bundle_dir, recursive = TRUE, force = TRUE)
  dir.create(bundle_dir, recursive = TRUE)
  jsonlite::write_json(
    list(route_id = route_id, vehicles = list("kia_niro"), risk_model = "shiny_risk_engine_v2_modelled_estimates"),
    file.path(bundle_dir, paste0(route_id, "_manifest.json")),
    auto_unbox = TRUE
  )
  dir.create(file.path(bundle_dir, "kia_niro", "poi_minmax_road_minmax"), recursive = TRUE)
  writeLines("[]", file.path(bundle_dir, "kia_niro", "poi_minmax_road_minmax", "stub.json"))
  bundle_dir
}

test_that("scenario_store_dir honors CAV_SCENARIO_STORE", {
  scratch <- make_scratch_store()
  on.exit(scratch$cleanup())
  expect_equal(scenario_store_dir(), scratch$path)
})

test_that("publish_scenario_bundle copies a built bundle into the store under its route_id", {
  scratch <- make_scratch_store()
  on.exit(scratch$cleanup())

  bundle_dir <- make_fake_bundle("test_route_1")
  dest <- publish_scenario_bundle(bundle_dir, "test_route_1")

  expect_equal(dest, file.path(scratch$path, "test_route_1"))
  expect_true(file.exists(file.path(dest, "test_route_1_manifest.json")))
  expect_true(file.exists(file.path(dest, "kia_niro", "poi_minmax_road_minmax", "stub.json")))
})

test_that("publishing the same route_id twice replaces the old bundle rather than merging it", {
  scratch <- make_scratch_store()
  on.exit(scratch$cleanup())

  bundle_dir <- make_fake_bundle("test_route_2")
  dest <- publish_scenario_bundle(bundle_dir, "test_route_2")

  # Plant a stray file simulating a previous, now-stale publish.
  writeLines("stale", file.path(dest, "stale_leftover.txt"))
  expect_true(file.exists(file.path(dest, "stale_leftover.txt")))

  publish_scenario_bundle(bundle_dir, "test_route_2")
  expect_false(file.exists(file.path(dest, "stale_leftover.txt")))
  expect_true(file.exists(file.path(dest, "test_route_2_manifest.json")))
})

test_that("publish_scenario_bundle errors clearly when the source bundle_dir doesn't exist", {
  scratch <- make_scratch_store()
  on.exit(scratch$cleanup())
  expect_error(publish_scenario_bundle(file.path(tempdir(), "nope_not_here"), "x"), "does not exist")
})

test_that("list_published_scenarios returns every published manifest, and published_scenario_dir finds one by id", {
  scratch <- make_scratch_store()
  on.exit(scratch$cleanup())

  publish_scenario_bundle(make_fake_bundle("route_a"), "route_a")
  publish_scenario_bundle(make_fake_bundle("route_b"), "route_b")

  manifests <- list_published_scenarios()
  route_ids <- sapply(manifests, function(m) m$route_id)
  expect_setequal(route_ids, c("route_a", "route_b"))

  expect_false(is.null(published_scenario_dir("route_a")))
  expect_true(is.null(published_scenario_dir("route_nonexistent")))
})

test_that("list_published_scenarios returns an empty list when the store doesn't exist yet", {
  store <- file.path(tempdir(), paste0("never_created_", sample(1e6, 1)))
  old_val <- Sys.getenv("CAV_SCENARIO_STORE", unset = NA)
  Sys.setenv(CAV_SCENARIO_STORE = store)
  on.exit(if (is.na(old_val)) Sys.unsetenv("CAV_SCENARIO_STORE") else Sys.setenv(CAV_SCENARIO_STORE = old_val))

  expect_equal(list_published_scenarios(), list())
})
