# R/learn.R - the study tools adapted from AgentForge Academy, for every course of the plan:
#   * "Diagrama animado" (kind arq): an animated architecture of the course's subject (www/js/tec_flow.js) with Play,
#     step and speed controls, travelling tokens and SVG/PNG export; design decisions, a parts table and readings.
#   * "Simulador" (kind sim): interactive simulators (R/sims.R) with sliders, a Plotly chart and computed values.
#   * "Laboratorio de c\u00f3digo" (kind codelab): R exercises in the Ace editor, checked by hidden tests in a separate
#     R process (tools/practice/runner_r.R), with progressive hints and the reference solution.
#   * "Autoevaluaci\u00f3n" (kind autoeval): quiz with explanations, exit check with key points (self-assessed) and a
#     mastery card; results are kept on this computer (progress file) and summarised in "Mi progreso".
# Content comes from data/units/<id>.json (tabs built by work_tec/content/learn/*.py).

LEARN_KINDS <- c("arq", "conceptos", "sim", "codelab", "autoeval")

# ---- progress store (kept outside the app folder, so reinstalling the app keeps it) ---------------------------------
PROG_DIR <- local({ d <- tryCatch(tools::R_user_dir("TEC_IMT_Course_App", "data"), error = function(e) file.path(tempdir(), "tecimt"))
  Sys.getenv("TEC_PROGRESS_DIR", d) })
PROG_FILE <- file.path(PROG_DIR, "progreso.csv")
PROG_COLS <- c("ts", "course", "kind", "item", "score", "max")
.prog <- new.env()
prog_load <- function() {
  if (!is.null(.prog$df)) return(.prog$df)
  df <- if (file.exists(PROG_FILE)) tryCatch(suppressWarnings(utils::read.csv(PROG_FILE, stringsAsFactors = FALSE, encoding = "UTF-8")), error = function(e) NULL) else NULL
  if (is.null(df) || !all(PROG_COLS %in% names(df))) df <- data.frame(ts = character(0), course = character(0), kind = character(0), item = character(0), score = numeric(0), max = numeric(0), stringsAsFactors = FALSE)
  .prog$df <- df[, PROG_COLS]; .prog$df
}
prog_add <- function(course, kind, item, score, max) {
  df <- prog_load()
  row <- data.frame(ts = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), course = as.character(course), kind = as.character(kind), item = as.character(item),
                    score = as.numeric(score), max = as.numeric(max), stringsAsFactors = FALSE)
  .prog$df <- rbind(df, row)
  tryCatch({ dir.create(PROG_DIR, recursive = TRUE, showWarnings = FALSE); utils::write.csv(.prog$df, PROG_FILE, row.names = FALSE, fileEncoding = "UTF-8") },
           error = function(e) message("[progreso] no se pudo guardar: ", conditionMessage(e)))
  invisible(TRUE)
}
# mastery of one course: best quiz, share of labs passed, best exit self-assessment (weights adapt to what the course has)
course_mastery <- function(cid, df = prog_load()) {
  d <- df[df$course == cid, , drop = FALSE]; L <- LEARN_INDEX[[cid]] %||% list(quiz = 0, exit = 0, labs = 0)
  best <- function(k) { x <- d[d$kind == k & d$max > 0, , drop = FALSE]; if (!nrow(x)) NA else max(x$score / x$max) }
  q <- if (L$quiz) best("quiz") else NA
  lb <- if (L$labs) { x <- d[d$kind == "lab", , drop = FALSE]; if (!nrow(x)) NA else length(unique(x$item[x$score >= x$max])) / L$labs } else NA
  ex <- if (L$exit) { x <- d[d$kind == "exit", , drop = FALSE]; if (!nrow(x)) NA else mean(tapply(x$score / x$max, x$item, max)) * min(1, length(unique(x$item)) / L$exit) } else NA
  w <- c(quiz = if (L$quiz) 0.45 else 0, labs = if (L$labs) 0.3 else 0, exit = if (L$exit) 0.25 else 0)
  p <- c(quiz = q, labs = lb, exit = ex)
  m <- if (sum(w)) sum(w * ifelse(is.na(p), 0, p)) / sum(w) else 0
  lev <- if (!nrow(d)) "Por empezar" else if (m >= 0.85) "Dominada" else if (m >= 0.6) "Competente" else "En progreso"
  list(mastery = m, parts = p, weights = w, level = lev, n = nrow(d), last = if (nrow(d)) max(d$ts) else NA)
}
mastery_next <- function(m) {
  p <- m$parts; w <- m$weights
  if (!m$n) return("Empieza por el diagrama animado y despu\u00e9s responde el cuestionario de la autoevaluaci\u00f3n.")
  if (w[["quiz"]] > 0 && (is.na(p[["quiz"]]) || p[["quiz"]] < 0.7)) return("Repasa los temas y vuelve a contestar el cuestionario: lee la explicaci\u00f3n de cada respuesta fallada.")
  if (w[["labs"]] > 0 && (is.na(p[["labs"]]) || p[["labs"]] < 1)) return("Termina los laboratorios de c\u00f3digo pendientes; usa las pistas antes de ver la soluci\u00f3n.")
  if (w[["exit"]] > 0 && (is.na(p[["exit"]]) || p[["exit"]] < 0.8)) return("Contesta la prueba de salida sin notas y compara tu respuesta con los puntos clave.")
  "Materia dominada. Explica el diagrama animado en voz alta, sin mirarlo, para fijarlo."
}

