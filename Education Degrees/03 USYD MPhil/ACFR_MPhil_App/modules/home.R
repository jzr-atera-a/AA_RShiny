# modules/home.R - Home: the degree at a glance, the modules, the research thesis and the publications.

HOME_CHARTS <- list()
research_card <- function(key, target, colour) {
  p <- PAPERS[[key]]; pd <- PAPER_DATA[[key]]; g <- GLANCE[[key]]
  go_link(target, cls = "res-card",
    tags$div(class = "rc-top", style = paste0("background:", colour), tags$span(class = "rc-k", p$kicker)),
    tags$div(class = "rc-body", tags$div(class = "rc-title", p$title), tags$div(class = "rc-desc", trunc_words(g$lead, 34)),
             tags$div(class = "rc-meta", icon("layer-group"), " ", length(pd$sections), " sections \u00b7 ", icon("map-marker-alt"), " ", p$where)))
}

home_ui <- function(id) {
  pr <- PLAN$program; cs <- unname(PLAN$courses)
  nsec <- sum(vapply(PAPER_DATA, function(p) length(p$sections), 0L))
  nsim <- length(SIMS)
  hub <- list(type = "hub", title = "Bayesian learning applied in robotics", subtitle = "The thread that joins the modules, the thesis and the papers", centre = "Bayesian learning",
              items = list(list(label = "Estimation and fusion", text = "Bayes, Kalman filter, SLAM (Module 1)"), list(label = "Probabilistic models", text = "Priors, likelihoods and posteriors"), list(label = "Gaussian processes", text = "Learning dynamics with uncertainty"),
                           list(label = "Active learning", text = "Maximum information gain"), list(label = "Reinforcement learning", text = "Bellman, GPDP (Modules 2–3)"), list(label = "Control", text = "LQR on learned models"),
                           list(label = "Condition monitoring", text = "Multi-sensor features, SVM and ANN")),
              reading = list("The modules build the foundations and the reading; the thesis and the ICRA paper develop GPs, active learning and control; the PostDoc papers apply statistical learning to fault detection in motors, bearings and gears."))
  tagList(
    hero(kicker = paste(pr$centro, "\u00b7", pr$institucion), num = "/ MPHIL", title = pr$nombre, subtitle = pr$descripcion,
         badges = c(paste(length(cs), "modules"), "Research thesis", "1 research publication", "2 PostDoc publications", paste(nsim, "simulators")), cls = "hero-home"),
    tags$div(class = "kpi-row",
      stat_tile(length(cs), "modules", paste(sum(vapply(UNITS, function(u) sum(vapply(u$tabs, function(t) identical(t$kind, "unit"), TRUE)), 0L)), "folder tabs")), stat_tile(length(PAPER_DATA$thesis$sections), "thesis chapters", "plus an at-a-glance page"),
      stat_tile(3, "publications", "ICRA, Montevideo, Besan\u00e7on"), stat_tile(nsec, "research sections", "inside the thesis and papers"), stat_tile(nsim, "simulators", "Bayes, Kalman, GP, RL, statistics")),
    pbox("Research", icon_name = "graduation-cap", status = "primary", sub = "click to open",
      tags$div(class = "res-grid",
        research_card("thesis", "th_glance", "#1F2F6B"), research_card("icra", "pp_icra", "#324CA0"),
        research_card("montevideo", "pp_montevideo", "#3E8CCA"), research_card("besancon", "pp_besancon", "#5570B5"))),
    pbox("Modules", icon_name = "th-large", status = "dark", sub = "one tab per module in the sidebar",
      tags$div(class = "mod-grid", lapply(cs, function(c0) go_link(c0$id, cls = "mod-card",
        tags$div(class = "mc-top", style = paste0("background:", PLAN$areas[[c0$area]]$color %||% "#324CA0"), tags$span(class = "mc-rom", sprintf("%02d", c0$num)), tags$span(class = "mc-wk", PLAN$areas[[c0$area]]$label %||% "")),
        tags$div(class = "mc-body", tags$div(class = "mc-name", c0$nombre), tags$div(class = "mc-desc", trunc_words(c0$descripcion, 22)),
                 tags$div(class = "mc-tags", lapply(head(c0$temario, 3), function(x) tags$span(class = "mc-tag", x)))))))),
    tags$div(class = "unit-visuals", diagram_card(hub, applied_label = "How to use it")),
    pbox("How to use the app", icon_name = "route", status = "info",
      tags$ol(class = "ins-steps",
        tags$li(tags$span(class = "step-n", 1), tags$div(tags$b("Study a module"), tags$p("Each module has one horizontal tab per folder of your material, then animated diagram, formulas, simulator, self-assessment and bibliography; every folder tab ends with its source material."))),
        tags$li(tags$span(class = "step-n", 2), tags$div(tags$b("Read the research"), tags$p("Research Thesis has one entry per chapter; each publication has one horizontal tab per section and an at-a-glance page."))),
        tags$li(tags$span(class = "step-n", 3), tags$div(tags$b("Bring your material"), tags$p("Tools \u203a Extract material reads your folders and writes one text file per group; that text is what the modules are built from."))),
        tags$li(tags$span(class = "step-n", 4), tags$div(tags$b("Search"), tags$p("Ctrl+K searches modules, formulas, the thesis and the papers."))))))
}
home_server <- function(id) moduleServer(id, function(input, output, session) invisible(NULL))
register_home_charts <- function(output) invisible(NULL)
