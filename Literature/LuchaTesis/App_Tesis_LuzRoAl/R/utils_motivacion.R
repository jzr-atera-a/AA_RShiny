# ============================================================================
# MOTIVACIÓN: actividad diaria, meta del día, días seguidos, logros, diploma y
# resumen semanal para la familia.
#
# Stored in proyecto.json (new fields of version 1.4.0, they default to empty):
#   actividad = { dias: { "2026-11-29": {palabras, minutos, partes:[keys]} },
#                 ultima: {tab, key, titulo, cuando} }
#   logros    = { "<id>": {fecha, titulo} }
# ============================================================================

hoy_str <- function(d = Sys.Date()) format(as.Date(d), "%Y-%m-%d")
DIAS_SEMANA <- c("domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado")
MESES_LARGO <- c("enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre")
fecha_dia <- function(d) { d <- as.Date(d); lt <- as.POSIXlt(d); sprintf("%s %d de %s", DIAS_SEMANA[lt$wday + 1], lt$mday, MESES_LARGO[lt$mon + 1]) }
fmt_minutos <- function(m) { m <- round(as.numeric(m %||% 0)); if (m < 60) sprintf("%d min", m) else sprintf("%d h %02d min", m %/% 60, m %% 60) }

# Day record helpers --------------------------------------------------------
dia_info <- function(dias, d) {
  x <- dias[[hoy_str(d)]] %||% list()
  list(palabras = as.numeric(x$palabras %||% 0), minutos = as.numeric(x$minutos %||% 0), partes = unlist(x$partes %||% list()))
}
dia_trabajado <- function(x) (x$palabras %||% 0) > 0 || (x$minutos %||% 0) >= 1
meta_cumplida <- function(x, cfg) {
  (x$palabras %||% 0) >= as.numeric(cfg$meta_palabras %||% 150) || (x$minutos %||% 0) >= as.numeric(cfg$meta_minutos %||% 20)
}
# Consecutive worked days ending today (or yesterday, so the streak is not "lost" before she starts today)
racha <- function(dias, hoy = Sys.Date()) {
  d <- as.Date(hoy)
  if (!dia_trabajado(dia_info(dias, d))) d <- d - 1
  n <- 0
  while (dia_trabajado(dia_info(dias, d))) { n <- n + 1; d <- d - 1 }
  n
}
dias_mes <- function(dias, ref = Sys.Date()) {
  m <- format(as.Date(ref), "%Y-%m")
  ks <- names(dias)[substr(names(dias), 1, 7) == m]
  sum(vapply(ks, function(k) dia_trabajado(dia_info(dias, k)), logical(1)))
}
dias_meta_total <- function(dias, cfg) sum(vapply(names(dias), function(k) meta_cumplida(dia_info(dias, k), cfg), logical(1)))

# Logros -------------------------------------------------------------------
# check(tm) returns TRUE when achieved. Chapter logros are added per chapter (logros_def).
logros_def <- function(tm) {
  total_words <- function() tm$parts_words(INTRO_PARTS) + tm$chapters_words() + tm$parts_words(CONCL_PARTS)
  ok_refs <- function() sum(tm$lib$refs$estado %in% c("verificada", "manual"))
  dias <- function() tm$project$actividad$dias %||% list()
  base <- list(
    list(id = "guia", emoji = "📖", titulo = "Leyó la guía", texto = "Ya sabe qué se espera de una buena tesis.", check = function() isTRUE(tm$project$guide_read)),
    list(id = "idea1", emoji = "💡", titulo = "Su primera idea", texto = "Anotó la primera idea para su tesis.", check = function() length(tm$ideas()) >= 1),
    list(id = "ideas3", emoji = "✨", titulo = "Tres ideas anotadas", texto = "Ya tiene de dónde escoger.", check = function() length(tm$ideas()) >= 3),
    list(id = "tema", emoji = "🎯", titulo = "Eligió su tema", texto = "Su tesis ya tiene rumbo.", check = function() !is.null(tm$chosen())),
    list(id = "bosquejo", emoji = "🗺️", titulo = "Bosquejo completo", texto = "Título, pregunta, objetivos y capítulos listos.", check = function() tm$outline_pct() >= 100),
    list(id = "pal1000", emoji = "✍️", titulo = "Mil palabras escritas", texto = "Unas tres páginas de su tesis.", check = function() total_words() >= 1000),
    list(id = "pal5000", emoji = "📝", titulo = "Cinco mil palabras", texto = "Unas quince páginas. ¡Un capítulo entero!", check = function() total_words() >= 5000),
    list(id = "pal10000", emoji = "📜", titulo = "Diez mil palabras", texto = "Unas treinta y tres páginas escritas.", check = function() total_words() >= 10000),
    list(id = "pal25000", emoji = "🏆", titulo = "Veinticinco mil palabras", texto = "Más de ochenta páginas: el tamaño de una tesis.", check = function() total_words() >= 25000),
    list(id = "intro", emoji = "🚪", titulo = "Introducción completa", texto = "La puerta de entrada de su tesis está lista.", check = function() tm$progress()$steps$intro >= 100),
    list(id = "caps", emoji = "📚", titulo = "Todos los capítulos", texto = "El cuerpo de la tesis está escrito.", check = function() length(tm$chapters()) > 0 && tm$progress()$steps$caps >= 100),
    list(id = "concl", emoji = "🏁", titulo = "Conclusiones completas", texto = "Respondió su pregunta de investigación.", check = function() tm$progress()$steps$concl >= 100),
    list(id = "fuentes10", emoji = "🔎", titulo = "Diez fuentes verificadas", texto = "Su tesis se apoya en fuentes comprobadas.", check = function() ok_refs() >= 10),
    list(id = "apuntes10", emoji = "🗂️", titulo = "Diez apuntes", texto = "Su biblioteca de apuntes ya crece.", check = function() nrow(tm$lib$rows) >= 10),
    list(id = "imagen1", emoji = "🖼️", titulo = "Su primera imagen", texto = "Guardó la primera figura para su tesis.", check = function() !is.null(tm$img) && nrow(tm$img$rows) >= 1),
    list(id = "meta1", emoji = "⭐", titulo = "Cumplió su meta del día", texto = "La primera vez que alcanza su meta diaria.", check = function() dias_meta_total(dias(), tm$config) >= 1),
    list(id = "meta10", emoji = "🌟", titulo = "Diez días con la meta cumplida", texto = "La constancia es la que termina las tesis.", check = function() dias_meta_total(dias(), tm$config) >= 10),
    list(id = "racha3", emoji = "🔥", titulo = "Tres días seguidos", texto = "Tres días seguidos trabajando en su tesis.", check = function() racha(dias()) >= 3),
    list(id = "racha7", emoji = "💪", titulo = "Una semana seguida", texto = "¡Siete días seguidos!", check = function() racha(dias()) >= 7),
    list(id = "tesis", emoji = "🎓", titulo = "¡Tesis completa!", texto = "Terminó de escribir su tesis. ¡Felicidades!", check = function() tm$progress()$overall >= 100)
  )
  caps <- tm$chapters(); meta <- as.numeric(tm$config$chapter_target %||% 4000)
  cap_l <- lapply(seq_along(caps), function(i) {
    ch <- caps[[i]]
    list(id = paste0("capfin_", ch$id), emoji = "📗", titulo = sprintf("Terminó el capítulo %d", i),
         texto = sprintf("«%s» ya alcanzó su extensión.", ch$titulo %||% ""), check = function() tm$words(tm$chapter_key(ch$id)) >= meta)
  })
  c(base[1:5], cap_l, base[-(1:5)])
}

