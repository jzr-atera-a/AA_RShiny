# Atera Operations Hub (R Shiny)

One app that joins the **Business Operations Suite** (funding, applications, Gantt delivery, canvases, contacts, outreach,
Slack, website analytics, day planner, events, travel, health, media) and **BooksNetworksStrategySixS 1.5.0** (Library,
book summaries, comparison tables, mind maps, knowledge graphs, Sankey flows, strategic analysis, Six Sigma, technical
designs). About 200 tabs, arranged in **11 main groups** plus a **Start Here** page (version **1.4.81**; the Android app is at 1.4.73, which has everything up to 1.4.70, and gets 1.4.71 and 1.4.72 next, see
"Known gaps with the phone" below). Run it like the suite: open `app.R` and
press Run App (same packages; keys from `C:/111_SecA/_q_api`).

## 1.4.81 (30 Dec 2026)

* `nav_move_src()` (R/utils_nav.R), run on every tab's UI by `nav_with_options()`: the `hubopt_nsrc__/latex__/src__<k>`
  controls are removed from the Setup box / options bar and rebuilt (same ids) as a `.hub-src-row` in the `.hub-anim-row`
  of the same `data-hub-tab`. Combined tabs with one set for several kinds (maps): `.hub-src-follow` + `NAV_SRC_FOLLOW_JS`.
* `global.css`: `[id$=loading_spinner]` and spinning icons in `.hub-gen/.hub-std` statuses hidden; recommenders added
  to `HUB_PROGRESS_TABS`.

## 1.4.80 (30 Dec 2026)

* Technical Designs: `arch_type` shown only for Start from = reference (14 forms, no "Best fit"); Generate + Advanced uses
  `td_arch_suggest()` and shows "Drawn as". Social designs: layout always from the design.
* PDF: `bos_save.js` sends `measure` (layout width, 10th-percentile text size); `save_pdf_cols()` gives the number of
  side-by-side page columns for >= 8 pt text; `save_paged_pdf(cols=)` cuts the picture into columns (1.5 % overlap),
  each paginated down. Test: `tests/hub/test_pdf_cols.R`.

## 1.4.79 (29 Dec 2026)

* Technical Designs: `td_start_ui()` - radio `start` (gen / uc / ref), conditional panels, one `open_selected` button
  (replaces `usecase_open` and `arch_example`), then `shinyjs::runjs` scrolls to `<tab>-diagram` once it has a drawing.
* `bos_save.js`: the capture copy is laid out at 860 px (A4 portrait width) unless a drawing's own viewBox is wider
  than its card (then it keeps its width, as before).

## 1.4.78 (29 Dec 2026)

* `tab_open()` / `keys_gate()` (DPET api) and `bx_opened()` read the whole `tabs_opened` reactiveVal, so every first
  open of ANY tab re-ran every gated loader (Goals: 12 BigQuery reads, ~13 s, per tab opened). Now each tab/key set has
  its own reactiveVal flag (`gate_flag`), set by an observer: unchanged value = nothing re-runs. Test: Goals + 3 other
  sections = 36 reads before, 12 after.
* Debug Console capture: on reuse, a marker line checks the sink still feeds `debug_log_buffer`; if not, it is re-sunk.
* Sidebar: `hub_more_lights()` - Google Analytics, Knowledge / Plans & Health BigQuery, CollaborationPlanning.

## 1.4.77 (29 Dec 2026)

* Root cause of "tabs show but nothing loads" (1.4.74-1.4.76): tab servers, on-demand table loading and group key
  sign-ins all waited for `input$sidebar_menu`, which does not reach R on the owner's PC (the Knowledge Suite already
  had its own on-screen detector for this, `bns_visible`). `NAV_FILL_JS` now reports the section on screen as
  `sidebar_menu` (click + 1 s poll) and sends `nav_built`. Reproduced here by unbinding the sidebar input; fixed.
* `hub_bq_trace()` traces `bigrquery::bq_table_download` / `bq_project_query`: the light uses the last real read.
* Knowledge: `open_visible` loads a table only after the section's tabs are built; `nav_built` re-runs it.

## 1.4.76 (29 Dec 2026)

* CollaborationPlanning in Funding & Projects: 30 screens from CollaborationPlanning 0.5 (`R/collab_planning05/`, wrappers in
  `modules/Collaboration Planning/`), run through `R/suite_cp5.R` on the CP 0.8.0 storage (`CP_ENV`, tables `cp_<table>`).
  0.5 keys planning rows by programme, 0.8.0 by project: `cp5_to08` / `cp5_to05` translate (projects made with
  `create_project_for`). 0.5's extra programme columns go to `cp_programme_extra`; 0.5-only tables are new `cp_` tables.
  Budget lines: 0.8.0 has no line id, so a line is (project, partner, category), latest wins; a removed line is stored at 0, "removed".
  Tables connect only when a Funding & Projects tab is opened. Partner-portal screens are not included.
* Tests: `tests/hub/test_cp5.R`; browser test app `tests/hub/run_cp5_app.R` (CSV test mode, no keys).

## 1.4.75 (29 Dec 2026)

