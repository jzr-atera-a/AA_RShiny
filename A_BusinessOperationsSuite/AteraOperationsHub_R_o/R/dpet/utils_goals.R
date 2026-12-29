# R/dpet/utils_goals.R (1.4.69) - Plans & Calendar > Goals: annual goals, monthly plans, weekly plans and the optional
# links from day plans, workouts, travel, events and commitments. Stored in BigQuery next to the planning tables
# (<project>.<dataset>, normally atera-2.business_strategy):
#   goals_annual   one row per saved version of an annual goal (official or unofficial)
#   goal_annexes   changes to an annual goal written as annexes (official goals after 31 January)
#   goals_monthly  one row per saved version of a monthly plan; annual_goal_ids = the annual goals it serves (1 or more)
#   goals_weekly   one row per saved version of a weekly plan; monthly_plan_ids = the monthly plans it serves (1 or more)
#   goal_links     optional link from a planner item (day plan, workout, travel item, event, commitment) to goals
# Every save APPENDS a row (version + 1): nothing is overwritten, so the history of each goal stays. The current
# state of an item is its highest version. Removing = status "Dropped".
# Rules:
#   * an official goal can be changed until 31 January of its year; after that its words are fixed and every change
#     (and a new status) is added as a numbered annex. Unofficial goals can be changed at any time.
#   * new official goals can be added until 31 January; after that new goals are unofficial.
#   * a monthly plan must serve at least one annual goal of its year; a weekly plan must serve at least one monthly
#     plan of a month the week touches. The planners' link is optional; a weekly plan brings its monthly plans and
#     annual goals with it.

GOAL_TABLES <- c(annual = "goals_annual", annex = "goal_annexes", monthly = "goals_monthly", weekly = "goals_weekly", links = "goal_links",
                 dev = "goal_dev_areas",       # 1.4.70: the personal development areas each annual goal serves (latest row per goal wins)
                 subs = "goal_dev_subareas",   # 1.4.70: your own subcategories of each area (year = 0: they last across years; versioned)
                 plan_subs = "goal_plan_subareas")   # 1.4.70: the subcategories a monthly or weekly plan serves (latest row per plan wins)
GOAL_STATUS <- c("Not started", "On track", "At risk", "Behind", "Achieved", "Dropped")
GOAL_AREAS  <- c("Business", "Product", "Clients", "Funding", "Learning", "Health", "Finance", "Personal", "Other")
GOAL_SOURCES <- c(day_scheduler = "Day plan", exercise_log = "Workout", plan_items = "Travel", city_events = "Event", monthly_commitments = "Commitment")
GOAL_COLS <- list(
  annual  = c("goal_id", "version", "created_at", "year", "goal_type", "area", "title", "description", "success_measure", "target", "priority", "status", "change_note"),
  annex   = c("annex_id", "goal_id", "annex_no", "created_at", "year", "annex_date", "change_text", "reason", "new_status"),
  monthly = c("plan_id", "version", "created_at", "year", "month", "title", "description", "success_measure", "status", "annual_goal_ids", "change_note"),
  weekly  = c("plan_id", "version", "created_at", "year", "week_label", "week_start", "title", "description", "success_measure", "status", "monthly_plan_ids", "change_note"),
  links   = c("link_id", "created_at", "year", "source_table", "source_key", "source_label", "source_date", "weekly_plan_ids", "monthly_plan_ids", "annual_goal_ids", "active"),
  dev     = c("link_id", "created_at", "year", "goal_id", "areas"),
  subs    = c("sub_id", "version", "created_at", "year", "area_id", "name", "description", "active", "change_note"),
  plan_subs = c("link_id", "created_at", "year", "plan_table", "plan_id", "sub_ids"))
GOALS_SUB_YEAR <- 0L   # subcategories are not tied to a year
GOALS_OFFICIAL_MAX <- 12L   # 1.4.70: the official goals of a year

# 1.4.70: Health Tracker > Personal Development - the 16 areas (seed/personal_development.json, shared with the phone)
goals_dev_content <- function() {
  if (is.null(GOALS_STATE$dev)) {
    c0 <- c(file.path(getwd(), "seed", "personal_development.json"), file.path(Sys.getenv("HUB_ROOT", "."), "seed", "personal_development.json"))
    f <- c0[file.exists(c0)][1]; if (is.na(f)) stop("seed/personal_development.json is missing")
    GOALS_STATE$dev <- jsonlite::fromJSON(f, simplifyVector = FALSE)
  }
  GOALS_STATE$dev
}
goals_dev_areas <- function() { a <- goals_dev_content()$areas; setNames(vapply(a, function(x) x$name, ""), vapply(a, function(x) x$id, "")) }   # id -> name, in order
GOAL_INT <- c("version", "year", "annex_no")

goals_connected <- function(m) isTRUE(m$bq_authenticated)   # the goals tables live in BigQuery (tests replace this)
goals_today <- function() as.Date(getOption("atera.goals_today", Sys.Date()))   # tests set the date
goals_lock_date <- function(year) as.Date(sprintf("%d-01-31", as.integer(year)))
goals_default_year <- function(today = goals_today()) { y <- as.integer(format(today, "%Y")); if (as.integer(format(today, "%m")) == 12) y + 1L else y }
goals_locked <- function(goal_type, year, today = goals_today()) identical(goal_type, "official") && today > goals_lock_date(year)

