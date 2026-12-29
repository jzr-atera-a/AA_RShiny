# modules/admin.R - Extraer material (same tool as the JBS MBA app Admin): extract all course material into ONE readable
# text file per semester. It does not write anything into the course tabs.
# The engine is R/extract_engine.R; the run happens in a separate R process (tools/extract_worker.R via callr) so the
# app stays usable, and everything is checkpointed in <output>/_index (files.csv, units.csv, status.json, cache/).

ADMIN_LAST_FILE <- file.path(path.expand("~"), ".tec_imt_app", "last_index.txt")
admin_last_dir <- function() { if (file.exists(ADMIN_LAST_FILE)) { d <- trimws(readLines(ADMIN_LAST_FILE, warn = FALSE)[1]); if (dir.exists(d)) return(d) }
  ext_index_dir(ext_settings_default(APP_DIR)) }
admin_remember_dir <- function(d) { dir.create(dirname(ADMIN_LAST_FILE), showWarnings = FALSE, recursive = TRUE); writeLines(d, ADMIN_LAST_FILE) }
# ---- folder pickers (shinyFiles, as in the Atera Hub: Browse... opens a Windows-style folder explorer) ----------
ADMIN_DIRS <- c("root", paste0("t_", EXT_TERM_IDS), "outdir")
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
  if (is.null(pi)) return("revisi\u00f3n del proceso no disponible")
  if (!isTRUE(pi$alive)) return("el proceso en segundo plano se detuvo")
  if (length(pi$children) && any(grepl("soffice", pi$children, ignore.case = TRUE))) return("esperando a que LibreOffice convierta un archivo antiguo de Office")
  if (is.null(rate) || is.na(rate)) return("midiendo el uso de CPU...")
  if (rate > 0.3) return(sprintf("trabajando: procesando este archivo (CPU %.0f%%)", 100 * rate))
  if (rate > 0.03) return(sprintf("trabajando lento (CPU %.0f%%): probablemente leyendo de un disco lento o de Google Drive", 100 * rate))
  "esperando: sin uso de CPU. Normalmente es un archivo que Google Drive est\u00e1 descargando, o un archivo bloqueado o inaccesible"
}
ADMIN_STATE_ES <- list(ready = "listo", running = "en curso", paused = "en pausa", finished = "terminado", stopped = "detenido", error = "error")
tec_say <- function(...) cat("[TEC extract] ", ..., "\n", sep = "")   # stdout: console and Depuracion
admin_has_picker <- function() requireNamespace("shinyFiles", quietly = TRUE)
admin_dir_field <- function(ns, id, label, value = "", placeholder = "") {
  tags$div(class = "dir-field",
    tags$label(class = "control-label", `for` = ns(id), label),
    tags$div(class = "dir-row",
      tags$input(id = ns(id), type = "text", class = "form-control", value = value, placeholder = placeholder),
      if (admin_has_picker()) shinyFiles::shinyDirButton(ns(paste0("pick_", id)), "Examinar\u2026", paste("Elige:", tolower(label)),
                                                         icon = icon("folder-open"), class = "btn-browse")))
}

# folder names -> course ids: every course of plan IMT04 (clave, Spanish name, English name)
admin_course_dict <- function() {
  cs <- PLAN$courses
  data.frame(code = vapply(cs, function(c0) c0$id, ""), title = vapply(cs, function(c0) c0$nombre, ""),
             aliases = vapply(cs, function(c0) paste(c(c0$clave, c0$en %||% ""), collapse = ";"), ""), stringsAsFactors = FALSE)
}
admin_code_title <- function(code) { d <- admin_course_dict(); t <- d$title[match(code, d$code)]; ifelse(is.na(t), "", t) }

