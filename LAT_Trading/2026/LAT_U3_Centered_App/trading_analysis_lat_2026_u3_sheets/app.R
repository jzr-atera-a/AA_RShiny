# app.R - LAT Unit 3 Trading Records
# The Unit 3 subset of Trading Analysis F1: Morning Sheets, Individual Trade Sheets and the Blotter from IG screenshots
# (Claude API) and online data, saved to BigQuery and Dropbox; the Unit 3 guidance, Live Signals, Execution Plan and
# the Report Builder. Runs on your computer (shiny::runApp()) or on a Posit / Shiny server (see DEPLOY_POSIT.md).

library(shiny)
library(shinydashboard)
library(plotly)
library(DT)
library(dplyr)
library(lubridate)
library(shinycssloaders)
library(TTR)
library(tidyr)
library(quantmod)
library(zoo)
library(httr)
library(jsonlite)
library(bigrquery)
library(curl)

.u3_jit <- compiler::enableJIT(0)   # 23 Dec 2026: no compiling of code that runs once at start (saves 4-5 s); switched back on below
source("global.R", local = TRUE)
for (f in list.files("modules", pattern = "\\.R$", full.names = TRUE)) source(f, local = TRUE)
tryCatch(gd_auto_connect(), error = function(e) cat("[Google Drive]", conditionMessage(e), "\n"))   # key + folder from GDRIVE_* or the local key folder

u3_instruments <- list(
  Commodities = c("Brent crude (BZ=F)" = "BZ=F", "WTI crude (CL=F)" = "CL=F", "Gold (GC=F)" = "GC=F", "Natural gas (NG=F)" = "NG=F"),
  Forex = c("EUR/USD" = "EURUSD=X", "GBP/USD" = "GBPUSD=X", "USD/JPY" = "JPY=X", "AUD/USD" = "AUDUSD=X"),
  Indices = c("Dow Jones (^DJI)" = "^DJI", "Nikkei 225 (^N225)" = "^N225", "FTSE 100 (^FTSE)" = "^FTSE"))
u3_class_of <- function(sym) if (sym %in% u3_instruments$Forex) "forex" else if (sym %in% u3_instruments$Commodities) "commodity" else "equity"

