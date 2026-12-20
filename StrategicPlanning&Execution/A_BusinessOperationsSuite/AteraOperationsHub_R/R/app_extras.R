# R/app_extras.R
# App-wide extras (same as the Android app's lib/ui/app_extras.dart + lib/core/version.dart): the version and its
# "What's new" note (shown once after an update), Search over every tab (magnifier in the top bar), the recent tabs of
# this session, and the plain-text Today summary (Today page "Save", weekly summary email).
# The Android app's App Lock is phone-only (the phone's screen lock); this app has only the Audit list.

APP_VERSION <- "1.4.20"

WHATS_NEW <- list(
  "1.4.20" = c(
    "D3 knowledge graph floats again (the classic D3 behaviour: drag a node and its linked neighbours follow). New Layout choice: Floating (D3 force, default), Floating - no overlaps (spacing sized to the labels), Pinned (freeze nodes where you put them). Untangle spreads the nodes and keeps them floating; Re-run forces shakes the layout again. The Cytoscape tab is unchanged."),
  "1.4.19" = c(
    "Knowledge Graphs (D3 and Cytoscape): new 'Untangle (no overlaps)' and 'Fit to view' buttons; the graph also untangles itself once when it is drawn. Moved or untangled nodes stay where they are, and the saved PNG / PDF show that layout.",
    "The saved HTML of a knowledge graph is live: drag nodes, pan, zoom, Untangle and Fit, starting from the layout you had in the app (works offline).",
    "Saved PDFs of the redesigned diagrams (matrices, grids, quadrants, tables) are now the full picture, the same as the PNG, not a rebuilt plain table. Their saved HTML keeps the layout (the column-width control no longer stretches them).",
    "Vertical axis labels (Stakeholder POWER, quadrant axes, Value Chain margin) are now drawn correctly in PNG and PDF.",
    "Stray '</parameter>' text from Claude's replies is removed when replies are read, and when older saved diagrams are drawn.",
    "Sidebar: Six Sigma is back inside Strategy & Analysis; Technical Designs now comes before Funding & Projects."),
  "1.4.18" = c(
    "Knowledge Graphs draw again in the D3 and Cytoscape tabs (the 'missing value where TRUE/FALSE needed' error), so 'Save, draw & export' works for them too.",
    "'Save, draw & export' now saves HTML, PDF and PNG (was SVG). Saved PDFs and pictures are much sharper (3x, High quality 4x).",
    "The tab buttons sit in one even row (Save, draw & export last) with the Save text box full width below them.",
    "Sidebar order: Cloud & Data, Knowledge & Library, Strategy & Analysis, Six Sigma (now its own group), Funding & Projects.",
    "Redesigned diagrams: Weighted Decision Matrix (weights, coloured scores, computed totals and ranks, winner, stacked bars), Stakeholder grid (coloured quadrants on Power / Interest axes, actions, numbered stakeholders), BCG, Ansoff, Porter, SWOT, PESTEL, GE-McKinsey, ERRC, VRIO, TOWS, RACI, Balanced Scorecard, House of Quality, Check Sheet, DOE, SMED, Poka-Yoke, SIPOC, Seven Wastes, Andon, Cost of Quality. Five Whys now draws (it had no drawing)."),
  "1.4.17" = c(
    "New button 'Save, draw & export (HTML, PDF, SVG)' next to the Save / Upload to BigQuery button of every content tab in Strategy & Analysis, Knowledge & Library, Technical Designs and Funding & Projects. One press: (1) saves to the tab's BigQuery table (same Parse & Preview checks - the dialog only appears when there are warnings or errors), (2) draws the saved item (its Visualise tab opens by itself where the drawing lives there), (3) saves the drawing as HTML, PDF and SVG in your save folder under Group / Section / Category / Domain / Topic.",
    "Each step reports as it finishes. If a step stops, a message stays on screen saying which step (1, 2 or 3), why, and what to do by hand from there; anything already done (for example the BigQuery save) is kept.",
    "Covered: Strategic Analysis, Six Sigma, Sankey, Mind Map (and Message Hierarchy), Knowledge Graph, Comparison Tables, Book Summary (Generate, Bulk Import and Add Single tabs), Business Model / DE Canvas / DE Roadmap, all Technical Designs tabs including Market Matrix and Infographic Studio, and Claude Diagrams / Diagram Generator. The Infographic Studio also gets the standard Save bar, which this button uses."
  ),
  "1.4.16" = c(
    "Category, Domain and Topic drop-downs (each with + Add New) now file every generated visual: Market Matrix, Infographic Studio, the Technical Designs editor and design tabs, Claude Diagrams and Diagram Generator (Funding & Projects), as well as Strategy and Six Sigma. The saved lists use the same four drop-downs (Category, Domain, Topic, then the item), the row in BigQuery keeps all three, and the Save bar files the work in your Drive folder as Group / Section / Category / Domain / Topic. Strategy Canvases label their three levels the same way (Category - Business Area, Domain - Project, Topic - Business Focus). Older designs without a Category are listed under General.",
    "Claude Diagrams and Diagram Generator can now save a diagram to BigQuery and find it again (Show, Delete, Refresh), so Funding & Projects diagrams are no longer lost when you close the tab.",
    "The Infographic Studio draws again. A helper that checks for empty values crashed on non-text values, which stopped every infographic before it was drawn; the 'comparison (==) is possible only for atomic and list types' warning has gone with it.",
    "Six Sigma Process Map is now a real flowchart: boxes of the same size, text kept inside the boxes, arrows that start and end on the shapes, numbered steps, start and end steps marked, and Yes / No branches drawn as two lanes that leave the decision and rejoin the flow. Chaku Chaku uses the same layout. DMAIC, DMADV and the Five Lean Principles are drawn as chevrons with a description card under each.",
    "Fishbone: the effect is white text on red, cause colours are real colours (no more black boxes), long causes wrap instead of being clipped, and the last bone no longer runs into the head. Spaghetti Diagram is now a floor plan: each location is one room (a revisit uses the same room), each leg is a numbered arrow labelled with its distance, the longest leg is red, and the totals sit above.",
    "Strategy ring diagrams (Five Forces, McKinsey 7S, PDCA, planning wheel, strategy diamond and similar) are redrawn with readable cards and wrapped text; cycles have arrows from each stage to the next, Five Forces arrows point at the centre and 7S links every element. McKinsey 7S and any ring with 7 or more segments used to fail to draw at all; they now draw.",
    "Decision Tree: the picture is sized to its labels, so there is no empty strip on the left and the end nodes are no longer cut off on the right. Saving to PDF keeps the whole diagram as a picture (tree and table), as the PNG and HTML did.",
    "Every saved HTML page now has a Scroll left - right slider, and pages with a table or grid also have a Column width slider. Saving to a long Drive path no longer fails: folder and file names are shortened to stay inside the Windows 260-character limit, and the date stamp and extension are kept.",
    "Text on dark bars and cells is always light (it was dark grey on dark in some Six Sigma and Value Chain boxes), and the teal, red and dark colour hints now have colours."
  ),
  "1.4.15" = c(
    "The Scroll left - right slider in a saved HTML table now works when the table sits inside the viewer's own scrolling box. It was picking that inner box, which the saved page opens up so nothing is cut off - and an opened-up box cannot scroll, so the slider did nothing. It now uses the one that can actually scroll."
  ),
  "1.4.14" = c(
    "Drop-down lists work where they overlap the box below them. A box lifts slightly when the mouse is over it, and that lift was enough to trap the open list inside it, so the box underneath painted over the options: they flickered several times a second and would not take a click. Measured in Chrome before the fix, the pointer reached the option in 19 of 60 tries; now it is 60 of 60. This affects every drop-down in the app, not just the Table Title one.",
    "Links no longer run over the next column. A web address is one long unbreakable word, so it used to overflow the column width you set; it now wraps onto the next line, on screen and in the saved PDF, PowerPoint, HTML and PNG. Ordinary words are still never cut in half. In the PDF a link breaks after a / or . where it can, rather than at any letter.",
    "Saved HTML tables now carry their own controls: a Column width slider and a Scroll left - right slider, so a wide table can be read in the browser without zooming the whole page out. They are hidden when the page is printed."
  ),
  "1.4.13" = c(
    "Max Words per Cell now moves 10 at a time instead of 20, and starts at 40. Every other slider that sets how much Claude writes moves 10 at a time too: Max Words per Node (Mind Map, Edit Mind Map and Message Hierarchy), Max Words per Entity and per Relationship (Knowledge Graph), Max Words per Description, and Max Words per Cell in Business Consulting (which moved 5 at a time).",
    "Column Width in the Table Viewer moves 10 at a time and starts at 30 characters.",
    "Claude waits up to 600 seconds for an answer instead of 300. This also fixes the main suite, where every one of the 68 places that call Claude was using a 120-second limit that could not be changed from the settings tab - they now follow the Request Timeout you set."
  ),
  "1.4.12" = c(
    "The ChatGPT / OpenAI key is found in any file whose name starts with cg_api (cg_api_jul2025.txt), as well as ap_openai_1_line.txt. The key is taken from the file whether it is a bare line or written as key = \"sk-...\", so the shape of the file does not matter.",
    "LinkedIn is now loaded with the other keys. It reads linkedin_cred.txt (or any li_cred / linkedin_cred file) when you open Communications & Web, shows a LinkedIn light in the left-hand panel - ready, missing values, or no file - and says in the Debug Console which page it will post as. Before, the credential was only read inside the LinkedIn Post tab and a file named anything else looked like a broken tab.",
    "Posting goes to your company page: the post is authored as urn:li:organization:<your organization_id>, which needs a token with the w_organization_social scope and you as an admin of that page."
  ),
  "1.4.11" = c(
    "Titan signs in automatically - for real this time. 1.4.10 failed with 'could not find function \"titan_parse_auth_file\"'. The Plans & Calendar suite keeps its own functions in a private environment, and the automatic sign-in was calling them from outside it, where they do not exist. It now goes through the suite properly. Tested by running the whole sign-in, not by testing the pieces separately.",
    "The Debug Console really is readable now. The 1.4.10 clean-up only removed colour codes that still had their escape character, so it did nothing to the lines you were actually seeing (\"G2;H2;Warningh in matrix(...)\"). Checked against your own log line this time.",
    "New: the app checks its own files at start and says plainly if the unzip left any of them at their old contents - which is what makes a fix look like it did not work. Look for [Hub/SelfCheck] in the Debug Console.",
    "The \"data length [5] is not a sub-multiple\" warning is gone. It comes from inside the folder-picker library, not from our drive list, so tidying the list never silenced it; the call itself is now quiet."
  ),
  "1.4.10" = c(
    "Titan now signs in. 1.4.9 could not: the code set the status to \"connecting\" and then refused to connect because the status said \"connecting\" - so it sat there for ever. And the key file in your folder is named athenticateT.R, while the app only looked for authenticateT.R. Both are fixed: either spelling is accepted, and the log names the file it used.",
    "Loading the file in API Settings > Titan Calendar now signs you in straight away. Before, reading the file and signing in were two steps and the green \"File read\" message looked like success.",
    "Opening API Settings no longer connects anything. Titan connects when you open Plans & Calendar or Communications & Web, Slack with Communications & Web, OpenAI with Media Processing or Funding & Projects. A service with no key file says so instead of saying \"connecting\" for ever.",
    "The Debug Console is readable: R no longer colours its output, so warnings are not garbled (\"G2;H2;Warningh\"); BigQuery's four lines per query are off; moving between tabs no longer logs two lines per click; and every line this app writes is marked [Hub/...] so a second app in the same R session is obvious.",
    "Comparison Tables: picking Category and Topic no longer queries BigQuery for the titles. They come from the list already in memory - about 2.5 seconds and 10 MB saved per click.",
    "Fixed from your log: the folder pickers listed drives that do not exist and listed C: twice, which printed a warning on every start-up; clicking a place on the Travel map did nothing because the click event was never registered."
  ),
  "1.4.9" = c(
    "Titan now really does sign in by itself. In 1.4.8 it never could: the sign-in was asked of the wrong internal manager, so it failed on its first line and the reason was swallowed. Fixed, and every step is now written to the Debug Console.",
    "Connections happen when you need them. Only BigQuery and Claude connect when the app opens. Titan, OpenAI and Slack sign in the first time you open their tab group (Plans & Calendar, Communications & Web, Media Processing, Funding & Projects, API Settings) and stay connected. One that fails is tried again next time you open that group, so fixing the file in the keys folder is enough - no restart.",
    "The sidebar's API CONNECTIONS box now shows every connection: BigQuery, Claude, Titan, OpenAI, Slack and Google Drive, with what each is doing - waiting for its tab group, connecting, connected, or failed and why.",
    "The Debug Console now shows everything: the key loading and API sign-ins, the calendar (including what each Titan server answered), R's own messages, warnings and errors, and what the packages said while they loaded. Search it for ERROR or WARNING."
  ),
  "1.4.8" = c(
    "Every key now loads by itself from the keys folder, the way the Claude and BigQuery keys always have. Titan signs in at start-up from authenticateT.R - calendar AND email, since both use the mailbox sign-in - and the OpenAI and Slack keys load too. The Browse button on API Settings > Titan Calendar is only needed to sign in with a different mailbox.",
    "Comparison Tables: a table is now found by Category, Topic and Table Title, the same shape as every other viewer in the app. The Table Title is required when you make a table; the Rows and Columns Labels are optional and only describe the axes. Saved files still go to Category / Topic / Table Title.",
    "Saved tables keep their money: a cell reading \"$46,000 - $47,000\" was being read as a formula, which dropped the spaces and set the letters in a maths italic. Prices now stay prices on screen, in the PDF, in PowerPoint, in Excel and in the saved HTML, while real LaTeX still typesets. Saved HTML is also smaller: MathJax's two hidden copies of every formula are no longer written into it."
  ),
  "1.4.7" = c(
    "Saved HTML pages keep the full look of tables (teal header, banded rows, bold first column, the column width you set with the slider): the page's styles only apply inside the app's own sections, and the HTML file now keeps those sections around the copy, as the PNG already did. Wide tables get a card as wide as the table."
  ),
  "1.4.6" = c(
    "Tables are saved as real tables: the PDF has the table as text (searchable, readable size, 10 pt down to 7 pt for very wide tables) in the colours you see on the screen (your palette included), header repeated on every page, rows never cut, landscape when wide, a table too wide for the page continues on the next pages with its first column repeated. It used to be a small picture of the whole table on one page.",
    "PowerPoint: the table is a real PowerPoint table you can edit, in the same colours, over as many slides as needed. Excel: the same colours, bold, wrapped text, column widths and a frozen header. CSV data and Excel now show in the Save bar of a visual that holds a table (as on the phone).",
    "Footer name: choose \"Jose-F. Zubizarreta\" (default) or \"Joseph F. Zubizarreta\" (Look of the visual > Name shown). Same in the Android app."
  ),
  "1.4.5" = c(
    "Save folders follow the drop-downs: Group / Section / your choices (e.g. Strategy & Analysis / Business Model Canvas / Business Area / Project / Business Focus). A tab name such as \"View Canvas\" or \"Visualizations\" is never a folder.",
    "Google Drive never gets a second folder of the same name (Drive for desktop showed it as \"name (1)\"): if an older folder of that name turns up, the app uses it and removes the new empty one.",
    "New tick box in the Look bar: \"Overwrite a file of the same name\" (on by default). Off: the new file is saved as \"name (1)\". Only files get numbers, never folders."),
  "1.4.4" = c(
    "Saved HTML files no longer end with an \"Atera Operations Hub - date\" line; only the footer you choose.",
    "Quicker saves: Quality in the Look bar - Standard (default, quick) or High (large prints, slower).",
    "Sankey: labels never overlap - each beside its own bar, long names wrapped, crowded labels moved apart with a thin line to their bar.",
    "Technical Designs: the Design Library picks a design with Group > Genre > Topic > Title (no \"All groups\"); the Generate tabs ask for the Genre and Topic; Editor and Compare use the same drop-downs.",
    "Six Sigma: CTQ Tree, Voice of the Customer and Current Reality Tree are real left-to-right trees - no overlapping boxes, no cut text.",
    "Canvases: each View tab lists only its own canvases; the official layouts, text never cut, colours from the palette bar, saved on one page; the Roadmap is the book's 24-step snake with its six colours.",
    "Big visual boxes on a touch screen: three fingers scroll the page; a corner button narrows the boxes to 90 % to leave a scroll strip on the left."),
  "1.4.3" = c(
    "Look bar above every Save bar: 8 professional colour palettes (Okabe-Ito, Paul Tol, ColorBrewer, IBM Carbon, Tableau) recolour boxes, links, backgrounds and text at once on the screen, with readable text; the current look stays the default.",
    "Footer on every saved page: the Atera Analytics logo and / or Jose-F. Zubizarreta in cursive, and page numbers - each optional (PDF, PowerPoint, pictures, HTML).",
    "Send Email: by SMTP or the Titan mailbox; attach saved files and Google Drive files (20 MB); bigger files go as Google Drive links shared with the recipients.",
    "New Communications > LinkedIn Post: write the post (with Claude), add saved pictures or a PDF / PowerPoint, see how it will look, and publish it on the company page (linkedin_cred.txt in the keys folder)."),
  "1.4.2" = c(
    "Answers from the Editing Tool (Claude) are no longer cut short: no length limit is set by the app, and an answer that still stops early is continued automatically and joined. If it is still unfinished, a dialog offers \"Continue generation\" and the upload is blocked.",
    "Parse & Preview before every BigQuery upload: the upload buttons first show the rows exactly as they will be stored and every problem (errors block, warnings need \"Upload anyway\"); the upload runs from that dialog.",
    "Text pasted into the wrong Bulk Import (e.g. a Sankey in Comparison Tables) is recognised and the right tab is named.",
    "Sankey: better prompts, link checks with red errors, \"Ask the Editing Tool to add the missing links\", and a clear message instead of stacked labels when a Sankey has no links.",
    "Google Drive: the sign-in is read from gd_cred.txt in the keys folder (free Google account); \"Sign in with Google\" writes the refresh token back into it.",
    "Knowledge tables load when their tab is on screen; API Settings > Debug Console > Tables Check; one save folder for every Save bar; sharper saved pictures and PDFs."),
  "1.4.1" = c(
    "Fixed: comparison tables and other Knowledge visuals were cut off in PDF and pictures. The whole visual is now photographed inside its own page, at its full width and height.",
    "Save folders follow the saved item: e.g. Knowledge & Library / Book Summaries / <Genre> / <Topic> / <Book>; Category / Domain / Topic / Title for the other suites; the tab name when there is no such data.",
    "The connection lights at the bottom of the menu can be collapsed and opened (click \"Connections and tables\")."),
  "1.4.0" = c(
    "One standard Save bar on every tab that shows something: charts, diagrams, graphs, maps, tables, lists and texts.",
    "Visuals are saved WHOLE, not just the part on the screen: a wide table keeps all its columns and rows, a zoomed graph is saved whole.",
    "Visual formats: HTML, PDF, PowerPoint, PNG, JPG, GIF, TIFF, SVG (+ CSV / Excel of the data). PDF page size: A4, Letter, A3 or A5; long content continues on the next pages.",
    "Text, list and table formats: Word, Markdown, Text, and for tables CSV, Excel and an HTML table.",
    "You choose the folder on the first save (\"Change folder\" on any Save bar); files go in Group / Section / Tab folders inside it. Knowledge page saves go there too."),
  "1.3.0" = c(
    "Cloud & Data: a Cloud Control Centre for the whole Google Cloud project: resources, costs and forecast, savings, security checks and enabled APIs.",
    "Ask Your Data: questions in plain English answered from BigQuery, read-only, with a cost limit.",
    "Start Here > Today: one page with costs, alerts, Library items due, website visitors, scheduled tasks and recent tabs.",
    "Search (magnifier in the top bar): find any tab by name or purpose.",
    "API Settings > Keys Folder > Audit: a record of every change the app writes to BigQuery.",
    "Scheduled tasks (Cloud & Data > Automation): daily backup, daily cloud check with alerts, weekly summary email. They run while the app is open.",
    "Offline answers: when the network fails, business tabs show the last saved answer of a BigQuery read instead of an error.",
    "Debug Console > Session Logs: \"Diagnostics (zip)\" puts the latest logs and the app details in one zip."),
  "1.2.0" = c("API Settings > Google Data & Drive > Database Stats & Backup: BigQuery statistics and backups for PostgreSQL / MySQL."))

