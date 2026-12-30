# modules/tools/admin.R - Admin: extract all course material into one readable text file per term.
# The engine is R/extract_engine.R; the run happens in a separate R process (tools/extract_worker.R via callr) so the
# app stays usable, and everything is checkpointed in <output>/_index (files.csv, units.csv, status.json, cache/).

ADMIN_LAST_FILE <- file.path(path.expand("~"), ".acfr_mphil_app", "last_index.txt")
admin_last_dir <- function() { if (file.exists(ADMIN_LAST_FILE)) { d <- trimws(readLines(ADMIN_LAST_FILE, warn = FALSE)[1]); if (dir.exists(d)) return(d) }
  ext_index_dir(ext_settings_default(APP_DIR)) }
admin_remember_dir <- function(d) { dir.create(dirname(ADMIN_LAST_FILE), showWarnings = FALSE, recursive = TRUE); writeLines(d, ADMIN_LAST_FILE) }
# ---- folder pickers (shinyFiles, as in the Atera Hub: Browse... opens a Windows-style folder explorer) ----------
ADMIN_GROUPS <- c("Modules", "Thesis", "Publications", "Other")
ADMIN_DIRS <- c("root", paste0("t_", ADMIN_GROUPS), "outdir")
# Windows drives, including virtual drives such as Google Drive for desktop (G:).
# The list comes from Windows itself (PowerShell, then fsutil), each with a time limit and no input attached, so it cannot
# freeze the app. Only if both fail are the letters A-Z checked. Nothing here lists whole folders, so offline network
# drives cannot block it. shinyFiles::getVolumes() is no longer used: on some Windows versions it misreads the drive
# list ("data length is not a sub-multiple ..." warning). Every step is written to the app log (R/app_log.R).
admin_cmd <- function(cmd, args, timeout = 8) {
  if (!requireNamespace("processx", quietly = TRUE)) { app_log("WARN", "processx not installed: cannot run ", cmd); return(character(0)) }
  r <- tryCatch(processx::run(cmd, args, timeout = timeout, error_on_status = FALSE, windows_hide_window = TRUE),
                error = function(e) { app_log("WARN", cmd, " could not run: ", conditionMessage(e)); NULL })
  if (is.null(r)) return(character(0))
  if (isTRUE(r$timeout)) { app_log("WARN", cmd, " did not answer within ", timeout, " s (skipped)"); return(character(0)) }
  strsplit(r$stdout, "\r?\n")[[1]]
}
admin_windows_drives <- function() {
  out <- character(0)
  ps <- admin_cmd("powershell", c("-NoProfile", "-NonInteractive", "-InputFormat", "None", "-Command",
                  "Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Root + '|' + $_.Description }"))
  for (ln in ps) { p <- strsplit(ln, "|", fixed = TRUE)[[1]]; root <- gsub("\\\\", "/", trimws(p[1]))
    if (!length(p) || !grepl("^[A-Za-z]:/?$", root)) next; root <- paste0(toupper(substr(root, 1, 1)), ":/")
    lab <- trimws(if (length(p) > 1) p[2] else ""); out[[if (nzchar(lab)) paste0(lab, " (", sub("/$", "", root), ")") else sub("/$", "", root)]] <- root }
  app_log("INFO", "PowerShell drives: ", if (length(out)) paste(names(out), collapse = ", ") else "none")
  if (!length(out)) {
    txt <- paste(admin_cmd("fsutil", c("fsinfo", "drives"), 5), collapse = " ")
    fs <- regmatches(txt, gregexpr("[A-Z]:\\\\", txt))[[1]]
    for (r in unique(fs)) { root <- paste0(substr(r, 1, 1), ":/"); out[[substr(r, 1, 2)]] <- root }
    app_log("INFO", "fsutil drives: ", if (length(out)) paste(names(out), collapse = ", ") else "none")
  }
  if (!length(out)) {
    for (L in LETTERS) { root <- paste0(L, ":/"); if (isTRUE(dir.exists(root)) || isTRUE(file.exists(root))) out[[paste0(L, ":")]] <- root }
    app_log("INFO", "Letter check drives: ", paste(names(out), collapse = ", "))
  }
  out
}
admin_volumes <- function() {
  if (!is.null(.admin_cache$vols)) return(.admin_cache$vols)
  v <- app_try("Finding drives and folders for Browse...", {
    home <- normalizePath(path.expand("~"), winslash = "/", mustWork = FALSE)
    fix <- function(x) gsub("\\\\", "/", x)
    if (.Platform$OS.type == "windows") {
      drives <- admin_windows_drives()
      up <- fix(Sys.getenv("USERPROFILE"))
      cloud <- character(0)
      for (i in seq_along(drives)) {                   # Google Drive for desktop: "My Drive" / "Shared drives" on its letter
        r <- drives[[i]]; L <- sub("/$", "", r); g <- grepl("google", names(drives)[i], ignore.case = TRUE)
        chk <- function(p) if (g) path_ok(p) else isTRUE(dir.exists(p))
        if (chk(paste0(r, "My Drive"))) cloud[[paste0("Google Drive - My Drive (", L, ")")]] <- paste0(r, "My Drive")
        if (chk(paste0(r, "Shared drives"))) cloud[[paste0("Google Drive - Shared drives (", L, ")")]] <- paste0(r, "Shared drives")
      }
      if (nzchar(up)) for (g in c("My Drive", "Google Drive", "GoogleDrive")) if (isTRUE(dir.exists(file.path(up, g)))) cloud[[paste0("Google Drive (", g, ")")]] <- file.path(up, g)
      od <- c(OneDrive = Sys.getenv("OneDrive"), `OneDrive (work)` = Sys.getenv("OneDriveCommercial")); od <- fix(od[nzchar(od)])
      extra <- c(od, if (nzchar(up)) c(Dropbox = file.path(up, "Dropbox"), Documents = file.path(up, "Documents"), Desktop = file.path(up, "Desktop")), Home = home)
      extra <- extra[vapply(extra, function(p) isTRUE(dir.exists(p)), TRUE)]
      v <- c(cloud, drives, extra)                     # drives reported by Windows are kept even if dir.exists() says no
    } else {
      v <- c(`Google Drive` = file.path(home, "Google Drive"), `Google Drive (CloudStorage)` = Sys.glob(file.path(home, "Library", "CloudStorage", "GoogleDrive-*"))[1],
             Home = home, Documents = file.path(home, "Documents"), Desktop = file.path(home, "Desktop"),
             Downloads = file.path(home, "Downloads"), OneDrive = file.path(home, "OneDrive"), Dropbox = file.path(home, "Dropbox"), Root = "/")
      if (dir.exists("/Volumes")) v <- c(v, Volumes = "/Volumes")
      v <- v[!is.na(v) & vapply(v, function(p) isTRUE(dir.exists(p)), TRUE)]
    }
    v <- v[!duplicated(v)]
    if (!length(v)) v <- c(Home = home)
    v
  }, fallback = c(Home = normalizePath(path.expand("~"), winslash = "/", mustWork = FALSE)))
  app_log("INFO", "Browse... locations: ", paste(sprintf("%s = %s", names(v), v), collapse = " | "))
  .admin_cache$vols <- v; v
}
.admin_cache <- new.env(parent = emptyenv())
ext_load_settings_limit <- function(dir) { f <- file.path(dir, "settings.json"); if (!file.exists(f)) return(10)
  tryCatch(jsonlite::read_json(f)$part_timeout_min %||% 10, error = function(e) 10) }
