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
  "R/bns/utils_techdesign_zz_advanced.R" = "TD_ARCH_TYPES <- list(",                       # 1.4.61
  "R/bns/utils_techdesign_module.R" = "td_arch_ui <- function",                            # 1.4.61
  "R/bns/utils_x5_infographic.R" = "Slide decks and other infographic formats",          # 1.4.57
  "R/utils_save_formats.R" = "every saved PDF page is portrait",                      # 1.4.56
  "www/js/bos_save.js" = "the saved picture is as wide as the drawing itself",
  "R/utils_std_save.R" = "empty margins around the content are cut off",
  "www/js/hub_calls.js" = "hub-btns-gen",                                             # 1.4.55
  "www/js/bos_save.js" = "look_settings.json",
  "R/hub_layout.R" = "function openSetup()",
  "www/js/hub_calls.js" = "API calls this request",                                   # 1.4.54
  "R/hub_quality.R" = "hub_q_label <- function",
  "R/bns/utils_render_v4.R" = "rv4_render <- function",                               # 1.4.59
  "R/bns/utils_render_v4s.R" = "rv4s_hoq <- function",                                # 1.4.59
  "R/bns/utils_techdesign_example.R" = "td_example_html <- function",                 # 1.4.59
  "R/bns/utils_x6_region_paths.R" = "IG_REGION_PATHS <- list(",                       # 1.4.59                                     # 1.4.58
  "R/hub_progress.R" = "hub_req_begin <- function",
  "R/hub_progress.R" = "hub_call_guard <- function",                                  # 1.4.53
  "R/hub_content.R" = "HUB_SOURCE_RETRIES <- 0L",
  "R/utils_upload_gate.R" = "CLAUDE_AUTO_CONTINUE <- 0L",
  "R/bns/utils_techdesign_matrix.R" = "tdm_one_call_suffix <- function",
  "R/bns/utils_x5_infographic.R" = "ig_one_call_suffix <- function",
  "R/hub_progress.R" = "hub_progress_open <- function",                               # 1.4.52
  "www/js/bos_save.js" = "window.bosOpenPersist = function",
  "R/utils_std_save.R" = "opened by the Windows shell",
  "R/bns/utils_api.R" = "hub_progress_open(self$hub_session, progress_callback)",
  "R/api_manager.R" = "hub_progress_open(self$hub_session, progress_callback)",
  "modules/Knowledge Suite/Technical Designs/techdesign_infographic.R" = "Infographic title:",   # 1.4.51
  "modules/Knowledge Suite/Technical Designs/techdesign_matrix.R" = "Matrix title:",
  "modules/Project Application/claude_diagrams.R" = "Diagram title:",
  "modules/Project Application/diagram_generator.R" = "Diagram title:",
  "www/js/hub_anim.js" = "function runTree(S, my)",                                   # 1.4.49
  "R/hub_content.R" = "hub_keep_marks <- function",
  "R/utils_upload_gate.R" = "one message only (the corner one)",
  "R/utils_diagram_export.R" = "visualize_mindmap = c(\"maps_view\", \"Mind Map\")",
  "modules/Knowledge Suite/Mind Map/visualize_mindmap.R" = "a curve bowing out to the left",
  "www/js/bos_save.js" = "function buildCopy(targetId, forHtml)",                     # 1.4.48
  "R/hub_content.R" = "hub_fit_reply <- function",
  "modules/Knowledge Suite/Mind Map/visualize_mindmap.R" = "shown IN FULL",
  "R/bns/utils_render_v3.R" = "hub_cut_note(s, n * max)",
  "R/utils_diagram_export.R" = "diagram_save_ui <- function(id, formats = c(\"html\", DIAGRAM_IMAGE_FORMATS), title = \"Save diagram\", palette_target = NULL, grid = FALSE)",
  "R/utils_diagram_export.R" = "DIAGRAM_WRAPPED_TABS <- list(",                     # 1.4.47
  "modules/Project Application/diagram_generator.R" = "DG_OPENAI_MODELS <- c(",
  "modules/Project Application/claude_diagrams.R" = "pa_store_parts(ns)",
  "modules/Home/app_diagram_recommender.R" = "Recommender setup",
  "modules/Knowledge Suite/Strategic Analysis/generate_diagram.R" = "hub_saved_server(input, output, session, api_manager, \"diagram\")",
  "modules/Knowledge Suite/Mind Map/generate_mindmap.R" = "generate_mindmap_parts <- function",
  "R/hub_content.R" = "HUB_OPT_OWNER <- list(",
  "R/hub_layout.R" = "hub_options_grid <- function",                                   # 1.4.47
  "R/utils_std_save.R" = "std_look_grid <- function",
  "R/bns/utils_techdesign_module.R" = "td_std_boxes <- function",
  "R/bns/utils_techdesign_social_module.R" = "social_tab_parts <- function",
  "R/utils_nav.R" = "mid %in% HUB_STD_TABS",
  "www/js/hub_anim.js" = "function staticBar(lab)",                                   # 1.4.46
  "www/js/bos_save.js" = "window.HubAnim.staticBar(lab ? lab.textContent",
  "R/bns/utils_render_v3.R" = "H <- max(H, ceiling(bottom + 18))",
  "R/bns/utils_techdesign_module.R" = "td_wrap_ui <- function",
  "R/bns/utils_techdesign_social_module.R" = "each title is its own design",
  "R/hub_content.R" = 'HUB_STRONG_MODEL <- "claude-sonnet-5-5"',
  "R/utils_nav.R" = 'techdesign_ml = "techdesign_arch"',
  "R/bns/utils_gdrive.R" = 'techdesign_arch = c("techdesign_ml"',
  "modules/Knowledge Suite/Technical Designs/techdesign_arch.R" = "TD_ARCH_KINDS",
  "modules/Knowledge Suite/Technical Designs/techdesign_social.R" = "TD_SOCIAL_KINDS",
  "www/js/hub_anim.js" = "function record(S)",
  "R/bns/utils_techdesign_story.R" = "function record()",
  "R/bns/utils_techdesign_render.R" = "fa-list-ol",
  "R/utils_gdrive.R" = "up$folder <- folder",
  "www/js/bos_save.js" = "function fixSvgMargins(root)",
  "R/hub_content.R" = "hub_formula_rules <- function",
  "R/hub_charts.R" = "display:block;margin:0 auto;max-width",
  "R/bns/utils_common.R" = "hub_clean_stored <- function",
  "R/utils_save_formats.R" = "footer$offset",
  "www/js/bos_save.js" = "window.bosSaveVideo = function",
  "R/utils_std_save.R" = "std_open_drive_button <- function",
  "R/bns/utils_claude_stream.R" = "claude_keep_answer <- function",
  "R/hub_content.R" = "the tab is the module that is making the call",
  "R/hub_content.R" = "hub_clean_heading_marks <- function",
  "R/utils_save_formats.R" = "save_gap_cut <- function",
  "R/utils_std_save.R" = "hub_inline_fa(",
  "www/js/bos_save.js" = "did not appear within 2 minutes",
  "R/api_manager.R" = "open = attr(txt",   # 1.4.68: this text is in api_manager.R (was listed under utils_upload_gate.R)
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
  "www/js/hub_anim.js" = "RECIPES.own_steps = function",                             # 1.4.60: Play on the redrawn diagrams
  "R/bns/utils_render_v4.R" = "data-v4=",                                             # 1.4.60
  "modules/Website Analytics/conversions.R"          = "Enquiries by topic",
  "modules/Day Planner/generate_schedule.R"          = "auto_include",
  "modules/Knowledge Suite/Strategic Analysis/diagram_tool_guide.R" = "PROBLEM SOLVING & SYNTHESIS",
  "modules/Knowledge Suite/Strategic Analysis/generate_diagram.R" = "spider_axes",
  "R/bns/utils_techdesign_render.R"                  = "td_layers_html",   # 1.4.68 (was td-speed)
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
  "R/bns/utils_techdesign_social_module.R"           = "selectInput(ns(\"algo\"), \"Algorithm:\"",
  # 1.4.68
  "R/bns/utils_techdesign_parse.R"                   = "decision   = c(\"title\", \"text\")",
  "R/bns/utils_techdesign_module.R"                  = "td_usecase_ui",
  "R/bns/utils_techdesign_story.R"                   = "td_story_guess_ids",
  "R/bns/utils_techdesign_zz_advanced.R"             = "tda_arrow_legend",
  "R/utils_std_save.R"                               = "GIF kept to 24 million pixels",
  "seed/techdesign_usecases/usecase_coding.txt"      = "@layer",
  # 1.4.69
  "R/dpet/utils_goals.R"                             = "goals_link_save <- function",
  "R/suite_dpet.R"                                   = "\"utils_goals.R\"",
  "modules/Day Planner/goals_annual.R"               = "goals_add_annex(",
  "modules/Day Planner/goals_monthly.R"              = "goals_save_monthly(",
  "modules/Day Planner/goals_weekly.R"               = "goals_save_weekly(",
  "modules/_module_registry.yml"                     = "goals_weekly: \"Weekly Plans\"",
  "modules/Day Planner/generate_schedule.R"          = "gl_save(\"day_scheduler\"",
  "modules/Exercise Tracker/generate_workout.R"      = "gl_save(\"exercise_log\"",
  "modules/Travel Planning/travel_itinerary_planner.R" = "gl_save(\"plan_items\"",
  "modules/Events Scheduling/scan_events.R"          = "goals_link_events(gl_save",
  "modules/Day Planner/schedule_add_commitment.R"    = "gl_save(\"monthly_commitments\"",
  # 1.4.70
  "seed/personal_development.json"                   = "\"selfworth\"",
  "modules/Exercise Tracker/personal_development.R"  = "goals_set_areas(",
  "modules/Day Planner/goals_monthly.R"              = "sub_ids = input$subs",
  "modules/Day Planner/goals_weekly.R"               = "sub_ids = input$subs",
  "modules/_module_registry.yml"                     = "sec_personal_dev",
  "R/dpet/utils_goals.R"                             = "goals_coverage <- function",
  # 1.4.71
  "seed/personal_development.json"                   = "\"rest_nutrition\"",
  "R/dpet/utils_goals.R"                             = "goals_status_html <- function",
  "modules/Day Planner/goals_annual.R"               = "goals_picked(input, \"areas\")",
  "modules/Exercise Tracker/personal_development.R"  = "pd-nav-b",
  # 1.4.72
  "R/hub_bizexec.R"                                  = "bx_send_item <- function",
  "modules/Business Execution/biz_dashboard.R"       = "biz_dashboard_server",
  "modules/Business Execution/biz_queue.R"           = "open_id(",
  "modules/Business Execution/biz_grants.R"          = "bx_assess_prompt(",
  "modules/Business Execution/biz_automation.R"      = "bx_run_due(",
  "tools/hub_jobs.R"                                 = "bx_run_due(m, senders, \"job\")",
  "modules/_module_registry.yml"                     = "sec_business_exec",
  # 1.4.73
  "seed/personal_development.json"                   = "Intelligence & Judgement",
  # 1.4.74
  "R/utils_nav.R"                                    = "nav_lazy_wire <- function",
  "R/utils_nav.R"                                    = "NAV_FILL_JS <- ",
  # 1.4.81: sources row in the animation box; no turning circles
  "R/utils_nav.R"                                    = "nav_move_src <- function",
  "www/css/global.css"                               = "the progress bar replaces it",
  "R/hub_progress.R"                                 = "the recommenders show the bar too",
  # 1.4.80: one list per choice; readable multi-part PDFs
  "R/utils_save_formats.R"                           = "save_pdf_cols <- function",
  "www/js/bos_save.js"                               = "window.__bosLastMeasure",
  "R/bns/utils_techdesign_module.R"                  = "picked automatically for",
  # 1.4.79: one Start-from choice in Technical Designs; A4-width saved pictures
  "R/bns/utils_techdesign_module.R"                  = "td_start_ui <- function",
  "www/js/bos_save.js"                               = "else if (w0 > 860) w0 = 860;",
  # 1.4.78: no re-reads when other tabs open; Debug Console re-attach; other connections
  "R/dpet/utils_api.R"                               = "gate_flag = function(rv, key, test)",
  "R/hub_bizexec.R"                                  = "root$userData$bx_flags",
  "global.R"                                         = "Log capture re-attached",
  "R/utils_local_creds.R"                            = "hub_more_lights <- function",
  # 1.4.77: the section on screen starts its tabs; honest BigQuery light
  "R/utils_nav.R"                                    = "function onScreen()",
  "R/utils_local_creds.R"                            = "hub_bq_light <- function",
  "R/suite_bns.R"                                    = "waiting for its screens before loading its table",
  "modules/Funding Programmes/funding_browse.R"      = "fp-toolbar",
  "global.R"                                         = "hub_bq_trace()",
  # 1.4.76: CollaborationPlanning screens on the shared cp_ tables
  "R/suite_cp5.R"                                    = "cp5_to08 <- function",
  "R/suite_cp5.R"                                    = "CP5_ONLY_TABLES",
  "R/collab_planning05/modules/work_packages.R"      = "work_packages_ui",
  "modules/Collaboration Planning/cp_budget.R"       = "cp5_server",
  "global.R"                                         = 'source("R/suite_cp5.R")',
  "modules/_module_registry.yml"                     = "cp_partner_match",
  "global.R"                                         = "nav_page_head(),",
  "global.R"                                         = "nav_lazy_wire(input, output, session",
  "R/suite_bns.R"                                    = "session$userData$nav_ready",
  "R/dpet/utils_goals.R"                             = "goals_month_cal_html <- function",
  "modules/Day Planner/goals_weekly.R"               = "goals_week_cal_html(",
  "modules/Day Planner/goals_annual.R"               = "goals_matrix_html("
)

app_self_check <- function(version = get0("APP_VERSION", ifnotfound = "")) {
  stale <- character(0); missing <- character(0)
  for (i in seq_along(APP_FILE_MARKS)) {   # 1.4.68: by position - a file listed twice had only its first mark checked
    f <- names(APP_FILE_MARKS)[i]
    if (!file.exists(f)) { missing <- c(missing, f); next }
    txt <- tryCatch(paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
                    error = function(e) "")
    if (!grepl(APP_FILE_MARKS[[i]], txt, fixed = TRUE)) stale <- c(stale, f)
  }
  stale <- unique(stale); missing <- unique(missing)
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
