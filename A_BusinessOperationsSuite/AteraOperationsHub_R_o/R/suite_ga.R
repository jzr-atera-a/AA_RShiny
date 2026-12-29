# R/suite_ga.R
# =============================================================================
# Website Analytics - the Atera Analytics (GA4) dashboard inside this app.
#
# Same approach as R/suite_dpet.R: the dashboard's tested code runs UNCHANGED, in its own environment.
#   * R/ga/*.R are the dashboard's core files (helpers, GA4 Data API client, demo data, analytics, Google Drive,
#     chart export). They are sourced into GA_ENV, so their helpers (card(), nav-free fmt_*(), gdrive ...) never
#     replace this app's functions of the same name, and this app's packages (dplyr, jsonlite ...) cannot hide the
#     shiny/plotly functions the dashboard relies on (pinned below, exactly as the dashboard's app.R does).
#   * Its pages (registry entries with `suite: ga`, files in modules/Website Analytics/) are sourced into GA_ENV too;
#     only <id>_ui / <id>_server are put in the global environment, where the module loader finds them. Each page UI
#     is wrapped in <div class="ga-scope"> so the dashboard's styles (www/ga/ga.css) only apply to its own pages.
#   * Sidebar: main group "Website Analytics" (below Communications) with the dashboard's groups as sections and
#     its pages as horizontal tabs. Its connection pages live in API Settings: "Google Analytics" and
#     "Analytics Charts Drive". (Its own Debug Console is not added: API Settings > Debug Console already shows
#     everything the dashboard prints.)
#   * Per browser session ga_wire() builds what the dashboard's app.R server built: the GA4 connection (app),
#     the Drive connection for saving charts (drive), the Period / Compare bar and the shared query function
#     (ctx), the demo/live banner, and the chart "Save" dialog.
#   * Its keys are remembered in credentials/ next to app.R (service-account.json, config.json, drive-*.json),
#     as in the dashboard.
# =============================================================================

GA_ENV <- new.env(parent = globalenv())
GA_ENV$APP_DIR <- getwd()
GA_ENV$APP_VERSION <- "5.0.1"
local({
  pins <- list(validate = shiny::validate, need = shiny::need, req = shiny::req, layout = plotly::layout,
               config = plotly::config, plot_ly = plotly::plot_ly, add_trace = plotly::add_trace,
               renderPlotly = plotly::renderPlotly, plotlyOutput = plotly::plotlyOutput)
  for (n in names(pins)) assign(n, pins[[n]], envir = GA_ENV)
})

GA_FILES <- c("helpers.R", "ga4_api.R", "demo_data.R", "analytics.R", "gdrive.R", "chart_export.R")
for (f in GA_FILES) sys.source(file.path("R", "ga", f), envir = GA_ENV, keep.source = FALSE)
cat(sprintf("✓ [Website Analytics] %d dashboard files loaded\n", length(GA_FILES)))

# Section ids of the Website Analytics group, and the pages that do not use the Period / Compare bar
GA_PERIOD_OFF <- c("realtime", "settings", "drive_settings")

ga_registry_init <- function(registry) {
  # its sections are the sec_ga_* sections (Atera Operations Hub: inside the Communications & Web group)
  ga_secs <- Filter(function(s) startsWith(s$id, "sec_ga_"), unlist(lapply(registry$groups, function(g) g$sections), recursive = FALSE))
  labels <- character(); groups <- character(); secs <- character(); sec_mods <- list()
  for (s in ga_secs) {
    mods <- unlist(s$modules)
    sid <- if (length(mods) == 1) mods else s$id                 # one-page sections use the page id (R/utils_nav.R)
    secs <- c(secs, sid); sec_mods[[sid]] <- mods
    for (m in mods) {
      labels[m] <- s$tab_labels[[m]] %||% registry$modules[[m]]$label %||% m
      groups[m] <- s$label
    }
  }
  # Saved charts are filed under "<section>/<tab>" in Drive, as the dashboard filed them under "<group>/<page>"
  assign("TAB_LABELS", labels, envir = GA_ENV)
  assign("TAB_GROUPS", groups, envir = GA_ENV)
  GA_ENV$GA_SECTIONS <- secs
  GA_ENV$GA_SECTION_MODULES <- sec_mods
  invisible(secs)
}

ga_source_module <- function(path, mod_id) {
  sys.source(path, envir = GA_ENV, keep.source = FALSE)
  ui_fn <- paste0(mod_id, "_ui"); server_fn <- paste0(mod_id, "_server")
  if (!exists(ui_fn, envir = GA_ENV, inherits = FALSE) || !exists(server_fn, envir = GA_ENV, inherits = FALSE)) return(FALSE)
  ui <- get(ui_fn, envir = GA_ENV)
  assign(ui_fn, function(id) shiny::div(class = "ga-scope", ui(id)), envir = globalenv())
  srv <- get(server_fn, envir = GA_ENV)
  assign(server_fn, function(id, api_manager) {
    deps <- shiny::getDefaultReactiveDomain()$userData$ga
    args <- list(id)
    for (a in setdiff(names(formals(srv)), "id")) args[[a]] <- deps[[a]]   # ctx / app / drive, only what it asks for
    do.call(srv, args)
  }, envir = globalenv())
  TRUE
}

# JavaScript: TRUE when a Website Analytics page that uses the Period / Compare bar is on screen
ga_period_condition <- function() {
  conds <- vapply(GA_ENV$GA_SECTIONS, function(sid) {
    mods <- GA_ENV$GA_SECTION_MODULES[[sid]]
    off <- intersect(mods, GA_PERIOD_OFF)
    if (!length(off)) return(sprintf("input.sidebar_menu == '%s'", sid))
    if (length(off) == length(mods)) return("false")
    sprintf("(input.sidebar_menu == '%s' && [%s].indexOf(input['tabs_%s']) < 0)", sid,
            paste0("'", off, "'", collapse = ", "), sid)
  }, character(1))
  paste(conds, collapse = " || ")
}

