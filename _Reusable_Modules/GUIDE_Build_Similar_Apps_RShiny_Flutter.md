# Guide: building an R Shiny desktop app and its Flutter Android twin (Atera Operations Hub method)

**Give this whole file to a new Claude chat before it writes any code.** It explains how the owner's apps are designed,
built, tested and delivered, so that a new app of the same kind (a menu of many tools over cloud data and AI, on a
Windows PC and on Android phones / tablets) can be built the same way, with the same quality, and without repeating the
mistakes already made.

It is based on the **Atera Operations Hub** as of 14 Dec 2026:
- R Shiny app **1.4.5**: `app.R` + `global.R` + `R/` + `modules/` + `www/`.
- Flutter Android app **1.4.11+18**: launcher label "Atera Hub", id `uk.co.ateraanalytics.atera_operations_hub`.
- About 210 tabs in 11 main groups + Start Here, in both apps.

It replaces nothing: the older project guides `GUIDE_Flutter_Apps_Note20.md` (phone, PC toolchain, building and
installing, Kotlin, Geo Camera) and `GUIDE_Shiny_to_Flutter_Android.md` (porting R dependencies) still hold. Where they
disagree with this file, **this file wins** (it is newer).

---

## Contents

1. The owner's rules (read first, follow always)
2. The owner's machines, folders and key files
3. The shape of the app (both platforms)
4. The R Shiny app: blueprint, file by file
5. The Flutter Android app: blueprint, file by file
6. Shared subsystems that must behave the same on both
   - 6.1 Navigation registry, Start Here, Search
   - 6.2 Keys and connections
   - 6.3 BigQuery: tables, lazy loading, schema changes, Parse & Preview
   - 6.4 Claude: no length limit, continuation, model ids
   - 6.5 THE SAVE SYSTEM (formats, folders, file names, overwrite, quality, look bar, footer)
   - 6.6 Google Drive (sign-in, scopes, folder rules, never duplicate folders)
   - 6.7 Colour palettes (live recolouring, WCAG contrast)
   - 6.8 Big visual boxes (three-finger scroll, 90 % button)
   - 6.9 Email (SMTP and Titan, attachments, big files as Drive links)
   - 6.10 LinkedIn company page posts
   - 6.11 Diagram rules: Sankey labels, trees, canvases, cascading drop-downs
7. Testing without a phone, without the owner's PC and without the internet
8. Pitfalls already met (R, Dart / Flutter, Kotlin, JavaScript, Google APIs)
9. How to work with the owner (communication, notes, delivery)
10. Release checklist
11. The corrections log: what went wrong and the rule that came out of it
12. Starting a NEW similar app from scratch: step by step

---

## 1. The owner's rules (read first, follow always)

These are hard rules. Most of them exist because breaking them once upset the owner.

