# =============================================================================
# R/utils_local_creds.R - load the Claude and BigQuery credentials automatically
# (same behaviour as the DaysPlanningFundingTravel reference app).
#
# Folder searched (the first source that works wins; each API is skipped if it
# is already connected):
#   1. C:/111_SecA/_q_api on Windows, or the folder named in LAT_CRED_DIR on any OS
#        BigQuery : any *.json with "type": "service_account" and a private_key
#                   (several: the one whose project_id is the app's project wins, else the newest)
#        Claude   : ap_claude_1_line.txt - first non-empty line = the Anthropic API key
#   2. environment: ATERA_BQ_KEY_FILE / GOOGLE_APPLICATION_CREDENTIALS (BigQuery),
#                   ANTHROPIC_API_KEY (+ CLAUDE_MODEL) (Claude)
#   3. by hand in API Settings (always available, also to switch keys)
#
# Start-up only AUTHENTICATES BigQuery (one quick round trip: bq_auth + list datasets).
# Tables are checked/loaded later, one tab group at a time, when it is opened
# (see R/utils_tables.R and APIManager$bq_open_unit).
#
# Keys are only read. They are never copied, written to BigQuery or files, or
# printed: logs show the file path, the UI shows a masked key at most.
# State lives on the APIManager (api$cred_status) because every browser session
# has its own APIManager.
# =============================================================================

cred_dir_default <- "C:/111_SecA/_q_api"

# The folder chosen in API Settings > Keys Folder is saved here (one line) and wins over the default.
cred_dir_file <- function() file.path(path.expand("~"), "AteraHub", "keys_folder.txt")
cred_dir_saved <- function() {
  f <- cred_dir_file()
  d <- if (file.exists(f)) trimws(tryCatch(readLines(f, n = 1, warn = FALSE), error = function(e) "")) else ""
  if (length(d) && nzchar(d[1])) d[1] else ""
}
cred_dir <- function() {
  d <- Sys.getenv("LAT_CRED_DIR", "")
  if (nzchar(d)) return(d)
  d <- cred_dir_saved()
  if (nzchar(d)) d else if (.Platform$OS.type == "windows") cred_dir_default else ""
}

cred_mask <- function(k) if (is.null(k) || is.na(k) || nchar(k) < 12) "" else paste0(substr(k, 1, 7), "...", substr(k, nchar(k) - 3, nchar(k)))

cred_local <- function(dir = cred_dir(), project = "") {
  out <- list(dir = dir, json_path = NA_character_, json_project = NA_character_, claude_key = NA_character_, notes = character(0))
  if (!nzchar(dir)) { out$notes <- "Not Windows: no local key folder is searched (set LAT_CRED_DIR to use one)."; return(out) }
  if (!dir.exists(dir)) { out$notes <- sprintf("Folder %s not found.", dir); return(out) }

  js <- list.files(dir, pattern = "\\.json$", full.names = TRUE, ignore.case = TRUE)
  info <- lapply(js, function(f) {
    j <- tryCatch(jsonlite::fromJSON(f, simplifyVector = TRUE), error = function(e) NULL)
    if (is.list(j) && identical(j$type, "service_account") && !is.null(j$private_key))
      data.frame(path = f, project = j$project_id %||% "", mtime = as.numeric(file.mtime(f)), stringsAsFactors = FALSE) else NULL
  })
  info <- do.call(rbind, Filter(Negate(is.null), info))
  if (!is.null(info) && nrow(info)) {
    info <- info[order(info$project != project, -info$mtime), , drop = FALSE]
    out$json_path <- info$path[1]; out$json_project <- info$project[1]
    if (nrow(info) > 1) out$notes <- c(out$notes, sprintf("%d service-account keys found; using %s.", nrow(info), basename(info$path[1])))
  } else out$notes <- c(out$notes, sprintf("No service-account .json key in %s.", dir))

  kf <- file.path(dir, "ap_claude_1_line.txt")
  if (file.exists(kf)) {
    k <- trimws(readLines(kf, warn = FALSE)); k <- k[nzchar(k)]
    if (length(k)) out$claude_key <- k[1] else out$notes <- c(out$notes, "ap_claude_1_line.txt is empty.")
  } else out$notes <- c(out$notes, sprintf("No ap_claude_1_line.txt in %s.", dir))
  out
}

cred_status <- function(api) api$cred_status
cred_set_status <- function(api, ...) {   # e.g. cred_set_status(api, bq = "Connected by hand.", bq_failed = FALSE)
  st <- api$cred_status; a <- list(...); for (n in names(a)) st[n] <- list(a[[n]])
  api$cred_status <- st; invisible(st)
}

