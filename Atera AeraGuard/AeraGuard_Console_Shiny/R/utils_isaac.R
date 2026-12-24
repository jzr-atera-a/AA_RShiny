# R/utils_isaac.R -- NVIDIA Isaac Sim prison scenes for the detector (1.8.0)
# The console writes isaac_scene.json from the site twin; python_backend/isaac/aeraguard_isaac_scene.py runs inside
# Isaac Sim (RTX GPU) and renders labelled frames; `aeraguard_yolo.py import-isaac` brings them into a dataset.

ISAAC_SCRIPT <- file.path("python_backend", "isaac", "aeraguard_isaac_scene.py")

isaac_scene_config <- function(site, objects = list(multirotor = 3, fixed_wing = 1, hybrid_vtol = 1, bird = 3, payload_share = 0.3),
                               range_m = c(20, 300), alt_m = c(5, 60), lightings = c("day", "overcast", "dusk", "backlit"), wing_h = 12) {
  walls <- lapply(site$walls, function(w) list(id = w$id %||% "wall", height_m = w$height_m %||% 5,
                                               points = lapply(seq_len(nrow(w$pts)), function(i) unname(as.numeric(w$pts[i, 1:2])))))
  box_of <- function(a, kind, h) {
    p <- a$pts; list(kind = kind, name = a$name %||% a$id, x = mean(range(p[, 1])), y = mean(range(p[, 2])),
                     w = diff(range(p[, 1])), d = diff(range(p[, 2])), height_m = h, yaw_deg = 0)
  }
  blocks <- c(lapply(site$wings %||% list(), box_of, kind = "wing", h = wing_h), lapply(site$yards %||% list(), box_of, kind = "yard", h = 0.05))
  cs <- site$sensors[site$sensors$type == "camera", , drop = FALSE]
  cams <- lapply(seq_len(nrow(cs)), function(i) list(id = cs$id[i], x = cs$x[i], y = cs$y[i], height_m = cs$height_m[i],
                                                     heading_deg = cs$heading_deg[i], hfov_deg = cs$fov_deg[i], tilt_deg = 10))
  list(schema = "aeraguard.isaac_scene.v1", site = site$id, origin = site$origin, z_up = TRUE, walls = walls, blocks = blocks,
       cameras = cams, objects = objects, range_m = range_m, alt_m = alt_m, lightings = lightings,
       note = "Site metres: x east, y north, z up. Made by the AeraGuard console from the site twin.")
}

isaac_run_command <- function(scene_file, out_dir, frames = 2000)
  sprintf("./python.sh aeraguard_isaac_scene.py --scene %s --out %s --frames %d", shQuote(scene_file), shQuote(out_dir), as.integer(frames))
