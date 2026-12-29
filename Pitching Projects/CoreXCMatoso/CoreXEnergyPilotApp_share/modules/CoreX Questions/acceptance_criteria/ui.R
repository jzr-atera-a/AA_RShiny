# modules/CoreX Questions/acceptance_criteria/ui.R
# CoreX Q1: technical and performance acceptance criteria per phase, what is
# within our control, and what happens if an expected outcome is not reached.

acceptance_criteria_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("check-double", "Q1 \u2013 Acceptance criteria",
      "\"What criteria could we realistically commit to in each phase, which are safely within our control, and what if an outcome isn't reached?\""),

    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      tabsetPanel(id = ns("tabs"),

        tabPanel(title = tagList(icon("list-check"), " Criteria by phase"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SHORT ANSWER"),
            tags$h3("Commit to deliverables, model accuracy and service levels we operate \u2013 not to a fixed % saving"),
            fluidRow(
              column(4, radioButtons(ns("phase"), "Phase", choices = c("Phase 1", "Phase 2", "Both"), selected = "Both", inline = TRUE)),
              column(8, checkboxGroupInput(ns("stance"), "Show", choices = names(STANCE_COL), selected = names(STANCE_COL), inline = TRUE))),
            DT::DTOutput(ns("table")),
            concept_note(tags$strong("How to read it: "),
              "'Commit' = fully within the delivery team's control. 'Commit with conditions' = shared, with the condition written into the criterion. ",
              "'Do not commit' = depends on CoreX (data access, operator adoption) \u2013 we track and report these, but they should be CoreX obligations, not our acceptance criteria.")
          ),
          reference_panel_ui(c("ashrae2014", "evo2022"))
        ),

        tabPanel(title = tagList(icon("chart-pie"), " Control map"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHAT IS SAFELY OURS"),
            tags$h3("Seven of thirteen criteria depend partly or wholly on CoreX \u2013 so the conditions go into the criteria"),
            fluidRow(column(6, plotly::plotlyOutput(ns("control_plot"), height = "320px")),
                     column(6, uiOutput(ns("evidence")))),
            concept_note(tags$strong("Evidence the accuracy target is realistic: "),
              "the baseline model fitted to the simulated Aug\u2013Nov data already meets the proposed CV(RMSE) and NMBE targets on held-out days. ",
              "Real PI data will be noisier, which is why the target is set well above what the simulation achieves.")
          ),
          reference_panel_ui(c("ashrae2014", "touzani2019"))
        ),

        tabPanel(title = tagList(icon("life-ring"), " If a target is missed"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "FALLBACK"),
            tags$h3("A fixed escalation ladder, a gate between phases, and no automatic penalties"),
            uiOutput(ns("ladder")),
            no_commit_box(
              tags$li("A guaranteed % energy saving, or any fee at risk against it."),
              tags$li("Uptime of PI, OT network, site IT or partner platforms we do not host."),
              tags$li("Any outcome that depends on operators applying the advice."))
          ),
          reference_panel_ui(c("evo2020"))
        )
      )
    ))
  )
}
