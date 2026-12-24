# R/utils_jetson.R
# The console and the AeraGuard Jetson node (aeraguard_jetson, Nano now, Orin later) on the same Wi-Fi.
# The node is the site hub: the live feed (wss /live) is handled by HubState as for any hub; this file adds
#  - HTTPS calls to the node with the same pin as the live feed: curl checks the certificate's public key
#    (pinnedpublickey), so the Jetson's self-signed certificate is accepted only if it is the pinned one;
#  - discovery on the Wi-Fi (python_backend/jetson_discover.py: UDP beacon + port scan, never sends the token);
#  - the node's /health, /api/metrics, /api/site, /api/sapient, camera stills and evidence crops;
#  - the 3D scene of the prison (walls, wings, yards, cameras with their fields of view, the acoustic array,
#    live tracks, trails, detection rays, drop zones) drawn with plotly from the live feed.

JETSON_PORT <- 8444L
JETSON_DISCOVER_SCRIPT <- normalizePath(file.path("python_backend", "jetson_discover.py"), mustWork = FALSE)   # fixed when sourced
JETSON_BEACON_PORT <- 8445L
.jetson_env <- new.env()

jetson_live_url <- function(host, port = JETSON_PORT, tls = TRUE) sprintf("%s://%s:%d/live", if (tls) "wss" else "ws", host, as.integer(port))

jetson_base_url <- function(hub_url) {
  u <- sub("/live/?$", "", hub_url %||% "")
  sub("^ws://", "http://", sub("^wss://", "https://", u))
}

# httr config that pins the hub certificate's public key (same pin as the live feed: hub_cert_sha256 or hub_cert_pem).
jetson_curl_config <- function(settings) {
  base <- jetson_base_url(settings$hub_url)
  if (startsWith(base, "http://")) return(httr::config())
  pin <- hub_pin(settings)
  if (!nzchar(pin)) return(httr::config())          # normal CA verification (fails for a self-signed certificate)
  key <- paste(base, pin)
  hit <- .jetson_env$pins[[key]]
  if (!is.null(hit)) return(hit)
  u <- httr::parse_url(base)
  ch <- openssl::download_ssl_cert(u$hostname, as.integer(u$port %||% 443))
  leaf <- ch[[1]]
  fp <- norm_fp(as.character(openssl::sha256(leaf)))
  if (!identical(fp, pin)) stop("The Jetson's certificate does not match the pinned one: link refused (got ", fp, ")")
  spki <- openssl::base64_encode(openssl::sha256(openssl::write_der(leaf$pubkey)))
  cfg <- httr::config(ssl_verifypeer = 0L, ssl_verifyhost = 0L, pinnedpublickey = paste0("sha256//", spki))
  if (is.null(.jetson_env$pins)) .jetson_env$pins <- list()
  .jetson_env$pins[[key]] <- cfg
  cfg
}

jetson_forget_pins <- function() .jetson_env$pins <- list()

# GET from the node. type: "json" (parsed list), "raw" (bytes). Short-lived cache so several tabs share one call.
jetson_get <- function(settings, path, type = c("json", "raw"), timeout = 5, cache_s = 0) {
  type <- match.arg(type)
  url <- paste0(jetson_base_url(settings$hub_url), path)
  ck <- paste(type, url)
  if (cache_s > 0) {
    hit <- .jetson_env$cache[[ck]]
    if (!is.null(hit) && as.numeric(Sys.time()) - hit$at < cache_s) return(hit$value)
  }
  r <- httr::GET(url, httr::add_headers(`X-Atera-Token` = settings$hub_token %||% ""), jetson_curl_config(settings),
                 httr::timeout(timeout))
  code <- httr::status_code(r)
  if (code == 401) stop("The Jetson refused the token (HTTP 401): check the hub token")
  if (code != 200) stop(sprintf("HTTP %d from %s", code, path))
  b <- httr::content(r, as = "raw")
  v <- if (type == "json") jsonlite::fromJSON(rawToChar(b), simplifyVector = FALSE) else b
  if (cache_s > 0) {
    if (is.null(.jetson_env$cache)) .jetson_env$cache <- list()
    .jetson_env$cache[[ck]] <- list(at = as.numeric(Sys.time()), value = v)
  }
  v
}

jetson_try <- function(settings, path, type = "json", cache_s = 2) {
  tryCatch(list(ok = TRUE, value = jetson_get(settings, path, type, cache_s = cache_s)),
           error = function(e) list(ok = FALSE, error = conditionMessage(e)))
}

# Is the console's live feed connected to an AeraGuard Jetson node? (The phone's hub has no /api/metrics.)
jetson_connected <- function(hub) identical(hub$mode, "live") && identical(hub$link, "up")

# ---- discovery on the Wi-Fi --------------------------------------------------------------------