# Diploma (printable) -------------------------------------------------------
diploma_ui <- function(nombre, logro, fecha) {
  div(class = "diploma",
      div(class = "diploma-inner",
          div(class = "diploma-top", "Reconocimiento"),
          div(class = "diploma-emoji", logro$emoji),
          div(class = "diploma-to", "Se otorga con cariño a"),
          div(class = "diploma-name", if (nzchar(nombre)) nombre else "la autora de esta tesis"),
          div(class = "diploma-for", "por alcanzar el logro"),
          div(class = "diploma-logro", logro$titulo),
          div(class = "diploma-text", logro$texto),
          div(class = "diploma-carrera", sprintf("en el camino de su tesis de Licenciatura en %s", CARRERA)),
          div(class = "diploma-date", paste("Ciudad de México,", fecha_larga(as.Date(substr(fecha, 1, 10))))),
          div(class = "diploma-foot", "Mi Tesis · reconocimiento personal (no es un documento oficial de la universidad)")))
}

# Weekly summary for the family ---------------------------------------------
resumen_semana <- function(tm, hasta = Sys.Date()) {
  cfg <- tm$config; dias <- tm$project$actividad$dias %||% list()
  rango <- as.Date(hasta) - 6:0
  info <- lapply(rango, function(d) dia_info(dias, d))
  trab <- sum(vapply(info, dia_trabajado, logical(1)))
  metas <- sum(vapply(info, function(x) meta_cumplida(x, cfg), logical(1)))
  pal <- sum(vapply(info, function(x) x$palabras, numeric(1)))
  mins <- sum(vapply(info, function(x) x$minutos, numeric(1)))
  partes <- unique(unlist(lapply(info, function(x) x$partes)))
  partes_t <- vapply(partes, function(k) tm$part_title(k), "")
  lg <- tm$project$logros %||% list()
  nuevos <- Filter(function(l) !is.null(l$fecha) && as.Date(substr(l$fecha, 1, 10)) >= min(rango), lg)
  p <- tm$progress()
  total <- tm$parts_words(INTRO_PARTS) + tm$chapters_words() + tm$parts_words(CONCL_PARTS)
  quien <- cfg$familia_nombre %||% ""
  yo <- if (nzchar(cfg$nombre_corto %||% "")) cfg$nombre_corto else cfg$author_name %||% ""
  lineas <- c(
    sprintf("Hola%s 👋 Este es mi avance en la tesis (del %s al %s):", if (nzchar(quien)) paste0(" ", quien) else "",
            fecha_dia(min(rango)), fecha_dia(max(rango))),
    sprintf("• Trabajé %d de 7 días%s y cumplí mi meta %d %s.", trab,
            if (racha(dias, hasta) >= 2) sprintf(" (llevo %d seguidos)", racha(dias, hasta)) else "", metas, if (metas == 1) "día" else "días"),
    sprintf("• Escribí %s palabras (≈ %s páginas) en %s.", fmt_int(pal), format(round(pal / 300, 1), decimal.mark = ","), fmt_minutos(mins)),
    if (length(partes_t)) sprintf("• Avancé en: %s.", paste(utils::head(unique(partes_t), 5), collapse = "; ")),
    if (length(nuevos)) sprintf("• Logros: %s.", paste(vapply(nuevos, function(l) l$titulo, ""), collapse = ", ")),
    sprintf("• Mi tesis va en %d %% (%s palabras en total). %s", p$overall, fmt_int(total), p$next_step),
    if (nzchar(yo)) sprintf("Con cariño, %s", yo))
  list(texto = paste(Filter(Negate(is.null), lineas), collapse = "\n"), dias = trab, metas = metas, palabras = pal, minutos = mins)
}