**Working style**
- **Do not build until told to.** When the owner is reviewing ("we keep reviewing the rest of the app before you build
  code"), only take notes and confirm in text. Build only after "build", "proceed", "update the app" or similar.
- **Do not change what was not asked.** Edit surgically. **Never rewrite tested code.** Never invent features, folders,
  labels or behaviour the owner did not ask for. When in doubt, ask one short question, or do the minimum and say so.
- **Keep both apps in step.** A feature added to one goes into the other (same tab names, same file formats, same
  defaults, same folder rules), unless it only makes sense on one platform (App Lock, home-screen widget, share-into-app).
  When the owner names only one app ("update the flutter app"), do that one, then say clearly what the other still
  needs, and note it.
- **Keep taking notes in the Claude project.** The running notes file is `claude/PENDING_FIXES_Dec2026.md`. Every
  request goes in as soon as it is understood ("NOTED, NOT built yet"), and is marked "DELIVERED <date> in <app>
  <version>" when done, with what was and was not tested.
- **Be honest.** In replies and in the README: what was built, what was tested and how, and what was NOT tested (on the
  phone, with real services, on Windows). Never claim a device test that did not happen.

**Look and naming**
- Teal theme: `#002C3C` (dark header), `#008A82` (primary), `#00A39A` (accent). Material 3, dark mode supported.
- Package org `uk.co.ateraanalytics`; app id `uk.co.ateraanalytics.<project_name>`. A new app = a new project name.
- **API / connection tabs always go in the main "API Settings" group.**
- Data markers stored in tables are never renamed, even when display names change.

**Files, folders and saving (strict)**
- **Save folders follow the drop-down menus**: `<Group>/<Section>/<choice 1>/<choice 2>/...` one folder per drop-down
  level. **A tab name ("View Canvas", "Visualise", "Visualizations") is NEVER a folder.** No invented folders
  ("general", "all-cities", "current-trip", "Template").
- **Never create a second folder with the same name** (on any device, through any route). Only FILES may get " (1)",
  " (2)", and only when the user chose not to overwrite.
- The Save bar has an **"Overwrite a file of the same name"** tick box, **ticked by default**.

**Security**
- Keys live in the keys folder (`SecA/_q_api`) and are **never** in an APK, zip or repository.
- Never ship `.jks`, `key.properties`, `gd_cred.txt`, `linkedin_cred.txt`, `ap_claude_1_line.txt` or any other real
  credential file. Only `*_EXAMPLE.txt` templates may ship.

**Delivery**
- Zip names are fixed: **`AteraOperationsHub_Android_Flutter.zip`** and **`AteraOperationsHub_R.zip`**. The owner was
  angry when a different name was used.
- `pubspec.yaml` (Flutter) or `app.R` (Shiny) at the zip root, no wrapper folder. Exclude `.dart_tool/`, `build/`,
  `test_tmp`, `tool/_*` scratch files.
- **One command per code block** (Windows CMD runs only the first line of a multi-line paste).
- Bump the version every delivery (Flutter `version: x.y.z+build` in `pubspec.yaml` and `appVersion` in
  `lib/core/version.dart`, same value; R `APP_VERSION` in `R/app_extras.R`) and add a "What's new" entry.

---

## 2. The owner's machines, folders and key files

| | |
|---|---|
| PC | Windows 11. Flutter stable in `C:\dev\flutter`, Android Studio, Android SDK in `C:\Users\jfz00\AppData\Local\Android\Sdk` (NDK 28.2.13676358 installed). R + RStudio for the Shiny app. Project folder of the phone app: `C:\dev\AteraOperationsHub_Android_Flutter`. |
| Phone | Samsung Galaxy Note 20 Ultra 5G, Android 13, ~412 dp wide in portrait (layouts must stack to one column). Also an Android mobile used for testing. |
| Tablet | Samsung tablet (most first tests happen there). |
| Keys folder | Phone / tablet: Internal storage ▸ `SecA/_q_api` (or `SecA`). PC: `C:\111_SecA\_q_api`. |
| Google Drive | Personal (free) account. Mirrored on the PC by Google Drive for desktop as `G:\My Drive\AteraHub\...`. The phone's save folder is often a folder ON Google Drive picked with Android's folder picker ("Google Drive: AteraHub"). |

**Key files in the keys folder** (read at every start; never copied into the app):

| File | What | Format |
|---|---|---|
| `<service account>.json` | BigQuery, GA4, Cloud APIs | Google service-account JSON |
| `ap_claude_1_line.txt` | Claude API key | one line |
| `ap_openai_1_line.txt` | OpenAI key (Whisper, images) | one line |
| `authenticateT.R` | Titan mail / calendar login | R file read as text (user, password) |
| `slack_token.txt` | Slack | one line |
| `gd_cred.txt` | Google Drive sign-in for a FREE Google account | `name=value` lines, see below |
| `linkedin_cred.txt` | LinkedIn company page posting | `name=value` lines, see below |
| `logo_atera.png` (optional) | replaces the built-in footer logo (phone) | PNG |

`gd_cred.txt` (ship only `gd_cred_EXAMPLE.txt`):
```
# One value per line: name=value. Lines starting with # are ignored.
# client_id / client_secret: Google Cloud > APIs & Services > Credentials > OAuth client ID
#   of type "TVs and Limited Input devices".
# refresh_token: leave empty - the app fills it after "Sign in with Google".
client_id=
client_secret=
refresh_token=
# Optional: account_email=   root_folder=<folder id or link>   app_folder=AteraOperationsHub
```

`linkedin_cred.txt` (ship only `linkedin_cred_EXAMPLE.txt`):
```
access_token=AQV...            # LinkedIn Developer Portal > app > Auth > OAuth 2.0 tools, scopes
                               # w_organization_social + r_organization_social, signed in as a PAGE ADMIN (60 days)
organization_id=12345678       # the number in linkedin.com/company/12345678/admin/
page_name=Atera Analytics Ltd
client_id=                     # optional: token check (introspect) and automatic renewal
client_secret=
refresh_token=
api_version=                   # optional LinkedIn-Version YYYYMM; empty = two months ago
```
Both files: plain text, UTF-8, no quotes. The app has buttons "Create <file>" (writes the template), "Read again",
"Check the token".

---

## 3. The shape of the app (both platforms)

```
Start Here (map of the app, built from the registry) · Today
├── API Settings          (every key / connection tab, always here)
├── Cloud & Data          (GCP resources, costs, security, Ask Your Data, automation)
├── Funding & Projects    (funding programmes, application drafting, Gantt -> Trello / Jira, contacts, email)
├── Strategy & Analysis   (Business Model Canvas, DE Canvas, DE Roadmap, Strategic Analysis, Six Sigma)
├── Knowledge & Library   (Library, Book Summaries, Comparison (Flex) Tables, Mind Maps, Knowledge Graphs, Sankey)
├── Technical Designs     (architectures, algorithms, social dynamics, design library / editor / compare, studios)
├── Communications & Web  (contacts, outreach: Customise Message / Send Email / LinkedIn Post / SMTP, Slack, GA4 website)
├── Plans & Calendar      (day planner, events, Titan calendar & invites, travel)
├── Health Tracker        (workouts, muscle programme, diet)
├── Media Processing      (audio, transcription, PDF tools, AI images, receipts)
└── AV Development        (EV routes, simulation scenarios)
```

- **Group > Section > Tab.** A section is one sidebar / drawer entry; its tools are horizontal tabs inside the page.
  Tab titles are short and repeat between sections ("Generate", "Browse", "Visualise", "View Canvas") — which is
  exactly why tab names must never be folder names.
- Each section has a one-line `blurb` and a colour `tone` (the former app it came from).
- Data: Google BigQuery project `atera-2` (dataset `business_strategy` for business tabs, `Wonderfulp_March` for the
  Knowledge Suite, `EVs_Infrastructure` for AV), Google Drive, GA4, Trello / Jira, Slack, Titan mail + CalDAV, LinkedIn.
- AI: Claude (Anthropic Messages API) for all generation; OpenAI for Whisper and images.

---

## 4. The R Shiny app: blueprint, file by file

```
app.R                         # 10 lines: source("global.R"); shinyApp(ui, server)
global.R                      # libraries, sources every R/ file in order, builds ui + server
R/
  api_manager.R               # R6 APIManager: keys, BigQuery (bigrquery), state triggers, bq units, canvas taxonomy,
                              #   setup_canvas_selection_cascade(..., kind=)
  module_loader.R             # reads modules/_module_registry.yml, sources modules, builds the grouped sidebar
  utils_nav.R                 # sidebar from the registry, nav_goto(), Start Here, search
  app_extras.R                # APP_VERSION, WHATS_NEW, search, recent tabs, Today
  session_log.R, live_log.R   # one log file per run; live console
  utils_local_creds.R         # keys folder (cred_dir()), reading key files
  utils_std_save.R            # THE SAVE SYSTEM: look bar, save bars, std_build_files, std_deliver (folder/Drive/zip)
  utils_save_formats.R        # paged PDF (grDevices::pdf + rasterImage), PPTX, Word, Excel, Markdown, HTML table
  utils_diagram_export.R      # diagram_save_ui/server for hub diagrams (captures in the browser, builds in R)
  utils_gdrive.R              # Drive v3 REST client (gd_placement, gd_folders, gd_free_name, GDrive R6)
  utils_upload_gate.R         # Parse & Preview before every BigQuery upload
  utils_linkedin.R            # LinkedIn Posts / Images / Documents API
  utils_gcp.R, utils_slack.R, utils_ics.R, utils_timezone.R, utils_av.R, utils_bq_backup.R ...
  suite_bns.R                 # loads the Knowledge Suite (R/bns/*) into its OWN environment (BNS_ENV)
  suite_dpet.R, suite_ga.R, suite_cp.R   # other joined apps, each in its own environment
  bns/ dpet/ ga/ collab_planning/        # the joined apps' helper files, unchanged
modules/
  _module_registry.yml        # THE MENU: groups > sections > modules (single source of truth)
  <Folder>/<module_id>.R      # one file per tab: <id>_ui(id) and <id>_server(id, api_manager)
  Knowledge Suite/<group>/... # Knowledge Suite tabs (suite: bns)
www/
  css/global.css              # read ONCE at start-up into the page (restart the app to see CSS changes)
  js/bos_save.js              # whole-visual capture, look bar, footer PNG, roadmap loops, quality
  js/bos_diagram.js           # capture handler for hub diagrams (Shiny custom message "bos-capture")
  js/palette.js               # palette engine (SAME FILE as the phone app's assets/web/palette.js)
  js/bos_visualbox.js         # three-finger page scroll + 90 % narrow button
  brand_logo_atera.png, fonts/DancingScript.ttf
```

**The registry** (`modules/_module_registry.yml`):
```yaml
groups:
  - id: comms
    label: "Communications & Web"
    icon: "envelope"
    blurb: "Contacts, outreach, Slack and the website."
    modules: [customise_communication, send_email, linkedin_post, smtp_config, ...]
    sections:
      - id: sec_comm_outreach
        label: "Outreach"
        icon: "paper-plane"
        tone: comms
        blurb: "Write personalised messages with Claude and send them ...; post to the company LinkedIn page."
        modules: [customise_communication, send_email, linkedin_post, smtp_config]
        tab_labels: {customise_communication: "Customise Message", send_email: "Send Email",
                     linkedin_post: "LinkedIn Post", smtp_config: "SMTP Settings"}
modules:
  linkedin_post:
    enabled: true
    label: "LinkedIn Post"
    icon: "linkedin"
    folder: "Communications"      # modules/Communications/linkedin_post.R
    file: "linkedin_post"
    # optional: bq_unit: funding   suite: bns|dpet|ga
```
A new tab = a module file + an entry in `modules:` + its id in the group's `modules:` + the section's `modules:` +
`tab_labels:`. If the registry lists a module whose file is missing, the app warns and skips it — create the file in
the same step.

**Module contract**
```r
linkedin_post_ui <- function(id) { ns <- NS(id); tagList(fluidRow(box(...))) }
linkedin_post_server <- function(id, api_manager) moduleServer(id, function(input, output, session) { ... })
```
The loader fetches `<id>_server` from `.GlobalEnv`. Joined apps (`suite:`) are sourced into their own environment and
only `<id>_ui` / `<id>_server` are exported, so their helpers never clash with the hub's.

**Lazy BigQuery**: a module's `bq_unit` names the tables it reads; they are checked and read the first time that tab
is shown, once per session.

**Joined apps**: `sys.source(file, envir = BNS_ENV)` for each helper in the app's own order; grep first for code that
looks things up in `.GlobalEnv`; scope its CSS (`.bns-scope`). Load duplicated browser libraries once.

**R test harness** (in the workspace — see section 7): a Python stand-in BigQuery on port 8899 and a launcher that
points bigrquery at it:
```r
suppressMessages(library(bigrquery)); ns <- asNamespace("bigrquery"); pe <- as.environment("package:bigrquery")
ov <- function(n, v) { unlockBinding(n, ns); assign(n, v, envir = ns)
  if (exists(n, envir = pe, inherits = FALSE)) { unlockBinding(n, pe); assign(n, v, envir = pe) } }
ov("base_url", "http://127.0.0.1:8899/bigquery/v2/"); ov("upload_url", "http://127.0.0.1:8899/upload/bigquery/v2/")
ov("bq_token", function() httr::add_headers(Authorization = "Bearer t")); ov("bq_auth", function(...) invisible(TRUE))
Sys.setenv(LAT_CRED_DIR = "/tmp/keys"); setwd("<app>"); shiny::runApp(".", port = 7788, launch.browser = FALSE)
```
Start it with `LANG=C.UTF-8 LC_ALL=C.UTF-8` (otherwise accents and emoji show as `<c3><8a>`), then drive the browser
with Playwright: `Shiny.setInputValue('hub_search_pick','<tab_id>',{priority:'event'})` opens any tab.

---

## 5. The Flutter Android app: blueprint, file by file

```
pubspec.yaml                  # version x.y.z+build; deps: crypto, pdfrx, shared_preferences, url_launcher,
                              #   webview_flutter(+_android, _platform_interface), timezone, xml. Fonts: DancingScript
android/app/src/main/         # ONLY custom files: AndroidManifest.xml, kotlin/.../MainActivity.kt (+ res/)
assets/
  web/                        # bundled JS: plotly, d3, d3-sankey, cytoscape, html2canvas, mathjax, jspdf, pptxgen,
                              #   export_snapshot.js (whole-visual capture), palette.js, brand logo, font
  data/prompts.json           # prompts AND page scripts (e.g. "js|sankey"), catalog.json (menus, catalogues)
  brand/logo_atera.png, fonts/DancingScript.ttf
lib/
  main.dart                   # MaterialApp, setup screen (All files access + keys folder)
  core/                       # PURE DART (testable without Flutter): bigquery.dart, gdrive.dart, claude.dart,
                              #   linkedin.dart, smtp.dart, titan.dart, pdf_writer.dart, export_writers.dart,
                              #   image_formats.dart, palettes.dart, version.dart, tables.dart, ...
  state/app_state.dart        # the `app` ChangeNotifier: folders, connections, settings (saveQuality,
                              #   saveOverwrite, paletteKey, brandLogo/brandName/pageNumbers, pdfPageSize ...)
  platform/native.dart        # MethodChannel "bos/native" to MainActivity.kt (treeWrite, pickTree, pickDocs, ...)
  platform/diagram_render.dart# captureBoundary, pixelsFromPngBands, brandFooterStrip, withFooterBelow
  ui/registry.dart            # GroupSpec > SectionSpec > TabSpec (the menu)
  ui/shell.dart               # drawer, tabs, status dock, full screen, PinchZoom per tab
  ui/diagram_export.dart      # THE SAVE SYSTEM: DiagramSource, DiagramExportBar, buildSaveFiles, writeSaved,
                              #   placementFor, DiagramFrame
  ui/look_bar.dart            # palette + footer bar above every Save bar
  ui/visual_box.dart          # three-finger page scroll + 90 % narrow button
  features/<area>/*.dart      # one file per tab (hub tabs)
  bns/                        # the Knowledge Suite, copied in unchanged, joined by bns_bridge.dart
tool/                         # pure-Dart checks (delete scratch files before zipping)
test/
```

Build and install (give to the owner, one command per block):
```
flutter pub get
```
```
flutter build apk --release
```
Then copy `build\app\outputs\flutter-apk\app-release.apk` to the phone, tap it, Update. After extracting a new zip
over an old project, `flutter clean` first if the build behaves oddly. The first time on a new PC also run
`flutter create --platforms=android --org uk.co.ateraanalytics --project-name atera_operations_hub .`

The rest of the Flutter architecture (start-up sequence, native methods table, Kotlin rules, signing, CI workflow,
pinch zoom, full screen, offline BigQuery cache, App Lock, notifications) is in `GUIDE_Flutter_Apps_Note20.md`
sections 5–11 and is still current.

---

## 6. Shared subsystems that must behave the same on both

### 6.1 Navigation registry, Start Here, Search
- One registry per app (YAML / `registry.dart`), same ids, same order, same labels. Start Here, Search, recent tabs
  and the save placement (Group / Section names) are all built from it.
- Tab ids are unique across the app (navigation keys + first part of saved file names).
- Navigation from code: R `nav_goto(tab_id)` / Dart `app.goTo(tabId)` (or `app.nav(id)` in the Knowledge Suite).

### 6.2 Keys and connections
- Keys are read from the keys folder at start (R `cred_dir()`, Dart `core/creds.dart`), never stored in settings.
- Every connection shows a status light (green / amber / red / grey) in the sidebar / drawer dock.
- Settings tabs offer "Save to keys folder" / "Create <file>" so the owner never types a key twice.

### 6.3 BigQuery: tables, lazy loading, schema changes, Parse & Preview
- Tables are created with `CREATE TABLE IF NOT EXISTS` DDL kept in code. The app compares the DDL's columns with the
  real table and runs **one** `ALTER TABLE ... ADD COLUMN IF NOT EXISTS a STRING, ADD COLUMN IF NOT EXISTS b STRING`
  for the missing ones (both apps). So a new column = add it to the DDL; no manual migration, no rows rewritten.
- List queries that must survive a column being added should not name every column: use
  `SELECT * EXCEPT (big_json_columns ...)`.
- Append-only tables (technical designs): newest row per id wins (`QUALIFY ROW_NUMBER() OVER (PARTITION BY design_id
  ORDER BY id DESC) = 1`), deletes are a "delete" row.
- **Parse & Preview** before every upload: the upload code runs in dry-run mode (R: `options(bos.bq_dry_run)` +
  `trace()` on bigrquery's upload functions in BOTH the namespace and the attached package; Dart: a `Zone` value
  `bqDryRun` that collects rows instead of sending them). A dialog shows the rows exactly as they would be stored and
  every problem; errors block, warnings need "Upload anyway"; a changed text needs a new preview.
- Wrong importer detection: recognise a pasted text's format from its `[tag]:` lines and name the right tab.

### 6.4 Claude: no length limit, continuation, model ids
- Ask for the model's maximum output (64,000 tokens; lowered once if the API refuses), stream, and if the answer stops
  on `max_tokens` or a dropped connection, send the text so far back and continue (up to 3 times, overlap removed).
  Still unfinished: a red message + "Continue generation" and the upload is blocked.
- Never hard-code a single model id: route every id through `liveClaudeModel()` / `live_claude_model()`, which maps
  retired ids to the current one of the same family (`claude-sonnet-5-5`, `claude-opus-5-5`, `claude-haiku-5-5`).
- Prompts are stored once (`assets/data/prompts.json` / R strings) and kept identical in both apps.

### 6.5 THE SAVE SYSTEM
Every tab that shows something has the same two bars, one above the other:

**Look bar** (top) — `ui/look_bar.dart` / `std_look_ui()`:
1. **Colour palette** drop-down (8 palettes, section 6.7). Applied **live to the visual on screen** before saving, and
   the saved files use the same colours. Hidden where the visual cannot be recoloured (only the footer is offered).
2. **Footer of every page** — three independent ticks: Atera Analytics logo, "Jose-F. Zubizarreta" in Dancing Script
   (clear cursive, OFL font shipped with `FONT_LICENSE_DancingScript.txt`), page numbers ("Page i of n"). A small preview
   of the footer strip.
3. **Quality** of saved pictures: Standard (default, quick: 1.5 x, max 12 M pixels phone / 30 M PC) or High (2.5 x,
   40 M / 120 M). High was the cause of 90-second saves on the phone.
4. **Overwrite a file of the same name** (default ticked). Off: the new file is "name (1).ext".
   (Phone: these last two sit in the Save bar; PC: in the Look bar. Both remembered.)

**Save bar** (below):
- Visual formats: HTML, PDF (A4 default / Letter / A3 / A5, paged), PowerPoint, PNG, JPG, GIF, TIFF, SVG, + CSV / Excel
  of the data, + source. Text formats: Word, Markdown, Text (+ CSV / Excel / HTML table when there is a table).
- Buttons: Save to phone / Save to folder, Save to Google Drive, Download (zip). "Change folder" on every bar.
- Chosen formats, page size, quality, overwrite and look are remembered for all bars.

**How the picture is taken: always the WHOLE visual**, never the part visible on screen:
- Web visuals: copy the element, un-clip every scroll box, widen a hidden copy until nothing sticks out, html2canvas it
  inside the page, in bands of at most 8,000 px on the phone (WebView canvas limit 16,384 px). Phone:
  `assets/web/export_snapshot.js` (`__xCapture`); PC: `www/js/bos_save.js` (`bosWholePng`). Exclude helper buttons
  with `data-html2canvas-ignore`.
- Plotly: `Plotly.toImage`. Cytoscape: `cy.png({full: true})`. Flutter-drawn: `RepaintBoundary.toImage`.
- Background of the capture = the palette's background (`window.__xPaletteBg`).

**Building the files**
- PDF: one image; each page shows its band; pages cut at a "quiet" row (no text crosses it). `onePage` /
  `one_page = TRUE` shrinks the whole picture onto ONE page (canvases). Footer image + "Page i of n" at the bottom;
  page colour = palette background.
- PowerPoint: one picture per slide band, footer picture + slide number + background colour.
- Pictures: footer strip added below (only when a picture format is chosen — re-encoding is slow).
- HTML: footer as HTML with the font embedded (base64 @font-face). **No "Atera Operations Hub – <date>" line** (removed
  on the owner's request).
- Run slow encoders off the UI thread (Dart `compute()` with top-level functions).

**Where files go — THE FOLDER RULE**
```
<save folder or Drive app folder> / <Group> / <Section> / <drop-down choice 1> / <choice 2> / ... / <file>
```
- The item folders are the **drop-down choices of that tab, one folder per level**, e.g.
  - canvases: Business Area / Project / Business Focus
  - Book Summaries: Genre / Topic / Book
  - Knowledge suites: Category / Domain / Topic / Title (from the data)
  - Technical Designs: Group label / Genre / Topic / Title
  - Funding Visualisations: Category / Country / City-Region ("All" is not a folder)
  - Events: Country / City / Category / Subcategory
- **No choices made (template / nothing loaded) → the file goes in `<Group>/<Section>` itself.**
- **The tab name is never a folder.** (`DrivePlacement._item` / `gd_item_folders` return nothing when there are no
  choices.) Never join several choices into one folder name ("Area / Project / Focus" with slashes became ONE folder).
- Drive may add `<YYYY>/<YYYY-MM>` / format folders only if the owner switched those options on.
- File name: `<tab_id slug>_<title slug>_<YYYYMMDD_HHMMSS>.<ext>` (the time is in the name, not in folders).

**Overwrite**
- Ticked: a file with the same name in that folder is rewritten in place (picked folder: same document, opened "wt";
  phone folder: same file; Drive: same file id and link via a media PATCH).
- Unticked: the new file gets the first free name "name (1).ext", "name (2).ext" ...
- Folders never get numbers.

### 6.6 Google Drive
- **Sign-in for a free Google account**: OAuth **device flow** (client type "TVs and Limited Input devices") from
  `gd_cred.txt`; the app writes the refresh token back. Scope `drive.file` (the device flow does not allow the full
  `drive` scope) — the app only sees files and folders created through the same OAuth client. Service accounts have no
  Drive storage (they need a Shared Drive).
- Every file gets `appProperties` (group, section, tab id, diagram, format, created time; max 124 bytes per key+value)
  and the app folder keeps `_manifest.csv` + `_README.txt`.
- **NEVER TWO FOLDERS WITH ONE NAME.** Drive allows duplicates; Drive for desktop then shows "name (1)". Rules, in every
  Drive client (hub, Knowledge Suite, older exporters, both apps):
  1. Cache folder ids per parent + name; concurrent saves share ONE lookup/creation (an in-flight map).
  2. Look up before creating (`name = '...' and '<parent>' in parents and trashed = false and mimeType = folder`,
     `orderBy=createdTime`).
  3. **After creating, look up again**: if the oldest folder of that name is not the one just made, delete the new
     empty one and use the oldest.
  4. On a 404 (folder deleted on Drive), forget the cache and retry once.
- **Folders picked with Android's folder picker (Storage Access Framework, e.g. a Google Drive folder):** Google
  Drive's storage app can return a child list that does not yet contain folders made on another device, **without**
  saying it is still loading. This made "Strategy & Analysis (1)" from a new phone. The fix in `MainActivity.kt`:
  - `contentResolver.refresh(childrenUri)` first; wait while `EXTRA_LOADING` is true AND for the cursor's change
    notification (ContentObserver), up to ~12 s; compare names after Unicode NFC / space / "&amp;" normalising,
    case-insensitively; look a second time after a pause before creating.
  - After `createDocument(MIME_TYPE_DIR)`: if the provider renamed it ("name (1)"), the folder existed — delete ours and
    use the existing one (or rename ours back to the exact name if still not visible). If an older folder of the same
    name now appears, keep the oldest and delete the new empty one.
  - Remember folder URIs in a small file (`save_tree_folders.txt`) and re-check each remembered folder once per app
    session against an older duplicate.
  - Files: list the folder; overwrite the existing document or pick a free "(n)" name.
  - All tree writes run on ONE worker thread (`Executors.newSingleThreadExecutor()`) so two saves never race.

### 6.7 Colour palettes
- One engine, one file, both apps: `palette.js` (`window.__xPalette(key, rootId)`; `__xPaletteInit` applies the saved
  one at page load; `__xPaletteBg` = background for captures). Palettes (from reputable sources, listed in the bar):
  Atera (default = the app's own colours, restore), Okabe-Ito (colour-blind safe), Paul Tol Bright, Paul Tol Muted
  (serif), ColorBrewer Dark2, ColorBrewer Set2, IBM Carbon (dark), Tableau 10.
- It recolours by role: background, surfaces, borders, lines / links / SVG edges (Cytoscape restyled through its API),
  wrapping boxes, text colour and font. Saturated hues map to accents; pale stays pale, dark stays dark.
- **Text contrast is computed** (WCAG AA: 4.5:1 body, 3:1 large): `readable()` moves the text colour towards black or
  white, **whichever gives more contrast** (moving always towards black failed on pink). Checked in headless Chromium:
  0 low-contrast texts in the 7 recolouring palettes.
- Original styles are saved in `data-xpal` and restored for "Atera"; a MutationObserver repaints new content.
- SVG labels with a halo: mark them `data-halo` and the halo takes the page colour (dark palettes).
- **Categorical boxes** (canvases): elements with class `x-cat` and `data-cat=<index>` each get their own colour from the
  palette's categorical set (same lists as `lib/core/palettes.dart` `paletteCategorical`), with black or white text,
  whichever reads better. Flutter-drawn boxes use `CanvasLook(paletteKey, ownColours)` with the same lists.

### 6.8 Big visual boxes
Inside a visual box one finger moves the box's content (the page is locked while a finger is inside), so a box that
fills the screen made scrolling the page hard. Two ways out, on every visual box (WebView boxes ≥ 240 px, hub web
visuals, diagram frames, canvases):
- **Three fingers dragged up/down scroll the whole page** (content inside stays still; the page glides on after
  release). Flutter: a translucent `Listener` counting pointers, driving the nearest VERTICAL `Scrollable`'s
  `ScrollPosition` with `jumpTo` (works even while the page physics are locked), fling with `animateTo`; inside web
  pages a `touchmove` handler calls `preventDefault()` for ≥ 3 touches. PC (touch screens): `www/js/bos_visualbox.js`
  with `window.scrollBy`.
- **A small corner button** narrows every box to **90 % width, pushed right**, leaving a **10 % strip** on the left
  for one-finger scrolling; tap again for full width. Session-wide (phone) / per browser (PC). Not in saved pictures.
- Two-finger zoom is unchanged (the phone's tab-level `PinchZoom`; do not add a second zoom inside a tab).
- PC: boxes in hidden tabs have no height yet — re-scan on `shown.bs.tab` / `shiny:visualchange` and every 2 s.

### 6.9 Email
- Send through **SMTP settings** or the **Titan mailbox** (choice on the tab).
- Attachments from the save folder (phone: Android's document picker opened at the save folder; PC: shinyFiles with the
  save folder as a root), from Google Drive (recent app files), or anywhere. Total limit **20 MB**.
- Over 20 MB (switch "send big files as Google Drive links"): upload to `Email attachments/<date>` on Drive, share
  **reader** with each To / CC address only (no public link, no Google notification email), add the links to the body.

### 6.10 LinkedIn company page posts (Communications > Outreach > LinkedIn Post)
- Credentials card (status, Read again, Check the token, Create linkedin_cred.txt, Renew, "How to set up" steps).
- Write card: topic + tone → "Write with Claude" (strong first line before "see more", short paragraphs, one call to
  action, 3–5 hashtags, ≤ 1,300 characters, plain text), editable text with a 3,000-character counter.
- Material: 1–20 pictures (gallery) OR one PDF / PowerPoint / Word document, from the save folder, Drive or anywhere.
- LinkedIn-style preview (logo, page name, text cut at ~210 characters with "…see more", picture grid "+N" or document
  card). Publish with confirmation; on 401 renew with the refresh token if there is one; link to the new post.
- API: `POST /rest/images?action=initializeUpload` / `/rest/documents?...` → `PUT` bytes to `uploadUrl`;
  `POST /rest/posts` with `author: urn:li:organization:<id>`, `visibility: PUBLIC`, `distribution.feedDistribution:
  MAIN_FEED`, `lifecycleState: PUBLISHED`, content `media` (one) or `multiImage.images[]`; headers
  `LinkedIn-Version: YYYYMM` and `X-Restli-Protocol-Version: 2.0.0`. Escape the "little text" reserved characters
  `\ | { } @ [ ] ( ) < > # * _ ~` and turn `#tag` into `{hashtag|\#|tag}` so hashtags stay clickable. The new post id
  is in the `x-restli-id` header.

### 6.11 Diagram rules
**Sankey (d3-sankey)** — labels must never overlap (owner's Christianity chart was unreadable):
- Every label to the RIGHT of its own bar, inside the gap before the next column; the last column gets its own right
  margin. Column step = `(width − 8) / columns`; label width = step − bar − 22.
- Measure with `getComputedTextLength`, wrap to that width (max 3 lines, ellipsis), full name in a `<title>` tooltip.
- Height from the busiest column's total label height (× 1.2), not a fixed 560 px.
- After layout, per column: sort labels by y, push down to avoid overlap, then push back up inside the drawing; a thin
  leader line when a label moved away from its bar. Label halo in the page colour.
- `container.__sankeyOverlaps()` returns the number of touching label boxes (0 = clean) — use it in tests.

**Trees (CTQ Tree, Voice of the Customer, Current Reality Tree)** — real left-to-right tree:
- Depth from `parent_ref` (a node's parent must be on a lower `grid_row`; orphans hang under the first root); children
  ordered by `sequence_order`; each parent centred on its own children (tidy layout with "next free y" per column,
  shifting a subtree down when its parent would overlap the one above).
- Box width per column (210 / 220 / 260 px), text wrapped to the width, **box height from the number of lines** (never
  cut), right-angle links drawn BEFORE (behind) the boxes, `<title>` tooltip with the full text.
- The SVG keeps a readable minimum width (`min-width: min(w, 720px)`) and the box scrolls sideways on a phone.
- Test: count overlapping `rect`s and `foreignObject` divs whose `scrollHeight > clientHeight` (both must be 0).

**Canvases** (official layouts, fit ONE page, colours from the palette):
- Business Model Canvas (Strategyzer): five equal columns on top — Key Partners (tall) | Key Activities over Key
  Resources | Value Propositions (tall) | Customer Relationships over Channels | Customer Segments (tall); bottom row
  Cost Structure | Revenue Streams, half each. (R: a 10-column CSS grid, each top box spans 2.)
- Disciplined Entrepreneurship Canvas: 2 rows × 5 — top 1 Raison d'Être, 4 Competitive Advantage, 5 Customer
  Acquisition, 8 Overall Economics, 9 Design & Build; bottom 2 Initial Market, 3 Value Creation, 6 Product Unit
  Economics, 7 Sales, 10 Scaling. Reading-order arrows: 1↓2 →3 ↑4 →5 ↓6 →7 ↑8 →9 ↓10. Question in italics.
- DE Roadmap: the book's 24-step snake (1–6 →, 12–7 ←, 13–18 →, 24–19 ←), arrows between steps and down at the row
  ends, dashed go-back arrows 4→2, 9→5, 17→15, 23→20, 19→2, 23→11. Colours by the six questions: Who is your customer?
  (1,2,3,4,5,9), What can you do for your customer? (6,7,8,10,11), How does your customer acquire your product?
  (12,13,18), How do you make money off your product? (15,16,17,19), How do you design & build your product?
  (20,21,22,23), How do you scale your business? (14,24). Legend with the six groups.
- Drawn at a fixed paper-like width (1400 px) and shrunk to the screen; boxes GROW with their text (never
  `overflow: hidden` / fixed heights). A tip on upright phones: "turn the device sideways".
- Each View tab lists ONLY its own kind of canvas (one UNION query of the three tables with a `kind` column; the R app
  originally listed only the Business Model Canvas table in all three, the phone listed all three in each).
- Names (Business Area / Project / Focus) up to 80 characters (32 was too short: "Infrastructur").

**Cascading drop-downs** (pick a saved item like Book Summaries do):
- Technical Designs: Group (no "All groups") → Genre → Topic → Title, in Library, Editor and Compare (Editor/Compare
  also offer the starter library per group). New designs need a Genre and Topic ("File this design under": pick one
  used before or type a new one); `genre` / `topic` are header lines in the text format, columns in BigQuery, and
  shown in Bulk Import. Older rows show as Genre "(not set)" with their design type as Topic.
- Each level lists only values valid under the levels above; when a level changes, the levels below reset to their
  first valid value (`ChainPick.settle` / `td_chain_server`).

---

## 7. Testing without a phone, without the owner's PC and without the internet

The build workspace (Anthropic cloud, Linux) has no Android SDK, no Flutter SDK, no pub.dev, and blocks most websites
(cdnjs, jsDelivr, storage.googleapis.com). What IS available and how to use it:

| Check | How |
|---|---|
| Dart analysis | `/opt/dartpkg/bin/dart analyze lib` (a prepared package config). Baseline: 0 errors, 0 warnings, ~19 style infos. |
| Pure-Dart logic | small scripts in `tool/_x.dart` with `package:` imports, `dart run tool/_x.dart` (ignore the "requires the Flutter SDK" line); delete them before zipping |
| Existing tests | `dart run test/core_smoke.dart`, `dart run test/library_test.dart` |
| Kotlin | `/opt/kotlinc/kotlinc/bin/kotlinc $(find . -name "*.kt") -cp /tmp/andplat/android-33/android.jar:/tmp/kstub/cls -d /tmp/kout` from `android/app/src/main/kotlin` (compile ALL .kt files together) |
| R parse | `Rscript -e "invisible(parse('file.R'))"` for every changed file |
| R logic | `shiny::testServer(function(input, output, session) {...}, { session$setInputs(...) })` for module helpers; source only the needed files |
| The running R app | stand-in BigQuery (Python, port 8899) + the launcher in section 4 + Playwright (headless Chromium); screenshot tabs, read `.innerText` of status outputs, count elements |
| Web pages (Sankey, trees, palettes) | build the HTML with the real scripts and local copies of d3 etc., open in Chromium, run the self-checks (`__sankeyOverlaps`, overlap / cut-text counts), screenshot at 1300 and 800 px |
| PDF / Office | `pdfinfo` (pages, size), render pages to images; python-pptx / python-docx / openpyxl; LibreOffice converts |
| Speed | time each step (PNG / PDF / PPTX / GIF / TIFF writers at 13 M and 40 M pixels) before guessing |
| External APIs (LinkedIn, Drive, Claude) | a tiny Python HTTP stand-in that prints method, path, headers and body; point the client's base URL at it |

Limits to state honestly: Flutter widgets cannot be rendered here (canvases, gestures, drop-downs are read-checked
only); the PC app's browser saves need html2canvas from a CDN this workspace cannot reach; real Google Drive /
LinkedIn / Titan / BigQuery are never reached; Windows is never run.

Debugging the owner's problems: ask for the **session log file** (API Settings > Debug Console > Session Logs) and
screenshots; read the log fully.

---

## 8. Pitfalls already met

**R / Shiny**
- `global.R` reads `www/css/global.css` once at start: restart the app to see CSS changes.
- Run R tests with `LANG=C.UTF-8 LC_ALL=C.UTF-8` (R 4.2+ on Windows is UTF-8 already).
- `magick::image_annotate(font = "<file.ttf>")` ignores the path → draw text with a custom font in a browser canvas
  (`FontFace` + canvas) and send the PNG to R.
- Shiny custom message handlers take exactly ONE argument. `Shiny.setInputValue` before `shiny:connected` is lost —
  send again on `shiny:connected`.
- A session-wide setting from the browser: `Shiny.setInputValue("bos_overwrite", value)` (not namespaced), read with
  `session$input$bos_overwrite` inside any module.
- `|>` precedence: wrap the right expression, not the left one.
- bigrquery traces need the namespace AND `package:bigrquery`.
- Older helper code (`R/dpet/...`) runs in its own environment: shared helpers defined in `global.R`'s environment are
  still visible through the parent environment.
- Selectize with "create" for pick-or-type fields (`selectizeInput(..., options = list(create = TRUE))`).

**Dart / Flutter**
- `PinchZoom` (tab level) uses `Positioned.fill`: it needs a bounded height. Do not nest it inside a scrolling column.
- `FittedBox(fit: BoxFit.fitWidth)` around a fixed-width sheet, inside a `SizedBox(width: available)`, gives a
  scaled-down "paper" that keeps its layout; `RepaintBoundary.toImage` inside it captures at full sheet size.
- `IntrinsicHeight` + `Row(crossAxisAlignment: stretch)` makes boxes in a row equally tall; `Expanded` halves inside
  an intrinsic column reserve `2 × max(child)` (no cut text).
- Named arguments may come before positional ones in calls (Dart ≥ 2.17).
- A local variable name reused (e.g. `picFormats`) in the same function = compile error; analyse after every edit.
- `withValues(alpha:)` replaces `withOpacity`; `Color.toARGB32()` for the int value.
- Records: `(a, b) = x` works only for locals.

**Kotlin / Android**
- Storage Access Framework on Google Drive: see 6.6 (stale child lists, provider renames, duplicates).
- `contentResolver.openOutputStream(uri, "wt")` truncates; fall back to `"w"`.
- Compile all `.kt` files together (one file alone fails on cross references).

**JavaScript**
- html2canvas draws `data-html2canvas-ignore` elements unless marked; mark helper buttons.
- `contrast()` / `lum()` in palette.js take colour STRINGS, not arrays.
- MutationObservers that redraw an overlay must ignore mutations inside the overlay itself.

**Google APIs**
- Drive `drive.file` scope cannot see folders made by another OAuth client or by hand → always run the post-create
  duplicate check; both apps should use the SAME `gd_cred.txt` client.
- Drive search can lag right after creation; the "oldest wins" check still works because the older folder is indexed.

---

## 9. How to work with the owner

- The owner writes quickly, sometimes with typos, often with screenshots from the phone. Read the screenshots carefully
  (breadcrumbs show folder paths; status boxes show what the app did).
- When the owner is upset, acknowledge the mistake in one sentence, name the cause plainly, fix it fully, and check the
  same mistake elsewhere in the app ("ensure this issue is not also affecting all the other tabs").
- When asked "confirm as text", reply in text only (no code), and write the note to the project.
- When asked "are all changes done?", answer per app, then list what was not tested and any small gaps.
- Explain how to set things up (e.g. a credentials file) as numbered steps with exact paths and exact file contents.
- Keep replies short and concrete; put details in the README and the project notes.
- After a delivery: one line per change, the commands (one per block), and one question about the next step when
  there is a real one.

---

## 10. Release checklist

1. Re-read the latest notes in `claude/PENDING_FIXES_Dec2026.md` and this guide's rules.
2. List what will change in which app; check both registries if tabs are touched.
3. Make the changes surgically; reuse shared pieces (save system, look bar, palette engine, visual box, Drive clients,
   `liveClaudeModel`, Parse & Preview).
4. Check: Dart analyse (no new errors / warnings), Kotlin compile, R parse of every changed file, pure-logic scripts,
   the running R app in Chromium for changed tabs, page scripts in Chromium with their self-checks.
5. Bump versions (Flutter pubspec + `version.dart`; R `APP_VERSION`) and add What's new entries (short, user language).
6. README section per version: what changed (with file / function names), what was tested and how, what was NOT tested.
7. Ship `*_EXAMPLE.txt` templates for any new key file; never the real ones.
8. Zip with the fixed names and exclusions; list the zip and grep it for `.jks`, `key.properties`, `gd_cred.txt`,
   `linkedin_cred.txt`, `ap_claude`, `.dart_tool`, `/build/`, `test_tmp`, `tool/_`.
9. Update the project notes ("DELIVERED ..."), send the zip(s), give the build commands one per block.

---

## 11. The corrections log (what went wrong → the rule)

| What happened | Rule now |
|---|---|
| A zip was named differently | Fixed zip names (section 1). |
| Two-finger zoom was removed while changing gestures | Never remove a working feature while adding another; keep `PinchZoom`. |
| Code that worked was rewritten | Never rewrite tested code; edit surgically. |
| Built before the owner finished reviewing | Notes only until "build". |
| Long book summaries saved squashed / cut | Capture the WHOLE visual in bands; sharp at the chosen quality. |
| Claude answers cut short | No length limit + automatic continuation + "Continue generation". |
| Saves took ~90 s on the phone | Quality Standard by default; footer pictures only when needed; parallel Drive uploads after the first; measure before guessing. |
| "Atera Operations Hub – <date>" line in saved HTML | Removed; only the footer the user chose. |
| Sankey labels overlapped | Sankey label rules (6.11) with a self-check. |
| CTQ tree boxes overlapped / text cut | Tree layout rules (6.11). |
| DE Canvas view listed Business Model Canvases ("No DE Canvas found") | Each viewer lists only its own kind. |
| Canvas names cut at 32 characters | 80 characters. |
| Canvases did not look like the official templates / spread over 2 pages | Official layouts, one page, palette colours (6.11). |
| Technical Designs could not be picked like books | Group → Genre → Topic → Title drop-downs + BigQuery columns. |
| Hard to scroll past a big visual box on the phone | Three-finger scroll + 90 % button (6.8). |
| A new phone made "Strategy & Analysis (1)" on Drive | Never duplicate folders (6.6); overwrite tick box. |
| Files saved in ".../Business Model Canvas/View Canvas/" | The folder rule (6.5): drop-down choices, never the tab name; one folder per level. |
| A registry entry pointed to a module file not written yet | Create the module file in the same step as the registry entry. |

---

## 12. Starting a NEW similar app from scratch

1. **Agree the menu** with the owner: groups > sections > tabs (ids, short titles, blurbs). API tabs in API Settings.
   Write `_module_registry.yml` and `registry.dart` first, identical.
2. **R app skeleton**: `app.R`, `global.R`, `R/module_loader.R`, `R/utils_nav.R`, `R/api_manager.R` (keys folder,
   BigQuery with lazy units), `R/app_extras.R` (version, what's new, search, Today), session log. Copy the save system
   files as they are (`utils_std_save.R`, `utils_save_formats.R`, `utils_diagram_export.R`, `utils_gdrive.R`,
   `www/js/bos_save.js`, `bos_diagram.js`, `palette.js`, `bos_visualbox.js`, logo, font, CSS) — they are generic.
3. **Flutter skeleton**: `main.dart`, `ui/shell.dart`, `ui/registry.dart`, `state/app_state.dart`,
   `platform/native.dart` + `MainActivity.kt` (storage, tree folders, document picker, notifications), and copy the
   save system (`ui/diagram_export.dart`, `ui/look_bar.dart`, `ui/visual_box.dart`, `platform/diagram_render.dart`,
   `core/pdf_writer.dart`, `core/export_writers.dart`, `core/image_formats.dart`, `core/palettes.dart`,
   `core/gdrive.dart`, `assets/web/*`).
4. **Core clients** in pure Dart / R: BigQuery, Drive (with the duplicate-folder rules), Claude (no limit +
   continuation + `liveClaudeModel`), SMTP / Titan, any service the app needs (LinkedIn, Slack, GA4 ...), each with an
   overridable base URL for stand-in tests.
5. **Tabs** one by one, same in both apps: form → call → result → Look bar + Save bar, with the tab's drop-down
   choices passed as save folders (`DiagramSource(folders: [...])` / `spec$folders`). Generate → Parse & Preview →
   upload for anything stored in BigQuery.
6. **Test** as in section 7 after each group of tabs; write README sections as you go.
7. **Deliver** as in section 10.