# ---- "Start here": the daily routine, and which screen fills which box --------------------------------------------
u3_start_ui <- function() {
  st <- function(n, title, ...) tags$div(style = "display:flex; gap:12px; margin-bottom:12px;",
    tags$div(style = "flex:0 0 34px; height:34px; border-radius:17px; background:#008A82; color:#fff; font-weight:800; display:flex; align-items:center; justify-content:center;", n),
    tags$div(style = "flex:1;", tags$div(style = "font-weight:800; color:#002C3C; font-size:14px;", title), tags$div(style = "font-size:12.5px; color:#334155; line-height:1.6;", ...)))
  tagList(
    tags$div(style = "background: linear-gradient(135deg, #002C3C 0%, #008A82 100%); border-radius: 12px; padding: 16px 20px; margin-bottom: 14px; color:#fff;",
      tags$h3(style = "margin:0 0 4px 0; font-size:19px; font-weight:800; color:#fff;", "Unit 3: every day of the trading period"),
      tags$div(style = "font-size:13px; color:#eafffb; line-height:1.6;", "The LAT asks for a Morning Sheet every trading day, an Individual Trade Sheet for every trade and the Trade Blotter. ",
               "This app fills them from your IG screenshots and online data, keeps everything in BigQuery and Dropbox, and makes the Word + PDF files. The boxes that need your own judgement stay yours to write.")),
    story_slot("trading_day", "start"), story_fold("Where your data goes (diagram)", story_slot("data_map", "start")),
    fluidRow(
      column(6, box(width = 12, status = "primary", solidHeader = TRUE, title = "Once",
        st(1, "API Configuration", "BigQuery: sign in with the service-account key (or set ATERA_BQ_KEY_FILE). Claude API: paste the key and Test Connection (or set ANTHROPIC_API_KEY)."),
        st(2, "Trading Desk > 1. Setup", "Create / verify tables (both the trading_ and the cc_ ones). Your name, LAT ID, period, plan numbers and ", tags$b("your expected duration per chart period"), ", then Save settings. Press ",
           tags$b("Test Dropbox"), ". Sheets always go to ", tags$code("Dropbox/London Academy of Trading/Jose-F_Zubizarreta/Morning Sheets"), " and ", tags$code(".../Individual Trade Sheets"), ", Word + PDF, saved automatically after every change."),
        st(3, "Catch up once", tags$b("Complete past Morning Sheets and trades"), " (Trading Desk > 1. Setup): every trading day since 12 Oct gets its overnight levels from Yahoo; sheets already in Dropbox are kept."))),
      column(6, box(width = 12, status = "info", solidHeader = TRUE, title = "Rules that keep the work yours",
        tags$ul(style = "font-size:12.5px; line-height:1.6; padding-left:18px;",
          tags$li("Claude only copies values from your screenshots and finds published data with its sources. It never writes your set-up, trigger, execution, reasons, lessons, plan, evaluation or SWOT."),
          tags$li("Crop account names and numbers out of screenshots before uploading."),
          tags$li("Values that cannot be read stay empty, or are marked as estimates. Nothing is invented."),
          tags$li("Say in your submission that records were transcribed with an AI tool from your own platform screenshots (it is in the References list)."))))),
    box(width = 12, status = "success", solidHeader = TRUE, title = "Every trading day: Trading Desk, the green tabs in order",
      fluidRow(
        column(6,
          st("AM", "2. Morning Sheet",
             tags$b("Levels: "), "web search, or IG watchlist screenshots and ", tags$b("Read levels with Claude"), ", or ", tags$b("Fill Low / High from Yahoo"), ". ",
             tags$b("Calendar: "), "load it (Forex Factory, Yahoo, Claude fills the actuals) or read IG calendar screenshots. ",
             "Type your overnight news notes, then ", tags$b("Fill every empty cell and save"), ": BigQuery, plus Word + PDF in Dropbox. The sheet of the day is what Claude reads in tab 4."),
          st("MKT", "3. Market & Patterns",
             "Find the market (e.g. Brent), choose the candle size and ", tags$b("Load chart & find patterns"), " (Capital.com candles; Yahoo if you choose it). ",
             "Every pattern of the matrix is checked, with its measured record. Optional: the Decision Panel (Yahoo facts lined up with IG prices) folds open under the chart."),
          st("PLAN", "4. Plan & Order",
             tags$b("Work out the scenarios"), " (levels as prices and as distance from the price now, both chances, money in GBP), then ", tags$b("Ask Claude for suggested trades"),
             " with today's Morning Sheet. Copy the levels you choose, write the six boxes in your own words, tick the check and send the order to the Capital.com demo.")),
        column(6,
          st("IN", "5. Positions & Sync", "Your open position and working orders from Capital.com. Move the stop / target or close it here (with your reason). ", tags$b("Sync"), " picks up the close, the exit level and the amount booked."),
          st("OUT", "6. Journal & Trade Sheet",
             "Choose the closed trade, write the reason for exit, lessons and analysis in your own words, then ", tags$b("Save my entries and write the Individual Trade Sheet"),
             ": BigQuery, plus Word + PDF in Dropbox with the entry and exit charts."),
          st("IG", "Trades on IG: 7. IG / screenshot trades",
             "Deal ticket, Positions and History screenshots read by Claude (Order Evidence), then the trade, its management and its close. Their sheets are finished in 9. Exports.")))),
    box(width = 12, status = "warning", solidHeader = TRUE, title = "Each week and at the end",
      tags$div(style = "font-size:12.5px; line-height:1.6;", tags$b("Unit 3 > Report Builder: "), "coverage of every trading day, the numbers and labelled figures for Task 2 and Task 3, your References and the Answer Sheet filled with your own text (word count per task, name and LAT ID, figures numbered and labelled). ",
               tags$b("Trading Desk > 9. Exports: "), "the Trade Blotter and statistics (Excel).")))
}

