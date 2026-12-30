# modules/plan.R - Programme: how the degree is organised in this app and how the research fits together.

PLAN_CHARTS <- list()
plan_ui <- function(id) {
  works <- c("thesis", "icra", "montevideo", "besancon")
  path <- list(type = "chevrons", title = "From the theory to the research", items = list(
    list(label = "Modules", text = "Principles and theory of Bayesian learning"), list(label = "Research thesis", text = "Active Bayesian learning of dynamic systems"),
    list(label = "Research publication", text = "Multi-task learning with maximum information gain (ICRA)"),
    list(label = "PostDoc publications", text = "Condition monitoring and fault detection (Montevideo, Besan\u00e7on)")),
    reading = list("Each stage builds on the previous one: probabilistic models and Gaussian processes, then active learning and control, then statistical learning for fault detection."))
  sec <- vapply(works, function(k) length(PAPER_DATA[[k]]$sections), 0L)
  PLAN_CHARTS <<- list(list(type = "bar", horizontal = TRUE, title = "Sections in each research work", labels = lapply(works, function(k) PAPERS[[k]]$short), values = as.list(as.numeric(sec)),
                            colors = list("#1F2F6B", "#324CA0", "#3E8CCA", "#5570B5"), suffix = " sections", takeaway = "Every section of the original apps is available, restyled, with its equations and charts."))
  tagList(
    hero(kicker = paste(PLAN$program$clave, "\u00b7 PROGRAMME"), num = "/ 00", title = "Programme", subtitle = paste(PLAN$program$nombre, "\u2014", PLAN$program$institucion),
         badges = c("Modules", "Research thesis", "Research publications", "PostDoc research publications")),
    tags$div(class = "unit-visuals", diagram_card(path, applied_label = "How to read it")),
    fluidRow(
      column(6, pbox("Modules", icon_name = "th-large", status = "primary", sub = paste(length(PLAN$courses), "modules"),
        tags$table(class = "kv-table ref-table", tags$tr(tags$th("Module"), tags$th("Topics"), tags$th("Kind")),
          lapply(unname(PLAN$courses), function(c0) tags$tr(tags$td(course_chip(c0$id)), tags$td(paste(c0$temario, collapse = "; ")), tags$td(PLAN$areas[[c0$area]]$label %||% "")))),
        tags$p(class = "small-p muted", "Built from the folders Algorithmic Foundations of Modern Robotics, Articles-Papers, Books and Complementary Material."))),
      column(6, pbox("Research works", icon_name = "file-alt", status = "dark",
        tags$table(class = "kv-table ref-table", tags$tr(tags$th("Group"), tags$th("Work"), tags$th("Sections")),
          lapply(works, function(k) { p <- PAPERS[[k]]
            tags$tr(tags$td(c(thesis = "Research Thesis", pubs = "Research Publications", postdoc = "PostDoc Research Publications")[[p$group]]),
                    tags$td(go_link(if (k == "thesis") "th_glance" else paste0("pp_", k), tags$b(p$title)), tags$div(class = "small-p muted", p$where)),
                    tags$td(length(PAPER_DATA[[k]]$sections))) }))))),
    tags$div(class = "vis-grid", chart_box("plan", 1, PLAN_CHARTS[[1]])))
}
plan_server <- function(output) for (k in seq_along(PLAN_CHARTS)) local({ kk <- k; output[[paste0("ich_plan_", kk)]] <- plotly::renderPlotly(build_chart(PLAN_CHARTS[[kk]])) })
