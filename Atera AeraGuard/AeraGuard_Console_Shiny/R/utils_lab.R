# R/utils_lab.R
# Bridge to the open-tools lab (python_backend/aeraguard_lab.py): SAPIENT messages and validation, the acoustic
# lab, the Stone Soup fusion lab, terrain from Environment Agency LiDAR, flight logs, radar and RF labs.
# Same job mechanism as the detector lab (utils_yolo.R). Also the terrain line of sight used by the twin.

LAB_BACKEND <- file.path("python_backend", "aeraguard_lab.py")

lab_dir <- function(...) {
  d <- file.path(DATA_DIR, "lab", ...)
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
  normalizePath(d, mustWork = FALSE)
}

lab_run <- function(args, cfg = NULL, timeout = 300) ai_run(args, cfg, timeout = timeout, script = LAB_BACKEND)
lab_run_async <- function(args, done, cfg = NULL, timeout = 300, message = "Working")
  py_run_async(args, done, cfg = cfg, timeout = timeout, script = LAB_BACKEND, message = message)

lab_start_job <- function(kind, args, cfg = NULL, label = kind, progress_file = NULL, meta = list())
  ai_start_job(kind, args, cfg, label = label, progress_file = progress_file, meta = meta, script = LAB_BACKEND)

lab_progress_file <- function(kind) file.path(lab_dir("logs"), paste0(kind, "_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".json"))

lab_read_json <- function(path) if (nzchar(path %||% "") && file.exists(path)) tryCatch(suppressWarnings(jsonlite::fromJSON(path, simplifyVector = TRUE)), error = function(e) NULL) else NULL

# Latest result file of a kind (fusion_*.json, bearing_*.json ...).
lab_latest <- function(pattern, sub = "results") {
  f <- list.files(lab_dir(sub), pattern = pattern, full.names = TRUE)
  if (!length(f)) return(NULL)
  f[which.max(file.mtime(f))]
}

# ---- site helpers --------------------------------------------------------------

# Sensors with lat / lon (for SAPIENT) from a parsed site.
site_sensors_geo <- function(site) {
  s <- site$sensors
  if (!nrow(s)) return(list())
  g <- to_geo(site$origin, s$x, s$y)
  lapply(seq_len(nrow(s)), function(i) list(id = s$id[i], name = s$name[i], type = s$type[i], lat = g$lat[i], lon = g$lon[i],
                                            height_m = s$height_m[i], range_m = s$range_m[i], fov_deg = s$fov_deg[i]))
}

# The site as JSON for the fusion lab (local metres).
site_json_for_lab <- function(site, path) {
  s <- site$sensors
  j <- list(id = site$id, origin = site$origin,
            sensors = lapply(seq_len(nrow(s)), function(i) as.list(s[i, c("id", "type", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")])))
  writeLines(jsonlite::toJSON(j, auto_unbox = TRUE, digits = NA), path)
  path
}

# SAPIENT input from the hub: sensors, recent evidence (detections) and alerts.
sapient_input <- function(hub, max_detections = 40) {
  site <- hub$site
  ev <- utils::tail(hub$evidence, max_detections)
  sens <- site$sensors
  dets <- lapply(ev, function(e) {
    s <- sens[sens$id == (e$sensor %||% ""), ]
    t <- as.numeric(parse_time(e$time))
    if (nrow(s) && identical(s$type[1], "acoustic")) {
      loc <- to_local(site$origin, e$lat, e$lon)
      list(time = t, track = e$track, sensor = e$sensor, class = e$cls, confidence = e$confidence,
           azimuth_deg = (atan2(loc[["x"]] - s$x[1], loc[["y"]] - s$y[1]) * 180 / pi) %% 360)
    } else list(time = t, track = e$track, sensor = e$sensor, class = e$cls, confidence = e$confidence, lat = e$lat, lon = e$lon, alt_m = 30)
  })
  al <- hub$alerts
  alerts <- if (nrow(al)) lapply(seq_len(min(5, nrow(al))), function(i) list(time = as.numeric(al$sent_at[i]), text = al$text[i], confidence = 0.9)) else list()
  list(site_id = site$id, origin = site$origin, sensors = site_sensors_geo(site), detections = dets, alerts = alerts)
}

# ---- terrain line of sight (used by utils_twin.R line_of_sight) -----------------

TERRAIN_CACHE <- new.env()

terrain_path <- function(site_id) file.path(DATA_DIR, "lab", "terrain", paste0(site_id, ".json"))

terrain_for <- function(site_id) {
  if (is.null(site_id) || !nzchar(site_id)) return(NULL)
  p <- terrain_path(site_id)
  if (!file.exists(p)) return(NULL)
  key <- paste(site_id, as.numeric(file.mtime(p)))
  hit <- TERRAIN_CACHE[[site_id]]
  if (!is.null(hit) && identical(hit$key, key)) return(if (isTRUE(hit$grid$enabled %||% TRUE)) hit$grid else NULL)
  j <- tryCatch(jsonlite::fromJSON(p, simplifyVector = TRUE), error = function(e) NULL)
  if (is.null(j)) return(NULL)
  g <- list(x0 = j$x0, y0 = j$y0, cell = j$cell_m, nx = j$nx, ny = j$ny, surface = as.matrix(j$surface),
            ground = if (is.null(j$ground)) NULL else as.matrix(j$ground), attribution = j$attribution, coverage = j$coverage,
            files = j$dsm_files, enabled = !isFALSE(j$enabled))
  assign(site_id, list(key = key, grid = g), envir = TERRAIN_CACHE)
  if (g$enabled) g else NULL
}

terrain_interp <- function(g, m, x, y) {
  fx <- (x - g$x0) / g$cell; fy <- (y - g$y0) / g$cell
  i <- pmin(pmax(floor(fx), 0), g$nx - 2); j <- pmin(pmax(floor(fy), 0), g$ny - 2)
  ax <- pmin(pmax(fx - i, 0), 1); ay <- pmin(pmax(fy - j, 0), 1)
  # matrices are [row = y index, col = x index], 1-based
  m[cbind(j + 1, i + 1)] * (1 - ax) * (1 - ay) + m[cbind(j + 1, i + 2)] * ax * (1 - ay) +
    m[cbind(j + 2, i + 1)] * (1 - ax) * ay + m[cbind(j + 2, i + 2)] * ax * ay
}

# TRUE when the line from the sensor (ground + mast) to the target (ground + alt) clears the LiDAR surface.
terrain_visible <- function(g, sx, sy, s_height, tx, ty, t_alt, step_m = 2, clearance_m = 0.5) {
  gr <- g$ground %||% g$surface
  z0 <- terrain_interp(g, gr, sx, sy) + s_height
  z1 <- terrain_interp(g, gr, tx, ty) + t_alt
  d <- sqrt((tx - sx)^2 + (ty - sy)^2)
  n <- max(3, floor(d / step_m))
  t <- seq(0, 1, length.out = n)[-c(1, n)]
  xs <- sx + (tx - sx) * t; ys <- sy + (ty - sy) * t
  near <- sqrt((xs - sx)^2 + (ys - sy)^2) < 3
  surf <- terrain_interp(g, g$surface, xs, ys)
  line <- z0 + (z1 - z0) * t
  all(surf <= line + clearance_m | near)
}

# ---- licences register -----------------------------------------------------------

open_sources <- function() {
  base <- open_sources_base()
  extra <- data.frame(
    item = c("torchvision detection models (Faster R-CNN / SSDlite MobileNetV3)", "PyTorch", "NVIDIA Isaac Sim (scene script, Replicator)",
             "cryptography (evidence encryption on the nodes)", "Jetson.GPIO (tamper switch)", "onnxruntime (detector on the nodes)"),
    use = c("The detector delivered to the nodes (AI · Detector > Training, torchvision)", "Training the torchvision detector",
            "Photo-real synthetic prison scenes (AI · Detector > Synthetic data); run internally, images are ours",
            "AES-256-GCM for the evidence chain and crops at rest", "Reading the housing's tamper switch", "Running the exported ONNX detector"),
    licence = c("BSD-3-Clause (pretrained weights: check their terms)", "BSD-3-Clause", "Apache-2.0 source; Omniverse Kit and NVIDIA assets under NVIDIA terms",
                "Apache-2.0 / BSD", "MIT", "MIT"),
    commercial_ok = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE),
    obligations = c("Keep notices; check the pretrained weights' terms before release", "Keep notices",
                    "Free for commercial R&D; do not redistribute Isaac Sim or deliver it as a service without NVIDIA AI Enterprise; no NVIDIA asset files are used",
                    "Keep notices", "Keep notices", "Keep notices"),
    where = c("pip (torchvision)", "pip (torch)", "github.com/isaac-sim/IsaacSim", "pip (cryptography 3.3.2 on the Nano)", "JetPack (apt) / pip", "Jetson Zoo / pip"),
    stringsAsFactors = FALSE)
  maps <- data.frame(
    item = c("Esri basemaps (World Imagery, World Street Map, labels)", "OpenStreetMap tiles", "OpenTopoMap tiles", "Google Map Tiles API"),
    use = c("Satellite, Satellite with labels and Street map base layers", "OpenStreetMap base layer", "Topographic base layer",
            "Google map, satellite, hybrid and terrain base layers (when a key is set)"),
    licence = c("Esri terms of use", "Data ODbL 1.0; tiles under the OSMF tile usage policy", "Data ODbL, style CC BY-SA 3.0",
                "Google Maps Platform terms (paid API)"),
    commercial_ok = c(TRUE, TRUE, TRUE, TRUE),
    obligations = c("Show the attribution; check Esri's terms for commercial use (an ArcGIS Location Platform account may be needed)",
                    "Attribution; light use only (no bulk downloading); a tile provider for heavy use",
                    "Attribution; light use only", "Billing account and key; attribution; follow the Map Tiles API policies"),
    where = c("server.arcgisonline.com", "tile.openstreetmap.org", "tile.opentopomap.org", "tile.googleapis.com"),
    stringsAsFactors = FALSE)
  rbind(base, extra, maps)
}

open_sources_base <- function() {
  data.frame(
    item = c("SAPIENT proto files (BSI Flex 335 v2.0)", "SAPIENT Test Harness v2 (Dstl)", "protobuf / grpcio-tools",
             "Acoular", "pyroomacoustics", "scikit-learn", "Stone Soup (Dstl)", "rasterio", "Environment Agency LiDAR DSM / DTM 1 m",
             "pyulog", "PX4 Autopilot + Gazebo (software in the loop)", "numpy / scipy",
             "Svanström multi-sensor drone dataset (audio, thermal, visible)", "KTH 77 GHz FMCW radar: drones, birds, humans", "DroneRF (RF signals of drones)",
             "Ultralytics YOLO (detector lab)",
             "DADS drone audio collection (Hugging Face)", "ESC-50 environmental sounds", "OpenSky Network ADS-B", "Anti-UAV (RGB-T)", "Drone-vs-Bird challenge"),
    use = c("SAPIENT messages built and checked in M1 > SAPIENT check", "Official compliance test (Windows, .NET 6, PostgreSQL): point the SAPIENT check at it", "Encoding SAPIENT messages",
            "Simulating the UMA-16 array hearing a moving drone", "Bearing finding (SRP, MUSIC, NormMUSIC)", "Acoustic, radar and RF classifiers", "Multi-sensor tracker and track scoring (Fusion lab)",
            "Reading LiDAR GeoTIFF tiles", "Line of sight through trees and buildings (Terrain)", "Reading PX4 flight logs as ground truth", "Simulated flights on your PC; logs import here", "Signal processing",
            "Real drone / helicopter / background audio for the acoustic classifier", "Real radar micro-Doppler for the radar option", "Real RF captures for the RF option",
            "Research comparison only: models trained with it are not shipped on the nodes (1.8.0)",
            "Not used: mixes sources, some non-commercial", "Not used: CC BY-NC (non-commercial)", "Not used: free for research / government only; commercial use needs agreement", "Not used for training here: academic research licence", "Not used for training here: research, on request"),
    licence = c("Apache-2.0 (Crown copyright)", "Apache-2.0 (Crown copyright)", "BSD-3 / Apache-2.0", "BSD-3", "MIT", "BSD-3", "MIT", "BSD-3", "Open Government Licence v3",
                "BSD-3", "BSD-3 / Apache-2.0", "BSD-3", "CC BY 4.0", "CC BY 4.0", "CC BY 4.0", "AGPL-3.0 (or Ultralytics Enterprise licence)",
                "Mixed", "CC BY-NC 3.0", "OpenSky terms (non-commercial)", "Academic research", "Research"),
    commercial_ok = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, NA, FALSE, FALSE, FALSE, FALSE, FALSE),
    obligations = c("Keep the licence file", "Keep the licence file", "Keep notices", "Keep notices", "Keep notices", "Keep notices", "Keep notices", "Keep notices",
                    "Attribute: Contains Environment Agency information", "Keep notices", "Keep notices", "Keep notices",
                    "Credit the authors (Svanström et al., 2021)", "Credit KTH (Zenodo 5511912)", "Credit Al-Sa'd et al. / Allahham et al., 2019",
                    "AGPL: a network service built on it must publish its source, or buy the Enterprise licence; check before deployment",
                    "-", "-", "-", "-", "-"),
    where = c("python_backend/sapient/proto", "github.com/dstl/BSI-Flex-335-v2-Test-Harness", "pip", "pip", "pip", "pip", "pip", "pip",
              "environment.data.gov.uk (LIDAR Composite DSM 1m)", "pip", "px4.io", "pip", "arxiv.org/abs/2111.01888", "zenodo.org/records/5511912", "data.mendeley.com/datasets/f4c2b4n755",
              "pip", "huggingface.co", "github.com/karolpiczak/ESC-50", "opensky-network.org", "github.com/ZhaoJ9014/Anti-UAV", "github.com/wosdetc/challenge"),
    stringsAsFactors = FALSE)
}
