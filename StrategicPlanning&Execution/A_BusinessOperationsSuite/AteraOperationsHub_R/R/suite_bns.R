# R/suite_bns.R
# =============================================================================
# BooksNetworksStrategySixS (v1.5.0) inside the Atera Operations Hub.
#
# Same approach as R/suite_dpet.R and R/suite_ga.R: the app's tested code runs UNCHANGED, in its own environment.
#   * R/bns/*.R are its shared files (parsers, prompts, renderers, its APIManager for its 8 BigQuery tables in dataset
#     Wonderfulp_March, Google Drive saving, Library, Technical Designs ...). They are sourced into BNS_ENV in the app's
#     own order, so its ~580 helpers never replace the hub's functions of the same name (gd_*, safe_sql_escape ...).
#   * Its tabs (registry entries with `suite: bns`, files in modules/Knowledge Suite/<its group>/) are sourced into BNS_ENV
#     too; only <id>_ui / <id>_server are put in the global environment. Each tab's UI is wrapped in
#     <div class="bns-scope"> so its styles (www/bns/bns.css) only apply to its own pages.
#   * Its sidebar groups became sections of the hub's main groups (Strategy & Analysis, Knowledge & Library, Technical
#     Designs); its connection tabs are in API Settings. Its own Debug Console is not used: the hub's one shows its log.
#   * Per browser session bns_wire() does what its app.R server did: one APIManager (its Claude + BigQuery connection,
#     keys read from the same keys folder as the rest of the hub), "Save to Google Drive", tab servers built the first
#     time their section is opened, and each suite's table checked the first time a tab that needs it is shown.
#   * Comfort features of that app (header buttons: read aloud, text size, dark mode; dictation on text boxes) now work
#     on every page of the hub (www/bns/js/app_ux.js).
# =============================================================================

BNS_ENV <- new.env(parent = globalenv())
local({
  pins <- list(validate = shiny::validate, need = shiny::need, req = shiny::req, layout = plotly::layout,
               config = plotly::config, filter = dplyr::filter, select = dplyr::select, lag = dplyr::lag)
  for (n in names(pins)) assign(n, pins[[n]], envir = BNS_ENV)
})

BNS_FILES <- c("utils_common.R", "utils_decision_tree.R", "utils_dt_workbench.R", "utils_question_wheel.R", "utils_api.R",
               "utils_local_creds.R", "utils_gdrive.R", "utils_bq_lazy.R", "utils_techdesign_catalog.R",
               "utils_techdesign_catalog_zalgo.R", "utils_techdesign_catalog_zsocial.R", "utils_techdesign_parse.R",
               "utils_techdesign_render.R", "utils_techdesign_module.R", "utils_techdesign_actions.R", "utils_td_hubs.R",
               "utils_suite_tabs.R", "utils_techdesign_social_module.R", "utils_techdesign_social_handbook.R",
               "utils_techdesign_algo_handbook.R", "utils_claude_stream.R", "utils_techdesign_matrix.R",
               "utils_techdesign_matrix_render.R", "utils_x1_infographic_render.R", "utils_x2_infographic_blocks.R",
               "utils_x3_infographic_dash.R", "utils_x4_infographic_flow.R", "utils_x5_infographic.R",
               "utils_source_check.R", "utils_library.R", "utils_diagram_editor.R")
for (f in BNS_FILES) sys.source(file.path("R", "bns", f), envir = BNS_ENV, keep.source = FALSE)

# The hub's keys folder and navigation, used by its code
BNS_ENV$app_cred_dir <- function() cred_dir()
BNS_ENV$td_nav <- function(session, tab) nav_goto(session, tab)
BNS_ENV$app_nav <- BNS_ENV$td_nav
cat(sprintf("✓ [Knowledge Suite] %d BooksNetworksStrategySixS files loaded\n", length(BNS_FILES)))

# Its tabs: which BigQuery suite (table) each needs, from its folder (as APP_BQ_REGISTRY_MAP did by sidebar group)
BNS_FOLDER_BQ <- c("Book Summary" = "books", "Flex Table" = "flex", "Mind Map" = "mindmap", "Knowledge Graph" = "kg",
                   "Sankey Graph" = "sankey", "Strategic Analysis" = "diagram", "Six Sigma Analysis" = "sixsigma",
                   "Technical Designs" = "techdesign", "Library" = "techdesign")
BNS_EAGER <- c("bigquery_auth", "claude_api_config", "google_drive_config")   # its connection tabs start at once
BNS_MODULES <- character(0)
BNS_TAB_BQ <- list()

