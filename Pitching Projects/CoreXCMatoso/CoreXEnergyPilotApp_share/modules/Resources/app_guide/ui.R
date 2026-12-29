# modules/Resources/app_guide/ui.R

app_guide_ui <- function(id) {
  ns <- NS(id)
  card <- function(ic, title, ...) column(6, div(class = "mint-card", style = "margin-bottom:14px;", tags$h5(icon(ic), " ", title), ...))
  tagList(
    page_header("question-circle", "App guide", "How to walk Vidina or CoreX through the app, and how to maintain it."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      fluidRow(
        card("route", "Suggested walk-through (15 minutes)",
          tags$ol(style = "font-size:12.5px;",
            tags$li("Project Overview: why 1% matters, the 18-week plan, who does what."),
            tags$li("Data Sources: the ten simulated sources, the data-quality log and the data lineage."),
            tags$li("Data & Compute Architecture: the reference architecture, the six calculation pipelines, data quality and drift, the recommendation lifecycle and the compute calendar."),
            tags$li("Energy Modelling: unit baselines, quick savings, fuel cost per t Ni and curtailment, twin calibration."),
            tags$li("Phase 2 Results: measured savings with advice on/off and uncertainty; the performance scorecard."),
            tags$li("Contract Objectives: 1% committed and 5% target, deliverables and acceptance, data exchanges (Draft 2)."),
            tags$li("CoreX Questions Q1 to Q4: short answers with interactive evidence (attribution simulator, net-value ledger)."))),
        card("lock", "Before sharing",
          p(style = "font-size:12.5px;", "Run ", tags$code("Rscript tests/validate.R"), " before sending the app: it checks every page, diagram and label.")),
        card("database", "Replacing simulated data with PI",
          p(style = "font-size:12.5px;", "R/utils_sim.R builds the simulated plant: shift x unit PI history (UNIT_HIST, columns in PI_REQUIRED_COLS), tag sample, LIMS, Schneider, APC log, change register, fuel deliveries, metallurgical balance, maintenance and the Phase 2 decision log. ",
            "Replace each object with a reader for the real export that returns the same columns; baselines, quick savings, calibration, measured savings and the scorecard all recompute.")),
        card("puzzle-piece", "Architecture",
          p(style = "font-size:12.5px;", "Same manifest-driven pattern as the reference apps: app.R sources global.R; the R6 ModuleLoader discovers every modules/<Group>/<module>/manifest.yml, ",
            "the registry orders them into sidebar groups, and each module exposes <id>_ui(id) and <id>_server(id, api_manager). Add a module by creating a folder with those three files and listing it in the registry.")),
        card("edit", "Editing the answers",
          p(style = "font-size:12.5px;", "All question content (criteria, attribution rules, metrics, licences, ownership, flags, draft reply) lives in R/utils_corex.R as data frames, so wording changes need no UI code.")),
        card("sitemap", "Architecture diagrams",
          p(style = "font-size:12.5px;", "Diagrams in Data & Compute Architecture are data (lanes, boxes, links, steps) in R/utils_arch.R, drawn by www/js/cx_flow.js ",
            "(adapted from the AgentForge Academy engine). They play only when clicked, export to SVG or PNG, and the components table under each one is generated from the diagram. ",
            "tests/validate.R checks every diagram and story.")),
        card("robot", "No AI agent",
          p(style = "font-size:12.5px;", "The CoreX app has no AI agent and needs no API key."))
      )
    ))
  )
}