# plain-language reading of the process state: busy (CPU in use) vs waiting (no CPU: disk, Google Drive, LibreOffice)
admin_verdict <- function(pi, rate) {
  if (is.null(pi)) return("process check not available")
  if (!isTRUE(pi$alive)) return("the background process has stopped")
  if (length(pi$children) && any(grepl("soffice", pi$children, ignore.case = TRUE))) return("waiting for LibreOffice to convert an old Office file")
  if (is.null(rate) || is.na(rate)) return("measuring CPU use...")
  if (rate > 0.3) return(sprintf("working: busy processing this file (CPU %.0f%%)", 100 * rate))
  if (rate > 0.03) return(sprintf("working slowly (CPU %.0f%%): probably reading from a slow disk or Google Drive", 100 * rate))
  "waiting: not using CPU. Usually reading a file that Google Drive is downloading, or a locked / unreachable file"
}
admin_has_picker <- function() requireNamespace("shinyFiles", quietly = TRUE)
admin_dir_field <- function(ns, id, label, value = "", placeholder = "") {
  tags$div(class = "dir-field",
    tags$label(class = "control-label", `for` = ns(id), label),
    tags$div(class = "dir-row",
      tags$input(id = ns(id), type = "text", class = "form-control", value = value, placeholder = placeholder),
      if (admin_has_picker()) shinyFiles::shinyDirButton(ns(paste0("pick_", id)), "Browse...", paste("Select the", tolower(label)),
                                                         icon = icon("folder-open"), class = "btn-browse")))
}

# folder names -> course codes: the app's courses plus the Handbook core courses without written work
admin_course_dict <- function() {
  cs <- all_courses()
  d <- data.frame(code = vapply(cs, function(c0) c0$code, ""), title = vapply(cs, function(c0) c0$title, ""),
                  aliases = vapply(cs, function(c0) c0$aliases %||% "", ""), stringsAsFactors = FALSE)
  extra <- data.frame(code = c("THESIS", "ICRA", "MVD", "BES"),
                      title = c("Research thesis: Active Bayesian Learning of Dynamic Systems", "ICRA paper: Multi-Task Learning with Maximum Information Gain",
                                "PostDoc paper (Montevideo): Condition Monitoring of BLDC Motors", "PostDoc paper (Besancon): Bearing and Gear Fault Detection"),
                      aliases = c("thesis;research thesis;mphil thesis", "icra;multi-task;information gain", "montevideo;uruguay", "besancon;france"), stringsAsFactors = FALSE)
  d <- rbind(d, extra); d[!duplicated(d$code), ]
}
admin_code_title <- function(code) { d <- admin_course_dict(); t <- d$title[match(code, d$code)]; ifelse(is.na(t), "", t) }

