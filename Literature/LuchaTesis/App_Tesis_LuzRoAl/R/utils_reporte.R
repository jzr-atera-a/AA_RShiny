# ============================================================================
# REPORTE DE AVANCE (Administrador → 7. Reporte de avance)
#
# An objective, dated report of the thesis: figures recorded by the app, no judgement on the
# quality of the content. Saved in the work folder (reportes/) and in Google Drive:
#   - "carpeta": a folder of Google Drive for desktop (G:\Mi unidad\…). Drive uploads it by itself.
#   - "api":     direct upload with the googledrive package (sign in with Google once on this computer).
# Files: Reporte_avance_<fecha>.html (+ .docx when officer is installed) and reportes_historial.csv
# (one line per report, to follow the trend). Index of reports: reportes/reportes.json
# ============================================================================

REP_PERIODOS <- c("Desde el último reporte" = "ultimo", "Últimos 7 días" = "7", "Últimos 30 días" = "30", "Todo" = "todo")
REP_DRIVE_SUB <- "Mi Tesis - Reportes"
rep_fecha <- function(d) { x <- suppressWarnings(as.Date(substr(as.character(d), 1, 10))); if (length(x) != 1 || is.na(x)) "—" else format(x, "%d/%m/%Y") }

rep_dir <- function(tm) { d <- file.path(tm$work_dir(), "reportes"); dir.create(d, showWarnings = FALSE, recursive = TRUE); d }
rep_index <- function(tm) {
  f <- file.path(rep_dir(tm), "reportes.json")
  if (!file.exists(f)) return(list())
  x <- tryCatch(jsonlite::read_json(f), error = function(e) list())
  x$reportes %||% list()
}

# Folder of Google Drive for desktop on this computer (or "")
detectar_drive <- function(candidatos = NULL) {
  if (is.null(candidatos)) {
    up <- Sys.getenv("USERPROFILE", path.expand("~"))
    candidatos <- c(
      unlist(lapply(LETTERS[7:26], function(l) paste0(l, ":/", c("Mi unidad", "My Drive")))),
      file.path(up, c("Google Drive/Mi unidad", "Google Drive/My Drive", "Google Drive", "Mi unidad", "My Drive")),
      Sys.glob(file.path(path.expand("~"), "Library/CloudStorage/GoogleDrive-*", c("Mi unidad", "My Drive"))))
  }
  ok <- candidatos[dir.exists(candidatos)]
  if (length(ok)) normalizePath(ok[1], winslash = "/") else ""
}

