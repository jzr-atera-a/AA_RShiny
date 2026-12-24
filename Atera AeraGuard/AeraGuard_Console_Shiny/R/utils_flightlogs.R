# R/utils_flightlogs.R -- operator flight logs as ground truth (1.8.0)
# The drone operator flies their own DJI drones. Their logs reach us as CSV from:
#   airdata  AirData UAV export ("time(millisecond)", "datetime(utc)", "latitude", "longitude",
#            "height_above_takeoff(feet)" or "(meters)")
#   litchi   Litchi / similar ("latitude", "longitude", "altitude(m)" or "(feet)", "datetime(utc)")
#   datcon   DatCon / CsvView from a DJI .DAT ("offsetTime", "GPS:Lat", "GPS:Long", "GPS:dateTimeStamp",
#            "General:relativeHeight" or "GPS:heightMSL")
#   plain    our own format and the phone's / drone controller's (time, lat, lon, alt)
# Heights become metres above take-off; rows with no GPS fix (0, 0) are dropped; times are UTC seconds.

flight_log_format <- function(cols) {
  lc <- tolower(cols)
  if (any(lc == "gps:lat") || any(lc == "offsettime")) return("datcon")
  if (any(grepl("^height_above_takeoff", lc)) && any(lc == "time(millisecond)")) return("airdata")
  if (any(lc == "datetime(utc)") && any(grepl("^altitude\\(", lc))) return("litchi")
  if (any(lc %in% c("lat", "latitude")) && any(lc %in% c("lon", "lng", "longitude"))) return("plain")
  "unknown"
}

.col <- function(d, pats) {
  lc <- tolower(names(d))
  for (p in pats) { i <- which(grepl(p, lc)); if (length(i)) return(names(d)[i[1]]) }
  NA_character_
}

.feet <- function(name) !is.na(name) && grepl("feet|\\(ft\\)", tolower(name))

read_flight_log_any <- function(path, site, object_id = "flight") {
  d <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE)
  fmt <- flight_log_format(names(d))
  notes <- character()
  if (fmt == "unknown") stop("Not a flight log this console reads: needs latitude and longitude columns (AirData, Litchi, DatCon / CsvView or time, lat, lon, alt).")
  lat <- .col(d, c("^gps:lat$", "^latitude$", "^lat$")); lon <- .col(d, c("^gps:long$", "^longitude$", "^lon$", "^lng$"))
  la <- suppressWarnings(as.numeric(d[[lat]])); lo <- suppressWarnings(as.numeric(d[[lon]]))
  # time, UTC seconds
  tt <- switch(fmt,
    airdata = {
      base <- as.numeric(as.POSIXct(d[["datetime(utc)"]][1], tz = "UTC", tryFormats = c("%Y-%m-%d %H:%M:%OS", "%Y/%m/%d %H:%M:%OS", "%Y-%m-%dT%H:%M:%OS")))
      ms <- as.numeric(d[["time(millisecond)"]])
      base + (ms - ms[1]) / 1000
    },
    datcon = {
      ts <- .col(d, c("^gps:datetimestamp$")); off <- .col(d, c("^offsettime$"))
      if (is.na(ts)) stop("DatCon log without GPS:dateTimeStamp: export with GPS time so the flight can be matched to the tracks.")
      g <- as.numeric(vapply(d[[ts]], function(s) as.numeric(parse_time(s)), 0))
      if (!is.na(off)) { o <- as.numeric(d[[off]]); k <- which(!is.na(g))[1]; g <- g[k] + (o - o[k]) } else g
    },
    litchi = {
      ms <- .col(d, c("^time\\(millisecond\\)$"))
      base <- as.numeric(vapply(d[["datetime(utc)"]], function(s) as.numeric(as.POSIXct(s, tz = "UTC", tryFormats = c("%Y-%m-%d %H:%M:%OS", "%Y/%m/%d %H:%M:%OS", "%Y-%m-%dT%H:%M:%OS"))), 0))
      if (!is.na(ms)) { m <- as.numeric(d[[ms]]); base[1] + (m - m[1]) / 1000 } else base
    },
    plain = {
      tcol <- .col(d, c("^time$", "^timestamp$", "^datetime$", "^utc$"))
      if (is.na(tcol)) stop("The CSV needs a time column (ISO UTC)")
      as.numeric(vapply(d[[tcol]], function(s) as.numeric(parse_time(s)), 0))
    })
  # height above take-off, metres
  hcol <- switch(fmt,
    airdata = .col(d, c("^height_above_takeoff")),
    datcon = .col(d, c("^general:relativeheight$", "^osd:height", "^gps:heightmsl$")),
    litchi = .col(d, c("^altitude\\(")),
    plain = .col(d, c("^alt_m$", "^alt$", "^altitude$", "^height$")))
  h <- if (is.na(hcol)) rep(30, nrow(d)) else suppressWarnings(as.numeric(d[[hcol]]))
  if (is.na(hcol)) notes <- c(notes, "No height column: 30 m assumed.")
  if (.feet(hcol)) { h <- h * 0.3048; notes <- c(notes, sprintf("%s converted from feet.", hcol)) }
  if (!is.na(hcol) && grepl("msl", tolower(hcol))) {
    h <- h - h[which(!is.na(h))[1]]; notes <- c(notes, "Only height above sea level in the log: heights taken relative to the first fix (take-off).")
  }
  ok <- !is.na(la) & !is.na(lo) & !(abs(la) < 1e-6 & abs(lo) < 1e-6) & !is.na(tt)
  if (sum(!ok)) notes <- c(notes, sprintf("%d rows without a GPS fix or time dropped.", sum(!ok)))
  if (!any(ok)) stop("No row with a GPS fix and a time")
  la <- la[ok]; lo <- lo[ok]; tt <- tt[ok]; h <- h[ok]
  loc <- t(vapply(seq_along(la), function(i) to_local(site$origin, la[i], lo[i]), c(x = 0, y = 0)))
  far <- max(sqrt(loc[, 1]^2 + loc[, 2]^2))
  if (far > 5000) notes <- c(notes, sprintf("The flight is %.0f km from the site: is the site right?", far / 1000))
  out <- data.frame(object_id = object_id, time = tt, x = loc[, 1], y = loc[, 2], alt_m = h)
  attr(out, "format") <- fmt; attr(out, "notes") <- notes
  out
}
