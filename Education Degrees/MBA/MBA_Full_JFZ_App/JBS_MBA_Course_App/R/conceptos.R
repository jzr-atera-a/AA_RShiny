# R/conceptos.R - "Concepts & formulas" tab (ported from the TEC IMT app): key ideas, formula cards typeset with KaTeX
# (www/katex, bundled), a step-by-step derivation player, a worked example, Plotly charts, common mistakes and
# takeaways, and the passages of the course material and of your own written work that use the same ideas.
tex <- function(x, display = FALSE, cls = NULL) tags$div(class = paste("tex", if (display) "tex-d", cls), if (display) paste0("$$", x, "$$") else x)
mine_box <- function(ps, title = "In the course material and your work") {
  if (!length(ps)) return(NULL)
  pbox(title, icon_name = "folder-open", status = "info",
    tags$p(class = "muted", "Passages from the extracted course material and from your submitted work that deal with these ideas:"),
    lapply(ps, function(x) tags$div(class = "mine-q", "\u201c", x$q, "\u201d", tags$span(class = "ctx-doc", " \u2014 ", x$doc))))
}
conceptos_ui <- function(c0, t) {
  pfx <- paste0(c0$id, "_", t$id)
  tagList(
    mine_box(t$mine),
    if (length(t$cards)) pbox("Key ideas", icon_name = "key", status = "warning", sub = length(t$cards),
      tags$p(class = "cx-intro", "The ideas to understand before using the formulas. Each card defines one in a few lines; if the course material or your own work discusses it, the passage appears underneath."),
      tags$div(class = "cx-cards", lapply(t$cards, function(k) tags$div(class = "cx-card", tags$div(class = "tex cx-t", k$t), tags$div(class = "tex cx-b", HTML(md_inline(k$b))), ctx_quote(k$ctx))))),
    if (length(t$formulas)) pbox("Formulas", icon_name = "square-root-alt", status = "dark", sub = length(t$formulas),
      tags$p(class = "cx-intro", "Each card gives the formula, what every symbol means (\u201cwhere\u201d), what it says in words and when to use it."),
      tags$div(class = "cx-fgrid", lapply(t$formulas, function(f) tags$div(class = paste("cx-f", if (nchar(f$tex) > 68) "cx-wide"),
        tags$div(class = "tex cx-fn", f$name), tex(f$tex, TRUE),
        if (length(f$where)) tags$div(class = "tex cx-where", tags$b("where "), f$where),
        if (!is.null(f$desc)) tags$div(class = "tex cx-desc", tags$b("What it says: "), HTML(md_inline(f$desc))),
        if (!is.null(f$note)) tags$div(class = "tex cx-note", f$note), ctx_quote(f$ctx))))),
    if (length(t$derivs)) pbox("Derivations, step by step", icon_name = "stream", status = "teal",
      tags$p(class = "cx-intro", "A derivation shows where a result comes from. Move with \u201cNext step\u201d: each line comes with the reason for the step, so you can reproduce it yourself."),
      lapply(t$derivs, function(d) tags$div(class = "cx-deriv",
        tags$div(class = "cx-dh", icon("stream"), " ", tags$span(class = "tex", d$title),
          tags$span(class = "cx-dbtns", tags$button(type = "button", class = "btn btn-default btn-xs cx-prev", icon("step-backward"), " Back"),
                    tags$button(type = "button", class = "btn btn-gold btn-xs cx-next", icon("step-forward"), " Next step"),
                    tags$button(type = "button", class = "btn btn-default btn-xs cx-all", "Show all"))),
        tags$div(class = "cx-dcount muted"),
        tags$ol(class = "cx-steps", lapply(d$steps, function(s) tags$li(class = "cx-step", tex(s$tex, TRUE), tags$div(class = "tex cx-why", s$why))))))),
    if (!is.null(t$example)) pbox(paste("Worked example"), icon_name = "calculator", status = "warning",
      tags$p(class = "cx-intro", "A problem with numbers, solved step by step with the formulas above."),
      tags$div(class = "cx-ex", tags$div(class = "cx-dh", icon("calculator"), " ", tags$span(class = "tex", t$example$title)),
        tags$div(class = "tex cx-setup", t$example$setup),
        tags$ol(class = "cx-exsteps", lapply(t$example$steps, function(s) tags$li(class = "tex", s))),
        tags$div(class = "success-box tex", icon("check-circle"), " ", t$example$result))),
    if (length(t$visuals)) tags$div(class = "unit-visuals", visuals_ui(t$visuals, pfx)),
    if (length(t$pitfalls) || length(t$takeaways)) tags$div(class = "cx-pt",
      pbox("Common mistakes", icon_name = "exclamation-triangle", status = "danger", tags$ul(lapply(t$pitfalls, function(x) tags$li(class = "tex", HTML(md_inline(x)))))),
      pbox("To remember", icon_name = "flag-checkered", status = "success", tags$ul(lapply(t$takeaways, function(x) tags$li(class = "tex", HTML(md_inline(x))))))))
}