admin_ui <- function(id) {
  ns <- NS(id); s0 <- ext_settings_default(APP_DIR)
  tagList(
    hero(kicker = "TOOLS \u00b7 EXTRACT MATERIAL", title = "Extract text and content from your folders",
         subtitle = paste("Point the app at the folders on this computer that hold the principles and theory of each module. Every PDF, Word, PowerPoint, Excel, text and image file is read",
                          "and written, folder by folder, into one readable text file per group (Modules, Thesis, Publications, Other), with tables, formulas, chart data and diagram structure. That text is then mapped to the modules.",
                          "The run is saved after every step, so you can pause, close the app and resume later."), colour = JBS$gold),
    fluidRow(
      jbs_box("1. Source folders", icon_name = "folder-open", width = 6,
        admin_dir_field(ns, "root", "Main MPhil folder (optional: the group folders are detected inside it)", placeholder = "C:/Users/<you>/OneDrive/MPhil"),
        fluidRow(column(6, admin_dir_field(ns, "t_Modules", "Modules folder (one sub-folder per module)", placeholder = ".../Modules")),
                 column(6, admin_dir_field(ns, "t_Thesis", "Thesis folder", placeholder = ".../Thesis"))),
        fluidRow(column(6, admin_dir_field(ns, "t_Publications", "Publications folder", placeholder = ".../Publications")),
                 column(6, admin_dir_field(ns, "t_Other", "Other material", placeholder = ".../Other"))),
        textInput(ns("ignore"), "Ignore folders containing (separate with ;)", s0$ignore),
        admin_dir_field(ns, "outdir", "Folder where the text files are saved", value = s0$output_dir),
        tags$p(class = "muted", "Each group folder can contain one sub-folder per module, chapter or paper; a sub-folder whose name matches a module (for example Module 1) is mapped to it. Sub-folders inside are read too.",
               " Google Drive: in Browse..., choose 'Google Drive - My Drive' at the top of the drive list (or the Google Drive letter, e.g. G:)."),
        actionButton(ns("scan"), "Scan folders", icon = icon("search"), class = "btn-gold")),
      jbs_box("2. Extraction settings", icon_name = "sliders-h", width = 6,
        checkboxGroupInput(ns("formats"), "File formats to read (unticked formats are skipped completely; press Scan folders after changing)",
                           choiceNames = unname(vapply(EXT_FORMATS, function(x) x$label, "")), choiceValues = names(EXT_FORMATS),
                           selected = unlist(s0$formats %||% ext_formats_default())),
        fluidRow(column(6, numericInput(ns("max_mb"), "Skip files larger than (MB, 0 = no limit)", value = s0$max_mb %||% 0, min = 0, step = 10)),
                 column(6, numericInput(ns("part_timeout"), "Time limit per step (minutes): a step taking longer is stopped and skipped", value = s0$part_timeout_min %||% 10, min = 1, step = 1))),
        tags$div(class = "offline-note", icon("lock"), tags$b(" Free and offline."),
                 " Only the text and structure stored inside your files is read: page text, headings, tables, equations, chart data,",
                 " diagram connections, speaker notes, formulas and picture alt text. No OCR, no AI, no internet, nothing leaves this computer."),
        checkboxInput(ns("visual_notes"), "Flag where pages and slides contain charts, diagrams, pictures or scans", TRUE),
        fluidRow(column(6, numericInput(ns("ppu"), "Pages per step (checkpoint)", s0$pages_per_unit, 1, 100)),
                 column(6, numericInput(ns("rows"), "Max rows per spreadsheet sheet", s0$max_rows, 20, 5000))),
        tags$p(class = "muted", "Scanned PDFs have no text layer, so their pages are flagged rather than read. Visual content is located and labelled",
               " so you know where to look in the original."),
        uiOutput(ns("tools_check")))),
    fluidRow(jbs_box("3. Folders found", icon_name = "list-check", width = 12,
      tags$p(class = "muted", "Double-click a cell in Code, Title or Include to correct the module a folder belongs to, or set Include to No to leave it out. ",
             "Changes are saved straight away."),
      DT::dataTableOutput(ns("map")))),
    fluidRow(jbs_box("4. Run", icon_name = "play-circle", width = 12,
      tags$div(class = "admin-actions",
        actionButton(ns("start"), "Start / resume", icon = icon("play"), class = "btn-gold"),
        actionButton(ns("pause"), "Pause", icon = icon("pause"), title = "Stops after the current step"),
        actionButton(ns("stopnow"), "Stop now", icon = icon("stop"), title = "Ends the background run immediately; the current step is redone on resume"),
        actionButton(ns("skipfile"), "Skip this file", icon = icon("forward"), title = "Ends the current step, marks this file as skipped and carries on with the next"),
        actionButton(ns("retry"), "Retry failed parts", icon = icon("redo")),
        actionButton(ns("assemble"), "Rebuild text files now", icon = icon("file-alt")),
        actionButton(ns("openf"), "Open output folder", icon = icon("folder")),
        tags$span(class = "admin-reset", checkboxInput(ns("confirm_reset"), "confirm", FALSE), actionButton(ns("reset"), "Reset index", icon = icon("trash")))),
      uiOutput(ns("overall")),
      uiOutput(ns("now")),
      uiOutput(ns("per_course")))),
    fluidRow(
      jbs_box("5. Text files", icon_name = "file-download", width = 7,
        uiOutput(ns("outputs")),
        selectInput(ns("pv_term"), "Preview", ADMIN_GROUPS),
        verbatimTextOutput(ns("preview"))),
      jbs_box("Log and failures", icon_name = "clipboard-list", width = 5,
        verbatimTextOutput(ns("log")), DT::dataTableOutput(ns("failed")),
        tags$h5(style = "margin-top:14px", "App log (start-up, Browse..., errors)"),
        tags$p(class = "muted", "Saved in ", tags$code(normalizePath(APP_LOG_FILE, winslash = "/", mustWork = FALSE)), ". If the app stops, its last lines show the last step."),
        actionButton(ns("applog_refresh"), "Refresh", icon = icon("sync"), class = "btn-sm"),
        verbatimTextOutput(ns("applog")))))
}

