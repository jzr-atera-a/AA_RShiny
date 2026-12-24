# Geometry, twin, live feed, metrics: the same cases as the phone's core_test.dart.

test_that("local frame round trip, bearing and move, wrap", {
  g <- to_geo(site_demo$origin, 123.4, -56.7); back <- to_local(site_demo$origin, g$lat, g$lon)
  expect_equal(unname(back), c(123.4, -56.7), tolerance = 1e-6)
  b <- move_pt(p2(0, 0), 90, 100)
  expect_equal(b[["x"]], 100, tolerance = 1e-9)
  expect_equal(bearing_to(p2(0, 0), b), 90, tolerance = 1e-9)
  expect_equal(wrap_deg(190), -170); expect_equal(wrap_deg(-190), 170)
})

test_that("twin: east wall crossing, heading for Wing B, alert text", {
  expect_equal(wall_crossed(site_demo, p2(130, 0), p2(110, 0)), "east")
  expect_true(inside_perimeter(site_demo, p2(110, 0)))
  expect_null(wall_crossed(site_demo, p2(0, 0), p2(10, 0)))
  expect_equal(heading_towards(site_demo, p2(115, 45), 270)$name, "Wing B")
  txt <- alert_text("east", heading_towards(site_demo, p2(115, -5), 270), predict_drop(site_demo, p2(115, -5), 270))
  expect_match(txt, "^East wall crossed"); expect_match(txt, "yard drop")
})

test_that("twin: wall and wing block low lines of sight", {
  cam <- sensor_list(site_demo)[[1]]
  expect_true(line_of_sight(site_demo, cam, p2(0, -150), 30))
  expect_false(line_of_sight(site_demo, cam, p2(0, -80), 2))
  ground <- list(id = "g", type = "camera", x = 140, y = 0, height_m = 1, heading_deg = 270, fov_deg = 90, range_m = 300)
  expect_false(line_of_sight(site_demo, ground, p2(100, 0), 2))
  expect_true(line_of_sight(site_demo, ground, p2(100, 0), 60))
})

test_that("planner coverage rises with each sensor and stays within 0..1", {
  r <- plan_siting(site_demo, target = 0.99, max_sensors = 4)
  expect_gt(nrow(r$layout), 0)
  expect_true(all(diff(r$curve) >= -1e-12))
  expect_gte(r$coverage, 0); expect_lte(r$coverage, 1); expect_gt(r$cost_gbp, 0)
})

test_that("live feed: eight intervals and the auto-level table", {
  expect_length(LIVE_INTERVALS, 8); expect_equal(interval_for_level(1), 0.2); expect_equal(interval_for_level(8), 5)
  al <- function(p, h, det = TRUE, td = FALSE, lp = FALSE) auto_level(site_demo, p, h, det, td, lp)
  expect_equal(al(list(p2(0, 0)), list(0)), 1L)
  expect_equal(al(list(p2(0, -300)), list(0)), 2L)
  expect_equal(al(list(p2(0, -300)), list(180)), 3L)
  expect_equal(al(list(p2(0, -600)), list(0)), 4L)
  expect_equal(al(list(), list()), 5L)
  expect_equal(al(list(), list(), FALSE, TRUE), 6L)
  expect_equal(al(list(), list(), FALSE, FALSE, TRUE), 7L)
  expect_equal(al(list(), list(), FALSE), 8L)
})

test_that("live feed parses the plan's example messages", {
  s <- parse_live_message('{"type":"snapshot","seq":1842,"hub_time":"2027-03-15T10:02:11.400Z","level":1,"interval_s":0.2,"tracks":[{"id":"T17","lat":52.0412,"lon":-0.7593,"alt_m":38,"speed_ms":9.5,"heading_deg":71,"class":"multirotor","confidence":0.93,"sources":["cam1","acoustic1"],"wall_crossed":"east","heading_to":"Wing B"}],"drop_zones":[{"track":"T17","lat":52.0415,"lon":-0.7581,"radius_m":15}],"health":{"cam1":"ok","cam2":"ok","acoustic1":"ok"}}')
  expect_equal(s$type, "snapshot"); expect_equal(s$tracks$heading_to, "Wing B"); expect_equal(s$tracks$sources, "cam1,acoustic1")
  expect_equal(s$health$cam1$status, "ok")
  a <- parse_live_message('{"type":"alert","id":"A305","track":"T17","text":"East wall crossed, heading Wing B, likely yard drop","crossed_at":"2027-03-15T10:02:10.950Z","sent_at":"2027-03-15T10:02:11.420Z"}')
  expect_equal(as.numeric(a$alert$sent_at) - as.numeric(a$alert$crossed_at), 0.47, tolerance = 1e-6)
  expect_equal(parse_live_message("not json")$type, "unknown")
  expect_match(as.character(subscribe_json("hurn_test_range", NULL)), '"interval":"auto"')
})

test_that("metrics: perfect tracking gives Pd 1, no tracks gives Pd 0", {
  t0 <- as.numeric(as.POSIXct("2027-03-01 10:00:00", tz = "UTC"))
  truth <- data.frame(object_id = "F1", time = t0 + 0:49, x = -200 + 0:49 * 4, y = -100, alt_m = 30)
  tracks <- data.frame(time = truth$time, track_id = "T1", x = truth$x + 2, y = truth$y, alt_m = 30, cls = "multirotor", confidence = 0.9, sources = "cam1")
  no_alerts <- data.frame(id = character(), text = character(), crossed_at = numeric(), sent_at = numeric())
  m <- compute_metrics(site_demo, tracks, truth, no_alerts)
  expect_equal(m$pd_overall, 1); expect_equal(m$false_tracks, 0); expect_equal(m$continuity, 1); expect_equal(m$pd_by_sensor[["cam1"]], 1)
  m0 <- compute_metrics(site_demo, tracks[0, ], data.frame(object_id = "F1", time = t0 + 0:9, x = 0, y = -150, alt_m = 30), no_alerts)
  expect_equal(m0$pd_overall, 0); expect_equal(nrow(m0$missed), 10)
})

test_that("heatmap binning counts per cell", {
  cells <- bin_points(data.frame(x = c(1, 2, 15), y = c(1, 2, 1)), cell_m = 10)
  expect_equal(nrow(cells), 2); expect_equal(sum(cells$count), 3)
})
