# R/utils_hub.R
# The console's link to the site hub. One HubState is shared by every
# browser session (the console is a control-room screen, so two people
# looking at it see the same alerts). It runs the built-in demo hub, or
# connects to the real hub's live feed over WSS with the `websocket`
# package (optional: without it the console stays in demo mode and says so).
#
# Hub certificate pinning (as the phone): with hub_cert_sha256 (or a PEM in
# hub_cert_pem) set, the hub's TLS certificate is fetched first and the link
# is refused if its SHA-256 fingerprint differs. A watchdog closes and
# reopens a link that has gone silent (no message for 3 feed intervals,
# at least 15 s), standing in for the phone's WebSocket ping.
#
# Alerts and acknowledgements are the same messages the phones receive, so an
# alert acknowledged here is acknowledged on every phone, and the reverse.

norm_fp <- function(x) toupper(gsub("[^0-9A-Fa-f]", "", as.character(x %||% "")[1]))

# Expected fingerprint from settings: hex text, or the SHA-256 of a PEM file.
hub_pin <- function(settings) {
  if (nzchar(settings$hub_cert_sha256 %||% "")) return(norm_fp(settings$hub_cert_sha256))
  pem <- settings$hub_cert_pem %||% ""
  if (nzchar(pem) && file.exists(pem)) return(norm_fp(as.character(openssl::sha256(openssl::read_cert(pem)))))
  ""
}

# Fetches the server's certificate and compares it with the pin.
hub_cert_check <- function(url, pin = "") {
  u <- httr::parse_url(sub("^wss://", "https://", sub("^ws://", "http://", url)))
  if (!identical(u$scheme, "https")) return(list(ok = !nzchar(pin), detail = "Not a TLS address (wss://)", fingerprint = "", days_left = NA))
  port <- as.integer(u$port %||% 443)
  ch <- tryCatch(openssl::download_ssl_cert(u$hostname, port), error = function(e) e)
  if (inherits(ch, "error")) return(list(ok = FALSE, detail = paste("Could not fetch the certificate:", conditionMessage(ch)), fingerprint = "", days_left = NA))
  leaf <- ch[[1]]
  fp <- norm_fp(as.character(openssl::sha256(leaf)))
  exp <- tryCatch(as.Date(as.POSIXct(as.list(leaf)$validity[2], format = "%b %d %H:%M:%S %Y", tz = "GMT")), error = function(e) NA)
  days <- if (is.na(exp)) NA else as.integer(exp - Sys.Date())
  if (!nzchar(pin)) return(list(ok = TRUE, detail = "No pin set (hub_cert_sha256)", fingerprint = fp, days_left = days))
  list(ok = identical(fp, pin), detail = if (identical(fp, pin)) "Certificate matches the pin" else "Certificate does NOT match the pin: link refused",
       fingerprint = fp, days_left = days)
}