jetson_discover <- function(cfg = NULL, port = JETSON_PORT, seconds = 4, hosts = NULL, subnet = NULL) {
  script <- JETSON_DISCOVER_SCRIPT
  py <- tryCatch(ai_python(cfg), error = function(e) "")
  if (!nzchar(py)) { py <- unname(Sys.which("python3")); if (.is_store_alias(py)) py <- "" }
  if (!nzchar(py)) return(list(ok = FALSE, error = "Python not found: set ai.python_path or AERAGUARD_PYTHON", nodes = list()))
  args <- c(script, "--port", port, "--seconds", seconds)
  if (length(hosts) && any(nzchar(hosts))) args <- c(args, "--hosts", paste(hosts[nzchar(hosts)], collapse = ","))
  if (length(subnet) && nzchar(subnet)) args <- c(args, "--subnet", subnet)
  out <- tryCatch(suppressWarnings(system2(py, args, stdout = TRUE, stderr = FALSE, timeout = seconds + 30)),
                  error = function(e) structure(character(), err = conditionMessage(e)))
  j <- tryCatch(jsonlite::fromJSON(paste(utils::tail(out, 1), collapse = ""), simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(j)) return(list(ok = FALSE, error = "Discovery did not run (see the Debug Console)", nodes = list()))
  c(list(ok = TRUE), j)
}

jetson_nodes_df <- function(d) {
  n <- d$nodes %||% list()
  if (!length(n)) return(data.frame(Address = character(), Name = character(), Board = character(), Site = character(),
                                    Version = character(), Mode = character(), `Found by` = character(), AeraGuard = character(),
                                    Certificate = character(), check.names = FALSE))
  do.call(rbind, lapply(n, function(x) data.frame(
    Address = sprintf("%s:%s", x$ip, x$port), Name = x$beacon$name %||% "-", Board = x$beacon$board %||% "-",
    Site = x$beacon$site %||% "-", Version = x$beacon$version %||% "-", Mode = x$beacon$mode %||% "-",
    `Found by` = x$found_by %||% "-", AeraGuard = if (isTRUE(x$aeraguard)) "Yes" else "No",
    Certificate = if (is.null(x$cert_sha256)) "-" else fp_short(x$cert_sha256),
    check.names = FALSE, stringsAsFactors = FALSE)))
}

fp_short <- function(fp) if (is.null(fp) || !nzchar(fp)) "-" else paste(substring(fp, seq(1, 15, 4), seq(4, 16, 4)), collapse = ":") |> paste0(" ...")

fp_groups <- function(fp) if (is.null(fp) || !nzchar(fp)) "" else paste(substring(fp, seq(1, nchar(fp), 4), pmin(nchar(fp), seq(4, nchar(fp), 4))), collapse = " ")

# Fingerprint and unauthenticated health of an address (no token sent).
jetson_probe <- function(host, port = JETSON_PORT) {
  url <- jetson_live_url(host, port, TRUE)
  cert <- hub_cert_check(url, "")
  h <- tryCatch(httr::GET(sprintf("https://%s:%d/health", host, as.integer(port)), httr::timeout(4),
                          httr::config(ssl_verifypeer = 0L, ssl_verifyhost = 0L)), error = function(e) e)
  code <- if (inherits(h, "error")) NA_integer_ else httr::status_code(h)
  body <- if (inherits(h, "error")) "" else tryCatch(httr::content(h, as = "text", encoding = "UTF-8"), error = function(e) "")
  list(url = url, cert = cert, health_code = code, aeraguard = isTRUE(code == 401 && grepl("X-Atera-Token", body)),
       error = if (inherits(h, "error")) conditionMessage(h) else NULL)
}

# ---- site geometry: the Jetson's copy against the console's ------------------------------------

jetson_site_diff <- function(console_site, jetson_site_json) {
  js <- tryCatch(parse_site(jetson_site_json), error = function(e) NULL)
  if (is.null(js)) return(list(ok = FALSE, rows = NULL, message = "The Jetson sent no readable site file"))
  rows <- list()
  add <- function(item, console, jetson, ok) rows[[length(rows) + 1]] <<- data.frame(Item = item, Console = console, Jetson = jetson,
                                                                                     Match = if (ok) "Yes" else "NO", stringsAsFactors = FALSE)
  add("Site", console_site$id, js$id, identical(console_site$id, js$id))
  d_origin <- haversine_m(console_site$origin$lat, console_site$origin$lon, js$origin$lat, js$origin$lon)
  add("Origin", sprintf("%.6f, %.6f", console_site$origin$lat, console_site$origin$lon), sprintf("%.6f, %.6f", js$origin$lat, js$origin$lon), d_origin < 1)
  cs <- console_site$sensors; jsn <- js$sensors
  for (id in union(cs$id, jsn$id)) {
    a <- cs[cs$id == id, ]; b <- jsn[jsn$id == id, ]
    if (!nrow(a) || !nrow(b)) { add(paste("Sensor", id), if (nrow(a)) "present" else "missing", if (nrow(b)) "present" else "missing", FALSE); next }
    dpos <- sqrt((a$x - b$x)^2 + (a$y - b$y)^2)
    dh <- abs(wrap_deg(a$heading_deg - b$heading_deg))
    add(paste("Sensor", id), sprintf("%.0f E %.0f N, %.0f m high, heading %.0f, fov %.0f", a$x, a$y, a$height_m, a$heading_deg, a$fov_deg),
        sprintf("%.0f E %.0f N, %.0f m high, heading %.0f, fov %.0f", b$x, b$y, b$height_m, b$heading_deg, b$fov_deg),
        dpos < 0.5 && dh < 1 && abs(a$fov_deg - b$fov_deg) < 1 && abs(a$height_m - b$height_m) < 0.5)
  }
  add("Walls", sprintf("%d, %d corners", length(console_site$walls), nrow(console_site$walls[[1]]$pts)),
      sprintf("%d, %d corners", length(js$walls), nrow(js$walls[[1]]$pts)),
      length(console_site$walls) == length(js$walls) && isTRUE(all.equal(console_site$walls[[1]]$pts, js$walls[[1]]$pts, tolerance = 1e-3)))
  df <- do.call(rbind, rows)
  list(ok = all(df$Match == "Yes"), rows = df, site = js,
       message = if (all(df$Match == "Yes")) "The Jetson uses the same site geometry as the console." else
         "The Jetson's site file differs: its wall crossings, bearings and positions are computed with its own copy. Copy the console's site file to the Jetson (sites/) or use the Jetson's sensor layout here.")
}

# ---- 3D scene of the prison ---------------------------------------------------------------------

CLASS_TONE <- c(multirotor = "#C0392B", drone = "#C0392B", fixed_wing = "#E67E22", bird = "#1E9E62", aircraft = "#2E86C1",
                person = "#8E44AD", unknown = "#7F8C8D")
class_tone <- function(cls) { v <- CLASS_TONE[as.character(cls)]; v[is.na(v)] <- CLASS_TONE[["unknown"]]; unname(v) }

.mesh_add <- function(acc, xs, ys, zs, faces) {
  n0 <- length(acc$x)
  acc$x <- c(acc$x, xs); acc$y <- c(acc$y, ys); acc$z <- c(acc$z, zs)
  acc$i <- c(acc$i, faces[, 1] + n0); acc$j <- c(acc$j, faces[, 2] + n0); acc$k <- c(acc$k, faces[, 3] + n0)
  acc
}

# Vertical walls of a ring (closed polygon) as quads, z0..z1.
.mesh_ring_walls <- function(acc, pts, z0, z1) {
  for (k in seq_len(nrow(pts) - 1)) {
    a <- pts[k, ]; b <- pts[k + 1, ]
    acc <- .mesh_add(acc, c(a[1], b[1], b[1], a[1]), c(a[2], b[2], b[2], a[2]), c(z0, z0, z1, z1),
                     rbind(c(0, 1, 2), c(0, 2, 3)))
  }
  acc
}

# Flat polygon (fan from the centroid; site areas are convex or nearly so) at height z.
.mesh_cap <- function(acc, pts, z) {
  p <- pts[-nrow(pts), , drop = FALSE]
  c0 <- colMeans(p); n <- nrow(p)
  xs <- c(c0[1], p[, 1]); ys <- c(c0[2], p[, 2]); zs <- rep(z, n + 1)
  faces <- t(vapply(seq_len(n), function(k) c(0, k, if (k == n) 1 else k + 1), numeric(3)))
  .mesh_add(acc, xs, ys, zs, faces)
}

.empty_mesh <- function() list(x = numeric(), y = numeric(), z = numeric(), i = integer(), j = integer(), k = integer())

# Lines as one scatter3d trace: list of segments (each a 2-or-more row matrix x,y,z), separated by NA.
.lines3d <- function(segs) {
  if (!length(segs)) return(NULL)
  m <- do.call(rbind, lapply(segs, function(s) rbind(s, c(NA, NA, NA))))
  list(x = m[, 1], y = m[, 2], z = m[, 3])
}

camera_vfov <- function(hfov_deg, aspect = 16 / 9) 2 * rad2deg(atan(tan(deg2rad(hfov_deg) / 2) / aspect))

dir3 <- function(az_deg, el_deg) c(sin(deg2rad(az_deg)) * cos(deg2rad(el_deg)), cos(deg2rad(az_deg)) * cos(deg2rad(el_deg)), sin(deg2rad(el_deg)))

# Builds the plotly 3D figure. tracks: hub snapshot tracks (lat/lon); history: hub$history (local x,y);
# detections: recent hub detections; opts: list(extent = "prison"|"zone", fov, rays, trails, trail_s, wing_h, tilt).
jetson_scene_3d <- function(site, tracks = NULL, history = NULL, detections = NULL, zones = NULL, alerts = NULL,
                            opts = list(), now = Sys.time()) {
  o <- utils::modifyList(list(extent = "prison", fov = TRUE, rays = TRUE, trails = TRUE, trail_s = 60, wing_h = 12,
                              tilt = 10, camera = "3d", labels = TRUE), Filter(Negate(is.null), opts))
  ring <- site_perimeter(site)
  span <- max(abs(ring)) + 60
  far <- 0
  if (!is.null(tracks) && nrow(tracks)) far <- max(vapply(seq_len(nrow(tracks)), function(i) max(abs(to_local(site$origin, tracks$lat[i], tracks$lon[i]) - unlist(site$centre))), 0)) + 30
  R <- if (identical(o$extent, "zone")) site$zone_m + 20 else min(site$zone_m + 20, max(span, 150, far))
  fig <- plotly::plot_ly()
  # ground and restricted zone
  g <- .mesh_cap(.empty_mesh(), rbind(c(-R, -R), c(R, -R), c(R, R), c(-R, R), c(-R, -R)), 0)
  fig <- plotly::add_trace(fig, type = "mesh3d", x = g$x, y = g$y, z = g$z, i = g$i, j = g$j, k = g$k, facecolor = rep("#DCE5D2", length(g$i)),
                           opacity = 1, hoverinfo = "skip", name = "Ground", showlegend = FALSE, flatshading = TRUE)
  th <- seq(0, 2 * pi, length.out = 121)
  zr <- site$zone_m
  fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = site$centre[[1]] + zr * sin(th), y = site$centre[[2]] + zr * cos(th),
                           z = rep(0.2, length(th)), line = list(color = "#B0457B", width = 2, dash = "dash"),
                           name = sprintf("Restricted zone %.0f m", zr), hoverinfo = "name")
  # yards (flat) and wings (blocks)
  yard <- .empty_mesh()
  for (a in site$yards) yard <- .mesh_cap(yard, a$pts, 0.3)
  if (length(yard$x)) fig <- plotly::add_trace(fig, type = "mesh3d", x = yard$x, y = yard$y, z = yard$z, i = yard$i, j = yard$j, k = yard$k, facecolor = rep("#E9D8A6", length(yard$i)), opacity = 1, name = "Yards", hoverinfo = "name", flatshading = TRUE)
  wing <- .empty_mesh()
  for (a in site$wings) { wing <- .mesh_ring_walls(wing, a$pts, 0, o$wing_h); wing <- .mesh_cap(wing, a$pts, o$wing_h) }
  if (length(wing$x)) fig <- plotly::add_trace(fig, type = "mesh3d", x = wing$x, y = wing$y, z = wing$z, i = wing$i, j = wing$j, k = wing$k, facecolor = rep("#A9746E", length(wing$i)), opacity = 0.95, name = sprintf("Wings (%g m, assumed)", o$wing_h),
                                               hoverinfo = "name", flatshading = TRUE)
  # 1.9.1: the prison's other buildings and the inner fence from the site's layout (simulated for the test site)
  bld <- .empty_mesh(); pave <- .empty_mesh(); fen <- .empty_mesh()
  for (f in site$features %||% list()) {
    if (f$kind %in% c("building", "gate") && !isTRUE(f$line)) {
      h <- if (is.na(f$height_m)) 7 else f$height_m
      bld <- .mesh_ring_walls(bld, f$pts, 0, h); bld <- .mesh_cap(bld, f$pts, h)
    } else if (f$kind %in% c("parking", "sports") && !isTRUE(f$line)) {
      pave <- .mesh_cap(pave, f$pts, 0.15)
    } else if (identical(f$kind, "fence")) {
      fen <- .mesh_ring_walls(fen, f$pts, 0, if (is.na(f$height_m)) 4 else f$height_m)
    }
  }
  if (length(bld$x)) fig <- plotly::add_trace(fig, type = "mesh3d", x = bld$x, y = bld$y, z = bld$z, i = bld$i, j = bld$j, k = bld$k,
                                              facecolor = rep("#9AA7B3", length(bld$i)), opacity = 0.95, name = "Other buildings (layout)", hoverinfo = "name", flatshading = TRUE)
  if (length(pave$x)) fig <- plotly::add_trace(fig, type = "mesh3d", x = pave$x, y = pave$y, z = pave$z, i = pave$i, j = pave$j, k = pave$k,
                                               facecolor = rep("#C9D1C3", length(pave$i)), opacity = 1, name = "Car park and pitch", hoverinfo = "name", flatshading = TRUE)
  if (length(fen$x)) fig <- plotly::add_trace(fig, type = "mesh3d", x = fen$x, y = fen$y, z = fen$z, i = fen$i, j = fen$j, k = fen$k,
                                              facecolor = rep("#E2862B", length(fen$i)), opacity = 0.35, name = "Inner fence", hoverinfo = "name", flatshading = TRUE)
  wall <- .empty_mesh()
  for (w in site$walls) wall <- .mesh_ring_walls(wall, w$pts, 0, w$height_m)
  fig <- plotly::add_trace(fig, type = "mesh3d", x = wall$x, y = wall$y, z = wall$z, i = wall$i, j = wall$j, k = wall$k, facecolor = rep("#6B7B8C", length(wall$i)), opacity = 0.9, name = sprintf("Perimeter wall (%.1f m)", site$walls[[1]]$height_m),
                           hoverinfo = "name", flatshading = TRUE)
  if (isTRUE(o$labels)) {
    ar <- c(site$wings, site$yards)
    if (length(ar)) fig <- plotly::add_trace(fig, type = "scatter3d", mode = "text", x = vapply(ar, function(a) a$centre[[1]], 0),
                                             y = vapply(ar, function(a) a$centre[[2]], 0),
                                             z = vapply(ar, function(a) if (startsWith(a$id, "yard")) 2 else o$wing_h + 3, 0),
                                             text = vapply(ar, `[[`, "", "name"), textfont = list(size = 11, color = "#33414E"),
                                             hoverinfo = "skip", showlegend = FALSE)
  }
  # sensors: masts, markers, fields of view
  ss <- site$sensors
  if (nrow(ss)) {
    masts <- lapply(seq_len(nrow(ss)), function(i) rbind(c(ss$x[i], ss$y[i], 0), c(ss$x[i], ss$y[i], ss$height_m[i])))
    l <- .lines3d(masts)
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = l$x, y = l$y, z = l$z, line = list(color = "#2C3E50", width = 4),
                             hoverinfo = "skip", showlegend = FALSE)
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = if (isTRUE(o$labels)) "markers+text" else "markers",
                             x = ss$x, y = ss$y, z = ss$height_m, text = ss$id, textposition = "top center",
                             marker = list(size = 5, color = ifelse(ss$type == "camera", "#1F618D", "#117A65"), symbol = ifelse(ss$type == "camera", "square", "diamond")),
                             hovertext = sprintf("%s (%s)<br>%.0f m high, heading %.0f, fov %.0f, range %.0f m", ss$name, ss$type, ss$height_m, ss$heading_deg, ss$fov_deg, ss$range_m),
                             hoverinfo = "text", name = "Sensors")
    if (isTRUE(o$fov)) {
      segs <- list()
      for (i in which(ss$type == "camera")) {
        s <- ss[i, ]; p0 <- c(s$x, s$y, s$height_m); r <- s$range_m
        vf <- camera_vfov(s$fov_deg)
        corners <- lapply(list(c(-1, -1), c(1, -1), c(1, 1), c(-1, 1)), function(k) {
          v <- dir3(s$heading_deg + k[1] * s$fov_deg / 2, o$tilt + k[2] * vf / 2); p <- p0 + r * v; p[3] <- max(0, p[3]); p })
        for (cn in corners) segs[[length(segs) + 1]] <- rbind(p0, cn)
        segs[[length(segs) + 1]] <- do.call(rbind, c(corners, corners[1]))
        arc <- t(vapply(seq(-s$fov_deg / 2, s$fov_deg / 2, length.out = 25), function(a) c(s$x + r * sin(deg2rad(s$heading_deg + a)), s$y + r * cos(deg2rad(s$heading_deg + a)), 0.4), numeric(3)))
        segs[[length(segs) + 1]] <- rbind(c(s$x, s$y, 0.4), arc, c(s$x, s$y, 0.4))
      }
      for (i in which(ss$type != "camera")) {
        s <- ss[i, ]
        segs[[length(segs) + 1]] <- cbind(s$x + s$range_m * sin(th), s$y + s$range_m * cos(th), 0.4)
      }
      l <- .lines3d(segs)
      if (!is.null(l)) fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = l$x, y = l$y, z = l$z,
                                                line = list(color = "rgba(31,97,141,0.45)", width = 2), name = "Fields of view", hoverinfo = "name")
    }
  }
  # detection rays (last 3 s): bearing and elevation from the sensor that made them
  if (isTRUE(o$rays) && !is.null(detections) && nrow(detections) && nrow(ss)) {
    d <- detections[!is.na(detections$time) & as.numeric(difftime(now, detections$time, units = "secs")) <= 3, , drop = FALSE]
    d <- do.call(rbind, lapply(split(d, d$sensor), function(z) utils::tail(z[order(z$time), , drop = FALSE], 6)))
    if (is.null(d)) d <- detections[0, ]
    if (nrow(d)) {
      segs <- list(); cols <- character()
      for (i in seq_len(nrow(d))) {
        s <- ss[ss$id == d$sensor[i], ]
        if (!nrow(s)) next
        p0 <- c(s$x, s$y, s$height_m); p1 <- p0 + s$range_m * dir3(d$bearing_deg[i], d$elevation_deg[i]); p1[3] <- max(0, p1[3])
        segs[[length(segs) + 1]] <- rbind(p0, p1)
      }
      l <- .lines3d(segs)
      if (!is.null(l)) fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = l$x, y = l$y, z = l$z,
                                                line = list(color = "rgba(214,137,16,0.8)", width = 3), name = "Detection rays (3 s)", hoverinfo = "name")
    }
  }
  # trails
  if (isTRUE(o$trails) && !is.null(history) && nrow(history)) {
    h <- history[history$time >= as.numeric(now) - o$trail_s, , drop = FALSE]
    for (cl in unique(h$cls)) {
      hh <- h[h$cls == cl, , drop = FALSE]
      segs <- lapply(split(hh, hh$track_id), function(z) { z <- z[order(z$time), ]; cbind(z$x, z$y, z$alt_m) })
      segs <- segs[vapply(segs, nrow, 0L) > 1]
      l <- .lines3d(segs)
      if (!is.null(l)) fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = l$x, y = l$y, z = l$z,
                                                line = list(color = class_tone(cl), width = 3), opacity = 0.6,
                                                name = paste("Trail:", cl), hoverinfo = "name")
    }
  }
  # drop zones
  if (!is.null(zones) && nrow(zones)) {
    segs <- lapply(seq_len(nrow(zones)), function(i) { p <- to_local(site$origin, zones$lat[i], zones$lon[i])
      cbind(p[[1]] + zones$radius_m[i] * sin(th), p[[2]] + zones$radius_m[i] * cos(th), 0.6) })
    l <- .lines3d(segs)
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = l$x, y = l$y, z = l$z, line = list(color = "#C0392B", width = 5),
                             name = "Predicted drop zones", hoverinfo = "name")
  }
  # live tracks
  if (!is.null(tracks) && nrow(tracks)) {
    loc <- t(vapply(seq_len(nrow(tracks)), function(i) to_local(site$origin, tracks$lat[i], tracks$lon[i]), c(x = 0, y = 0)))
    drops <- .lines3d(lapply(seq_len(nrow(tracks)), function(i) rbind(c(loc[i, 1], loc[i, 2], 0), c(loc[i, 1], loc[i, 2], tracks$alt_m[i]))))
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = drops$x, y = drops$y, z = drops$z,
                             line = list(color = "rgba(80,80,80,0.5)", width = 1, dash = "dot"), hoverinfo = "skip", showlegend = FALSE)
    vel <- .lines3d(lapply(seq_len(nrow(tracks)), function(i) {
      d <- 3 * tracks$speed_ms[i]
      rbind(c(loc[i, 1], loc[i, 2], tracks$alt_m[i]), c(loc[i, 1] + d * sin(deg2rad(tracks$heading_deg[i])), loc[i, 2] + d * cos(deg2rad(tracks$heading_deg[i])), tracks$alt_m[i])) }))
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = "lines", x = vel$x, y = vel$y, z = vel$z,
                             line = list(color = "#111111", width = 4), name = "Next 3 s", hoverinfo = "name")
    inside <- vapply(seq_len(nrow(tracks)), function(i) inside_perimeter(site, loc[i, ]), TRUE)
    lab <- sprintf("%s %s %.0f%%", tracks$id, tracks$cls, 100 * tracks$confidence)
    hov <- sprintf("<b>%s</b> %s (%.0f%%)<br>%.0f m high, %.1f m/s, heading %.0f<br>%.0f E, %.0f N%s<br>sources: %s%s",
                   tracks$id, tracks$cls, 100 * tracks$confidence, tracks$alt_m, tracks$speed_ms, tracks$heading_deg, loc[, 1], loc[, 2],
                   ifelse(inside, " <b>INSIDE THE WALL</b>", ""), tracks$sources,
                   ifelse(is.na(tracks$heading_to), "", paste0("<br>heading for ", tracks$heading_to)))
    fig <- plotly::add_trace(fig, type = "scatter3d", mode = if (isTRUE(o$labels)) "markers+text" else "markers",
                             x = loc[, 1], y = loc[, 2], z = tracks$alt_m, text = lab, textposition = "top center",
                             textfont = list(color = class_tone(tracks$cls), size = 12),
                             marker = list(size = ifelse(tracks$cls %in% c("multirotor", "drone", "fixed_wing"), 8, 5), color = class_tone(tracks$cls),
                                           line = list(color = ifelse(inside, "#000000", "#FFFFFF"), width = 2)),
                             hovertext = hov, hoverinfo = "text", name = "Live tracks")
  }
  eye <- switch(o$camera, top = list(x = 0, y = 0.01, z = 1.6), south = list(x = 0, y = -1.5, z = 0.45), list(x = -1.0, y = -1.0, z = 0.65))
  zmax <- max(80, if (!is.null(tracks) && nrow(tracks)) max(tracks$alt_m, na.rm = TRUE) + 20 else 0)
  plotly::layout(fig, uirevision = paste("jetson", o$camera, o$extent), showlegend = TRUE,
                 legend = list(orientation = "h", y = -0.02, font = list(size = 10)), margin = list(l = 0, r = 0, t = 10, b = 0),
                 scene = list(aspectmode = "manual", aspectratio = list(x = 1, y = 1, z = min(0.6, zmax / (2 * R) * 1.6)),
                              xaxis = list(title = "East (m)", range = c(site$centre[[1]] - R, site$centre[[1]] + R)),
                              yaxis = list(title = "North (m)", range = c(site$centre[[2]] - R, site$centre[[2]] + R)),
                              zaxis = list(title = "Height (m)", range = c(0, zmax)), camera = list(eye = eye)))
}