# Head tags + the bar shown above every Website Analytics page (banner, Period / Compare, Save charts)
ga_head <- function() {
  shiny::tagList(
    shiny::tags$link(rel = "stylesheet", type = "text/css", href = hub_v("ga/ga.css")),
    shiny::tags$script(src = hub_v("ga/vendor/jspdf.umd.min.js")),   # 1.4.68: versioned like every other script (rule 26)
    shiny::tags$script(src = hub_v("ga/vendor/jszip.min.js")),
    shiny::tags$script(src = hub_v("ga/vendor/gifenc.js")),
    shiny::tags$script(src = hub_v("ga/export.js")))
}

ga_top_bar <- function() {
  secs <- GA_ENV$GA_SECTIONS
  shiny::div(class = "ga-scope",
    shiny::conditionalPanel(
      condition = sprintf("[%s].indexOf(input.sidebar_menu) >= 0", paste0("'", secs, "'", collapse = ", ")),
      shiny::uiOutput("ga_mode_banner")),
    shiny::conditionalPanel(
      condition = ga_period_condition(),
      shiny::div(class = "control-bar",
        shiny::selectInput("ga_preset", "Period", selected = "28", width = "190px",
          choices = c("Last 7 days" = "7", "Last 28 days" = "28", "Last 90 days" = "90",
                      "This month so far" = "mtd", "Last month" = "lastmonth",
                      "This year so far" = "ytd", "Custom dates" = "custom")),
        shiny::conditionalPanel("input.ga_preset == 'custom'",
          shiny::dateRangeInput("ga_custom_range", "Dates", start = Sys.Date() - 28, end = Sys.Date() - 1,
                                max = Sys.Date(), width = "250px")),
        shiny::selectInput("ga_compare", "Compare with", selected = "previous", width = "210px",
          choices = c("Previous period" = "previous", "Same period last year" = "year",
                      "No comparison" = "none")),
        shiny::div(class = "form-group",
          shiny::tags$button(type = "button", class = "btn btn-default", onclick = "ateraSaveTab(); return false;",
                             title = "Save every chart on this page to Google Drive or your computer",
                             shiny::icon("upload"), " Save charts")),
        shiny::div(class = "control-meta", shiny::uiOutput("ga_period_label"))
      )
    )
  )
}

# -----------------------------------------------------------------------------
# Per-session wiring (the dashboard's app.R server). Called from create_server() BEFORE the module servers run.
# -----------------------------------------------------------------------------
ga_wire <- function(input, output, session) {
  E <- GA_ENV
  app <- shiny::reactiveValues(conn = NULL, property_id = NULL, mode = "demo",
                               properties = NULL, metadata = NULL, refresh = 0)
  drive <- shiny::reactiveValues(d = NULL, status = "off", root_name = NULL, root_link = NULL,
                                 scheme = E$DEFAULT_SCHEME, history = NULL, tick = 0)
  src <- shiny::reactive(list(mode = app$mode, conn = app$conn, property_id = app$property_id))

  period <- shiny::reactive({
    rng <- E$resolve_range(input$ga_preset %||% "28", input$ga_custom_range)
    cmp_mode <- input$ga_compare %||% "previous"
    cmp <- E$compare_range(rng[1], rng[2], cmp_mode)
    list(start = rng[1], end = rng[2], compare = cmp_mode,
         cmp_start = cmp[1], cmp_end = cmp[2],
         compare_label = switch(cmp_mode, previous = "the previous period",
                                year = "the same period last year", "no comparison"))
  })

  q <- function(dims = character(0), mets, range = "cur", limit = 10000,
                order_by = NULL, desc = TRUE, filter = NULL) {
    p <- period(); s <- src(); app$refresh
    rng <- if (is.character(range)) {
      if (identical(range, "prev")) {
        if (p$compare == "none") return(NULL)
        c(p$cmp_start, p$cmp_end)
      } else c(p$start, p$end)
    } else range
    tryCatch(
      E$ga_query(s, dims, mets, rng[1], rng[2], limit, order_by, desc, filter),
      error = function(e) {
        cat("[QUERY ERROR]", conditionMessage(e), "\n")
        shiny::validate(shiny::need(FALSE, conditionMessage(e)))
      })
  }
  ctx <- list(q = q, period = period, src = src)
  session$userData$ga <- list(ctx = ctx, app = app, drive = drive)

  output$ga_mode_banner <- shiny::renderUI({
    if (identical(app$mode, "live")) {
      shiny::div(class = "mode-banner live", shiny::icon("check-circle"),
                 sprintf(" Live data - GA4 property %s", app$property_id))
    } else {
      shiny::div(class = "mode-banner demo", shiny::icon("exclamation-triangle"),
                 " Demo data - these numbers are invented. Connect your key in ",
                 shiny::actionLink("ga_go_settings", "API Settings > Google Analytics"), " to see real visitors.")
    }
  })
  shiny::observeEvent(input$ga_go_settings, nav_goto(session, "settings"))

  output$ga_period_label <- shiny::renderUI({
    p <- period()
    shiny::tagList(
      shiny::div(sprintf("%s - %s", format(p$start, "%d %b %Y"), format(p$end, "%d %b %Y"))),
      if (p$compare != "none")
        shiny::div(class = "muted", sprintf("vs %s - %s", format(p$cmp_start, "%d %b %Y"), format(p$cmp_end, "%d %b %Y"))))
  })

  E$chart_export_server(input, output, session, app, drive, period)
  invisible(session$userData$ga)
}