# ---------------------------------------------------------------- figures
reporte_datos <- function(tm, periodo = "ultimo", hasta = Sys.Date()) {
  hasta <- as.Date(hasta)
  dias <- tm$project$actividad$dias %||% list()
  fechas_act <- sort(as.Date(names(dias)))
  idx <- rep_index(tm); prev <- if (length(idx)) idx[[length(idx)]] else NULL
  desde <- switch(periodo,
    "7" = hasta - 6, "30" = hasta - 29,
    todo = if (length(fechas_act)) min(fechas_act) else hasta,
    ultimo = if (!is.null(prev)) as.Date(substr(prev$fecha, 1, 10)) + 0 else if (length(fechas_act)) min(fechas_act) else hasta - 6)
  if (desde > hasta) desde <- hasta
  rango <- seq(desde, hasta, by = "day")
  info <- lapply(rango, function(d) dia_info(dias, d))
  activos <- vapply(info, dia_trabajado, logical(1))
  p <- tm$progress()
  total <- tm$parts_words(INTRO_PARTS) + tm$chapters_words() + tm$parts_words(CONCL_PARTS)
  trab <- fechas_act[vapply(as.character(fechas_act), function(k) dia_trabajado(dia_info(dias, k)), logical(1))]
  trab <- trab[trab <= hasta]
  ult <- if (length(trab)) max(trab) else NA

  # words per part
  caps <- tm$chapters(); meta_cap <- as.numeric(tm$config$chapter_target %||% 4000)
  sec <- tm$project$sections %||% list()
  fila <- function(key, titulo, meta) {
    w <- tm$words(key)
    data.frame(Parte = titulo, Palabras = w, Meta = meta, Avance = if (meta > 0) min(100, round(100 * w / meta)) else NA,
               Modificada = if (!is.null(sec[[key]]$updated)) fmt_fecha(sec[[key]]$updated) else "—", stringsAsFactors = FALSE)
  }
  partes <- do.call(rbind, c(
    lapply(INTRO_PARTS, function(x) fila(x$key, paste0("Introducción: ", sub("^\\d+\\.\\s*", "", x$titulo)), as.numeric(x$meta %||% 0))),
    lapply(seq_along(caps), function(i) fila(tm$chapter_key(caps[[i]]$id), sprintf("Capítulo %d. %s", i, caps[[i]]$titulo %||% ""), meta_cap)),
    lapply(CONCL_PARTS, function(x) fila(x$key, paste0("Conclusiones: ", sub("^\\d+\\.\\s*", "", x$titulo)), as.numeric(x$meta %||% 0)))))

  # weekly activity (weeks that touch the period, at most the last 12)
  lunes <- function(d) d - (as.POSIXlt(d)$wday + 6) %% 7
  semanas <- unique(vapply(rango, function(d) as.character(lunes(d)), ""))
  semanas <- utils::tail(semanas, 12)
  sem <- do.call(rbind, lapply(semanas, function(s) {
    ds <- as.Date(s) + 0:6; ii <- lapply(ds, function(d) dia_info(dias, d))
    data.frame(Semana = sprintf("%s – %s", format(ds[1], "%d/%m"), format(ds[7], "%d/%m/%Y")),
               Dias = sum(vapply(ii, dia_trabajado, logical(1))), Palabras = sum(vapply(ii, function(x) x$palabras, 0)),
               Minutos = round(sum(vapply(ii, function(x) x$minutos, 0))), stringsAsFactors = FALSE)
  }))

  # Claude in the period
  fb <- tm$project$feedback %||% list()
  fbp <- Filter(function(x) { d <- as.Date(substr(x$time %||% "", 1, 10)); !is.na(d) && d >= desde && d <= hasta }, fb)
  acc <- table(vapply(fbp, function(x) ACTION_LABELS[[x$action %||% ""]] %||% (x$action %||% "otra"), ""))

  # sources, library, images
  rf <- tm$lib$refs; rows <- tm$lib$rows
  im <- if (!is.null(tm$img)) tm$img$numbered() else NULL
  lg <- tm$project$logros %||% list()
  lgp <- Filter(function(l) { d <- as.Date(substr(l$fecha %||% "", 1, 10)); !is.na(d) && d >= desde && d <= hasta }, lg)

  # objective observations (facts, not judgements)
  obs <- character()
  if (!is.na(ult) && as.numeric(hasta - ult) >= 7) obs <- c(obs, sprintf("Último día con actividad registrada: %s (hace %d días).", rep_fecha((ult)), as.numeric(hasta - ult)))
  if (is.na(ult)) obs <- c(obs, "No hay días con actividad registrada.")
  if (sum(vapply(info, function(x) x$palabras, 0)) == 0) obs <- c(obs, "No se registraron palabras nuevas en el periodo.")
  if (is.null(tm$chosen())) obs <- c(obs, "Todavía no hay un tema elegido.")
  o <- tm$outline(); campos <- c(titulo = "título", pregunta = "pregunta", hipotesis = "hipótesis", objetivo_general = "objetivo general",
                                 objetivos_especificos = "objetivos específicos", justificacion = "justificación", marco_teorico = "marco teórico",
                                 metodologia = "metodología", alcances = "alcances")
  vacios <- campos[!vapply(names(campos), function(n) nzchar(trimws(o[[n]] %||% "")), logical(1))]
  if (length(vacios)) obs <- c(obs, sprintf("Bosquejo: faltan %d de 9 campos (%s).", length(vacios), paste(vacios, collapse = ", ")))
  sin <- partes$Parte[partes$Palabras == 0]
  if (length(sin)) obs <- c(obs, sprintf("%d de %d partes sin texto.", length(sin), nrow(partes)))
  nsv <- sum(rf$estado == "sin_verificar")
  if (nsv > 0) obs <- c(obs, sprintf("%d referencia(s) sin verificar: no entran a la bibliografía hasta comprobarlas.", nsv))
  if (!tm$claude$connected) obs <- c(obs, "Claude no estaba conectado al generar el reporte.")

  list(
    generado = now_str(), desde = desde, hasta = hasta, periodo = periodo, dias_periodo = length(rango),
    autora = tm$config$author_name %||% "", titulo = tm$outline()$titulo %||% "", app = APP_VERSION,
    avance = p$overall, etapa = sub("^Siguiente: ", "", p$next_step), steps = p$steps,
    palabras_total = total, paginas = round(total / 300, 1),
    palabras_periodo = sum(vapply(info, function(x) x$palabras, 0)), minutos_periodo = round(sum(vapply(info, function(x) x$minutos, 0))),
    dias_activos = sum(activos), dias_meta = sum(vapply(info, function(x) meta_cumplida(x, tm$config), logical(1))),
    racha = racha(dias, hasta), ultimo_dia = ult, registro_desde = if (length(fechas_act)) min(fechas_act) else NA,
    partes = partes, semanas = sem,
    claude_periodo = length(fbp), claude_acciones = acc, claude_total = tm$claude$calls,
    apuntes = nrow(rows), apuntes_propios = sum(rows$tipo == "propio"), apuntes_claude = sum(rows$tipo == "claude"),
    refs = nrow(rf), refs_ok = sum(rf$estado == "verificada"), refs_manual = sum(rf$estado == "manual"), refs_sin = nsv,
    imagenes = if (is.null(im)) 0 else nrow(im), figuras = if (is.null(im)) 0 else sum(!is.na(im$numero)),
    img_citadas = if (is.null(im)) 0 else sum(im$uso == "referencia"),
    ideas = length(tm$ideas()), tema = if (is.null(tm$chosen())) "" else tm$chosen()$titulo,
    logros_periodo = vapply(lgp, function(l) l$titulo %||% "", ""), logros_total = length(lg),
    observaciones = obs, anterior = prev)
}