admin_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    rv <- reactiveValues(dir = admin_last_dir(), proc = NULL, insession = FALSE, tick = 0, msg = "")

    # restore folders and options from the last scan
    observe({
      st <- isolate(ext_load(rv$dir)); if (is.null(st)) return()
      s <- st$settings; updateTextInput(session, "root", value = s$root %||% "")
      updateNumericInput(session, "ppu", value = s$pages_per_unit %||% 6)
      for (t in names(s$terms)) updateTextInput(session, paste0("t_", t), value = s$terms[[t]] %||% "")
      updateTextInput(session, "ignore", value = s$ignore %||% ""); updateTextInput(session, "outdir", value = s$output_dir %||% "")
      updateCheckboxInput(session, "visual_notes", value = !identical(s$visual_notes, FALSE))
      updateCheckboxGroupInput(session, "formats", selected = unlist(s$formats %||% ext_formats_default())); updateNumericInput(session, "max_mb", value = s$max_mb %||% 0); updateNumericInput(session, "part_timeout", value = s$part_timeout_min %||% 10)
    })

    # Browse... buttons: a folder explorer over the drives, OneDrive, Documents and Desktop
    if (admin_has_picker()) {
      # shinyFiles 0.9.3 needs a plain named list of locations: given a function, it crashes as soon as a folder is
      # opened ("object of type 'closure' is not subsettable"). The list is worked out once per R session (about
      # 1-2 s; every Windows command used has a time limit), so this is safe at start-up.
      vols <- admin_volumes()
      for (fid in ADMIN_DIRS) local({
        f <- fid; btn <- paste0("pick_", f)
        shinyFiles::shinyDirChoose(input, btn, roots = vols, session = session, allowDirCreate = (f == "outdir"))
        observeEvent(input[[btn]], {
          if (is.integer(input[[btn]])) return()
          p <- tryCatch(as.character(shinyFiles::parseDirPath(vols, input[[btn]])), error = function(e) { app_log("ERROR", "Reading the picked folder failed: ", conditionMessage(e)); character(0) })
          app_log("INFO", "Browse... (", f, ") picked: ", if (length(p)) p else "nothing")
          if (!length(p) || !nzchar(p)) return()
          p <- gsub("(?<=.)/{2,}", "/", gsub("\\\\", "/", p), perl = TRUE)                 # keep a leading // only for Windows network shares
          if (.Platform$OS.type != "windows") p <- sub("^/{2,}", "/", p)
          updateTextInput(session, f, value = p)
          if (f == "root") for (t in ADMIN_GROUPS) {       # fill the term folders found inside
            hit <- list.dirs(p, recursive = FALSE); hit <- hit[grepl(t, basename(hit), ignore.case = TRUE)]
            if (length(hit)) updateTextInput(session, paste0("t_", t), value = hit[1])
          }
          if (f == "outdir") showNotification(paste("Text files will be saved in", p, "(press Scan folders to use it)."), type = "message")
        })
      })
    }
    observeEvent(input$outdir, { d <- file.path(input$outdir, "_index"); if (nzchar(input$outdir) && path_ok(d)) rv$dir <- d }, ignoreInit = TRUE)

    settings_now <- function() {
      s <- ext_settings_default(APP_DIR)
      s$root <- trimws(input$root); s$terms <- lapply(setNames(as.list(ADMIN_GROUPS), ADMIN_GROUPS), function(t) trimws(input[[paste0("t_", t)]]))
      s$ignore <- input$ignore; s$output_dir <- input$outdir; s$visual_notes <- isTRUE(input$visual_notes)
      s$formats <- as.list(input$formats %||% character(0)); s$max_mb <- input$max_mb %||% 0; s$part_timeout_min <- input$part_timeout %||% 10
      s$pages_per_unit <- input$ppu %||% 20; s$slides_per_unit <- max(5, round((input$ppu %||% 20) / 2)); s$max_rows <- input$rows %||% 250
      s$terms <- lapply(s$terms, function(p) gsub("\\\\", "/", p)); s$root <- gsub("\\\\", "/", s$root); s
    }
    running <- function() { st <- ext_read_status(rv$dir); ext_alive(st) || (!is.null(rv$proc) && rv$proc$is_alive()) || rv$insession }

    output$tools_check <- renderUI({
      so <- ext_soffice(ext_settings_default(APP_DIR))
      ok <- function(cond, label) tags$span(class = if (cond) "ok" else "no", icon(if (cond) "check" else "minus"), label)
      tags$div(class = "tool-checks",
        ok(requireNamespace("pdftools", quietly = TRUE) && requireNamespace("xml2", quietly = TRUE), " PDF and Office readers"),
        ok(nzchar(so), if (nzchar(so)) " LibreOffice (old .doc/.ppt files)" else " LibreOffice not found: old .doc/.ppt files are listed only (optional)"),
        ok(requireNamespace("callr", quietly = TRUE), " background run"))
    })

    # ---- scan -------------------------------------------------------------------------------------------------------
    observeEvent(input$scan, {
      if (running()) { showNotification("Pause the run before scanning again.", type = "warning"); return() }
      s <- settings_now()
      if (!length(s$formats)) { showNotification("Tick at least one file format.", type = "error"); return() }
      if (!any(nzchar(unlist(s$terms))) && !nzchar(s$root)) { showNotification("Enter at least one folder.", type = "error"); return() }
      app_log("INFO", "Scan folders: root = '", s$root, "'; terms = ", paste(sprintf("%s='%s'", names(s$terms), unlist(s$terms)), collapse = ", "), "; output = '", s$output_dir, "'")
      bad <- unlist(Filter(function(p) nzchar(p) && !path_ok(p), c(s$root, unlist(s$terms))))
      if (length(bad)) { app_log("WARN", "Folder not found: ", paste(bad, collapse = ", ")); showNotification(paste("Folder not found:", paste(bad, collapse = ", ")), type = "error", duration = 10); return() }
      dir <- file.path(s$output_dir, "_index"); rv$dir <- dir; admin_remember_dir(dir)
      withProgress(message = "Scanning folders (counting pages and slides)...", value = 0.3, {
        plan <- app_try("Scanning the folders", ext_scan(s, admin_course_dict()), fallback = list())
      })
      if (is.null(plan$files)) {
        sk <- plan$skipped; skt <- if (length(sk)) paste(paste0(names(sk), ": ", sk), collapse = ", ") else "none"
        nf <- length(unique(plan$folders))
        msg <- if (!nf) "No folder could be opened: check the main folder or the group folders." else
          sprintf("No readable files in the %d folder(s) examined (every sub-folder is searched). Files skipped by the format and size settings: %s. Tick more formats in 2. Extraction settings if needed.", nf, skt)
        app_log("WARN", "Scan found no files. Folders examined: ", paste(unique(plan$folders), collapse = " | "), " | skipped: ", skt)
        showNotification(msg, type = "warning", duration = 15); return() }
      old <- ext_load(dir); if (!is.null(old)) plan <- ext_merge(old, plan)
      cm <- unique(plan$files[, c("term", "course_folder", "code")]); cm$title <- admin_code_title(cm$code); cm$include <- "Yes"
      if (!is.null(old$course_map)) for (i in seq_len(nrow(cm))) {
        j <- which(old$course_map$term == cm$term[i] & old$course_map$course_folder == cm$course_folder[i])
        if (length(j)) cm[i, c("code", "title", "include")] <- old$course_map[j[1], c("code", "title", "include")]
      }
      ext_save_plan(dir, plan, s, cm); ext_write_status(dir, state = if (all(plan$units$status != "pending")) "finished" else "ready", current = "")
      ext_log(dir, "scan: ", nrow(plan$files), " files, ", nrow(plan$units), " steps")
      rv$tick <- rv$tick + 1
      showNotification(sprintf("Found %d files in %d folders.", nrow(plan$files), nrow(cm)), type = "message")
      sk <- plan$skipped; sk_txt <- if (length(sk)) paste(sprintf("%s %s", sk, names(sk)), collapse = ", ") else "none"
      app_log("INFO", sprintf("Scan finished: %d files in %d folders; formats: %s; skipped: %s", nrow(plan$files), nrow(cm), paste(unlist(s$formats), collapse = ", "), sk_txt))
      message("[MPhil extract] scan: ", nrow(plan$files), " files to read; skipped files: ", sk_txt)
      if (length(sk)) showNotification(paste("Skipped (format not ticked or too large):", sk_txt), type = "message", duration = 12)
      ng <- sum(plan$files$kind == "gnative")
      if (ng) showNotification(sprintf(paste("%d Google Docs/Sheets/Slides files found. Their content is online only, so they cannot be read offline:",
                                             "open each one and use File > Download (.docx, .xlsx, .pptx or .pdf) into the same folder, then scan again.",
                                             "See the last column of the folders table."), ng), type = "warning", duration = 20)
    })

    # ---- course map -----------------------------------------------------------------------------------------------
    map_df <- reactive({
      rv$tick; pr <- prog(); st <- ext_load(rv$dir); if (is.null(st)) return(NULL)
      cm <- st$course_map; fl <- st$files; u <- st$units
      cm$files <- vapply(seq_len(nrow(cm)), function(i) sum(fl$term == cm$term[i] & fl$course_folder == cm$course_folder[i]), 0)
      cm$pages <- vapply(seq_len(nrow(cm)), function(i) sum(fl$n[fl$term == cm$term[i] & fl$course_folder == cm$course_folder[i]], na.rm = TRUE), 0)
      cm$est <- vapply(seq_len(nrow(cm)), function(i) { ids <- fl$file_id[fl$term == cm$term[i] & fl$course_folder == cm$course_folder[i]]; ext_fmt_secs(sum(u$est[u$file_id %in% ids])) }, "")
      cm$gfiles <- vapply(seq_len(nrow(cm)), function(i) sum(fl$kind[fl$term == cm$term[i] & fl$course_folder == cm$course_folder[i]] == "gnative"), 0)
      cm
    })
    output$map <- DT::renderDataTable({
      d <- map_df(); if (is.null(d)) return(DT::datatable(data.frame(Message = "Scan the folders to list what they contain."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(d, rownames = FALSE, editable = list(target = "cell", disable = list(columns = c(0, 1, 5, 6, 7, 8))),
                    colnames = c("Group", "Folder", "Code", "Title", "Include", "Files", "Pages/slides", "Estimated time", "Google files to download"),
                    options = list(pageLength = 25, dom = "tip", ordering = FALSE))
    })
    observeEvent(input$map_cell_edit, {
      e <- input$map_cell_edit; st <- ext_load(rv$dir); if (is.null(st)) return()
      cm <- st$course_map; col <- c("term", "course_folder", "code", "title", "include")[e$col + 1]
      if (is.na(col) || !col %in% c("code", "title", "include")) return()
      v <- trimws(e$value); if (col == "code") { v <- toupper(v); if (!nzchar(cm$title[e$row])) cm$title[e$row] <- admin_code_title(v) }
      if (col == "include") v <- if (toupper(v) %in% c("NO", "N", "FALSE", "0")) "No" else "Yes"
      cm[e$row, col] <- v; utils::write.csv(cm, file.path(rv$dir, "course_map.csv"), row.names = FALSE); rv$tick <- rv$tick + 1
    })

    # ---- run control -------------------------------------------------------------------------------------------------
    start_worker <- function(note = "Extraction started. You can keep using the app; progress updates here.") {
      st <- ext_load(rv$dir); if (is.null(st)) { showNotification("Scan the folders first.", type = "error"); return(invisible(FALSE)) }
      s <- st$settings; s$visual_notes <- isTRUE(input$visual_notes); s$max_rows <- input$rows %||% s$max_rows; s$part_timeout_min <- input$part_timeout %||% s$part_timeout_min %||% 10
      jsonlite::write_json(s, file.path(rv$dir, "settings.json"), auto_unbox = TRUE, pretty = TRUE)
      unlink(file.path(rv$dir, "pause.flag"))
      if (requireNamespace("callr", quietly = TRUE)) {
        logf <- file.path(rv$dir, "worker_output.txt")
        rv$proc <- callr::r_bg(function(app, idx) { setwd(app); source("R/extract_engine.R")
                                 tryCatch(ext_run(idx), error = function(e) { ext_write_status(idx, state = "error", message = conditionMessage(e)); ext_log(idx, "ERROR ", conditionMessage(e)) }) },
                               args = list(app = APP_DIR, idx = normalizePath(rv$dir, winslash = "/")),
                               supervise = FALSE, stdout = logf, stderr = logf)
        app_log("INFO", "Extraction started in the background (process ", rv$proc$get_pid(), "); its own log: ", file.path(rv$dir, "log.txt"))
      } else { rv$insession <- TRUE; ext_write_status(rv$dir, state = "running", pid = Sys.getpid()) }
      if (nzchar(note)) showNotification(note, type = "message")
      invisible(TRUE)
    }
    # end the background run at once (used by Stop now, Skip this file and the time limit)
    kill_worker <- function(why) {
      st <- ext_read_status(rv$dir); pid <- suppressWarnings(as.integer(st$pid %||% NA)); done <- FALSE
      if (!is.null(rv$proc) && rv$proc$is_alive()) { rv$proc$kill_tree(); done <- TRUE }
      if (!done && !is.na(pid) && pid != Sys.getpid()) {
        done <- tryCatch({ if (requireNamespace("ps", quietly = TRUE)) { h <- ps::ps_handle(pid); for (k in ps::ps_children(h, recursive = TRUE)) try(ps::ps_kill(k), silent = TRUE); ps::ps_kill(h) } else tools::pskill(pid); TRUE },
                         error = function(e) FALSE)
      }
      rv$insession <- FALSE; rv$proc <- NULL
      ext_write_status(rv$dir, state = "paused", current = "", current_sub = "")
      ext_log(rv$dir, "STOPPED: ", why); app_log("WARN", "Extraction stopped: ", why)
      invisible(st)
    }
    observeEvent(input$start, {
      if (running()) { showNotification("Extraction is already running.", type = "warning"); return() }
      start_worker()
    })
    observeEvent(input$stopnow, {
      if (!running()) { showNotification("Nothing is running.", type = "message"); return() }
      kill_worker("Stop now pressed (the step in progress will be redone on resume)")
      showNotification("Stopped. Everything finished so far is saved. Press Start / resume to carry on.", type = "message")
    })
    observeEvent(input$skipfile, {
      st <- ext_read_status(rv$dir)
      if (!running() || !nzchar(st$current_file_id %||% "")) { showNotification("Nothing is running.", type = "message"); return() }
      kill_worker(paste0("Skip this file pressed: ", st$current %||% ""))
      u <- utils::read.csv(file.path(rv$dir, "units.csv"), stringsAsFactors = FALSE, colClasses = "character")
      n <- ext_fail_units(rv$dir, u$unit_id[u$file_id == st$current_file_id], "skipped by user (Skip this file)")
      start_worker(paste0("File skipped (", n, " step(s) marked as failed; 'Retry failed parts' would try it again). Carrying on with the next file."))
    })
    # fallback without callr: one step at a time inside the app
    observe({
      if (!rv$insession) return()
      invalidateLater(100)
      res <- isolate(ext_run(rv$dir, max_units = 1))
      if (!identical(res, "stopped")) isolate(rv$insession <- FALSE)
    })
    observeEvent(input$pause, {
      file.create(file.path(rv$dir, "pause.flag")); rv$insession <- FALSE; app_log("INFO", "Pause pressed")
      showNotification("Pausing after the current step. Everything done so far is saved.", type = "message")
    })
    observeEvent(input$retry, {
      if (running()) { showNotification("Pause first.", type = "warning"); return() }
      f <- file.path(rv$dir, "units.csv"); if (!file.exists(f)) return()
      u <- utils::read.csv(f, stringsAsFactors = FALSE, colClasses = "character"); n <- sum(u$status == "failed"); u$status[u$status == "failed"] <- "pending"
      utils::write.csv(u, f, row.names = FALSE); rv$tick <- rv$tick + 1; showNotification(paste(n, "failed parts set to run again. Press Start."), type = "message")
    })
    observeEvent(input$assemble, { w <- ext_assemble(rv$dir); rv$tick <- rv$tick + 1; showNotification(paste("Rebuilt", length(w), "text files."), type = "message") })
    observeEvent(input$openf, { d <- dirname(rv$dir); if (path_ok(d)) utils::browseURL(d) else showNotification("Nothing written yet.", type = "warning") })
    observeEvent(input$reset, {
      if (!isTRUE(input$confirm_reset)) { showNotification("Tick 'confirm' to reset the index.", type = "warning"); return() }
      if (running()) { showNotification("Pause first.", type = "warning"); return() }
      unlink(rv$dir, recursive = TRUE); updateCheckboxInput(session, "confirm_reset", value = FALSE); rv$tick <- rv$tick + 1
      showNotification("Index cleared. The text files already written were kept.", type = "message")
    })

    # ---- live progress (polls the record index) ------------------------------------------------------------------------
    prog <- reactivePoll(1500, session, checkFunc = function() {
      paste(file.mtime(file.path(rv$dir, c("units.csv", "status.json", "course_map.csv"))), collapse = "|")
    }, valueFunc = function() list(p = ext_progress(rv$dir), s = ext_read_status(rv$dir)))

    output$overall <- renderUI({
      rv$tick; x <- prog(); p <- x$p; s <- x$s
      if (is.null(p)) return(tags$p(class = "muted", "No scan yet."))
      alive <- ext_alive(s); state <- s$state %||% "ready"
      if (identical(state, "running") && !alive) state <- "stopped (no heartbeat: press Start / resume)"
      tags$div(class = "admin-overall",
        tags$div(class = "ao-top",
          tags$span(class = paste0("state-pill st-", gsub("[^a-z]", "", tolower(strsplit(state, " ")[[1]][1]))), toupper(strsplit(state, " ")[[1]][1])),
          tags$span(class = "ao-pct", sprintf("%.1f%%", p$pct)),
          tags$span(class = "ao-eta", icon("clock"), " Remaining: ", tags$b(if (p$pct >= 100) "done" else ext_fmt_secs(p$eta)), "   ",
                    icon("stopwatch"), " Processing time so far: ", ext_fmt_secs(p$elapsed))),
        tags$div(class = "prog big", tags$div(class = paste("prog-fill", if (p$pct >= 100) "full"), style = sprintf("width:%.1f%%", p$pct))),
        tags$div(class = "ao-stats",
          sprintf("Files %d / %d  \u00b7  Steps %d / %d  \u00b7  Failed %d  \u00b7  Last heartbeat %s", p$files_done, p$files, p$units_done, p$units, p$failed, s$heartbeat %||% "-")),
        if (nzchar(s$current %||% "")) tags$div(class = "ao-current", icon("cog", class = if (alive) "fa-spin"), " ", s$current_term %||% "", " \u203a ", s$current_course %||% "", " \u203a ", s$current),
        if (identical(s$state, "error")) tags$div(class = "ao-error", icon("exclamation-triangle"), " ", s$message %||% ""))
    })
    output$now <- renderUI({
      invalidateLater(1500)
      st <- ext_read_status(rv$dir); if (!identical(st$state, "running")) return(NULL)
      h <- rv$health; pi <- h$pi
      el <- if (!is.null(st$step_started)) as.numeric(difftime(Sys.time(), as.POSIXct(st$step_started), units = "secs")) else NA
      sel <- if (!is.null(st$sub_started)) as.numeric(difftime(Sys.time(), as.POSIXct(st$sub_started), units = "secs")) else NA
      lim <- 60 * (suppressWarnings(as.numeric(ext_load_settings_limit(rv$dir))) %||% 10)
      lg <- file.path(rv$dir, "log.txt"); last <- if (file.exists(lg)) tail(readLines(lg, warn = FALSE), 8) else character(0)
      cls <- if (is.na(el)) "" else if (el > lim * 0.5) "now-bad" else if (el > 60) "now-warn" else "now-ok"
      tags$div(class = paste("admin-now", cls),
        tags$div(class = "now-h", icon("heartbeat"), " What is happening now"),
        tags$table(class = "kv-table",
          tags$tr(tags$td("Current file"), tags$td(st$current %||% "-")),
          tags$tr(tags$td("Doing"), tags$td(st$current_sub %||% "-", if (!is.na(sel)) tags$span(class = "muted", paste0("  (", ext_fmt_secs(sel), ")")))),
          tags$tr(tags$td("This step running for"), tags$td(tags$b(if (is.na(el)) "-" else ext_fmt_secs(el)), tags$span(class = "muted", paste0("  (limit ", ext_fmt_secs(lim), ", then it is skipped automatically)")))),
          tags$tr(tags$td("Background process"), tags$td(
            if (is.null(pi)) "not checked (install the 'ps' package to see this)"
            else if (!isTRUE(pi$alive)) tags$b(style = "color:#C0392B", "NOT RUNNING - press Start / resume")
            else sprintf("running (process %s) \u00b7 CPU %s \u00b7 memory %s MB%s", pi$pid, if (is.na(h$rate %||% NA)) "measuring..." else sprintf("%.0f%%", 100 * h$rate),
                         pi$mem_mb, if (length(pi$children)) paste0(" \u00b7 helper: ", paste(unique(pi$children), collapse = ", ")) else ""))),
          tags$tr(tags$td("Verdict"), tags$td(tags$b(admin_verdict(pi, h$rate))))),
        tags$details(tags$summary("Last log lines"), tags$pre(class = "now-log", paste(last, collapse = "\n"))))
    })
    output$per_course <- renderUI({
      p <- prog()$p; if (is.null(p)) return(NULL)
      tags$div(class = "admin-courses", lapply(split(p$per, factor(p$per$term, levels = unique(p$per$term))), function(d)
        tags$div(class = "ac-term", tags$div(class = "ac-term-h", style = paste0("color:", TERM_COL[[tolower(d$term[1])]] %||% JBS$gold), d$term[1]),
          lapply(seq_len(nrow(d)), function(i) tags$div(class = "ac-row",
            tags$div(class = "ac-label", d$label[i], tags$span(class = "ac-files", sprintf(" %d/%d files", d$files_done[i], d$files[i]))),
            tags$div(class = "prog", tags$div(class = paste("prog-fill", if (d$pct[i] >= 100) "full"), style = sprintf("width:%.1f%%", d$pct[i]))),
            tags$div(class = "ac-pct", sprintf("%.0f%%", d$pct[i]), if (d$failed[i] > 0) tags$span(class = "ac-fail", paste0(" \u00b7 ", d$failed[i], " failed")),
                     if (d$pct[i] < 100) tags$span(class = "ac-eta", paste0(" \u00b7 ", ext_fmt_secs(d$eta[i]))))))))) 
    })
    output$outputs <- renderUI({
      prog(); d <- dirname(rv$dir); terms <- ADMIN_GROUPS
      tags$table(class = "kv-table", lapply(terms, function(t) {
        f <- file.path(d, paste0("USYD_MPhil_", t, "_content.txt"))
        tags$tr(tags$th(t), tags$td(if (file.exists(f)) paste0(basename(f), " \u00b7 ", ext_size(file.size(f)), " \u00b7 ", format(file.mtime(f), "%d %b %H:%M")) else "not written yet"),
                tags$td(if (file.exists(f)) downloadLink(session$ns(paste0("dl_", t)), tagList(icon("download"), " Download"))))
      }))
    })
    for (t in ADMIN_GROUPS) local({ tt <- t
      output[[paste0("dl_", tt)]] <- downloadHandler(filename = function() paste0("USYD_MPhil_", tt, "_content.txt"),
        content = function(file) file.copy(file.path(dirname(rv$dir), paste0("USYD_MPhil_", tt, "_content.txt")), file))
    })
    output$preview <- renderText({
      prog(); f <- file.path(dirname(rv$dir), paste0("USYD_MPhil_", input$pv_term, "_content.txt"))
      if (!file.exists(f)) return("Not written yet.")
      x <- readLines(f, n = 120, warn = FALSE, encoding = "UTF-8"); paste(c(x, "...", sprintf("[%s lines in total]", length(readLines(f, warn = FALSE)))), collapse = "\n")
    })
    # ---- live console output: the background run writes to <output>/_index/log.txt; every new line is printed
    # in the R / RStudio console, plus a warning every 30 s when one step takes long, and a message if the
    # background process ends unexpectedly.
    con <- new.env(); con$dir <- NULL; con$pos <- 0; con$warned <- 0; con$last_state <- ""; con$rate <- NA; con$cpu_prev <- NULL; con$t_prev <- 0; con$pid <- NA
    rv$health <- NULL
    say <- function(...) message("[MPhil extract] ", ...)
    observe({
      invalidateLater(1000)
      dir <- rv$dir; f <- file.path(dir, "log.txt")
      isolate({
        if (!identical(con$dir, dir)) { con$dir <- dir; con$pos <- if (file.exists(f)) file.size(f) else 0
          st0 <- ext_read_status(dir); if (!is.null(st0$state)) say("watching ", normalizePath(dir, winslash = "/", mustWork = FALSE), " (state: ", st0$state, ")") }
        if (file.exists(f) && file.size(f) > con$pos) {
          cn <- file(f, "rb"); seek(cn, con$pos); txt <- rawToChar(readBin(cn, "raw", file.size(f) - con$pos)); close(cn)
          con$pos <- file.size(f)
          for (ln in strsplit(txt, "\r?\n")[[1]]) if (nzchar(ln)) say(ln)
          con$warned <- 0
        }
        st <- ext_read_status(dir); state <- st$state %||% ""
        # health of the background process: alive, CPU use since the last check, memory, child processes
        pi <- if (identical(state, "running")) ext_proc_info(st$pid) else NULL
        if (!is.null(pi) && isTRUE(pi$alive)) {
          now <- as.numeric(Sys.time())
          if (!is.null(con$cpu_prev) && identical(con$pid, pi$pid) && now > con$t_prev) con$rate <- (pi$cpu - con$cpu_prev) / (now - con$t_prev)
          con$cpu_prev <- pi$cpu; con$t_prev <- now; con$pid <- pi$pid
        }
        rv$health <- list(pi = pi, rate = con$rate, at = Sys.time())
        if (identical(state, "running") && !is.null(st$step_started)) {
          el <- as.numeric(difftime(Sys.time(), as.POSIXct(st$step_started), units = "secs"))
          if (el >= 30 * (con$warned + 1)) { con$warned <- con$warned + 1
            say(sprintf("still on the same step for %s: %s | now: %s | %s%s", ext_fmt_secs(el), st$current %||% "", st$current_sub %||% "-",
                        admin_verdict(pi, con$rate),
                        if (el > 300) " | if this does not change, press 'Skip this file' (or wait: the time limit skips it automatically)." else "")) }
          lim <- 60 * (suppressWarnings(as.numeric(ext_load_settings_limit(dir))) %||% 10)
          if (el > lim && !isTRUE(con$killing)) {           # time limit: stop the stuck step, mark it failed, carry on
            con$killing <- TRUE
            say(sprintf("TIME LIMIT: '%s' has been running for %s (limit %s). Stopping it, marking it as failed and carrying on with the next file.",
                        st$current %||% "", ext_fmt_secs(el), ext_fmt_secs(lim)))
            kill_worker(paste0("time limit reached on ", st$current %||% ""))
            if (nzchar(st$current_unit %||% "")) ext_fail_units(dir, st$current_unit, sprintf("stopped after %s: over the time limit of %s per step", ext_fmt_secs(el), ext_fmt_secs(lim)))
            start_worker("A step went over the time limit and was skipped; the run carries on.")
            con$killing <- FALSE; con$warned <- 0
          }
        }
        dead <- identical(state, "running") && ((!is.null(rv$proc) && !rv$proc$is_alive()) || (!is.null(pi) && !isTRUE(pi$alive)))
        if (dead) {
          say("the background process is no longer running (it crashed or was closed). Finished work is saved; press Start / resume to carry on. Its last output:")
          wo <- file.path(dir, "worker_output.txt")
          if (file.exists(wo)) { wl <- readLines(wo, warn = FALSE); nf <- sum(grepl("No display font", wl))
            wl <- wl[!grepl("No display font|^PDF error: (Invalid|Couldn't|Unknown)", wl)]
            if (nf) say("   (", nf, " harmless 'No display font' messages from the PDF reader hidden)")
            for (ln in tail(wl, 15)) say("   ", ln)
            lg <- file.path(dir, "log.txt"); if (file.exists(lg)) { say("last steps in the run log:"); for (ln in tail(readLines(lg, warn = FALSE), 5)) say("   ", ln) } }
          app_log("ERROR", "Extraction process ended unexpectedly; see ", wo); rv$proc <- NULL
          ext_write_status(dir, state = "paused", message = "The background process ended unexpectedly; press Start / resume."); ext_log(dir, "background process ended unexpectedly")
        }
        if (!identical(state, con$last_state)) { if (nzchar(con$last_state) && nzchar(state)) say("state: ", con$last_state, " -> ", state); con$last_state <- state }
      })
    })
    output$applog <- renderText({ input$applog_refresh; paste(app_log_tail(25), collapse = "\n") })
    output$log <- renderText({ prog(); f <- file.path(rv$dir, "log.txt"); if (!file.exists(f)) return("No activity yet."); paste(tail(readLines(f, warn = FALSE), 14), collapse = "\n") })
    output$failed <- DT::renderDataTable({
      p <- prog()$p; d <- if (is.null(p) || !nrow(p$failed_units)) data.frame(Failed = "None") else p$failed_units
      DT::datatable(d, rownames = FALSE, options = list(dom = "tp", pageLength = 5))
    })
  })
}