# ---- UI pieces -----------------------------------------------------------------------------------------------------
LEVEL_COL <- c("Por empezar" = "#A9B4C4", "En progreso" = "#7FA2F7", "Competente" = "#2563EB", "Dominada" = "#111827")
aflow_ui <- function(spec, id) tags$div(class = "flow-host", id = id, `data-spec` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE, null = "null")),
                                        tags$div(class = "flow-loading", "Dibujando el diagrama\u2026"))
KIND_ES <- c(actor = "Persona", sensor = "Sensor", controller = "Controlador", actuator = "Actuador", plant = "Planta o proceso", process = "Proceso", model = "Modelo",
             store = "Memoria o datos", data = "Dato o se\u00f1al", power = "Energ\u00eda", external = "Entorno", guard = "Protecci\u00f3n", monitor = "Medici\u00f3n",
             concept = "Concepto", result = "Resultado")
flow_parts_table <- function(spec) {
  lane_lab <- setNames(vapply(spec$lanes, function(l) l$label %||% "", ""), vapply(spec$lanes, function(l) l$id, ""))
  ends <- c(vapply(spec$edges, function(e) e$from, ""), vapply(spec$edges, function(e) e$to, ""))
  tags$table(class = "kv-table ref-table parts-table",
    tags$tr(tags$th("Bloque"), tags$th("Tipo"), tags$th("Capa"), tags$th("Qu\u00e9 hace"), tags$th("Conexiones")),
    lapply(spec$nodes, function(n) tags$tr(tags$td(tags$b(n$label)), tags$td(KIND_ES[[n$kind %||% "process"]] %||% n$kind), tags$td(lane_lab[[n$lane %||% spec$lanes[[1]]$id]] %||% ""),
                                           tags$td(n$sub %||% ""), tags$td(sum(ends == n$id)))))
}
cite_box <- function(refs, id) {
  if (!length(refs)) return(NULL)
  tags$div(class = "cite-box", tags$div(class = "cite-h", icon("quote-right"), " Referencias (estilo Harvard)",
    tags$button(type = "button", class = "btn btn-default btn-xs cite-copy", `data-target` = id, icon("copy"), " Copiar")),
    tags$ol(id = id, class = "cite-list", lapply(unlist(refs), function(r) tags$li(HTML(md_inline(r))))))
}
mastery_ui <- function(cid) tags$div(class = "mastery-slot", uiOutput(paste0("mastery_", cid)))
mastery_card <- function(cid) {
  m <- course_mastery(cid); L <- LEARN_INDEX[[cid]]
  part <- function(lbl, k) if (m$weights[[k]] > 0) { v <- m$parts[[k]]
    tags$div(class = "m-part", tags$span(class = "m-l", lbl), tags$div(class = "hb-track", tags$div(class = "hb-fill", style = sprintf("width:%.0f%%", 100 * ifelse(is.na(v), 0, v)))),
             tags$span(class = "m-v", if (is.na(v)) "a\u00fan no" else sprintf("%.0f %%", 100 * v))) }
  tags$div(class = "mastery-card",
    tags$div(class = "m-top", tags$div(class = "m-ring", style = sprintf("--p:%.0f;--c:%s", 100 * m$mastery, LEVEL_COL[[m$level]]), tags$span(sprintf("%.0f%%", 100 * m$mastery))),
             tags$div(tags$div(class = "m-k", "Dominio de la materia"), tags$div(class = "m-lev", style = paste0("color:", LEVEL_COL[[m$level]]), m$level),
                      tags$div(class = "muted small-p", if (m$n) paste0(m$n, " registros \u00b7 \u00faltimo: ", m$last) else "Sin registros todav\u00eda en esta computadora."))),
    part("Cuestionario (mejor intento)", "quiz"), part("Laboratorios aprobados", "labs"), part("Prueba de salida", "exit"),
    tags$div(class = "tip-box", icon("route"), " ", mastery_next(m)))
}
quiz_ui <- function(cid, quiz) {
  if (!length(quiz)) return(NULL)
  tags$div(class = "tec-quiz", `data-course` = cid, `data-quiz` = as.character(jsonlite::toJSON(quiz, auto_unbox = TRUE)),
    tags$div(class = "lq-h", icon("question-circle"), sprintf(" Cuestionario \u00b7 %d preguntas", length(quiz))),
    tags$p(class = "muted", "Elige una respuesta en cada pregunta y pulsa Comprobar: ver\u00e1s tu puntuaci\u00f3n y la explicaci\u00f3n de cada respuesta. Se guarda tu mejor intento."),
    tags$div(class = "lq-body"))
}
exit_ui <- function(cid, ex) {
  if (!length(ex)) return(NULL)
  tags$div(class = "tec-exit", `data-course` = cid, `data-exit` = as.character(jsonlite::toJSON(ex, auto_unbox = TRUE)),
    tags$div(class = "lq-h", icon("pen-fancy"), sprintf(" Prueba de salida \u00b7 %d preguntas para contestar sin notas", length(ex))),
    tags$p(class = "muted", "Escribe tu respuesta primero. Despu\u00e9s muestra los puntos clave, marca los que tu respuesta s\u00ed cubre y guarda tu autoevaluaci\u00f3n."),
    tags$div(class = "lq-body"))
}
codelab_ui <- function(cid, labs) {
  if (!length(labs)) return(NULL)
  tagList(lapply(labs, function(l) {
    lid <- paste0(cid, "_", l$id)
    tags$div(class = "codelab", id = paste0("lab-", lid),
      tags$div(class = "cl-grid",
        tags$div(class = "cl-brief",
          tags$div(class = "cl-title", tags$span(class = "mchip c-par", "R"), " ", l$title),
          tags$div(class = "cl-prompt", HTML(md_inline(l$prompt))),
          tags$div(class = "cl-tests", tags$b(sprintf("%d pruebas ocultas comparan tu resultado con el de la soluci\u00f3n:", length(l$tests))),
                   tags$ul(lapply(l$tests, function(x) tags$li(tags$code(x$expr))))),
          tags$details(class = "cl-hints", tags$summary(icon("lightbulb"), sprintf(" Pistas (%d)", length(l$hints))), tags$ol(lapply(unlist(l$hints), function(h) tags$li(HTML(md_inline(h))))))),
        tags$div(class = "cl-editor",
          tags$div(class = "ace-host", id = paste0("ace-", lid), `data-lab` = lid, `data-code` = l$starter),
          tags$div(class = "cl-btns",
            tags$button(type = "button", class = "btn btn-gold cl-run", `data-lab` = lid, icon("play"), " Ejecutar pruebas"),
            tags$button(type = "button", class = "btn btn-default cl-reset", `data-lab` = lid, icon("undo"), " Volver al inicio"),
            tags$button(type = "button", class = "btn btn-default cl-sol", `data-lab` = lid, icon("eye"), " Ver soluci\u00f3n"),
            tags$span(class = "muted small-p", "Ctrl/Cmd + Enter ejecuta")),
          tags$pre(class = "cl-solution", style = "display:none", l$solution),
          tags$div(class = "cl-res", id = paste0("labres-", lid), tags$div(class = "muted", "Ejecuta las pruebas para ver el resultado aqu\u00ed."))))) }))
}

