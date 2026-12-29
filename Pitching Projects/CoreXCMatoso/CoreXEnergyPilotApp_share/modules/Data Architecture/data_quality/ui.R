# modules/Data Architecture/data_quality/ui.R
# The data-quality check chain, the results on the simulated tag sample, and a drift simulator that shows
# why input drift (PSI) and residual shift (CUSUM) are both needed before a saving can be counted.

data_quality_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("shield-alt", "Data quality & drift",
      "A saving computed on bad data is not a saving. Every daily feed goes through the same checks, each issue gets an owner, and drift in sensors or feed is caught before it turns into a false saving."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("filter"), " Check chain"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "X12, X13, J8"),
            tags$h3("Structure, then values, then physics: unresolved hours are excluded, never filled in"),
            arch_block(ARCH_DQ),
            tags$h4("Rules", style = "color:#fff;"), cx_table(DQ_RULES))),
        tabPanel(title = tagList(icon("tags"), " Tag results"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SIMULATED TAG SAMPLE, 8 \u2013 21 DEC 2026"),
            tags$h3(textOutput(ns("tag_head"), inline = TRUE)),
            plotly::plotlyOutput(ns("tag_plot"), height = "420px"),
            uiOutput(ns("tag_table")))),
        tabPanel(title = tagList(icon("wave-square"), " Drift simulator"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "INJECT A SHIFT AND WATCH THE DETECTORS"),
            tags$h3("A drifting sensor looks exactly like a saving to the baseline; only an input check tells them apart"),
            fluidRow(
              column(4,
                radioButtons(ns("scen"), "What changes from day 45 (Kiln 1, simulated)",
                  c("Nothing" = "none", "O2 analyser drifts high (sensor fault)" = "sensor",
                    "Wetter ore arrives (feed change)" = "feed", "A recommendation works (real saving)" = "real"), selected = "sensor"),
                sliderInput(ns("size"), "Size of the change", 0.2, 2, 1, step = 0.1),
                sliderInput(ns("delay"), "Days until a calibration or lab check confirms", 0, 30, 10, step = 1),
                sliderInput(ns("psi_thr"), "PSI alert level", 0.1, 0.5, 0.25, step = 0.05),
                sliderInput(ns("h"), "CUSUM alert level h (standard deviations)", 2, 8, 5, step = 0.5),
                numericInput(ns("seed"), "Random seed", 7, min = 1, step = 1)),
              column(8,
                uiOutput(ns("kpis")),
                uiOutput(ns("verdict")),
                plotly::plotlyOutput(ns("psi"), height = "220px"),
                plotly::plotlyOutput(ns("cusum"), height = "220px"),
                plotly::plotlyOutput(ns("saving"), height = "220px"))),
            concept_note(tags$strong("Model: "), "90 days of Kiln 1 with hourly O2 and ore moisture. The baseline predicts energy per dry tonne from the ",
                         tags$em("measured"), " inputs, so a drifting O2 reading moves the prediction and creates a false saving. ",
                         "PSI compares the last 7 days of each input with days 1\u201330; CUSUM accumulates standardised baseline residuals. ",
                         "Coefficients and noise are illustrative, scaled to the simulated baselines."))),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("huyen2022", "yurdakul2018", "page1954", "montgomery2019", "ashrae2014", "agreement_d2")))
      )))
  )
}