# ---- storage (BigQuery; GOALS_IO is swapped for an in-memory store in tests) -------------------------------------
goals_full <- function(m, k) sprintf("%s.%s.%s", m$bq_project_id, m$bq_dataset_id, GOAL_TABLES[[k]])
goals_ddl <- function(m, k) {
  cols <- GOAL_COLS[[k]]
  type <- vapply(cols, function(c) if (c %in% GOAL_INT) "INTEGER" else if (c == "created_at") "TIMESTAMP" else if (c == "active") "BOOL" else "STRING", "")
  sprintf("CREATE TABLE IF NOT EXISTS `%s` (%s)", goals_full(m, k), paste(cols, type, collapse = ", "))
}
if (!exists("GOALS_STATE", inherits = FALSE)) GOALS_STATE <- new.env()
GOALS_IO <- list(
  ready = function(m) {   # the goals tables, once per connection (CREATE TABLE IF NOT EXISTS never alters or drops anything)
    key <- paste(m$bq_project_id, m$bq_dataset_id); if (isTRUE(GOALS_STATE[[key]])) return(TRUE)
    if (!goals_connected(m)) stop("BigQuery is not connected (API Settings).")
    t0 <- Sys.time(); try(m$bq_note_status("Goals", "checking", sprintf("checking %d goals tables...", length(GOAL_TABLES))), silent = TRUE)
    for (k in names(GOAL_TABLES)) bigrquery::bq_project_query(m$bq_project_id, goals_ddl(m, k))
    GOALS_STATE[[key]] <- TRUE
    try(m$bq_note_status("Goals", "ready", sprintf("%d table(s) ready in %.1f s", length(GOAL_TABLES), as.numeric(difftime(Sys.time(), t0, units = "secs")))), silent = TRUE)
    cat(sprintf("\u2713 [BigQuery] goals tables ready (%s)\n", paste(GOAL_TABLES, collapse = ", ")))
    TRUE },
  read = function(m, k, year) {
    GOALS_IO$ready(m)
    q <- sprintf("SELECT * FROM `%s` WHERE year = %d", goals_full(m, k), as.integer(year))
    bigrquery::bq_table_download(bigrquery::bq_project_query(m$bq_project_id, q)) },
  append = function(m, k, df) {
    GOALS_IO$ready(m)
    df$created_at <- as.POSIXct(df$created_at, tz = "UTC", format = "%Y-%m-%d %H:%M:%OS")   # the column is TIMESTAMP (text would be refused as a type change)
    for (c in intersect(GOAL_INT, names(df))) df[[c]] <- as.integer(df[[c]])
    bigrquery::bq_table_upload(bigrquery::bq_table(m$bq_project_id, m$bq_dataset_id, GOAL_TABLES[[k]]), df,
                               create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")
    cat(sprintf("\u2705 [BigQuery] %s: %d row(s) added\n", GOAL_TABLES[[k]], nrow(df)))
    invisible(TRUE) })

goals_empty <- function(k) { cols <- GOAL_COLS[[k]]
  df <- as.data.frame(setNames(lapply(cols, function(c) if (c %in% GOAL_INT) integer(0) else if (c == "active") logical(0) else character(0)), cols), stringsAsFactors = FALSE)
  df }
goals_shape <- function(df, k) {   # same columns and types whatever BigQuery returned
  out <- goals_empty(k); if (is.null(df) || !NROW(df)) return(out)
  df <- as.data.frame(df, stringsAsFactors = FALSE)
  for (c in GOAL_COLS[[k]]) { v <- if (c %in% names(df)) df[[c]] else rep(NA, nrow(df))
    df[[c]] <- if (c %in% GOAL_INT) as.integer(v) else if (c == "active") as.logical(v) else { v <- as.character(v); v[is.na(v)] <- ""; v } }
  df[, GOAL_COLS[[k]], drop = FALSE]
}
# rows of one year; for versioned tables, only each item's latest version
goals_load <- function(m, k, year) {
  df <- goals_shape(GOALS_IO$read(m, k, year), k)
  idc <- switch(k, annual = "goal_id", monthly = "plan_id", weekly = "plan_id", subs = "sub_id", NULL)
  if (!is.null(idc) && nrow(df)) { df <- df[order(df[[idc]], -df$version), , drop = FALSE]; df <- df[!duplicated(df[[idc]]), , drop = FALSE] }
  if (k == "links" && nrow(df)) { df <- df[order(df$source_table, df$source_key, df$link_id, decreasing = TRUE), , drop = FALSE]   # latest wins: link_id starts with a fixed-width ms clock
    df <- df[!duplicated(paste(df$source_table, df$source_key)), , drop = FALSE]; df <- df[df$active %in% TRUE, , drop = FALSE] }
  if (k == "plan_subs" && nrow(df)) { df <- df[order(df$plan_table, df$plan_id, df$link_id, decreasing = TRUE), , drop = FALSE]; df <- df[!duplicated(paste(df$plan_table, df$plan_id)), , drop = FALSE] }
  if (k == "dev" && nrow(df)) { df <- df[order(df$goal_id, df$link_id, decreasing = TRUE), , drop = FALSE]; df <- df[!duplicated(df$goal_id), , drop = FALSE] }
  rownames(df) <- NULL; df
}
goals_ids <- function(x) { x <- trimws(unlist(strsplit(paste(x, collapse = ","), ",", fixed = TRUE))); unique(x[nzchar(x)]) }
goals_next_id <- function(existing, prefix) { n <- suppressWarnings(as.integer(sub(paste0("^", prefix), "", existing[startsWith(existing, prefix)])))
  sprintf("%s%02d", prefix, max(c(0L, n), na.rm = TRUE) + 1L) }
goals_now <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%OS3", tz = "UTC")   # ms: a link and its removal in the same second
goals_row <- function(k, vals) { df <- goals_empty(k); df[1, ] <- NA
  for (c in names(vals)) df[[c]] <- if (c %in% GOAL_INT) as.integer(vals[[c]]) else if (c == "active") as.logical(vals[[c]]) else as.character(vals[[c]] %||% "")
  for (c in GOAL_COLS[[k]]) if (is.na(df[[c]][1]) && !(c %in% c(GOAL_INT, "active"))) df[[c]] <- ""
  df$created_at <- goals_now(); df }
GOALS_STATE$last_ms <- 0
goals_link_id <- function() { ms <- max(floor(as.numeric(Sys.time()) * 1000), GOALS_STATE$last_ms + 1); GOALS_STATE$last_ms <- ms; sprintf("GL-%015.0f", ms) }   # strictly increasing
goals_week_label <- function(d) { d <- as.Date(d); sprintf("%s-W%s", format(d, "%G"), format(d, "%V")) }
goals_monday <- function(d) { d <- as.Date(d); d - (as.integer(format(d, "%u")) - 1L) }
goals_week_months <- function(week_start) unique(format(as.Date(week_start) + 0:6, "%Y-%m"))

# ---- saving, with the rules ------------------------------------------------------------------------------------
# Annual goal: new (goal_id NULL) or a new version. Returns the goal_id.
goals_save_annual <- function(m, year, f, goal_id = NULL, today = goals_today()) {
  year <- as.integer(year); title <- trimws(f$title %||% "")
  if (!nzchar(title)) stop("Give the goal a title.")
  type <- f$goal_type %||% "official"; if (!type %in% c("official", "unofficial")) stop("Type must be official or unofficial.")
  cur <- goals_load(m, "annual", year)
  was_official <- !is.null(goal_id) && nzchar(goal_id) && identical(cur$goal_type[match(goal_id, cur$goal_id)], "official")
  if (type == "official" && !was_official && sum(cur$goal_type == "official" & cur$status != "Dropped") >= GOALS_OFFICIAL_MAX)   # 1.4.70: 12 at most
    stop(sprintf("There are already %d official goals for %d. Drop one first, or add this as an unofficial goal.", GOALS_OFFICIAL_MAX, year))
  if (is.null(goal_id) || !nzchar(goal_id)) {
    if (type == "official" && today > goals_lock_date(year))
      stop(sprintf("Official %d goals were fixed on %s. Add this one as an unofficial goal.", year, format(goals_lock_date(year), "%d %B %Y")))
    goal_id <- goals_next_id(cur$goal_id, sprintf("AG-%d-", year)); ver <- 1L
  } else {
    old <- cur[cur$goal_id == goal_id, , drop = FALSE]; if (!nrow(old)) stop("That goal was not found for ", year, ".")
    if (goals_locked(old$goal_type, year, today))
      stop(sprintf("Official goals can be changed until %s. Add the change as an annex instead.", format(goals_lock_date(year), "%d %B %Y")))
    if (old$goal_type == "unofficial" && type == "official" && today > goals_lock_date(year)) stop("After 31 January an unofficial goal cannot become official.")
    ver <- old$version + 1L
  }
  areas <- goals_check_areas(f[["areas"]], type)   # 1.4.70: an official goal serves at least one personal development area (checked after the lock)
  GOALS_IO$append(m, "annual", goals_row("annual", list(goal_id = goal_id, version = ver, year = year, goal_type = type, area = f[["area"]] %||% "", title = title,
    description = trimws(f$description %||% ""), success_measure = trimws(f$success_measure %||% ""), target = trimws(f$target %||% ""),
    priority = f$priority %||% "Medium", status = f$status %||% "Not started", change_note = if (ver == 1L) "created" else trimws(f$change_note %||% "edited"))))
  goals_write_areas(m, year, goal_id, areas)
  goal_id
}
# 1.4.70: the areas of a goal --------------------------------------------------------------------------------------
goals_check_areas <- function(areas, goal_type) {
  a <- goals_ids(areas); bad <- setdiff(a, names(goals_dev_areas()))
  if (length(bad)) stop("Unknown personal development area: ", paste(bad, collapse = ", "))
  if (identical(goal_type, "official") && !length(a)) stop("An official goal must serve at least one personal development area: tick one or more.")
  a[order(match(a, names(goals_dev_areas())))]
}
goals_write_areas <- function(m, year, goal_id, areas) {   # only when they changed
  cur <- goals_load(m, "dev", year); old <- goals_ids(cur$areas[cur$goal_id == goal_id])
  if (identical(sort(old), sort(areas))) return(invisible(FALSE))
  GOALS_IO$append(m, "dev", goals_row("dev", list(link_id = sub("^GL-", "GD-", goals_link_id()), year = year, goal_id = goal_id, areas = paste(areas, collapse = ","))))
  invisible(TRUE)
}
# From Health Tracker > Personal Development: set the areas of one goal (official goals: until 31 January, then by annex).
goals_set_areas <- function(m, year, goal_id, areas, today = goals_today()) {
  year <- as.integer(year); g <- goals_load(m, "annual", year); g <- g[g$goal_id == goal_id, , drop = FALSE]
  if (!nrow(g)) stop("That goal was not found for ", year, ".")
  if (goals_locked(g$goal_type, year, today)) stop(sprintf("Official goals are fixed since %s: change their areas with an annex (Annual Goals).", format(goals_lock_date(year), "%d %B %Y")))
  goals_write_areas(m, year, goal_id, goals_check_areas(areas, g$goal_type))
}
goals_areas_map <- function(dev) setNames(lapply(dev$goal_id, function(g) goals_ids(dev$areas[dev$goal_id == g])), dev$goal_id)
# Coverage of the year: per area the official and unofficial goals serving it; areas no official goal serves; official goals with no area.
goals_coverage <- function(t) {
  ar <- goals_dev_areas(); A <- t$annual[t$annual$status != "Dropped", , drop = FALSE]; mp <- t$areas %||% list()
  of <- A$goal_id[A$goal_type == "official"]; un <- A$goal_id[A$goal_type == "unofficial"]
  by_area <- lapply(names(ar), function(a) list(official = of[vapply(of, function(g) a %in% (mp[[g]] %||% character(0)), TRUE)],
                                                unofficial = un[vapply(un, function(g) a %in% (mp[[g]] %||% character(0)), TRUE)]))
  names(by_area) <- names(ar)
  missing <- names(ar)[vapply(by_area, function(x) !length(x$official), TRUE)]
  list(areas = ar, by_area = by_area, n_official = length(of), missing = missing,
       no_area = of[vapply(of, function(g) !length(mp[[g]] %||% character(0)), TRUE)],
       complete = length(of) == GOALS_OFFICIAL_MAX && !length(missing) && !any(vapply(of, function(g) !length(mp[[g]] %||% character(0)), TRUE)))
}
goals_coverage_html <- function(cv) {
  esc <- function(x) htmltools::htmlEscape(x)
  head <- sprintf('<div class="gl-lock %s">%s</div>', if (cv$complete) "gl-open" else "gl-closed",
    if (cv$complete) sprintf("All %d personal development areas are served by the %d official goals.", length(cv$areas), GOALS_OFFICIAL_MAX)
    else paste0(sprintf("Official goals: %d of %d. Areas served: %d of %d.", cv$n_official, GOALS_OFFICIAL_MAX, length(cv$areas) - length(cv$missing), length(cv$areas)),
                if (length(cv$missing)) paste0(" Not served yet: ", esc(paste(cv$areas[cv$missing], collapse = ", ")), ".") else "",
                if (length(cv$no_area)) paste0(" Official goals with no area: ", esc(paste(cv$no_area, collapse = ", ")), ".") else ""))
  chips <- paste(vapply(names(cv$areas), function(a) { x <- cv$by_area[[a]]; ok <- length(x$official) > 0
    sprintf('<span class="gl-area %s" title="%s">%s <b>%d</b></span>', if (ok) "gl-area-ok" else "gl-area-no", esc(paste(c(x$official, x$unofficial), collapse = ", ")),
            esc(cv$areas[[a]]), length(x$official)) }, ""), collapse = "")
  paste0(head, '<div class="gl-areas">', chips, '</div>')
}
# Annex: allowed for any goal at any time. A new status is also written as a new version of the goal (words unchanged).
goals_add_annex <- function(m, year, goal_id, change_text, reason = "", new_status = "", today = goals_today(), new_areas = NULL) {
  year <- as.integer(year); change_text <- trimws(change_text %||% "")
  if (!nzchar(change_text)) stop("Write what changes in the annex.")
  cur <- goals_load(m, "annual", year); old <- cur[cur$goal_id == goal_id, , drop = FALSE]; if (!nrow(old)) stop("That goal was not found for ", year, ".")
  if (!is.null(new_areas) && length(goals_ids(new_areas))) goals_check_areas(new_areas, old$goal_type)   # refuse before anything is written
  ax <- goals_shape(GOALS_IO$read(m, "annex", year), "annex"); n <- sum(ax$goal_id == goal_id) + 1L
  GOALS_IO$append(m, "annex", goals_row("annex", list(annex_id = sprintf("%s-A%02d", goal_id, n), goal_id = goal_id, annex_no = n, year = year,
    annex_date = format(today), change_text = change_text, reason = trimws(reason %||% ""), new_status = new_status %||% "")))
  if (nzchar(new_status %||% "") && !identical(new_status, old$status)) {
    o <- as.list(old[1, ]); o$version <- old$version + 1L; o$status <- new_status; o$change_note <- sprintf("annex %d: status %s", n, new_status)
    GOALS_IO$append(m, "annual", goals_row("annual", o[setdiff(names(o), "created_at")]))
  }
  if (!is.null(new_areas) && length(goals_ids(new_areas))) goals_write_areas(m, year, goal_id, goals_check_areas(new_areas, old$goal_type))   # 1.4.70: areas change by annex
  sprintf("%s-A%02d", goal_id, n)
}
goals_save_monthly <- function(m, year, f, plan_id = NULL) {
  year <- as.integer(year); title <- trimws(f$title %||% ""); month <- f$month %||% ""
  if (!nzchar(title)) stop("Give the monthly plan a title.")
  if (!grepl(sprintf("^%d-(0[1-9]|1[0-2])$", year), month)) stop(sprintf("Pick a month of %d.", year))
  ag <- goals_ids(f$annual_goal_ids); if (!length(ag)) stop("A monthly plan must serve at least one annual goal: pick one.")
  ann <- goals_load(m, "annual", year); bad <- setdiff(ag, ann$goal_id[ann$status != "Dropped"])
  if (length(bad)) stop("Not an active annual goal of ", year, ": ", paste(bad, collapse = ", "))
  subs <- goals_check_subs(m, f[["sub_ids"]])   # 1.4.70: optional personal development subcategories
  cur <- goals_load(m, "monthly", year)
  if (is.null(plan_id) || !nzchar(plan_id)) { plan_id <- goals_next_id(cur$plan_id, sprintf("MP-%s-", month)); ver <- 1L }
  else { old <- cur[cur$plan_id == plan_id, , drop = FALSE]; if (!nrow(old)) stop("That monthly plan was not found."); ver <- old$version + 1L }
  GOALS_IO$append(m, "monthly", goals_row("monthly", list(plan_id = plan_id, version = ver, year = year, month = month, title = title,
    description = trimws(f$description %||% ""), success_measure = trimws(f$success_measure %||% ""), status = f$status %||% "Not started",
    annual_goal_ids = paste(ag, collapse = ","), change_note = if (ver == 1L) "created" else "edited")))
  goals_write_plan_subs(m, year, "monthly", plan_id, subs)
  plan_id
}
goals_save_weekly <- function(m, f, plan_id = NULL) {
  title <- trimws(f$title %||% ""); if (!nzchar(title)) stop("Give the weekly plan a title.")
  ws <- tryCatch(goals_monday(f$week_start), error = function(e) NA); if (is.na(ws)) stop("Pick the week.")
  wl <- goals_week_label(ws); year <- as.integer(substr(wl, 1, 4))
  mp <- goals_ids(f$monthly_plan_ids); if (!length(mp)) stop("A weekly plan must serve at least one monthly plan: pick one.")
  mon <- do.call(rbind, lapply(unique(as.integer(substr(goals_week_months(ws), 1, 4))), function(y) goals_load(m, "monthly", y)))
  ok <- mon$plan_id[mon$status != "Dropped" & mon$month %in% goals_week_months(ws)]
  bad <- setdiff(mp, ok); if (length(bad)) stop("Not an active monthly plan of a month this week touches (", paste(goals_week_months(ws), collapse = ", "), "): ", paste(bad, collapse = ", "))
  subs <- goals_check_subs(m, f[["sub_ids"]])   # 1.4.70
  cur <- goals_load(m, "weekly", year)
  if (is.null(plan_id) || !nzchar(plan_id)) { plan_id <- goals_next_id(cur$plan_id, sprintf("WP-%s-", wl)); ver <- 1L }
  else { old <- cur[cur$plan_id == plan_id, , drop = FALSE]; if (!nrow(old)) stop("That weekly plan was not found."); ver <- old$version + 1L }
  GOALS_IO$append(m, "weekly", goals_row("weekly", list(plan_id = plan_id, version = ver, year = year, week_label = wl, week_start = format(ws),
    title = title, description = trimws(f$description %||% ""), success_measure = trimws(f$success_measure %||% ""), status = f$status %||% "Not started",
    monthly_plan_ids = paste(mp, collapse = ","), change_note = if (ver == 1L) "created" else "edited")))
  goals_write_plan_subs(m, year, "weekly", plan_id, subs)
  plan_id
}

# ---- 1.4.70: personal development subcategories (yours, under the 16 areas) -------------------------------------
# Only the 16 areas map to annual goals. Subcategories are optional and map to monthly and weekly plans.
goals_subs <- function(m, all = FALSE) { s <- goals_load(m, "subs", GOALS_SUB_YEAR); if (all) s else s[s$active %in% TRUE, , drop = FALSE] }
goals_save_sub <- function(m, area_id, name, description = "", sub_id = NULL, active = TRUE) {
  name <- trimws(name %||% ""); if (!nzchar(name)) stop("Give the subcategory a name.")
  if (!area_id %in% names(goals_dev_areas())) stop("Unknown personal development area: ", area_id)
  cur <- goals_subs(m, all = TRUE); new <- is.null(sub_id) || !nzchar(sub_id)
  if (!new) { old <- cur[cur$sub_id == sub_id, , drop = FALSE]; if (!nrow(old)) stop("That subcategory was not found."); area_id <- old$area_id }
  same <- cur[cur$active %in% TRUE & cur$area_id == area_id & tolower(cur$name) == tolower(name) & (new | cur$sub_id != (sub_id %||% "")), , drop = FALSE]
  if (isTRUE(active) && nrow(same)) stop(sprintf("%s already has a subcategory called '%s' (%s).", goals_dev_areas()[[area_id]], same$name[1], same$sub_id[1]))
  if (new) { sub_id <- goals_next_id(cur$sub_id, sprintf("SC-%s-", area_id)); ver <- 1L } else ver <- old$version + 1L
  GOALS_IO$append(m, "subs", goals_row("subs", list(sub_id = sub_id, version = ver, year = GOALS_SUB_YEAR, area_id = area_id, name = name,
    description = trimws(description %||% ""), active = isTRUE(active), change_note = if (ver == 1L) "created" else if (isTRUE(active)) "edited" else "removed")))
  sub_id
}
goals_check_subs <- function(m, ids) {
  ids <- goals_ids(ids); if (!length(ids)) return(character(0))
  bad <- setdiff(ids, goals_subs(m)$sub_id); if (length(bad)) stop("Not an active personal development subcategory: ", paste(bad, collapse = ", "))
  ids
}
goals_write_plan_subs <- function(m, year, plan_table, plan_id, ids) {   # only when they changed
  cur <- goals_load(m, "plan_subs", year); old <- goals_ids(cur$sub_ids[cur$plan_table == plan_table & cur$plan_id == plan_id])
  if (identical(sort(old), sort(ids))) return(invisible(FALSE))
  GOALS_IO$append(m, "plan_subs", goals_row("plan_subs", list(link_id = sub("^GL-", "GS-", goals_link_id()), year = year, plan_table = plan_table, plan_id = plan_id, sub_ids = paste(ids, collapse = ","))))
  invisible(TRUE)
}
# "Area > Subcategory" labels for pickers, in area order
goals_sub_choices <- function(subs) {
  if (!nrow(subs)) return(character(0)); ar <- goals_dev_areas(); subs <- subs[order(match(subs$area_id, names(ar)), tolower(subs$name)), , drop = FALSE]
  setNames(subs$sub_id, paste0(ar[subs$area_id], " › ", subs$name))
}
# A hint, never a refusal: the subcategory's area is not among the areas of the annual goals the plan serves.
goals_sub_hint <- function(t, sub_ids, annual_ids) {
  if (!length(sub_ids) || is.null(t$subs)) return("")
  ga <- unique(unlist(lapply(annual_ids, function(g) t$areas[[g]] %||% character(0)))); s <- t$subs[t$subs$sub_id %in% sub_ids, , drop = FALSE]
  off <- s[!s$area_id %in% ga, , drop = FALSE]; if (!nrow(off)) return("")
  na <- unname(goals_dev_areas()[unique(off$area_id)])
  sprintf("Note: %s %s not among the areas of the annual goals this plan serves. That is allowed; you may want to add the area to a goal.",
          paste(na, collapse = ", "), if (length(na) > 1) "are" else "is")
}

# ---- the optional link from a planner item ---------------------------------------------------------------------
# weekly / monthly / annual: ids picked (any may be empty). A weekly plan brings its monthly plans, a monthly plan its
# annual goals. Nothing picked = the item's link is removed (if there was one). Returns the ids written, or NULL.
goals_link_save <- function(m, source_table, source_key, source_label = "", source_date = "", weekly = NULL, monthly = NULL, annual = NULL) {
  if (!source_table %in% names(GOAL_SOURCES)) stop("Unknown planner table: ", source_table)
  d <- tryCatch(as.Date(source_date), error = function(e) NA); year <- if (is.na(d)) goals_default_year() else as.integer(format(d, "%Y"))
  wk <- goals_ids(weekly); mo <- goals_ids(monthly); an <- goals_ids(annual)
  if (length(wk)) { W <- do.call(rbind, lapply(unique(c(year - 1L, year, year + 1L)), function(y) goals_load(m, "weekly", y)))
    mo <- unique(c(mo, goals_ids(W$monthly_plan_ids[W$plan_id %in% wk]))) }
  if (length(mo)) { M <- do.call(rbind, lapply(unique(c(year - 1L, year, year + 1L)), function(y) goals_load(m, "monthly", y)))
    an <- unique(c(an, goals_ids(M$annual_goal_ids[M$plan_id %in% mo]))) }
  any_link <- length(wk) + length(mo) + length(an) > 0
  if (!any_link) {
    had <- goals_load(m, "links", year); if (!any(had$source_table == source_table & had$source_key == source_key)) return(NULL)
  }
  GOALS_IO$append(m, "links", goals_row("links", list(link_id = goals_link_id(),
    year = year, source_table = source_table, source_key = source_key, source_label = substr(source_label %||% "", 1, 300),
    source_date = if (is.na(d)) "" else format(d), weekly_plan_ids = paste(wk, collapse = ","), monthly_plan_ids = paste(mo, collapse = ","),
    annual_goal_ids = paste(an, collapse = ","), active = any_link)))
  if (any_link) list(weekly = wk, monthly = mo, annual = an) else NULL
}

# ---- the hierarchy of a year: annual -> monthly -> weekly, with the number of linked planner items ----------------
goals_tree <- function(m, year) {
  A <- goals_load(m, "annual", year); M <- goals_load(m, "monthly", year)
  W <- do.call(rbind, lapply(c(year - 1L, year, year + 1L), function(y) goals_load(m, "weekly", y)))   # ISO weeks: 28 Dec 2026 is 2026-W53, 29 Dec 2025 is 2026-W01
  W <- W[vapply(W$monthly_plan_ids, function(x) any(goals_ids(x) %in% M$plan_id), TRUE), , drop = FALSE]
  L <- goals_load(m, "links", year); X <- goals_shape(GOALS_IO$read(m, "annex", year), "annex")
  cnt <- function(col, id) sum(vapply(L[[col]], function(x) id %in% goals_ids(x), TRUE))
  D <- goals_load(m, "dev", year)
  S <- goals_subs(m, all = TRUE); PS <- do.call(rbind, lapply(c(year - 1L, year, year + 1L), function(y) goals_load(m, "plan_subs", y)))
  plan_subs <- setNames(lapply(seq_len(nrow(PS)), function(i) intersect(goals_ids(PS$sub_ids[i]), S$sub_id[S$active %in% TRUE])), paste(PS$plan_table, PS$plan_id, sep = "|"))
  list(annual = A, monthly = M, weekly = W, links = L, annexes = X, areas = goals_areas_map(D), subs = S[S$active %in% TRUE, , drop = FALSE], plan_subs = plan_subs,
       n_links = list(annual = setNames(vapply(A$goal_id, function(i) cnt("annual_goal_ids", i), 0L), A$goal_id),
                      monthly = setNames(vapply(M$plan_id, function(i) cnt("monthly_plan_ids", i), 0L), M$plan_id),
                      weekly = setNames(vapply(W$plan_id, function(i) cnt("weekly_plan_ids", i), 0L), W$plan_id)))
}
goals_tree_html <- function(t) {
  esc <- function(x) htmltools::htmlEscape(x)
  st <- function(s) sprintf('<span class="gl-st gl-%s">%s</span>', gsub("[^a-z]", "", tolower(s)), esc(s))
  lk <- function(n) if (n > 0) sprintf(' <span class="gl-lk">%d linked</span>', n) else ""
  sc <- function(tab, id) { ids <- t$plan_subs[[paste(tab, id, sep = "|")]] %||% character(0); if (!length(ids) || is.null(t$subs)) return("")
    s <- t$subs[match(ids, t$subs$sub_id), , drop = FALSE]; paste0(" ", paste(sprintf('<span class="gl-sch">%s</span>', esc(s$name)), collapse = "")) }
  if (!nrow(t$annual)) return('<p class="gl-empty">No annual goals yet. Add the official goals first (until 31 January), then unofficial ones whenever they come up.</p>')
  A <- t$annual[order(t$annual$goal_type != "official", t$annual$goal_id), , drop = FALSE]
  items <- vapply(seq_len(nrow(A)), function(i) { a <- A[i, ]
    ms <- t$monthly[vapply(t$monthly$annual_goal_ids, function(x) a$goal_id %in% goals_ids(x), TRUE), , drop = FALSE]; ms <- ms[order(ms$month, ms$plan_id), , drop = FALSE]
    mh <- vapply(seq_len(nrow(ms)), function(j) { mm <- ms[j, ]
      ws <- t$weekly[vapply(t$weekly$monthly_plan_ids, function(x) mm$plan_id %in% goals_ids(x), TRUE), , drop = FALSE]; ws <- ws[order(ws$week_start), , drop = FALSE]
      wh <- vapply(seq_len(nrow(ws)), function(k) sprintf('<li><b>%s</b> %s %s%s%s</li>', esc(ws$week_label[k]), esc(ws$title[k]), st(ws$status[k]), sc("weekly", ws$plan_id[k]), lk(t$n_links$weekly[[ws$plan_id[k]]])), "")
      sprintf('<li><b>%s</b> %s %s%s%s%s</li>', esc(format(as.Date(paste0(mm$month, "-01")), "%B")), esc(mm$title), st(mm$status), sc("monthly", mm$plan_id), lk(t$n_links$monthly[[mm$plan_id]]),
              if (length(wh)) paste0("<ul>", paste(wh, collapse = ""), "</ul>") else "") }, "")
    nax <- sum(t$annexes$goal_id == a$goal_id); ga <- t$areas[[a$goal_id]] %||% character(0); an <- tryCatch(goals_dev_areas(), error = function(e) character(0))
    achips <- if (length(ga)) paste0(" ", paste(sprintf('<span class="gl-ach">%s</span>', esc(unname(an[ga]))), collapse = "")) else if (a$goal_type == "official") ' <span class="gl-ach gl-area-no">no area yet</span>' else ""
    sprintf('<li class="gl-%s"><b>%s</b> %s <span class="gl-ty">%s</span> %s%s%s%s%s</li>', a$goal_type, esc(a$goal_id), esc(a$title), a$goal_type, st(a$status), achips,
            if (nax) sprintf(' <span class="gl-lk">%d annex%s</span>', nax, if (nax > 1) "es" else "") else "", lk(t$n_links$annual[[a$goal_id]]),
            if (length(mh)) paste0("<ul>", paste(mh, collapse = ""), "</ul>") else '<ul><li class="gl-empty">no monthly plan yet</li></ul>') }, "")
  paste0('<ul class="gl-tree">', paste(items, collapse = ""), '</ul>')
}
GOALS_CSS <- ".gl-tree,.gl-tree ul{list-style:none;padding-left:18px;margin:2px 0}.gl-tree{padding-left:0}.gl-tree li{margin:3px 0;line-height:1.5}
.gl-tree>li{border-left:4px solid #6C3483;padding:4px 10px;margin:8px 0;background:#F8F5FB}.gl-tree>li.gl-unofficial{border-left-color:#AF7AC5;background:#FBF8FD}
.gl-tree ul ul{border-left:2px solid #D5E3E2}.gl-ty{font-size:11px;color:#6C3483;border:1px solid #D2B4DE;border-radius:8px;padding:0 6px}
.gl-st{font-size:11px;border-radius:8px;padding:0 6px;background:#EEF2F3;color:#2E4A57}.gl-achieved{background:#D5F5E3;color:#1E8449}.gl-atrisk,.gl-behind{background:#FDEBD0;color:#A04000}
.gl-dropped{background:#F2F3F4;color:#7F8C8D;text-decoration:line-through}.gl-ontrack{background:#D6EAF8;color:#1F618D}.gl-lk{font-size:11px;color:#4A5A63}.gl-empty{color:#7F8C8D;font-style:italic}
.gl-lock{padding:8px 12px;border-radius:8px;margin-bottom:8px}.gl-open{background:#E8F8F5;color:#0E6655}.gl-closed{background:#FEF5E7;color:#9A5B0B}
.gl-ach{font-size:11px;border-radius:8px;padding:0 6px;margin-left:3px;background:#E8F6F3;color:#117A65;border:1px solid #A3E4D7}
.gl-areas{display:flex;flex-wrap:wrap;gap:6px;margin:6px 0}.gl-area{font-size:12.5px;border-radius:14px;padding:3px 10px;border:1px solid}
.gl-sch{font-size:11px;border-radius:8px;padding:0 6px;margin-left:3px;background:#FEF9E7;color:#7D6608;border:1px solid #F9E79F}
.gl-area-ok{background:#E8F6F3;color:#117A65;border-color:#A3E4D7}.gl-area-no{background:#FDEDEC;color:#B03A2E;border-color:#F5B7B1}"

# choices for pickers: "id - title" (current, not dropped)
goals_choices <- function(df, idc, extra = NULL) {
  if (!nrow(df)) return(character(0)); df <- df[df$status != "Dropped", , drop = FALSE]; if (!nrow(df)) return(character(0))
  setNames(df[[idc]], paste0(df[[idc]], " - ", df$title, if (!is.null(extra)) paste0(" (", df[[extra]], ")") else ""))
}

# ---- the optional "Link to goals" box used by the planners ------------------------------------------------------
goal_link_ui <- function(ns, what = "this plan") {
  tags$div(class = "goal-link-box", style = "border:1px dashed #AF7AC5;border-radius:8px;padding:6px 12px;margin:8px 0;background:#FBF8FD;",
    checkboxInput(ns("gl_on"), tags$span(icon("bullseye"), sprintf(" Link %s to my goals (optional)", what)), value = FALSE),
    conditionalPanel(sprintf("input['%s']", ns("gl_on")),
      fluidRow(column(4, selectizeInput(ns("gl_weekly"), "Weekly plan:", choices = NULL, multiple = TRUE, options = list(placeholder = "brings its monthly plans and annual goals"))),
               column(4, selectizeInput(ns("gl_monthly"), "Monthly plan:", choices = NULL, multiple = TRUE, options = list(placeholder = "optional"))),
               column(4, selectizeInput(ns("gl_annual"), "Annual goal:", choices = NULL, multiple = TRUE, options = list(placeholder = "optional")))),
      tags$div(style = "font-size:12px;color:#4A5A63;", "Saved with the plan. Leave it unticked to save without a link.")))
}
# date_fn: returns the item's date (the pickers show that year's goals). Returns save(source_table, key, label, date).
goal_link_server <- function(input, session, m, date_fn = function() goals_today()) {
  load <- function() {
    d <- tryCatch(as.Date(date_fn()), error = function(e) goals_today()); if (is.na(d)) d <- goals_today()
    ys <- sort(unique(c(as.integer(format(d, "%Y")), as.integer(substr(goals_week_months(goals_monday(d)), 1, 4)), goals_default_year(d))))   # late December: next year's goals too
    tryCatch({
      W <- goals_load(m, "weekly", as.integer(substr(goals_week_label(d), 1, 4)))
      M <- do.call(rbind, lapply(ys, function(y) goals_load(m, "monthly", y))); A <- do.call(rbind, lapply(ys, function(y) goals_load(m, "annual", y)))
      wk_now <- W$plan_id[W$week_label == goals_week_label(d)]
      updateSelectizeInput(session, "gl_weekly", choices = goals_choices(W[order(W$week_start, decreasing = TRUE), , drop = FALSE], "plan_id", "week_label"), selected = wk_now)
      updateSelectizeInput(session, "gl_monthly", choices = goals_choices(M[order(M$month, decreasing = TRUE), , drop = FALSE], "plan_id", "month"))
      updateSelectizeInput(session, "gl_annual", choices = goals_choices(A, "goal_id", "goal_type"))
    }, error = function(e) showNotification(paste("Goals could not be loaded:", conditionMessage(e)), type = "warning"))
  }
  observeEvent(input$gl_on, if (isTRUE(input$gl_on)) load(), ignoreInit = TRUE)
  function(source_table, source_key, source_label = "", source_date = "", quiet = FALSE) {
    if (!isTRUE(input$gl_on)) return(invisible(NULL))
    r <- tryCatch(goals_link_save(m, source_table, source_key, source_label, source_date, input$gl_weekly, input$gl_monthly, input$gl_annual),
                  error = function(e) { showNotification(paste("Saved, but the goal link failed:", conditionMessage(e)), type = "warning"); NULL })
    if (!is.null(r) && !quiet) showNotification(sprintf("Linked to %d weekly, %d monthly and %d annual goal(s).", length(r$weekly), length(r$monthly), length(r$annual)), type = "message")
    invisible(r)
  }
}
# events are saved in batches: the link goes on each event of the batch (key = name|date)
goals_link_events <- function(gl_save, df) {
  if (is.null(df) || !NROW(df) || !all(c("event_name", "event_date") %in% names(df))) return(invisible(NULL))
  n <- 0L; for (i in seq_len(nrow(df))) if (!is.null(gl_save("city_events", paste(df$event_name[i], df$event_date[i], sep = "|"), paste0("Event: ", df$event_name[i]), df$event_date[i], quiet = TRUE))) n <- n + 1L
  if (n) showNotification(sprintf("%d event(s) linked to your goals.", n), type = "message")
  invisible(n)
}
# a session-wide signal so the three Goals tabs and the planners' pickers refresh after any goals save
goals_changed <- function(session = shiny::getDefaultReactiveDomain()) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  if (is.null(root$userData$goals_rev)) root$userData$goals_rev <- shiny::reactiveVal(0L)
  root$userData$goals_rev
}