admin_ui <- function(id) {
  ns <- NS(id); s0 <- ext_settings_default(APP_DIR)
  tagList(
    hero(kicker = "HERRAMIENTAS \u00b7 EXTRAER MATERIAL", num = "/ TXT", title = "Extraer el material de las materias",
         subtitle = paste("Indica las carpetas de las materias en esta computadora. Cada PDF, Word, PowerPoint, Excel, texto e imagen se lee",
                          "y se escribe, materia por materia, en un archivo de texto legible por semestre, con tablas, f\u00f3rmulas, datos de gr\u00e1ficas y estructura de diagramas.",
                          "El avance se guarda tras cada paso: puedes pausar, cerrar la app y reanudar despu\u00e9s. La app no cambia las pesta\u00f1as de las materias.")),
    fluidRow(
      column(6, pbox("1. Carpetas de origen", icon_name = "folder-open",
        admin_dir_field(ns, "root", "Carpeta principal de la carrera (opcional: las carpetas de semestre se detectan dentro)", placeholder = "C:/Users/<tu usuario>/OneDrive/IMT"),
        lapply(seq(1, length(EXT_TERMS), by = 2), function(k) fluidRow(lapply(k:min(k + 1, length(EXT_TERMS)), function(m)
          column(6, admin_dir_field(ns, paste0("t_", EXT_TERM_IDS[m]), paste("Carpeta de", if (m == 1) "Remedial" else EXT_TERMS[m]), placeholder = paste0(".../", EXT_TERMS[m])))))),
        textInput(ns("ignore"), "Ignorar carpetas que contengan (separa con ;)", s0$ignore),
        admin_dir_field(ns, "outdir", "Carpeta donde se guardan los archivos de texto", value = s0$output_dir),
        tags$p(class = "muted", "Cada carpeta de semestre debe tener una subcarpeta por materia (por ejemplo \u00abMA00841 Ecuaciones diferenciales\u00bb o solo el nombre). Tambi\u00e9n se leen las subcarpetas dentro de cada materia.",
               " Google Drive: en Examinar\u2026 elige \u00abGoogle Drive - My Drive\u00bb arriba de la lista de unidades (o la letra de Google Drive, p. ej. G:)."),
        actionButton(ns("scan"), "Explorar carpetas", icon = icon("search"), class = "btn-gold"))),
      column(6, pbox("2. Opciones de extracci\u00f3n", icon_name = "sliders-h",
        checkboxGroupInput(ns("formats"), "Formatos a leer (los no marcados se omiten por completo; pulsa Explorar carpetas despu\u00e9s de cambiarlos)",
                           choiceNames = unname(vapply(EXT_FORMATS, function(x) EXT_FORMAT_ES[[x$label]] %||% x$label, "")), choiceValues = names(EXT_FORMATS),
                           selected = unlist(s0$formats %||% ext_formats_default())),
        fluidRow(column(6, numericInput(ns("max_mb"), "Omitir archivos de m\u00e1s de (MB, 0 = sin l\u00edmite)", value = s0$max_mb %||% 0, min = 0, step = 10)),
                 column(6, numericInput(ns("part_timeout"), "L\u00edmite por paso (minutos): un paso m\u00e1s largo se detiene y se omite", value = s0$part_timeout_min %||% 10, min = 1, step = 1))),
        tags$div(class = "offline-note", icon("lock"), tags$b(" Gratis y sin conexi\u00f3n."),
                 " Solo se lee el texto y la estructura guardados en tus archivos: texto de p\u00e1ginas, t\u00edtulos, tablas, ecuaciones, datos de gr\u00e1ficas,",
                 " conexiones de diagramas, notas del orador, f\u00f3rmulas y texto alternativo de im\u00e1genes. Sin OCR, sin IA, sin internet; nada sale de esta computadora."),
        checkboxInput(ns("visual_notes"), "Se\u00f1alar p\u00e1ginas y diapositivas con gr\u00e1ficas, diagramas, im\u00e1genes o escaneos", TRUE),
        fluidRow(column(6, numericInput(ns("ppu"), "P\u00e1ginas por paso (punto de control)", s0$pages_per_unit, 1, 100)),
                 column(6, numericInput(ns("rows"), "M\u00e1ximo de filas por hoja de c\u00e1lculo (1 000 000 = todas)", s0$max_rows, 20, 1e7))),
        tags$p(class = "muted", "Los PDF escaneados no tienen capa de texto: sus p\u00e1ginas se se\u00f1alan en lugar de leerse. El contenido visual se localiza y se marca",
               " para que sepas d\u00f3nde verlo en el original."),
        uiOutput(ns("tools_check"))))),
    fluidRow(column(12, pbox("3. Materias encontradas", icon_name = "list-check",
      tags$p(class = "muted", "Haz doble clic en Clave, Materia o Incluir para corregir la materia de una carpeta, o escribe No en Incluir para dejarla fuera. ",
             "Los cambios se guardan al momento."),
      DT::dataTableOutput(ns("map"))))),
    fluidRow(column(12, pbox("4. Ejecutar", icon_name = "play-circle",
      tags$div(class = "admin-actions",
        actionButton(ns("start"), "Iniciar / reanudar", icon = icon("play"), class = "btn-gold"),
        actionButton(ns("runhere"), "Ejecutar en esta sesi\u00f3n", icon = icon("play-circle"), title = "Sin proceso aparte: la extracci\u00f3n corre dentro de esta sesi\u00f3n de R (paso a paso)"),
        actionButton(ns("pause"), "Pausar", icon = icon("pause"), title = "Se detiene al terminar el paso actual"),
        actionButton(ns("stopnow"), "Detener ya", icon = icon("stop"), title = "Termina el proceso en segundo plano de inmediato; el paso actual se repite al reanudar"),
        actionButton(ns("skipfile"), "Omitir este archivo", icon = icon("forward"), title = "Termina el paso actual, marca el archivo como omitido y sigue con el siguiente"),
        actionButton(ns("retry"), "Reintentar partes fallidas", icon = icon("redo")),
        actionButton(ns("assemble"), "Reconstruir archivos de texto", icon = icon("file-alt")),
        actionButton(ns("openf"), "Abrir carpeta de salida", icon = icon("folder")),
        tags$span(class = "admin-reset", checkboxInput(ns("confirm_reset"), "confirmar", FALSE), actionButton(ns("reset"), "Borrar \u00edndice", icon = icon("trash")))),
      uiOutput(ns("overall")),
      uiOutput(ns("now")),
      uiOutput(ns("per_course"))))),
    fluidRow(
      column(7, pbox("5. Archivos de texto", icon_name = "file-download",
        uiOutput(ns("outputs")),
        selectInput(ns("pv_term"), "Vista previa", EXT_TERMS),
        verbatimTextOutput(ns("preview")))),
      column(5, pbox("Registro y fallos", icon_name = "clipboard-list",
        verbatimTextOutput(ns("log")), DT::dataTableOutput(ns("failed")),
        tags$h5(style = "margin-top:14px", "Registro de la app (inicio, Examinar\u2026, errores)"),
        tags$p(class = "muted", "Se guarda en ", tags$code(normalizePath(APP_LOG_FILE, winslash = "/", mustWork = FALSE)), ". Si la app se detiene, sus \u00faltimas l\u00edneas muestran el \u00faltimo paso."),
        actionButton(ns("applog_refresh"), "Actualizar", icon = icon("sync"), class = "btn-sm"),
        verbatimTextOutput(ns("applog"))))))
}

