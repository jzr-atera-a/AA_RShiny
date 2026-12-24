# R/utils_geo.R
# Geometry in site-local metres (x east, y north) and conversions to
# latitude/longitude. Port of the Flutter app's lib/core/geo.dart, with the
# same constants, so positions agree between the phone and the console.
# Points are numeric vectors c(x, y); polygons are n x 2 matrices.

EARTH_RADIUS_M <- 6371008.8

deg2rad <- function(d) d * pi / 180
rad2deg <- function(r) r * 180 / pi

# Wraps an angle to (-180, 180].
wrap_deg <- function(a) {
  a <- a %% 360
  ifelse(a > 180, a - 360, a)
}

p2 <- function(x, y) c(x = as.numeric(x), y = as.numeric(y))

dist2 <- function(a, b) sqrt((a[[1]] - b[[1]])^2 + (a[[2]] - b[[2]])^2)

# Compass bearing (degrees clockwise from north) from a to b.
bearing_to <- function(a, b) (rad2deg(atan2(b[[1]] - a[[1]], b[[2]] - a[[2]])) + 360) %% 360

# Point d metres from p on bearing.
move_pt <- function(p, bearing_deg, d) {
  r <- deg2rad(bearing_deg)
  p2(p[[1]] + d * sin(r), p[[2]] + d * cos(r))
}

# Local frame: origin = list(lat, lon).
m_per_deg_lat <- function() deg2rad(1) * EARTH_RADIUS_M
m_per_deg_lon <- function(lat) deg2rad(1) * EARTH_RADIUS_M * cos(deg2rad(lat))

to_geo <- function(origin, x, y) {
  list(lat = origin$lat + y / m_per_deg_lat(), lon = origin$lon + x / m_per_deg_lon(origin$lat))
}

to_local <- function(origin, lat, lon) {
  p2((lon - origin$lon) * m_per_deg_lon(origin$lat), (lat - origin$lat) * m_per_deg_lat())
}

haversine_m <- function(lat1, lon1, lat2, lon2) {
  dlat <- deg2rad(lat2 - lat1)
  dlon <- deg2rad(lon2 - lon1)
  h <- sin(dlat / 2)^2 + cos(deg2rad(lat1)) * cos(deg2rad(lat2)) * sin(dlon / 2)^2
  2 * EARTH_RADIUS_M * asin(pmin(1, sqrt(h)))
}

initial_bearing <- function(lat1, lon1, lat2, lon2) {
  p1 <- deg2rad(lat1); p2_ <- deg2rad(lat2); dl <- deg2rad(lon2 - lon1)
  y <- sin(dl) * cos(p2_)
  x <- cos(p1) * sin(p2_) - sin(p1) * cos(p2_) * cos(dl)
  (rad2deg(atan2(y, x)) + 360) %% 360
}

compass_name <- function(deg) {
  names <- c("north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west")
  names[(round((deg %% 360) / 45) %% 8) + 1]
}

# Ray casting; poly is an n x 2 matrix (closed or open ring).
point_in_polygon <- function(p, poly) {
  n <- nrow(poly)
  inside <- FALSE
  j <- n
  for (i in seq_len(n)) {
    ax <- poly[i, 1]; ay <- poly[i, 2]; bx <- poly[j, 1]; by <- poly[j, 2]
    if (((ay > p[[2]]) != (by > p[[2]])) && (p[[1]] < (bx - ax) * (p[[2]] - ay) / (by - ay) + ax)) inside <- !inside
    j <- i
  }
  inside
}

# Fraction t along p1-p2 where it meets q1-q2, or NULL.
segment_intersection <- function(p1, p2_, q1, q2) {
  rx <- p2_[[1]] - p1[[1]]; ry <- p2_[[2]] - p1[[2]]
  sx <- q2[[1]] - q1[[1]]; sy <- q2[[2]] - q1[[2]]
  denom <- rx * sy - ry * sx
  if (abs(denom) < 1e-12) return(NULL)
  qpx <- q1[[1]] - p1[[1]]; qpy <- q1[[2]] - p1[[2]]
  t <- (qpx * sy - qpy * sx) / denom
  u <- (qpx * ry - qpy * rx) / denom
  if (t < 0 || t > 1 || u < 0 || u > 1) return(NULL)
  t
}

dist_to_segment <- function(p, a, b) {
  abx <- b[[1]] - a[[1]]; aby <- b[[2]] - a[[2]]
  len2 <- abx^2 + aby^2
  if (len2 == 0) return(dist2(p, a))
  t <- ((p[[1]] - a[[1]]) * abx + (p[[2]] - a[[2]]) * aby) / len2
  t <- max(0, min(1, t))
  dist2(p, c(a[[1]] + abx * t, a[[2]] + aby * t))
}

centroid <- function(m) p2(mean(m[, 1]), mean(m[, 2]))