# Runs the same live check as the Test Connection button right after a key is auto-loaded,
# so the sidebar light turns green without the user pressing anything.
cred_test_claude <- function(api, st, where, mask) {
  r <- tryCatch({ api$test_claude(); NULL }, error = function(e) conditionMessage(e))
  if (is.null(r)) {
    cat("[Keys] Claude API key tested OK (live call to api.anthropic.com)\n")
    st$claude <- sprintf("Key loaded automatically from %s (%s) and tested: connection OK.", where, mask)
    st$claude_failed <- FALSE
  } else {
    cat("[Keys] Claude API key from", where, "failed the live test:", r, "\n")
    st$claude <- sprintf("Key loaded from %s (%s) but the live test failed: %s. Check the key or network and press Test API Connection.", where, mask, r)
    st$claude_failed <- TRUE
  }
  st
}

# Called once per browser session, AFTER the page has been sent (session$onFlushed), BEFORE any tab group is opened.
cred_startup <- function(api) {
  st <- list(dir = cred_dir())
  lc <- tryCatch(cred_local(project = api$bq_project_id), error = function(e) list(notes = conditionMessage(e)))
  if (length(lc$notes)) cat("[Keys]", paste(lc$notes, collapse = " "), "\n")

  if (!is.na(lc$json_path %||% NA) && !isTRUE(api$bq_authenticated)) {
    cat("[Keys] BigQuery key found:", lc$json_path, "- connecting...\n")
    ok <- tryCatch({
      api$set_bigquery_credentials(api$bq_project_id, api$bq_dataset_id)
      api$authenticate_bigquery(json_path = lc$json_path); TRUE
    }, error = function(e) { cat("[Keys] BigQuery key from", lc$json_path, "failed:", conditionMessage(e), "\n"); FALSE })
    st$bq <- if (ok) sprintf("Connected automatically with %s (found in %s).", basename(lc$json_path), lc$dir)
             else sprintf("A key was found (%s) but the connection failed: see the Debug Console. Load another key below.", basename(lc$json_path))
    st$bq_failed <- !ok
  }
  if (!is.na(lc$claude_key %||% NA) && !isTRUE(api$claude_authenticated)) {
    m <- Sys.getenv("CLAUDE_MODEL", ""); api$save_claude_config(lc$claude_key, if (nzchar(m)) m else api$claude_model)
    cat("[Keys] Claude API key taken from", file.path(lc$dir, "ap_claude_1_line.txt"), "(key not printed)\n")
    st <- cred_test_claude(api, st, file.path(lc$dir, "ap_claude_1_line.txt"), cred_mask(lc$claude_key))
  }

  key <- Sys.getenv("ATERA_BQ_KEY_FILE", Sys.getenv("GOOGLE_APPLICATION_CREDENTIALS", ""))
  if (nzchar(key) && file.exists(key) && !isTRUE(api$bq_authenticated)) {
    ok <- tryCatch({ api$set_bigquery_credentials(api$bq_project_id, api$bq_dataset_id); api$authenticate_bigquery(json_path = key); TRUE },
                   error = function(e) { cat("[Keys] BigQuery environment key failed:", conditionMessage(e), "\n"); FALSE })
    if (ok) { st$bq <- sprintf("Connected automatically with the key named in the environment (%s).", basename(key)); st$bq_failed <- FALSE }
  }
  k <- Sys.getenv("ANTHROPIC_API_KEY", "")
  if (nzchar(k) && !isTRUE(api$claude_authenticated)) {
    m <- Sys.getenv("CLAUDE_MODEL", ""); api$save_claude_config(k, if (nzchar(m)) m else api$claude_model)
    st <- cred_test_claude(api, st, "ANTHROPIC_API_KEY", cred_mask(k))
  }
  st$done <- TRUE
  api$cred_status <- st
  st
}

# banner shown at the top of the two configuration tabs
cred_banner <- function(ok, ...) tags$div(
  style = sprintf("background:%s; border:1px solid %s; color:%s; border-radius:8px; padding:8px 10px; margin-bottom:10px; font-size:12.5px;",
                  if (ok) "#ecfdf5" else "#fffbeb", if (ok) "#a7f3d0" else "#fde68a", if (ok) "#065f46" else "#92400e"),
  icon(if (ok) "key" else "circle-info"), " ", ...)