EXT_FORMAT_ES <- list(
  "PDF (.pdf)" = "PDF (.pdf)",
  "Word (.docx .doc .rtf .odt .pages)" = "Word (.docx .doc .rtf .odt .pages)",
  "PowerPoint (.pptx .ppt .pps .odp .key)" = "PowerPoint (.pptx .ppt .pps .odp .key)",
  "Excel (.xlsx .xls .ods): models and data sheets" = "Excel (.xlsx .xls .ods): modelos y hojas de datos",
  "Text notes (.txt .md)" = "Notas de texto (.txt .md)",
  "Data and code (.csv .tsv .json .r .py .sql .tex .log)" = "Datos y c\u00f3digo (.csv .tsv .json .r .py .sql .tex .log)",
  "Web pages (.html .htm)" = "P\u00e1ginas web (.html .htm)",
  "Images (.png .jpg .svg ...): size and the text stored in the file" = "Im\u00e1genes (.png .jpg .svg ...): tama\u00f1o y el texto guardado en el archivo (t\u00edtulo, descripci\u00f3n, comentarios)",
  "Google Docs/Sheets/Slides links (.gdoc ...): listed with a download note" = "Enlaces de Google Docs/Sheets/Slides (.gdoc ...): se listan con nota de descarga",
  "Any other file: read as text, or the readable text inside it" = "Cualquier otro archivo (.m .c .ino .zip ...): se lee como texto o se extrae el texto legible que contiene")

