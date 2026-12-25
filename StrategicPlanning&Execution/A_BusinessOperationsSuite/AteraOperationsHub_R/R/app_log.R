# =============================================================================
# R/app_log.R - one way of writing anything worth seeing (18 Dec 2026)
#
# Everything written with app_log() goes to the console (stdout), which is
# where the Debug Console tab and the session log file both read from:
#
#   cat()/print()          -> sink(split = TRUE) at the top of global.R
#                             -> debug_log_buffer -> API Settings > Debug Console
#   messages, warnings,    -> sunk to a temporary file by session_log.R and
#   errors (stderr)           printed back to stdout every 2 seconds with a
#                             "[stderr]" mark, so they land in the same place
#   package startup notes  -> caught around the library() block in global.R
#
# So one tab shows the lot: key loading and API sign-ins, the calendar, table
# checks, R's own warnings and errors, and what the packages said while they
# loaded.
#
# Use it instead of a bare cat() for anything the owner might need to see when
# something does not work:
#   app_log("Titan: signed in as ...", tag = "Keys")
#   app_log("Titan: the server refused the sign-in", tag = "Keys", level = "warn")
#   app_log(paste("Titan:", conditionMessage(e)), tag = "Keys", level = "error")
# =============================================================================

# Writes one timestamped line per message. `level` only changes the mark in
# front, so a problem is easy to find by eye (and by searching for "ERROR").
# Every line this app writes carries this marker, so when a second Shiny app is run in the same R session - its
# output lands in the same console and the same Debug Console - it is obvious which lines are ours
# (owner, 18 Dec 2026).
APP_LOG_MARK <- "Hub"

app_log <- function(msg, tag = "App", level = "info") {
  tag <- paste0(APP_LOG_MARK, "/", tag)
  mark <- switch(level, warn = "WARNING: ", error = "ERROR: ", "")
  txt <- paste0(as.character(msg), collapse = " ")
  lines <- strsplit(txt, "\n", fixed = TRUE)[[1]]
  if (!length(lines)) lines <- ""
  stamp <- format(Sys.time(), "%H:%M:%S")
  head_line <- sprintf("%s [%s] %s%s", stamp, tag, mark, lines[1])
  rest <- if (length(lines) > 1) lines[-1] else character(0)
  # one cat, one trailing newline: cat(sep = "\n") would leave a blank line between entries
  tryCatch(cat(paste0(paste(c(head_line, rest), collapse = "\n"), "\n")), error = function(e) NULL)
  invisible(NULL)
}