# ------------------------------------------------------------------ What's new (once per version, per computer)

whats_new_file <- function() file.path(path.expand("~"), "AteraHub", "seen_version.txt")
whats_new_show <- function(session, force = FALSE) {
  seen <- if (file.exists(whats_new_file())) tryCatch(trimws(readLines(whats_new_file(), warn = FALSE)[1]), error = function(e) "") else ""
  if (!force && identical(seen, APP_VERSION)) return(invisible(FALSE))
  items <- WHATS_NEW[[APP_VERSION]] %||% character(0)
  if (!length(items)) return(invisible(FALSE))
  showModal(modalDialog(title = paste("What's new in", APP_VERSION), easyClose = TRUE, footer = modalButton("OK"),
                        tags$ul(lapply(items, tags$li))), session = session)
  try({ dir.create(dirname(whats_new_file()), recursive = TRUE, showWarnings = FALSE); writeLines(APP_VERSION, whats_new_file()) }, silent = TRUE)
  invisible(TRUE)
}

# ------------------------------------------------------------------ Search over every tab

hub_search_rows <- function(layout, registry) {
  rows <- list()
  for (g in layout$groups) for (s in g$sections) for (mid in s$modules) {
    tab <- s$tab_labels[[mid]] %||% registry$modules[[mid]]$label %||% mid
    rows[[length(rows) + 1]] <- data.frame(value = mid, label = if (identical(tab, s$label)) sprintf("%s  -  %s", tab, g$label) else sprintf("%s  -  %s  -  %s", tab, s$label, g$label),
                                           blurb = paste(s$blurb %||% "", g$blurb %||% ""), stringsAsFactors = FALSE)
  }
  do.call(rbind, rows)
}

