# Tests for R/utils_ev_routing.R -- run with testthat::test_dir("tests/testthat")
# Uses the straight-line geometry provider so no network is needed.

source_root <- function(f) source(file.path("..", "..", f), local = FALSE)
if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x
source_root("R/utils_scenario_store.R")
source_root("R/utils_ev_routing.R")

london <- list(lat = 51.5074, lon = -0.1278, label = "London")
cambridge <- list(lat = 52.2053, lon = 0.1218, label = "Cambridge")
leeds <- list(lat = 53.8008, lon = -1.5491, label = "Leeds")
edinburgh <- list(lat = 55.9533, lon = -3.1883, label = "Edinburgh")

# Chargers every ~0.4 degrees of latitude along the London-Edinburgh line,
# plus one decoy far off-route.
corridor <- function(n = 14) {
  t <- seq(0.05, 0.95, length.out = n)
  data.frame(id = paste0("c", seq_len(n)), name = paste("Hub", seq_len(n)), operator = "Test",
             lat = london$lat + (edinburgh$lat - london$lat) * t,
             lon = london$lon + (edinburgh$lon - london$lon) * t,
             power_kw = c(150, NA, rep(50, n - 2)), source = "test", stringsAsFactors = FALSE)
}

geom <- make_geometry_fn("straight")

test_that("haversine is right for a known distance", {
  expect_equal(haversine_km(london$lat, london$lon, edinburgh$lat, edinburgh$lon), 534, tolerance = 0.01)
})

test_that("a short trip needs no charging", {
  p <- ev_plan_route(london, cambridge, corridor(), ev_vehicle("kia_niro"), geom, soc_start = 0.9)
  expect_equal(p$summary$stops, 0)
  expect_equal(length(p$legs), 1)
  expect_gt(p$summary$arrival_soc, 0.15)
  expect_equal(p$summary$charge_min, 0)
  expect_equal(p$geometry_source, "straight_line_estimate")
})

test_that("a long trip gets stops and never drops below the reserve", {
  v <- ev_vehicle("kia_niro")
  p <- ev_plan_route(london, edinburgh, corridor(), v, geom, soc_start = 0.9, reserve_soc = 0.15, charge_to_soc = 0.8)
  expect_gte(p$summary$stops, 1)
  expect_gte(p$summary$min_soc, 0.15 - 1e-9)
  expect_equal(length(p$legs), p$summary$stops + 1)
  # Distance is the sum of legs, and the polyline ends at that distance.
  expect_equal(sum(vapply(p$legs, `[[`, 0, "distance_km")), p$summary$distance_km)
  expect_equal(unname(tail(p$polyline[, "km"], 1)), p$summary$distance_km, tolerance = 1e-6)
  # Energy balance: start charge + energy added - energy used = arrival charge.
  added <- sum(vapply(p$stops, `[[`, 0, "energy_added_kwh"))
  expect_equal(0.9 * v$battery_kwh + added - p$summary$energy_kwh, p$summary$arrival_soc * v$battery_kwh, tolerance = 1e-6)
  # Charging stops are in route order (each one closer to Edinburgh).
  d <- vapply(p$stops, function(s) haversine_km(s$lat, s$lon, edinburgh$lat, edinburgh$lon), 0)
  expect_true(all(diff(d) < 0))
})

test_that("the HGV stops only when its usable energy runs short", {
  # London-Leeds: 272 km straight x 1.25 detour x 1.25 kWh/km = ~425 kWh.
  # From 90%: usable (0.90 - 0.15) x 540 = 405 kWh -> one stop needed.
  # From 100%: usable (1.00 - 0.15) x 540 = 459 kWh -> no stop.
  hgv <- ev_vehicle("renault_hgv")
  expect_equal(ev_plan_route(london, leeds, corridor(), hgv, geom, soc_start = 0.9)$summary$stops, 1)
  expect_equal(ev_plan_route(london, leeds, corridor(), hgv, geom, soc_start = 1.0)$summary$stops, 0)
})

test_that("an unknown charger power uses the default and is flagged", {
  ch <- corridor()
  ch$power_kw <- NA
  p <- ev_plan_route(london, edinburgh, ch, ev_vehicle("kia_niro"), geom)
  expect_true(all(vapply(p$stops, `[[`, TRUE, "power_assumed")))
})

test_that("unreachable trips fail with an explanation", {
  far <- corridor(2)  # chargers only at 5% and 95%: the gap is too wide
  expect_error(ev_plan_route(london, edinburgh, far, ev_vehicle("kia_niro"), geom), "No charging point")
  expect_error(ev_plan_route(london, edinburgh, NULL, ev_vehicle("kia_niro"), geom), "No charging point")
  expect_error(ev_plan_route(london, cambridge, corridor(), ev_vehicle("kia_niro"), geom, soc_start = 0.1), "above the reserve")
})

test_that("charger sources normalise to one shape", {
  csv <- tempfile(fileext = ".csv")
  write.csv(data.frame(Name = c("A", "B", "B dup"), Latitude = c(52.1, 52.2, 52.2), Longitude = c(0.1, 0.2, 0.2),
                       power_kw = c(50, 7, 7)), csv, row.names = FALSE)
  d <- read_chargers_csv(csv)
  expect_equal(nrow(d), 2)  # duplicate location dropped
  expect_equal(names(d), c("id", "name", "operator", "lat", "lon", "power_kw", "source"))
  expect_error(normalise_chargers(data.frame(a = 1), "x"), "latitude and longitude")
})

test_that("Overpass JSON parses nodes and ways with kW tags", {
  js <- '{"elements":[
    {"type":"node","id":1,"lat":52.1,"lon":0.1,"tags":{"name":"Rapid","socket:type2_combo:output":"150 kW","socket:type2:output":"22 kW"}},
    {"type":"way","id":2,"center":{"lat":52.3,"lon":0.3},"tags":{"operator":"Op","charging_station:output":"0.05 MW"}},
    {"type":"node","id":3,"lat":52.5,"lon":0.5,"tags":{}}]}'
  d <- parse_overpass_chargers(js)
  expect_equal(nrow(d), 3)
  expect_equal(d$power_kw[1], 150)
  expect_equal(d$power_kw[2], 50)
  expect_true(is.na(d$power_kw[3]))
  expect_equal(d$name[2], "Op")
})

test_that("corridor query covers the whole line in small boxes", {
  q <- osm_corridor_query(london, edinburgh, buffer_km = 10, step_km = 50)
  expect_match(q, "^\\[out:json\\]")
  expect_equal(lengths(regmatches(q, gregexpr("node\\[", q))), 12)  # ceiling(534 / 50) = 11 steps -> 12 points
})

test_that("the published document is well formed and thinned", {
  p <- ev_plan_route(london, edinburgh, corridor(), ev_vehicle("kia_niro"), geom)
  doc <- ev_plan_to_doc(p, "London to Edinburgh!")
  expect_equal(doc$route_id, "london_to_edinburgh")
  expect_equal(doc$schema, "atera.ev_route.v1")
  expect_lte(length(doc$polyline), 1501)
  expect_equal(length(doc$polyline[[1]]), 4)
  js <- jsonlite::toJSON(doc, auto_unbox = TRUE, null = "null", na = "null", digits = NA)
  back <- jsonlite::fromJSON(js, simplifyVector = FALSE)
  expect_equal(back$summary$stops, p$summary$stops)
})