HubState <- R6::R6Class("HubState",
  public = list(
    site = NULL,
    site_error = NULL,
    mode = "demo",             # demo | live
    link = "down",             # down | connecting | up | error
    link_message = "",
    snapshot = NULL,
    level = 8L,
    level_reason = LEVEL_REASONS[8],
    alerts = NULL,             # data.frame
    evidence = NULL,           # list of items, oldest first
    history = NULL,            # data.frame of track points (local metres)
    detections = NULL,         # recent sensor detections
    extra_truth = NULL,        # imported flight logs (ground truth)
    version = 0,               # bumps on every change; sessions poll it
    alert_version = 0,         # bumps only when a new alert arrives
    log = NULL,
    demo = NULL,
    settings = NULL,
    cert = NULL,               # last certificate check
    last_message = NA_real_,   # wall clock of the last live message
    timing = NULL,             # live link timing: ping round trips, clock offset, receive lag (see ping())

    initialize = function(settings) {
      self$settings <- settings
      self$alerts <- data.frame(id = character(), track = character(), text = character(),
        crossed_at = as.POSIXct(character(), tz = "UTC"), sent_at = as.POSIXct(character(), tz = "UTC"),
        ack_by = character(), ack_at = as.POSIXct(character(), tz = "UTC"), stringsAsFactors = FALSE)
      self$evidence <- list()
      self$history <- data.frame(time = numeric(), track_id = character(), x = numeric(), y = numeric(), alt_m = numeric(),
                                 cls = character(), confidence = numeric(), sources = character(), stringsAsFactors = FALSE)
      self$detections <- empty_detections()
      self$extra_truth <- data.frame(object_id = character(), time = numeric(), x = numeric(), y = numeric(), alt_m = numeric())
      self$log <- data.frame(time = character(), level = character(), message = character(), stringsAsFactors = FALSE)
      self$reset_timing()
    },

    # ---- link timing (sub-200 ms telemetry objective) ----------------------------------------
    # ping() sends {"type":"ping","id","t"}; the hub echoes t with its own clock in the pong. Round trip = now - t on
    # this computer's clock alone. Clock offset (hub minus console) = hub_time - (t + rtt/2). With the offset, the
    # receive lag of each snapshot and the age of each detection on arrival are measured on one clock.
    reset_timing = function() {
      self$timing <- list(rtt_ms = numeric(), offset_s = NA_real_, offsets = numeric(), snap_lag_ms = numeric(),
                          det_age_ms = numeric(), alert_recv = list(), pings = 0L, pongs = 0L, at = numeric())
    },
    # Sends a message on the live link (e.g. the test drone's simulated position to a Jetson in simulate mode).
    send = function(obj) {
      if (!identical(self$mode, "live") || is.null(private$ws) || !identical(self$link, "up")) return(invisible(FALSE))
      invisible(isTRUE(tryCatch({ private$ws$send(jsonlite::toJSON(obj, auto_unbox = TRUE, digits = NA, null = "null")); TRUE }, error = function(e) FALSE)))
    },
    ping = function() {
      if (!identical(self$mode, "live") || is.null(private$ws) || !identical(self$link, "up")) return(invisible(FALSE))
      t <- as.numeric(Sys.time())
      ok <- tryCatch({ private$ws$send(jsonlite::toJSON(list(type = "ping", id = sprintf("p%d", self$timing$pings + 1L), t = t),
                                                       auto_unbox = TRUE, digits = NA)); TRUE }, error = function(e) FALSE)
      if (ok) self$timing$pings <- self$timing$pings + 1L
      invisible(ok)
    },
    note_timing = function(m) {
      now <- as.numeric(Sys.time())
      keep <- function(v, x) utils::tail(c(v, x), 300)
      tm <- self$timing
      if (identical(m$type, "pong") && !is.na(m$t)) {
        rtt <- now - m$t
        tm$rtt_ms <- keep(tm$rtt_ms, rtt * 1000); tm$at <- keep(tm$at, now); tm$pongs <- tm$pongs + 1L
        if (!is.na(m$hub_time)) {
          tm$offsets <- utils::tail(c(tm$offsets, as.numeric(m$hub_time) - (m$t + rtt / 2)), 20)
          tm$offset_s <- stats::median(tm$offsets)
        }
      } else if (identical(m$type, "snapshot") && !is.na(tm$offset_s) && !is.na(m$hub_time)) {
        hub_now <- now + tm$offset_s
        tm$snap_lag_ms <- keep(tm$snap_lag_ms, (hub_now - as.numeric(m$hub_time)) * 1000)
        if (nrow(m$detections) > 0) tm$det_age_ms <- keep(tm$det_age_ms, (hub_now - as.numeric(m$detections$time)) * 1000)
      } else if (identical(m$type, "alert") && !is.null(m$alert$id) && is.null(tm$alert_recv[[m$alert$id]])) {
        tm$alert_recv[[m$alert$id]] <- now + (if (is.na(tm$offset_s)) 0 else tm$offset_s)   # on the hub's clock
      }
      self$timing <- tm
    },

    note = function(message, level = "info") {
      if (exists("app_log")) app_log("Hub", message, level = switch(level, error = "ERROR", alert = , warn = "WARN", "INFO"))
      t <- iso_ms(utc_now())
      self$log <- utils::tail(rbind(data.frame(time = t, level = level, message = message, stringsAsFactors = FALSE), self$log), 500)
      invisible(NULL)
    },

    # Loads the site chosen in settings; the Hurn layout follows the test location.
    load_site = function(site_id = self$settings$site_id, origin = NULL) {
      self$site_error <- NULL
      e <- site_entry(site_id)
      self$site <- tryCatch(load_site(e$file, origin), error = function(err) {
        self$site_error <- paste("Could not load the site:", conditionMessage(err)); NULL
      })
      # Sensor positions saved from the Siting planner replace the file's.
      ov <- store_read(paste0("site_sensors_", site_id), NULL)
      if (!is.null(self$site) && length(ov) > 0) {
        self$site$sensors <- do.call(rbind, lapply(ov, function(x) as.data.frame(x, stringsAsFactors = FALSE)))
        self$note("Sensor positions from the Siting planner applied")
      }
      if (!is.null(self$site)) self$note(paste("Site loaded:", self$site$name))
      self$bump()
      invisible(self$site)
    },

    clear = function() {
      self$alerts <- self$alerts[0, ]
      self$evidence <- list()
      self$history <- self$history[0, ]
      self$detections <- self$detections[0, ]
      self$snapshot <- NULL
    },

    start = function() {
      self$stop()
      if (is.null(self$site)) return(invisible(FALSE))
      self$clear()
      if (isTRUE(self$settings$demo_mode) || !requireNamespace("websocket", quietly = TRUE)) {
        if (!isTRUE(self$settings$demo_mode)) self$note("The 'websocket' package is not installed: staying on the demo hub.", "warn")
        self$mode <- "demo"
        self$demo <- DemoHub$new(self$site, seed = 7, on_message = function(m) self$handle(m))
        self$demo$alerts_on <- !identical(self$settings$demo_alerts, FALSE)    # the console sets FALSE at start (Settings)
        self$demo$fixed_level <- self$settings$fixed_level
        self$link <- "up"
        self$link_message <- paste("Demo hub: simulated drones and birds on", self$site$name)
        self$note(self$link_message)
      } else {
        self$mode <- "live"
        private$connect()
      }
      self$bump()
      invisible(TRUE)
    },

    stop = function() {
      if (!is.null(private$ws)) try(private$ws$close(), silent = TRUE)
      private$ws <- NULL
      self$demo <- NULL
      self$link <- "down"
    },

    # Called by every session's timer: advances the demo hub to now.
    pump = function() {
      if (!is.null(self$demo)) self$demo$pump()
      invisible(self$version)
    },

    bump = function() self$version <- self$version + 1,

    handle = function(m) {
      self$last_message <- as.numeric(Sys.time())
      if (identical(self$mode, "live")) self$note_timing(m)
      if (identical(m$type, "pong")) return(invisible(NULL))
      switch(m$type,
        snapshot = {
          self$snapshot <- m
          self$level <- m$level
          if (nrow(m$tracks) > 0 && !is.null(self$site)) {
            loc <- t(vapply(seq_len(nrow(m$tracks)), function(i) to_local(self$site$origin, m$tracks$lat[i], m$tracks$lon[i]), c(x = 0, y = 0)))
            add <- data.frame(time = as.numeric(m$hub_time), track_id = m$tracks$id, x = loc[, 1], y = loc[, 2], alt_m = m$tracks$alt_m,
                              cls = m$tracks$cls, confidence = m$tracks$confidence, sources = m$tracks$sources, stringsAsFactors = FALSE)
            self$history <- utils::tail(rbind(self$history, add), 20000)
          }
          if (nrow(m$detections) > 0) self$detections <- utils::tail(rbind(self$detections, m$detections), 2000)
        },
        alert = {
          a <- m$alert
          if (!(a$id %in% self$alerts$id)) {
            self$alerts <- rbind(data.frame(id = a$id, track = a$track, text = a$text, crossed_at = a$crossed_at, sent_at = a$sent_at,
                                            ack_by = a$ack_by %||% NA_character_, ack_at = a$ack_at, stringsAsFactors = FALSE), self$alerts)
            self$alert_version <- self$alert_version + 1
            self$note(paste("ALERT", a$id, a$text), "alert")
          }
        },
        ack = {
          i <- match(m$alert, self$alerts$id)
          if (!is.na(i)) { self$alerts$ack_by[i] <- m$by; self$alerts$ack_at[i] <- m$at }
        },
        level = { self$level <- m$level; self$level_reason <- m$reason },
        evidence = { self$evidence[[length(self$evidence) + 1]] <- m$item },
        NULL)
      self$bump()
    },

    # 1.9.1: simulated (demo hub) alerts on or off for the whole console. Turning them off also acknowledges the open
    # simulated alerts, so the banner goes away.
    set_demo_alerts = function(on, by = "Settings") {
      self$settings$demo_alerts <- isTRUE(on)
      if (!is.null(self$demo)) self$demo$alerts_on <- isTRUE(on)
      if (!isTRUE(on) && identical(self$mode, "demo")) {
        open <- self$alerts$id[is.na(self$alerts$ack_at)]
        for (id in open) self$acknowledge(id, paste(by, "(simulated alerts off)"))
      }
      self$bump()
      invisible(on)
    },

    acknowledge = function(alert_id, by) {
      if (exists("audit_log")) audit_log("acknowledge", alert_id, detail = paste("by", by))
      if (self$mode == "demo" && !is.null(self$demo)) return(self$demo$acknowledge(alert_id, by))
      if (!is.null(private$ws)) {
        try(private$ws$send(ack_json(alert_id, by)), silent = TRUE)
        # Shown at once; the hub's own ack message confirms it to every client.
        self$handle(list(type = "ack", alert = alert_id, by = by, at = utc_now()))
      }
    },

    set_fixed_level = function(level) {
      self$settings$fixed_level <- level
      if (!is.null(self$demo)) self$demo$fixed_level <- level
      if (!is.null(private$ws)) try(private$ws$send(subscribe_json(self$settings$site_id, level)), silent = TRUE)
    },

    truth = function() {
      d <- if (!is.null(self$demo)) self$demo$flush_truth() else self$extra_truth[0, ]
      rbind(d, self$extra_truth)
    },

    unacknowledged = function() sum(is.na(self$alerts$ack_at)),

    tracks = function() if (is.null(self$snapshot)) empty_tracks() else self$snapshot$tracks
  ),

  private = list(
    ws = NULL,
    connect = function() {
      s <- self$settings
      pin <- hub_pin(s)
      self$cert <- hub_cert_check(s$hub_url, pin)
      if (nzchar(pin) && !isTRUE(self$cert$ok)) {
        self$link <- "error"; self$link_message <- self$cert$detail
        self$note(paste(self$cert$detail, "- got", self$cert$fingerprint), "error"); self$bump()
        return(invisible(NULL))
      }
      self$link <- "connecting"
      self$link_message <- paste("Connecting to", s$hub_url)
      ws <- tryCatch(websocket::WebSocket$new(s$hub_url, headers = list(`X-Atera-Token` = s$hub_token), autoConnect = FALSE),
                     error = function(e) { self$link <- "error"; self$link_message <- conditionMessage(e); NULL })
      if (is.null(ws)) return(invisible(NULL))
      ws$onOpen(function(event) {
        self$last_message <- as.numeric(Sys.time())
        self$link <- "up"; self$link_message <- paste("Connected to", s$hub_url)
        ws$send(subscribe_json(s$site_id, s$fixed_level))
        self$reset_timing(); self$ping()
        self$note(self$link_message); self$bump()
      })
      ws$onMessage(function(event) self$handle(parse_live_message(event$data)))
      ws$onClose(function(event) {
        self$link <- "down"; self$link_message <- "Hub link closed; retrying in 5 s"; self$note(self$link_message, "warn"); self$bump()
        if (identical(self$mode, "live")) later::later(function() if (identical(self$mode, "live") && self$link != "up") private$connect(), 5)
      })
      ws$onError(function(event) { self$link <- "error"; self$link_message <- event$message %||% "Hub link error"; self$note(self$link_message, "error"); self$bump() })
      private$ws <- ws
      ws$connect()
      private$arm_watchdog()
    },
    arm_watchdog = function() {
      if (isTRUE(private$watchdog_on) || !requireNamespace("later", quietly = TRUE)) return(invisible())
      private$watchdog_on <- TRUE
      check <- function() {
        if (!identical(self$mode, "live")) { private$watchdog_on <- FALSE; return(invisible()) }
        limit <- max(15, 3 * interval_for_level(self$level))
        if (identical(self$link, "up") && !is.na(self$last_message) && as.numeric(Sys.time()) - self$last_message > limit) {
          self$note(sprintf("No message from the hub for %.0f s: reconnecting", as.numeric(Sys.time()) - self$last_message), "warn")
          try(private$ws$close(), silent = TRUE)
        }
        if (identical(self$link, "up")) self$ping()     # every 5 s: round trip and clock offset
        later::later(check, 5)
      }
      later::later(check, 5)
    },
    watchdog_on = FALSE
  )
)
