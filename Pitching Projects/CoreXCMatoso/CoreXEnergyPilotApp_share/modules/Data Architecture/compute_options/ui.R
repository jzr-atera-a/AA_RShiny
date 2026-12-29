# modules/Data Architecture/compute_options/ui.R
# When each computation runs in Phase 2, how much data each refresh option produces, and why faster
# sampling barely shortens the time needed to prove a saving.

compute_options_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("microchip", "Compute & refresh",
      "The weekly calendar of jobs in Phase 2, what each refresh rate costs in data, and how long each one takes to prove a saving."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", CONTRACT_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("calendar-week"), " Weekly calendar"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "PHASE 2 RHYTHM"),
            tags$h3("Daily checks and baselines, Tuesday scenarios, Wednesday advice, Thursday reconciliation, Friday result"),
            arch_block(ARCH_CAL),
            plotly::plotlyOutput(ns("gantt"), height = "260px"))),
        tabPanel(title = tagList(icon("calculator"), " Data volume and detection"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "ILLUSTRATIVE CALCULATOR"),
            tags$h3("Reading every minute multiplies the data by 60 but barely shortens the time needed to prove a saving"),
            fluidRow(
              column(4,
                sliderInput(ns("tags"), "Tags read", 18, 500, 18, step = 1),
                selectInput(ns("interval"), "Sampling interval", c("1 minute" = 1, "5 minutes" = 5, "15 minutes" = 15, "1 hour" = 60), selected = 60),
                sliderInput(ns("bytes"), "Stored bytes per value (assumption)", 8, 64, 16, step = 4),
                tags$hr(),
                sliderInput(ns("effect"), "Saving to prove (% of unit energy)", 0.5, 5, 2, step = 0.25),
                sliderInput(ns("noise"), "Reading-to-reading noise (% of the mean)", 0.5, 10, 2, step = 0.5),
                sliderInput(ns("tau"), "How long readings stay correlated (minutes)", 30, 480, 120, step = 30)),
              column(8,
                uiOutput(ns("kpis")),
                plotly::plotlyOutput(ns("days_plot"), height = "260px"),
                plotly::plotlyOutput(ns("vol_plot"), height = "240px"))),
            concept_note(tags$strong("Method: "), "day-to-day process variation comes from the simulated line baseline (CV(RMSE) ",
                         fmt_pct(BASE$cvrmse, 2), "). Readings within a day are autocorrelated, so the effective number of independent readings is n(1\u2212\u03c1)/(1+\u03c1) with \u03c1 = exp(\u2212interval/\u03c4). ",
                         "Days needed in each of advice-on and advice-off = 2 \u00d7 (2.8 \u00d7 daily SD / saving)\u00b2 (80% power, 5% significance). Storage excludes compression and indexes."))),
        tabPanel(title = tagList(icon("sliders-h"), " Refresh options"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHAT RUNS HOW OFTEN"),
            tags$h3("Hourly reads, shift-level analysis, daily checks and weekly decisions match the pace at which the plant can act"),
            cx_table(CADENCE),
            design_cards(list(
              dcard("The shift is the unit of decision", "Operators act per shift and crews are compared per shift, so computing finer than a shift adds noise, not insight.", "#4F46E5"),
              dcard("Batch is enough for measurement", "Schedule 5 counts days and reports weekly; a daily batch after the feed arrives meets every deadline in Schedule 3.", "#16A34A"),
              dcard("Stream only if control is in scope", "Live control and alarms stay with the site's APC; the pilot advises, it does not control.", "#E11D48"))))),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("agreement_d2", "ashrae2014", "bojinov2023", "touzani2019", "montgomery2019")))
      )))
  )
}
