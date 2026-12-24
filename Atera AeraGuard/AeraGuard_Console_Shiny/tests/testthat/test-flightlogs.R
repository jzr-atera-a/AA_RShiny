# 1.8.0: the operator's DJI logs (AirData, Litchi, DatCon / CsvView) and plain CSV as ground truth.

.tmp_csv <- function(lines) { f <- tempfile(fileext = ".csv"); writeLines(lines, f); f }
o <- site_hurn$origin
g1 <- to_geo(o, 0, -150); g2 <- to_geo(o, 0, -80)

test_that("an AirData export: feet to metres, millisecond time, no-fix rows dropped", {
  f <- .tmp_csv(c("time(millisecond),datetime(utc),latitude,longitude,height_above_takeoff(feet),speed(mph)",
                  sprintf("0,2027-02-10 14:03:22,%.8f,%.8f,0,0", g1[["lat"]], g1[["lon"]]),
                  "100,2027-02-10 14:03:22,0,0,3.2,0",
                  sprintf("2500,2027-02-10 14:03:24,%.8f,%.8f,98.4,11", g2[["lat"]], g2[["lon"]])))
  d <- read_flight_log(f, site_hurn, "OP1")
  expect_equal(attr(d, "format"), "airdata")
  expect_equal(nrow(d), 2)
  expect_equal(d$alt_m[2], 98.4 * 0.3048, tolerance = 1e-6)
  expect_equal(d$time[2] - d$time[1], 2.5)
  expect_equal(d$time[1], as.numeric(as.POSIXct("2027-02-10 14:03:22", tz = "UTC")))
  expect_equal(d$y, c(-150, -80), tolerance = 0.01)
  expect_true(any(grepl("feet", attr(d, "notes")))); expect_true(any(grepl("1 rows without a GPS fix", attr(d, "notes"))))
})

test_that("a DatCon / CsvView log: GPS time stamp plus offset, relative height", {
  f <- .tmp_csv(c("offsetTime,GPS:Lat,GPS:Long,GPS:heightMSL,General:relativeHeight,GPS:dateTimeStamp",
                  sprintf("12.0,%.8f,%.8f,60,0.1,2027-02-10T14:03:22Z", g1[["lat"]], g1[["lon"]]),
                  sprintf("14.5,%.8f,%.8f,90,30.2,2027-02-10T14:03:24Z", g2[["lat"]], g2[["lon"]])))
  d <- read_flight_log(f, site_hurn, "OP2")
  expect_equal(attr(d, "format"), "datcon")
  expect_equal(d$alt_m, c(0.1, 30.2))
  expect_equal(d$time[2] - d$time[1], 2.5)
})

test_that("a log with only height above sea level is made relative to take-off", {
  f <- .tmp_csv(c("offsetTime,GPS:Lat,GPS:Long,GPS:heightMSL,GPS:dateTimeStamp",
                  sprintf("0,%.8f,%.8f,61.5,2027-02-10T14:03:22Z", g1[["lat"]], g1[["lon"]]),
                  sprintf("2,%.8f,%.8f,91.5,2027-02-10T14:03:24Z", g2[["lat"]], g2[["lon"]])))
  d <- read_flight_log(f, site_hurn)
  expect_equal(d$alt_m, c(0, 30)); expect_true(any(grepl("sea level", attr(d, "notes"))))
})

test_that("Litchi and plain CSV, and a file that is not a flight log", {
  f <- .tmp_csv(c("latitude,longitude,altitude(m),datetime(utc)",
                  sprintf("%.8f,%.8f,12,2027-02-10 14:03:22", g1[["lat"]], g1[["lon"]])))
  expect_equal(attr(read_flight_log(f, site_hurn), "format"), "litchi")
  f2 <- .tmp_csv(c("time,lat,lon,alt", sprintf("2027-02-10T14:03:22.500Z,%.8f,%.8f,15", g1[["lat"]], g1[["lon"]])))
  d2 <- read_flight_log(f2, site_hurn); expect_equal(attr(d2, "format"), "plain"); expect_equal(d2$alt_m, 15)
  expect_error(read_flight_log(.tmp_csv(c("a,b", "1,2")), site_hurn), "Not a flight log")
})