cred_not_found_text <- function(api, what) {
  d <- api$cred_status$dir %||% cred_dir()
  if (nzchar(d)) sprintf("No %s found in %s: load it below.", what, d)
  else sprintf("This is not Windows, so no local key folder is searched: load the %s below.", what)
}

# ---- sidebar box: green = ready, amber = key loaded but not proved, red = missing or failed ----
keys_status_box <- function(id) {
  ns <- NS(id)
  tagList(
    tags$style(HTML(sprintf("#%s:empty::before { content: 'BigQuery: connecting...   Claude: connecting...'; color:#fbbf24; font-size:11.5px; }", ns("lights")))),
    tags$div(class = "bo-side-card",
             tags$div(class = "bo-side-title", "API CONNECTIONS"), uiOutput(ns("lights"))))
}
# Google Drive is configured from files (gd_cred.txt / a service-account .json), so there is nothing to connect:
# the light just says whether it is set up. Re-read at most every 30 seconds, not on every refresh of the box.
# ---------------------------------------------------------------- 1.4.77: BigQuery reads, as they really happen
# The BigQuery light used to say "connected" as soon as the key signed in, even when no table could be read
# (owner, 29 Dec 2026: "never say the connection is OK when it is not"). Every query and table read anywhere in
# the app (all three BigQuery sign-ins use bigrquery) is now recorded here: the light and the console show the
# last real read, and every failure is written to the console with the table and BigQuery's own message.
.hub_bq <- new.env(parent = emptyenv())
.hub_bq$ok <- 0L; .hub_bq$fail <- 0L
hub_bq_where <- function(x) tryCatch({
  if (inherits(x, "bq_table")) paste(x$dataset, x$table, sep = ".") else if (is.character(x)) {
    m <- regmatches(x, regexpr("`[^`]+`", x)); if (length(m)) gsub("`", "", m) else substr(gsub("\\s+", " ", x), 1, 60)
  } else "?" }, error = function(e) "?")
hub_bq_note <- function(what, ok, rows = NA_integer_, secs = NA_real_) {
  now <- Sys.time()
  if (ok) {
    .hub_bq$ok <- .hub_bq$ok + 1L; .hub_bq$last_ok <- list(at = now, what = what, rows = rows)
    if (!is.na(rows)) cat(sprintf("[BigQuery] %s read %s: %d row(s)%s\n", format(now, "%H:%M:%S"), what, as.integer(rows),
                                  if (!is.na(secs)) sprintf(" in %.1f s", secs) else ""))
  } else {
    msg <- gsub("\\s+", " ", geterrmessage()); msg <- sub("^Error[^:]*:\\s*", "", msg); msg <- trimws(sub("^[:[:space:]]+", "", msg))
    .hub_bq$fail <- .hub_bq$fail + 1L; .hub_bq$last_fail <- list(at = now, what = what, msg = substr(msg, 1, 300))
    cat(sprintf("[BigQuery] %s ERROR reading %s: %s\n", format(now, "%H:%M:%S"), what, substr(msg, 1, 300)))
  }
  invisible()
}
hub_bq_trace <- function() {
  if (isTRUE(.hub_bq$traced) || !requireNamespace("bigrquery", quietly = TRUE)) return(invisible(FALSE))
  ns <- asNamespace("bigrquery")
  ok <- tryCatch({
    suppressMessages(trace("bq_table_download", where = ns, print = FALSE,
      tracer = quote(.hub_t0 <- Sys.time()),
      exit = quote(tryCatch({ .r <- returnValue(default = NULL); .f <- get0("hub_bq_note", envir = globalenv())
        if (is.function(.f)) .f(get0("hub_bq_where", envir = globalenv())(x), !is.null(.r), if (is.null(.r)) NA_integer_ else NROW(.r),
                                as.numeric(difftime(Sys.time(), .hub_t0, units = "secs"))) }, error = function(e) NULL))))
    suppressMessages(trace("bq_project_query", where = ns, print = FALSE,
      exit = quote(tryCatch({ if (is.null(returnValue(default = NULL))) { .f <- get0("hub_bq_note", envir = globalenv())
        if (is.function(.f)) .f(get0("hub_bq_where", envir = globalenv())(query), FALSE) } }, error = function(e) NULL))))
    TRUE }, error = function(e) { cat("[BigQuery] read tracking not available:", conditionMessage(e), "\n"); FALSE })
  .hub_bq$traced <- ok; invisible(ok)
}
# what the light says: signed in is not enough, a table must have been read
hub_bq_light <- function(signed_in, failed_signin = FALSE) {
  f <- .hub_bq$last_fail; o <- .hub_bq$last_ok; hm <- function(t) format(t, "%H:%M")
  if (!signed_in) return(list(col = "#ef4444", txt = if (failed_signin) "key found, sign-in failed: see Debug Console" else "not connected: API Settings"))
  if (!is.null(f) && (is.null(o) || f$at >= o$at))
    return(list(col = "#ef4444", txt = sprintf("signed in, but reading %s FAILED at %s: %s", f$what, hm(f$at), substr(f$msg, 1, 110))))
  if (is.null(o)) return(list(col = "#fbbf24", txt = "signed in - no table read yet (tables load when you open their tab)"))
  list(col = "#22c55e", txt = sprintf("connected - last read %s, %s row(s) at %s", o$what, if (is.na(o$rows)) "?" else o$rows, hm(o$at)))
}