# ---- objectives (Innovate UK application, main success criteria and design targets) -------------

JETSON_OBJECTIVES <- data.frame(
  id = c("multi", "alert_time", "telemetry", "logged", "sapient", "secure", "two_sensor", "false_alarms", "uptime", "install"),
  objective = c("Two or more drones tracked at the same time", "Perimeter crossing to staff alert",
                "Edge tracking on the Jetson with sub-200 ms telemetry", "Every detection logged with time, track and image",
                "SAPIENT messages pass the Dstl harness", "Secure, authenticated data link",
                "Two-sensor confirmation before high-priority alerts", "Few false alarms (birds and clutter)",
                "Runs 24/7, tracks open and close automatically", "Install and alerting at the test range in 1 day"),
  target = c("2 or more", "under 2 s", "under 200 ms", "100%", "Pass", "TLS, pinned certificate, token", "high-priority alerts confirmed by 2 sensors",
             "below target (set with QinetiQ)", "all sensors healthy (our aim: 99%)", "1 day"),
  source = c("Q7 main success criteria", "Q7 main success criteria", "Q12 / Q10 (edge tracking and secure telemetry)", "Q7 main success criteria",
             "Q7 main success criteria", "Q10 (cyber-secure design)", "Q7 design targets", "Q7 design targets / M3 success criteria",
             "Q7 design targets", "Q7 main success criteria"),
  stringsAsFactors = FALSE)

