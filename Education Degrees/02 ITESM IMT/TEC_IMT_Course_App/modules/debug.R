# modules/debug.R - Herramientas > Depuracion: what the app and the extraction are doing, live.
# Same idea as the Debug Console of the Atera Operations Hub app, plus the extraction's own state:
#   1. Que esta pasando ahora : state of the extraction in plain words (status.json + the background process)
#   2. Consola de R (en vivo)  : every line of the R console (R/debug_capture.R); pause, clear, refresh, copy, save
#   3. Registro de la extraccion: <output>/_index/log.txt (written by the background process), with a filter
#   4. Salida del proceso en segundo plano: worker_output.txt (R errors of the background process)
#   5. Comprobaciones: versions, packages, folders; test the background process; test reading one file
#   6. Informe de diagnostico: one text file with all of the above, to send

DBG_PKGS <- c("shiny", "shinydashboard", "jsonlite", "plotly", "DT", "pdftools", "qpdf", "xml2", "readxl", "callr", "processx", "ps", "later", "shinyFiles")

debug_textarea <- function(id, height = 420) tags$textarea(id = id, readonly = "readonly", class = "dbg-area", style = paste0("height:", height, "px;"))
debug_copy_btn <- function(target_id, label = "Copiar todo") tags$button(type = "button", class = "btn btn-default", onclick = sprintf(
  "var el=document.getElementById('%s'); if(!el) return; el.focus(); el.select(); el.setSelectionRange(0, 99999999); if(navigator.clipboard){navigator.clipboard.writeText(el.value);} else {document.execCommand('copy');}", target_id),
  icon("copy"), paste0(" ", label))