# ---------------------------------------------------------------- HTML (the same body is shown in the app)
reporte_html_body <- function(d) {
  e <- function(x) htmltools::htmlEscape(as.character(x))
  num <- function(x) fmt_int(x)
  tabla <- function(df, cols = names(df), heads = cols, right = character()) {
    paste0("<table class='rep-t'><thead><tr>", paste0("<th", ifelse(cols %in% right, " class='r'", ""), ">", e(heads), "</th>", collapse = ""),
           "</tr></thead><tbody>",
           paste(vapply(seq_len(nrow(df)), function(i) paste0("<tr>", paste0("<td", ifelse(cols %in% right, " class='r'", ""), ">",
                    vapply(cols, function(cn) e(df[[cn]][i] %||% ""), ""), "</td>", collapse = ""), "</tr>"), ""), collapse = ""),
           "</tbody></table>")
  }
  dif <- function(actual, anterior, unidad = "") {
    if (is.null(anterior) || is.null(anterior[[1]])) return("")
    v <- as.numeric(actual) - as.numeric(anterior[[1]])
    sprintf(" <span class='rep-dif'>(%s%s%s vs. reporte anterior)</span>", if (v >= 0) "+" else "", num(v), unidad)
  }
  a <- d$anterior
  ind <- data.frame(
    Indicador = c("Avance total (según las metas de la app)", "Etapa actual", "Palabras escritas en total",
                  "Palabras nuevas en el periodo", "Días con actividad en el periodo", "Días con la meta diaria cumplida",
                  "Tiempo de trabajo registrado en el periodo", "Días seguidos con actividad (al cierre)", "Último día con actividad",
                  "Consultas a Claude en el periodo"),
    Valor = c(paste0(d$avance, " %", dif(d$avance, a$avance, " pts")), e(d$etapa),
              paste0(num(d$palabras_total), " (≈ ", format(d$paginas, decimal.mark = ","), " páginas)", dif(d$palabras_total, a$palabras_total)),
              num(d$palabras_periodo), sprintf("%d de %d", d$dias_activos, d$dias_periodo), d$dias_meta,
              fmt_minutos(d$minutos_periodo), d$racha, if (is.na(d$ultimo_dia)) "—" else rep_fecha((d$ultimo_dia)),
              d$claude_periodo), stringsAsFactors = FALSE)
  ind_html <- paste0("<table class='rep-t rep-ind'><tbody>", paste0("<tr><th>", e(ind$Indicador), "</th><td>", ind$Valor, "</td></tr>", collapse = ""), "</tbody></table>")
  et <- data.frame(Etapa = vapply(RUTA, function(r) r$titulo, ""), Avance = paste0(vapply(RUTA, function(r) d$steps[[r$key]], 0), " %"))
  pt <- d$partes; pt$Avance <- ifelse(is.na(pt$Avance), "—", paste0(pt$Avance, " %")); pt$Palabras <- fmt_int(pt$Palabras); pt$Meta <- fmt_int(pt$Meta)
  sm <- d$semanas; sm$Palabras <- fmt_int(sm$Palabras); sm$Minutos <- vapply(sm$Minutos, fmt_minutos, "")
  acc <- if (length(d$claude_acciones)) paste(sprintf("%s: %d", names(d$claude_acciones), as.integer(d$claude_acciones)), collapse = " · ") else "Ninguna"
  paste0(
    "<div class='rep'>",
    "<div class='rep-head'><h1>Reporte de avance de la tesis</h1>",
    "<div class='rep-sub'><b>", e(d$autora), "</b>", if (nzchar(d$titulo)) paste0(" · ", e(d$titulo)) else "", "</div>",
    "<div class='rep-sub'>Periodo: ", rep_fecha((d$desde)), " al ", rep_fecha((d$hasta)),
    " (", d$dias_periodo, " días) · Generado: ", fmt_fecha(d$generado), "</div></div>",
    "<h2>1. Resumen</h2>", ind_html,
    "<h2>2. Avance por etapa</h2>", tabla(et, right = "Avance"),
    "<h2>3. Extensión por parte</h2>", tabla(pt, c("Parte", "Palabras", "Meta", "Avance", "Modificada"),
                                            c("Parte", "Palabras", "Meta orientativa", "Avance", "Última modificación"), c("Palabras", "Meta", "Avance")),
    "<h2>4. Actividad por semana</h2>", tabla(sm, c("Semana", "Dias", "Palabras", "Minutos"), c("Semana", "Días con actividad", "Palabras nuevas", "Tiempo"),
                                             c("Dias", "Palabras", "Minutos")),
    if (!is.na(d$registro_desde)) paste0("<p class='rep-note'>La actividad diaria se registra desde el ", rep_fecha((d$registro_desde)),
                                          ". El tiempo cuenta solo los minutos con teclado o ratón en uso dentro de la app.</p>") else "",
    "<h2>5. Investigación y fuentes</h2>",
    tabla(data.frame(Concepto = c("Ideas anotadas", "Tema elegido", "Apuntes en la biblioteca", "Referencias registradas",
                                  "Imágenes guardadas", "Uso de Claude"),
                     Detalle = c(d$ideas, if (nzchar(d$tema)) d$tema else "—",
                                 sprintf("%d (%d propios, %d de Claude)", d$apuntes, d$apuntes_propios, d$apuntes_claude),
                                 sprintf("%d (%d verificadas, %d revisadas a mano, %d sin verificar)", d$refs, d$refs_ok, d$refs_manual, d$refs_sin),
                                 sprintf("%d (%d figuras en la tesis, %d solo citadas)", d$imagenes, d$figuras, d$img_citadas),
                                 sprintf("En el periodo: %s. Total de llamadas registradas: %d.", acc, d$claude_total)))),
    "<h2>6. Logros obtenidos en el periodo</h2>",
    if (length(d$logros_periodo)) paste0("<p>", e(paste(d$logros_periodo, collapse = " · ")), "</p>") else "<p>Ninguno.</p>",
    "<p class='rep-note'>Logros acumulados: ", d$logros_total, ".</p>",
    "<h2>7. Observaciones</h2>",
    if (length(d$observaciones)) paste0("<ul>", paste0("<li>", e(d$observaciones), "</li>", collapse = ""), "</ul>") else "<p>Sin observaciones.</p>",
    "<p class='rep-foot'>Reporte generado automáticamente por Mi Tesis ", e(d$app), " con los datos que registra la app. ",
    "Describe cantidades y fechas; no evalúa la calidad del contenido.</p>",
    "</div>")
}
REP_CSS <- "
.rep{font-family:'Segoe UI',Arial,sans-serif;color:#222;max-width:900px;margin:0 auto;line-height:1.45}
.rep h1{font-size:24px;margin:0 0 6px;color:#3b2f8f}.rep h2{font-size:18px;margin:22px 0 8px;color:#3b2f8f;border-bottom:2px solid #e3e1f5;padding-bottom:4px}
.rep-sub{font-size:15px;color:#444}.rep-head{border-bottom:3px solid #764ba2;padding-bottom:10px}
.rep-t{border-collapse:collapse;width:100%;font-size:14px}.rep-t th,.rep-t td{border:1px solid #ddd;padding:6px 8px;text-align:left;vertical-align:top}
.rep-t thead th{background:#f1effa}.rep-t .r{text-align:right}.rep-ind th{width:45%;background:#faf9ff;font-weight:600}
.rep-dif{color:#555;font-size:13px}.rep-note{font-size:13px;color:#555}.rep-foot{font-size:12px;color:#666;margin-top:24px;border-top:1px solid #ddd;padding-top:8px}
@media print{.rep h2{page-break-after:avoid}.rep-t{page-break-inside:auto}}"

reporte_html_file <- function(d) {
  paste0("<!DOCTYPE html><html lang='es'><head><meta charset='utf-8'><title>Reporte de avance ", fmt_fecha(d$generado),
         "</title><style>body{margin:24px}", REP_CSS, "</style></head><body>", reporte_html_body(d), "</body></html>")
}

# Word version (only if officer is installed)
reporte_docx <- function(d, path) {
  if (!requireNamespace("officer", quietly = TRUE)) return(NULL)
  doc <- officer::read_docx()
  add <- function(t, st = "Normal") doc <<- officer::body_add_par(doc, t, style = st)
  tab <- function(df) doc <<- officer::body_add_table(doc, df, style = "table_template")
  add("Reporte de avance de la tesis", "heading 1")
  add(paste0(d$autora, if (nzchar(d$titulo)) paste0(" · ", d$titulo) else ""))
  add(sprintf("Periodo: %s al %s (%d días). Generado: %s", rep_fecha((d$desde)), rep_fecha((d$hasta)), d$dias_periodo, fmt_fecha(d$generado)))
  add("1. Resumen", "heading 2")
  tab(data.frame(Indicador = c("Avance total", "Etapa actual", "Palabras en total", "Palabras nuevas en el periodo", "Días con actividad",
                               "Días con meta cumplida", "Tiempo registrado", "Días seguidos", "Consultas a Claude"),
                 Valor = c(paste0(d$avance, " %"), d$etapa, sprintf("%s (≈ %s páginas)", fmt_int(d$palabras_total), d$paginas), fmt_int(d$palabras_periodo),
                           sprintf("%d de %d", d$dias_activos, d$dias_periodo), d$dias_meta, fmt_minutos(d$minutos_periodo), d$racha, d$claude_periodo)))
  add("2. Avance por etapa", "heading 2")
  tab(data.frame(Etapa = vapply(RUTA, function(r) r$titulo, ""), Avance = paste0(vapply(RUTA, function(r) d$steps[[r$key]], 0), " %")))
  add("3. Extensión por parte", "heading 2")
  pt <- d$partes; names(pt) <- c("Parte", "Palabras", "Meta orientativa", "Avance %", "Última modificación"); tab(pt)
  add("4. Actividad por semana", "heading 2")
  sm <- d$semanas; names(sm) <- c("Semana", "Días con actividad", "Palabras nuevas", "Minutos"); tab(sm)
  add("5. Investigación y fuentes", "heading 2")
  add(sprintf("Apuntes: %d · Referencias: %d (%d verificadas, %d revisadas a mano, %d sin verificar) · Imágenes: %d (%d figuras)",
              d$apuntes, d$refs, d$refs_ok, d$refs_manual, d$refs_sin, d$imagenes, d$figuras))
  add("6. Logros obtenidos en el periodo", "heading 2")
  add(if (length(d$logros_periodo)) paste(d$logros_periodo, collapse = " · ") else "Ninguno.")
  add("7. Observaciones", "heading 2")
  for (o in if (length(d$observaciones)) d$observaciones else "Sin observaciones.") add(paste("•", o))
  add(paste("Reporte generado automáticamente por Mi Tesis", d$app, ". Describe cantidades y fechas; no evalúa la calidad del contenido."))
  print(doc, target = path)
  path
}

# ---------------------------------------------------------------- save (work folder + Google Drive)
reporte_guardar <- function(tm, d) {
  dir <- rep_dir(tm)
  stamp <- format(as.POSIXct(d$generado), "%Y-%m-%d_%H%M")
  base <- paste0("Reporte_avance_tesis_", stamp)
  f_html <- file.path(dir, paste0(base, ".html")); write_utf8(reporte_html_file(d), f_html)
  f_docx <- tryCatch(reporte_docx(d, file.path(dir, paste0(base, ".docx"))), error = function(e) { tm$log("reporte docx: ", conditionMessage(e)); NULL })
  # trend file: one line per report
  linea <- data.frame(fecha = d$generado, desde = as.character(d$desde), hasta = as.character(d$hasta), avance_pct = d$avance,
                      palabras_total = d$palabras_total, palabras_periodo = d$palabras_periodo, dias_activos = d$dias_activos,
                      minutos = d$minutos_periodo, consultas_claude = d$claude_periodo, referencias_verificadas = d$refs_ok + d$refs_manual,
                      referencias_sin_verificar = d$refs_sin, imagenes = d$imagenes, etapa = d$etapa)
  f_csv <- file.path(dir, "reportes_historial.csv")
  old <- if (file.exists(f_csv)) tryCatch(utils::read.csv(f_csv, fileEncoding = "UTF-8-BOM", stringsAsFactors = FALSE), error = function(e) NULL) else NULL
  all <- if (is.null(old)) linea else rbind(old[, intersect(names(old), names(linea)), drop = FALSE][, names(linea)], linea)
  con <- file(f_csv, open = "w", encoding = "UTF-8"); writeChar("\ufeff", con, eos = NULL); utils::write.csv(all, con, row.names = FALSE); close(con)
  # index (for the comparison with the previous report and the list in Administrador)
  idx <- rep_index(tm)
  idx[[length(idx) + 1]] <- list(fecha = d$generado, desde = as.character(d$desde), hasta = as.character(d$hasta), avance = d$avance,
                                 palabras_total = d$palabras_total, palabras_periodo = d$palabras_periodo, archivo = basename(f_html), drive = "")
  files <- c(f_html, f_docx, f_csv)
  # Google Drive
  modo <- tm$config$reporte_drive_modo %||% "carpeta"
  drive <- tryCatch({
    if (identical(modo, "api")) reporte_subir_api(tm, files)
    else {
      carpeta <- tm$config$reporte_drive_carpeta %||% ""
      if (!nzchar(carpeta)) "" else {
        dest <- file.path(carpeta, REP_DRIVE_SUB); dir.create(dest, showWarnings = FALSE, recursive = TRUE)
        okc <- file.copy(files, dest, overwrite = TRUE)
        if (!all(okc)) stop("no se pudo copiar a ", dest)
        normalizePath(dest, winslash = "/")
      }
    }
  }, error = function(e) { tm$log("reporte drive: ", conditionMessage(e)); paste("ERROR:", conditionMessage(e)) })
  idx[[length(idx)]]$drive <- drive
  safe_write(file.path(dir, "reportes.json"), function(p) jsonlite::write_json(list(app_version = APP_VERSION, reportes = idx), p, auto_unbox = TRUE, pretty = TRUE))
  tm$log("Reporte de avance guardado: ", basename(f_html), if (nzchar(drive)) paste0(" · Drive: ", drive) else "")
  list(html = f_html, docx = f_docx, csv = f_csv, drive = drive)
}

# Direct upload with the googledrive package (option "api"). The first time it opens the browser to sign in.
reporte_subir_api <- function(tm, files) {
  if (!requireNamespace("googledrive", quietly = TRUE)) stop("Falta el paquete googledrive (install.packages(\"googledrive\")).")
  cache <- file.path(tm$data_dir, ".gargle"); dir.create(cache, showWarnings = FALSE)
  old <- options(gargle_oauth_cache = cache, rlang_interactive = TRUE); on.exit(options(old))
  email <- tm$config$reporte_drive_email %||% ""
  googledrive::drive_auth(email = if (nzchar(email)) email else TRUE, cache = cache)
  fol <- googledrive::drive_find(q = sprintf("name = '%s' and mimeType = 'application/vnd.google-apps.folder' and trashed = false", REP_DRIVE_SUB), n_max = 1)
  if (!nrow(fol)) fol <- googledrive::drive_mkdir(REP_DRIVE_SUB)
  for (f in files) googledrive::drive_upload(f, path = fol, name = basename(f), overwrite = TRUE)
  paste0("Google Drive (cuenta ", if (nzchar(email)) email else "conectada", ") › ", REP_DRIVE_SUB)
}

# Automatic weekly report (called when the app opens)
reporte_auto <- function(tm) {
  if (!isTRUE(tm$config$reporte_auto)) return(invisible(NULL))
  if (identical(tm$config$reporte_drive_modo %||% "carpeta", "carpeta") && !nzchar(tm$config$reporte_drive_carpeta %||% "")) return(invisible(NULL))
  idx <- rep_index(tm)
  last <- if (length(idx)) as.Date(substr(idx[[length(idx)]]$fecha, 1, 10)) else as.Date("2000-01-01")
  if (as.numeric(Sys.Date() - last) < 7) return(invisible(NULL))
  tryCatch(reporte_guardar(tm, reporte_datos(tm, "ultimo")), error = function(e) tm$log("reporte automático: ", conditionMessage(e)))
}
