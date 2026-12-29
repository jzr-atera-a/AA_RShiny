# modules/Energy Modelling/fuel_cost/ui.R
# Fuel cost per tonne of nickel, fuel mix, headline measures and gas-curtailment scenarios.

fuel_cost_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("gas-pump", "Fuel cost & curtailment",
      "Joseph's fuel-cost-per-tonne calculation behind Michael's daily view, the headline measures CoreX already tracks, and the analytics inputs to Digital2win's gas-curtailment scenarios."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("dollar-sign"), " Cost per t Ni"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DAILY VIEW"),
            tags$h3("The LPG and imported-gas premium, visible every day"),
            fluidRow(column(4, sliderInput(ns("p_con"), "Contracted gas (US$/MMBTU)", 4, 15, 9, 0.5)),
                     column(4, sliderInput(ns("p_imp"), "Imported gas (US$/MMBTU)", 10, 40, 25, 1)),
                     column(4, sliderInput(ns("p_lpg"), "LPG (US$/MMBTU)", 15, 45, 32, 1))),
            uiOutput(ns("kpis")),
            plotly::plotlyOutput(ns("cost_plot"), height = "330px"),
            concept_note("Cost = contracted, imported gas and LPG volumes \u00d7 their prices, divided by nickel produced. The dashed line is the same fuel at the contracted price: the gap is the cost of the gas shortage per tonne of nickel.")
          ),
          reference_panel_ui(c("forbes2026", "portafolio2026"))),
        tabPanel(title = tagList(icon("layer-group"), " Fuel mix"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SUPPLY"),
            tags$h3("Contracted gas fell towards 1,641 million BTU/day; imports and LPG filled the gap"),
            plotly::plotlyOutput(ns("mix_plot"), height = "360px")
          ),
          reference_panel_ui(c("forbes2026"))),
        tabPanel(title = tagList(icon("chart-bar"), " Headline measures"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "PER TONNE OF NICKEL"),
            tags$h3("Fuel per t Ni and kWh per t Ni: the measures the site already tracks"),
            plotly::plotlyOutput(ns("measures"), height = "360px"),
            concept_note("Monthly, normal operation only. December 2026 is shown separately because reduced-rate running raises energy per tonne: in the baseline it is an operating state, and full stops are left out.")
          ),
          reference_panel_ui(c("norgate2011", "kashani_nd"))),
        tabPanel(title = tagList(icon("compress-arrows-alt"), " Curtailment scenarios"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "PLANNING SCENARIOS"),
            tags$h3("How much nickel each daily gas volume supports \u2013 and how savings lower the floor"),
            fluidRow(column(4, sliderInput(ns("lpg_cap"), "LPG available (MMBTU/day)", 0, 4000, 2600, 100)),
                     column(4, sliderInput(ns("save"), "Fuel saving per tonne (%)", 0, 5, 2, 0.5)),
                     column(4, sliderInput(ns("min_rate"), "Minimum stable line rate (%)", 40, 80, 55, 5))),
            plotly::plotlyOutput(ns("curt_plot"), height = "360px"),
            uiOutput(ns("curt_text")),
            concept_note(tags$strong("Labelled as simulated planning scenarios, not savings claims. "), "Digital2win's twin produces the operating points; the analytics supply the unit fuel curves, the reduced-rate penalty (+6% per tonne here) and the value per tonne. Phase 2 checks them against real data.")
          ),
          reference_panel_ui(c("forbes2026", "grieves2017"))),
        tabPanel(title = tagList(icon("film"), " Curtailment story"), br(),
          story_panel("story_curtail", STORIES$curtail, "Animated: from gas shortfall to cost per tonne of nickel", c("forbes2026", "portafolio2026"))))
    ))
  )
}
