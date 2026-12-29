# modules/Energy Modelling/energy_baseline/ui.R
# Per-unit baseline models (IPMVP Option B) with ASHRAE Guideline 14 tests.

energy_baseline_ui <- function(id) {
  ns <- NS(id)
  unit_choices <- setNames(UNITS$unit, paste0(UNITS$name, " (", UNITS$status, ")"))
  tagList(
    page_header("chart-line", "Unit baselines",
      "One model per dryer, kiln and furnace: what each unit would use per tonne in that day's conditions. Built by Joseph from 22 months of simulated PI history; the basis for quick savings and measured savings."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("check-circle"), " Model accuracy"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "ASHRAE GUIDELINE 14"),
            tags$h3("All six unit baselines meet the proposed limits on held-out days"),
            uiOutput(ns("kpis")),
            fluidRow(column(6, plotly::plotlyOutput(ns("acc_plot"), height = "330px")),
                     column(6, DT::DTOutput(ns("fit_table")))),
            concept_note(tags$strong("Test: "), "trained on 80% of normal-operation days (Jan 2025 \u2013 Oct 2026), tested on every fifth day. Limits: CV(RMSE) \u2264 15% and NMBE within \u00b15% (Guideline 14 calibration limits for monthly data, applied here to daily data, which is stricter). Kiln 2 and Furnace 2 history describes the pre-retrofit plant: their Phase 2 baselines are re-set on post-retrofit weeks 1\u20132.")
          ),
          reference_panel_ui(c("ashrae2014", "evo2022"))
        ),
        tabPanel(title = tagList(icon("search"), " Unit view"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DRIVERS"),
            fluidRow(column(5, selectInput(ns("unit"), "Unit", choices = unit_choices, selected = "KLN1", width = "100%"))),
            uiOutput(ns("unit_title")),
            fluidRow(column(6, plotly::plotlyOutput(ns("pred_plot"), height = "330px")),
                     column(6, plotly::plotlyOutput(ns("drv_plot"), height = "330px"))),
            DT::DTOutput(ns("drv_table")),
            concept_note(tags$strong("Reading it: "), "left, predicted vs metered intensity on held-out days (points on the diagonal = accurate). Right, the effect of each driver on the unit's energy per tonne with its 95% interval: this is what turns raw before/after comparisons into fair ones.")
          ),
          reference_panel_ui(c("ashrae2014", "kashani_nd"))
        ),
        tabPanel(title = tagList(icon("wave-square"), " Control chart"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "ABNORMAL PERIODS"),
            fluidRow(column(5, selectInput(ns("unit_cc"), "Unit", choices = unit_choices, selected = "DRY1", width = "100%"))),
            tags$h3("Residuals against the baseline, with \u00b13\u03c3 limits"),
            plotly::plotlyOutput(ns("cc"), height = "330px"),
            plotly::plotlyOutput(ns("states"), height = "230px"),
            concept_note("Stops, gas cut-offs, reduced-rate periods and retrofit works are left out of the baseline, as v17 \u00a75.1 requires. The control chart catches what the flags miss: points outside the limits go on the data-quality log for site engineers to explain.")
          ),
          reference_panel_ui(c("montgomery2019")))
      )))
  )
}
