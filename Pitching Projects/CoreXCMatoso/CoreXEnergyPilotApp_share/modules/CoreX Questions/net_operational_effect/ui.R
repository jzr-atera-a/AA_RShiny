# modules/CoreX Questions/net_operational_effect/ui.R
# CoreX Q3: judge results on the net effect across the process (production,
# Ni recovery, quality, other costs), how reliably we can measure each, and
# the data needed.

net_operational_effect_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("project-diagram", "Q3 \u2013 Net operational effect",
      "\"Can our models and measurement capture the overall impact on production volume, nickel recovery, product quality and other operating costs reliably, and what data would we need?\""),

    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),

        tabPanel(title = tagList(icon("calculator"), " Net-value ledger"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SHORT ANSWER"),
            tags$h3("Yes \u2013 a net-value ledger plus guardrails, because small side effects can cancel the energy saving"),
            fluidRow(
              column(3, sliderInput(ns("fuel"), "Fuel saving (%)", 0, 5, 2, 0.25)),
              column(3, sliderInput(ns("power"), "Furnace power saving (%)", 0, 3, 0, 0.25)),
              column(3, sliderInput(ns("thru"), "Throughput change (%)", -3, 2, 0, 0.25)),
              column(3, sliderInput(ns("recov"), "Ni recovery change (pp)", -1, 0.5, -0.1, 0.05))),
            fluidRow(
              column(3, sliderInput(ns("offspec"), "Extra off-spec product (% of output)", 0, 3, 0, 0.25)),
              column(3, numericInput(ns("other"), "Other cost increase (US$k/yr)", 0, 0, 5000, 50)),
              column(2, numericInput(ns("ni_price"), "Ni price (US$/t, assumption)", 15000, 5000, 40000, 500)),
              column(2, numericInput(ns("power_price"), "Power (US$/MWh, assumption)", 90, 20, 300, 5)),
              column(2, numericInput(ns("margin"), "Margin on lost output (share)", 0.35, 0, 1, 0.05))),
            uiOutput(ns("net_kpi")),
            plotly::plotlyOutput(ns("ledger"), height = "340px"),
            concept_note(tags$strong("The key insight: "),
              "with the default settings, a 0.1 percentage-point loss of nickel recovery costs about as much as a quarter of a 1% fuel saving. ",
              "That is why every recommendation carries guardrails (throughput, recovery band, product spec) and why results are reported as net value, as CoreX asks. ",
              "Nickel and power prices are placeholders \u2013 replace with CoreX's figures.")
          ),
          reference_panel_ui(c("norgate2011", "rong2017"))
        ),

        tabPanel(title = tagList(icon("microscope"), " What we can measure"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "RELIABILITY"),
            tags$h3("Energy and production: reliable daily. Recovery and quality: only larger changes. Wear costs: not within the pilot"),
            fluidRow(column(4, sliderInput(ns("mde_days"), "Days in each comparison group", 14, 120, 28, 7))),
            fluidRow(column(6, plotly::plotlyOutput(ns("mde_plot"), height = "320px")),
                     column(6, DT::DTOutput(ns("mde_table")))),
            concept_note(tags$strong("Minimum detectable change: "),
              "the smallest shift we could tell apart from day-to-day noise with 80% power (5% significance), comparing advice-on and advice-off days. ",
              "In a 56-day Phase 2 split evenly on/off (28 days each), a Ni recovery change below about 0.5\u20130.7 pp cannot be proven from daily assays, so recovery is protected by guardrails and a weekly metal balance rather than promised as a measured result. The same logic applies to fuel: a 1% saving sits close to the detection limit, another reason not to commit to a fixed percentage."),
            br(),
            DT::DTOutput(ns("metrics")),
            no_commit_box(
              tags$li("Proving Ni recovery or quality changes smaller than the detection limit within the pilot."),
              tags$li("Measuring refractory, electrode or maintenance effects within an eight-week pilot \u2013 track them as indicators instead."))
          ),
          reference_panel_ui(c("montgomery2019", "touzani2019"))
        ),

        tabPanel(title = tagList(icon("database"), " Data needed"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DATA REQUEST"),
            tags$h3("What CoreX would need to provide for a net-effect assessment"),
            DT::DTOutput(ns("needs")),
            concept_note(tags$strong("Most of this is already in PI and the lab system. "),
              "The new items are the APC status log, the frozen initiative register, prices, and maintenance records \u2013 all CoreX-side.")
          ),
          reference_panel_ui(c("cesmii2026"))
        )
      )
    ))
  )
}