# The rest of the connections, each with what it is really doing. grey = not used yet, amber = set up but not proven,
# green = a real call worked, red = it failed (with the reason). Nothing here connects anything: it only reads state.
hub_more_lights <- function(session, kn, dpa) {
  L <- list(); add <- function(name, col, txt) L[[length(L) + 1]] <<- list(name = name, col = col, txt = txt)
  G <- "#22c55e"; A <- "#fbbf24"; R <- "#ef4444"; N <- "#9aa5ad"
  ga <- tryCatch(session$userData$ga$app, error = function(e) NULL)
  if (is.null(ga)) add("Google Analytics", N, "not used yet: opens with Communications & Web") else {
    md <- shiny::isolate(ga$mode); pid <- shiny::isolate(ga$property_id)
    if (identical(md, "live")) add("Google Analytics", G, paste0("live data, GA4 property ", pid))
    else add("Google Analytics", A, "showing DEMO numbers - connect in API Settings > Website Analytics") }
  if (!is.null(kn)) add("BigQuery (Knowledge tabs)", if (isTRUE(kn$bq_connected)) G else A,
                        if (isTRUE(kn$bq_connected)) paste0("connected (", kn$bq_dataset_id %||% kn$bq_dataset %||% "dataset", ")") else "not connected yet")
  if (!is.null(dpa)) add("BigQuery (Plans & Health)", if (isTRUE(dpa$bq_authenticated)) G else A,
                         if (isTRUE(dpa$bq_authenticated)) "connected" else "not connected yet")
  st <- tryCatch(get(".store", envir = CP_ENV), error = function(e) NULL)
  if (!is.null(st)) {
    used <- !is.null(tryCatch(cp5_state$api, error = function(e) NULL))
    if (!used) add("CollaborationPlanning", N, "not used yet: opens with Funding & Projects")
    else if (isTRUE(st$bq_ok)) add("CollaborationPlanning", G, paste0("shared cp_ tables in BigQuery", if (isTRUE(st$sheet_ok)) " + Google Sheet" else ""))
    else add("CollaborationPlanning", R, paste0("not connected", if (nzchar(st$bq_error %||% "")) paste0(": ", substr(st$bq_error, 1, 100)) else ""))
    if (nzchar(st$sheet_error %||% "")) add("CollaborationPlanning sheet", R, substr(st$sheet_error, 1, 110))
  }
  L
}

.gd_light_cache <- new.env(parent = emptyenv())
gd_light_text <- function() {
  now <- Sys.time()
  if (!is.null(.gd_light_cache$at) && as.numeric(difftime(now, .gd_light_cache$at, units = "secs")) < 30)
    return(.gd_light_cache$val)
  v <- tryCatch({
    s <- gd_load_settings()
    sa <- tryCatch(cred_local()$json_path, error = function(e) NA_character_)
    if (isTRUE(gd_configured(s, sa))) list(ok = TRUE, txt = sprintf("set up (%s)", s$auth_mode %||% "service account"))
    # Not set up only means the Drive API is not connected. Saving still works: the Save bars write to the save
    # folder, and a mounted Drive (G:\My Drive\...) is just a folder. Say so, or the light reads like a fault
    # when nothing is wrong (owner, 18 Dec 2026).
    else list(ok = FALSE, txt = "API not set up - saving to a folder still works")
  }, error = function(e) list(ok = FALSE, txt = "could not be read: see the Debug Console"))
  .gd_light_cache$at <- now; .gd_light_cache$val <- v
  v
}

