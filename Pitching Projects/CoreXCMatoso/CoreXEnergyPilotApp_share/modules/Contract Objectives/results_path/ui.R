# modules/Contract Objectives/results_path/ui.R
# Draft 2 contract results: 1% committed, 5% target - path, route, calculation, milestones.

results_path_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("bullseye", "1% committed, 5% target",
      "The result the contract measures: Verified Net Savings as a share of drying and calcining fuel cost. Rehearsed here on the simulated Phase 2 data, with the route from the 1% milestone to the 5% working target."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", CONTRACT_NOTE, " ", sim_badge(), " Results use simulated data."),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("chart-line"), " Savings path"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "RESULT TO DATE"),
            uiOutput(ns("headline")),
            uiOutput(ns("kpis")),
            plotly::plotlyOutput(ns("path_plot"), height = "380px"),
            plotly::plotlyOutput(ns("daily_plot"), height = "240px"),
            concept_note(tags$strong("Reading it: "), "the line is the cumulative result over counted days only (days with at least one Accepted Recommendation in use, Schedule 5 para 4). Milestone 4 on 7 May asks for at least 1% to date or a joint recovery plan. Daily results swing widely: that is why the uncertainty test is applied to the total, not to single days or changes.")
          ),
          reference_panel_ui(c("ashrae2014", "evo2022"))),
        tabPanel(title = tagList(icon("route"), " Route to 5%"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "CLOSING THE GAP"),
            tags$h3("What it takes to move from 1% to 5%"),
            fluidRow(column(4, sliderInput(ns("uptake"), "Operator uptake of recommendations (%)", 40, 100, 78, 2)),
                     column(4, checkboxInput(ns("new"), "Include changes not yet in the pilot (new scenarios, Dryer load shift, calcine trade-off)", FALSE)),
                     column(4, uiOutput(ns("route_kpi")))),
            plotly::plotlyOutput(ns("route_plot"), height = "380px"),
            DT::DTOutput(ns("families")),
            concept_note(tags$strong("Insight: "), "the change families already in the pilot add up to about 4.5% if every recommendation were applied. At the simulated uptake the line sits well above 1% but short of 5%: reaching 5% needs both near-full uptake and new changes from Digital2win's scenarios. This is the gap the Final Report must explain (clause 6.4). The measured simulated result is lower than this forecast because only some families were launched during the rehearsal.")
          ),
          reference_panel_ui(c("romero2022", "hatch_nd"))),
        tabPanel(title = tagList(icon("calculator"), " How it is calculated"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SCHEDULE 5"),
            tags$h3("Result (%) = Net Savings \u00f7 Baseline cost of drying and calcining fuel for the same days \u00d7 100"),
            fluidRow(column(6, plotly::plotlyOutput(ns("example_plot"), height = "330px")),
                     column(6, plotly::plotlyOutput(ns("sim_plot"), height = "330px"))),
            DT::DTOutput(ns("rules")),
            concept_note("Left: the contract's own worked example for one average day (US$237,500 of fuel, 1.04% result). Right: the same calculation on one average counted day of the simulated Phase 2. Moving energy from one Unit to another is not a saving, and any loss of output, recovery or quality caused by a change is deducted.")
          ),
          reference_panel_ui(c("ashrae2014", "evo2022", "evo2020"))),
        tabPanel(title = tagList(icon("flag"), " Milestones"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SAVINGS PATH, PART B"),
            tags$h3("Five milestones keep both partners on track"),
            plotly::plotlyOutput(ns("ms_plot"), height = "300px"),
            DT::DTOutput(ns("ms_table")),
            concept_note("If a milestone is missed, both partners give the Supplier a joint recovery plan within two working days (clause 6.5). Uptake problems are led by Digital2win; choice or measurement of changes by Atera. Bracketed targets [5%] and [2%] are still being negotiated.")
          )),
        tabPanel(title = tagList(icon("film"), " Story"), br(),
          story_panel("story_path", STORIES$path, "Animated: how one change becomes part of the verified result", c("ashrae2014", "evo2022")))
      )))
  )
}