admin_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    rv <- reactiveValues(dir = admin_last_dir(), proc = NULL, insession = FALSE, tick = 0, msg = "", started_at = NULL, restarts = list(), owned = FALSE)

    # restore folders and options from the last scan
    observe({
      st <- isolate(ext_load(rv$dir)); if (is.null(st)) return()
      s <- st$settings; updateTextInput(session, "root", value = s$root %||% "")
      updateNumericInput(session, "ppu", value = s$pages_per_unit %||% 6); updateNumericInput(session, "rows", value = max(s$max_rows %||% 1e6, 1e6))
      for (m in seq_along(EXT_TERMS)) updateTextInput(session, paste0("t_", EXT_TERM_IDS[m]), value = s$terms[[EXT_TERMS[m]]] %||% "")
      updateTextInput(session, "ignore", value = s$ignore %||% ""); updateTextInput(session, "outdir", value = s$output_dir %||% "")
      updateCheckboxInput(session, "visual_notes", value = !identical(s$visual_notes, FALSE))
      updateCheckboxGroupInput(session, "formats", selected = union(unlist(s$formats), ext_formats_default())); updateNumericInput(session, "max_mb", value = s$max_mb %||% 0); updateNumericInput(session, "part_timeout", value = s$part_timeout_min %||% 10)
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
          if (f == "root") for (m in seq_along(EXT_TERMS)) {                                # fill the semester folders found inside
            hit <- list.dirs(p, recursive = FALSE); hit <- hit[vapply(basename(hit), ext_term_dir_match, TRUE, t = EXT_TERMS[m])]
            if (length(hit)) updateTextInput(session, paste0("t_", EXT_TERM_IDS[m]), value = hit[1])
          }
          if (f == "outdir") showNotification(paste("Los archivos de texto se guardar\u00e1n en", p, "(pulsa Explorar carpetas para usarla)."), type = "message")
        })
      })
    }
    observeEvent(input$outdir, { d <- file.path(input$outdir, "_index"); if (nzchar(input$outdir) && path_ok(d)) rv$dir <- d }, ignoreInit = TRUE)

    settings_now <- function() {
      s <- ext_settings_default(APP_DIR)
      s$root <- trimws(input$root); s$terms <- stats::setNames(lapply(EXT_TERM_IDS, function(t) trimws(input[[paste0("t_", t)]] %||% "")), EXT_TERMS)
      s$ignore <- input$ignore; s$output_dir <- input$outdir; s$visual_notes <- isTRUE(input$visual_notes)
      s$formats <- as.list(input$formats %||% character(0)); s$max_mb <- input$max_mb %||% 0; s$part_timeout_min <- input$part_timeout %||% 10
      s$pages_per_unit <- input$ppu %||% 20; s$slides_per_unit <- max(5, round((input$ppu %||% 20) / 2)); s$max_rows <- input$rows %||% 1e6
      s$terms <- lapply(s$terms, function(p) gsub("\\\\", "/", p)); s$root <- gsub("\\\\", "/", s$root); s
    }
    running <- function() { st <- ext_read_status(rv$dir); ext_alive(st) || (!is.null(rv$proc) && rv$proc$is_alive()) || rv$insession }

    output$tools_check <- renderUI({
      so <- ext_soffice(ext_settings_default(APP_DIR))
      ok <- function(cond, label) tags$span(class = if (cond) "ok" else "no", icon(if (cond) "check" else "minus"), label)
      tags$div(class = "tool-checks",
        ok(requireNamespace("pdftools", quietly = TRUE) && requireNamespace("xml2", quietly = TRUE), " Lectores de PDF y Office"),
        ok(nzchar(so), if (nzchar(so)) " LibreOffice (archivos antiguos .doc/.ppt)" else " LibreOffice no encontrado: los .doc/.ppt antiguos solo se listan (opcional)"),
        ok(requireNamespace("callr", quietly = TRUE), " ejecuci\u00f3n en segundo plano"))
    })

    # ---- scan -------------------------------------------------------------------------------------------------------
    observeEvent(input$scan, {
      if (running()) { showNotification("Pausa la ejecuci\u00f3n antes de volver a explorar.", type = "warning"); return() }
      s <- settings_now()
      if (!length(s$formats)) { showNotification("Marca al menos un formato de archivo.", type = "error"); return() }
      if (!any(nzchar(unlist(s$terms))) && !nzchar(s$root)) { showNotification("Escribe al menos una carpeta.", type = "error"); return() }
      app_log("INFO", "Scan folders: root = '", s$root, "'; terms = ", paste(sprintf("%s='%s'", names(s$terms), unlist(s$terms)), collapse = ", "), "; output = '", s$output_dir, "'")
      bad <- unlist(Filter(function(p) nzchar(p) && !path_ok(p), c(s$root, unlist(s$terms))))
      if (length(bad)) { app_log("WARN", "Folder not found: ", paste(bad, collapse = ", ")); showNotification(paste("No se encontr\u00f3 la carpeta:", paste(bad, collapse = ", ")), type = "error", duration = 10); return() }
      dir <- file.path(s$output_dir, "_index"); rv$dir <- dir; admin_remember_dir(dir)
      withProgress(message = "Explorando carpetas (contando p\u00e1ginas y diapositivas)...", value = 0.3, {
        plan <- app_try("Scanning the folders", ext_scan(s, admin_course_dict()), fallback = list())
      })
      if (is.null(plan$files)) { showNotification("No se encontraron archivos en esas carpetas.", type = "warning"); return() }
      old <- ext_load(dir)
      if (!is.null(old) && !identical(old$settings$engine, EXT_ENGINE_VERSION)) {          # older readers: read everything again
        app_log("INFO", "Index made by older readers: every file will be read again with the full-text readers")
        showNotification("Los archivos ya extra\u00eddos con la versi\u00f3n anterior se leer\u00e1n de nuevo con los lectores completos.", type = "message", duration = 10)
        unlink(file.path(dir, "cache"), recursive = TRUE); unlink(file.path(dir, "tmp"), recursive = TRUE); old$units <- NULL; old$files <- NULL }
      if (!is.null(old$files)) plan <- ext_merge(old, plan)
      cm <- unique(plan$files[, c("term", "course_folder", "code")]); cm$title <- admin_code_title(cm$code); cm$include <- "S\u00ed"
      if (!is.null(old$course_map)) for (i in seq_len(nrow(cm))) {
        j <- which(old$course_map$term == cm$term[i] & old$course_map$course_folder == cm$course_folder[i])
        if (length(j)) cm[i, c("code", "title", "include")] <- old$course_map[j[1], c("code", "title", "include")]
      }
      ext_save_plan(dir, plan, s, cm); ext_write_status(dir, state = if (all(plan$units$status != "pending")) "finished" else "ready", current = "")
      ext_log(dir, "scan: ", nrow(plan$files), " files, ", nrow(plan$units), " steps")
      rv$tick <- rv$tick + 1
      showNotification(sprintf("Se encontraron %d archivos en %d carpetas de materias.", nrow(plan$files), nrow(cm)), type = "message")
      sk <- plan$skipped; sk_txt <- if (length(sk)) paste(sprintf("%s %s", sk, names(sk)), collapse = ", ") else "none"
      app_log("INFO", sprintf("Scan finished: %d files in %d course folders; formats: %s; skipped: %s", nrow(plan$files), nrow(cm), paste(unlist(s$formats), collapse = ", "), sk_txt))
      tec_say("scan: ", nrow(plan$files), " files to read; skipped files: ", sk_txt)
      if (length(sk)) showNotification(paste("Omitidos (formato no marcado o demasiado grandes):", sk_txt), type = "message", duration = 12)
      ng <- sum(plan$files$kind == "gnative")
      if (ng) showNotification(sprintf(paste("Se encontraron %d archivos de Google Docs/Sheets/Slides. Su contenido solo est\u00e1 en l\u00ednea y no se puede leer sin conexi\u00f3n:",
                                             "abre cada uno y usa Archivo > Descargar (.docx, .xlsx, .pptx o .pdf) en la misma carpeta de la materia y vuelve a explorar.",
                                             "Consulta la \u00faltima columna de la tabla de materias."), ng), type = "warning", duration = 20)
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
      d <- map_df(); if (is.null(d)) return(DT::datatable(data.frame(Mensaje = "Explora las carpetas para listar las materias."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(d, rownames = FALSE, editable = list(target = "cell", disable = list(columns = c(0, 1, 5, 6, 7, 8))),
                    colnames = c("Semestre", "Carpeta", "Clave", "Materia", "Incluir", "Archivos", "P\u00e1ginas/diapositivas", "Tiempo estimado", "Archivos de Google por descargar"),
                    options = list(pageLength = 25, dom = "tip", ordering = FALSE, language = list(info = "Mostrando _START_ a _END_ de _TOTAL_", infoEmpty = "Sin registros", emptyTable = "Sin datos", paginate = list(previous = "Anterior", `next` = "Siguiente"))))
    })
    observeEvent(input$map_cell_edit, {
      e <- input$map_cell_edit; st <- ext_load(rv$dir); if (is.null(st)) return()
      cm <- st$course_map; col <- c("term", "course_folder", "code", "title", "include")[e$col + 1]
      if (is.na(col) || !col %in% c("code", "title", "include")) return()
      v <- trimws(e$value); if (col == "code") { v <- toupper(v); if (!nzchar(cm$title[e$row])) cm$title[e$row] <- admin_code_title(v) }
      if (col == "include") v <- if (toupper(v) %in% c("NO", "N", "FALSE", "0")) "No" else "S\u00ed"
      cm[e$row, col] <- v; utils::write.csv(cm, file.path(rv$dir, "course_map.csv"), row.names = FALSE); rv$tick <- rv$tick + 1
    })

    # ---- run control -------------------------------------------------------------------------------------------------
    start_worker <- function(note = "Extracci\u00f3n iniciada. Puedes seguir usando la app; el avance se actualiza aqu\u00ed.") {
      st <- ext_load(rv$dir); if (is.null(st)) { showNotification("Primero explora las carpetas.", type = "error"); return(invisible(FALSE)) }
      if (!identical(st$settings$engine, EXT_ENGINE_VERSION)) { showNotification("Pulsa Explorar carpetas de nuevo: la exploraci\u00f3n se hizo con la versi\u00f3n anterior de los lectores.", type = "warning", duration = 12); return(invisible(FALSE)) }
      s <- st$settings; s$visual_notes <- isTRUE(input$visual_notes); s$max_rows <- input$rows %||% 1e6; s$max_cols <- max(as.numeric(s$max_cols %||% 0), 16384); s$max_formulas <- max(as.numeric(s$max_formulas %||% 0), 1e6); s$part_timeout_min <- input$part_timeout %||% s$part_timeout_min %||% 10
      jsonlite::write_json(s, file.path(rv$dir, "settings.json"), auto_unbox = TRUE, pretty = TRUE)
      unlink(file.path(rv$dir, "pause.flag")); rv$owned <- TRUE
      if (requireNamespace("callr", quietly = TRUE)) {
        logf <- file.path(rv$dir, "worker_output.txt")
        unlink(logf)
        rv$proc <- callr::r_bg(function(app, idx) {
                                 cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " worker process started (pid ", Sys.getpid(), ", R ", as.character(getRversion()), ")\n", sep = "", file = file.path(idx, "log.txt"), append = TRUE)
                                 res <- tryCatch({ setwd(app); source("R/extract_engine.R"); ext_run(idx) }, error = function(e) {
                                   cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " ERROR in the worker process: ", conditionMessage(e), "\n", sep = "", file = file.path(idx, "log.txt"), append = TRUE)
                                   try(jsonlite::write_json(list(state = "error", message = conditionMessage(e), heartbeat = format(Sys.time(), "%Y-%m-%d %H:%M:%S")), file.path(idx, "status.json"), auto_unbox = TRUE), silent = TRUE)
                                   "error" })
                                 res },
                               args = list(app = APP_DIR, idx = normalizePath(rv$dir, winslash = "/")),
                               supervise = FALSE, stdout = logf, stderr = logf)
        app_log("INFO", "Extraction started in the background (process ", rv$proc$get_pid(), "); its own log: ", file.path(rv$dir, "log.txt"))
        tec_say("background process ", rv$proc$get_pid(), " started; waiting for it to report")
        rv$started_at <- Sys.time()
      } else { rv$owned <- FALSE; showNotification("Falta el paquete callr: instala callr o usa 'Ejecutar en esta sesi\u00f3n'.", type = "error", duration = 15); return(invisible(FALSE)) }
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
      rv$insession <- FALSE; rv$proc <- NULL; rv$owned <- FALSE
      ext_write_status(rv$dir, state = "paused", current = "", current_sub = "")
      ext_log(rv$dir, "STOPPED: ", why); app_log("WARN", "Extraction stopped: ", why)
      invisible(st)
    }
    observeEvent(input$start, {
      if (running()) { showNotification("La extracci\u00f3n ya est\u00e1 en curso.", type = "warning"); return() }
      start_worker()
    })
    observeEvent(input$stopnow, {
      if (!running()) { showNotification("No hay nada en curso.", type = "message"); return() }
      kill_worker("Stop now pressed (the step in progress will be redone on resume)")
      showNotification("Detenido. Todo lo terminado est\u00e1 guardado. Pulsa Iniciar / reanudar para continuar.", type = "message")
    })
    observeEvent(input$skipfile, {
      st <- ext_read_status(rv$dir)
      if (!running() || !nzchar(st$current_file_id %||% "")) { showNotification("No hay nada en curso.", type = "message"); return() }
      kill_worker(paste0("Skip this file pressed: ", st$current %||% ""))
      u <- ext_retry(function() utils::read.csv(file.path(rv$dir, "units.csv"), stringsAsFactors = FALSE, colClasses = "character"))
      n <- ext_fail_units(rv$dir, u$unit_id[u$file_id == st$current_file_id], "skipped by user (Skip this file)")
      start_worker(paste0("Archivo omitido (", n, " paso(s) marcados como fallidos; 'Reintentar partes fallidas' lo intentar\u00eda de nuevo). Contin\u00faa con el siguiente archivo."))
    })
    # run inside the app (no separate process): a few steps at a time, the page stays usable between steps
    start_insession <- function(why) {
      rv$proc <- NULL; rv$started_at <- NULL; unlink(file.path(rv$dir, "pause.flag"))
      ext_log(rv$dir, "run started inside the app (", why, ")"); app_log("INFO", "Extraction runs inside the app: ", why)
      tec_say("running inside the app (", why, "). Keep this R session open; Pausar stops it after the current step.")
      ext_write_status(rv$dir, state = "running", pid = Sys.getpid(), mode = "in-app", started = ext_now())
      rv$insession <- TRUE; rv$owned <- TRUE
    }
    observe({
      if (!rv$insession) return()
      invalidateLater(400)
      isolate({
        if (file.exists(file.path(rv$dir, "pause.flag"))) { rv$insession <- FALSE; ext_write_status(rv$dir, state = "paused", current = ""); ext_assemble(rv$dir); ext_log(rv$dir, "paused by user"); return() }
        res <- tryCatch(ext_run(rv$dir, batch = TRUE, max_secs = 0.5), error = function(e) { ext_log(rv$dir, "ERROR ", conditionMessage(e)); app_log("ERROR", "In-app extraction: ", conditionMessage(e)); "error" })
        if (!identical(res, "stopped")) { rv$insession <- FALSE; if (identical(res, "error")) ext_write_status(rv$dir, state = "error") }
      })
    })
    observeEvent(input$runhere, {
      if (running()) { showNotification("La extracci\u00f3n ya est\u00e1 en curso.", type = "warning"); return() }
      st <- ext_load(rv$dir); if (is.null(st)) { showNotification("Primero explora las carpetas.", type = "error"); return() }
      start_insession("Ejecutar en esta sesi\u00f3n pressed"); showNotification("Extracci\u00f3n en esta sesi\u00f3n iniciada.", type = "message")
    })
    observeEvent(input$pause, {
      file.create(file.path(rv$dir, "pause.flag")); rv$insession <- FALSE; app_log("INFO", "Pause pressed")
      showNotification("Se pausar\u00e1 al terminar el paso actual. Todo lo hecho est\u00e1 guardado.", type = "message")
    })
    observeEvent(input$retry, {
      if (running()) { showNotification("Primero pausa.", type = "warning"); return() }
      f <- file.path(rv$dir, "units.csv"); if (!file.exists(f)) return()
      u <- ext_retry(function() utils::read.csv(f, stringsAsFactors = FALSE, colClasses = "character")); n <- sum(u$status == "failed"); u$status[u$status == "failed"] <- "pending"
      utils::write.csv(u, f, row.names = FALSE); rv$tick <- rv$tick + 1; showNotification(paste(n, "partes fallidas listas para repetirse. Pulsa Iniciar."), type = "message")
    })
    observeEvent(input$assemble, { w <- ext_assemble(rv$dir); rv$tick <- rv$tick + 1; showNotification(paste("Se reconstruyeron", length(w), "archivos de texto."), type = "message") })
    observeEvent(input$openf, { d <- dirname(rv$dir); if (path_ok(d)) utils::browseURL(d) else showNotification("A\u00fan no se ha escrito nada.", type = "warning") })
    observeEvent(input$reset, {
      if (!isTRUE(input$confirm_reset)) { showNotification("Marca 'confirmar' para borrar el \u00edndice.", type = "warning"); return() }
      if (running()) { showNotification("Primero pausa.", type = "warning"); return() }
      unlink(rv$dir, recursive = TRUE); updateCheckboxInput(session, "confirm_reset", value = FALSE); rv$tick <- rv$tick + 1
      showNotification("\u00cdndice borrado. Los archivos de texto ya escritos se conservaron.", type = "message")
    })

    # ---- live progress (polls the record index) ------------------------------------------------------------------------
    prog <- reactivePoll(1500, session, checkFunc = function() {
      paste(file.mtime(file.path(rv$dir, c("units.csv", "status.json", "course_map.csv"))), collapse = "|")
    }, valueFunc = function() list(p = ext_progress(rv$dir), s = ext_read_status(rv$dir)))

    output$overall <- renderUI({
      rv$tick; x <- prog(); p <- x$p; s <- x$s
      if (is.null(p)) return(tags$p(class = "muted", "A\u00fan no se ha explorado."))
      alive <- ext_alive(s); state <- s$state %||% "ready"
      if (identical(state, "running") && !alive) state <- "stopped (sin se\u00f1al: pulsa Iniciar / reanudar)"
      tags$div(class = "admin-overall",
        tags$div(class = "ao-top",
          tags$span(class = paste0("state-pill st-", gsub("[^a-z]", "", tolower(strsplit(state, " ")[[1]][1]))), toupper(ADMIN_STATE_ES[[strsplit(state, " ")[[1]][1]]] %||% strsplit(state, " ")[[1]][1])),
          tags$span(class = "ao-pct", sprintf("%.1f%%", p$pct)),
          tags$span(class = "ao-eta", icon("clock"), " Restante: ", tags$b(if (p$pct >= 100) "listo" else ext_fmt_secs(p$eta)), "   ",
                    icon("stopwatch"), " Tiempo de proceso hasta ahora: ", ext_fmt_secs(p$elapsed))),
        tags$div(class = "prog big", tags$div(class = paste("prog-fill", if (p$pct >= 100) "full"), style = sprintf("width:%.1f%%", p$pct))),
        tags$div(class = "ao-stats",
          sprintf("Archivos %d / %d  \u00b7  Pasos %d / %d  \u00b7  Fallidos %d  \u00b7  \u00daltima se\u00f1al %s", p$files_done, p$files, p$units_done, p$units, p$failed, s$heartbeat %||% "-")),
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
        tags$div(class = "now-h", icon("heartbeat"), " Qu\u00e9 est\u00e1 pasando ahora"),
        tags$table(class = "kv-table",
          tags$tr(tags$td("Archivo actual"), tags$td(st$current %||% "-")),
          tags$tr(tags$td("Haciendo"), tags$td(st$current_sub %||% "-", if (!is.na(sel)) tags$span(class = "muted", paste0("  (", ext_fmt_secs(sel), ")")))),
          tags$tr(tags$td("Este paso lleva"), tags$td(tags$b(if (is.na(el)) "-" else ext_fmt_secs(el)), tags$span(class = "muted", paste0("  (l\u00edmite ", ext_fmt_secs(lim), "; despu\u00e9s se omite autom\u00e1ticamente)")))),
          tags$tr(tags$td("Proceso en segundo plano"), tags$td(
            if (identical(st$mode, "in-app")) "ninguno: la extracci\u00f3n corre dentro de esta sesi\u00f3n de la app"
            else if (is.null(pi)) "no revisado (instala el paquete 'ps' para verlo)"
            else if (!isTRUE(pi$alive)) tags$b(style = "color:#C0392B", "NO EST\u00c1 CORRIENDO - pulsa Iniciar / reanudar")
            else sprintf("corriendo (proceso %s) \u00b7 CPU %s \u00b7 memoria %s MB%s", pi$pid, if (is.na(h$rate %||% NA)) "midiendo..." else sprintf("%.0f%%", 100 * h$rate),
                         pi$mem_mb, if (length(pi$children)) paste0(" \u00b7 auxiliar: ", paste(unique(pi$children), collapse = ", ")) else ""))),
          tags$tr(tags$td("Diagn\u00f3stico"), tags$td(tags$b(admin_verdict(pi, h$rate))))),
        tags$details(tags$summary("\u00daltimas l\u00edneas del registro"), tags$pre(class = "now-log", paste(last, collapse = "\n"))))
    })
    output$per_course <- renderUI({
      p <- prog()$p; if (is.null(p)) return(NULL)
      tags$div(class = "admin-courses", lapply(split(p$per, factor(p$per$term, levels = unique(p$per$term))), function(d)
        tags$div(class = "ac-term", tags$div(class = "ac-term-h", style = "color:#2563EB", d$term[1]),
          lapply(seq_len(nrow(d)), function(i) tags$div(class = "ac-row",
            tags$div(class = "ac-label", d$label[i], tags$span(class = "ac-files", sprintf(" %d/%d archivos", d$files_done[i], d$files[i]))),
            tags$div(class = "prog", tags$div(class = paste("prog-fill", if (d$pct[i] >= 100) "full"), style = sprintf("width:%.1f%%", d$pct[i]))),
            tags$div(class = "ac-pct", sprintf("%.0f%%", d$pct[i]), if (d$failed[i] > 0) tags$span(class = "ac-fail", paste0(" \u00b7 ", d$failed[i], " fallidos")),
                     if (d$pct[i] < 100) tags$span(class = "ac-eta", paste0(" \u00b7 ", ext_fmt_secs(d$eta[i]))))))))) 
    })
    output$outputs <- renderUI({
      prog(); d <- dirname(rv$dir); terms <- EXT_TERMS
      tags$table(class = "kv-table", lapply(seq_along(terms), function(m) { t <- terms[m]
        f <- file.path(d, ext_term_file(t))
        tags$tr(tags$th(t), tags$td(if (file.exists(f)) paste0(basename(f), " \u00b7 ", ext_size(file.size(f)), " \u00b7 ", format(file.mtime(f), "%d %b %H:%M")) else "a\u00fan no se escribe"),
                tags$td(if (file.exists(f)) downloadLink(session$ns(paste0("dl_", EXT_TERM_IDS[m])), tagList(icon("download"), " Descargar"))))
      }))
    })
    for (m in seq_along(EXT_TERMS)) local({ tt <- EXT_TERMS[m]
      output[[paste0("dl_", EXT_TERM_IDS[m])]] <- downloadHandler(filename = function() ext_term_file(tt),
        content = function(file) file.copy(file.path(dirname(rv$dir), ext_term_file(tt)), file))
    })
    output$preview <- renderText({
      prog(); f <- file.path(dirname(rv$dir), ext_term_file(input$pv_term %||% EXT_TERMS[1]))
      if (!file.exists(f)) return("A\u00fan no se ha escrito.")
      x <- readLines(f, n = 120, warn = FALSE, encoding = "UTF-8"); paste(c(x, "...", sprintf("[%s l\u00edneas en total]", length(readLines(f, warn = FALSE)))), collapse = "\n")
    })
    # ---- live console output: the background run writes to <output>/_index/log.txt; every new line is printed
    # in the R / RStudio console, plus a warning every 30 s when one step takes long, and a message if the
    # background process ends unexpectedly.
    con <- new.env(); con$dir <- NULL; con$pos <- 0; con$warned <- 0; con$last_state <- ""; con$rate <- NA; con$cpu_prev <- NULL; con$t_prev <- 0; con$pid <- NA
    rv$health <- NULL
    say <- function(...) tec_say("", ...)
    observe({
      invalidateLater(1000)
      dir <- rv$dir; f <- file.path(dir, "log.txt")
      isolate({
        if (!identical(con$dir, dir)) { con$dir <- dir; con$pos <- if (file.exists(f)) file.size(f) else 0
          st0 <- ext_read_status(dir); if (!is.null(st0$state)) say("watching ", normalizePath(dir, winslash = "/", mustWork = FALSE), " (state: ", st0$state, ")")
          if (identical(st0$state, "running") && !rv$owned) {
            ext_write_status(dir, state = "paused", current = "", current_sub = "", message = "La extracci\u00f3n anterior se interrumpi\u00f3 al cerrar la app. Pulsa Iniciar / reanudar cuando quieras continuar.")
            ext_log(dir, "previous run was interrupted (app closed); paused - press Start / resume to continue")
            say("the previous extraction was interrupted when the app closed; it is now paused and will NOT restart by itself. Press 'Iniciar / reanudar' on Extraer material to continue.") } }
        if (file.exists(f) && file.size(f) > con$pos) {
          cn <- file(f, "rb"); seek(cn, con$pos); txt <- rawToChar(readBin(cn, "raw", file.size(f) - con$pos)); close(cn)
          con$pos <- file.size(f)
          lns <- Filter(nzchar, strsplit(txt, "\r?\n")[[1]])
          if (length(lns) > 40) { say("(", length(lns) - 40, " earlier log lines not shown; the full log is in ", f, ")"); lns <- tail(lns, 40) }
          for (ln in lns) say(ln)
          con$warned <- 0
        }
        st <- ext_read_status(dir); state <- st$state %||% ""
        # health of the background process: alive, CPU use since the last check, memory, child processes
        pi <- if (identical(state, "running") && !rv$insession) ext_proc_info(st$pid) else NULL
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
          if (rv$owned && el > lim && !isTRUE(con$killing) && !rv$insession) {           # time limit: stop the stuck step, mark it failed, carry on
            con$killing <- TRUE
            say(sprintf("TIME LIMIT: '%s' has been running for %s (limit %s). Stopping it, marking it as failed and carrying on with the next file.",
                        st$current %||% "", ext_fmt_secs(el), ext_fmt_secs(lim)))
            kill_worker(paste0("time limit reached on ", st$current %||% ""))
            if (nzchar(st$current_unit %||% "")) ext_fail_units(dir, st$current_unit, sprintf("stopped after %s: over the time limit of %s per step", ext_fmt_secs(el), ext_fmt_secs(lim)))
            start_worker("Un paso super\u00f3 el l\u00edmite de tiempo y se omiti\u00f3; la ejecuci\u00f3n contin\u00faa.")
            con$killing <- FALSE; con$warned <- 0
          }
        }
        if (!is.null(rv$started_at) && !identical(state, "running")) {
          waited <- as.numeric(difftime(Sys.time(), rv$started_at, units = "secs")); alive_p <- !is.null(rv$proc) && rv$proc$is_alive()
          if ((!alive_p && waited > 3) || waited > 45) {
            say("the background process did not start the run (", if (alive_p) "no report after 45 s" else "it ended", "). Its output:")
            wo <- file.path(dir, "worker_output.txt"); wl <- if (file.exists(wo)) readLines(wo, warn = FALSE) else character(0)
            wl <- wl[!grepl("No display font|^PDF error", wl)]; for (ln in tail(wl, 20)) say("   ", ln)
            lg <- file.path(dir, "log.txt"); if (file.exists(lg)) for (ln in tail(readLines(lg, warn = FALSE), 5)) say("   log: ", ln)
            app_log("ERROR", "Background extraction did not start; output: ", paste(tail(wl, 8), collapse = " | "))
            if (alive_p) try(rv$proc$kill_tree(), silent = TRUE)
            showNotification(paste("El proceso en segundo plano no arranc\u00f3", if (length(wl)) paste0("(", tail(wl, 1), ")") else "", ". La extracci\u00f3n qued\u00f3 en pausa; si quieres, usa 'Ejecutar en esta sesi\u00f3n'."), type = "warning", duration = 15)
            rv$started_at <- NULL; rv$proc <- NULL; rv$owned <- FALSE; ext_write_status(dir, state = "paused", current = "")
          }
        }
        if (!is.null(rv$started_at) && identical(state, "running")) rv$started_at <- NULL
        dead <- rv$owned && identical(state, "running") && !rv$insession && ((!is.null(rv$proc) && !rv$proc$is_alive()) || (!is.null(pi) && !isTRUE(pi$alive)))
        lastlog <- if (dead && file.exists(file.path(dir, "log.txt"))) tail(readLines(file.path(dir, "log.txt"), warn = FALSE), 1) else ""
        if (dead && grepl("run (finished|stopped)$|paused by user$", lastlog)) {        # it ended normally; only its last status write was lost
          dead <- FALSE; rv$proc <- NULL; ext_write_status(dir, state = if (grepl("finished", lastlog)) "finished" else "paused", current = "")
        }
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
          # restart by itself (up to 5 times in 30 minutes): the file being read is retried once and skipped if it stops the process again
          rv$restarts <- c(Filter(function(t) difftime(Sys.time(), t, units = "mins") < 30, rv$restarts), Sys.time())
          if (length(rv$restarts) <= 5) { say("restarting the extraction automatically (", length(rv$restarts), " of 5 in 30 min); a file that stops the process twice is skipped")
            later::later(function() shiny::withReactiveDomain(session, isolate(start_worker(note = "La extracci\u00f3n se reinici\u00f3 autom\u00e1ticamente."))), 2) }
          else say("the process stopped 5 times in 30 minutes: not restarting by itself. Look at Depuracion and send the diagnostic report.")
        }
        if (!identical(state, con$last_state)) { if (nzchar(con$last_state) && nzchar(state)) say("state: ", con$last_state, " -> ", state); con$last_state <- state }
      })
    })
    output$applog <- renderText({ input$applog_refresh; paste(app_log_tail(25), collapse = "\n") })
    output$log <- renderText({ prog(); f <- file.path(rv$dir, "log.txt"); if (!file.exists(f)) return("Sin actividad todav\u00eda."); paste(tail(readLines(f, warn = FALSE), 14), collapse = "\n") })
    output$failed <- DT::renderDataTable({
      p <- prog()$p; d <- if (is.null(p) || !nrow(p$failed_units)) data.frame(Fallidos = "Ninguno") else p$failed_units
      DT::datatable(d, rownames = FALSE, options = list(dom = "tp", pageLength = 5, language = list(info = "Mostrando _START_ a _END_ de _TOTAL_", infoEmpty = "Sin registros", emptyTable = "Sin datos", paginate = list(previous = "Anterior", `next` = "Siguiente"))))
    })
  })
}