hub_search_button <- function() tags$li(class = "dropdown", tags$a(href = "#", id = "hub_search_btn", class = "action-button", title = "Search tabs (e.g. backup, costs, mind map)", icon("magnifying-glass")))

# Recent tabs (this browser session), the Search dialog, and What's new. Called once from the server.
app_extras_wire <- function(input, output, session, layout, registry) {
  session$userData$recent <- reactiveVal(character(0))
  rows <- hub_search_rows(layout, registry)
  observeEvent(input$hub_search_btn, {
    showModal(modalDialog(title = "Search tabs", easyClose = TRUE, footer = modalButton("Close"),
      selectizeInput("hub_search_pick", NULL, choices = NULL, width = "100%",
                     options = list(placeholder = "Type a tab name or what it is for (e.g. backup, costs, mind map)", searchField = c("label", "blurb"), maxOptions = 30))))
    updateSelectizeInput(session, "hub_search_pick", choices = rows, server = TRUE, selected = character(0))
  })
  observeEvent(input$hub_search_pick, {
    id <- input$hub_search_pick; req(nzchar(id %||% ""))
    removeModal(); nav_goto(session, id)
  })
  # recent tabs: the inner tab when a section has several, else the section's only module
  observe({
    sec <- input$sidebar_menu; req(sec)
    mods <- names(Filter(function(m) identical(m$section, sec), .nav_env$map))
    inner <- input[[paste0("tabs_", sec)]]
    mid <- if (!is.null(inner) && inner %in% mods) inner else if (length(mods)) mods[1] else sec
    r <- isolate(session$userData$recent())
    session$userData$recent(head(unique(c(mid, r)), 8))
  })
  # a moment after the page is open (app_boot.js sends `app_boot`), so nothing else's first messages replace the note
  observeEvent(input$app_boot, whats_new_show(session), once = TRUE)
}