learn_page_ui <- function(c0, t) {
  cid <- c0$id
  head <- tags$div(class = "unit-head", tags$div(class = "uh-kicker", paste(c0$clave, t$tab, sep = " \u00b7 ")), tags$h2(class = "uh-title", t$title),
                   if (!is.null(t$tagline)) tags$p(class = "uh-tag", t$tagline))
  lead <- if (!is.null(t$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " La idea central"), tags$p(class = if (identical(t$kind, "conceptos")) "tex", HTML(md_inline(t$lead))))
  body <- switch(t$kind,
    arq = tagList(
      tags$div(class = "tip-box", icon("info-circle"), " ", tags$b("C\u00f3mo leerlo. "), "Las columnas son capas; los bloques, componentes coloreados por tipo. Pulsa ",
               tags$b("Reproducir"), ": cada paso ilumina los bloques que intervienen, unos puntos viajan por las conexiones activas y el texto explica qu\u00e9 pasa y por qu\u00e9. ",
               "Con el reproductor detenido, pasa el cursor por un bloque para ver sus conexiones. Exporta con SVG o PNG."),
      aflow_ui(t$flow, paste0("flow-", cid, "-", t$id)),
      if (length(t$extra)) lapply(seq_along(t$extra), function(i) aflow_ui(t$extra[[i]], paste0("flow-", cid, "-", t$id, "-x", i))),
      if (length(t$notes)) tagList(tags$h3(class = "lq-h3", "Decisiones de dise\u00f1o"),
        tags$div(class = "chapter-grid", lapply(t$notes, function(n) tags$div(class = "chapter-card", tags$div(class = "ch-title", n$t), tags$div(class = "ch-desc", HTML(md_inline(n$b))))))),
      tags$h3(class = "lq-h3", "Bloques del diagrama"), flow_parts_table(t$flow),
      cite_box(t$refs, paste0("cite-", cid))),
    conceptos = conceptos_ui(c0, t),
    sim = tagList(lapply(seq_along(t$sims), function(k) sim_ui(t$sims[[k]], paste0(cid, "_", k)))),
    codelab = tagList(tags$div(class = "tip-box", icon("code"), " Escribe R en el editor y pulsa ", tags$b("Ejecutar pruebas"),
                               ". Tu c\u00f3digo corre en un proceso aparte de R en esta computadora (l\u00edmite de 5 s por prueba); las pruebas comparan tus resultados con los de la soluci\u00f3n de referencia."),
                      codelab_ui(cid, t$labs)),
    autoeval = fluidRow(column(8, quiz_ui(cid, t$quiz), exit_ui(cid, t$exit)), column(4, mastery_ui(cid),
      tags$div(class = "lq-side", tags$div(class = "lq-h", icon("compass"), " Ruta de estudio"),
               tags$ol(tags$li("Diagrama animado: rep\u00edtelo paso a paso."), tags$li("Temas: notas, ejemplo resuelto y f\u00f3rmulas."),
                       tags$li("Simulador y laboratorio de c\u00f3digo, si la materia los tiene."), tags$li("Cuestionario y prueba de salida."), tags$li("Tu material: tus ex\u00e1menes y tareas reales."))))),
    NULL)
  tags$div(class = "unit-pane learn-pane", head, lead, body)
}