debug_ui <- function(id) {
  ns <- NS(id)
  tagList(
    hero(kicker = "HERRAMIENTAS \u00b7 DEPURACI\u00d3N", num = "/ LOG", title = "Qu\u00e9 est\u00e1 haciendo la app",
         subtitle = paste("Estado de la extracci\u00f3n en vivo, la consola de R, el registro del proceso en segundo plano y sus errores,",
                          "comprobaciones del equipo y pruebas de un clic. Busca ERROR, WARN o [stderr] para encontrar un problema.",
                          "Descarga el informe de diagn\u00f3stico para enviarlo.")),
    fluidRow(column(12, pbox("1. Qu\u00e9 est\u00e1 pasando ahora", icon_name = "heartbeat",
      tags$p(class = "muted", "Se actualiza cada 2 segundos. Si la extracci\u00f3n corre dentro de la app (modo \u00abEjecutar en esta sesi\u00f3n\u00bb), la p\u00e1gina se actualiza entre un archivo y otro."),
      uiOutput(ns("now"))))),
    fluidRow(column(12, pbox("2. Consola de R (en vivo)", icon_name = "terminal",
      tags$p(class = "muted", "Todo lo que la app escribe en la consola: inicio, Examinar\u2026, exploraci\u00f3n, extracci\u00f3n y los mensajes, avisos y errores de R ",
             "(marcados ", tags$code("[stderr]"), ", llegan en unos 2 s)."),
      fluidRow(column(3, checkboxInput(ns("paused"), "Pausar (congelar para copiar)", FALSE)),
               column(9, tags$div(class = "dbg-btns",
                 actionButton(ns("refresh"), "Actualizar", icon = icon("sync")),
                 actionButton(ns("clear"), "Borrar", icon = icon("trash"), class = "btn-warning"),
                 debug_copy_btn(ns("console_txt")),
                 downloadButton(ns("dl_console"), "Guardar .txt")))),
      uiOutput(ns("console_meta")), debug_textarea(ns("console_txt"), 460)))),
    fluidRow(
      column(7, pbox("3. Registro de la extracci\u00f3n", icon_name = "clipboard-list",
        tags$p(class = "muted", "El archivo ", tags$code("_index/log.txt"), " que escribe el proceso de extracci\u00f3n: cada archivo (START / DONE), cada paso y cada error."),
        fluidRow(column(5, selectInput(ns("log_filter"), NULL, c("Todo" = "all", "Solo errores y fallos" = "err", "Inicio y fin de cada archivo" = "files", "Pasos del archivo actual" = "steps"))),
                 column(3, numericInput(ns("log_n"), NULL, 400, 50, 20000, 50)),
                 column(4, tags$div(class = "dbg-btns", debug_copy_btn(ns("log_txt"), "Copiar"), downloadButton(ns("dl_log"), "Guardar")))),
        uiOutput(ns("log_meta")), debug_textarea(ns("log_txt"), 380))),
      column(5, pbox("4. Salida del proceso en segundo plano", icon_name = "bug",
        tags$p(class = "muted", "Lo que el proceso de R aparte escribi\u00f3 en su consola (", tags$code("worker_output.txt"), "): aqu\u00ed aparece el error si se detiene al arrancar."),
        tags$div(class = "dbg-btns", debug_copy_btn(ns("worker_txt"), "Copiar")),
        debug_textarea(ns("worker_txt"), 380)))),
    fluidRow(
      column(6, pbox("5. Comprobaciones del equipo", icon_name = "stethoscope",
        uiOutput(ns("checks")))),
      column(6, pbox("Pruebas de un clic", icon_name = "vial",
        tags$h5("Proceso en segundo plano"),
        tags$p(class = "muted", "Arranca un proceso de R aparte igual que la extracci\u00f3n, carga los lectores y lee un PDF de prueba. Si falla, muestra el error exacto."),
        actionButton(ns("test_bg"), "Probar el proceso en segundo plano", icon = icon("play"), class = "btn-gold"),
        uiOutput(ns("test_bg_out")),
        tags$hr(),
        tags$h5("Leer un archivo"),
        tags$p(class = "muted", "Escribe o pega la ruta completa de un archivo (por ejemplo uno que se queda atorado). Se lee en un proceso aparte con un l\u00edmite de tiempo y se muestra qu\u00e9 tipo se detect\u00f3, cu\u00e1nto tard\u00f3 y el texto obtenido."),
        textInput(ns("test_path"), NULL, placeholder = "C:/200_Data/AM ITESM/IMT 4/.../archivo.pdf", width = "100%"),
        fluidRow(column(6, numericInput(ns("test_timeout"), "L\u00edmite (segundos)", 180, 10, 3600, 10)),
                 column(6, tags$div(style = "margin-top:25px", actionButton(ns("test_file"), "Leer este archivo", icon = icon("file-import"), class = "btn-gold")))),
        uiOutput(ns("test_file_out"))))),
    fluidRow(column(12, pbox("6. Informe de diagn\u00f3stico", icon_name = "file-medical",
      tags$p("Un solo archivo de texto con el estado, las comprobaciones, la consola, el registro de la extracci\u00f3n, la salida del proceso en segundo plano, ",
             "los pasos fallidos y el registro de la app. Desc\u00e1rgalo y env\u00edalo si algo no funciona."),
      downloadButton(ns("dl_report"), "Descargar informe de diagn\u00f3stico", class = "btn-gold")))))
}