keys_status_wire <- function(id, api) moduleServer(id, function(input, output, session) {
  output$lights <- renderUI({
    st <- api$cred_status
    connecting <- !isTRUE(st$done)     # the start-up connect has not finished yet
    bq <- isTRUE(api$bq_authenticated); cl <- isTRUE(api$claude_authenticated); t <- api$claude_tested
    # the api fields are plain R6 fields, not reactive: re-check regularly (fast while something is still settling)
    invalidateLater(if (connecting || (cl && is.na(t %||% NA))) 700 else 3000)
    if (connecting) return(tagList(
      tags$div(class = "bo-light", icon("spinner", class = "fa-spin", style = "color:#fbbf24;"), tags$span(tags$b("BigQuery: "), "connecting...")),
      tags$div(class = "bo-light", icon("spinner", class = "fa-spin", style = "color:#fbbf24;"), tags$span(tags$b("Claude: "), "connecting..."))))
    light <- function(name, col, txt) tags$div(class = "bo-light",
      tags$span(class = "bo-dot", style = sprintf("background:%s;", col)), tags$span(tags$b(paste0(name, ": ")), txt))
    # Titan, OpenAI and Slack: shown here too (owner, 18 Dec 2026), with what they are doing. They connect only
    # when their own tab group is opened, so "waiting" is the normal state until then - not a problem.
    # grey = waiting for its tab group, amber = connecting, green = connected, red = tried and failed.
    others <- lapply(names(AUTO_KEY_LABELS), function(w) {
      state <- auto_keys_state(api, w); detail <- auto_keys_detail(api, w)
      col <- switch(state, ok = "#22c55e", connecting = "#fbbf24", failed = "#ef4444", none = "#ef4444", "#9aa5ad")
      txt <- switch(state,
                    ok = detail,
                    connecting = "connecting...",
                    failed = paste0("failed - ", detail),
                    none = detail,
                    "waiting: opens with its tab group")
      if (identical(state, "connecting"))
        tags$div(class = "bo-light", icon("spinner", class = "fa-spin", style = "color:#fbbf24;"),
                 tags$span(tags$b(paste0(AUTO_KEY_LABELS[[w]], ": ")), "connecting..."))
      else light(AUTO_KEY_LABELS[[w]], col, txt)
    })
    # 1.4.34: the app has three BigQuery sign-ins (API Settings, the Knowledge tabs, Plans & Health). Green only
    # when the main one is connected; the other two get their own line when they are not, so a failure shows.
    kn <- tryCatch(session$userData$bns$api, error = function(e) NULL)
    dps <- session$userData$dpet_bq_state; dpa <- session$userData$dpet_api
    sub_lights <- if (bq) tagList(
      if (!is.null(kn) && !isTRUE(kn$bq_connected))
        light("BigQuery (Knowledge tabs)", "#fbbf24", "not connected (yet) - if it stays, see API Settings > Debug Console"),
      if (!is.null(dps) && !is.null(dps$fail_msg) && !isTRUE(dpa$bq_authenticated))
        light("BigQuery (Plans & Health)", "#ef4444", paste0("failed - ", substr(dps$fail_msg, 1, 120))))
    tagList(
      { h <- hub_bq_light(bq, isTRUE(st$bq_failed)); light("BigQuery", h$col, h$txt) },
      sub_lights,
      light("Claude", if (cl && isTRUE(t)) "#22c55e" else if (cl && is.na(t %||% NA)) "#fbbf24" else "#ef4444",
            if (!cl) "no key: API Settings" else if (isTRUE(t)) "ready (tested)" else if (is.na(t %||% NA)) "key loaded, not tested yet" else "test failed"),
      others,
      { g <- gd_light_text(); light("Google Drive", if (isTRUE(g$ok)) "#22c55e" else "#9aa5ad", g$txt) },
      # 1.4.78: every other connection the app uses, in a part that opens and closes (owner, 29 Dec 2026)
      { more <- hub_more_lights(session, kn, dpa)
        n_bad <- sum(vapply(more, function(x) identical(x$col, "#ef4444"), TRUE))
        tags$details(class = "bo-more", style = "margin-top:6px;", open = if (n_bad > 0) NA else NULL,
          tags$summary(style = "cursor:pointer; font-size:11.5px; color:#b2e0db; font-weight:700;",
                       sprintf("Other connections (%d)%s", length(more), if (n_bad) sprintf(" - %d need attention", n_bad) else "")),
          lapply(more, function(x) light(x$name, x$col, x$txt))) })
  })
})