* Fix of 1.4.74: sections were rendered by the server when opened (`renderUI`), so while the R process was busy after
  start-up (connecting Claude and BigQuery with the owner's keys) every tab stayed on "Opening ...". Now
  `nav_prepare()` renders every section once into HTML (cached in `<save folder>/_hub_data/ui_cache.rds`, keyed by the
  md5 of the app's files, R and Shiny versions) and the page carries them as inert `<template>`s; `NAV_FILL_JS` puts a
  section in place in the browser when it is opened (and the rest when the browser is idle), then sends `nav_built` so
  its servers start. Tested with the R process held busy for 25 s: every section showed at once.
* Page usable in 1.2 s (3.4 MB page, inert until used). First start after an update: about 12 s more here to prepare.

## 1.4.74 (29 Dec 2026)

* **Start-up speed.** Measured here: the page took 5.5 s to build and 10 s to write (3.8 MB, all 229 tabs) before
  anything showed; usable after 13 s (over a minute on the owner's PC). Now: 1.0 s, 155 KB. `nav_tab_items()` puts only
  Start Here (`NAV_EAGER_GROUPS`) in the page; every other section is a placeholder that `nav_lazy_wire()` fills the
  first time it is opened (menu, Search, recent tabs, `nav_goto()`), then starts its servers once the browser reports
  the screens bound (`nav_built`), so every tab starts as it did before, with its inputs in place. The Knowledge Suite
  builds its tabs only after that too (`session$userData$nav_ready`). All 60 sections opened and checked here.
* Annual Goals: objectives x areas matrix (`goals_matrix_html`) and statistics (`goals_stats_html`); over-used = at
  least 3 objectives and twice the average per area.
* Monthly / Weekly Plans: calendars Monday to Sunday (`goals_month_cal_html`, `goals_week_cal_html`), coloured by
  annual objective (`goals_goal_colors`), and the period in numbers (`goals_period_stats_html`).

## 1.4.73 (29 Dec 2026)

* Personal Development: the area `intelligence` is renamed Intelligence & Judgement (same id, so saved links are
  unchanged), with judgement research (Chang et al. 2016), practices and a measure added in `seed/personal_development.json`.

## 1.4.72 (29 Dec 2026)

* **Funding & Projects > Business Execution** (`modules/Business Execution/`, engine `R/hub_bizexec.R`): Dashboard,
  Targets, Posts & E-mails, E-mail Sequences, Grant Applications, Automation.
* Targets are entered by hand; each names where its actual comes from (`BX_SOURCES`): GA4 through the Website tabs'
  connection (demo data until it is connected), the queue and the communications log, the grant pipeline, or a value
  entered per period. Pace = actual against target x share of the period gone (green >= 100%, amber >= 80%).
* One queue for LinkedIn posts and e-mails (`biz_queue`). Modes: `confirm` (sent only by a click) and `auto` (sent
  when due, in business hours). Two runners send auto items: the app every 5 minutes while open (after a Business
  Execution tab was opened in the session), and `tools/hub_jobs.R` from Windows Task Scheduler every 15 minutes
  (command in the Automation tab). Each claims an item before sending (`bx_send_item`), so no item goes twice.
  The job reads the keys folder like the app (BigQuery key, linkedin_cred.txt, authenticateT.R) and never logs a key;
  it sends e-mail through the Titan mailbox. Log: `<save folder>/_hub_data/bizexec_jobs.log`.
* Sequences become queue items per contact, at business-hours times; replies are not read by the app, so Stop is
  pressed by hand. Grant applications keep the competition's questions and word limits (entered from its brief),
  readiness, an answer library and a Claude assessor check.
* BigQuery, dataset `business_strategy`, new append-only tables: `biz_targets`, `biz_actuals`, `biz_queue`,
  `biz_sequences`, `biz_grant_applications`, `biz_grant_answers`. No existing table changes.
* Tests: `tests/hub/test_bizexec.R`; browser launcher with in-memory tables and fake senders:
  `BX_SEED=1 tests/hub/run_bizexec_app.R`.

## 1.4.71 (29 Dec 2026)

* Personal Development: 20 areas in 5 categories of 4 (`categories` in `seed/personal_development.json`). New areas:
  Rest & Nutrition (sleep and diet, from Health), Meditation, Character & values, Family, Strategic travel and Focus &
  Efficiency; Influence is now Leadership & Influence (same id). Intellectual and Mental were removed: their saved
  links read as Learning and Meditation (`aliases` in the seed file). Researched 29 Dec 2026, sources in the file.
* Annual Goals: the panel "Objectives and personal development" (`goals_status_html()`): defined objectives of 12,
  objectives with an area, areas covered of 20, the 12 objective slots with their area chips and a tick, and one card
  per category with every area ticked or marked missing. Areas are picked from 5 coloured category cards
  (`goals_area_picker()`), also in the annex form.
* Personal Development: the area browser is grouped by category, with the number of official objectives per area.
* No table changes.

## 1.4.70 (28 Dec 2026)

* **Health Tracker > Personal Development** (`modules/Exercise Tracker/personal_development.R`): 16 areas (physical,
  health, mental, intellectual, intelligence, learning, communication, social, professional, economic, appearance,
  spirituality, creativity, influence, love, self-worth), each with what it covers, research findings with numbers,
  practices, measures, an example goal and sources. Content: `seed/personal_development.json` (shared with the phone;
  researched 28 Dec 2026).
* Annual goals <-> areas, both ways: tick areas on a goal (Annual Goals) or link goals to an area (Personal
  Development). Rules: at most 12 official goals a year; each official goal serves at least one area; the coverage line
  shows the areas no official goal serves yet (the aim: all 16 by the 12). After 31 January an official goal's areas
  change only by annex. Areas are optional for unofficial goals.
* Your own subcategories under each area (Personal Development). Only the areas map to annual goals; subcategories
  map, optionally, to monthly and weekly plans. A plan whose subcategory's area is not among its annual goals' areas
  gets a note, not a refusal. Removing a subcategory keeps its history.
* BigQuery, same dataset, new append-only tables: `goal_dev_areas` (areas of each goal), `goal_dev_subareas`
  (subcategories, versioned, `year = 0`) and `goal_plan_subareas` (subcategories of each monthly / weekly plan).
  `goals_annual`, `goals_monthly` and `goals_weekly` are not changed.

## 1.4.69 (28 Dec 2026)

* **Plans & Calendar > Goals**: Annual Goals, Monthly Plans, Weekly Plans (`modules/Day Planner/goals_*.R`, rules and
  storage in `R/dpet/utils_goals.R`). Official annual goals change freely until 31 January, then only by annexes;
  unofficial goals at any time. Monthly plans must serve annual goals; weekly plans must serve monthly plans of the
  months the week touches.
* BigQuery, same dataset as the planning tables: `goals_annual`, `goal_annexes`, `goals_monthly`, `goals_weekly`
  (append-only versions) and `goal_links` (optional links from `day_scheduler`, `exercise_log`, `plan_items`,
  `city_events` and `monthly_commitments`, keyed by the day plan's date, the workout's date and session, the travel
  item's id, the event's name and date, and the commitment's id). Existing tables are not changed.
* Test without BigQuery: `HUB_ROOT=<folder> Rscript tests/hub/run_goals_app.R` (goals in memory; `GOALS_TODAY=2027-02-05`
  shows the locked state).

## 1.4.68 (28 Dec 2026)

* **Technical Designs > ML / GenAI > AI use-case architectures**: 20 designs (16 AI use cases, 4 ML system case
  studies) in `seed/techdesign_usecases/`, opened with no API call. They come from AgentForge Academy through
  `tools/afa_import.R` (`Rscript tools/afa_import.R <AgentForge folder>`), which copies boxes, arrows, steps, layers,
  decisions, risks and references as they are and invents nothing.
* Arrow kinds (data, control, event, feedback) in the Advanced drawings, with a key under the drawing.
* New design sections: Data architecture by layer (`@layer`) and Design decisions (`@decision`); unknown `@blocks`
  are skipped whole.
* Rules the app keeps: `APP_CONSTRAINTS.md` at the top of the zip.

### Known gaps with the phone (rule 28)

The Android app 1.4.73 has everything up to 1.4.70. It does not have yet the 1.4.71 changes (the 20 areas in 5
categories, the Objectives and personal development panel, the category pickers) nor 1.4.72 (Business Execution).

## Finding your way

* **Start Here** (top of the menu): one card per main group with what it is for, and one line per section with what it
  does and its tabs. Tap a line to open that section.
* **Menu**: main group > section; a section's tools are the tabs across the top of the page. Every section page starts
  with a line "Group > Section  what it is for".
* **Colour bars** in the menu (and on Start Here) show which former app or group a section came from, inside the
  merged groups (e.g. in Funding & Projects: yellow = Funding, blue = Application, pink = Delivery).
* **Header buttons** (from BooksNetworksStrategySixS, now on every page): read aloud, stop, smaller / larger text,
  dark mode. A microphone appears on text boxes for dictation (Chrome / Edge).

| Main group | Sections (tabs) | Came from |
|---|---|---|
| Start Here | the map of the app | new |
| Start Here > Today | costs, alerts, Library items due, website, connections, scheduled tasks, recent tabs | Android app 1.3.0 |
| Cloud & Data | Cloud Overview (Overview, Resources) - Costs & Savings - Security & APIs - Ask Your Data - Automation | Android app 1.3.0 |
| API Settings | AI & Mail Keys (Claude, Claude - Knowledge Tools, OpenAI, Titan) - Google Data & Drive (BigQuery - Business, BigQuery - Knowledge, Google Drive, Drive - Knowledge Saves) - Website Analytics (Google Analytics, Analytics Charts Drive) - Debug Console | both apps' connection tabs |
| Funding & Projects | Funding: Find & Add, Funding: Review - Application: Sections, Application: Diagrams - Delivery: Gantt Tasks, Delivery: Contacts & Email, Delivery: Settings | Funding Programmes, Project Application, Gantt to Tickets |
| Strategy & Analysis | Business Model Canvas, Disciplined Ent. Canvas, Disciplined Ent. Roadmap - Strategic Analysis (9 tabs) - Six Sigma (8 tabs) | Strategy Canvases + BNS Strategic Analysis, Six Sigma |
| Knowledge & Library | Library (7) - Book Summaries (7) - Comparison Tables (6) - Mind Maps (6) - Knowledge Graphs (6) - Sankey Flows (5) | BNS Library, Book Summary, Flex Table, Mind Map, Knowledge Graph, Sankey Graph |
| Technical Designs | Architectures & Patterns - Algorithms - Social Dynamics - Design Library & Editing - Studios | BNS Technical Designs |
| Communications & Web | Contacts, Outreach, Online Collaboration - Website: Overview, Audience, Content, Conversions, Data Explorer | Communications + Website Analytics |
| Plans & Calendar | Plan the Day, Day Preparation, Commitments, Day Review - Find & Save Events, Calendar & Invites, Events Review, Travel Planning | Day Planner + Events Scheduling |
| Health Tracker | unchanged | |
| Media Processing | unchanged | |

## Parity with the Android app (Dec 2026)

Everything the Android app (Atera Hub, Flutter) has is now in this app too:

- **AV Development** (new main group, 8 tabs, `modules/AV Development/` + `R/utils_av.R`)
  - Route Planning: **BigQuery Setup** (EV charge-point table, default `atera-2.EVs_Infrastructure.Charge_Points_UK_EVs`,
    latitude/longitude columns found by name and changeable), **Road Network** (real OpenStreetMap road counts around a place),
    **Route Optimizer** (OSRM road route or straight line, charging stops chosen from real charge points within 5 km of the
    road, estimated positions otherwise), **Route Map** (Leaflet map with the "Save map" bar: HTML, PDF, PNG, JPG, CSV).
  - Simulation Testing: **Omniverse Connection** (server check, scenarios per traffic / weather, USD export), **Scenario
    Manager** (demo set, load / save JSON, USD), **Route Preview** (quality scoring chart, incident estimate, deployment
    recommendation), **Advanced Visualization** (3D / heatmap / bird's eye / first-person trajectory, performance metrics,
    WebXR / Unity / Unreal / glTF exports). Charts have the "Save" bar.
  - Scenarios are kept in `<home>/AteraHub/av_scenarios.json`, same JSON as the Android app (files move between the two).
  - Needs internet for OpenStreetMap, OSRM, the map tiles and the Plotly / Leaflet / A-Frame libraries.
- **API Settings > Keys Folder**: choose the keys folder (saved in `<home>/AteraHub/keys_folder.txt`; `LAT_CRED_DIR` still
  wins) and **Reload keys** for both suites.
- **API Settings > Debug Console > Session Logs**: one `.txt` file per run in `<home>/AteraHub/Session Logs` (or
  `ATERA_LOG_DIR`) with every console line plus messages, warnings and errors (stderr is mirrored to the console every 2 s;
  `ATERA_LOG_STDERR=0` turns that off). Slider 2-20 files (default 8), older ones deleted; view, download one or all (zip).
- **API Settings > Google Data & Drive > Database Stats & Backup** (`modules/API Settings/bq_backup.R` + `R/utils_bq_backup.R`,
  also in the Android app): statistics of `business_strategy`, `Wonderfulp_March` and `EVs_Infrastructure` (plus any other
  dataset typed in) from ONE `__TABLES__` catalogue query per dataset (no data scanned, a few seconds), and a backup zip for a
  local PostgreSQL / MySQL with check boxes for: CSV + load scripts (`psql -f postgres_load.sql`, `mysql --local-infile=1 <
  mysql_load.sql`), MySQL dump, PostgreSQL dump. Rows are read with the free tabledata API. Tested by loading into
  PostgreSQL 16 and MariaDB 10.11.
- **Full screen**: the expand button in the top bar, or the up-arrow left of a page's tabs, hides the top bar, the menu, the
  section text and the tabs; the thin bar at the top or Esc brings them back. (Pinch zoom is the browser's own.)
- **Retired Claude models**: model ids Anthropic has retired (claude-sonnet-4-5 on 2026-11-30, and older 3.x / 4.x ids) are
  moved to the current model of the same family (`claude-sonnet-5-5`, `claude-opus-5-5`, `claude-haiku-5-5`) wherever a
  model is set (`live_claude_model()` in R/api_manager.R). The Knowledge Tools model list now offers the 5.5 models.

Not ported because they only make sense on a phone: home-screen widget, share-into-app, notification reminders, Android
file indexing. Dark mode, text size and read aloud were already on every page (www/bns/js/app_ux.js).

## Parity with the Android app 1.3.0 - 1.4.1 (Dec 2026)

From version **1.4.1** (today's version is in `APP_VERSION` in `R/app_extras.R`). Everything the Android app added in 1.3.0, 1.4.0 and 1.4.1 is here,
except the App Lock (it uses the phone's own screen lock).

**Saving (1.4.0 / 1.4.1)** - one standard Save bar on every tab that shows something.
- Visual formats: HTML, PDF, PowerPoint, PNG, JPG, GIF, TIFF, SVG (+ CSV / Excel of the data). PDF page size A4 (default),
  Letter, A3 or A5; long content continues on the next pages, cut at a blank row (`R/utils_save_formats.R`).
- Text, list and table formats: Word, Markdown, Text, and for tables CSV, Excel and an HTML table.
- Visuals are saved **whole**: the page is copied off-screen with every scrolled / clipped part opened up, zoomed graphs
  refitted, then photographed with html2canvas (`www/js/bos_save.js`). A wide comparison table keeps all its columns and rows.
- **Save to folder**: the folder is chosen once (`<home>/AteraHub/save_folder.txt`, "Change folder" on any bar); files go in
  `Group / Section / <item folders or Tab>`. Item folders follow the data: Book Summaries -> Genre / Topic / Book, the other
  Knowledge suites -> Category / Domain / Topic / Title. Also **Save to Google Drive** and **Download (zip)**.
- The connection lights at the bottom of the menu collapse / open from their header ("Connections and tables").

**Cloud & Data (1.3.0)** - new main group (`modules/Cloud & Data/`, `R/utils_gcp.R`), with the BigQuery service-account key
(scope cloud-platform). Read only, except "Switch off" an API. Settings and the last summary: `<home>/AteraHub/cloud.json`.
- Overview: summary tiles, access check per Google API with "Switch the API on" links, one-time setup (roles, APIs, billing export).
- Resources (Cloud Asset Inventory), Costs (Cloud Billing export table in BigQuery, found by itself; month so far, forecast,
  last month, budget, last 30 days, by month / service / project / item), Savings (Recommender, global + every region / zone
  that holds a resource), Security (public access, owners, service-account keys older than N days), APIs (enabled; switch off).
- Ask Your Data: Claude writes ONE read-only SELECT from the real table columns; it is refused if it is not a single
  SELECT / WITH or contains a writing word; a dry run checks the bytes against your limit before it runs.
- Automation: daily BigQuery backup (zip to `<home>/AteraHub/Backups`, keep N, optional Drive upload), daily cloud check
  (notice when the forecast is over budget or a new security finding appears), weekly summary email (Titan). They run while
  the app is open in a browser (checked every minute); a task that was due while it was closed runs soon after the next start.

**Also from 1.3.0**
- Start Here > **Today**; **Search** (magnifier in the top bar, by tab name or purpose); **What's new** note once per version.
- API Settings > Keys Folder > **Audit**: every change the app writes to BigQuery (from any suite: data-changing statements
  and table uploads are logged with `[Audit]` through a trace on bigrquery) and every API switched off, from the kept session logs.
- **Offline answers**: a BigQuery read of the business tabs that fails on a network error shows the last saved answer of
  that same read (`<home>/AteraHub/.cache/bigquery`, newest 400).
- Debug Console > Session Logs: **Diagnostics (zip)** = the 3 newest logs + app details (no keys).

**What was tested here (Linux, Chromium, no real Google keys)**
- The Google Cloud layer against a local test server that answers like the Google APIs (resources with paging, IAM
  searches, keys, services, switch-off, Recommender incl. 403 / 404, BigQuery queries with job polling and paging, the
  "API switched off" link): all tabs filled, costs and forecast right, the scheduled cloud check raised the budget and
  security alerts, Audit listed the switched-off API. Ask Your Data with a stand-in Claude; the read-only check refused
  `;`-chained statements and DELETE.
- In the running app: What's new, Search, recent tabs, Today, Automation "Run now", Diagnostics zip, the Today text save
  (folder + zip), the Resources and Costs report saves (HTML, PDF, PNG, PowerPoint, CSV), and a Knowledge bar on a 9-column
  x 41-row table inside a 600 x 300 scrolling box: the PNG and PDF hold the whole table, in
  `Knowledge & Library / Book Summaries / <Genre> / <Topic> / <Book>`.
- Not tested here: real Google Cloud and Billing data, the real bigrquery package (the audit trace and offline answers were
  checked only in parts), Drive uploads, sending the weekly email, Windows.

**1.4.10 - Titan actually signs in; the Debug Console is readable; defects found in the owner's log (18 Dec 2026)**
- **Why 1.4.9's Titan sign-in could never work - two faults at once.**
  1. A deadlock of my own making: `auto_keys_wire()` set the state to `"connecting"` and then called
     `auto_keys_connect()`, which began `if (state %in% c("ok","connecting")) return()`. It saw its own
     `"connecting"` and did nothing, for ever. The sidebar sat on "connecting" and no sign-in ever ran. The
     state guard is gone; `auto_keys_wire()` decides what to connect and each connector returns early only if
     its own service is genuinely signed in.
  2. The file in the owner's keys folder is **`athenticateT.R`** (no "u"), while the app looked for
     `authenticateT.R`. The Browse button never cared, so the two spellings drifted apart unnoticed. Both names
     are now accepted, plus a pattern as a last resort, and the log prints the full path of the file it used or
     every name it looked for.
- **One step, not two.** Loading the file in API Settings > Titan Calendar now signs in immediately
  (`do_authenticate()` is called by both the file input and the button). The old green "File read ... Password:
  found (hidden)" message read like success when it only meant the file had been parsed; it now says what is
  actually happening and the sign-in message reports the result.
- **Connections only where they are used.** `api_settings` is no longer in `AUTO_KEY_GROUPS`: Titan comes up with
  Plans & Calendar or Communications & Web, Slack with Communications & Web, OpenAI with Media Processing or
  Funding & Projects. A service with no key file is set to "none" and never shown as "connecting".
- **The Debug Console.** `NO_COLOR` / `crayon.enabled=FALSE` / `cli.num_colors=1` stop R colouring its output, so
  warnings no longer arrive as `G2;H2;Warningh in matrix(...)`; `session_log_pump()` also strips any ANSI codes
  that still get through. `options(bigrquery.quiet=TRUE)` removes the four lines every query printed. The two
  per-click `[Tables]` traces are kept for the Tables Check panel but no longer printed
  (`options(atera.verbose.tables=TRUE)` brings them back). Every line this app writes is tagged `[Hub/...]` and a
  banner marks the start of each run, because a second Shiny app in the same R session writes to the same console.
- **Defects found in the owner's log, not previously noticed.**
  - Comparison Tables: the Table Title filter ran its own `SELECT DISTINCT table_title` on every Category/Topic
    change - about 2.5 s and 10 MB billed per click - although `bq_get_flex_taxonomy()` already returns
    `table_title` and is cached. It now reads the cached list, like the phone app always did.
  - `get_folder_volumes()` listed `C:`, `D:`, `E:` without checking they exist and then appended
    `shinyFiles::getVolumes()()`, which returns `C:` again: dead entries and duplicates, and the warning
    `data length [5] is not a sub-multiple or multiple of the number of rows [3]` on every single start-up.
    Only drives that exist are listed, each once.
  - Travel Planning: the map was built with `source = "trip_map_click"` but `event_register("plotly_click")` was
    never called, so clicking a place did nothing and plotly said so on every run.
  - Removed a leftover `cat("Module initialized: travel_itinerary_planner")`.
  - The Google Drive light now says "API not set up - saving to a folder still works", because saves go to the
    mounted `G:\My Drive\...` and are unaffected.
- **Tested here, through the real wiring this time.** A `shiny::testServer` session drives `auto_keys_wire()` with
  the REAL section-to-group map read from `modules/_module_registry.yml`, the REAL `APIManager` classes (main and
  DPET), and a keys folder holding the owner's own `athenticateT.R` with no OpenAI or Slack file: clicking API
  Settings connects nothing; clicking Plans & Calendar finds the misspelt file, falls back to the second CalDAV
  server, signs in, sets the SMTP host and shows it in the sidebar; Slack reports "no key file" and is never
  shown as connecting; re-opening a group does not reconnect. `table_viewer_server` under `testServer`: the three
  filters cascade with **zero** BigQuery queries and exactly one on Load Table; money is still escaped; a real
  formula survives; empty axis labels fall back; a missing filter is refused. The ANSI strip was checked against
  the exact garbled line from the owner's log and leaves ordinary text alone. All 319 R files and every .js parse.
- **Not tested here:** the app running on Windows, and a real Titan / Slack / OpenAI sign-in. `bigrquery` is not
  installed in this workspace, so `options(bigrquery.quiet=TRUE)` is documented behaviour, not verified live.

**1.4.9 - Titan really signs in; connections happen per tab group; the Debug Console shows everything (18 Dec 2026)**
- **The bug (owner: "the fucking r shiny app is not connecting to titan calendar ... the debug console is not
  showing shit").** 1.4.8's automatic Titan sign-in could never have worked. There are TWO `APIManager` classes:
  the main one (`R/api_manager.R`) and the DaysPlanningExerciseTravel one (`R/dpet/utils_api.R`), and **Titan
  lives only on the second**, reached as `api$dpet` / `dpet_manager(api)` (`R/suite_dpet.R`). `utils_auto_keys.R`
  asked the main one, so `api$titan_state()` threw "attempt to apply non-function" on the first line of the
  sign-in, the per-step `tryCatch` swallowed it into a bare `cat()`, and Titan stayed signed out. Proven by
  instantiating the real class: `titan_state` is not one of its fields, `dpet` is. Fixed: every service is
  reached through the manager that owns it.
- **Connections per tab group (owner's request).** Only BigQuery and Claude connect at start-up (`cred_startup`,
  unchanged). `auto_keys_startup()` now only READS the keys folder and reports what is there. `auto_keys_wire()`
  signs in to Titan / OpenAI / Slack the first time their main tab group is opened - api_settings,
  plans_calendar, communications_web, funding_projects, media_processing - and they stay connected for the
  session. The group-to-service map was worked out from what each group's modules actually call, not their
  names. It follows the same shape as the on-demand table loading in `R/utils_tables.R`: the status is shown
  first, the page is flushed, then the blocking sign-in runs, so the app never looks frozen. One that FAILS is
  retried the next time that group is opened, so fixing the file and going back is enough - no restart.
- **Every connection in the sidebar.** The API CONNECTIONS box now lists BigQuery, Claude, Titan, OpenAI, Slack
  and Google Drive: grey = waiting for its tab group, amber = connecting, green = connected (with the detail),
  red = failed (with the reason). Drive is read from its files, cached for 30 s.
- **The Debug Console shows everything.** New `R/app_log.R`: `app_log()` writes one timestamped, tagged line to
  the console, which is what the Debug Console tab and the session log file both read. Every key and API step now
  uses it, including each Titan server's CalDAV trace. `app_log_while()` wraps the `library()` block in global.R
  so the packages' own start-up notes and warnings land there too (before, they were lost: the stderr capture
  only starts when the first browser window connects). R's messages, warnings and errors already arrived marked
  `[stderr]` via `session_log_pump()`. Problems are marked `WARNING:` / `ERROR:` so they can be searched for.
- **Tested here:** the bug reproduced against the REAL `APIManager` classes (both evaluated from their own
  source) - `m$titan_state()` gives "attempt to apply non-function" on the main one. Then, with the real DPET
  manager: start-up reads the folder and contacts nothing (the DPET manager is not even created); opening Plans &
  Calendar signs Titan in, falling back to the second server when the first refuses, sets the matching SMTP host,
  fills the sidebar and writes the Titan log; Slack and OpenAI likewise; re-opening a group does not reconnect;
  no secret reaches the status shown on screen. Failure paths all report clearly and none stops the app: every
  server refusing, `authenticateT.R` with no `e:` line, no keys folder, Slack refusing the token, and a step
  throwing outright (the very bug that was silent before). The Debug Console pipeline was driven end to end
  through the real sink: `[Packages]`, `[Keys]`, `WARNING:`, `ERROR:` and `[stderr]` messages, warnings and
  errors all arrive in the buffer. All 319 R files and every .js file parse.
- **Not tested here:** the app running on Windows, and a real Titan / Slack / OpenAI sign-in.

**1.4.8 - every key loads by itself; Comparison Tables found by title; money is not a formula (18 Dec 2026)**
- **Keys (owner: "why are we supposed to still load manually the titan credentials ... this is a waste of time").**
  `R/utils_auto_keys.R` (new) runs at start-up beside `cred_startup`, from the same keys folder
  (`C:/111_SecA/_q_api`, or the folder saved in API Settings, or `LAT_CRED_DIR`; names matched whatever their case):
  `authenticateT.R` signs in to Titan and sets the matching SMTP host, so the calendar AND Send Email are ready -
  the mailbox password is the only secret Titan uses; `ap_openai_1_line.txt` loads the OpenAI key;
  `slack_token.txt` signs in to Slack. Claude, BigQuery, `gd_cred.txt`, `bos_config.json` and `linkedin_cred.txt`
  were already automatic and are untouched. Each step is wrapped on its own: a refused or slow sign-in never stops
  the others and never delays the app (it all runs after the page is on screen). Keys are read only - never copied,
  written back or printed, and never put into the on-screen status.
  `authenticateT2.R` (name / token / secret) is read and reported in the log, but **nothing in this app signs in
  with a token and secret**, so it is not wired to anything; `auto_keys_extra()` hands it over once we know which
  service it belongs to. Titan email uses the same mailbox sign-in as the calendar, not a token.
- **Comparison Tables (Knowledge & Library).** The Table Viewer filtered on Rows Label + Columns Label, which
  describe a table's axes rather than naming it. Now: **Category, Topic, Table Title** - the same shape as the
  Sankey, Mind Map, Knowledge Graph, Six Sigma and Strategic viewers, and the same path saved files go to.
  Table Title is required on Generate and Add Entry; Rows and Columns Labels are optional there and fall back to
  "Rows" / "Columns" as axis headings. A title that still covers two grids (older rows) shows the first and says
  what else is under it, instead of silently merging them. Checked every other viewer tab: all already follow
  their own hierarchy, so nothing else changed.
- **Money is not a formula.** `R/utils_math_safe.R` (new): MathJax is configured with `$` as an inline-maths
  delimiter, so "$46,000 - $47,000 around approval" became a formula - spaces dropped, letters in maths italic
  ("46,000-47,000aroundapproval"), wrong on screen and in every saved file, with two hidden copies
  (`MathJax_Preview`, `data-mathml`) bloating the saved HTML. `math_safe_html()` escapes the `$` that are money
  (MathJax runs with `processEscapes`) and leaves a `$...$` pair alone when it holds `\`, `^`, `_` or `{`.
  `www/js/bos_save.js`: `cellText()` reads a cell's own text, putting each formula's source back from its
  `<script type="math/tex">`, so PDF / PowerPoint / Excel / CSV are right even for a page MathJax has already
  mangled; `trimMathJax()` drops the hidden copies from the saved HTML.
- **Tested here:** the bug reproduced and then fixed with the real MathJax 2.7.7 and the app's own CSS and
  `bos_save.js` in headless Chrome - before: garbled on screen and in the text; after: prices intact, `$E = mc^2$`
  and `$\alpha$` still typeset. PDF built through `rt_pdf` from the captured cells: 0 maths glyphs, no glued
  words, prices correct, checked with `pdftotext` and by rendering the page; PowerPoint read with python-pptx,
  Excel with openpyxl, CSV by eye. Saved HTML: 0 preview elements, 0 assistive MathML, 0 `data-mathml`.
  `table_viewer_server` run with `shiny::testServer` against a stand-in BigQuery: the three filters cascade, the
  query uses `table_title` and no axis label, money is escaped in the rendered cells, a real formula survives,
  empty axis labels fall back, a missing filter is refused, and a title covering two grids is split with a notice.
  The key loader run against a stand-in keys folder and API manager: Titan signs in (falling back to the second
  server when the first refuses) and sets the SMTP host, OpenAI and Slack load, `authenticateT2.R` is reported,
  no secret reaches the status; then the failure paths - no folder, unreadable file, every server refusing, a
  step throwing - none stopped the run or the other services. All 318 R files and every .js file parse.
- **Not tested here:** the app running on Windows, a real Titan / Slack / OpenAI sign-in, and Office on Windows.

**1.4.7 - saved HTML of tables keeps its look (15 Dec 2026)**
- Owner, 15 Dec 04:35: the HTML of a Table Viewer table was plain (no header colour, no banding) while the PNG was
  right. Cause: the Knowledge pages' CSS is scoped (`.bns-scope table.flex-comparison-table ...`). `bosWholePng`
  nests its copy in wrappers with the visual's ancestor classes; `bosSnapshot` (the HTML page) did not, so none of
  those rules applied. (1.4.5's note said the HTML kept its styles - wrong: only the PNG did.) Other diagrams were fine
  because their colours are on the SVG shapes themselves.
- Fix (www/js/bos_save.js): `inAncestors` - the saved page nests the copy in the same wrappers; `pageVars` - CSS
  variables the page keeps on `<html>` / `<body>` / ancestors (the Table Viewer's column-width slider,
  `--flex-col-width`) are written to `:root` of the saved page; a copy holding a table is `max-content` wide so its
  card spans the whole table.
- **Tested here:** the owner's table inside `.bns-scope` with the app's `www/bns/bns.css`, saved with `bosSnapshot`,
  the file reopened on its own in headless Chromium: gradient header, banding, bold first column, slider width kept,
  card as wide as the table, no date line. **Not tested here:** the whole app running on Windows.

**1.4.6 - tables saved as real tables; footer name choice (15 Dec 2026, same as Android 1.4.12)**
- Owner, 15 Dec: "the PDF of a table looks so simple compared to the HTML and PNG". Cause: every PDF / PowerPoint was a
  picture of the whole visual shrunk to fit ONE page - a 10-column table filled the middle of an A4 page at ~5 pt, with
  wide blank margins and no selectable text. (The HTML of that file also showed no colours and a date line: it was made
  by 1.4.1; 1.4.5 already keeps the styles and has no date line.)
- Now `www/js/bos_save.js` `bosTablesOf` sends every table cell by cell (text, fill, text colour, bold, header, alignment,
  merged cells kept in line, the caption above the table) with the save job, and `R/utils_table_rich.R` rebuilds it:
  `rt_pdf` (vector PDF via cairo_pdf: column widths from the content, text wrapped in its cell, 10 pt down to 7 pt,
  header rows on every page, rows never split, landscape over 4 columns, too-wide tables split into column parts with
  the first column repeated, title + caption, footer + "Page i of n"); `rt_pptx` (native PowerPoint tables, 16:9,
  paginated, header repeated, footer picture + slide numbers); `rt_xlsx` (fills, text colours, bold, wrap, widths,
  frozen header); `rt_csv`. `std_build_files` uses them whenever the job holds a table; pictures and HTML are unchanged.
- `rt_xlsx_tidy`: openxlsx listed drawing parts it never wrote (Excel would offer to "repair" the file); every Excel
  file of the Save bars is now tidied.
- Visual Save bar: "CSV data" and "Excel" appear only while the visual holds a table (as on the phone).
- Look bar: "Name shown" - Jose-F. Zubizarreta (default) or Joseph F. Zubizarreta; picking one also ticks Name.
- **Tested here:** the cells taken by `bosTablesOf` in headless Chromium from the owner's own saved table (Health -
  Matresa, 10 columns x 10 rows); `std_build_files` with that table and the real footer drawn by `bosFooterPng`
  (logo + "Joseph F. Zubizarreta"): PDF A4 2 pages (also Letter / A3 / A5, a 24-column table -> column parts, a
  120-row table -> 24 pages), checked by rendering the pages and pdftotext; PowerPoint opened with python-pptx and
  rendered with LibreOffice; Excel opened with openpyxl (colours, bold, frozen header); the look bar's name choice
  in Chromium. **Not tested here:** PowerPoint / Excel on Windows, the whole app running (only these parts).

**1.4.5 - folders = drop-downs, no duplicate folders, overwrite tick box (14 Dec 2026, same as Android 1.4.10 / 1.4.11)**
- Save folders: `gd_item_folders` no longer falls back to the TAB name; a file without item folders goes in
  <Group>/<Section>. Canvases pass Business Area / Project / Business Focus as three levels (they were one folder named
  "Area / Project / Focus"); Technical Designs Group / Genre / Topic (`gd_meta_of`, older designs "(not set)" / type);
  Funding Visualisations Category / Country / City-Region; the older Drive exporter (R/dpet/utils_drive_export.R: Events,
  Day Planner, Diet, Exercise, Travel) drops the tab name and invented "general" / "all-cities" / "current-trip"
  folders (Events: Country / City / Category / Subcategory; the others keep the chosen date). Knowledge suites already
  used their Category / Domain / Topic / Title.
- No duplicate Drive folders: after making a folder, all three Drive clients (R/utils_gdrive.R, R/bns/utils_gdrive.R,
  R/dpet/utils_gdrive.R) look again and, if an older folder of that name exists, use it and delete the new empty one.
- Overwrite tick box in the Look bar (`bos_overwrite` session input, kept per browser, default on): Save to folder,
  Save to Google Drive and the older Drive exporter overwrite a file of the same name, or save "name (1).ext"
  (`gd_free_name`).
- Tested here: the folder rule (template -> Group / Section; loaded canvas -> Group / Section / Area / Project / Focus),
  `gd_free_name`, all R files parse, the app starts and opens Business Model Canvas, Funding Visualisations and Events
  with the tick box on. **Not tested here:** real Google Drive (duplicate check, overwrite), Windows.

**1.4.4 - same round as the Android app 1.4.9 (14 Dec 2026)**
- The "Atera Operations Hub - <date>" line is gone from saved HTML (R/utils_save_formats.R, R/utils_diagram_export.R,
  www/js/bos_save.js). The old table exports in R/utils_export.R (funding / day planner) still say "Exported <date>".
- Quality (Look bar): Standard (default: 1.5 x, at most 30 M pixels) or High (2.5 x, 120 M, as before), kept per browser.
- Sankey: the phone app's label-safe script in render_sankey (R/bns/utils_common.R).
- Trees: ss_tree_svg (R/bns/utils_common.R), same layout as the phone app; checked in Chromium: 0 overlapping boxes,
  0 boxes with cut text for a 15-node CTQ tree at 1300 and 800 px.
- Technical Designs: `genre` / `topic` columns (added by the app's own ADD COLUMN IF NOT EXISTS); the list query is
  `SELECT * EXCEPT (big JSON columns)`. td_chain_ui / td_chain_server (Genre > Topic > Title), td_genre_topic_ui
  (pick or type, needed to save), td_picker_ui (Editor, Compare: Group, Saved or Starter, Genre / Topic / Title);
  Social Dynamics: optional (default audience / algorithm); Bulk Import shows genre / topic. Checked with testServer
  and a parse / row / text round trip.
- Canvases: bq_get_canvas_taxonomy(kind =) (one UNION query of the three tables), so each View lists its own kind
  (before, all three listed the Business Model Canvas table); names up to 80 characters (were 32). Business Model
  Canvas: Strategyzer layout (10-column grid, KP / KA+KR / VP / CR+CH / CS, Cost and Revenue half each), boxes grow
  (no cut text). DE Canvas: 2 x 5 with the reading-order arrows, boxes grow. Roadmap: the 24-step snake, six question
  colours and legend, dashed go-back arrows (bosRoadmapLoops in www/js/bos_save.js). All three: palette bar recolours
  each box in its own colour (palette.js `x-cat`, same file as the phone app), saved on ONE PDF page / slide
  (`one_page`), tip to turn a phone sideways.
- Visual boxes (www/js/bos_visualbox.js): three-finger page scroll on touch screens and the 90 % narrow button (kept
  per browser); the button is not in saved pictures.
- Tested here in the running app (stand-in BigQuery): the three canvas Views (layouts, palettes Okabe-Ito / IBM Carbon /
  Tableau, roadmap arrows), Technical Designs Library / Editor / Compare load with the new drop-downs (no saved designs
  in the stand-in), narrow button (box at 90 %), one-page PDF (a picture that made 3 pages makes 1). **Not tested here:**
  saving from the browser (html2canvas comes from a CDN this workspace cannot reach), the Genre / Topic lists with real
  saved designs in the app (tested with testServer), touch gestures, Windows.

**1.4.3 - colour palettes, page footer, email from Titan / SMTP with Drive links, LinkedIn Post (14 Dec 2026)**
- **Look bar** (`std_look_ui`, `R/utils_std_save.R`; `www/js/palette.js`, same file as the phone app) above every Save bar of
  the Knowledge, Technical Design, Six Sigma / Strategic and report tabs: 8 palettes - Atera (current look, default),
  Okabe-Ito, Paul Tol Bright, Paul Tol Muted (serif), ColorBrewer Dark2, ColorBrewer Set2, IBM Carbon (dark), Tableau 10.
  The visual is recoloured on the screen at once (boxes, borders, links / lines, wrapping boxes, background, text colour
  and font); text is moved to WCAG AA contrast against what is behind it. The choice is remembered (browser) and the saved
  files use the same colours. Hub diagrams (Diagram Generator, canvases) get the footer only, not the recolouring.
- **Footer** on every saved page: Atera Analytics logo (`www/brand_logo_atera.png`), "Jose-F. Zubizarreta" in Dancing
  Script (`www/fonts/`, OFL - `FONT_LICENSE_DancingScript.txt`), "Page i of n" - each a tick box. The footer strip is drawn
  in the browser (canvas) and added to PDF (`save_paged_pdf(footer=)`), PowerPoint, pictures and HTML.
- **Send Email**: Send with SMTP Settings or the Titan mailbox; "Add saved files" (save folder and drives), "Add files from
  Google Drive", 20 MB limit; over it, "send big files as Google Drive links": uploaded to `Email attachments/<date>`, shared
  (reader) with each To / CC address, links added to the message.
- **LinkedIn Post** (Communications > Outreach; `modules/Communications/linkedin_post.R`, `R/utils_linkedin.R`): company
  page sign-in from `linkedin_cred.txt` (see `linkedin_cred_EXAMPLE.txt`), Write with Claude (topic + tone), text with a
  3,000-character counter, pictures (1-20) or one PDF / PowerPoint / Word document from the save folder, Google Drive or the
  PC, a LinkedIn-style preview, Publish (with confirmation; renews the token on 401 when a refresh token is given).
  LinkedIn Posts / Images / Documents API, `LinkedIn-Version` YYYYMM, Rest.li 2.0.0; #hashtags stay clickable.
- Tested here: the palettes in headless Chromium with the app's CSS (all 7 recolouring palettes: no text below AA); in the
  running app the Look bar on Book Summaries (IBM Carbon applied live, logo + name + page numbers preview), the LinkedIn
  Post and Send Email tabs open with no errors; `std_build_files` writes a 15-page PDF with the page colour and footer, a
  PNG with the footer below, HTML with the footer; the LinkedIn client against a stand-in server (image and document
  uploads, gallery and document posts, headers, escaping).
  **Not tested here:** the real LinkedIn API, sending through Titan / SMTP, Drive sharing, Windows.

**1.4.2 - no length limit, Parse & Preview, Sankey checks, gd_cred.txt (13 Dec 2026)**
- Claude answers: `call_claude` (Knowledge, `R/bns/utils_api.R`) asks for 64,000 output tokens (lowered once if the model
  refuses), continues an answer stopped by `max_tokens` or a dropped connection up to 3 times and joins the parts;
  `claude_incomplete(x)` tells a still unfinished answer; a dialog offers **Continue generation** (`gen_track_set`,
  `R/utils_upload_gate.R`). The hub and DPET clients continue too. Stored text caps removed (Infographic facts).
- **Parse & Preview** (`R/utils_upload_gate.R`): every upload button (Knowledge, Funding, Day Planner, Events, Diet,
  Exercise) first runs its own upload code with `options(bos.bq_dry_run)`; the bigrquery traces (`R/utils_gcp.R`, now in
  the namespace AND the attached package) collect the first table upload / data-changing statement and stop there. A
  dialog shows the rows exactly as stored and every problem; errors block, warnings need "Upload anyway"; Upload runs
  from the dialog, only for the same text. Wrong-format text is recognised and the right tab named.
- Sankey: prompt, `check_sankey_rows`, repair button, renderer message (same as the phone app).
- Google Drive: `gd_cred.txt` in the keys folder (see `gd_cred_EXAMPLE.txt`), read by both Drive settings; "Sign in with
  Google" writes the refresh token back.
- Tested here: the continuation against a stand-in streaming server; Sankey Bulk Import preview (no links -> error,
  good text -> rows table, Comparison-table text -> wrong-tab error) with the real bigrquery and a stand-in BigQuery.

**Knowledge tables fix + Tables Check (13 Dec 2026)**
- Knowledge tabs (Book Summaries, Comparison Tables ...) no longer depend on one trigger to load their table: if the tab
  on screen needs a table that is not loaded, the app asks again every 4 s (and resets a load that got no answer in
  60 s); a tab without its own table entry uses its section's table.
- API Settings > Debug Console > **Tables Check**: keys folder and the files in it, both BigQuery connections, every
  Knowledge table (full name, loaded, state, message), "Load every Knowledge table now", "Test-read every table (COUNT)",
  the trace of every table decision (also in the session log as `[Tables]` lines), and the BigQuery lines of the log.
- The page itself now reports the section and tab on screen (`bns_visible`); the Knowledge tabs start and their table
  loads from that, so they no longer depend only on the sidebar input. Every step is traced (`[Tables]` lines).
- Save folder: set once in API Settings > Keys Folder > **Save folder (all Save bars)** (type it or Browse), or with
  "Change folder" on any bar; until then the default `<Documents>/AteraHub/Saved` is used at once (no prompt). Files go
  in `<save folder>/<Group>/<Section>/<item folders, e.g. Genre/Topic/Book, or the tab>/`, as in the Android app.
- Saved pictures / PDFs are sharp again: the capture keeps scale 2.5 up to 32,000 px a side (was 16,000, which made
  long pages ~80 dpi); metric boxes and other text inside inline-block boxes are drawn (html2canvas quirk); MathJax's
  hidden assistive copy of a formula is no longer drawn over it; styles scoped to the page (`.bns-scope ...`) apply.
- Keys folder on Windows: `C:/111_SecA/_q_api` (unless another folder is saved in API Settings > Keys Folder).
- Tested here with the real bigrquery 1.5.1 against a stand-in BigQuery server; not on Windows.

## How BooksNetworksStrategySixS is joined (R/suite_bns.R)

* **Unchanged code, own space.** Its 31 shared files (`R/bns/`) and its 77 tabs (`modules/Knowledge Suite/<its group>/`,
  registry entries `suite: bns`) are loaded into their own environment, so none of its ~580 helpers replaces one of the
  hub's (six Google Drive helpers had the same names). Its Debug Console tab is not used (the hub's shows its log).
* **Its own data.** Its APIManager keeps its 8 BigQuery tables in `atera-2.Wonderfulp_March`; the business tabs keep
  `atera-2.business_strategy`. Both read the same service-account key and `ap_claude_1_line.txt` from the keys folder.
* **Fast start, as before.** Its tabs' servers are built the first time their section is opened, and each suite's table
  is checked the first time a tab that needs it is shown (sidebar box "KNOWLEDGE TABLES").
* **Saving.** Its "Save to Google Drive" keeps its own folder scheme (`BooksNetworksStrategySixS/<group>/<category>/...`,
  settings in API Settings > Google Data & Drive > Drive - Knowledge Saves); the business tabs save under the hub's
  Drive folder (default app folder now `AteraOperationsHub`).
* **Styles and scripts.** Its stylesheet is limited to its pages (`www/bns/bns.css`, generated from its global.css);
  its scripts are in `www/bns/js/`; one jsPDF (4.2.1) serves the whole hub.
* **Links between tabs** (e.g. Recommender > Generate) use the hub's navigation; the Library, review cards and decisions
  share the same BigQuery rows and local copy as the standalone app, so both can be used.

Tested here: the whole app loads (186 modules), every one of the 55 sections and all tabs open without errors in
headless Chromium, the Start Here links work, and the knowledge tabs' servers start when their section is opened.
BigQuery, Claude and Google Drive could not be reached from the build workspace (some packages were stand-ins), so the
first run with your keys is the real test.

---

# Business Operations Suite (the part it grew from)

# Business Operations Suite

A unified R Shiny app combining two previously separate module sets into one
grouped, registry-driven modular app:

- **Communications** (contact extraction, storage, AI messaging, email) - from
  the Business Contact Manager app.
- **Funding Programmes** (AI grant/incubator/accelerator/competition discovery)
  - from the reusable Funding Programmes suite package.

Both now share **one Claude API config** and **one BigQuery config**, grouped
under a single **API Settings** main tab.

## Sidebar structure (11 main tabs, 106 tabs)

Order: API Settings; **funding** (Funding Programmes, Project Application, Strategy Canvases); **people and time**
(Communications with Online Collaboration, Website Analytics, Events Scheduling with Travel Planning, Day Planner, Gantt to Tickets);
**Health Tracker** (Exercise + Diet); **Media Processing** (Audio Transcription, Visual Media, Receipt Processor).

In Health Tracker and Media Processing each sidebar item has a green shade (left bar, icon, light tint) that shows which
former group it came from: Exercise lime / Diet emerald; Audio mint / Visual Media yellow-green / Receipts deep green.
Set with `tone:` on a section in `modules/_module_registry.yml`, colours in `www/css/global.css` (`.bos-tone-*`).
The Receipt Processor is one sidebar item whose six tabs are horizontal tabs. Diet's "Review" item is labelled
"Diet Review" so it is not confused with "Workout Review".

- **API Settings** - Claude, BigQuery, OpenAI (Whisper + ChatGPT), Google Drive, Titan Calendar, Google Analytics,
  Analytics Charts Drive, Debug Console
- **Funding Programmes**
  - Find & Add: Find Programmes, Bulk Import, Add Entry
  - Review: Browse Data, Visualizations, Collaboration Sync, About
- **Project Application**
  - Application Sections: 1-3 Project Details, 9-13 Business Case, 14-17 Team & Impact
  - Diagrams: Diagram Generator, Claude Diagrams
- **Strategy Canvases**
  - Business Model Canvas: Generate, View Canvas
  - Disciplined Ent. Canvas: Generate, View Canvas
  - Disciplined Ent. Roadmap: Generate, View Roadmap
- **Communications**
  - Contacts: Process Contact, Explore Contacts, From CollaborationPlanning
  - Outreach: Customise Message, Send Email, SMTP Settings
  - Online Collaboration: Slack Connection, Channels
- **Website Analytics** (Atera Analytics GA4 dashboard)
  - Overview & Monitoring: Overview, Real-time, Trends & Forecast
  - Audience: Visitors, Acquisition
  - Content & Engagement: Page Performance, User Behaviour
  - Conversions & Actions: Contact Funnel, Website Events
  - Data Explorer
- **Events Scheduling**
  - Find & Save Events: Scan Events, Bulk Import
  - Calendar & Invites: Events to Calendar, Zoom Schedule, Send Invites (Titan)
  - Review: Browse Events, Visualizations, About
  - Travel Planning: Travel Itinerary Planner
- **Day Planner**
  - Plan the Day: Generate Schedule, Bulk Import, Add Entry
  - Day Preparation: Generate Prep Steps, Checklist
  - Commitments: Add, Browse, Trello Config
  - Review: Browse Data, Visualizations, About
- **Gantt to Tickets**
  - Tasks: Upload Gantt, Review & Edit, Submit to Boards
  - Contacts & Email: Manage Contacts, Email Notifications, Bulk Email
  - Settings: Trello & Jira, Email (SMTP)
- **Health Tracker**
  - Workouts *(exercise tone)*: Generate Workout, Bulk Import, Add Entry
  - Muscle Building *(exercise tone)*: Programme, Log Sets, Muscle Map, Progress
  - Workout Review *(exercise tone)*: Browse Data, Visualizations, About
  - Plan & Log *(diet tone)*: Generate Diet, Bulk Import, Add Entry
  - Diet Review *(diet tone)*: Browse Data, Visualizations, About
- **Media Processing**
  - Prepare Audio *(audio tone)*: Video Audio Extractor, Converter & Splitter
  - Transcribe & Summarise *(audio tone)*: Transcription, Summary
  - Analysis *(audio tone)*: Bulk Text Analysis, Analytics Dashboard
  - PDF Tools *(visual tone)*: Splitter, Merger, Text Extractor, Image to PDF
  - AI Images *(visual tone)*: Image Generation, Further Context
  - Receipt Processor *(receipts tone)*: Settings, PDF to JPG, Convert to PDF, Upload Receipts, View Processed Data, Categorize

## Website Analytics (Atera Analytics GA4 dashboard) - Nov 2026

The GA4 dashboard for www.atera-analytics.co.uk (version 5.0.1) is now the **Website Analytics** main tab, below
Communications. Its groups are the sidebar items and its pages the horizontal tabs, as listed above.

- **Runs unchanged, in its own environment** (`R/suite_ga.R`, same approach as the DPET tabs): its core files are in
  `R/ga/`, its pages in `modules/Website Analytics/` (registry entries with `suite: ga`). Its helpers (`card()`,
  `fmt_*()`, its Google Drive client ...) never replace this app's functions of the same name.
- **Connections are in API Settings**: *Google Analytics* (service-account key + Property ID 515710306, step-by-step
  connection check, quota, cache) and *Analytics Charts Drive* (shared drive for saved charts, folder scheme,
  catalogue). Its own Debug Console was not added: API Settings > Debug Console already shows its log.
- **Period / Compare bar, demo/live banner and "Save charts"** appear above the Website Analytics pages only
  (the bar is hidden on Real-time). Until a key is connected the pages show clearly labelled demo data.
- **Chart saving**: every chart has a Save button (HTML, PNG, SVG, PDF, GIF, JPEG, WebP, Plotly JSON, CSV) to Google
  Drive, a download, or both. Drive folders follow the sidebar: `<section>/<tab>/<chart>/`.
- **Keys** are remembered in `credentials/` next to `app.R` (as in the dashboard) - treat that folder like a password.
- Styles: `www/ga/ga.css` (the dashboard's styles, scoped to its pages); scripts `www/ga/export.js` + `www/ga/vendor/`.
- `tools/ga_drive_reader.R`: copy into another app to read the saved charts catalogue from Drive.
- No new packages (shiny, shinydashboard, plotly, DT, httr, jsonlite, yaml; gargle if present).

## Merge with DaysPlanningExerciseTravel (Nov 2026)

Events Scheduling, Day Planner, Travel Planning, Exercise Tracker, Diet Planner (36 tabs) and the Titan Calendar
sign-in come from DaysPlanningExerciseTravel (DPET). **Their code is unchanged**: the tab files are in
`modules/<group>/` as shipped, and DPET's helper files are in `R/dpet/` as shipped. The only edits are help texts
that named DPET's menus ("API Configuration >" is now "API Settings >", and "Contact Manager > Send Email" is now
"Events Scheduling > Send Invites (Titan)").

How it fits (`R/suite_dpet.R`):
- **Own helpers, no clashes.** Both apps have helpers with the same names but different code (`nav_layout`,
  `generic_export_box_ui`, `parse_programme_text`, the APIManager class ...). DPET's files are loaded into their
  own environment, so DPET tabs use DPET's versions and this app's tabs use this app's. Registry entries with
  `suite: dpet` mark the DPET tabs.
- **One set of API settings.** Each session has one DPET manager. It is connected through this app's API
  Settings with the same BigQuery service-account key, project and dataset (`atera-2.business_strategy`) and the
  same Claude key and model. If either changes there, DPET follows within about 1.5 seconds. DPET's own BigQuery,
  Claude, Google Drive and Debug tabs were not added (they would be duplicates). Titan Calendar is a new tab
  in API Settings.
- **BigQuery tables per tab group** (each tab checks its own tables the first time it is opened; results show
  in the sidebar TABLES box):

  | Group | Tables |
  |---|---|
  | Funding Programmes | funding_programmes |
  | Communications | business_contacts, contact_communications |
  | Gantt to Tickets | gantt_tasks |
  | Strategy Canvases | business_model_canvas, disciplined_entrepreneurship_canvas, disciplined_entrepreneurship_roadmap |
  | Events Scheduling | city_events |
  | Day Planner | day_scheduler, day_prep_steps, monthly_commitments |
  | Exercise Tracker | exercise_log, muscle_programmes, muscle_diagrams, muscle_set_log, muscle_targets |
  | Diet Planner | diet_log |
  | Online Collaboration, Travel, Audio, Visual Media, Receipts | none (Slack, Claude, OpenAI or local files) |

- **Other APIs per group.** Claude: Funding, Communications, Strategy Canvases, Project Application, Events,
  Day Planner, Travel, Exercise, Diet. OpenAI: Audio Transcription, Receipts, Visual Media, Diagram Generator.
  Titan (CalDAV + SMTP): Events to Calendar, Send Invites (Titan), and the Titan buttons. Slack: Online
  Collaboration. Trello / Jira: Gantt to Tickets, Day Planner > Commitments. Google Drive: every diagram tab.
- **Google Drive.** This app's tabs use the "Save diagram" bars (API Settings > Google Drive). The DPET tabs keep
  their own "Save Diagrams to Google Drive" box, which needs a service account and a shared folder. It connects
  with DPET's saved folder if there is one, or with the API Settings folder when Google Drive there is set to
  "service account". With a personal Google account sign-in, only the "Save diagram" bars save to Drive.
- **Scheduling, joined up.** With the Titan sign-in loaded, the visualisation tabs of Day Planner, Diet,
  Exercise and Events, and now also **Funding Programmes > Visualizations** (deadlines and application-open
  dates) and **Gantt to Tickets > Review & Edit** (one "Due" entry per task, on its end date), have two buttons:
  ".ics load to calendar" and "Load events into calendar". Both hand the events to Events Scheduling >
  Events to Calendar, which saves them to the Titan calendar. A Zoom screenshot in Zoom Schedule becomes an
  invitation in Send Invites (Titan).
- **Two Send Email tabs on purpose.** Communications > Send Email sends through SMTP Settings (contacts and
  outreach, with CC and calendar invitations). Events Scheduling > Send Invites (Titan) is DPET's own tab, which
  sends from the Titan mailbox and receives the Zoom and Events to Calendar invitations. Both stay as tested.
- **Slack**: `R/utils_slack.R` is now the original file again (httr2), because httr2 is loaded anyway.

Checks: `tools/merge_dpet_check.R` (21 checks: isolation, entry points, credentials passed over, tables
checked on first opening, Titan hand-off from Gantt, sidebar order).

## Merge with FundingGanttContactsCollaboration (Nov 2026)

That app holds four groups: Funding Programmes, Gantt to Tickets, Contact Manager, Online Collaboration.

- **Funding Programmes**: this app's version was kept. It already had everything that one has (time zones,
  .ics with reminders and application-open dates, Drive saving), plus the progress line and 300 s timeout in
  Find Programmes, Collaboration Sync and the configured-table About tab. Its Titan calendar buttons were not
  taken: they only work with an Events Scheduling > Events to Calendar tab, which neither app has.
- **Contact Manager** is the same group as **Communications** here (same five tabs), so it was not added
  twice. What it had in addition was merged into Communications > Send Email: a CC field and **calendar
  invitations** (an inline `text/calendar; method=REQUEST` part, so email apps show Yes / No / Maybe, plus the
  .ics attached). Sending still goes through `send_email_with_curl` to your SMTP server (Titan presets); no
  new mail package.
- **Gantt to Tickets** is the same group as here (different file names). Added from it: the task timeline
  .ics download and **Save Tasks to BigQuery** in Review & Edit, and the **Submission History** in Submit to
  Boards. Each save and each Trello/Jira submission appends rows to BigQuery `gantt_tasks` (same columns as
  that app, plus `time_zone`; an existing table from that app gets the column added). Tables unit: `gantt`.
- **Online Collaboration** (Slack Connection, Channels) was added as a new group. The bot token stays in server
  memory only. (`R/utils_slack.R` is the original file, using httr2.)
- Not taken: Titan CalDAV sign-in (`titan_auth`), Zoom invites and `mail_drafts` (they feed tabs this app does
  not have), and that app's own Drive export box (the "Save diagram" bars here already cover it).

Checks: `tools/merge_fgc_check.R` (19 checks: Gantt .ics, invitation email against a local SMTP server, Slack
layer against a mock, sidebar order).

## Architecture

```
app.R                     entry point (source global.R, shinyApp())
global.R                  libraries, module discovery, grouped-sidebar UI/server factories
R/
  api_manager.R            shared APIManager R6 class (Claude, BigQuery, SMTP,
                            funding taxonomy/parser helpers) + %||%/safe_sql_escape
  module_loader.R           ModuleLoader R6 class - reads the registry, sources files
  utils_gdrive.R            Google Drive v3 client (httr + openssl, no extra packages) + folder scheme
  utils_diagram_export.R    "Save diagram" bar: formats, Google Drive upload, zip download
www/css/global.css          one theme for the whole app
www/js/bos_diagram.js       takes the picture of a diagram in the browser (Plotly.toImage / html2canvas)
tools/                      checks: gdrive_check.R, diagram_formats_check.R, diagram_harness.R, r_e2e.js, fake_drive.py
modules/
  _module_registry.yml      groups (main tabs) + modules (subtabs), single source of truth
  API Settings/
    claude_config.R         <id>_ui() + <id>_server() in ONE file
    bq_config.R
  Communications/
    smtp_config.R
    process_contact.R
    explore_contacts.R
    customise_communication.R
    send_email.R
  Funding Programmes/
    generate_programme.R
    funding_bulk_import.R
    funding_add_single.R
    funding_browse.R
    funding_visualizations.R
    funding_about.R
```

Each module file defines exactly two functions named after its registry id:
`<id>_ui(id)` and `<id>_server(id, api_manager)`. No separate `ui.R`/`server.R`/
`manifest.yml` per module - `_module_registry.yml` holds the label/icon/order
metadata instead, and `ModuleLoader` sources the single file per module.

## Shared APIManager (R/api_manager.R)

One `APIManager$new()` instance is created per session in `global.R` and
passed into every module's server function, so all three suites see the same
live state:

- **Claude**: `claude_api_key`, `claude_model`, `call_claude(prompt, ...)`
- **BigQuery**: `bq_project_id`, `bq_dataset_id`, three table names
  (contacts / communications / funding), `bq_query()`, `bq_execute()`,
  `create_all_tables()`
- **SMTP**: connection state + `send_email()`
- **Cross-tab state**: `selected_contact`, `generated_message`, etc. as
  `reactiveVal`s, plus `state_trigger_contacts` / `state_trigger_funding` for
  cache invalidation - this is what lets Explore Contacts -> Customise
  Communication -> Send Email, and Find Programmes -> Bulk Import, hand off
  data across tabs.

## Project Application suite - integration notes

This group came from a separate "Complete_Modular_App_FINAL.zip" (a grant/proposal
builder with sections named after a UK CAM/AV-style application form: Project
Details, Business Case with 5 sections including "CAM Service", Team & Impact
with 4 sections). It shipped with its own `claude_config` module identical in
purpose to the one already in API Settings, so:

- **`claude_config` was NOT duplicated.** "Claude Diagrams" calls the exact
  same `api_manager$claude_authenticated` / `api_manager$call_claude()` that
  API Settings > Claude API Config already sets up - configure Claude once,
  it works everywhere in the app.
- **OpenAI was originally kept as its own subtab** (`OpenAI API Config`,
  renamed from the source's `api_config`) inside Project Application, since it
  was needed only by this group's ChatGPT-based generation buttons and
  Diagram Generator. **This later moved to API Settings** (renamed "ChatGPT
  API Config") once Visual Media was added and needed to reuse the same key -
  see "API Settings consolidation" below. The underlying
  `api_manager$openai_api_key`/`call_openai()` never changed, only which tab
  configures them.
- The source app's `call_openai()`/`call_claude()` had a different signature
  and return shape (plain string or `NULL`) than this app's `call_claude()`
  (throws on error, returns `list(text=, stop_reason=, truncated=)`). A
  matching `call_openai()` was added to `APIManager` with the *same* contract
  as `call_claude()`, and every generate-button handler in this group was
  rewritten (not just copy-pasted) to use `tryCatch(...)$text` accordingly.
- **Excel export stays local-file-based**, exactly as shipped: "Save to
  Excel" writes an `.xlsx` to a path on the server's filesystem via
  `openxlsx`, it does not trigger a browser download. That's fine for local/
  desktop use; on a hosted Shiny deployment the file lands on the server, not
  the visitor's computer - swap in a `downloadHandler` if you need the latter.
- Both diagram modules' "Upload Reference File" boxes had an unwired info
  output in the source app (the file was accepted but never read). A small
  `preview_uploaded_file()` helper now fills that in with basic file info;
  neither diagram generator actually sends the file's contents to the LLM
  (true vision analysis for Claude Diagrams would be a further feature, not
  present in the source code).

## Strategy Canvases suite - integration notes

This group came from a single monolithic `app.R` (`db_biz_mod_disc_ent_llm_canvas.zip`,
~3300 lines) covering a Business Model Canvas, a Disciplined Entrepreneurship
(DE) Canvas, and a 24-step DE Roadmap, each with its own "Generate with
Claude" + "view" pair of tabs, plus a Claude API Connection tab and a
BigQuery Authentication tab that were folded into API Settings per the usual
pattern (nothing new needed there - Claude auth is shared, and BigQuery Config
now also holds three more table names: BM Canvas, DE Canvas, DE Roadmap).

- **Shared taxonomy, ported as-is.** In the source app, the selection
  dropdowns for all three "view" tabs (Business Area / Project / Business
  Focus) are deliberately sourced from the **BM Canvas table only** - a
  single project identity ties its BM Canvas, DE Canvas and DE Roadmap
  together. This is preserved via `api_manager$bq_get_canvas_taxonomy()` and
  a shared `setup_canvas_selection_cascade()` helper used by all three view
  modules.
- **Inserts normalized to `bq_table_upload()`.** The source app used raw
  `INSERT INTO ... VALUES (...)` SQL with manual `gsub()` quote-escaping for
  DE Canvas and DE Roadmap (BM Canvas already used `bq_table_upload()`). All
  three now use `bq_table_upload()` with a data frame, for consistency with
  the rest of this app and to avoid manual SQL-escaping fragility.
- **DE Roadmap view was a non-functional stub in the source app** - "Load
  Data" only ever showed a placeholder notification; the 24 boxes always
  displayed the same static framework description regardless of selection
  (unlike BM Canvas view and DE Canvas view, which were fully wired to
  BigQuery). This version completes it: `de_roadmap_view.R` now genuinely
  queries and renders the 24 saved steps, using the same pattern as the
  other two view tabs.
- **Parsing made more robust for the 24-step Roadmap.** The source app
  matched each step by its exact title text via regex, which needed special-
  cased escaping for steps 22/23 (parentheses and quotes in their titles).
  This version matches by step *number* only (`[Step 7: ...]` → captures
  whatever follows "Step 7"), which is simpler and tolerates minor title
  wording drift from the LLM.

## Gantt to Tickets suite - integration notes

This group came from a self-contained modular app (`Modular_Gantt_to_PM_API_Dashboards.zip`)
that converts an uploaded Gantt-chart Excel file into Trello cards and/or
Jira issues, with email notifications and a small contact list. Unlike every
other group so far, it has **no BigQuery and no Claude API** - it uses
Trello's REST API, Jira's REST API, and its own SMTP settings (sent with curl through
`send_email_with_curl()`, the same sender as Communications; Titan / GoDaddy presets). There was nothing to fold into API Settings this time.

- **Its SMTP and contacts are deliberately kept separate from Communications',
  not merged.** Communications already has an "SMTP Configuration" tab and a
  BigQuery-backed contacts table; this suite has its own "Email Configuration"
  tab (curl-based like Communications, different config shape - provider dropdown, SSL
  checkbox) and its own contact list (Country/City/Organization/Full_Name/
  LinkedIn/Email/Phone/Date_Added, local-Excel-file-backed, not BigQuery).
  These are genuinely different tools with overlapping *names* but different
  schemas and storage - merging them would have silently changed behavior
  neither app asked for, so `APIManager` carries both side by side
  (`smtp_*`/`contacts_cache` for Communications vs. `gantt_smtp_config`/
  `gantt_contacts_data` for this suite) rather than sharing fields.
- **Local Excel-file contact storage preserved as-is**, same caveat as the
  Project Application suite's Excel export: the contacts file
  (`contacts_database.xlsx`) is written to the server's working directory,
  which is fine for local/desktop use but won't hand the file to a remote
  visitor's browser on a hosted deployment.
- New package dependencies for this group: `readxl`, `writexl`,
  `openssl`, `dplyr` (all added to `global.R`).

### A bug this integration surfaced (now fixed everywhere)

While validating this addition, a real defect was found in `R/api_manager.R`:
a trailing comma at the end of the `public = list(...)` block (left over from
an earlier edit) that would have made `APIManager$new()` fail immediately -
i.e. **the app would not have started at all**. `parse()` alone cannot catch
this class of bug (trailing commas in a `list()` call are only a runtime
error, not a syntax error), so this had slipped through every previous
"parse-check all files" pass. It's fixed now, and validation going forward
includes two extra checks specifically for this: (1) a static regex sweep of
every `.R` file for `,` immediately before a `)`, and (2) forcing full runtime
evaluation of `R/api_manager.R`'s class body by stubbing out `R6::R6Class`
with a function that actually evaluates its `public = list(...)` argument.
Both are clean across the whole app as of this delivery.

## Audio Transcription suite - integration notes

This group came from a self-contained modular app (`Modular_Audio_Text_LLM_V4.zip`):
video/audio in, Whisper transcription, ChatGPT summarization/analysis, an
analytics dashboard. Like Gantt to Tickets, it has no BigQuery/Claude, so it's
fully self-contained - its Whisper and ChatGPT keys are kept separate from
each other and from `api_manager$openai_api_key` (Project Application),
matching the source app's own design (it already kept Whisper and ChatGPT as
two distinct keys within itself).

- **Runs best locally/on-desktop, not as a typical hosted multi-user app.**
  The Video Audio Extractor and several save/output-directory pickers use
  `shinyFiles` (`shinyFilesButton`/`shinyDirButton`) for *native OS* file and
  folder browsing - this bypasses the browser upload entirely (why it can
  handle 500MB videos), but it means the Shiny process needs direct
  filesystem access on the machine it's running on. This is a different I/O
  model from every other suite in this app (which use browser-based
  `fileInput()`), carried over unchanged because rewriting it as browser
  uploads would cut the 500MB video-handling this suite was explicitly built
  around. `options(shiny.maxRequestSize = 500*1024^2)` was added app-wide in
  `global.R` to support this (was previously Shiny's 5MB default everywhere).
- **Video extraction runs in a background process** (`future`/`promises`,
  `multisession`) so it doesn't block the rest of the app while a large MP4
  is being chunked; falls back to synchronous (blocking) extraction if those
  packages aren't installed, exactly as the source app did.
- Three real bugs were found and fixed while porting (not just carried over):
  1. **Bulk Text Analysis called `api_manager$chatgpt_complete()`**, a method
     that doesn't exist anywhere in the source app's own `APIManager` (only
     `analyze_text()` does) - this button would have thrown "could not find
     function" at runtime. Now calls `analyze_text()` with the same
     system/user prompt split the source intended.
  2. **The Whisper retry loop had an infinite-loop bug**: its error handler
     updated `retry_count`/`last_error` with `<-` instead of `<<-`, which in R
     creates a local variable inside the handler's own closure rather than
     modifying the outer `while` loop's counter - so on a persistent network
     error it would retry forever at a fixed 1-second delay instead of
     stopping after 3 attempts. Fixed by moving the increment into the loop's
     own scope in `transcribe_audio()`.
  3. **The Analytics Dashboard wasn't reactive.** `api_manager$transcriptions`
     was a plain (non-reactive) data.frame; mutating an R6 field doesn't
     invalidate any Shiny reactive context, so new transcriptions wouldn't
     appear without restarting the session. Added `state_trigger_audio`
     (incremented by `add_transcription_record()`), the same pattern already
     used for contacts/funding/canvas caches elsewhere in this app.

## Receipt Processor suite - integration notes

This group came from `receipt-processor-modular.zip`: OpenAI Vision (`gpt-4o`)
extracts provider/amount/date/description from receipt photos, saves them
with descriptive filenames, logs everything to a local Excel file, and lets
you categorize and file-organize them afterward. Like the two suites above,
it's fully self-contained - `receipt_api_key` is kept separate from every
other OpenAI-flavored key in this app, matching the same reasoning throughout
(a user may want a distinct/restricted key per suite).

- **Local Excel storage, same caveat as elsewhere.** `receipt_data.xlsx` and
  the `receipts/` folder are written to the server's working directory - fine
  for local/desktop use, but on a hosted deployment the file lands on the
  server rather than the visitor's machine (the "View Processed Data" tab's
  Excel *download* button is a real browser download, though - only the
  underlying storage file itself is server-side).
- **Uses `get_folder_volumes()`**, a second, distinct folder-browsing helper
  from Audio Transcription's `get_volume_roots()` - this one additionally
  merges `shinyFiles::getVolumes()`'s auto-detected system volumes, matching
  the source app's own (slightly more thorough) implementation. Kept separate
  rather than forcing both suites onto one function.
- **Two more instances of the same `<-` vs `<<-` bug class** found and fixed:
  both `receipt_pdf_converter.R` and `receipt_to_pdf_converter.R` had error
  handlers doing `results_list[[i]] <- data.frame(...)` inside a `tryCatch`
  callback - in R this creates a local binding inside the handler's own
  closure rather than updating the enclosing loop's `results_list`, so a
  failed page/image conversion's error row was silently dropped instead of
  being recorded. Both fixed with `<<-`. (This is the same bug class as the
  Whisper retry-loop fix in Audio Transcription - worth knowing about if any
  future source app you bring in uses this same error-handler pattern.)

## Visual Media suite - integration notes

This group combines two separate source uploads:

1. A DALL-E image-generation app (`GenAI_Image_Generator_Text_Modular.zip`) -
   Image Generation (DALL-E 3/2, with dimension/aspect-ratio calculator and
   multi-format download) + Further Context (ChatGPT text rewriting).
2. A monolithic, non-modular "PDF Manager" `app.R` (uploaded directly, not a
   zip) - PDF Splitter, PDF Merger, Text Extractor, and Image to PDF. This one
   has **zero API/AI involvement** - pure local file processing via `qpdf`,
   `pdftools`, and `magick`. Confirmed by grep before porting: no `httr`,
   `api_key`, or provider-name matches anywhere in the source file.

### API Settings consolidation

Per explicit request, this addition also **relocated** the OpenAI config tab:
`Project Application > OpenAI API Config` moved into `API Settings`, renamed
"ChatGPT API Config" - API Settings is now Claude + ChatGPT + BigQuery
together. The underlying `api_manager$openai_api_key`/`openai_model`/
`call_openai()` fields are unchanged, so every suite that already depended on
them (Project Application's generation buttons + Diagram Generator) keeps
working exactly as before; only the tab's location and label changed. All
"configure your key" error messages pointing at the old location were updated
to the new one. Visual Media's Image Generation and Further Context reuse
this same shared key - **no separate DALL-E API key or settings tab** was
added, unlike every prior suite (Gantt to Tickets, Audio Transcription,
Receipt Processor), which each got their own explicitly-separate key. This is
intentional: those suites' source apps used genuinely different-shaped
credentials or the user asked for isolation; here the user asked for the
opposite - one shared "Claude + ChatGPT" hub in API Settings.

### Other notes

- **Converted from a non-modular monolith.** The PDF Manager's `app.R` used
  bare (non-namespaced) input IDs like `input$input_pdf` directly in
  `server()`/`ui()` - the same style as the very first app in this project's
  history. All four tabs were rebuilt as proper `NS()`-wrapped modules.
- **The Image to PDF tab's file-timestamp capture required care with
  namespacing.** The source used a bare JS selector (`#img_files`) and a bare
  `Shiny.setInputValue()` call to read each file's original last-modified
  time (not exposed by `fileInput()` by default, but useful for
  auto-ordering screenshots oldest-first). Inside a Shiny module the actual
  DOM id is namespace-prefixed, so this script is now built with `ns(...)`
  at UI-render time so it targets the correct namespaced element and posts to
  the correct namespaced input.
- **Upload size limit removed app-wide.** The PDF Manager's source explicitly
  disabled Shiny's upload cap (`shiny.maxRequestSize = -1`) to handle large
  PDFs/image sets. This supersedes Audio Transcription's earlier 500MB
  setting - the app now has no upload size limit at all.
- **New package dependency:** `qpdf` (PDF split/merge). `magick`, `pdftools`,
  `fs`, and `shinyFiles` were already present from earlier suites.
- **The Image Generation -> Further Context handoff** uses
  `api_manager$pending_prompt_visual_media` (a `reactiveVal`, cleared after
  being read), replacing the source app's `session$userData$transferred_text`
  mechanism - consistent with the handoff pattern already used elsewhere in
  this app (e.g. Find Programmes -> Bulk Import).

## Notable design decisions / assumptions made

1. **LLM provider unified on Claude.** The original Business Contact Manager
   used OpenAI; Process Contact and Customise Communication were rewritten to
   call `api_manager$call_claude()` instead, since Funding Programmes requires
   Claude and you asked for one shared LLM config.
2. **Process Contact was placed under Communications** alongside the four
   tabs you named (SMTP, Explore Contacts, Customise Communication, Send
   Email), since it's the entry point that produces the contacts those other
   tabs work with. Move or drop it by editing `_module_registry.yml` if you'd
   rather it live elsewhere.
3. **BigQuery project/dataset defaults** (`atera-2` / `business_strategy`)
   match both source apps, so all three tables live side by side with no
   config changes needed out of the box.
4. **Contact update/delete** write to the in-memory cache immediately (so the
   UI reflects the change instantly) and best-effort attempt a BigQuery DML
   `UPDATE`/`DELETE`, which is swallowed if the row is still in BigQuery's
   streaming buffer (rows are un-editable via DML for up to ~90 min after a
   streaming insert - a BigQuery platform limitation, not a bug here).

## Funding Programmes: exchange with CollaborationPlanning (Google Drive)

**Funding Programmes > Review > Collaboration Sync** (`modules/Funding Programmes/funding_collab_sync.R`,
`R/utils_collab_sync.R`) exchanges programmes with the CollaborationPlanning app (v0.8.0) through **its** Drive folder,
in its own formats, so neither app needs the other to change:

| Direction | What | Where in its folder |
|---|---|---|
| CollaborationPlanning -> BigQuery | its programmes list (the latest daily backup) | `Backups/<YYYY-MM-DD>/programmes.csv` |
| CollaborationPlanning -> BigQuery | programmes in its Claude analyses (rows of tables with a programme column, or the analysis's own programme) | `<Country>/<Category>/<Topic>/<programme>__<id>.json` |
| this app -> CollaborationPlanning | our programmes, one analysis each (`bos_<id>`, a Field/Value table, classification Country > Category > Topic > Programme) | same place and format; there: Analysis library > **Read from Drive** |

- **Reach the folder** (API Settings > Google Drive > *CollaborationPlanning folder*): *Google Drive API* with a
  service account that is a member of its Shared Drive (the same key as CollaborationPlanning, or the keys-folder key),
  or *a folder on this computer* synced by Google Drive for desktop. Saved in `bos_config.json` under `"collaboration_planning"`.
- **Import:** *Read from Drive* shows a preview: **New**, **Repeated** (same programme name and funder/sponsor already in
  `funding_programmes`, or earlier in the list) and **Already imported** (that very record was loaded before).
  *Load into BigQuery* loads New and Repeated rows; repeated ones carry `repeated = TRUE` and are highlighted in amber in
  Browse Data (which also gets a *Show* filter). Columns added to `funding_programmes` (once, like `time_zone`):
  `source` (`CollaborationPlanning backup` / `CollaborationPlanning analysis`), `source_ref` (its programme or analysis id)
  and `repeated`. Its columns are mapped: `closes_date`/`deadline_text` -> `deadline`, `opens_date` -> `start_date_for_applying`,
  `funder` + `key_sponsors` -> `key_sponsors`, `amount_text` or `min_gbp`-`max_gbp` (+ funding rate) -> `amount_of_money`,
  `summary` + `conditions` -> `conditions`, `themes` -> `areas_of_application`, `recommendations`, `verified_urls` + `source_url`.
  Its dates have no zone; they are loaded as Europe/London (that app works in UK time). Example rows are skipped.
- **Share:** programmes added in this app (or all), optionally by country/category. Re-sharing updates the same file
  (and moves it when the classification changed). Our own shared analyses are never imported back.
- Checks: `tools/collab_sync_check.R` (48 checks, local folder and Drive API, against CollaborationPlanning's **own**
  `R/drive.R`, `R/analysis.R`, `R/programmes.R`: its code writes what we read, and reads what we write) and
  `tools/collab_sync_server_check.R` (8 checks of the tab: Read, Load, Share).

## CollaborationPlanning: full compatibility (tables, Drive, contacts, Trello) - Nov 2026

CollaborationPlanning (v0.8.0) is the app other people use to explore funding and collaboration. On top of the Drive
exchange above, this app now reads **and writes** its tables and shares its Drive areas:

| Area | CollaborationPlanning | This app |
|---|---|---|
| Programmes list (`cp_programmes`, + its Google Sheet) | Discover | **Collaboration Sync**: read (import into `funding_programmes`, repeats marked) and write (add our programmes; funder + name already there are skipped by its own `add_programmes`) |
| Analyses (`cp_analyses`, + Sheet) | Suggestions > Analysis library | read programmes from them; write ours as `bos_<id>` analyses (shown there at once; newest version wins; visible to the *share with* emails by its own access rule) |
| Drive `<Country>/<Category>/<Topic>/` | its analysis files | analysis files as before **plus** funding outputs: "Save to Google Drive" on Funding > Visualizations also copies the files there, and Browse Data > *To CollaborationPlanning folder* writes one CSV per country + category. Names never contain `__` and are never `.json`, so its reader does not take them for analyses |
| Drive `Backups/<date>/` | daily copy of every table | read (programmes) |
| People (`cp_people`) and messages (`cp_messages`) | Team up > Collaborators, Outreach, Inbox | **Communications > Contacts > From CollaborationPlanning**: import into `business_contacts` (`cp_<person_id>`) and `contact_communications` (`cp_<message_id>`); same email or same name + organisation = **Repeated** (`repeated = TRUE`, amber in Explore Contacts); messages are linked to our own contact when the email matches. Nothing is written back (our contacts stay private) |
| Trello board | Deliver > Trello board: one card per task, updated by card id | **Gantt > Submit to Boards** now updates its cards on resubmit (found by id, or by name on the board) instead of adding duplicates, sets the due date, and *Read status back* takes Done / In Progress / Blocked from the list. Cards CollaborationPlanning made (its "From Collaboration Planning task" mark) are never touched, so both apps can use the same board |
| Email | its own SMTP settings (Titan) | unchanged: both send through Titan with their own settings; no conflict |

How the tables are reached (`R/suite_cp.R`): CollaborationPlanning's own storage files are in `R/collab_planning/`
**unchanged** (config, utils, google_sheets, bigquery, store, programmes, analysis, collab) and run in their own
environment, so every read and write follows its rules (columns, ids, latest-version-wins, change log). BigQuery uses this
app's connection (same project; dataset and prefix as there, default `business_strategy` / `cp_`); its Google Sheet, when
it has one, is opened with the CollaborationPlanning service-account key. **If it uses a Sheet, give its id** in
API Settings > Google Drive > CollaborationPlanning: it reads from the Sheet, so rows written only to BigQuery would not
show there. *Test its tables* checks the connection.

Checks: `tools/cp_tables_check.R` (28: its own storage code on an in-memory BigQuery and Sheet - reads, writes, duplicate
rules, visibility, change log, people/messages, folder outputs ignored by its own Drive reader), `tools/trello_check.R`
(6, against `tools/fake_trello.py`), `tools/collab_sync_server_check.R` (8).

## Funding Programmes: time zones and calendars

Brought over from DaysPlanningFundingTravel (it writes the same `funding_programmes` table) and taken further:

- **Time zones** (`R/utils_timezone.R`): Find Programmes, Add Single Entry and Bulk Import have a 30-zone dropdown that
  starts on this computer's zone. Claude is told to write every date and time in it; generated text starts with a
  `[time_zone]: <zone>` line (kept through editing and Copy to Bulk Import); each programme is saved with a
  `time_zone` column, added to older tables automatically (`APIManager$bq_ensure_time_zone_column`, once per
  connection, together with `source`, `source_ref` and `repeated`; if the account may not alter the table but the column exists, saving still works). Rows saved
  before this have no zone and are read as `America/Mexico_City` - the same rule as DaysPlanningFundingTravel.
- **Calendar (.ics)** (`R/utils_ics.R`): Visualizations ("Save These Programmes" > Add to Calendar) and Browse Data
  (Calendar button) export deadlines - timed when the deadline has a time, all-day otherwise - and, optionally,
  application-open dates, in each programme's saved zone, with reminders 7 days and 1 day before (1 hour before
  timed deadlines). Re-importing updates entries instead of duplicating them. Browse Data uses this engine too
  (DaysPlanningFundingTravel's Browse still uses the older exporter in `R/utils_calendar_export.R`).
- Kept from this app: the Save diagram bars (Google Drive), Find Programmes' live progress text and longer Claude
  timeout, and the About tab showing the configured table.
- Not brought over: the Titan calendar buttons. They hand events to DaysPlanningFundingTravel's Events to Calendar
  tab and Titan sign-in (a CalDAV calendar suite of about 1,700 lines), which this app does not have.

Check: `Rscript tools/funding_tz_ics_check.R` (18 checks: parser + header, prompt, calendar events, reminders, UTC
conversion, default zone).

## Saving diagrams to Google Drive

Every tab that shows a diagram has a **Save diagram** bar under it: tick the formats, then **Save to Google
Drive** or **Download (zip)** (the zip holds the same folder layout).

| Group | Tab | Diagram(s) |
|---|---|---|
| Funding Programmes | Visualizations | Overview tiles, Programmes by Category (plotly) |
| Project Application | Diagram Generator, Claude Diagrams | the generated SVG / HTML / Mermaid diagram |
| Strategy Canvases | View Canvas (BM and DE), View Roadmap | the whole canvas (the template when nothing is loaded) |
| Audio Transcription | Analytics Dashboard | Word Count Distribution, Processing Time (plotly) |

Formats: **HTML** (the interactive plotly chart, the generated diagram's own page, or for canvases a page with
the picture and the box texts), **PDF** (one A4 page), **PNG**, **JPG**, **GIF**, **TIFF**, **SVG** (the real
vector SVG for SVG diagrams, else the picture inside an SVG), **CSV** (the numbers or box texts) and **Source**
(Mermaid `.mmd`). The picture is taken in the browser (`www/js/bos_diagram.js`: `Plotly.toImage` for charts,
html2canvas from the jsdelivr CDN for everything else) and converted with magick.

Folder scheme on Drive; every missing folder is created on the first save and reused afterwards; files are never
overwritten (the time is in the name):

```
<root folder>/BusinessOpsSuite/<Group>/<Section>/<Tab>/<YYYY>/<YYYY-MM>/[<format>/]<tab_id>_<diagram>_<YYYYMMDD_HHMMSS>.<ext>
<root folder>/BusinessOpsSuite/_manifest.csv   one row per file (time, group, section, tab, tab_id, diagram, format, name, folder, file id, link, size, type, note)
<root folder>/BusinessOpsSuite/_README.txt     this scheme, for whoever opens the folder
```

Group / Section / Tab are the sidebar names from `_module_registry.yml`, e.g.
`Strategy Canvases/Business Model Canvas/View Canvas/2026/2026-11/bm_canvas_view_business_model_canvas_..._20261122_130555.pdf`.
The Android app uses the same names and scheme, so both can share one Drive folder and one manifest.
Each file also carries `appProperties` (`bos_group`, `bos_section`, `bos_tab`, `bos_tab_id`, `bos_diagram`,
`bos_format`, `bos_created_utc`). Reading them from another Shiny app:

```r
library(googledrive)
m <- read.csv(text = drive_read_string(drive_get("BusinessOpsSuite/_manifest.csv")))
canvases <- drive_find(q = "appProperties has { key='bos_tab_id' and value='bm_canvas_view' }")
drive_download(as_id(tail(m$file_id, 1)), path = "latest.html", overwrite = TRUE)
```

**API Settings > Google Drive** (`modules/API Settings/gdrive_config.R`). Settings are stored in the keys folder
as the `"google_drive"` section of `bos_config.json` (the other sections are kept; the Android app reads the same file).

- *Google account*: create an OAuth client of type **TVs and Limited Input devices** (Drive API enabled), enter
  its ID and secret, press *Sign in with Google* and enter the code shown at google.com/device. This sign-in uses
  the `drive.file` scope, so leave *Root folder* empty (the app folder is made in My Drive) or use a folder the app
  made; to write into an existing folder, paste a refresh token with the full `drive` scope.
- *Service account*: the BigQuery key from the keys folder, or another JSON key. Service accounts have no Drive
  storage: the root folder must be in a Shared Drive with the service account as Content manager (or use *Act as
  user* with Workspace domain-wide delegation).
- *Test connection* signs in, checks the folder and creates the app folder + `_README.txt`; *Test upload* writes
  and deletes a small file. The tab also lists the files uploaded in this session.

Checks (run from the app folder; `fake_drive.py` is a stand-in for Google's servers):

```
python3 tools/fake_drive.py 8899 &
Rscript tools/gdrive_check.R 8899 path/to/service_account.json   # 39 checks: sign-in, folders, uploads, manifest, retries, errors
Rscript tools/diagram_formats_check.R                              # 18 checks: every format, read back with magick / pdftools
```

`tools/diagram_harness.R` + `tools/r_e2e.js` (Playwright) drive the real app and the harness in Chromium against the
fake server: plotly, SVG, Mermaid, HTML-in-iframe and canvas captures, zip download, the Google Drive tab and the
device sign-in (15 checks).

## Running

```r
shiny::runApp("BusinessOperationsSuite")
```

Required packages: shiny, shinydashboard, shinyjs, shinyWidgets, httr, curl,
jsonlite, DT, plotly, pdftools, readtext, uuid, bigrquery, DBI, glue,
base64enc, R6, yaml, openxlsx, stringr, readxl, writexl, openssl,
dplyr, av, fs, shinyFiles, magick, qpdf, and for the DaysPlanningExerciseTravel tabs purrr, tidyr, httr2, gargle,
xml2, png (the same packages that app uses); email is sent with the `curl` command-line tool (built into
Windows 10/11, macOS and most Linux) - blastula is no longer needed (Google Drive saving adds none: it uses httr, openssl, jsonlite, magick
and zip, which openxlsx already installs). Optional (recommended): future,
promises (async video extraction - falls back to synchronous processing
without them).
