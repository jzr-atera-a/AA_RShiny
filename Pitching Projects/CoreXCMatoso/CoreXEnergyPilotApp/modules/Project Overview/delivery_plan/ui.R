# modules/Project Overview/delivery_plan/ui.R
# Distribution of work, Joseph's tasks, timeframes and days, and handoffs.

delivery_plan_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("project-diagram", "Delivery plan & roles",
      "Who does what, and exactly where Joseph Zubizarreta (Atera Analytics) leads: analytics and M&V, from data checks and baselines to measured savings."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("th"), " Work split"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DISTRIBUTION OF WORK"),
            tags$h3("Michael runs the platform; Joseph owns the numbers CoreX pays for"),
            fluidRow(
              stat_block(textOutput(ns("n_lead")), "Areas Joseph leads"),
              stat_block("8 days", "Joseph, Phase 1 (18 Jan \u2013 2 Apr)"),
              stat_block("12\u201318 days", "Joseph, Phase 2 (5 Apr \u2013 28 May)"),
              stat_block("Read-only", "No write path to any control system")),
            br(),
            DT::DTOutput(ns("split")),
            concept_note(tags$strong("Key: "), "L leads, C contributes, K checks. Every figure in the final report is calculated by Joseph, checked by Gordon and agreed with site engineers.")
          ),
          fluidRow(
            column(6, div(class = "mint-card", tags$h5(icon("user-tie"), " Joseph's expertise applied"),
              tags$ul(style = "font-size:12.5px;",
                tags$li("Energy baselines and regression models of fuel and power per tonne (ASHRAE Guideline 14 tests)"),
                tags$li("IPMVP Option B measurement, Option D fallback for retrofitted units"),
                tags$li("Attribution: change register, APC overlap rule, advice-on/off design"),
                tags$li("Uncertainty and detection limits for an 8-week pilot"),
                tags$li("Net-value economics: energy vs throughput, recovery, quality, cost"),
                tags$li("Data quality, process analytics and dashboards; Spanish working sessions")))),
            column(6, div(class = "mint-card", tags$h5(icon("shield-alt"), " Ground rules"),
              tags$ul(style = "font-size:12.5px;",
                tags$li("Read-only throughout; a person acts on every recommendation"),
                tags$li("Phase 1 claims no saving from the simulated plant"),
                tags$li("No values from retrofitted units before the retrofit ends"),
                tags$li("Data stays in Cerro Matoso's tenant; every figure traces to a PI tag"),
                tags$li("Savings measured (IPMVP), not guaranteed"),
                tags$li("CoreX sees one team; Mila is the single point of contact"))))),
          reference_panel_ui(c("evo2022", "ashrae2014"))
        ),
        tabPanel(title = tagList(icon("calendar-check"), " Joseph's timeline"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "TIMEFRAMES"),
            tags$h3("Phase 1 is light and scheduled around data arrival; Phase 2 packs baseline, calibration and measurement into 8 weeks"),
            plotly::plotlyOutput(ns("days_plot"), height = "330px"),
            DT::DTOutput(ns("plan")),
            concept_note(tags$strong("If site IT does not agree the Phase 1 PI connection: "),
              "quick savings move to Phase 2 and the Phase 1 days go to the M&V plan, dry runs and the data pack. Phase 2 moves with the retrofit; two reserve weeks run to 11 June.")
          ),
          reference_panel_ui(c("evo2022"))
        ),
        tabPanel(title = tagList(icon("exchange-alt"), " Handoffs"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "INTERFACES"),
            tags$h3("Seven handoffs between the platform and the analytics"),
            DT::DTOutput(ns("handoffs")),
            concept_note("From the site, via Mila: tag list, ranges and retrofit information by 15 Jan; tag sample in week 1; lab results and history in Phase 1; Schneider, tariffs, shift logs and APC history by Phase 2 week 1.")
          )),
        tabPanel(title = tagList(icon("film"), " Handoff story"), br(),
          story_panel("story_handoff", STORIES$handoff, "Animated: what moves between Joseph, Michael, Gordon and the site"))
      )))
  )
}