# ------------------------------------------------------------------ gd_cred.txt (Google Drive, free Google account)
# <keys folder>/gd_cred.txt - one value per line, name=value (or name: value); # comments ignored. Also accepts the
# OAuth client JSON downloaded from Google Cloud ({"installed": {"client_id": ..., "client_secret": ...}}).
#   client_id=1234-abc.apps.googleusercontent.com
#   client_secret=GOCSPX-...
#   refresh_token=1//0...        (filled by "Sign in with Google"; may be left empty at first)
# Same file and format as the phone app (Internal storage > SecA/_q_api/gd_cred.txt).
GD_CRED_FILE <- "gd_cred.txt"
GD_CRED_KEYS <- c("client_id", "client_secret", "refresh_token", "account_email", "root_folder", "app_folder")
GD_CRED_TEMPLATE <- c(
  "# Google Drive sign-in for Atera Operations Hub (personal / free Google account).",
  "# One value per line: name=value. No quotes needed. Lines starting with # are ignored.",
  "# client_id and client_secret: Google Cloud > APIs & Services > Credentials > OAuth client ID",
  "#   of type \"TVs and Limited Input devices\".",
  "# refresh_token: leave empty - the app fills it after \"Sign in with Google\" (or paste one made elsewhere).",
  "client_id=", "client_secret=", "refresh_token=",
  "# Optional: account_email=you@gmail.com   root_folder=<folder id or link>   app_folder=AteraOperationsHub")

gd_cred_path <- function(dir = cred_dir()) if (nzchar(dir %||% "")) file.path(dir, GD_CRED_FILE) else ""

gd_cred_parse <- function(lines) {
  out <- list()
  txt <- trimws(sub("^﻿", "", paste(lines, collapse = "\n")))
  if (startsWith(txt, "{")) {
    j <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = TRUE), error = function(e) NULL)
    if (is.list(j)) {
      m <- if (is.list(j$installed)) j$installed else if (is.list(j$web)) j$web else j
      for (k in GD_CRED_KEYS) { v <- trimws(as.character(m[[k]] %||% j[[k]] %||% "")); if (length(v) == 1 && nzchar(v)) out[[k]] <- v }
      return(out)
    }
  }
  for (l in trimws(strsplit(txt, "\r?\n")[[1]])) {
    if (!nzchar(l) || startsWith(l, "#")) next
    m <- regmatches(l, regexec("^([A-Za-z_ ]+?)\\s*[=:]\\s*(.*)$", l))[[1]]
    if (length(m) < 3) next
    k <- gsub(" ", "_", tolower(trimws(m[2]))); v <- trimws(m[3])
    if (nchar(v) >= 2 && ((startsWith(v, "\"") && endsWith(v, "\"")) || (startsWith(v, "'") && endsWith(v, "'")))) v <- trimws(substr(v, 2, nchar(v) - 1))
    if (k %in% GD_CRED_KEYS && nzchar(v)) out[[k]] <- v
  }
  out
}

gd_cred_read <- function(dir = cred_dir()) {
  p <- gd_cred_path(dir)
  if (!nzchar(p) || !file.exists(p)) return(NULL)
  tryCatch(gd_cred_parse(readLines(p, warn = FALSE, encoding = "UTF-8")), error = function(e) { cat("[Keys]", p, "could not be read:", conditionMessage(e), "\n"); NULL })
}

# Updates (or adds) values in gd_cred.txt, keeping the person's own lines and comments.
gd_cred_write <- function(values, dir = cred_dir()) {
  p <- gd_cred_path(dir)
  if (!nzchar(p)) stop("No keys folder: set it in API Settings > Keys Folder.")
  lines <- if (file.exists(p)) readLines(p, warn = FALSE, encoding = "UTF-8") else GD_CRED_TEMPLATE
  if (length(lines) && startsWith(trimws(lines[1]), "{")) { values <- utils::modifyList(gd_cred_parse(lines), values); lines <- GD_CRED_TEMPLATE }
  for (k in names(values)) {
    v <- as.character(values[[k]] %||% ""); if (!nzchar(v) && k != "refresh_token") next
    i <- grep(sprintf("^\\s*%s\\s*[=:]", k), lines, ignore.case = TRUE)
    if (length(i)) lines[i[1]] <- paste0(k, "=", v) else lines <- c(lines, paste0(k, "=", v))
  }
  writeLines(lines, p, useBytes = TRUE)
  cat("[Keys] Google Drive sign-in written to", p, "\n")
  invisible(p)
}
