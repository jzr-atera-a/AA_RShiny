# R/plan.R - the study plan (data/plan.json): programme, areas, semesters and the 67 course entries.
#
# One course entry:
#   id (clave without spaces), clave, nombre, en (English name), sem (0 = remedial), cl, l, u, ca (hours and credits),
#   area, tipo, descripcion, temario[], requisitos (text), req_ids[] (prerequisite ids), biblio[], fuente, url (SAMP),
#   sintetico (department page), nota
# Everything else in the app (navigation, pages, charts, search) is derived from this file.

load_plan <- function(path = "data/plan.json") {
  p <- jsonlite::read_json(path, simplifyVector = FALSE)
  names(p$courses) <- vapply(p$courses, function(c0) c0$id, "")
  for (id in names(p$courses)) {
    c0 <- p$courses[[id]]
    c0$req_ids <- unlist(c0$req_ids) %||% character(0)
    c0$temario <- unlist(c0$temario) %||% character(0)
    c0$biblio  <- unlist(c0$biblio) %||% character(0)
    c0$sem_id  <- p$semesters[[c0$sem + 1]]$id
    p$courses[[id]] <- c0
  }
  # who depends on whom (the courses each course opens)
  for (id in names(p$courses)) p$courses[[id]]$opens <- names(Filter(function(x) id %in% x$req_ids, p$courses))
  names(p$semesters) <- vapply(p$semesters, function(s) s$id, "")
  p
}

course <- function(id) PLAN$courses[[id]]
sem_courses <- function(sem_id) unname(Filter(function(c0) identical(c0$sem_id, sem_id), PLAN$courses))
area_col <- function(a) PLAN$areas[[a]]$color %||% "#64748B"
area_lab <- function(a) PLAN$areas[[a]]$label %||% a
sem_label <- function(n) PLAN$semesters[[n + 1]]$label
sem_short <- function(n) PLAN$semesters[[n + 1]]$short
hours_txt <- function(c0) sprintf("%s-%s-%s \u00b7 %s CA", c0$cl, c0$l, c0$u, fmt_ca(c0$ca))
fmt_ca <- function(x) { x <- as.numeric(x); if (abs(x - round(x)) < 1e-9) as.character(round(x)) else format(x, nsmall = 1) }

# a data.frame of the whole plan, for tables and charts
plan_frame <- function() {
  cs <- PLAN$courses
  data.frame(id = names(cs), clave = vapply(cs, function(x) x$clave, ""), nombre = vapply(cs, function(x) x$nombre, ""),
             sem = vapply(cs, function(x) as.integer(x$sem), 0L), area = vapply(cs, function(x) x$area, ""),
             tipo = vapply(cs, function(x) x$tipo, ""),
             cl = vapply(cs, function(x) as.numeric(x$cl), 0), l = vapply(cs, function(x) as.numeric(x$l), 0),
             u = vapply(cs, function(x) as.numeric(x$u), 0), ca = vapply(cs, function(x) as.numeric(x$ca), 0),
             nreq = vapply(cs, function(x) length(x$req_ids), 0L), nopen = vapply(cs, function(x) length(x$opens), 0L),
             stringsAsFactors = FALSE)
}

# all prerequisites of a course, transitively (the chain that leads to it)
req_chain <- function(id, seen = character(0)) {
  for (r in course(id)$req_ids) if (!r %in% seen) seen <- req_chain(r, c(seen, r))
  seen
}
# everything a course unlocks, transitively
open_chain <- function(id, seen = character(0)) {
  for (r in course(id)$opens) if (!r %in% seen) seen <- open_chain(r, c(seen, r))
  seen
}