ui <- dashboardPage(
  dashboardHeader(title = "LAT Unit 3 Records", titleWidth = 260,
    tags$li(class = "dropdown", tags$a(href = "#", id = "hub_full_btn", title = "Full screen: hide the top bar and the menu (Esc brings them back)",
                                       onclick = "hubFull(true); return false;", icon("expand")))),
  dashboardSidebar(width = 260,
    sidebarSearchForm(textId = "app_search", buttonId = "app_search_go", label = "Search the tabs..."),
    sidebarMenu(id = "sidebar_menu",
      menuItem("Start here", tabName = "u3_start", icon = icon("flag-checkered")),
      menuItem("Animated Diagrams", tabName = "stories", icon = icon("circle-play")),
      menuItem("Today", tabName = "app_today", icon = icon("calendar-day")),
      menuItem("Trade Journal", icon = icon("file-invoice"), startExpanded = TRUE,
        menuSubItem("Trading Desk", tabName = "trading_records", icon = icon("chart-line"), selected = TRUE)),
      menuItem("Hedge Fund", icon = icon("chart-pie"), startExpanded = TRUE,
        menuSubItem("Portfolios & Compare", tabName = "hedge_fund", icon = icon("layer-group")),
        menuSubItem("Market Tools", tabName = "market_tools", icon = icon("screwdriver-wrench"))),
      menuItem("AI", icon = icon("brain"), startExpanded = TRUE,   # 27 Dec 2026 (1.21.0): ML and RL moved here from the Trading Desk (H, H2); AI Agents added
        menuSubItem("Machine Learning", tabName = "ai_ml", icon = icon("diagram-project")),
        menuSubItem("Reinforcement Learning", tabName = "ai_rl", icon = icon("robot")),
        menuSubItem("AI Agents", tabName = "ai_agents", icon = icon("people-group"))),
      menuItem("Quant Research", icon = icon("flask-vial"),   # 26 Dec 2026 (1.19.0): research labs from the eight analysed apps
        menuSubItem("FX Factors", tabName = "qr_fx", icon = icon("coins")),
        menuSubItem("Pairs & Spreads", tabName = "qr_pairs", icon = icon("arrows-left-right")),
        menuSubItem("Factor Lab", tabName = "qr_factor", icon = icon("magnifying-glass-chart")),
        menuSubItem("Forecasts", tabName = "qr_fc", icon = icon("chart-line")),
        menuSubItem("Macro & News Lab", tabName = "qr_macro", icon = icon("newspaper")),
        menuSubItem("Learning Library", tabName = "qr_lib", icon = icon("book-open"))),
      menuItem("Step-by-Step Practice (Steps 1-6)", tabName = "pattern_matrix", icon = icon("chalkboard-user")),
      menuItem("Improvements Proposed", tabName = "improvements", icon = icon("lightbulb")),
      menuItem("Course Quiz (Weeks 1-6)", tabName = "course_quiz", icon = icon("circle-question")),   # 240 questions, 40 per week, same as the phone
      menuItem("Unit 3", icon = icon("graduation-cap"), startExpanded = TRUE,
        menuSubItem("Report Builder (Tasks 1-3)", tabName = "u3_report", icon = icon("file-lines")),
        menuSubItem("Assignment & Plan Guide", tabName = "unit3_workbench", icon = icon("screwdriver-wrench")),
        menuSubItem("Live Signals", tabName = "unit3_live_signals", icon = icon("bolt")),
        menuSubItem("Execution Plan", tabName = "unit3_execution_plan", icon = icon("list-check"))),
      menuItem("API Settings", icon = icon("key"),
        menuSubItem("BigQuery", tabName = "econ_bigquery_auth", icon = icon("database")),
        menuSubItem("Claude API", tabName = "econ_claude_config", icon = icon("robot")),
        menuSubItem("Capital.com", tabName = "cc_api_config", icon = icon("building-columns")),
        menuSubItem("Google Drive", tabName = "gdrive_config", icon = icon("google-drive")),
        menuSubItem("Trello & Jira", tabName = "trello_jira_config", icon = icon("trello")),
        menuSubItem("Keys Folder, App Lock & Audit", tabName = "keys_folder", icon = icon("folder-tree")),
        menuSubItem("Debug Console", tabName = "debug_console", icon = icon("terminal")),
        menuSubItem("Tables Check", tabName = "tables_check", icon = icon("table-list")),
        menuSubItem("Database Stats & Backup", tabName = "db_backup", icon = icon("box-archive")),
        menuSubItem("Session Logs", tabName = "session_logs", icon = icon("file-lines")))
    ),
    tags$div(style = "padding:10px; background-color:#2c3e50; margin-top:10px;",
      tags$div(style = "color:#b2e0db; font-size:11px; font-weight:700; margin-bottom:4px;", "LIVE SIGNALS MARKET (Yahoo Finance)"),
      selectInput("u3_symbol", NULL, choices = u3_instruments, selected = "BZ=F", width = "100%"),
      selectInput("u3_resolution", NULL, width = "100%", selected = "60m",
                  choices = c("15 minutes (~60 days)" = "15m", "30 minutes (~60 days)" = "30m", "1 hour (~2 years)" = "60m", "Daily" = "1d")),
      tags$p("Yahoo prices differ from IG prices (IG quotes oil in points). Use them for the regime and trigger checks; take your levels from IG.",
             style = "font-size:10.5px; color:#b2e0db; font-style:italic; line-height:1.4;")),
    tags$style(HTML("#api_status:empty::before { content: 'BigQuery: connecting...   Claude: connecting...'; color:#fbbf24; font-size:11.5px; }")),
    tags$div(style = "padding:10px; background-color:#2c3e50; margin-top:6px;",
      tags$div(style = "color:#b2e0db; font-size:11px; font-weight:700; margin-bottom:4px;", "API CONNECTIONS"),
      uiOutput("api_status"))
  ),
  dashboardBody(
    tags$head(tags$link(rel = "stylesheet", type = "text/css", href = "css/global.css"), tags$link(rel = "stylesheet", type = "text/css", href = "css/hub_diagrams.css"), tags$link(rel = "stylesheet", type = "text/css", href = "css/ai_flow.css"), tags$script(src = "js/ai_flow.js"), tags$script(src = "js/hubd_loader.js"), tags$meta(charset = "UTF-8"), tags$script(src = "js/gdrive_export.js"), tags$script(src = "js/app_ux.js"), tags$script(src = "js/hub_full.js"), tags$script(HTML("(function(){function on(){try{return localStorage.getItem('story_on')==='1'}catch(e){return false}}   /* 23 Dec 2026: animations are optional and off by default; nothing of them loads until the user turns them on */
window.storyLoad=function(){if(window.AppStory){AppStory.enable();return}if(document.getElementById('st-js'))return;var l=document.createElement('link');l.rel='stylesheet';l.href='css/story.css';document.head.appendChild(l);var s=document.createElement('script');s.id='st-js';s.src='js/story_player.js';document.head.appendChild(s)};
window.storySet=function(v){try{localStorage.setItem('story_on',v?'1':'0')}catch(e){}document.documentElement.classList.toggle('st-on',v);if(v)storyLoad();else if(window.AppStory)AppStory.disable();if(window.Shiny&&Shiny.setInputValue)Shiny.setInputValue('story_on',v,{priority:'event'})};
document.documentElement.classList.toggle('st-on',on());if(on())document.addEventListener('DOMContentLoaded',storyLoad);
document.addEventListener('DOMContentLoaded',function(){jQuery(document).on('shiny:connected',function(){Shiny.setInputValue('story_on',on())})})})();")),
              tags$meta(name = "viewport", content = "width=device-width, initial-scale=1.0"),
              tags$script(HTML("$(document).on('shiny:connected', function() { Shiny.setInputValue('app_boot', true, {priority: 'event'}); });")), app_lock_head()),
    app_lock_cover(),
    tabItems(
      tabItem(tabName = "u3_start", u3_start_ui()),
      tabItem(tabName = "stories", story_page_ui("stories")),
      tabItem(tabName = "app_today", app_today_ui("app_today")),
      tabItem(tabName = "keys_folder", app_keys_ui("keys_folder")),
      tabItem(tabName = "session_logs", app_logs_ui("session_logs")),
      tabItem(tabName = "trading_records", trading_desk_ui()),
      tabItem(tabName = "ai_ml", ai_ml_ui()), tabItem(tabName = "ai_rl", ai_rl_ui()), tabItem(tabName = "ai_agents", ai_agents_ui()),
      tabItem(tabName = "hedge_fund", hedge_fund_ui("hedge_fund")),
      tabItem(tabName = "market_tools", market_tools_ui("market_tools")),
      tabItem(tabName = "qr_fx", qr_fx_ui("qr_fx"), hubd_studio_ui("hubd_qr_fx", "quant")), tabItem(tabName = "qr_pairs", qr_pairs_ui("qr_pairs"), hubd_studio_ui("hubd_qr_pairs", "quant")),
      tabItem(tabName = "qr_factor", qr_factor_ui("qr_factor"), hubd_studio_ui("hubd_qr_factor", "quant")), tabItem(tabName = "qr_fc", qr_fc_ui("qr_fc"), hubd_studio_ui("hubd_qr_fc", "quant")),
      tabItem(tabName = "qr_macro", qr_macro_ui("qr_macro"), hubd_studio_ui("hubd_qr_macro", "quant")), tabItem(tabName = "qr_lib", qr_lib_ui("qr_lib")),
      tabItem(tabName = "pattern_matrix", pattern_matrix_ui("pattern_matrix")),   # course Steps 1-6 + the 141 matrix patterns, drawn and checked
      tabItem(tabName = "improvements", improvements_ui("improvements")),
      tabItem(tabName = "course_quiz", course_quiz_ui("course_quiz")),
      # Trading Records + T Records C.C + Decision Panel + Order Evidence
      tabItem(tabName = "u3_report", u3_report_builder_ui("u3_report")),
      tabItem(tabName = "unit3_workbench", unit3_workbench_ui("unit3_workbench", guidance_only = TRUE)),
      tabItem(tabName = "unit3_live_signals", unit3_live_signals_ui("unit3_live_signals")),
      tabItem(tabName = "unit3_execution_plan", unit3_execution_plan_ui("unit3_execution_plan")),
      tabItem(tabName = "econ_bigquery_auth", econ_bigquery_auth_ui("econ_bigquery_auth")),
      tabItem(tabName = "econ_claude_config", econ_claude_config_ui("econ_claude_config")),
      tabItem(tabName = "cc_api_config", cc_api_config_ui("cc_api_config")),
      tabItem(tabName = "gdrive_config", gdrive_config_ui("gdrive_config")),
      tabItem(tabName = "trello_jira_config", trello_jira_config_ui("trello_jira_config")),
      tabItem(tabName = "debug_console", debug_console_ui("debug_console")),
      tabItem(tabName = "tables_check", tables_check_ui("tables_check")),
      tabItem(tabName = "db_backup", db_backup_ui("db_backup"))
    )
  )
)

