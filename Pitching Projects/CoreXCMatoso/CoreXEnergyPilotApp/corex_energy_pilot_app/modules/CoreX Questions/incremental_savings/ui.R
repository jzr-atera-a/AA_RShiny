# modules/CoreX Questions/incremental_savings/ui.R
# CoreX Q2: baseline, attribution rules and verification for savings directly
# attributable to our recommendations (excluding APC, internal improvements,
# planned initiatives and the retrofit).

incremental_savings_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("balance-scale", "Q2 \u2013 Incremental savings",
      "\"How would you set the baseline, the attribution rules and the verification method, and can we agree these before the pilot starts?\""),

    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      tabsetPanel(id = ns("tabs"),

        tabPanel(title = tagList(icon("ruler"), " Method"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SHORT ANSWER"),
            tags$h3("Yes \u2013 agree it in Phase 1 as the M&V plan, signed before any advice goes live"),
            fluidRow(
              column(4, div(class = "mint-card", tags$h5(icon("chart-line"), " 1. Baseline"),
                p(style = "font-size:12.5px;", "Regression of fuel and power per tonne on 6+ months of pre-pilot PI data, adjusted for throughput, ore moisture, grade and fuel mix (IPMVP Option B, retrofit isolation on dryer, kiln, furnace). Option D (calibrated twin) only as fallback."))),
              column(4, div(class = "mint-card", tags$h5(icon("filter"), " 2. Attribution rules"),
                p(style = "font-size:12.5px;", "APC is part of the baseline. Retrofit, internal and planned initiatives go into a register CoreX freezes before the start and are handled as non-routine adjustments. Only logged recommendations can earn credit."))),
              column(4, div(class = "mint-card", tags$h5(icon("exchange-alt"), " 3. Verification"),
                p(style = "font-size:12.5px;", "Alternate advice-on and advice-off periods (switchback) so the effect of the advice is measured directly, cross-checked against the baseline model and reviewed by CoreX engineering.")))),
            br(),
            DT::DTOutput(ns("rules")),
            no_commit_box(
              tags$li("CoreX having sole discretion over attribution \u2013 disputes must follow a rule agreed in advance."),
              tags$li("Starting advice before the M&V plan and the initiative register are signed."))
          ),
          reference_panel_ui(c("evo2022", "evo2020", "ashrae2014"))
        ),

        tabPanel(title = tagList(icon("sliders-h"), " Attribution simulator"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "TRY IT"),
            tags$h3("Separate our savings from the retrofit, APC and CoreX's own work"),
            fluidRow(
              column(3, sliderInput(ns("rec"), "True effect of our advice (%)", 0, 5, 2, 0.25)),
              column(3, sliderInput(ns("retro"), "Retrofit effect from day 15 (%)", 0, 4, 1, 0.25)),
              column(3, sliderInput(ns("apc"), "Independent APC retune (%)", 0, 2, 0.5, 0.25)),
              column(3, sliderInput(ns("internal"), "CoreX internal initiatives (%)", 0, 2, 0.5, 0.25))),
            fluidRow(
              column(3, sliderInput(ns("moist"), "Ore wetter than baseline by (pp)", -3, 5, 2, 0.5)),
              column(3, sliderInput(ns("days"), "Phase 2 measurement days", 28, 84, 56, 7)),
              column(3, checkboxInput(ns("switchback"), "Use advice-on / advice-off periods", TRUE)),
              column(3, actionButton(ns("reseed"), "New random draw", icon = icon("dice"), class = "btn-info", style = "margin-top:22px;"))),
            uiOutput(ns("kpis")),
            fluidRow(column(7, plotly::plotlyOutput(ns("waterfall"), height = "360px")),
                     column(5, plotly::plotlyOutput(ns("onoff"), height = "360px"))),
            concept_note(tags$strong("What to notice: "),
              "wetter ore raises the adjusted baseline, so a raw before/after comparison understates the saving \u2013 the routine adjustment fixes that. ",
              "The retrofit, APC retune and internal initiatives are removed as non-routine adjustments, and only the on-vs-off difference is credited to the advice. ",
              "Untick switchback to see why the method matters: without off periods the advice gets whatever is left over, including noise.")
          ),
          reference_panel_ui(c("bojinov2023", "evo2020", "touzani2019"))
        ),

        tabPanel(title = tagList(icon("chart-area"), " Baseline vs actual"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "VERIFICATION VIEW"),
            tags$h3("Daily actual fuel per tonne against the adjusted baseline during Phase 2"),
            plotly::plotlyOutput(ns("bva"), height = "360px"),
            concept_note(tags$strong("This is the weekly results view CoreX would see: "),
              "the band is the baseline model's prediction interval; shaded days are advice-on. Savings are reported with their uncertainty, as ASHRAE Guideline 14 expects.")
          ),
          reference_panel_ui(c("ashrae2014", "montgomery2019"))
        ),
        tabPanel(title = tagList(icon("film"), " Attribution story"), br(),
          story_panel("story_attrib", STORIES$attrib, "Animated: which savings count, and who checks them", c("evo2020", "bojinov2023"))
        )
      )
    ))
  )
}