# index of what each course offers (for mastery weights and the progress page)
LEARN_INDEX <- list()
build_learn_index <- function() {
  for (cid in names(UNITS)) {
    tabs <- UNITS[[cid]]$tabs; get <- function(k) Filter(function(t) identical(t$kind, k), tabs)
    a <- get("autoeval"); cl <- get("codelab")
    LEARN_INDEX[[cid]] <<- list(quiz = sum(vapply(a, function(t) length(t$quiz), 0)), exit = sum(vapply(a, function(t) length(t$exit), 0)),
                                labs = sum(vapply(cl, function(t) length(t$labs), 0)), arq = length(get("arq")), sim = sum(vapply(get("sim"), function(t) length(t$sims), 0)))
  }
}

# ---- code labs ---------------------------------------------------------------------------------------------------
LAB_INDEX <- list()
build_lab_index <- function() for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (identical(t$kind, "codelab")) for (l in t$labs) LAB_INDEX[[paste0(cid, "_", l$id)]] <<- c(l, list(course = cid))
rscript_cmd <- function() file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
run_lab <- function(lab, code, timeout_total = 25) {
  job <- list(code = code, reference = lab$solution, setup = lab$setup %||% "", timeout = lab$timeout %||% 5,
              tests = lapply(lab$tests, function(t) list(name = t$name %||% t$expr, expr = t$expr, tol = t$tol %||% 1e-6, kind = t$kind %||% "eq")))
  f <- tempfile(fileext = ".json"); on.exit(unlink(f), add = TRUE)
  writeLines(enc2utf8(as.character(jsonlite::toJSON(job, auto_unbox = TRUE, null = "null"))), f, useBytes = TRUE)
  t0 <- Sys.time()
  out <- tryCatch(suppressWarnings(system2(rscript_cmd(), c("--vanilla", shQuote(normalizePath("tools/practice/runner_r.R")), shQuote(f)), stdout = TRUE, stderr = TRUE, timeout = timeout_total)),
                  error = function(e) structure(conditionMessage(e), status = 1))
  wall <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  line <- grep("^@@RESULT ", out, value = TRUE)
  if (length(line)) { res <- jsonlite::fromJSON(sub("^@@RESULT ", "", line[length(line)]), simplifyVector = FALSE); res$wall <- wall; return(res) }
  if (wall >= timeout_total - 0.5) return(list(status = "timeout", error = sprintf("Se detuvo despu\u00e9s de %.0f s. Revisa si hay un ciclo infinito.", wall), wall = wall))
  list(status = "internal_error", error = paste(tail(out, 12), collapse = "\n"), wall = wall)
}
lab_result_html <- function(res, lab) {
  if (!identical(res$status, "ok")) return(as.character(tags$div(class = "cl-r bad",
    tags$div(class = "cl-rv", switch(res$status, compile_error = "Error de sintaxis", runtime_error = "Tu c\u00f3digo se detuvo con un error", timeout = "Tiempo agotado", "Error interno")),
    tags$pre(class = "cl-err", res$error %||% ""), if (length(lab$hints)) tags$div(class = "tip-box", icon("lightbulb"), " ", HTML(md_inline(lab$hints[[1]]))))))
  ok <- res$passed == res$total
  as.character(tags$div(class = paste("cl-r", if (ok) "ok" else "bad"),
    tags$div(class = "cl-rv", if (ok) sprintf("Las %d pruebas pasaron", res$total) else sprintf("%d de %d pruebas pasaron", res$passed, res$total), tags$span(class = "muted", sprintf(" \u00b7 %.1f s", res$wall %||% 0))),
    if (ok && !is.null(lab$takeaway)) tags$div(class = "success-box", icon("check-circle"), " ", HTML(md_inline(lab$takeaway))),
    lapply(res$tests, function(t) tags$div(class = paste("cl-t", if (isTRUE(t$passed)) "pass" else "fail"),
      tags$b(if (isTRUE(t$passed)) "\u2713 " else "\u2717 "), tags$code(t$expr),
      if (!isTRUE(t$passed)) tags$div(class = "cl-td", if (!is.null(t$error)) tags$div(tags$b("Error: "), t$error),
                                      if (!is.null(t$got)) tags$div(tags$b("Obtuviste: "), tags$code(t$got)), if (!is.null(t$expected)) tags$div(tags$b("Esperado: "), tags$code(t$expected))))),
    if (!ok && length(lab$hints)) tags$div(class = "tip-box", icon("lightbulb"), " ", tags$b("Pista: "), HTML(md_inline(lab$hints[[min(length(lab$hints), 1 + res$passed %% length(lab$hints))]]))),
    if (nzchar(res$stdout %||% "")) tags$details(tags$summary("Salida de tu c\u00f3digo"), tags$pre(class = "cl-err", res$stdout))))
}