# Runs `expr` and sends any message or warning it raises to the console as
# well, so things that happen before the stderr capture starts (loading the
# packages, above all) still reach the Debug Console. The condition is muffled
# afterwards only so it is not printed twice.
# A banner at the start of a run: where one app's output ends and the next begins.
app_log_banner <- function(name, version = "", modules = NA_integer_) {
  bits <- c(name, if (nzchar(version)) paste0("v", version), if (!is.na(modules)) sprintf("%d modules", modules),
            format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  line <- paste(bits, collapse = " | ")
  tryCatch(cat(paste0("\n===== ", line, " =====\n")), error = function(e) NULL)
  invisible(NULL)
}

app_log_while <- function(expr, tag = "App") {
  withCallingHandlers(
    expr,
    message = function(m) {
      t <- sub("\n$", "", conditionMessage(m))
      if (nzchar(trimws(t))) app_log(t, tag = tag)
      invokeRestart("muffleMessage")
    },
    warning = function(w) {
      app_log(conditionMessage(w), tag = tag, level = "warn")
      invokeRestart("muffleWarning")
    }
  )
}


# ---------------------------------------------------------------------------------------------------------
# Does the folder on disk really hold this version?
#
# Unzipping over a running / read-only folder on Windows can leave some files behind at their old contents
# while others update - it happened with trends.R, and three fixes in 1.4.10 looked like regressions in the
# owner's log for the same reason. Each entry is a short piece of text that only the CURRENT version of that
# file contains. Cheap (a handful of small reads) and it runs once, at start.
APP_FILE_MARKS <- list(
  "www/js/bos_save.js" = "function fixSvgMargins(root)",
  "R/hub_content.R" = "hub_formula_rules <- function",
  "R/hub_charts.R" = "display:block;margin:0 auto;max-width",
  "R/bns/utils_common.R" = "hub_clean_stored <- function",
  "R/utils_save_formats.R" = "footer$offset",
  "www/js/bos_save.js" = "never the Play bar",
  "R/utils_std_save.R" = "has_caption",
  "R/bns/utils_claude_stream.R" = "claude_keep_answer <- function",
  "R/hub_content.R" = "the tab is the module that is making the call",
  "R/hub_content.R" = "hub_clean_heading_marks <- function",
  "R/utils_save_formats.R" = "save_gap_cut <- function",
  "R/utils_std_save.R" = "hub_inline_fa(",
  "www/js/bos_save.js" = "did not appear within 2 minutes",
  "R/utils_upload_gate.R" = "open = attr(txt",
  "global.R" = ".debug_log_find <- function",
  "R/hub_directory.R" = "hub_directory_rows <- function",
  "R/hub_charts.R" = "hc_place_labels <- function",
  "www/js/hub_visual.js" = "hubEnrich",
  "modules/Home/app_diagram_directory.R" = "app_diagram_directory_ui",
  "R/hub_content.R" = "No source is stored with this diagram",
  "R/hub_funding.R" = "no code fence",
  "R/bns/utils_common.R"                             = "problem_solving         = c(\"issue_tree\"",
  "R/bns/utils_techdesign_module.R" = "hub_quiet",
  "R/utils_diagram_export.R" = "DIAGRAM_MERMAID_ANIM",
  "R/utils_std_save.R" = "std_open_saved <- function",
  "R/utils_upload_gate.R"                            = "auto_pipe_run <- function",
  "R/bns/utils_render_v2.R"                          = "no red/green sliver",
  "www/js/bos_kg_live.js"                            = "BosKGFactory",
  "www/js/bos_save.js"                               = "fitPage",
  "R/api_manager.R"                                  = "if (is.atomic(v) && length(v) == 1 && (is.na(v)",
  "R/suite_dpet.R"                                   = "dpet_fn <- function",
  "R/utils_auto_keys.R"                              = "dpet_fn(\"titan_parse_auth_file\")",
  "R/session_log.R"                                  = "session_log_unstyle",
  "R/api_manager.R"                                  = "suppressWarnings(tryCatch(shinyFiles::getVolumes",
  "R/utils_math_safe.R"                              = "math_safe_html",
  "R/utils_table_rich.R"                             = "rt_pdf",
  "modules/Travel Planning/travel_itinerary_planner.R" = "event_register(\"plotly_click\")",
  "www/js/bos_save.js"                               = "savedTableControls",
  "www/js/dropdown_fix.js"                           = "dropdownParent",
  "www/css/global.css"                               = "bos-menu-open",
  "www/bns/bns.css"                                  = "svg.ss-spaghetti-svg",
  "R/bns/utils_api.R" = "hub_extras_row",
  "R/utils_nav.R"                                    = "NAV_WRAPPED",
  "R/bns/utils_render_v3.R"                          = "rv3_spider <- function",
  "R/hub_outreach.R"                                 = "hub_send_mail <- function",
  "R/hub_plan_items.R"                               = "hub_day_fixed_points <- function",
  "R/bns/utils_techdesign_story.R"                   = "td_story_plan <- function",
  "www/js/hub_anim.js" = "generic_svg",
  "modules/Website Analytics/conversions.R"          = "Enquiries by topic",
  "modules/Day Planner/generate_schedule.R"          = "auto_include",
  "modules/Knowledge Suite/Strategic Analysis/diagram_tool_guide.R" = "PROBLEM SOLVING & SYNTHESIS",
  "modules/Knowledge Suite/Strategic Analysis/generate_diagram.R" = "spider_axes",
  "R/bns/utils_techdesign_render.R"                  = "td-speed",
  "R/bns/utils_suite_tabs.R"                         = "parsed_text(",
  "R/utils_gcp.R"                                    = "check run:",
  "modules/Strategy Canvases/canvas_generate.R"      = "status = \"roadmapBulkStatus\"",
  "modules/_module_registry.yml"                     = "maps_view: \"View\"",
  "modules/Knowledge Suite/Mind Map/maps_view.R"     = "MAPS_VIEW_KINDS",
  "modules/Knowledge Suite/Mind Map/maps_generate.R" = "MAPS_GENERATE_KINDS",
  "modules/Strategy Canvases/de_roadmap_view.R"      = "canvas_view_actions_server",
  "modules/Knowledge Suite/Knowledge Graph/visualize_kg_d3.R" = "kgsrc_ui(ns)",
  "modules/Knowledge Suite/Knowledge Graph/visualize_kg_cytoscape.R" = "kgsrc_ui(ns)",
  "R/bns/utils_bq_lazy.R"                            = "visualize_kg_d3 = c(\"kg\", \"mindmap\")",
  "R/bns/utils_techdesign_social_module.R"           = "td_genre_topic_ui(ns),\n      selectInput(ns(\"algo\")"
)

app_self_check <- function(version = get0("APP_VERSION", ifnotfound = "")) {
  stale <- character(0); missing <- character(0)
  for (f in names(APP_FILE_MARKS)) {
    if (!file.exists(f)) { missing <- c(missing, f); next }
    txt <- tryCatch(paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
                    error = function(e) "")
    if (!grepl(APP_FILE_MARKS[[f]], txt, fixed = TRUE)) stale <- c(stale, f)
  }
  if (!length(stale) && !length(missing)) {
    app_log(sprintf("All %d checked files match version %s.", length(APP_FILE_MARKS), version), tag = "SelfCheck")
    return(invisible(TRUE))
  }
  if (length(missing))
    app_log(paste0("These files are MISSING from the app folder:\n  ", paste(missing, collapse = "\n  ")),
            tag = "SelfCheck", level = "error")
  if (length(stale))
    app_log(paste0("These files are OLDER than version ", version, " - the unzip did not replace them, so the ",
                   "fixes in them are not running:\n  ", paste(stale, collapse = "\n  "),
                   "\n  Close R, delete the app folder completely, then unzip again."),
            tag = "SelfCheck", level = "error")
  invisible(FALSE)
}
