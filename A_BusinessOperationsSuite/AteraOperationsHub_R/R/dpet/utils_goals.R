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

# 1.4.70: Health Tracker > Personal Development - the 20 areas in 5 categories since 1.4.71 (seed/personal_development.json, shared with the phone)
goals_dev_content <- function() {
  if (is.null(GOALS_STATE$dev)) {
    c0 <- c(file.path(getwd(), "seed", "personal_development.json"), file.path(Sys.getenv("HUB_ROOT", "."), "seed", "personal_development.json"))
    f <- c0[file.exists(c0)][1]; if (is.na(f)) stop("seed/personal_development.json is missing")
    GOALS_STATE$dev <- jsonlite::fromJSON(f, simplifyVector = FALSE)
  }
  GOALS_STATE$dev
}
goals_dev_areas <- function() { a <- goals_dev_content()$areas; setNames(vapply(a, function(x) x$name, ""), vapply(a, function(x) x$id, "")) }   # id -> name, in order
# 1.4.71: the 5 categories (id, name, icon, areas) and the areas removed since 1.4.70 -> where their saved links go
goals_dev_categories <- function() goals_dev_content()$categories
goals_area_category <- function() { cs <- goals_dev_categories(); setNames(rep(vapply(cs, function(c) c$id, ""), vapply(cs, function(c) length(c$areas), 0L)), unlist(lapply(cs, function(c) unlist(c$areas)))) }
goals_area_alias <- function(ids) { al <- unlist(goals_dev_content()$aliases %||% list()); ids <- ifelse(ids %in% names(al), al[ids], ids); unique(unname(ids)) }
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
  a <- goals_area_alias(goals_ids(areas)); bad <- setdiff(a, names(goals_dev_areas()))
  if (length(bad)) stop("Unknown personal development area: ", paste(bad, collapse = ", "))
  if (identical(goal_type, "official") && !length(a)) stop("An official goal must serve at least one personal development area: tick one or more.")
  a[order(match(a, names(goals_dev_areas())))]
}
goals_write_areas <- function(m, year, goal_id, areas) {   # only when they changed
  cur <- goals_load(m, "dev", year); old <- goals_area_alias(goals_ids(cur$areas[cur$goal_id == goal_id]))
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
goals_areas_map <- function(dev) setNames(lapply(dev$goal_id, function(g) { a <- goals_area_alias(goals_ids(dev$areas[dev$goal_id == g])); a[a %in% names(goals_dev_areas())] }), dev$goal_id)
# Coverage of the year: per area the official and unofficial goals serving it; areas no official goal serves; official goals with no area.
goals_coverage <- function(t) {
  ar <- goals_dev_areas(); A <- t$annual[t$annual$status != "Dropped", , drop = FALSE]; mp <- t$areas %||% list()
  of <- A$goal_id[A$goal_type == "official"]; un <- A$goal_id[A$goal_type == "unofficial"]
  by_area <- lapply(names(ar), function(a) list(official = of[vapply(of, function(g) a %in% (mp[[g]] %||% character(0)), TRUE)],
                                                unofficial = un[vapply(un, function(g) a %in% (mp[[g]] %||% character(0)), TRUE)]))
  names(by_area) <- names(ar)
  missing <- names(ar)[vapply(by_area, function(x) !length(x$official), TRUE)]
  cat_of <- goals_area_category(); cats <- goals_dev_categories()
  by_cat <- setNames(lapply(cats, function(c) { a <- unlist(c$areas); list(name = c$name, icon = c$icon, areas = a, served = sum(a %in% setdiff(names(ar), missing)),
    goals = unique(unlist(lapply(a, function(x) by_area[[x]]$official)))) }), vapply(cats, function(c) c$id, ""))
  list(areas = ar, by_area = by_area, by_cat = by_cat, n_official = length(of), official = of, missing = missing,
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

# ---- 1.4.70: personal development subcategories (yours, under the 20 areas) -------------------------------------
# Only the 20 areas map to annual goals. Subcategories are optional and map to monthly and weekly plans.
goals_subs <- function(m, all = FALSE) { s <- goals_load(m, "subs", GOALS_SUB_YEAR); if (nrow(s)) s$area_id <- vapply(s$area_id, goals_area_alias, "")   # 1.4.71: removed areas
  if (all) s else s[s$active %in% TRUE, , drop = FALSE] }
goals_save_sub <- function(m, area_id, name, description = "", sub_id = NULL, active = TRUE) {
  name <- trimws(name %||% ""); if (!nzchar(name)) stop("Give the subcategory a name.")
  area_id <- goals_area_alias(area_id); if (!area_id %in% names(goals_dev_areas())) stop("Unknown personal development area: ", area_id)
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

# ---- 1.4.71: objectives <-> 20 areas in 5 categories: picker and status panel ------------------------------------
GOALS_CAT_COLOR <- c(body = "#27AE60", mind = "#8E44AD", intellect = "#2E86C1", relationships = "#E67E22", work = "#008A82")
goals_cat_color <- function(cat) unname(GOALS_CAT_COLOR[cat] %|NA|% "#008A82")
`%|NA|%` <- function(a, b) ifelse(is.na(a), b, a)
# One checkbox group per category, drawn as coloured chips; read back with goals_picked(input, prefix).
goals_area_picker <- function(ns, prefix, label, hint = NULL) {
  ar <- goals_dev_areas()
  tags$div(class = "gd-pick", tags$label(class = "gd-pick-label", label), if (!is.null(hint)) tags$div(class = "gd-hint", hint),
    tags$div(class = "gd-pick-grid", lapply(goals_dev_categories(), function(c) { a <- unlist(c$areas)
      tags$div(class = "gd-pick-cat", style = sprintf("--gd-c:%s;", goals_cat_color(c$id)),
        tags$div(class = "gd-pick-head", icon(c$icon), " ", c$name),
        checkboxGroupInput(ns(paste0(prefix, "_", c$id)), NULL, choices = setNames(a, unname(ar[a])), inline = TRUE)) })))
}
goals_picker_ids <- function(prefix) paste0(prefix, "_", vapply(goals_dev_categories(), function(c) c$id, ""))
goals_picked <- function(input, prefix) { ids <- unlist(lapply(goals_picker_ids(prefix), function(i) input[[i]])); ids[order(match(ids, names(goals_dev_areas())))] }
goals_picker_set <- function(session, prefix, selected) for (c in goals_dev_categories()) {
  a <- unlist(c$areas); updateCheckboxGroupInput(session, paste0(prefix, "_", c$id), selected = intersect(selected %||% character(0), a)) }

# The status panel: is every objective linked, and is every area covered?
goals_status_html <- function(t) {
  esc <- function(x) htmltools::htmlEscape(x); cv <- goals_coverage(t); ar <- cv$areas; mp <- t$areas %||% list()
  nA <- length(ar); served <- nA - length(cv$missing); off <- t$annual[t$annual$goal_type == "official" & t$annual$status != "Dropped", , drop = FALSE]
  with_area <- sum(vapply(off$goal_id, function(g) length(mp[[g]] %||% character(0)) > 0, TRUE))
  ring <- function(v, n, lab, sub, col) { p <- if (n > 0) min(1, v / n) else 0; ok <- v >= n
    sprintf('<div class="gd-kpi"><svg viewBox="0 0 64 64" class="gd-ring"><circle cx="32" cy="32" r="27" class="gd-ring-bg"/><circle cx="32" cy="32" r="27" class="gd-ring-fg" style="stroke:%s;stroke-dasharray:%.1f 170;"/><text x="32" y="36" class="gd-ring-t">%d/%d</text></svg><div><div class="gd-kpi-l">%s %s</div><div class="gd-kpi-s">%s</div></div></div>',
            if (ok) "#1e7e4a" else col, 169.6 * p, v, n, lab, if (ok) '<span class="gd-ok">&#10004;</span>' else "", sub) }
  kpis <- paste0('<div class="gd-kpis">',
    ring(cv$n_official, GOALS_OFFICIAL_MAX, "Official objectives", if (cv$n_official < GOALS_OFFICIAL_MAX) sprintf("%d still to define", GOALS_OFFICIAL_MAX - cv$n_official) else "all 12 defined", "#E67E22"),
    ring(with_area, if (cv$n_official) cv$n_official else GOALS_OFFICIAL_MAX, "Objectives linked to an area", if (length(cv$no_area)) paste("no area yet:", esc(paste(cv$no_area, collapse = ", "))) else "every objective serves an area", "#E67E22"),
    ring(served, nA, "Areas covered", if (length(cv$missing)) sprintf("%d not covered yet", length(cv$missing)) else "no area is missing", "#C0392B"), '</div>')
  banner <- if (cv$complete) sprintf('<div class="gd-banner gd-banner-ok"><span class="gd-big">&#10004;</span> Fully covered: the %d official objectives serve all %d personal development areas.</div>', GOALS_OFFICIAL_MAX, nA)
    else sprintf('<div class="gd-banner gd-banner-todo"><b>Not fully covered yet.</b> %s</div>', paste(c(
      if (cv$n_official < GOALS_OFFICIAL_MAX) sprintf("Define %d more official objective%s.", GOALS_OFFICIAL_MAX - cv$n_official, if (GOALS_OFFICIAL_MAX - cv$n_official > 1) "s" else ""),
      if (length(cv$no_area)) sprintf("Link an area to %s.", esc(paste(cv$no_area, collapse = ", "))),
      if (length(cv$missing)) sprintf("Missing area%s: %s.", if (length(cv$missing) > 1) "s" else "", esc(paste(ar[cv$missing], collapse = ", ")))), collapse = " "))
  cat_of <- goals_area_category()
  chip <- function(a) sprintf('<span class="gd-chip" style="--gd-c:%s">%s</span>', goals_cat_color(cat_of[[a]]), esc(ar[[a]]))
  slots <- vapply(seq_len(GOALS_OFFICIAL_MAX), function(i) {
    if (i > nrow(off)) return(sprintf('<div class="gd-slot gd-slot-empty"><span class="gd-num">%d</span><span class="gd-slot-t">Objective %d &mdash; not defined yet</span></div>', i, i))
    g <- off$goal_id[i]; a <- mp[[g]] %||% character(0)
    sprintf('<div class="gd-slot %s"><span class="gd-num">%d</span><div class="gd-slot-main"><div class="gd-slot-t"><b>%s</b> %s</div><div>%s</div></div><span class="gd-tick">%s</span></div>',
            if (length(a)) "gd-slot-ok" else "gd-slot-no", i, esc(g), esc(off$title[i]),
            if (length(a)) paste(vapply(a, chip, ""), collapse = "") else '<span class="gd-chip gd-chip-no">no area yet</span>', if (length(a)) "&#10004;" else "!") }, "")
  cats <- vapply(names(cv$by_cat), function(k) { c <- cv$by_cat[[k]]
    rows <- vapply(c$areas, function(a) { g <- cv$by_area[[a]]$official
      sprintf('<div class="gd-arow %s"><span class="gd-amark">%s</span><span class="gd-aname">%s</span><span class="gd-agoals">%s</span></div>', if (length(g)) "gd-arow-ok" else "gd-arow-no",
              if (length(g)) "&#10004;" else "&#10008;", esc(ar[[a]]), if (length(g)) esc(paste(g, collapse = " \u00b7 ")) else "missing") }, "")
    sprintf('<div class="gd-cat" style="--gd-c:%s"><div class="gd-cat-h">%s %s <span class="gd-cat-n">%d/%d</span></div>%s</div>',
            goals_cat_color(k), as.character(icon(c$icon)), esc(c$name), c$served, length(c$areas), paste(rows, collapse = "")) }, "")
  paste0('<div class="gd-status">', kpis, banner,
    '<div class="gd-cols"><div class="gd-col"><div class="gd-h">The 12 official objectives</div>', paste(slots, collapse = ""), '</div>',
    '<div class="gd-col"><div class="gd-h">The 20 areas, by category</div><div class="gd-cats">', paste(cats, collapse = ""), '</div></div></div></div>')
}

GOALS_CSS2 <- "
.gd-status{background:linear-gradient(180deg,#F7FBFB 0%,#FFFFFF 100%);border:1px solid #e6ecec;border-radius:12px;padding:14px 16px;margin:6px 0 12px}
.gd-kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:12px;margin-bottom:12px}
.gd-kpi{display:flex;align-items:center;gap:12px;background:#fff;border-radius:12px;padding:10px 12px;box-shadow:0 4px 14px rgba(0,44,60,.10)}
.gd-ring{width:64px;height:64px;flex:0 0 64px;transform:rotate(-90deg)}.gd-ring-bg{fill:none;stroke:#e6ecec;stroke-width:7}
.gd-ring-fg{fill:none;stroke-width:7;stroke-linecap:round;transition:stroke-dasharray .6s ease}
.gd-ring-t{transform:rotate(90deg);transform-origin:32px 32px;text-anchor:middle;font-size:14px;font-weight:700;fill:#002C3C}
.gd-kpi-l{font-weight:700;color:#002C3C;font-size:14px}.gd-kpi-s{color:#6b7a86;font-size:12.5px;margin-top:2px}.gd-ok{color:#1e7e4a}
.gd-banner{border-radius:10px;padding:10px 14px;margin-bottom:12px;font-size:14px}.gd-big{font-size:18px;margin-right:4px}
.gd-banner-ok{background:linear-gradient(135deg,#d4edda 0%,#c3e6cb 100%);border-left:4px solid #00A39A;color:#155d3b;font-weight:600}
.gd-banner-todo{background:linear-gradient(135deg,#fff3cd 0%,#ffeaa7 100%);border-left:4px solid #f39c12;color:#6e4c06}
.gd-cols{display:grid;grid-template-columns:minmax(300px,1fr) minmax(320px,1.15fr);gap:16px}@media(max-width:1100px){.gd-cols{grid-template-columns:1fr}}
.gd-h{font-weight:700;color:#002C3C;margin:2px 0 8px;font-size:14.5px;letter-spacing:.2px}
.gd-slot{display:flex;align-items:flex-start;gap:10px;background:#fff;border:1px solid #e6ecec;border-left:4px solid #00A39A;border-radius:10px;padding:7px 10px;margin-bottom:6px}
.gd-slot-no{border-left-color:#f39c12}.gd-slot-empty{border-left-color:#cfd8dc;background:#fafcfc;color:#90a4ae;align-items:center}
.gd-num{flex:0 0 24px;height:24px;border-radius:50%;background:#002C3C;color:#fff;font-size:12px;font-weight:700;display:flex;align-items:center;justify-content:center}
.gd-slot-empty .gd-num{background:#cfd8dc}.gd-slot-main{flex:1;min-width:0}.gd-slot-t{font-size:13.5px;color:#22313f;margin-bottom:3px}
.gd-tick{font-weight:700;color:#1e7e4a;font-size:16px}.gd-slot-no .gd-tick{color:#d68910}
.gd-chip{display:inline-block;font-size:11.5px;border-radius:12px;padding:1px 8px;margin:2px 4px 0 0;color:#fff;background:var(--gd-c)}
.gd-chip-no{background:#fdebd0;color:#9A5B0B}
.gd-cats{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:10px}
.gd-cat{background:#fff;border-radius:10px;border-top:4px solid var(--gd-c);box-shadow:0 4px 14px rgba(0,44,60,.08);padding:8px 10px}
.gd-cat-h{font-weight:700;color:var(--gd-c);margin-bottom:6px;font-size:13.5px}.gd-cat-n{float:right;color:#6b7a86;font-weight:600}
.gd-arow{display:flex;gap:6px;align-items:baseline;font-size:13px;padding:2px 0;border-bottom:1px dashed #eef2f2}.gd-arow:last-child{border-bottom:0}
.gd-amark{width:14px;font-weight:700}.gd-arow-ok .gd-amark{color:#1e7e4a}.gd-arow-no .gd-amark{color:#b3261e}
.gd-aname{flex:1;color:#22313f}.gd-arow-no .gd-aname{color:#b3261e;font-weight:600}.gd-agoals{color:#6b7a86;font-size:11.5px;text-align:right}
.gd-pick{margin:4px 0 12px}.gd-pick-label{font-weight:700;color:#002C3C;display:block;margin-bottom:2px}.gd-hint{color:#6b7a86;font-size:12.5px;margin-bottom:6px}
.gd-pick-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:8px}
.gd-pick-cat{border:1px solid #e6ecec;border-top:3px solid var(--gd-c);border-radius:10px;padding:6px 8px 4px;background:#fff}
.gd-pick-head{font-size:12.5px;font-weight:700;color:var(--gd-c);margin-bottom:2px}.gd-pick-cat .form-group{margin:0}
.gd-pick-cat .checkbox-inline{margin:3px 5px 3px 0 !important;padding:3px 10px !important;border-radius:14px;border:1px solid var(--gd-c);color:var(--gd-c);font-size:12.5px;cursor:pointer;transition:all .15s ease;user-select:none}
.gd-pick-cat .checkbox-inline input{position:absolute;opacity:0;pointer-events:none}
.gd-pick-cat .checkbox-inline:has(input:checked){background:var(--gd-c);color:#fff}
.gd-pick-cat .checkbox-inline:has(input:checked)::before{content:'\\2714  ';font-size:11px}
.gd-pick-cat .checkbox-inline:hover{box-shadow:0 2px 8px rgba(0,44,60,.18)}
.gd-pick-cat .checkbox-inline:has(input:disabled){opacity:.55;cursor:not-allowed}
"

# ---- 1.4.74: the 12 objectives x 20 areas matrix and the balance statistics (Annual Goals, bottom row) ----------------
# Usage of an area = the number of official objectives serving it. Not covered: 0. Over-used: at least 3 and at least
# twice the average usage of the 20 areas. Balanced: everything in between.
goals_usage <- function(t) {
  ar <- goals_dev_areas(); mp <- t$areas %||% list()
  off <- t$annual[t$annual$goal_type == "official" & t$annual$status != "Dropped", , drop = FALSE]
  u <- setNames(vapply(names(ar), function(a) sum(vapply(off$goal_id, function(g) a %in% (mp[[g]] %||% character(0)), TRUE)), 0L), names(ar))
  links <- sum(u); avg <- if (length(u)) links / length(u) else 0; over_at <- max(3L, ceiling(2 * avg))
  state <- ifelse(u == 0, "none", ifelse(u >= over_at, "over", "ok"))
  per_goal <- setNames(vapply(off$goal_id, function(g) length(mp[[g]] %||% character(0)), 0L), off$goal_id)
  list(areas = ar, off = off, map = mp, usage = u, state = state, links = links, avg = avg, over_at = over_at, per_goal = per_goal)
}
goals_matrix_html <- function(t) {
  esc <- function(x) htmltools::htmlEscape(x); U <- goals_usage(t); cats <- goals_dev_categories(); ar <- U$areas
  cols <- unlist(lapply(cats, function(c) unlist(c$areas)))
  head1 <- paste0('<th class="gx-corner" rowspan="2">Objective</th>', paste(vapply(cats, function(c) sprintf('<th colspan="%d" class="gx-cat" style="--gd-c:%s">%s %s</th>', length(c$areas), goals_cat_color(c$id), as.character(icon(c$icon)), esc(c$name)), ""), collapse = ""), '<th class="gx-n" rowspan="2">Areas</th>')
  cat_of <- goals_area_category(); first <- vapply(cats, function(c) unlist(c$areas)[1], "")
  head2 <- paste(vapply(cols, function(a) sprintf('<th class="gx-area%s" style="--gd-c:%s"><span>%s</span></th>', if (a %in% first) " gx-first" else "", goals_cat_color(cat_of[[a]]), esc(ar[[a]])), ""), collapse = "")
  rows <- vapply(seq_len(GOALS_OFFICIAL_MAX), function(i) {
    if (i > nrow(U$off)) return(sprintf('<tr class="gx-empty"><td class="gx-goal"><span class="gd-num">%d</span> <i>not defined yet</i></td>%s<td class="gx-n">&ndash;</td></tr>', i,
                                        paste(vapply(cols, function(a) sprintf('<td class="%s"></td>', if (a %in% first) "gx-first" else ""), ""), collapse = "")))
    g <- U$off$goal_id[i]; a <- U$map[[g]] %||% character(0); n <- length(a)
    cells <- paste(vapply(cols, function(x) sprintf('<td class="%s">%s</td>', paste(c(if (x %in% first) "gx-first", if (x %in% a) "gx-on"), collapse = " "),
                                                    if (x %in% a) sprintf('<span class="gx-dot" style="background:%s" title="%s serves %s"></span>', goals_cat_color(cat_of[[x]]), esc(g), esc(ar[[x]])) else ""), ""), collapse = "")
    sprintf('<tr><td class="gx-goal" title="%s"><span class="gd-num">%d</span> <b>%s</b> %s</td>%s<td class="gx-n%s">%d</td></tr>', esc(U$off$title[i]), i, esc(g), esc(substr(U$off$title[i], 1, 34)), cells, if (n == 0) " gx-zero" else "", n) }, "")
  foot <- paste(vapply(cols, function(a) sprintf('<td class="gx-u gx-%s%s" title="%s: %d objective(s)">%d</td>', U$state[[a]], if (a %in% first) " gx-first" else "", esc(ar[[a]]), U$usage[[a]], U$usage[[a]]), ""), collapse = "")
  paste0('<div class="gx-wrap"><table class="gx"><thead><tr>', head1, '</tr><tr>', head2, '</tr></thead><tbody>', paste(rows, collapse = ""), '</tbody><tfoot><tr><td class="gx-goal"><b>Objectives per area</b></td>', foot,
    sprintf('<td class="gx-n"><b>%d</b></td>', U$links), '</tr></tfoot></table></div>',
    sprintf('<div class="gx-legend"><span class="gx-u gx-none">0</span> not covered yet &nbsp; <span class="gx-u gx-ok">1&ndash;%d</span> balanced &nbsp; <span class="gx-u gx-over">%d+</span> over-used (at least 3 and twice the average of %.1f per area)</div>', U$over_at - 1, U$over_at, U$avg))
}
goals_stats_html <- function(t) {
  esc <- function(x) htmltools::htmlEscape(x); U <- goals_usage(t); cats <- goals_dev_categories(); ar <- U$areas; cat_of <- goals_area_category()
  n_off <- nrow(U$off); covered <- sum(U$usage > 0); pg <- U$per_goal
  sdv <- if (length(U$usage) > 1) stats::sd(U$usage) else 0; bal <- if (U$avg > 0) max(0, round(100 * (1 - sdv / (U$avg * sqrt(length(U$usage) - 1))))) else 0   # 100 = every area used the same
  tile <- function(l, v, s, col) sprintf('<div class="bx-kpi" style="--bx-c:%s"><div class="bx-kpi-l">%s</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">%s</div></div>', col, l, v, s)
  most <- names(U$usage)[U$usage == max(U$usage)]; least <- names(U$usage)[U$usage == min(U$usage)]
  kp <- paste0('<div class="bx-kpis">',
    tile("Links", U$links, sprintf("objective &rarr; area, %.1f per objective", if (n_off) U$links / n_off else 0), "#008A82"),
    tile("Areas covered", sprintf("%d / %d", covered, length(ar)), sprintf("%d not covered", sum(U$usage == 0)), if (covered == length(ar)) "#1e9e5a" else "#c0392b"),
    tile("Over-used areas", sum(U$state == "over"), if (any(U$state == "over")) esc(paste(ar[U$state == "over"], collapse = ", ")) else "none", if (any(U$state == "over")) "#E67E22" else "#1e9e5a"),
    tile("Balance", paste0(bal, "%"), "100% = every area served equally", if (bal >= 70) "#1e9e5a" else if (bal >= 40) "#E67E22" else "#c0392b"), '</div>')
  mx <- max(1L, U$usage)
  bars <- paste(vapply(cats, function(c) { a <- unlist(c$areas); col <- goals_cat_color(c$id)
    sprintf('<div class="gs-cat"><div class="gs-cat-h" style="color:%s">%s %s <span>%d links</span></div>%s</div>', col, as.character(icon(c$icon)), esc(c$name), sum(U$usage[a]),
      paste(vapply(a, function(x) sprintf('<div class="gs-row"><span class="gs-name">%s</span><span class="gs-bar"><span style="width:%.0f%%;background:%s"></span><i style="left:%.0f%%"></i></span><span class="gs-v gx-%s">%d</span></div>',
                                         esc(ar[[x]]), 100 * U$usage[[x]] / mx, col, 100 * min(1, U$avg / mx), U$state[[x]], U$usage[[x]]), ""), collapse = "")) }, ""), collapse = "")
  pgh <- if (n_off) { tb <- table(factor(pmin(pg, 5L), 0:5)); mxp <- max(1L, tb)
    paste(vapply(0:5, function(k) sprintf('<div class="gs-col"><span class="gs-colbar" style="height:%.0fpx"></span><b>%d</b><span>%s</span></div>', 4 + 76 * tb[[as.character(k)]] / mxp, tb[[as.character(k)]], if (k == 5) "5+" else k), ""), collapse = "") } else ""
  paste0(kp, '<div class="gs-grid"><div class="bx-panel"><div class="bx-h">Objectives per area <span class="bx-sub">the mark is the average (', sprintf("%.1f", U$avg), ')</span></div><div class="gs-cats">', bars, '</div></div>',
    '<div class="bx-panel"><div class="bx-h">Areas per objective <span class="bx-sub">how many objectives serve 0, 1, 2 ... areas</span></div><div class="gs-hist">', pgh, '</div>',
    '<div class="bx-note" style="margin-top:8px">Most used: ', esc(paste(ar[most], collapse = ", ")), ' (', max(U$usage), ').<br>Least used: ', esc(paste(utils::head(ar[least], 6), collapse = ", ")), if (length(least) > 6) " ..." else "", ' (', min(U$usage), ').</div></div></div>')
}
GOALS_CSS3 <- "
.gx-wrap{overflow-x:auto;border-radius:10px;border:1px solid #e6ecec;background:#fff}
table.gx{border-collapse:separate;border-spacing:0;font-size:12.5px;min-width:100%}
.gx th,.gx td{padding:4px 5px;text-align:center;border-bottom:1px solid #eef2f2}
.gx thead th{position:sticky;top:0;background:#fff;z-index:1}
.gx-corner{text-align:left !important;min-width:230px;color:#002C3C}.gx-goal{text-align:left !important;white-space:nowrap;color:#22313f;max-width:300px;overflow:hidden;text-overflow:ellipsis}
.gx-cat{color:#fff;background:var(--gd-c) !important;font-size:12px;border-left:2px solid #fff}
.gx-area{height:118px;vertical-align:bottom;width:30px;border-top:3px solid var(--gd-c)}
.gx-area span{writing-mode:vertical-rl;transform:rotate(180deg);white-space:nowrap;color:#22313f;font-weight:600;font-size:12px}
.gx-first{border-left:2px solid #d5dfdf !important}
.gx-on{background:#F4FAFA}.gx-dot{display:inline-block;width:14px;height:14px;border-radius:50%;box-shadow:0 1px 3px rgba(0,0,0,.2)}
.gx tbody tr:hover td{background:#F2F8F8}.gx-empty td{color:#b0bec5;background:#fbfcfc}
.gx-n{font-weight:700;color:#002C3C;border-left:2px solid #d5dfdf}.gx-zero{color:#d68910}
.gx tfoot td{border-top:2px solid #002C3C;border-bottom:0;background:#F7FBFB}
.gx-u{display:inline-block;min-width:22px;border-radius:10px;font-weight:700;padding:1px 5px}
td.gx-u{display:table-cell}.gx-none,.gx tfoot td.gx-none{color:#fff;background:#c0392b}.gx-ok,.gx tfoot td.gx-ok{color:#fff;background:#1e9e5a}.gx-over,.gx tfoot td.gx-over{color:#fff;background:#E67E22}
.gx-goal .gd-num{display:inline-flex;width:22px;height:22px;vertical-align:middle;margin-right:4px}
td.gx-none,td.gx-ok,td.gx-over{border-radius:0;border-left:1px solid #fff}
.gx-legend{font-size:12.5px;color:#4A5A63;margin-top:8px}
.gs-grid{display:grid;grid-template-columns:1.6fr 1fr;gap:12px}@media(max-width:1100px){.gs-grid{grid-template-columns:1fr}}
.gs-cats{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:10px 18px}
.gs-cat-h{font-weight:700;font-size:13px;margin-bottom:4px}.gs-cat-h span{float:right;color:#6b7a86;font-weight:600;font-size:12px}
.gs-row{display:flex;align-items:center;gap:6px;font-size:12.5px;margin:3px 0}.gs-name{flex:0 0 140px;color:#22313f;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.gs-bar{flex:1;height:10px;background:#eef2f2;border-radius:5px;position:relative;overflow:hidden}.gs-bar>span{position:absolute;left:0;top:0;bottom:0;border-radius:5px}
.gs-bar>i{position:absolute;top:-2px;bottom:-2px;width:2px;background:#002C3C;opacity:.5}
.gs-v{flex:0 0 24px;text-align:center;border-radius:9px;font-weight:700;font-size:11.5px;padding:0 4px}
.gs-hist{display:flex;align-items:flex-end;gap:10px;height:130px;padding-top:10px}
.gs-col{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;font-size:12px;color:#6b7a86}
.gs-colbar{width:70%;background:linear-gradient(180deg,#00A39A,#008A82);border-radius:6px 6px 0 0;margin-bottom:4px}.gs-col b{color:#002C3C;font-size:14px}
"

# ---- 1.4.74: month and week calendars of the plans, coloured by the annual objective they serve ---------------------
# Weeks run Monday to Sunday. On the calendars: the weekly plans (a bar across their week), the monthly plans (a
# strip above the month) and every day plan, workout, trip, event and commitment linked to the goals (on its date).
GOALS_PALETTE <- c("#008A82", "#E67E22", "#8E44AD", "#2E86C1", "#C0392B", "#27AE60", "#D4AC0D", "#16A085", "#7F8C8D", "#D35400", "#2C3E50", "#AF7AC5")
goals_goal_colors <- function(annual) {   # one colour per annual goal, in goal order (official first), stable through the year
  a <- annual[order(annual$goal_type != "official", annual$goal_id), , drop = FALSE]
  setNames(rep(GOALS_PALETTE, length.out = max(1, nrow(a)))[seq_len(nrow(a))], a$goal_id)
}
goals_item_goals <- function(ids_annual, ids_monthly, monthly) {   # the annual goals an item serves, directly or via its monthly plans
  a <- goals_ids(ids_annual); for (p in goals_ids(ids_monthly)) a <- c(a, goals_ids(monthly$annual_goal_ids[monthly$plan_id == p])); unique(a)
}
goals_src_label <- function(x) { v <- GOAL_SOURCES[x]; unname(ifelse(is.na(v), gsub("_", " ", x), v)) }
goals_swatch <- function(goals, col) { if (!length(goals)) return("#90A4AE"); cs <- unname(col[goals]); cs <- cs[!is.na(cs)]; if (!length(cs)) "#90A4AE" else if (length(cs) == 1) cs
  else sprintf("linear-gradient(90deg,%s)", paste(sprintf("%s %.0f%%,%s %.0f%%", cs, 100 * (seq_along(cs) - 1) / length(cs), cs, 100 * seq_along(cs) / length(cs)), collapse = ",")) }
goals_cal_items <- function(t, from, to) {   # linked day-level items between two dates
  L <- t$links; if (is.null(L) || !nrow(L)) return(data.frame())
  d <- as.Date(L$source_date, format = "%Y-%m-%d"); L <- L[!is.na(d) & d >= from & d <= to, , drop = FALSE]; if (!nrow(L)) return(data.frame())
  L$date <- as.Date(L$source_date); L$goals <- lapply(seq_len(nrow(L)), function(i) goals_item_goals(L$annual_goal_ids[i], L$monthly_plan_ids[i], t$monthly)); L[order(L$date, L$source_label), , drop = FALSE]
}
goals_legend_html <- function(annual, col, used = NULL) {
  esc <- function(x) htmltools::htmlEscape(x); a <- annual[annual$goal_id %in% names(col), , drop = FALSE]; if (!is.null(used)) a <- a[a$goal_id %in% used, , drop = FALSE]
  if (!nrow(a)) return('<div class="gc-legend"><span class="bx-note">No objective served in this period yet.</span></div>')
  paste0('<div class="gc-legend">', paste(sprintf('<span class="gc-key"><i style="background:%s"></i><b>%s</b> %s</span>', col[a$goal_id], esc(a$goal_id), esc(substr(a$title, 1, 40))), collapse = ""), '</div>')
}
goals_cal_chip <- function(r, col, esc) sprintf('<div class="gc-it" style="--gc:%s" title="%s: %s"><span class="gc-sw" style="background:%s"></span><span class="gc-k">%s</span> %s</div>',
  unname(col[r$goals[[1]][1]] %||% "#90A4AE"), esc(goals_src_label(r$source_table)), esc(r$source_label), goals_swatch(r$goals[[1]], col), esc(goals_src_label(r$source_table)), esc(substr(r$source_label, 1, 46)))
goals_month_cal_html <- function(t, year, month) {
  esc <- function(x) htmltools::htmlEscape(x); col <- goals_goal_colors(t$annual)
  first <- as.Date(sprintf("%d-%02d-01", as.integer(year), as.integer(month))); last <- seq(first, by = "month", length.out = 2)[2] - 1
  start <- goals_monday(first); end <- goals_monday(last) + 6; days <- seq(start, end, by = "day")
  items <- goals_cal_items(t, start, end); ym <- format(first, "%Y-%m")
  M <- t$monthly[t$monthly$month == ym & t$monthly$status != "Dropped", , drop = FALSE]
  strip <- if (!nrow(M)) '<div class="bx-empty">No monthly plan for this month yet.</div>' else paste(vapply(seq_len(nrow(M)), function(i) { g <- goals_ids(M$annual_goal_ids[i])
    sprintf('<div class="gc-mp" style="background:%s"><b>%s</b> %s <span>%s &middot; %s</span></div>', goals_swatch(g, col), esc(M$plan_id[i]), esc(M$title[i]), esc(M$status[i]), esc(paste(g, collapse = ", "))) }, ""), collapse = "")
  W <- t$weekly[t$weekly$status != "Dropped", , drop = FALSE]
  wk_of <- function(mon) { w <- W[W$week_label == goals_week_label(mon), , drop = FALSE]
    if (!nrow(w)) return("") ; paste(vapply(seq_len(nrow(w)), function(i) { g <- goals_item_goals("", w$monthly_plan_ids[i], t$monthly)
      sprintf('<div class="gc-wp" style="background:%s" title="%s"><b>%s</b> %s</div>', goals_swatch(g, col), esc(w$title[i]), esc(w$week_label[i]), esc(substr(w$title[i], 1, 70))) }, ""), collapse = "") }
  rows <- vapply(seq(1, length(days), by = 7), function(k) { wd <- days[k:(k + 6)]
    cells <- paste(vapply(seq_along(wd), function(j) { d <- wd[[j]]; it <- if (nrow(items)) items[items$date == d, , drop = FALSE] else items
      chips <- if (NROW(it)) paste(vapply(seq_len(min(nrow(it), 4)), function(i) goals_cal_chip(it[i, ], col, esc), ""), collapse = "") else ""
      more <- if (NROW(it) > 4) sprintf('<div class="bx-note">+%d more</div>', nrow(it) - 4) else ""
      sprintf('<div class="gc-day%s%s%s"><div class="gc-dn">%s</div>%s%s</div>', if (format(d, "%m") != sprintf("%02d", as.integer(month))) " gc-out" else "", if (j >= 6) " gc-we" else "",
              if (d == goals_today()) " gc-today" else "", format(d, "%d"), chips, more) }, ""), collapse = "")
    sprintf('<div class="gc-week"><div class="gc-wplans">%s</div><div class="gc-days">%s</div></div>', wk_of(wd[[1]]), cells) }, "")
  used <- unique(c(unlist(lapply(seq_len(nrow(M)), function(i) goals_ids(M$annual_goal_ids[i]))), unlist(if (nrow(items)) items$goals else list())))
  paste0('<div class="gc-title">', format(first, "%B %Y"), '</div><div class="gc-mps">', strip, '</div>',
         '<div class="gc-head">', paste(sprintf("<div>%s</div>", c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")), collapse = ""), '</div>', paste(rows, collapse = ""), goals_legend_html(t$annual, col, used))
}
goals_week_cal_html <- function(t, monday) {
  esc <- function(x) htmltools::htmlEscape(x); col <- goals_goal_colors(t$annual); days <- monday + 0:6; items <- goals_cal_items(t, monday, monday + 6)
  W <- t$weekly[t$weekly$week_label == goals_week_label(monday) & t$weekly$status != "Dropped", , drop = FALSE]
  head <- if (!nrow(W)) '<div class="bx-empty">No weekly plan for this week yet.</div>' else paste(vapply(seq_len(nrow(W)), function(i) { g <- goals_item_goals("", W$monthly_plan_ids[i], t$monthly)
    sprintf('<div class="gc-mp" style="background:%s"><b>%s</b> %s <span>%s &middot; %s</span></div>', goals_swatch(g, col), esc(W$plan_id[i]), esc(W$title[i]), esc(W$status[i]), esc(paste(g, collapse = ", "))) }, ""), collapse = "")
  cols <- paste(vapply(seq_along(days), function(j) { d <- days[[j]]; it <- if (nrow(items)) items[items$date == d, , drop = FALSE] else items
    body <- if (NROW(it)) paste(vapply(seq_len(nrow(it)), function(i) { r <- it[i, ]
      sprintf('<div class="gc-wk-it" style="border-left-color:%s"><div class="gc-k">%s</div><div>%s</div><div class="bx-note">%s</div></div>', unname(col[r$goals[[1]][1]] %||% "#90A4AE"),
              esc(goals_src_label(r$source_table)), esc(substr(r$source_label, 1, 90)), esc(paste(r$goals[[1]], collapse = ", "))) }, ""), collapse = "") else '<div class="gc-free">free</div>'
    sprintf('<div class="gc-wcol%s%s"><div class="gc-wh"><b>%s</b> %s</div>%s</div>', if (j >= 6) " gc-we" else "", if (d == goals_today()) " gc-today" else "", format(d, "%a"), format(d, "%d %b"), body) }, ""), collapse = "")
  used <- unique(c(unlist(lapply(seq_len(nrow(W)), function(i) goals_item_goals("", W$monthly_plan_ids[i], t$monthly))), unlist(if (nrow(items)) items$goals else list())))
  paste0('<div class="gc-title">Week ', esc(goals_week_label(monday)), ': ', format(monday, "%d %b"), ' &ndash; ', format(monday + 6, "%d %b %Y"), '</div><div class="gc-mps">', head, '</div>',
         '<div class="gc-wgrid">', cols, '</div>', goals_legend_html(t$annual, col, used))
}
# Statistics of the month or the week on screen
goals_period_stats_html <- function(t, from, to, kind = c("month", "week")) {
  kind <- match.arg(kind); esc <- function(x) htmltools::htmlEscape(x); col <- goals_goal_colors(t$annual); items <- goals_cal_items(t, from, to)
  plans <- if (kind == "month") t$monthly[t$monthly$month == format(from, "%Y-%m") & t$monthly$status != "Dropped", , drop = FALSE]
           else t$weekly[t$weekly$week_label == goals_week_label(from) & t$weekly$status != "Dropped", , drop = FALSE]
  wk <- if (kind == "month") { labs <- unique(goals_week_label(seq(goals_monday(from), to, by = "week"))); t$weekly[t$weekly$week_label %in% labs & t$weekly$status != "Dropped", , drop = FALSE] } else plans
  pg <- if (kind == "month") lapply(seq_len(nrow(plans)), function(i) goals_ids(plans$annual_goal_ids[i])) else lapply(seq_len(nrow(plans)), function(i) goals_item_goals("", plans$monthly_plan_ids[i], t$monthly))
  served <- unique(c(unlist(pg), unlist(if (nrow(items)) items$goals else list())))
  off <- t$annual$goal_id[t$annual$goal_type == "official" & t$annual$status != "Dropped"]
  done <- sum(plans$status %in% c("Done", "Achieved", "Completed")); ndays <- as.integer(to - from) + 1
  active_days <- if (nrow(items)) length(unique(items$date)) else 0L
  tile <- function(l, v, s, c) sprintf('<div class="bx-kpi" style="--bx-c:%s"><div class="bx-kpi-l">%s</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">%s</div></div>', c, l, v, s)
  kp <- paste0('<div class="bx-kpis">',
    tile(if (kind == "month") "Monthly plans" else "Weekly plans", nrow(plans), sprintf("%d done &middot; %d in progress", done, sum(plans$status == "In progress")), "#008A82"),
    if (kind == "month") tile("Weekly plans", nrow(wk), "in the weeks of this month", "#2E86C1") else "",
    tile("Linked activities", nrow(items), sprintf("on %d of %d days", active_days, ndays), "#8E44AD"),
    tile("Official objectives served", sprintf("%d / %d", length(intersect(served, off)), length(off)), if (length(setdiff(off, served))) paste("not served:", esc(paste(utils::head(setdiff(off, served), 6), collapse = ", ")))
         else "every official objective", if (length(off) && all(off %in% served)) "#1e9e5a" else "#E67E22"), '</div>')
  # activities per objective and per kind
  per_goal <- if (nrow(items)) table(unlist(lapply(items$goals, function(g) if (length(g)) g else "(none)"))) else table(character(0))
  mx <- max(1, per_goal)
  bars <- if (!length(per_goal)) '<div class="bx-empty">No linked activity in this period.</div>' else paste(vapply(names(sort(per_goal, decreasing = TRUE)), function(g) {
    ttl <- t$annual$title[t$annual$goal_id == g]; sprintf('<div class="gs-row"><span class="gs-name" title="%s"><b>%s</b> %s</span><span class="gs-bar"><span style="width:%.0f%%;background:%s"></span></span><span class="gs-v">%d</span></div>',
      esc(ttl[1] %||% ""), esc(g), esc(substr(ttl[1] %||% "", 1, 18)), 100 * per_goal[[g]] / mx, unname(col[g] %||% "#90A4AE"), per_goal[[g]]) }, ""), collapse = "")
  kinds <- if (nrow(items)) table(goals_src_label(items$source_table)) else table(character(0))
  kh <- if (!length(kinds)) '<div class="bx-empty">&mdash;</div>' else paste(sprintf('<div class="gs-row"><span class="gs-name">%s</span><span class="gs-bar"><span style="width:%.0f%%;background:#00A39A"></span></span><span class="gs-v">%d</span></div>',
    esc(names(kinds)), 100 * as.integer(kinds) / max(kinds), as.integer(kinds)), collapse = "")
  dow <- if (nrow(items)) table(factor(format(items$date, "%u"), 1:7)) else table(factor(character(0), 1:7)); mxd <- max(1, dow)
  dh <- paste(vapply(1:7, function(k) sprintf('<div class="gs-col"><span class="gs-colbar" style="height:%.0fpx"></span><b>%d</b><span>%s</span></div>', 4 + 70 * dow[[k]] / mxd, dow[[k]], c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")[k]), ""), collapse = "")
  paste0(kp, '<div class="gs-grid3"><div class="bx-panel"><div class="bx-h">Activities per objective</div>', bars, '</div><div class="bx-panel"><div class="bx-h">By kind</div>', kh,
         '</div><div class="bx-panel"><div class="bx-h">By day of the week <span class="bx-sub">Monday to Sunday</span></div><div class="gs-hist">', dh, '</div></div></div>')
}
GOALS_CSS4 <- "
.gc-title{font-size:18px;font-weight:800;color:#002C3C;margin:2px 0 8px}
.gc-mps{display:flex;flex-direction:column;gap:5px;margin-bottom:10px}
.gc-mp{color:#fff;border-radius:8px;padding:6px 10px;font-size:13px;box-shadow:0 2px 8px rgba(0,44,60,.15)}.gc-mp span{float:right;opacity:.9;font-size:12px}
.gc-head{display:grid;grid-template-columns:repeat(7,1fr);gap:6px;font-weight:700;color:#4A5A63;font-size:12.5px;text-align:center;margin-bottom:4px}
.gc-week{margin-bottom:8px}.gc-wplans{display:flex;flex-direction:column;gap:3px;margin-bottom:3px}
.gc-wp{color:#fff;border-radius:6px;padding:2px 8px;font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.gc-days{display:grid;grid-template-columns:repeat(7,1fr);gap:6px}
.gc-day{background:#fff;border:1px solid #e6ecec;border-radius:8px;min-height:92px;padding:4px 5px;overflow:hidden}
.gc-out{background:#f6f8f8;opacity:.6}.gc-we{background:#F7FBFB}.gc-today{border:2px solid #00A39A}
.gc-dn{font-weight:700;color:#002C3C;font-size:12.5px;margin-bottom:3px}
.gc-it{font-size:11.5px;line-height:1.25;border-radius:5px;padding:2px 4px;margin-bottom:3px;background:color-mix(in srgb,var(--gc) 12%,#fff);color:#22313f;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.gc-sw{display:inline-block;width:8px;height:8px;border-radius:50%;margin-right:3px;vertical-align:middle}.gc-k{font-weight:700;color:#4A5A63}
.gc-wgrid{display:grid;grid-template-columns:repeat(7,1fr);gap:8px}
.gc-wcol{background:#fff;border:1px solid #e6ecec;border-radius:10px;min-height:220px;padding:6px}
.gc-wh{border-bottom:1px solid #eef2f2;margin-bottom:6px;padding-bottom:4px;color:#002C3C;font-size:13px}
.gc-wk-it{border-left:4px solid #90A4AE;background:#F7FBFB;border-radius:6px;padding:4px 6px;margin-bottom:6px;font-size:12px}
.gc-free{color:#b0bec5;font-style:italic;font-size:12px;text-align:center;margin-top:20px}
.gc-legend{display:flex;flex-wrap:wrap;gap:6px 14px;margin-top:10px;font-size:12.5px}.gc-key i{display:inline-block;width:12px;height:12px;border-radius:3px;margin-right:5px;vertical-align:middle}
.gs-grid3{display:grid;grid-template-columns:1.4fr 1fr 1fr;gap:12px}@media(max-width:1100px){.gs-grid3{grid-template-columns:1fr}}
@media(max-width:900px){.gc-days,.gc-head,.gc-wgrid{grid-template-columns:repeat(7,minmax(90px,1fr))}.gc-week,.gc-wgrid{overflow-x:auto}}
"
