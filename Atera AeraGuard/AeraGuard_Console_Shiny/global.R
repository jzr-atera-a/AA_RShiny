# global.R -- AeraGuard Console
# Libraries, shared utilities, the shared hub, and the UI/server factories.
# The console is the R Shiny counterpart of the AeraGuard Perimeter phone
# app (v1.0.5): same tab groups, same live feed, same records. It is also
# the separate staff-alert hub console asked for in the plan. Platform layer
# from the Atera AV Suite 6.1: sections, Save bar, connection lights, Today,
# search, What's new, session log + Debug Console, audit, offline cache.

# 1.9.1: R's JIT byte-compiler recompiled every module's server closures for each new browser session (about 9 s of
# CPU per session in profiling, more on a slower Windows PC). The console's server code is not loop-heavy, so it runs
# as fast without it, and sessions open in a third of the time.
invisible(compiler::enableJIT(0))
# 1.9.1: Python (and its error messages) must talk UTF-8 to R; on Windows it otherwise writes the ANSI code page and R
# 4.4 stops with "input string is invalid UTF-8". Child processes inherit these.
Sys.setenv(PYTHONUTF8 = "1", PYTHONIOENCODING = "utf-8")

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(R6)
  library(yaml)
  library(jsonlite)
  library(DT)
  library(leaflet)
  library(htmltools)
  library(plotly)
})

# Optional packages: each one only gates its own features.
.optional_pkgs <- c("websocket", "bigrquery", "googledrive", "gargle", "httr", "digest", "later")
optional_available <- vapply(.optional_pkgs, requireNamespace, logical(1), quietly = TRUE)
if (!optional_available[["digest"]]) stop("The 'digest' package is needed for the evidence chain: install.packages('digest')")

for (f in c("R/utils_config.R", "R/module_loader.R", "R/utils_geo.R", "R/utils_site.R", "R/utils_twin.R",
            "R/utils_live_feed.R", "R/utils_evidence.R", "R/utils_demo_hub.R", "R/utils_hub.R", "R/utils_metrics.R",
            "R/utils_equipment.R", "R/utils_store.R", "R/utils_google.R", "R/utils_map.R", "R/utils_ui.R",
            "R/utils_api_manager.R", "R/utils_home.R", "R/utils_checklist.R", "R/utils_yolo.R", "R/utils_safe.R", "R/utils_queue.R", "R/utils_auth.R",
            "R/app_log.R", "R/app_extras.R", "R/utils_nav.R", "R/utils_connections.R", "R/utils_offline_cache.R",
            "R/utils_audit.R", "R/utils_wrap.R", "R/utils_lab.R", "R/utils_jetson.R", "R/utils_drone.R", "R/utils_quest.R", "R/utils_story.R", "R/utils_revision.R", "R/utils_fusion.R", "R/utils_flightlogs.R", "R/utils_isaac.R", "R/utils_cost.R", "R/utils_project.R", "R/utils_simhw.R")) source(f, local = .GlobalEnv)
invisible(compile_shared_code())   # 1.9.1: before the hooks wrap anything and before the hub is created
install_audit_hooks()   # wraps record saves, uploads, jobs: after every helper is sourced
install_cache_hooks()   # wraps BigQuery reads and the Map Tiles session
log_start()

CONSOLE_CONFIG <- apply_saved_settings(load_console_config())

# One hub for the whole console (every browser session sees the same alerts).
.plan0 <- load_plan()
HUB <- HubState$new(CONSOLE_CONFIG)
HUB$load_site(CONSOLE_CONFIG$site_id, origin = list(lat = as.numeric(.plan0$config$test_lat), lon = as.numeric(.plan0$config$test_lon)))
HUB$start()

# Automatic BigQuery uploads (uploads.auto_bigquery); reads the live settings.
CONSOLE_STATE <- new.env()
CONSOLE_STATE$cfg <- CONSOLE_CONFIG
CONSOLE_STATE$upload_loop <- FALSE # started by the first session that opens (start_console)

# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------
create_ui <- function(module_loader) {
  info <- module_loader$app_info()
  modules <- module_loader$get_enabled_modules()
  groups <- module_loader$get_groups()
  layout <- nav_layout(module_loader)
  ux_btn <- function(what, ic, title) tags$li(class = "dropdown suite-ux", tags$a(href = "#", `data-suite-ux` = what, title = title, icon(ic)))

  home_tab <- tabItem(tabName = "home", suite_home_ui(groups, modules, info))

  dashboardPage(
    title = info$name,
    dashboardHeader(
      title = tags$span(class = "suite-brand", tags$b("AeraGuard"), " Console"),
      tags$li(class = "dropdown suite-search",
              selectizeInput("suite_search", NULL, choices = NULL, width = "240px",
                             options = list(placeholder = "\U0001F50D  Search tabs", maxOptions = 50))),
      tags$li(class = "dropdown suite-version", uiOutput("ag_header_status", inline = TRUE)),
      ux_btn("speak", "volume-up", "Read this page aloud (again to stop)"),
      ux_btn("text", "text-height", "Text size"),
      ux_btn("dark", "moon", "Dark mode"),
      ux_btn("full", "expand", "Full screen"),
      tags$li(class = "dropdown suite-version", tags$span(paste0("v", info$version)))
    ),
    dashboardSidebar(
      do.call(sidebarMenu, c(list(id = "sidebar_menu", menuItem("Home", tabName = "home", icon = icon("home"))),
                             nav_sidebar_items(layout))),
      uiOutput("conn_lights")
    ),
    dashboardBody(
      tags$head(
        tags$link(rel = "stylesheet", type = "text/css", href = "css/atera_theme_v4.css"),
        tags$link(rel = "stylesheet", type = "text/css", href = "css/suite.css"),
        tags$link(rel = "stylesheet", type = "text/css", href = "css/aeraguard.css"),
        tags$script(src = "js/vendor/html2canvas.min.js"),
        tags$script(src = "js/suite_extras.js")
      ),
      tags$div(id = "suite-version", `data-suite-version` = info$version, style = "display:none"),
      if (auth_enabled(CONSOLE_CONFIG)) auth_overlay_ui(),
      alert_banner_ui(),
      do.call(tabItems, c(list(home_tab), nav_tab_items(layout)))
    )
  )
}

# ---------------------------------------------------------------------------
# Server
# ---------------------------------------------------------------------------
create_server <- function(module_loader, api_manager, input, output, session) {
  if (auth_enabled(CONSOLE_CONFIG)) {
    # Nothing starts (no data leaves the server) until someone signs in.
    observeEvent(input$ag_login_btn, {
      if (auth_check(CONSOLE_CONFIG, trimws(input$ag_user), input$ag_pass)) {
        cfg <- shiny::isolate(api_manager$cfg); cfg$person_name <- trimws(input$ag_user); api_manager$cfg <- cfg
        removeUI("#ag_login")
        HUB$note(paste("Signed in:", trimws(input$ag_user)))
        shiny::isolate(start_console(module_loader, api_manager, input, output, session))
      } else {
        session$sendCustomMessage("suite_hide", "ag_login_wait"); output$ag_login_msg <- renderUI(p(style = "color:#C0392B;margin-top:8px;", "Name or password not recognised."))
      }
    })
    return(invisible())
  }
  shiny::isolate(start_console(module_loader, api_manager, input, output, session))
}