hub_tab_label <- function(mid) {
  reg <- if (exists("loader")) loader$registry else NULL
  m <- .nav_env$map[[mid]]; if (is.null(reg) || is.null(m)) return(mid)
  for (g in reg$groups) for (s in g$sections) if (mid %in% unlist(s$modules))
    return(sprintf("%s - %s", s$tab_labels[[mid]] %||% reg$modules[[mid]]$label %||% mid, s$label))
  reg$modules[[mid]]$label %||% mid
}

# ------------------------------------------------------------------ Today numbers + the plain-text summary

session_error_count <- function() tryCatch({
  f <- session_log_env$path; if (is.null(f) || !file.exists(f)) return(0L)
  session_log_sync()
  l <- readLines(f, warn = FALSE, encoding = "UTF-8")
  sum(grepl("\u274c", l, fixed = TRUE, useBytes = TRUE) | grepl("[Error]", l, fixed = TRUE) | grepl("^Error|Error in |FAIL|Exception", l, useBytes = TRUE))
}, error = function(e) 0L)

library_due <- function() tryCatch({
  E <- BNS_ENV; items <- E$lib_local_read()
  decks <- Filter(function(o) identical(o$kind, "deck"), items); dec <- Filter(function(o) identical(o$kind, "decision"), items)
  list(cards = E$lib_due_count(decks), decisions = sum(vapply(dec, function(o) !nzchar(E$lib_chr(o$outcome_rating)) && E$lib_chr(o$review_date, "9999") <= E$lib_today(), TRUE)))
}, error = function(e) list(cards = 0L, decisions = 0L))