bns_source_module <- function(path, mod_id, meta) {
  sys.source(path, envir = BNS_ENV, keep.source = FALSE)
  ui_fn <- paste0(mod_id, "_ui"); server_fn <- paste0(mod_id, "_server")
  if (!exists(ui_fn, envir = BNS_ENV, inherits = FALSE) || !exists(server_fn, envir = BNS_ENV, inherits = FALSE)) return(FALSE)
  ui <- get(ui_fn, envir = BNS_ENV)
  assign(ui_fn, function(id) shiny::div(class = "bns-scope", ui(id)), envir = globalenv())
  assign(server_fn, function(id, api_manager) {
    b <- shiny::getDefaultReactiveDomain()$userData$bns
    if (is.null(b)) return(invisible(NULL))
    if (id %in% BNS_EAGER) b$build(id) else b$pending <- c(b$pending, id)
    invisible(NULL)
  }, envir = globalenv())
  BNS_MODULES <<- c(BNS_MODULES, mod_id)
  grp <- basename(meta$folder %||% "")
  bq <- unname(BNS_FOLDER_BQ[grp])
  if (length(bq) == 1 && !is.na(bq) && !grepl(BNS_ENV$APP_BQ_STATIC, mod_id))
    BNS_TAB_BQ[[mod_id]] <<- if (!is.null(BNS_ENV$APP_BQ_EXTRA[[mod_id]])) BNS_ENV$APP_BQ_EXTRA[[mod_id]] else bq
  TRUE
}