server <- function(input, output, session) {
  shared_econ_state <- reactiveValues(transfer_df = NULL, transfer_asset_class = NULL, transfer_ts = 0)   # used by Live Signals
  observe({ sym <- input$u3_symbol; req(sym); data_manager$set_current_asset(sym, u3_class_of(sym), input$u3_resolution %||% "60m") })

  # credentials from the environment (desktop .Renviron, or the server's variables)
  local({
    # 1. keys in the local folder (Windows: C:\111_SecA\_q_api\), then 2. the environment, then 3. the API Configuration tabs
    st <- list(bq = NULL, claude = NULL, dir = tr_cred_dir())
    lc <- tryCatch(tr_local_credentials(), error = function(e) list(notes = conditionMessage(e)))
    if (length(lc$notes)) cat("[Keys]", paste(lc$notes, collapse = " "), "\n")
    if (!is.na(tr_or(lc$json_path, NA)) && !isTRUE(api_manager$bq_authenticated)) {
      ok <- tryCatch({ api_manager$authenticate_bigquery(json_path = lc$json_path); TRUE }, error = function(e) { cat("[BigQuery] key from", lc$json_path, "failed:", conditionMessage(e), "\n"); FALSE })
      st$bq <- if (ok) sprintf("Connected automatically with %s (found in %s).", basename(lc$json_path), lc$dir) else sprintf("A key was found (%s) but the connection failed: see the Debug Console.", basename(lc$json_path))
    }
    if (!is.na(tr_or(lc$claude_key, NA)) && !isTRUE(api_manager$claude_authenticated)) {
      m <- Sys.getenv("CLAUDE_MODEL", ""); api_manager$set_claude_credentials(lc$claude_key, model = if (nzchar(m)) m else NULL)
      cat("[Claude] API key taken from", file.path(lc$dir, "ap_claude_1_line.txt"), "\n")
      st$claude <- sprintf("Key loaded automatically from %s (%s). Press Test Connection to check it.", file.path(lc$dir, "ap_claude_1_line.txt"), tr_mask_key(lc$claude_key))
    }
    assign(".u3_cred_status", st, envir = .GlobalEnv)
    key <- Sys.getenv("ATERA_BQ_KEY_FILE", Sys.getenv("GOOGLE_APPLICATION_CREDENTIALS", ""))
    if (nzchar(key) && file.exists(key) && !isTRUE(api_manager$bq_authenticated))
      tryCatch(api_manager$authenticate_bigquery(json_path = key), error = function(e) cat("[BigQuery] automatic sign-in failed:", conditionMessage(e), "\n"))
    k <- Sys.getenv("ANTHROPIC_API_KEY", "")
    if (nzchar(k) && !isTRUE(api_manager$claude_authenticated)) {
      m <- Sys.getenv("CLAUDE_MODEL", ""); api_manager$set_claude_credentials(k, model = if (nzchar(m)) m else NULL)
      cat("[Claude] API key taken from ANTHROPIC_API_KEY\n")
    }
  })

  # Capital.com: a credentials file in the local key folder connects on its own (the tab can load another one)
  local({
    cr <- tryCatch(cc_find_local_credentials(), error = function(e) NULL)
    if (!is.null(cr) && !cc_client$has_credentials()) {
      cc_client$set_credentials(cr[c("api_key", "identifier", "api_password", "environment")])
      ok <- tryCatch({ cc_client$login(); TRUE }, error = function(e) { cat("[Capital.com] file", cr$path, "found but login failed:", conditionMessage(e), "\n"); FALSE })
      st <- u3_cred_status()
      st$cc <- if (ok) sprintf("Connected automatically with %s (%s, key %s).", basename(cr$path), toupper(cr$environment), cc_mask(cr$api_key)) else sprintf("A file was found (%s) but the login failed: see the Debug Console.", basename(cr$path))
      assign(".u3_cred_status", st, envir = .GlobalEnv)
    }
  })

  # sidebar lights: BigQuery / Claude readiness (re-checked every 3 s, so a key loaded later in API Configuration shows too)
  output$api_status <- renderUI({
    invalidateLater(3000)
    st <- u3_cred_status()
    light <- function(name, ok, wait, txt) {
      col <- if (ok) "#22c55e" else if (wait) "#fbbf24" else "#ef4444"
      tags$div(style = "display:flex; align-items:flex-start; gap:6px; margin:3px 0; font-size:11.5px; color:#ecf0f1;",
        tags$span(style = sprintf("display:inline-block; width:10px; height:10px; border-radius:50%%; background:%s; margin-top:3px; flex:none;", col)),
        tags$span(tags$b(name, ": "), txt)) }
    bq <- isTRUE(api_manager$bq_authenticated); cl <- isTRUE(api_manager$claude_authenticated)
    bq_fail <- !bq && !is.null(st$bq)
    tagList(
      light("BigQuery", bq, FALSE, if (bq) "ready" else if (bq_fail) "key found, connection failed (see Debug Console)" else "not connected: API Configuration > BigQuery"),
      light("Claude", cl, FALSE, if (cl) "ready (key loaded)" else "no key: API Configuration > Claude API"),
      light("Capital.com", cc_client$connected(), cc_client$has_credentials() && !cc_client$connected(),
            if (cc_client$connected()) sprintf("ready (%s)", toupper(cc_client$environment())) else if (cc_client$has_credentials()) "credentials loaded, not connected" else "not set up: API Configuration > Capital.com"),
      light("Google Drive", gd_client$connected(), FALSE, if (gd_client$connected()) "ready: the cloud buttons save charts and tables" else "optional: API Configuration > Google Drive"))
  })

  econ_bigquery_auth_server("econ_bigquery_auth", api_manager)
  econ_claude_config_server("econ_claude_config", api_manager)
  trello_jira_config_server("trello_jira_config", api_manager)
  debug_console_server("debug_console")
  app_keys_server("keys_folder"); app_logs_server("session_logs"); app_lock_server(input, session)
  observe({ invalidateLater(5000); app_log_flush() })   # this run's log file (Session Logs)

  records_store <- tr_make_store(tr_bq_backend(api_manager))
  records_bus <- reactiveValues(ts = 0, kind = NULL, values = NULL, evidence_id = NULL)
  records_pictures <- new.env(parent = emptyenv())
  trading_records_server("trading_records", api_manager, records_store, bus = records_bus, pictures = records_pictures,
                         week_fn = function(day) wb_from_events(tryCatch(cc_store$current("events"), error = function(e) NULL), now = as.POSIXct(paste(format(as.Date(day)), "12:00"), tz = "Europe/London")))   # 24 Dec 2026: weekly trend on the Morning Sheet
  trading_evidence_server("trading_evidence", api_manager, records_store, records_bus, pictures = records_pictures)
  trading_decision_server("trading_decision", api_manager, records_store, bus = records_bus, pictures = records_pictures)
  u3_report_builder_server("u3_report", records_store, active = reactive(identical(input$sidebar_menu, "u3_report")))

  cc_store <- cc_make_store(cc_bq_backend(api_manager))   # separate cc_ tables: the IG records are not touched
  story_server("stories", cc_store, function(p) { r <- api_manager$call_claude_vision(list(), p, system = "You write storyboards as plain text blocks. Reply with the blocks only."); if (is.list(r)) r$text %||% "" else r })   # animated diagrams
  tables_check_server("tables_check", api_manager, records_store, cc_store)   # from the Atera Hub
  db_backup_server("db_backup", api_manager)                                  # from the Atera Hub
  cc_api_config_server("cc_api_config", cc_client, cc_store)
  app_today_server("app_today", session, records_store, cc_store, api_manager, cc_client, gd_client, sidebar = reactive(input$sidebar_menu))
  gdrive_config_server("gdrive_config", gd_client, cc_store)        # API Configuration > Google Drive
  gdrive_export_server(input, output, session, gd_client, cc_store)  # the cloud button on every chart, diagram, picture and table
  cc_trading_records_server("cc_records", cc_client, api_manager, cc_store, records_store = records_store)
  # 24 Dec 2026 (1.15.0): A2. News & Context and the optional diagrams of each tab, saved to the Atera Hub's own tables
  hubd_conn <- function() isTRUE(api_manager$bq_authenticated)
  hubd_ds_file <- file.path(path.expand("~"), ".lat_u3_hub_dataset")
  if (file.exists(hubd_ds_file)) { v <- trimws(readLines(hubd_ds_file, warn = FALSE)[1]); if (!is.na(v) && nzchar(v)) { options(lat.hub_dataset = v); updateTextInput(session, "hubd_dataset", value = v) } }
  observeEvent(input$hubd_dataset, { v <- trimws(input$hubd_dataset %||% ""); if (!nzchar(v) || identical(v, hubd_dataset())) return(); options(lat.hub_dataset = v); try(writeLines(v, hubd_ds_file), silent = TRUE) }, ignoreInit = TRUE)
  output$hubd_dataset_note <- renderUI(tags$div(style = "font-size:12px; color:#475569; padding-top:6px;", { input$hubd_dataset; sprintf("Tables used: %s (Category %s by default).", paste(sprintf("%s.%s", hubd_dataset(), HUBD_TABLES), collapse = ", "), HUBD_CATEGORY) }))
  hubd_ctx <- list(
    closed = function() { a <- tryCatch(cc_store$current("trades"), error = function(e) NULL); b <- tryCatch(ig_as_cc(tr_read_current(records_store, "trades")), error = function(e) NULL); hubd_closed(ig_bind(a, b)) },
    plan = function() { g <- function(k) isolate(input[[paste0("cc_records-", k)]]); n <- function(k) suppressWarnings(as.numeric(g(k) %||% NA))
      list(rules = vapply(1:5, function(i) trimws(g(paste0("s_pl_r", i)) %||% ""), ""), risk = n("s_risk"), cap = n("s_cap"), min_rrr = n("s_minrrr"), adx_t = n("s_adx_t"), adx_r = n("s_adx_r"),
           risk_amount = n("s_balance") * n("s_risk") / 100) },
    portfolios = function() { x <- tryCatch(cc_store$current("hf_selections"), error = function(e) NULL); if (is.null(x) || !nrow(x)) return(NULL)
      x <- x[x$run_id == x$run_id[order(as.character(x$saved_at), decreasing = TRUE)][1] & (is.na(x$selected) | x$selected %in% TRUE), , drop = FALSE]
      data.frame(portfolio = x$portfolio, holding = ifelse(is.na(x$company) | !nzchar(x$company), x$ticker, x$company), weight = round(100 * as.numeric(x$weight) / ifelse(max(as.numeric(x$weight), na.rm = TRUE) > 1.5, 100, 1), 2), stringsAsFactors = FALSE) },
    claude = function(p) { r <- api_manager$call_claude_web(p, max_tokens = 9000, enable_web_search = FALSE); r$text },
    bq = function() hubd_bq(), connected = hubd_conn,
    events = function() cc_store$current("events"), save_event = function(df) cc_store$write("events", df))   # 1.16.0: formulas / explanation / animation kept with each diagram
  qr_reaction_shared <- reactiveVal(NULL); hubd_ctx$reaction <- function() qr_reaction_shared()   # 26 Dec 2026 (1.19.0): Macro & News Lab summary shown in A2
  news_ctx <- news_context_server("news_ctx", api_manager, cc_store, cc_client, records_store, bq = function() hubd_bq(), connected = hubd_conn, studio_ctx = hubd_ctx)
  hubd_ctx$news <- function() news_ctx()
  for (t in c("analyse", "review", "stats", "setup", "hedge")) local({ tt <- t; hubd_studio_server(paste0("hubd_", tt), tt, hubd_ctx) })
  # Search over the shared registry: the best match opens its section (sidebar tab)
  observeEvent(input$app_search_go, { q <- tolower(trimws(input$app_search %||% "")); if (!nzchar(q)) return()
    r <- app_registry[app_registry$platform != "phone", ]; words <- strsplit(q, "\\s+")[[1]]
    txt <- tolower(paste(r$tab, r$section, r$group, r$section_blurb, r$group_blurb)); hit <- which(vapply(txt, function(t) all(vapply(words, grepl, TRUE, x = t, fixed = TRUE)), TRUE))
    if (!length(hit)) return(showNotification(sprintf("No tab matches \"%s\".", q), type = "warning"))
    title <- tolower(paste(r$tab, r$section)); hit <- hit[order(-vapply(hit, function(i) sum(vapply(words, grepl, TRUE, x = title[i], fixed = TRUE)), 0))]; h <- r[hit[1], ]
    target <- app_tab_target(h$tab_id)
    updateTabItems(session, "sidebar_menu", target); showNotification(sprintf("%s > %s", h$section, h$tab), type = "message") })
  # What's new, once per version (after the page reports it is ready)
  observeEvent(input$app_boot, { f <- file.path(path.expand("~"), ".lat_u3_seen_version"); seen <- if (file.exists(f)) readLines(f, warn = FALSE)[1] else ""
    if (!identical(seen, app_version)) { try(writeLines(app_version, f), silent = TRUE)
      showModal(modalDialog(title = paste("What's new in", app_version), tags$ul(lapply(whats_new, tags$li)), if (exists("whats_new_earlier")) tags$details(tags$summary(sprintf("Earlier versions (%d changes)", length(whats_new_earlier))), tags$ul(style = "font-size:12px;", lapply(whats_new_earlier, tags$li))), easyClose = TRUE, footer = modalButton("OK"))) } }, once = TRUE)
  course_quiz_server("course_quiz", cc_store)   # course questionnaire: quizzes saved as event QUIZ (shared with the phone)
  hedge_fund_server("hedge_fund", cc_store, function(p) api_manager$call_claude_vision(list(), p, system = "You explain portfolio statistics to a trading student in plain English. Prose only, no JSON."))   # 22 Dec 2026
  market_tools_server("market_tools", store = cc_store, news = function() news_ctx())
  # 26 Dec 2026 (1.19.0): Quant Research group and the additions to E, H and H2
  qr_res <- list(fx = qr_fx_server("qr_fx", cc_store), pairs = qr_pairs_server("qr_pairs", cc_store), factor = qr_factor_server("qr_factor", cc_store), fc = qr_fc_server("qr_fc", cc_store),
                 macro = qr_macro_server("qr_macro", cc_store, news = function() news_ctx(), shared = qr_reaction_shared)); qr_lib_server("qr_lib", cc_store)
  for (k in names(qr_res)) local({ kk <- k; cx <- hubd_ctx; cx$quant <- function() qr_res[[kk]](); hubd_studio_server(paste0("hubd_qr_", kk), "quant", cx) })   # 1.20.0: diagram panel on each page
  qr_dsx_server("qr_dsx", closed = hubd_ctx$closed, raw = function() tryCatch(cc_store$current("trades"), error = function(e) NULL)); qr_mlv_server("qr_mlv")
  ml_lab_server("ml_lab", cc_client, cc_store, records_store = records_store)
  rl_lab_server("rl_lab", cc_client, cc_store, closed = hubd_ctx$closed)   # 25 Dec 2026 (1.17.0): reinforcement learning   # ************** machine learning on candle history
  trading_desk_server(input, session, output, cc_store = cc_store, records_store = records_store)   # one place for the shared plan settings
  pattern_matrix_server("pattern_matrix", data_manager, api_manager)   # course Steps 1-6 (with their own step servers) + the 141 patterns

  unit3_workbench_server("unit3_workbench", data_manager)
  unit3_live_signals_server("unit3_live_signals", data_manager, api_manager, shared_econ_state)
  unit3_execution_plan_server("unit3_execution_plan", records_store)
}

# 23 Dec 2026: the page is turned into HTML once, when the app starts (it took 4-5 s at every visit)
weekly_cache_setup()   # 24 Dec 2026: the course charts are drawn once and kept on disk
ui <- local({ t0 <- Sys.time(); rt <- htmltools::renderTags(ui$children); ui$children <- list(tags$head(HTML(rt$head)), htmltools::attachDependencies(HTML(rt$html), rt$dependencies))
  cat(sprintf("[Start] page prepared in %.1f s\n", as.numeric(difftime(Sys.time(), t0, units = "secs")))); ui })
invisible(compiler::enableJIT(.u3_jit))   # the app's own calculations are compiled as before
shinyApp(ui, server)