today_summary <- function(api_manager = NULL) {
  s <- cloud_settings(); sn <- s$snapshot; cur <- sn$currency %||% ""; due <- library_due()
  m <- function(v) cloud_money(v, cur)
  paste(c(
    sprintf("Atera Hub summary - %s", format(Sys.time(), "%Y-%m-%d %H:%M")), "",
    sprintf("GOOGLE CLOUD (%s, last refresh %s)", cloud_project(api_manager), sn$at %|g|% "never"),
    sprintf("  Cost this month: %s   forecast: %s   last month: %s%s", m(sn$month), m(sn$forecast), m(sn$last_month), if ((s$budget %||% 0) > 0) sprintf("   budget: %s", m(s$budget)) else ""),
    sprintf("  Resources: %s (%s without labels)   enabled APIs: %s", sn$resources %||% 0, sn$unlabelled %||% 0, sn$apis %||% 0),
    sprintf("  Security findings: %s (public: %s, keys older than %s days: %s, owners: %s)", sn$findings %||% 0, sn$public %||% 0, s$key_days %||% 90, sn$old_keys %||% 0, sn$owners %||% 0),
    sprintf("  Possible savings: %s recommendation(s), %s per month", sn$recs %||% 0, m(sn$savings)), "",
    sprintf("LIBRARY: %d card(s) to review, %d decision(s) to check today", as.integer(due$cards), as.integer(due$decisions)), "",
    "SCHEDULED TASKS",
    vapply(seq_len(nrow(AUTO_TASKS)), function(i) sprintf("  %s: %s", AUTO_TASKS$title[i], if (auto_on(AUTO_TASKS$id[i], s)) (auto_result(AUTO_TASKS$id[i], s) %|g|% "not run yet") else "off"), ""), "",
    sprintf("APP: %d error line(s) in this session's log", session_error_count())), collapse = "\n")
}
