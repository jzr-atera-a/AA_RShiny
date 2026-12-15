# R/app_extras.R
# App-wide extras (same as the Android app's lib/ui/app_extras.dart + lib/core/version.dart): the version and its
# "What's new" note (shown once after an update), Search over every tab (magnifier in the top bar), the recent tabs of
# this session, and the plain-text Today summary (Today page "Save", weekly summary email).
# The Android app's App Lock is phone-only (the phone's screen lock); this app has only the Audit list.

APP_VERSION <- "1.4.7"

WHATS_NEW <- list(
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