.pct <- function(v) if (is.null(v) || is.na(v)) "-" else sprintf("%.0f%%", 100 * v)
.med <- function(v) if (length(v)) stats::median(v, na.rm = TRUE) else NA_real_
.p95 <- function(v) if (length(v)) as.numeric(stats::quantile(v, 0.95, na.rm = TRUE)) else NA_real_

# Scorecard from the node's /api/metrics, its /api/sapient, the hub link and the console's own timing.
jetson_scorecard <- function(metrics, sapient, hub, settings) {
  st <- function(ok, measured, how, watch = FALSE) list(status = if (is.na(ok)) "not yet" else if (isTRUE(ok)) "pass" else if (watch) "watch" else "fail",
                                                        measured = measured, how = how)
  m <- metrics %||% list(); tm <- hub$timing %||% list()
  res <- list()
  mx <- m$tracking$max_drone_tracks_at_once
  res$multi <- st(if (is.null(mx)) NA else if (mx >= 2) TRUE else if (mx == 0) NA else FALSE,
                  if (is.null(mx)) "-" else sprintf("%d at once (now %d)", mx, m$tracking$drone_tracks_now %||% 0L),
                  "Most confirmed drone tracks the Jetson held at the same time this session", watch = TRUE)
  ca <- m$alerts$crossing_to_alert_s_max
  recv <- NA_real_
  if (nrow(hub$alerts %||% data.frame())) {
    # only alerts that arrived live: on connecting, the hub re-sends its earlier alerts, which must not be timed
    ids <- intersect(hub$alerts$id, names(tm$alert_recv %||% list()))
    ids <- Filter(function(i) tm$alert_recv[[i]] - as.numeric(hub$alerts$sent_at[hub$alerts$id == i][1]) < 30, ids)
    if (length(ids)) recv <- max(vapply(ids, function(i) tm$alert_recv[[i]] - as.numeric(hub$alerts$crossed_at[hub$alerts$id == i][1]), 0), na.rm = TRUE)
  }
  pred <- m$alerts$predicted %||% 0
  res$alert_time <- st(if (is.null(ca) && is.na(recv)) NA else max(c(ca, recv), na.rm = TRUE) < 2,
                       if (is.null(ca) && is.na(recv)) (if (pred > 0) sprintf("%d predicted alerts (raised before the crossing)", pred) else "no crossing yet") else
                         sprintf("worst %.2f s at the Jetson; %s to this console", ca %||% NA, if (is.na(recv)) "-" else sprintf("%.2f s", recv)),
                       "Crossing measurement time to alert sent (Jetson), and to alert received here (clock offset from ping)")
  p95 <- m$telemetry$capture_to_publish_ms_p95
  net <- if (length(tm$rtt_ms)) .med(tm$rtt_ms) / 2 else NA_real_
  e2e <- if (is.null(p95)) NA_real_ else p95 + (if (is.na(net)) 0 else net)
  res$telemetry <- st(if (is.na(e2e)) NA else e2e < 200,
                      if (is.na(e2e)) "-" else sprintf("%.0f ms (Jetson p95 %.0f ms + network %s)", e2e, p95, if (is.na(net)) "?" else sprintf("%.0f ms", net)),
                      "Frame capture to hub publish on the Jetson (95th percentile) plus half the ping round trip", watch = TRUE)
  ev <- m$evidence
  na <- m$alerts$count %||% 0
  share_img <- if (!is.null(ev) && (ev$recent %||% 0) > 0) ev$recent_with_image / ev$recent else NA
  share_alert <- if (na > 0) min(1, (ev$alerts_with_evidence %||% 0) / na) else NA
  chain <- verify_received_chain(hub$evidence %||% list())
  res$logged <- st(if (is.na(share_img) && is.na(share_alert)) NA else isTRUE((is.na(share_img) || share_img >= 1) && (is.na(share_alert) || share_alert >= 1) && chain$ok),
                   sprintf("%s of items with an image; %s of alerts with evidence; %s", .pct(share_img), .pct(share_alert),
                           if (!chain$checked) "no items received by this console yet" else if (chain$ok) sprintf("chain verified here (%d items)", chain$checked) else "chain BROKEN"),
                   "Evidence items the Jetson logged (hash chain checked here)")
  sp <- sapient %||% list()
  if (length(sp)) {
    reg <- all(vapply(sp, function(s) isTRUE(s$registered), TRUE)); bad <- sum(vapply(sp, function(s) as.numeric(s$invalid_not_sent %||% 0), 0))
    res$sapient <- st(reg && bad == 0, sprintf("%d/%d sensors registered, %d invalid messages", sum(vapply(sp, function(s) isTRUE(s$registered), TRUE)), length(sp), bad),
                      "Live links from the Jetson (every message checked against the harness rules before sending); the real Dstl harness run is M1 > SAPIENT check", watch = TRUE)
  } else res$sapient <- st(NA, "SAPIENT off on the Jetson", "Enable sapient: in the Jetson's config/node.yaml")
  tls <- startsWith(settings$hub_url %||% "", "wss://"); pin <- nzchar(hub_pin(settings)); up <- identical(hub$link, "up")
  res$secure <- st(tls && pin && up, sprintf("%s, %s, %s", if (tls) "TLS" else "NO TLS", if (pin) "certificate pinned" else "NOT pinned", if (up) "token accepted" else "not connected"),
                   "This console's link to the Jetson")
  hp <- m$alerts$high_priority; ms <- m$tracking$multi_sensor_tracks
  res$two_sensor <- st(if (is.null(hp) || na == 0) NA else hp == na, if (is.null(hp)) "-" else sprintf("%d of %d alerts confirmed by 2+ sensors; %d tracks seen by 2+ sensors", hp, na, ms %||% 0),
                       "The Jetson marks an alert high priority when two sensors saw the track", watch = TRUE)
  sh <- m$tracking$short_drone_tracks_lt3s; up_h <- (m$uptime_s %||% 0) / 3600
  res$false_alarms <- st(NA, if (is.null(sh)) "-" else sprintf("%d short drone tracks (< 3 s) in %.1f h: a proxy only", sh, up_h),
                         "True false alarms need ground truth: fly the test drones and use M3 > Metrics")
  av <- m$availability$all_sensors_ok_pct
  res$uptime <- st(if (is.null(av)) NA else av >= 99, if (is.null(av)) "-" else sprintf("%.1f%% of %s, up %s", av, "ticks", fmt_duration(m$uptime_s %||% 0)),
                   "Share of tracker ticks with every sensor reporting ok", watch = TRUE)
  res$install <- st(NA, "measured on the day", "M4 > Install: timed set-up at the range")
  out <- JETSON_OBJECTIVES
  out$status <- vapply(out$id, function(i) res[[i]]$status, "")
  out$measured <- vapply(out$id, function(i) as.character(res[[i]]$measured), "")
  out$how <- vapply(out$id, function(i) res[[i]]$how, "")
  out
}

fmt_duration <- function(s) {
  s <- as.numeric(s %||% 0)
  if (s < 3600) sprintf("%.0f min", s / 60) else if (s < 86400) sprintf("%.1f h", s / 3600) else sprintf("%.1f days", s / 86400)
}

status_tone <- function(st) switch(st, pass = "ok", watch = "warn", fail = "error", "idle")

# A JPEG (raw bytes) as an <img>.
jpeg_img <- function(raw, alt = "", style = "width:100%;border-radius:6px;") {
  if (is.null(raw) || !length(raw)) return(NULL)
  tags$img(src = paste0("data:image/jpeg;base64,", openssl::base64_encode(raw)), alt = alt, style = style)
}