# ---- helpers -----------------------------------------------------------------------------------------------------------
debug_index_dir <- function() { d <- tryCatch(admin_last_dir(), error = function(e) ""); if (is.character(d) && length(d) && nzchar(d) && dir.exists(d)) d else "" }
debug_tail <- function(f, n = 400) { if (!nzchar(f) || !file.exists(f)) return(character(0))
  x <- tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"), error = function(e) paste("(no se pudo leer:", conditionMessage(e), ")")); tail(x, n) }
debug_age <- function(ts) { t <- tryCatch(as.POSIXct(ts %||% NA, format = "%Y-%m-%d %H:%M:%S"), error = function(e) NA); if (is.na(t)) NA_real_ else as.numeric(difftime(Sys.time(), t, units = "secs")) }

# The state of the extraction, in plain words
debug_state <- function(dir) {
  if (!nzchar(dir)) return(list(level = "info", headline = "A\u00fan no hay ninguna extracci\u00f3n: en Extraer material elige las carpetas y pulsa Explorar carpetas.", rows = list()))
  st <- ext_read_status(dir); pr <- tryCatch(ext_progress(dir), error = function(e) NULL)
  state <- st$state %||% "?"; mode <- st$mode %||% "background"; hb <- debug_age(st$heartbeat); step_age <- debug_age(st$step_started)
  pi <- if (identical(state, "running") && !identical(mode, "in-app")) ext_proc_info(st$pid) else NULL
  cur <- st$current %||% ""; doing <- st$current_sub %||% ""; sub_age <- debug_age(st$sub_started)
  lvl <- "info"; head <- ""
  if (identical(state, "running")) {
    if (identical(mode, "in-app")) { head <- paste0("Extrayendo dentro de la app. Archivo actual: ", if (nzchar(cur)) cur else "(entre archivos)", "."); lvl <- "ok" }
    else if (!is.null(pi) && !isTRUE(pi$alive)) { head <- "El proceso en segundo plano TERMIN\u00d3 sin avisar. Revisa la secci\u00f3n 4 (su salida) y pulsa Iniciar / reanudar o Ejecutar en esta sesi\u00f3n."; lvl <- "bad" }
    else if (!is.na(hb) && hb > 300) { head <- paste0("Sin se\u00f1al del proceso desde hace ", ext_fmt_secs(hb), ": probablemente atorado en ", if (nzchar(cur)) cur else "un archivo", ". Usa Omitir este archivo o Detener ya en Extraer material."); lvl <- "bad" }
    else { head <- paste0("Trabajando en segundo plano: ", if (nzchar(cur)) cur else "preparando", if (nzchar(doing)) paste0(" \u2014 ", doing) else "", "."); lvl <- "ok" }
  } else if (identical(state, "ready")) { head <- paste0("Exploraci\u00f3n lista (", pr$files %||% "?", " archivos). Pulsa Iniciar / reanudar en Extraer material."); lvl <- "info" }
  else if (identical(state, "paused")) { head <- "En pausa. Pulsa Iniciar / reanudar para continuar desde el \u00faltimo paso guardado."; lvl <- "info" }
  else if (identical(state, "finished")) { head <- "Extracci\u00f3n terminada: los archivos de texto est\u00e1n en la carpeta de salida."; lvl <- "ok" }
  else if (identical(state, "error")) { head <- paste0("ERROR: ", st$message %||% "sin detalle", ". Revisa las secciones 3 y 4."); lvl <- "bad" }
  else head <- paste("Estado:", state)
  outs <- list.files(dirname(dir), pattern = "^TEC_IMT_.*_contenido[.]txt$", full.names = TRUE)
  rows <- list(
    dir, paste0(state, if (identical(state, "running")) paste0(" (", if (identical(mode, "in-app")) "dentro de la app" else "proceso en segundo plano", ")") else ""),
    if (identical(mode, "in-app")) paste("esta sesi\u00f3n de R, pid", Sys.getpid()) else if (is.null(pi)) paste("pid", st$pid %||% "-", if (identical(state, "running")) "(no se pudo revisar; instala el paquete ps)" else "")
                else if (isTRUE(pi$alive)) sprintf("pid %s vivo \u00b7 CPU acumulada %.0f s \u00b7 memoria %s MB%s", pi$pid, pi$cpu, pi$mem_mb, if (length(pi$children)) paste0(" \u00b7 auxiliar: ", paste(pi$children, collapse = ", ")) else "")
                else paste("pid", st$pid %||% "-", "TERMINADO"),
    if (is.na(hb)) "-" else paste0(st$heartbeat, " (hace ", ext_fmt_secs(hb), ")"),
    if (nzchar(cur)) cur else "-",
    if (nzchar(doing) && identical(state, "running")) paste0(doing, if (!is.na(sub_age)) paste0(" (desde hace ", ext_fmt_secs(sub_age), ")") else "") else "-",
    if (is.na(step_age) || !identical(state, "running")) "-" else ext_fmt_secs(step_age),
    if (is.null(pr)) "-" else sprintf("%.1f%% \u00b7 archivos %d / %d \u00b7 pasos %d / %d \u00b7 fallidos %d", pr$pct, pr$files_done, pr$files, pr$units_done, pr$units, pr$failed),
    if (length(outs)) paste0(length(outs), " (", ext_size(sum(file.size(outs))), "): ", paste(basename(outs), collapse = ", ")) else "ninguno todav\u00eda")
  names(rows) <- c("Carpeta del \u00edndice", "Estado", "Proceso", "\u00daltima se\u00f1al", "Archivo actual", "Haciendo", "Tiempo en este paso", "Avance", "Archivos de texto escritos")
  list(level = lvl, headline = head, rows = rows, st = st, pr = pr)
}

debug_checks <- function(dir) {
  pk <- vapply(DBG_PKGS, function(p) if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else "FALTA", "")
  so <- tryCatch(ext_soffice(list()), error = function(e) "")
  notes <- c(qpdf = " (repara PDF da\u00f1ados: install.packages('qpdf'))", callr = " (sin \u00e9l la extracci\u00f3n corre dentro de la app)", ps = " (sin \u00e9l no se ve si el proceso sigue vivo)", later = " (necesario para copiar los errores de R aqu\u00ed)")[DBG_PKGS]
  notes[is.na(notes)] <- ""
  wr <- function(d) { if (!nzchar(d) || !dir.exists(d)) return("no existe"); f <- file.path(d, paste0(".tec_write_test_", Sys.getpid())); ok <- tryCatch({ writeLines("x", f); file.exists(f) }, error = function(e) FALSE); unlink(f); if (ok) "se puede escribir" else "NO SE PUEDE ESCRIBIR" }
  out <- list(APP_VERSION, EXT_ENGINE_VERSION,
    paste0(R.version$major, ".", R.version$minor, " (", R.version$arch, ")"), paste(Sys.info()[["sysname"]], Sys.info()[["release"]]),
    paste(Sys.getlocale("LC_CTYPE"), "\u00b7 UTF-8:", isTRUE(l10n_info()$`UTF-8`)),
    APP_DIR, paste(.libPaths(), collapse = " ; "),
    "PKGS_HERE",
    if (nzchar(so)) so else "no encontrado (no hace falta: .doc/.ppt se leen sin \u00e9l)",
    paste(tempdir(), "\u00b7", wr(tempdir())),
    if (nzchar(dir)) paste(dir, "\u00b7", wr(dir)) else "-",
    if (nzchar(dir)) paste(dirname(dir), "\u00b7", wr(dirname(dir))) else "-",
    normalizePath(APP_LOG_FILE, winslash = "/", mustWork = FALSE))
  nm <- c("Versi\u00f3n de la app", "Lectores (motor)", "R", "Sistema", "Idioma / codificaci\u00f3n", "Carpeta de la app", "Bibliotecas de R", "LibreOffice (opcional)", "Carpeta temporal", "Carpeta del \u00edndice", "Carpeta de salida", "Registro de la app")
  pkv <- paste0(pk, ifelse(pk == "FALTA", notes, ""))
  k <- which(vapply(out, function(x) identical(x, "PKGS_HERE"), TRUE))
  vals <- c(unlist(out[seq_len(k - 1)]), pkv, unlist(out[-seq_len(k)])); names(vals) <- c(nm[seq_len(k - 1)], paste("Paquete", DBG_PKGS), nm[-seq_len(k - 1)])
  vals
}

debug_report <- function(dir) {
  sec <- function(t, x) c("", strrep("=", 100), paste("==", t), strrep("=", 100), if (length(x)) x else "(vac\u00edo)")
  s <- debug_state(dir); ck <- debug_checks(dir)
  failed <- if (nzchar(dir) && file.exists(file.path(dir, "units.csv"))) tryCatch({ u <- ext_retry(function() utils::read.csv(file.path(dir, "units.csv"), colClasses = "character")); u <- u[u$status == "failed", , drop = FALSE]
    if (!nrow(u)) "ninguno" else apply(u, 1, function(r) paste(r, collapse = " | ")) }, error = function(e) conditionMessage(e)) else "-"
  c(paste("TEC IMT Course App - informe de diagn\u00f3stico -", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
    sec("QU\u00c9 EST\u00c1 PASANDO", c(s$headline, paste0(names(s$rows), ": ", unlist(s$rows)))),
    sec("COMPROBACIONES", paste0(names(ck), ": ", ck)),
    sec("STATUS.JSON", debug_tail(file.path(dir, "status.json"), 200)),
    sec("SETTINGS.JSON", debug_tail(file.path(dir, "settings.json"), 200)),
    sec("PASOS FALLIDOS", failed),
    sec("SALIDA DEL PROCESO EN SEGUNDO PLANO (worker_output.txt)", debug_tail(file.path(dir, "worker_output.txt"), 400)),
    sec("REGISTRO DE LA EXTRACCI\u00d3N (_index/log.txt, \u00faltimas 3000 l\u00edneas)", debug_tail(file.path(dir, "log.txt"), 3000)),
    sec("CONSOLA DE R", get_debug_log_lines()),
    sec("REGISTRO DE LA APP (app_log.txt)", debug_tail(APP_LOG_FILE, 1500)))
}

# ---- server --------------------------------------------------------------------------------------------------------------
debug_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    tick <- reactiveTimer(2000)
    idx <- reactive({ tick(); debug_index_dir() })
    set_area <- function(id, txt) session$sendCustomMessage("tecSetArea", list(id = ns(id), value = paste(txt, collapse = "\n")))

    # 1. now
    output$now <- renderUI({
      s <- debug_state(idx())
      cls <- switch(s$level, ok = "dbg-ok", bad = "dbg-bad", "dbg-info")
      tagList(tags$div(class = paste("dbg-headline", cls), icon(switch(s$level, ok = "check-circle", bad = "exclamation-triangle", "info-circle")), " ", s$headline),
              if (length(s$rows)) tags$table(class = "kv-table", lapply(names(s$rows), function(k) tags$tr(tags$td(k), tags$td(s$rows[[k]])))))
    })
    # 2. console
    con_state <- reactiveValues(n = 0, at = NULL)
    observe({ tick(); if (isTRUE(isolate(input$paused))) return()
      ln <- get_debug_log_lines(); if (length(ln) != isolate(con_state$n) || is.null(isolate(con_state$at))) { set_area("console_txt", ln); con_state$n <- length(ln); con_state$at <- format(Sys.time(), "%H:%M:%S") } })
    observeEvent(input$refresh, { ln <- get_debug_log_lines(); set_area("console_txt", ln); con_state$n <- length(ln); con_state$at <- format(Sys.time(), "%H:%M:%S") })
    observeEvent(input$clear, { clear_debug_log(); set_area("console_txt", ""); con_state$n <- 0; con_state$at <- format(Sys.time(), "%H:%M:%S") })
    output$console_meta <- renderUI(tags$p(class = "muted", sprintf("%d l\u00ednea(s) \u00b7 actualizado %s%s", con_state$n, con_state$at %||% "-", if (isTRUE(input$paused)) " \u00b7 EN PAUSA" else "")))
    output$dl_console <- downloadHandler(filename = function() paste0("TEC_consola_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".txt"), content = function(file) writeLines(get_debug_log_lines(), file, useBytes = TRUE))
    # 3. extraction log
    log_lines <- reactive({ d <- idx(); if (!nzchar(d)) return(character(0)); n <- input$log_n %||% 400; x <- debug_tail(file.path(d, "log.txt"), if (identical(input$log_filter, "all")) n else 20000)
      x <- switch(input$log_filter %||% "all", err = x[grepl("ERROR|FAIL|failed|fall|timed out|WARN|skipped|omit", x, ignore.case = TRUE)],
                  files = x[grepl(" (START|DONE|SKIP|FAILED) |course complete|run (started|finished|stopped)|worker process", x)],
                  steps = { k <- max(c(0, grep(" START ", x))); if (k > 0) x[k:length(x)] else x }, x)
      tail(x, n) })
    observe({ set_area("log_txt", if (length(log_lines())) log_lines() else "(todav\u00eda no hay registro: explora las carpetas y pulsa Iniciar)") })
    output$log_meta <- renderUI({ d <- idx(); f <- file.path(d, "log.txt")
      tags$p(class = "muted", if (nzchar(d) && file.exists(f)) sprintf("%s \u00b7 %s \u00b7 modificado hace %s", normalizePath(f, winslash = "/"), ext_size(file.size(f)), ext_fmt_secs(as.numeric(difftime(Sys.time(), file.mtime(f), units = "secs")))) else "Sin registro todav\u00eda.") })
    output$dl_log <- downloadHandler(filename = function() "TEC_registro_extraccion.txt", content = function(file) { f <- file.path(idx(), "log.txt"); if (file.exists(f)) file.copy(f, file) else writeLines("Sin registro.", file) })
    # 4. worker output
    observe({ d <- idx(); x <- debug_tail(file.path(d, "worker_output.txt"), 300); x <- x[!grepl("^PDF error|^Syntax Error|^Internal Error", x)]
      set_area("worker_txt", if (length(x)) x else "(vac\u00edo: el proceso en segundo plano no ha escrito nada, o no se ha iniciado)") })
    # 5. checks
    output$checks <- renderUI({ ck <- debug_checks(idx())
      tags$table(class = "kv-table", lapply(names(ck), function(k) tags$tr(tags$td(k), tags$td(class = if (grepl("FALTA|NO SE PUEDE|no existe", ck[[k]])) "dbg-badtxt" else NULL, ck[[k]])))) })

    # one-click test: background process
    bg <- reactiveValues(p = NULL, t0 = NULL, res = NULL)
    observeEvent(input$test_bg, {
      if (!requireNamespace("callr", quietly = TRUE)) { bg$res <- list(ok = FALSE, msg = "Falta el paquete callr: install.packages('callr'). Sin \u00e9l la extracci\u00f3n corre dentro de la app."); return() }
      bg$res <- NULL; bg$t0 <- Sys.time(); cat("[Depuracion] probando el proceso en segundo plano...\n")
      bg$p <- tryCatch(callr::r_bg(function(app) {
        t0 <- Sys.time(); setwd(app); source("R/extract_engine.R")
        f <- tempfile(fileext = ".pdf"); grDevices::pdf(f); graphics::plot.new(); graphics::text(0.5, 0.5, "prueba de lectura TEC"); grDevices::dev.off()
        ctx <- list(index_dir = tempdir(), file_id = "PRUEBA", step = function(m) NULL); txt <- ext_read_any(f, ctx, ext_settings_default(app))
        list(pid = Sys.getpid(), r = as.character(getRversion()), engine = EXT_ENGINE_VERSION, libs = .libPaths(), pdf_ok = grepl("prueba de lectura", txt), secs = as.numeric(difftime(Sys.time(), t0, units = "secs")))
      }, args = list(app = APP_DIR), stdout = "|", stderr = "|", supervise = TRUE), error = function(e) { bg$res <- list(ok = FALSE, msg = paste("No se pudo arrancar el proceso:", conditionMessage(e))); NULL })
    })
    observe({ p <- bg$p; if (is.null(p)) return(); invalidateLater(500)
      waited <- as.numeric(difftime(Sys.time(), isolate(bg$t0), units = "secs"))
      if (p$is_alive() && waited < 90) return()
      if (p$is_alive()) { try(p$kill(), silent = TRUE); r <- list(ok = FALSE, msg = "El proceso no termin\u00f3 en 90 s (detenido).") }
      else { err <- tryCatch(paste(p$read_all_error_lines(), collapse = "\n"), error = function(e) "")
        r <- tryCatch({ v <- p$get_result(); list(ok = isTRUE(v$pdf_ok), msg = sprintf("OK: proceso %s, R %s, lectores %s, PDF de prueba %s, %.1f s.", v$pid, v$r, v$engine, if (isTRUE(v$pdf_ok)) "le\u00eddo" else "NO le\u00eddo", v$secs), err = err) },
          error = function(e) list(ok = FALSE, msg = paste("ERROR en el proceso en segundo plano:", conditionMessage(e), if (!is.null(e$parent)) conditionMessage(e$parent) else ""), err = err)) }
      cat("[Depuracion] prueba del proceso en segundo plano:", r$msg, "\n"); if (nzchar(r$err %||% "")) cat("[Depuracion] su salida de errores:\n", r$err, "\n")
      bg$res <- r; bg$p <- NULL })
    output$test_bg_out <- renderUI({
      if (!is.null(bg$p)) return(tags$p(class = "muted", icon("spinner", class = "fa-spin"), " Probando\u2026"))
      r <- bg$res; if (is.null(r)) return(NULL)
      tags$div(class = paste("dbg-headline", if (r$ok) "dbg-ok" else "dbg-bad"), r$msg, if (nzchar(r$err %||% "")) tags$pre(class = "code-block", style = "max-height:200px", r$err)) })

    # one-click test: read one file in a separate process, with a time limit
    ft <- reactiveValues(p = NULL, t0 = NULL, res = NULL, lines = character(0), path = "")
    observeEvent(input$test_file, {
      path <- trimws(gsub('^"|"$', "", input$test_path %||% "")); path <- gsub("\\\\", "/", path)
      if (!nzchar(path) || !file.exists(path)) { ft$res <- list(ok = FALSE, msg = paste("No existe el archivo:", path)); return() }
      ft$res <- NULL; ft$lines <- character(0); ft$t0 <- Sys.time(); ft$path <- path; cat("[Depuracion] leyendo un archivo de prueba:", path, "\n")
      s <- ext_settings_default(APP_DIR); s$visual_notes <- TRUE
      fn <- function(app, path, s) { setwd(app); source("R/extract_engine.R"); t0 <- Sys.time()
        ctx <- list(index_dir = tempdir(), file_id = "PRUEBA", step = function(m) cat("paso:", m, "\n"))
        ext <- tolower(tools::file_ext(ext_safe_name(path))); kind <- ext_kind_of(path, ext); cat("tipo detectado:", kind, "\n")
        txt <- ext_read_any(path, ctx, s, kind = kind); list(kind = kind, secs = as.numeric(difftime(Sys.time(), t0, units = "secs")), chars = nchar(txt), head = substr(txt, 1, 6000)) }
      if (requireNamespace("callr", quietly = TRUE)) ft$p <- tryCatch(callr::r_bg(fn, args = list(app = APP_DIR, path = path, s = s), stdout = "|", stderr = "|", supervise = TRUE), error = function(e) { ft$res <- list(ok = FALSE, msg = conditionMessage(e)); NULL })
      else { r <- tryCatch(fn(APP_DIR, path, s), error = function(e) e); setwd(APP_DIR); ft$res <- if (inherits(r, "error")) list(ok = FALSE, msg = conditionMessage(r)) else c(list(ok = TRUE), r) }
    })
    observe({ p <- ft$p; if (is.null(p)) return(); invalidateLater(700)
      new <- tryCatch(c(p$read_output_lines(), p$read_error_lines()), error = function(e) character(0)); new <- new[!grepl("^PDF error|^Syntax|^Internal", new)]
      if (length(new)) ft$lines <- tail(c(isolate(ft$lines), new), 60)
      waited <- as.numeric(difftime(Sys.time(), isolate(ft$t0), units = "secs")); lim <- isolate(input$test_timeout) %||% 180
      if (p$is_alive() && waited < lim) return()
      if (p$is_alive()) { try(p$kill_tree(), silent = TRUE); ft$res <- list(ok = FALSE, msg = sprintf("No termin\u00f3 en %d s: este archivo es el que atora la extracci\u00f3n (\u00faltimo paso: %s). En Extraer material usa Omitir este archivo, o desm\u00e1rcalo en la tabla.", lim, tail(c("-", isolate(ft$lines)), 1))) }
      else ft$res <- tryCatch(c(list(ok = TRUE), p$get_result()), error = function(e) list(ok = FALSE, msg = paste("ERROR al leer:", conditionMessage(e), if (!is.null(e$parent)) conditionMessage(e$parent) else "")))
      cat("[Depuracion] prueba de archivo:", if (isTRUE(ft$res$ok)) sprintf("%s le\u00eddo como %s en %.1f s, %d caracteres", isolate(ft$path), ft$res$kind, ft$res$secs, ft$res$chars) else ft$res$msg, "\n")
      ft$p <- NULL })
    output$test_file_out <- renderUI({
      steps <- if (length(ft$lines)) tags$pre(class = "code-block", style = "max-height:160px", paste(ft$lines, collapse = "\n"))
      if (!is.null(ft$p)) { invalidateLater(1000); return(tagList(tags$p(class = "muted", icon("spinner", class = "fa-spin"), sprintf(" Leyendo\u2026 (%.0f s)", as.numeric(difftime(Sys.time(), ft$t0, units = "secs")))), steps)) }
      r <- ft$res; if (is.null(r)) return(NULL)
      if (!isTRUE(r$ok)) return(tagList(tags$div(class = "dbg-headline dbg-bad", r$msg), steps))
      tagList(tags$div(class = "dbg-headline dbg-ok", sprintf("Le\u00eddo como %s en %.1f s: %s caracteres de texto.", toupper(r$kind), r$secs, format(r$chars, big.mark = ","))), steps,
              tags$pre(class = "code-block", style = "max-height:360px", r$head))
    })

    # 6. report
    output$dl_report <- downloadHandler(filename = function() paste0("TEC_diagnostico_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".txt"),
      content = function(file) { con <- file(file, open = "w", encoding = "UTF-8"); on.exit(close(con)); writeLines(debug_report(debug_index_dir()), con) })
  })
}
