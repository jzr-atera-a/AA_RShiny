# R/utils_demo_hub.R
# Stand-in for the site hub, so the console works with no hardware: flies
# simulated drone sorties and birds around the loaded site, runs the
# detection model, a simple fusion, the eight-level feed, staff alerts and
# the evidence chain, and keeps ground truth for the metrics. Port of the
# Flutter app's lib/core/demo_hub.dart; everything it makes is labelled DEMO.
# Simplification, stated plainly: demo track positions are the true position
# plus noise; the real hub fuses bearings from the cameras and acoustic node.

DemoHub <- R6::R6Class("DemoHub",
  public = list(
    site = NULL,
    fixed_level = NULL,
    low_power = FALSE,
    test_drones_on = FALSE,
    level = 8L,
    truth = NULL,          # data.frame object_id, time, x, y, alt_m
    sapient_messages = NULL,
    sapient_last = NULL,
    t = 0,
    t0 = NULL,
    on_message = NULL,     # function(msg)

    initialize = function(site, seed = 7, on_message = NULL) {
      self$site <- site
      private$rng_seed <- seed
      set.seed(seed)
      private$objs <- list()
      private$pending <- list()
      private$since <- list()
      self$truth <- data.frame(object_id = character(), time = numeric(), x = numeric(), y = numeric(), alt_m = numeric())
      private$truth_buf <- list()
      self$sapient_messages <- setNames(as.list(rep(0, nrow(site$sensors))), site$sensors$id)
      self$sapient_last <- setNames(as.list(rep(NA_real_, nrow(site$sensors))), site$sensors$id)
      self$t0 <- as.numeric(utc_now())
      self$on_message <- on_message
      for (i in 1:3) private$spawn_bird()
    },

    now = function() self$t0 + self$t,

    # Advances simulated time to the wall clock in 0.1 s steps (at most 30 s
    # at a time, so a long pause does not freeze the console).
    pump = function(wall = as.numeric(utc_now())) {
      target <- wall - self$t0
      steps <- floor((target - self$t) / 0.1)
      if (steps > 300) { self$t <- target - 30; steps <- 300 }
      if (steps > 0) for (i in seq_len(steps)) self$tick(0.1)
      invisible(steps)
    },

    acknowledge = function(alert_id, by) private$emit(list(type = "ack", alert = alert_id, by = by, at = as.POSIXct(self$now(), origin = "1970-01-01", tz = "UTC"))),

    # The test drone (or any target flown from outside): the demo hub senses it like its own drones. It is moved
    # only by these calls and dropped 3 s after the last one.
    sorties_on = TRUE,
    # 1.9.1: FALSE stops the demo hub raising staff alerts (Connections > Settings); drones still fly and are tracked.
    alerts_on = TRUE,
    set_external = function(id, pos, alt, heading = 0, speed = 0) {
      k <- which(vapply(private$objs, function(o) identical(o$id, id), TRUE))
      if (!length(k)) {
        o <- private$new_obj(id, TRUE, pos, alt, speed, heading)
        o$external <- TRUE
        private$objs[[length(private$objs) + 1]] <- o
        k <- length(private$objs)
      }
      o <- private$objs[[k]]
      o$prev_ext <- o$pos
      o$pos <- pos; o$alt <- alt; o$heading <- heading; o$speed <- speed; o$ext_t <- self$t
      private$objs[[k]] <- o
      invisible(TRUE)
    },
    sapient_status = function() {
      secs <- max(1, self$t)
      lapply(seq_len(nrow(self$site$sensors)), function(i) {
        id <- self$site$sensors$id[i]
        list(id = id, name = self$site$sensors$name[i], registered = TRUE,
             msg_rate_hz = (self$sapient_messages[[id]] %||% 0) / secs,
             last_message = self$sapient_last[[id]], harness_pass = TRUE)
      })
    },

    flush_truth = function() {
      if (length(private$truth_buf) > 0) {
        self$truth <- rbind(self$truth, do.call(rbind, private$truth_buf))
        private$truth_buf <- list()
      }
      self$truth
    },

    tick = function(dt) {
      site <- self$site
      self$t <- self$t + dt
      private$frame <- private$frame + 1
      now <- self$now()

      if (isTRUE(self$sorties_on) && self$t >= private$next_sortie) {
        private$spawn_sortie(0)
        if (runif(1) < 0.3) private$spawn_sortie(40)
        private$next_sortie <- self$t + 50 + runif(1) * 50
      }
      if (sum(!vapply(private$objs, `[[`, TRUE, "drone")) < 3) private$spawn_bird()

      gone <- character()
      for (k in seq_along(private$objs)) {
        o <- private$objs[[k]]
        prev <- o$pos
        if (isTRUE(o$external)) {
          prev <- o$prev_ext %||% o$pos
          o$prev_ext <- o$pos
          if (self$t - (o$ext_t %||% self$t) > 3) gone <- c(gone, o$id)
        } else if (o$drone) {
          if (o$dwell > 0) {
            o$dwell <- o$dwell - dt
            o$alt <- max(15, o$alt - 5 * dt)
          } else {
            target <- o$wps[[o$wp]]
            o$heading <- bearing_to(o$pos, target)
            step <- o$speed * dt
            d <- dist2(o$pos, target)
            o$alt <- if (d < 50 && o$wp == o$drop) max(15, o$alt - 6 * dt) else min(40, o$alt + 3 * dt)
            if (d <= step) {
              o$pos <- target
              if (o$wp == o$drop) o$dwell <- 8
              o$wp <- o$wp + 1
              if (o$wp > length(o$wps)) gone <- c(gone, o$id)
            } else {
              o$pos <- move_pt(o$pos, o$heading, step)
            }
          }
          if (private$frame %% 5 == 0) {
            private$truth_buf[[length(private$truth_buf) + 1]] <- data.frame(object_id = o$id, time = now, x = o$pos[[1]], y = o$pos[[2]], alt_m = o$alt)
          }
        } else {
          o$turn_in <- o$turn_in - dt
          if (o$turn_in <= 0) {
            o$heading <- (o$heading + (runif(1) - 0.5) * 60) %% 360
            o$turn_in <- 2 + runif(1) * 4
          }
          r <- dist2(o$pos, site$centre)
          if (r > 330) o$heading <- bearing_to(o$pos, site$centre)
          if (r < 40) o$heading <- bearing_to(site$centre, o$pos)
          o$pos <- move_pt(o$pos, o$heading, o$speed * dt)
        }
        side <- wall_crossed(site, prev, o$pos)
        if (!is.null(side) && inside_perimeter(site, o$pos)) { o$cross_side <- side; o$cross_time <- now }
        private$objs[[k]] <- o
      }
      if (length(gone)) private$objs <- Filter(function(o) !(o$id %in% gone), private$objs)

      cam_frame <- private$frame %% 5 == 0
      ac_frame <- private$frame %% 10 == 0
      for (si in seq_len(nrow(site$sensors))) {
        s <- as.list(site$sensors[si, ])
        is_cam <- identical(s$type, "camera")
        if (if (is_cam) !cam_frame else !ac_frame) next
        for (k in seq_along(private$objs)) {
          o <- private$objs[[k]]
          p <- detection_probability(site, s, o$pos, o$alt)
          if (!o$drone) p <- p * (if (is_cam) 0.5 else 0.15)
          if (runif(1) >= p) next
          says_drone <- if (o$drone) runif(1) < 0.95 else runif(1) < 0.06
          conf <- max(0, min(0.99, if (says_drone) 0.7 + 0.28 * p else 0.4 + 0.3 * runif(1)))
          noise <- if (is_cam) 1.5 else 6
          horiz <- dist2(p2(s$x, s$y), o$pos)
          private$since[[length(private$since) + 1]] <- data.frame(
            sensor = s$id, time = as.POSIXct(now, origin = "1970-01-01", tz = "UTC"),
            bearing_deg = (bearing_to(p2(s$x, s$y), o$pos) + rnorm(1) * noise + 360) %% 360,
            elevation_deg = rad2deg(atan2(o$alt - s$height_m, max(1, horiz))),
            cls = if (says_drone) "multirotor" else "bird", confidence = conf, stringsAsFactors = FALSE)
          private$last_detection <- self$t
          self$sapient_messages[[s$id]] <- (self$sapient_messages[[s$id]] %||% 0) + 1
          self$sapient_last[[s$id]] <- now
          o$conf[[s$id]] <- conf
          o$seen[[s$id]] <- self$t
          o$last_seen <- self$t
          if (says_drone) o$votes_drone <- o$votes_drone + 1 else o$votes_bird <- o$votes_bird + 1
          private$objs[[k]] <- o
        }
      }

      for (k in seq_along(private$objs)) {
        o <- private$objs[[k]]
        tracked <- self$t - o$last_seen <= 2
        if (tracked && is.null(o$track)) { o$track <- paste0("T", private$next_track); private$next_track <- private$next_track + 1 }
        if (!tracked && !is.null(o$track)) o$track <- NULL
        cls <- private$cls(o)
        if (!is.null(o$track) && cls == "multirotor" && !o$evidence) { o$evidence <- TRUE; private$log_evidence(o, now) }
        if (!is.null(o$track) && cls == "multirotor" && !is.null(o$cross_side) && !o$alerted) {
          o$alerted <- TRUE
          if (isTRUE(self$alerts_on))
          private$pending[[length(private$pending) + 1]] <- list(id = o$id, send_at = now + (300 + sample.int(1100, 1)) / 1000)
        }
        private$objs[[k]] <- o
      }

      if (!isTRUE(self$alerts_on)) private$pending <- list()
      keep <- list()
      for (pa in private$pending) {
        if (now < pa$send_at) { keep[[length(keep) + 1]] <- pa; next }
        o <- Find(function(x) identical(x$id, pa$id), private$objs)
        if (is.null(o)) next
        heading <- heading_towards(site, o$pos, o$heading)
        drop <- predict_drop(site, o$pos, o$heading)
        private$emit(list(type = "alert", alert = list(
          id = paste0("A", private$next_alert), track = o$track %||% o$id, text = alert_text(o$cross_side %||% "", heading, drop),
          crossed_at = as.POSIXct(o$cross_time %||% now, origin = "1970-01-01", tz = "UTC"),
          sent_at = as.POSIXct(now, origin = "1970-01-01", tz = "UTC"), ack_by = NA_character_, ack_at = as.POSIXct(NA, tz = "UTC"))))
        private$next_alert <- private$next_alert + 1
        private$log_evidence(o, now)
      }
      private$pending <- keep

      tracked_objs <- Filter(function(o) !is.null(o$track), private$objs)
      auto <- auto_level(site, lapply(tracked_objs, `[[`, "pos"), lapply(tracked_objs, `[[`, "heading"),
                         self$t - private$last_detection <= 2, self$test_drones_on, self$low_power)
      new_level <- if (is.null(self$fixed_level)) auto else min(self$fixed_level, auto)
      if (new_level != self$level) {
        self$level <- as.integer(new_level)
        private$emit(list(type = "level", level = self$level, interval_s = interval_for_level(self$level), reason = LEVEL_REASONS[self$level]))
      }
      if (self$t - private$last_snapshot >= interval_for_level(self$level) - 1e-6) {
        private$last_snapshot <- self$t
        private$emit(private$snapshot(tracked_objs, now))
        private$since <- list()
      }
      invisible(NULL)
    }
  ),

  private = list(
    rng_seed = 7, objs = NULL, pending = NULL, since = NULL, truth_buf = NULL,
    seq = 0, next_obj = 1, next_track = 1, next_alert = 1, next_ev = 1,
    last_snapshot = -999, next_sortie = 4, last_detection = -999, frame = 0,
    last_hash = GENESIS_HASH,

    emit = function(msg) if (is.function(self$on_message)) self$on_message(msg),

    cls = function(o) if (o$votes_drone >= o$votes_bird) "multirotor" else "bird",

    new_obj = function(id, drone, pos, alt, speed, heading, wps = list(), drop = 0) list(
      id = id, drone = drone, pos = pos, alt = alt, speed = speed, heading = heading, wps = wps, wp = 1, drop = drop,
      dwell = 0, track = NULL, last_seen = -999, conf = list(), seen = list(), votes_drone = 0, votes_bird = 0,
      cross_side = NULL, cross_time = NULL, alerted = FALSE, evidence = FALSE, turn_in = 0),

    spawn_sortie = function(offset) {
      site <- self$site
      areas <- site_areas(site)
      target <- areas[[sample.int(length(areas), 1)]]$centre
      start <- move_pt(site$centre, (runif(1) * 360 + offset) %% 360, 340)
      exit <- move_pt(site$centre, runif(1) * 360, 360)
      id <- paste0("D", private$next_obj); private$next_obj <- private$next_obj + 1
      private$objs[[length(private$objs) + 1]] <- private$new_obj(id, TRUE, start, 40, 9 + runif(1) * 5, bearing_to(start, target), list(target, exit), 1)
    },

    spawn_bird = function() {
      site <- self$site
      p <- move_pt(site$centre, runif(1) * 360, 90 + runif(1) * 220)
      id <- paste0("B", private$next_obj); private$next_obj <- private$next_obj + 1
      private$objs[[length(private$objs) + 1]] <- private$new_obj(id, FALSE, p, 10 + runif(1) * 50, 5 + runif(1) * 5, runif(1) * 360)
    },

    log_evidence = function(o, now) {
      g <- site_geo(self$site, o$pos[[1]], o$pos[[2]])
      sensor <- "fused"; best <- -1
      for (nm in names(o$conf)) if (o$conf[[nm]] > best) { best <- o$conf[[nm]]; sensor <- nm }
      it <- chain_evidence(private$last_hash, paste0("E", private$next_ev), as.POSIXct(now, origin = "1970-01-01", tz = "UTC"),
                           o$track %||% o$id, sensor, private$cls(o), if (best < 0) 0 else best, g$lat, g$lon)
      private$next_ev <- private$next_ev + 1
      private$last_hash <- it$hash
      private$emit(list(type = "evidence", item = it))
    },

    snapshot = function(tracked, now) {
      site <- self$site
      rows <- list(); zones <- list()
      for (o in tracked) {
        noisy <- p2(o$pos[[1]] + rnorm(1) * 3, o$pos[[2]] + rnorm(1) * 3)
        g <- site_geo(site, noisy[[1]], noisy[[2]])
        cls <- private$cls(o)
        heading <- if (cls == "multirotor") heading_towards(site, o$pos, o$heading) else NULL
        recent <- names(Filter(function(v) self$t - v <= 2, o$seen))
        rows[[length(rows) + 1]] <- data.frame(id = o$track, lat = g$lat, lon = g$lon, alt_m = o$alt + rnorm(1),
          speed_ms = if (o$dwell > 0) 0 else o$speed, heading_deg = o$heading, cls = cls,
          confidence = combined_probability(unlist(o$conf[recent]) %||% 0), sources = paste(recent, collapse = ","),
          wall_crossed = o$cross_side %||% NA_character_, heading_to = if (is.null(heading)) NA_character_ else heading$name,
          payload = FALSE, stringsAsFactors = FALSE)
        if (cls == "multirotor" && dist2(o$pos, site$centre) < site$zone_m && !is.null(heading)) {
          d <- predict_drop(site, o$pos, o$heading)
          dg <- site_geo(site, d$point[[1]], d$point[[2]])
          zones[[length(zones) + 1]] <- data.frame(track = o$track, lat = dg$lat, lon = dg$lon, radius_m = d$radius_m,
            area = if (is.null(d$area)) NA_character_ else d$area$name, stringsAsFactors = FALSE)
        }
      }
      health <- list()
      for (i in seq_len(nrow(site$sensors))) {
        s <- site$sensors[i, ]
        health[[s$id]] <- if (s$type == "camera") list(status = "ok", temp_c = 44 + 4 * sin(self$t / 300 + s$x), fps = 25, tamper = FALSE)
                          else list(status = "ok", temp_c = 38 + 2 * sin(self$t / 400), sound_db = 48 + 6 * sin(self$t / 37), tamper = FALSE)
      }
      private$seq <- private$seq + 1
      list(type = "snapshot", seq = private$seq, hub_time = as.POSIXct(now, origin = "1970-01-01", tz = "UTC"), level = self$level,
           interval_s = interval_for_level(self$level),
           tracks = if (length(rows)) do.call(rbind, rows) else empty_tracks(),
           drop_zones = if (length(zones)) do.call(rbind, zones) else data.frame(track = character(), lat = numeric(), lon = numeric(), radius_m = numeric(), area = character()),
           health = health,
           detections = if (length(private$since)) do.call(rbind, private$since) else empty_detections())
    }
  )
)