# ---- server ------------------------------------------------------------------------------------------------------
learn_server <- function(input, output, session) {
  tick <- reactiveVal(0)
  observeEvent(input$tec_prog, { p <- input$tec_prog
    if (is.null(p$course) || !(p$kind %in% c("quiz", "exit"))) return()
    prog_add(p$course, p$kind, p$item %||% p$kind, p$score, p$max); tick(tick() + 1) })
  observeEvent(input$tec_lab_run, { r <- input$tec_lab_run; lab <- LAB_INDEX[[r$id %||% ""]]; if (is.null(lab)) return()
    res <- tryCatch(run_lab(lab, r$code %||% ""), error = function(e) list(status = "internal_error", error = conditionMessage(e)))
    if (identical(res$status, "ok")) { prog_add(lab$course, "lab", lab$id, res$passed, res$total); tick(tick() + 1) }
    session$sendCustomMessage("tec_lab_res", list(id = r$id, html = lab_result_html(res, lab))) })
  for (cid in names(UNITS)) if (any(vapply(UNITS[[cid]]$tabs, function(t) identical(t$kind, "autoeval"), TRUE))) local({ cc <- cid
    output[[paste0("mastery_", cc)]] <- renderUI({ tick(); mastery_card(cc) }) })
  for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (identical(t$kind, "sim")) for (k in seq_along(t$sims)) sim_server(t$sims[[k]], paste0(cid, "_", k), input, output)
  output$progress_page <- renderUI({ tick(); progress_page_body() })
}

