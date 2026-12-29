# modules/Phase 2 Results/savings_measurement/ui.R
# Simulated Phase 2: measured savings against the baseline, advice on/off, uncertainty, weekly results, decision log.

savings_measurement_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("balance-scale-left", "Measured savings (Phase 2, simulated)",
      "What Joseph reports weekly from 19 April: savings per unit against the adjusted baseline, proven with advice-on/off days, with their uncertainty and the quality check. A rehearsal on simulated data of the method in the M&V plan."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("flag-checkered"), " Headline"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "RESULT"),
            uiOutput(ns("headline")),
            uiOutput(ns("kpis")),
            fluidRow(column(7, plotly::plotlyOutput(ns("unit_plot"), height = "340px")),
                     column(5, plotly::plotlyOutput(ns("onoff"), height = "340px"))),
            DT::DTOutput(ns("unit_table")),
            concept_note(tags$strong("Reading it: "), "the on-effect is the difference between advice-on and advice-off days, so it excludes the retrofit, APC and anything else that affects both. Furnace power effects are smaller than their noise in 6 weeks: reported, not counted. Uncertainty is tested on the total fuel saving for the period (ASHRAE G14: < 50% at 68% confidence), not recommendation by recommendation.")
          ),
          reference_panel_ui(c("ashrae2014", "bojinov2023", "evo2022"))),
        tabPanel(title = tagList(icon("chart-area"), " Daily view"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "BASELINE VS METERED"),
            fluidRow(column(4, selectInput(ns("unit"), "Unit", choices = setNames(UNITS$unit, UNITS$name), selected = "KLN2"))),
            plotly::plotlyOutput(ns("daily"), height = "360px"),
            plotly::plotlyOutput(ns("cum"), height = "280px"),
            concept_note("Weeks 1\u20132 (grey) are calibration: no advice, and for Kiln 2 and Furnace 2 they set the post-retrofit baseline level. Green days had advice on. The Furnace 1 reline (10\u201314 May) is excluded as a planned initiative.")
          ),
          reference_panel_ui(c("evo2020"))),
        tabPanel(title = tagList(icon("calendar-week"), " Weekly results"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WEEKLY PACK"),
            tags$h3("Six weekly reviews with the site, each with savings, uptake and the quality check"),
            DT::DTOutput(ns("weekly")),
            plotly::plotlyOutput(ns("weekly_plot"), height = "300px")
          )),
        tabPanel(title = tagList(icon("clipboard-check"), " Decision log"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "ATELIER DECISION LOG"),
            tags$h3("Only accepted, logged recommendations can earn credit"),
            fluidRow(column(5, plotly::plotlyOutput(ns("uptake"), height = "300px")),
                     column(7, DT::DTOutput(ns("dl"))))
          )),
        tabPanel(title = tagList(icon("film"), " Loop story"), br(),
          story_panel("story_loop", STORIES$loop, "Animated: the weekly loop that produces each measured saving", c("bojinov2023", "ashrae2014"))))
    ))
  )
}
