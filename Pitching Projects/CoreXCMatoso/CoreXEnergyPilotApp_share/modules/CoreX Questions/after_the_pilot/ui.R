# modules/CoreX Questions/after_the_pilot/ui.R
# CoreX Q4: ongoing maintenance and support (effort, tools, licences), and
# ownership of / continued access to the models and data.

after_the_pilot_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("tools", "Q4 \u2013 After the pilot",
      "\"What would ongoing maintenance and support involve (effort, tools, any third-party licences)? And what should we say about ownership of, and CoreX's continued access to, the models and data?\""),

    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      tabsetPanel(id = ns("tabs"),

        tabPanel(title = tagList(icon("wrench"), " Support effort"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SHORT ANSWER"),
            tags$h3("About 3 days/month (light) to 5\u20136 days/month (standard), priced as a separate support agreement"),
            fluidRow(column(4, radioButtons(ns("tier"), "Highlight tier", c("Light", "Standard", "Enhanced"), "Standard", inline = TRUE))),
            fluidRow(column(7, plotly::plotlyOutput(ns("effort"), height = "330px")),
                     column(5, uiOutput(ns("tier_text")))),
            concept_note(tags$strong("Why models need upkeep: "),
              "ore, fuel mix, equipment and operating practice change; without drift checks and recalibration a model trained in 2027 slowly stops matching the plant. ",
              "An annual re-baseline keeps savings reporting honest after non-routine events.")
          ),
          reference_panel_ui(c("ashrae2014", "evo2020"))
        ),

        tabPanel(title = tagList(icon("key"), " Tools & licences"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "LICENCES"),
            tags$h3("Analytics on open-source tools; CoreX holds its own platform licences"),
            DT::DTOutput(ns("licences")),
            concept_note(tags$strong("Principle: "),
              "the delivery team should not hold licences on CoreX's behalf. The one open item is the NVIDIA Omniverse twin: Digital2win should confirm production-use licence terms before the proposal is final.")
          ),
          reference_panel_ui(c("cesmii2026", "grieves2017"))
        ),

        tabPanel(title = tagList(icon("handshake"), " Ownership & access"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "OWNERSHIP"),
            tags$h3("CoreX owns its data, results and site model; each partner keeps its own tools and methods"),
            DT::DTOutput(ns("ownership")),
            br(),
            fluidRow(
              column(6, div(class = "mint-card", tags$h5(icon("box-open"), " Handover pack (end of pilot)"),
                tags$ul(style = "font-size:12.5px;",
                  tags$li("Model files and configuration for the site instance"),
                  tags$li("Data dictionary and PI tag map"),
                  tags$li("M&V plan, recommendation log and results"),
                  tags$li("Run book: how to retrain, check drift and re-baseline")))),
              column(6, no_commit_box(
                tags$li("Free or open-ended support after the pilot."),
                tags$li("Assigning pre-existing IP, code or methods to CoreX."),
                tags$li("Persistence of savings after handover, once the site runs the models itself."),
                tags$li("Anything on ownership before IP terms are aligned between Vidina, Atera and Digital2win."))))
          ),
          reference_panel_ui(c("evo2022"))
        ),
        tabPanel(title = tagList(icon("film"), " Story"), br(),
          story_panel("story_after", STORIES$after, "Animated: who keeps the models running, and who owns what")
        )
      )
    ))
  )
}