# ---- "Mi progreso" page ------------------------------------------------------------------------------------------
progress_page_ui <- function() tagList(
  hero(kicker = "IMT \u00b7 Mi progreso", num = "/ P", title = "Mi progreso",
       subtitle = "Tu dominio de cada materia seg\u00fan tus cuestionarios, laboratorios de c\u00f3digo y pruebas de salida. Se guarda en esta computadora y sobrevive a reinstalar la app.",
       badges = c("Cuestionarios", "Laboratorios de c\u00f3digo", "Pruebas de salida")),
  uiOutput("progress_page"))
progress_page_body <- function() {
  df <- prog_load(); ids <- names(LEARN_INDEX)
  ms <- lapply(ids, course_mastery, df = df); names(ms) <- ids
  mv <- vapply(ms, function(m) m$mastery, 0); lev <- vapply(ms, function(m) m$level, "")
  sems <- vapply(ids, function(i) as.numeric(course(i)$sem), 0)
  semv <- tapply(mv, sems, mean)
  kp <- list(type = "kpis", items = list(list(v = sum(lev != "Por empezar"), l = "materias iniciadas"), list(v = sum(lev == "Dominada"), l = "materias dominadas"),
    list(v = sprintf("%.0f %%", 100 * mean(mv)), l = "dominio promedio de la carrera"), list(v = sum(df$kind == "quiz"), l = "cuestionarios contestados"),
    list(v = length(unique(paste(df$course, df$item)[df$kind == "lab" & df$score >= df$max])), l = "laboratorios aprobados"), list(v = nrow(df), l = "registros guardados")))
  bars <- list(type = "hub_bars", title = "Dominio promedio por semestre", labels = as.list(vapply(as.numeric(names(semv)), function(s) if (s == 0) "Remedial" else paste0(s, ".\u00ba"), "")),
    values = as.list(round(100 * as.numeric(semv))), ylab = "% de dominio", stats = c(paste0("Archivo: ", PROG_FILE)),
    notes = c("Dominio = 45 % cuestionario + 30 % laboratorios + 25 % prueba de salida (los pesos se ajustan a lo que tenga cada materia)."))
  o <- order(-mv, sems)
  tagList(mat_visual_ui(kp), mat_visual_ui(bars),
    tags$div(class = "mat-box", tags$div(class = "mat-box-h", icon("th-list"), " Materias"),
      tags$div(class = "tbl-scroll", tags$table(class = "kv-table ref-table mat-table", tags$tr(lapply(c("Materia", "Sem.", "Nivel", "Dominio", "Cuestionario", "Laboratorios", "Salida", "\u00daltimo registro"), tags$th)),
        lapply(ids[o], function(i) { m <- ms[[i]]; c0 <- course(i); f <- function(v) if (is.na(v)) "\u2013" else sprintf("%.0f %%", 100 * v)
          tags$tr(tags$td(go_link(i, cls = "go-link", tags$b(c0$clave), " ", c0$nombre)), tags$td(if (c0$sem == 0) "R" else paste0(c0$sem, ".\u00ba")),
                  tags$td(tags$span(class = "mchip", style = paste0("background:", LEVEL_COL[[m$level]], ";color:#fff"), m$level)), tags$td(f(m$mastery)),
                  tags$td(f(m$parts[["quiz"]])), tags$td(f(m$parts[["labs"]])), tags$td(f(m$parts[["exit"]])), tags$td(m$last %||% "")) })))))
}
