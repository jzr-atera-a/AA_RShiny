# modules/Energy Modelling/quick_savings/ui.R
# Quick savings on units the retrofit leaves unchanged (Phase 1, PI option).

quick_savings_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("bolt", "Quick savings",
      "Savings that need no new equipment, found in the history of units the retrofit leaves unchanged. Each comes with a fuel and cost estimate and a confidence range; those needing no simulation can be handed over at once."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("list-ol"), " Shortlist"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "PHASE 1 DELIVERABLE"),
            tags$h3("Five opportunities; four need no simulation"),
            fluidRow(column(4, sliderInput(ns("gas"), "Gas price (US$/million BTU)", 10, 40, 25, 1)),
                     column(4, sliderInput(ns("power"), "Power price (US$/MWh, assumption)", 50, 150, 90, 5)),
                     column(4, uiOutput(ns("total")))),
            plotly::plotlyOutput(ns("qs_plot"), height = "320px"),
            DT::DTOutput(ns("qs_table")),
            concept_note(tags$strong("Confidence ranges: "), "90% bootstrap intervals over days for practice gaps; 90% model intervals for the O\u2082 retune. QS5 moves energy between units and is only worth doing if the twin confirms the kiln-fuel penalty, so it goes to Phase 2.")
          ),
          reference_panel_ui(c("romero2022", "montgomery2019", "hatch_nd"))
        ),
        tabPanel(title = tagList(icon("users"), " Shift practice"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "BEST VS WORST SHIFTS"),
            fluidRow(column(4, selectInput(ns("unit"), "Unit", choices = setNames(UNITS$unit[!UNITS$retrofit], UNITS$name[!UNITS$retrofit]), selected = "KLN1"))),
            tags$h3("At similar throughput, crews burn different fuel"),
            plotly::plotlyOutput(ns("crew_plot"), height = "340px"),
            concept_note("Shifts are compared within throughput bands, so a crew is not credited or blamed for the feed rate it was given.")
          )),
        tabPanel(title = tagList(icon("fire"), " LPG and O\u2082"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "BURNER RETUNE"),
            tags$h3("Kiln excess oxygen rose when LPG arrived, and fuel per tonne followed"),
            fluidRow(column(6, plotly::plotlyOutput(ns("o2_plot"), height = "330px")),
                     column(6, plotly::plotlyOutput(ns("o2_scatter"), height = "330px"))),
            concept_note("Flue-gas O\u2082 must be logged in PI for this check (checklist item). Retuning burners to bring O\u2082 back towards 3.6% recovers part of the penalty without touching throughput or quality.")
          ),
          reference_panel_ui(c("rong2017", "hatch_nd"))),
        tabPanel(title = tagList(icon("tint"), " Ore moisture"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DRYER FUEL"),
            tags$h3("Each extra point of ore moisture costs dryer fuel, and the rainy seasons show it"),
            plotly::plotlyOutput(ns("moist_plot"), height = "340px"),
            concept_note("This driver is why a raw before/after comparison in April\u2013May (rainy season) would understate any saving: the baseline adjusts for it.")
          ),
          reference_panel_ui(c("kashani_nd"))))
    ))
  )
}