# Head tags: its styles (scoped), the browser libraries its diagrams and exports use, and its scripts.
bns_head <- function() {
  cdn <- function(url) shiny::tags$script(src = url)
  shiny::tagList(
    shiny::tags$link(rel = "stylesheet", type = "text/css", href = "bns/bns.css"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/d3/7.8.5/d3.min.js"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/d3-sankey/0.12.3/d3-sankey.min.js"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/cytoscape/3.28.1/cytoscape.min.js"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/mathjax/2.7.7/MathJax.js?config=TeX-AMS-MML_HTMLorMML"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/html2canvas/1.4.1/html2canvas.min.js"),
    cdn("https://cdnjs.cloudflare.com/ajax/libs/jspdf/4.2.1/jspdf.umd.min.js"),   # one jsPDF for the whole hub (loaded last)
    cdn("https://cdn.jsdelivr.net/gh/gitbrent/pptxgenjs@3.12.0/dist/pptxgen.bundle.js"),
    cdn("bns/js/app_boot.js"), cdn("bns/js/gdrive_export.js"), cdn("bns/js/diagram_export.js"),
    cdn("bns/js/question_wheel.js"), cdn("bns/js/infographic_export.js"), cdn("bns/js/app_ux.js"),
    shiny::tags$script(shiny::HTML("
      if (typeof MathJax !== 'undefined') {
        MathJax.Hub.Config({
          tex2jax: { inlineMath: [['$','$'], ['\\\\(','\\\\)']], displayMath: [['$$','$$'], ['\\\\[','\\\\]']], processEscapes: true },
          'HTML-CSS': { linebreaks: { automatic: true } }, SVG: { linebreaks: { automatic: true } }
        });
      }")))
}

# Body parts: the hidden upload input of "Save to Google Drive", and the sidebar box with its table checks.
bns_body_ui <- function() BNS_ENV$gd_page_ui()
bns_sidebar_ui <- function() shiny::tags$div(style = "padding:10px 12px; background-color:rgba(0,44,60,.55); margin:6px 8px 8px; border-radius:10px;",
  shiny::tags$div(style = "color:#b2e0db; font-size:11px; font-weight:700; margin-bottom:4px;", "KNOWLEDGE TABLES (ON DEMAND)"),
  shiny::uiOutput("bq_checks"))

# -----------------------------------------------------------------------------
# Per-session wiring (its app.R server). Called from create_server() BEFORE the module servers are registered.
# -----------------------------------------------------------------------------
bns_wire <- function(input, output, session, layout) {
  E <- BNS_ENV
  api <- E$APIManager$new()
  checks <- shiny::reactiveVal(list())
  b <- new.env()
  b$api <- api
  b$pending <- character(0)
  b$built <- character(0)
  b$build <- function(id) {
    if (id %in% b$built) return(invisible(FALSE))
    b$built <- c(b$built, id)
    fn <- get0(paste0(id, "_server"), envir = E, inherits = FALSE)
    if (is.null(fn)) return(invisible(FALSE))
    t0 <- Sys.time()
    tryCatch(fn(id, api), error = function(e) cat("[Knowledge Suite] tab", id, "failed to start:", conditionMessage(e), "\n"))
    dt <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (dt > 0.5) cat(sprintf("[Knowledge Suite] tab %s built in %.1f s\n", id, dt))
    invisible(TRUE)
  }
  session$userData$bns <- b

  # keys: read a moment after the page is open (its app_boot.js sends `app_boot`), from the hub's keys folder
  shiny::observeEvent(input$app_boot, {
    shiny::isolate({
      tryCatch(E$app_cred_autoload(api), error = function(e) cat("[Knowledge Suite] key auto-load failed:", conditionMessage(e), "\n"))
      tryCatch(E$app_cred_env_fallback(api), error = function(e) cat("[Knowledge Suite] environment fallback failed:", conditionMessage(e), "\n"))
      if (!E$gd_configured()) tryCatch(E$gd_autoload(api), error = function(e) cat("[Knowledge Suite] Google Drive auto-load failed:", conditionMessage(e), "\n"))
    })
    tryCatch(E$lib_due_toast(), error = function(e) NULL)   # Library: review cards and decisions due today
  }, once = TRUE)

  output$bq_checks <- shiny::renderUI(E$app_bq_checks_render(checks, api))
  E$gd_server_hooks(input, output, session, api)   # "Save to Google Drive" on its visualisation tabs

  # section id -> its tabs from this app; module id -> section
  sec_mods <- list()
  for (g in layout$groups) for (s in g$sections) {
    m <- intersect(s$modules, BNS_MODULES)
    if (length(m)) sec_mods[[s$id]] <- m
  }

  set_state <- function(g, status, msg = "", what = "checking tables ...") {
    cur <- shiny::isolate(checks()); cur[[g]] <- list(status = status, msg = msg, label = E$APP_BQ_LABELS[[g]], what = what); checks(cur)
  }
  request <- function(groups) {
    if (!length(groups) || !isTRUE(shiny::isolate(api$bq_connected))) return()
    cur <- shiny::isolate(checks())
    busy <- names(cur)[vapply(cur, function(x) identical(x$status, "checking"), TRUE)]
    need <- setdiff(groups, c(shiny::isolate(api$bq_groups_loaded), busy))
    if (!length(need)) return()
    for (g in need) set_state(g, "checking")
    session$sendCustomMessage("bq_go", list(groups = as.list(need)))
  }

  # A section of this app opened: build its tabs' servers (once), then load the table of the tab on screen (once).
  inner_inputs <- function() lapply(names(sec_mods), function(s) input[[paste0("tabs_", s)]])
  shiny::observeEvent(c(list(input$sidebar_menu, api$bq_conn_tick()), inner_inputs()), {
    sec <- input$sidebar_menu
    if (is.null(sec)) return()
    mods <- sec_mods[[sec]]
    if (is.null(mods)) {                         # a one-tab section keeps the module id as its tab name
      if (sec %in% BNS_MODULES) mods <- sec else return()
    }
    for (m in mods) b$build(m)
    leaf <- if (length(mods) > 1) (input[[paste0("tabs_", sec)]] %||% mods[[1]]) else mods[[1]]
    request(BNS_TAB_BQ[[leaf]])
  }, ignoreNULL = FALSE)

  shiny::observeEvent(input$bq_go_run, {
    for (g in unlist(input$bq_go_run$groups)) {
      lab <- E$APP_BQ_LABELS[[g]]; id <- paste0("bq_open_", g)
      if (g %in% api$bq_groups_loaded) { set_state(g, "ready", sprintf("%s: ready", lab)); next }
      shiny::showNotification(sprintf("Checking %s tables in BigQuery ...", lab), id = id, duration = NULL, type = "message")
      res <- tryCatch(api$bq_open_group(g), error = function(e) e)
      if (inherits(res, "error")) {
        cat("[BigQuery]", lab, "failed to load:", conditionMessage(res), "\n")
        set_state(g, "error", substr(conditionMessage(res), 1, 150))
        shiny::showNotification(sprintf("%s could not be loaded from BigQuery: %s", lab, conditionMessage(res)), id = id, duration = NULL, type = "error")
      } else {
        txt <- sprintf("%s ready%s (%.1f s)", lab, if (is.na(res$rows)) "" else sprintf(": %d %s", res$rows, E$APP_BQ_NOUNS[[g]]), res$seconds)
        set_state(g, "ready", txt)
        shiny::showNotification(paste0(txt, "."), id = id, duration = 5, type = "message")
      }
    }
  })
  invisible(b)
}
