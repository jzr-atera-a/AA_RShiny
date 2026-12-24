# modules/Data Sources/data_sources/ui.R
# Simulated data sources (mirroring the input data checklist), PI tag list,
# data-quality checks and the change register.

data_sources_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("database", "Data sources & quality",
      "Ten simulated sources that mirror what Cerro Matoso will provide. Joseph's first deliverable is the data-quality log: gaps, stuck values, out-of-range readings and unit errors, found before any model is built."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("list"), " Source catalogue"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHAT FEEDS THE MODELS"),
            tags$h3("Ten sources, each tied to a step of the analytics"),
            uiOutput(ns("kpis")),
            DT::DTOutput(ns("catalogue")),
            concept_note(tags$strong("Gaps found against the checklist: "),
              "process history must be required (not optional); production, lab, electricity and APC history are needed for the baseline period, not only Phase 2; prices and the margin, and consumables and maintenance records, need adding.")
          ),
          reference_panel_ui(c("cesmii2026", "ashrae2014"))
        ),
        tabPanel(title = tagList(icon("tags"), " PI tags & quality"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DATA-QUALITY LOG"),
            tags$h3("The 14-day tag sample already shows four kinds of problem"),
            fluidRow(column(5, DT::DTOutput(ns("quality"))),
                     column(7, selectInput(ns("tag"), "Tag", choices = PI_TAGS$tag, selected = "CM.L1.KLN2.FLUE.O2", width = "100%"),
                            plotly::plotlyOutput(ns("tag_plot"), height = "300px"))),
            plotly::plotlyOutput(ns("heat"), height = "380px"),
            concept_note(tags$strong("Found: "),
              "a 36-hour gap on Dryer 2 gas flow; Kiln 2 O\u2082 stuck at 3.90% for a week; Furnace 1 tap temperatures outside the physical range; a 5.5% step on Kiln 1 LPG flow from 18 Dec, consistent with a GJ/MMBTU unit mix-up; and a 7-hour stop on 10 Dec that must be flagged before baselining.")
          ),
          reference_panel_ui(c("montgomery2019"))
        ),
        tabPanel(title = tagList(icon("film"), " Data-quality story"), br(),
          story_panel("story_dq", STORIES$dq, "Animated: how raw tags become data a baseline can trust", c("montgomery2019", "ashrae2014"))),
        tabPanel(title = tagList(icon("table"), " Source explorer"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "EXPLORE"),
            tags$h3("Browse each simulated source"),
            fluidRow(column(5, selectInput(ns("src"), "Source", width = "100%",
              choices = c("PI historian (shift x unit)" = "pi", "Laboratory (LIMS)" = "lab", "Schneider electricity by area" = "elec",
                          "APC advisor log" = "apc", "Fuel deliveries and prices" = "fuel", "Metallurgical balance" = "met",
                          "Maintenance and consumables" = "maint", "Phase 2 decision log (Atelier)" = "dl"))),
              column(7, uiOutput(ns("src_note")))),
            DT::DTOutput(ns("src_table"))
          )),
        tabPanel(title = tagList(icon("clipboard-list"), " Change register"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "ATTRIBUTION INPUT"),
            tags$h3("Every change the pilot did not make, with how the baseline treats it"),
            plotly::plotlyOutput(ns("cr_plot"), height = "260px"),
            DT::DTOutput(ns("cr_table")),
            concept_note("The register is frozen at kick-off and kept up to date; it is what lets the M&V plan exclude APC changes, the retrofit, internal improvements and planned initiatives from the pilot's savings.")
          ),
          reference_panel_ui(c("evo2020")))
      )))
  )
}
