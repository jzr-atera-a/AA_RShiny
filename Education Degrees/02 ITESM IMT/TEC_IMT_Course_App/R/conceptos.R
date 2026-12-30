# R/conceptos.R - "Conceptos y formulas" tab (after the Learn tab of AgentForge Academy, with LaTeX):
# key ideas, formula cards typeset with KaTeX (www/katex, bundled), a step-by-step derivation player, a worked example,
# Plotly charts with "how to read it", common mistakes and takeaways, and the formulas and exam questions found in the
# student's own documents (data/material/<id>.json).
tex <- function(x, display = FALSE, cls = NULL) tags$div(class = paste("tex", if (display) "tex-d", cls), if (display) paste0("$$", x, "$$") else x)
conceptos_ui <- function(c0, t) {
  pfx <- paste0(c0$id, "_", t$id)
  m <- mat_get(c0$id)
  mf <- if (!is.null(m)) head(m$formulas, 16) else list()
  mq <- if (!is.null(m)) head(Filter(function(q) nchar(q$q) > 25, m$questions), 8) else list()
  tagList(
    if (length(t$cards)) tagList(tags$h3(class = "lq-h3", icon("key"), " Ideas clave"),
      tags$div(class = "cx-cards", lapply(t$cards, function(k) tags$div(class = "cx-card", tags$div(class = "tex cx-t", k$t), tags$div(class = "tex cx-b", k$b))))),
    if (length(t$formulas)) tagList(tags$h3(class = "lq-h3", icon("square-root-alt"), " F\u00f3rmulas"),
      tags$div(class = "cx-fgrid", lapply(t$formulas, function(f) tags$div(class = paste("cx-f", if (nchar(f$tex) > 68) "cx-wide"),
        tags$div(class = "tex cx-fn", f$name), tex(f$tex, TRUE),
        if (length(f$where)) tags$div(class = "tex cx-where", tags$b("donde "), f$where),
        if (!is.null(f$note)) tags$div(class = "tex cx-note", f$note))))),
    lapply(t$derivs, function(d) tags$div(class = "cx-deriv",
      tags$div(class = "cx-dh", icon("stream"), " ", tags$span(class = "tex", d$title),
        tags$span(class = "cx-dbtns", tags$button(type = "button", class = "btn btn-default btn-xs cx-prev", icon("step-backward"), " Anterior"),
                  tags$button(type = "button", class = "btn btn-gold btn-xs cx-next", icon("step-forward"), " Siguiente paso"),
                  tags$button(type = "button", class = "btn btn-default btn-xs cx-all", "Ver todo"))),
      tags$div(class = "cx-dcount muted"),
      tags$ol(class = "cx-steps", lapply(d$steps, function(s) tags$li(class = "cx-step", tex(s$tex, TRUE), tags$div(class = "tex cx-why", s$why)))))),
    if (!is.null(t$example)) tags$div(class = "cx-ex", tags$div(class = "cx-dh", icon("calculator"), " Ejemplo resuelto: ", tags$span(class = "tex", t$example$title)),
      tags$div(class = "tex cx-setup", t$example$setup),
      tags$ol(class = "cx-exsteps", lapply(t$example$steps, function(s) tags$li(class = "tex", s))),
      tags$div(class = "success-box tex", icon("check-circle"), " ", t$example$result)),
    if (length(t$visuals)) visuals_ui(t$visuals, pfx),
    if (length(t$pitfalls) || length(t$takeaways)) tags$div(class = "cx-pt",
      tags$div(class = "cx-pit", tags$div(class = "cx-dh", "\u26a0 Errores comunes"), tags$ul(lapply(t$pitfalls, function(x) tags$li(class = "tex", x)))),
      tags$div(class = "cx-take", tags$div(class = "cx-dh", "\u2713 Para recordar"), tags$ul(lapply(t$takeaways, function(x) tags$li(class = "tex", x))))),
    if (length(mf) || length(mq)) tags$div(class = "mat-box cx-mine",
      tags$div(class = "mat-box-h", icon("folder-open"), " De tus apuntes y ex\u00e1menes de esta materia"),
      tags$p(class = "muted", "Extra\u00eddo del texto de tus propios archivos (pesta\u00f1a \u00abTu material\u00bb): compara estas expresiones y preguntas con las f\u00f3rmulas de arriba."),
      if (length(mf)) tags$div(class = "f-grid", lapply(mf, function(f) tags$div(class = "f-card", tags$div(class = "f-expr2", f$f), tags$div(class = "muted f-src", f$doc)))),
      if (length(mq)) tags$ol(class = "cx-myq", lapply(mq, function(q) tags$li(q$q, tags$span(class = "muted", paste0("  \u2014 ", q$doc)))))))
}