start_console <- function(module_loader, api_manager, input, output, session) {
  layout <- nav_layout(module_loader)
  session$userData$who <- shiny::isolate(api_manager$who())

  # Navigation by module id, wherever the module lives (section + inner tab).
  api_manager$navigate <- function(module_id) nav_goto(session, layout, module_id)
  observeEvent(input$nav_goto, api_manager$navigate(input$nav_goto))

  # Connection lights: checked when a group that needs the service is first opened.
  api_manager$conn <- list()
  api_manager$check_conn <- function(ids, force = FALSE) {
    cur <- isolate(api_manager$conn) %||% list()
    todo <- if (force) ids else setdiff(ids, names(cur))
    if (!length(todo)) return(invisible())
    cfg <- isolate(api_manager$cfg)
    changed <- FALSE
    for (id in todo) {
      r <- conn_check(id, cfg, HUB)
      if (!identical(r[c("status", "detail")], cur[[id]][c("status", "detail")])) changed <- TRUE
      cur[[id]] <- r
      if (r$status == "fail") app_log("Connections", CONN_SERVICES[[id]]$label, ": ", .utf8(r$detail), level = "WARN")
    }
    if (changed) api_manager$conn <- cur
  }
  output$conn_lights <- renderUI(conn_lights_ui(api_manager$conn))
  # 1.9.1: a check still running in the background (Python) is looked at again every 3 s until it answers.
  observe({
    invalidateLater(3000)
    cur <- isolate(api_manager$conn) %||% list()
    pend <- names(Filter(function(r) identical(r$status, "checking"), cur))
    if (length(pend)) isolate(api_manager$check_conn(pend, force = TRUE))
  })
  observeEvent(input$conn_details, api_manager$navigate("system_connections"))
  # The hub light follows the link itself.
  observe({ hub_tick(api_manager); cur <- isolate(api_manager$conn) %||% list()
    if (!is.null(cur$hub)) { n <- conn_check("hub", isolate(api_manager$cfg), HUB); if (!identical(n$status, cur$hub$status)) { cur$hub <- n; api_manager$conn <- cur } } })

  # Recent tabs (for search) + lazy checks.
  recent <- reactiveVal(character())
  remember <- function(mid) if (!is.null(mid)) recent(utils::head(unique(c(mid, recent())), 6))
  observeEvent(input$sidebar_menu, {
    g <- nav_group_of(layout, input$sidebar_menu)
    if (!is.null(g)) api_manager$check_conn(CONN_GROUP_NEEDS[[g]] %||% character())
    remember(nav_module_of(layout, input$sidebar_menu))
  }, ignoreNULL = FALSE)
  observeEvent(input$suite_inner_shown, remember(input$suite_inner_shown))
  observe({
    updateSelectizeInput(session, "suite_search", choices = search_rows(module_loader, recent()), selected = "", server = TRUE,
                         options = list(searchField = c("label", "kw"), optgroupField = "optgroup", maxOptions = 50,
                                        placeholder = "\U0001F50D  Search tabs (name or purpose)"))
  })
  observeEvent(input$suite_search, if (nzchar(input$suite_search %||% "")) api_manager$navigate(input$suite_search), ignoreInit = TRUE)

  # Save bar "Console folder": Saved/<Group>/<Section>/<file>.
  observeEvent(input$suite_save, {
    x <- input$suite_save
    clean <- function(s) { s <- gsub("[^A-Za-z0-9 ._-]+", " ", s %||% ""); s <- trimws(gsub("\\s+", " ", s)); if (nzchar(s)) s else "General" }
    dir <- file.path(Sys.getenv("ATERA_SAVE_DIR", file.path(DATA_DIR, "Saved")), clean(x$group), clean(x$section))
    ok <- tryCatch({
      dir.create(dir, recursive = TRUE, showWarnings = FALSE)
      writeBin(base64enc::base64decode(x$data), file.path(dir, basename(clean(x$file))))
      TRUE
    }, error = function(e) { app_log("Save", conditionMessage(e), level = "ERROR"); FALSE })
    if (ok) audit_log("save_file", file.path(clean(x$group), clean(x$section), basename(x$file)))
    session$sendCustomMessage("suite_note", if (ok) paste("Saved to", file.path(clean(x$group), clean(x$section), basename(x$file))) else "Save failed (see Debug Console)")
  })

  # What's new, once per browser per version.
  observeEvent(input$whats_new_show, {
    showModal(modalDialog(title = paste("What's new in", WHATS_NEW[[1]]$version), whats_new_ui_notes(WHATS_NEW[1]),
                          easyClose = TRUE, footer = modalButton("Got it"), size = "l"))
    session$sendCustomMessage("whats_new_seen", input$whats_new_show)
  })

  # Today on the Overview.
  today <- reactive({
    invalidateLater(15000); hub_tick(api_manager)
    k <- kit_summary(api_manager$plan$items)
    us <- upload_state()
    today_items(conn = api_manager$conn %||% list(), unacked = HUB$unacknowledged(), chain_ok = verify_chain(HUB$evidence)$ok,
                hub_mode = HUB$mode, hub_link = HUB$link, milestones = MILESTONES,
                gate_open = sum(vapply(api_manager$checklists$gate %||% list(), function(i) i$result != "pass", TRUE)),
                over_budget = k$over_budget, licence_tbc = k$licence_tbc, evaluations = nrow(ai_evaluations()),
                upload_error = us$last_error %||% "", auto_upload = isTRUE(api_manager$cfg$uploads$auto_bigquery),
                log_counts = log_counts(), cache_served = cache_served_count())
  })
  output$home_today <- renderUI(today_ui(today()))
  output$home_today_count <- renderUI({
    it <- today(); lv <- vapply(it, `[[`, "", "level")
    status_pill(if (!length(it)) "All clear" else sprintf("%d item(s)", length(it)), if ("error" %in% lv) "error" else if ("warn" %in% lv) "warn" else "ok")
  })

  observe({ CONSOLE_STATE$cfg <- api_manager$cfg })
  if (!isTRUE(CONSOLE_STATE$upload_loop)) { CONSOLE_STATE$upload_loop <- TRUE; start_upload_loop(HUB, function() CONSOLE_STATE$cfg) }
  api_manager$start_ticker()
  for (m in module_loader$get_enabled_modules()) {
    server_fn <- get(paste0(m$manifest$id, "_server"), envir = .GlobalEnv)
    server_fn(m$manifest$id, api_manager = api_manager)
  }
  alert_banner_server(input, output, session, api_manager)
  suite_home_server(input, output, session, api_manager, module_loader)
}
