# modules/Redaction Lab/redaction_lab/ui.R
# Two subtabs: run the route, then score it against the pass marks.

redaction_lab_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(column(12,
      div(class = "book-header",
        tags$h2(icon("flask-vial"), " Redaction Lab"),
        tags$p(class = "author",
          "The seven-step route, actually run. Layers 3, 4, 6 and 7 are real code and can be ",
          "lifted into production unchanged. Only the model layer is simulated, because ",
          "Bedrock access does not exist yet (issue I5). The text is synthetic and the people ",
          "in it are invented.")
      )
    )),

    fluidRow(column(12,
      div(class = "status-strip", uiOutput(ns("headline")))
    )),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
        tabsetPanel(id = ns("rl_tabs"),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("play"), " Run the Route"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "WHAT IS REAL HERE"),
              tags$h3("Four of the seven layers are production code already"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "Layer 3 matches each person's own declared values in their own text. Layer 4 ",
                "is the pattern set. Layer 6 re-runs both on the output. Layer 7 fails closed. ",
                "All four run here against labelled data, which is what issue I10 asks for. ",
                "Layer 5 stands in for the Claude call: it draws from a recall assumption ",
                "rather than calling a model, so the pass marks can be explored before Bedrock ",
                "access exists.")
            ),

            fluidRow(
              column(3, selectInput(ns("model"), "Model layer:",
                        choices = MODEL_PROFILES$model, selected = "Claude Opus 5.5")),
              column(3, sliderInput(ns("n_records"), "Synthetic records:",
                        min = 60, max = 400, value = 200, step = 20)),
              column(3, sliderInput(ns("seed"), "Corpus seed:",
                        min = 1, max = 9999, value = 4242, step = 1)),
              column(3, br(), actionButton(ns("run"), "Run the route",
                        class = "btn-primary", icon = icon("play"), width = "100%"))
            ),

            fluidRow(
              box(title = "Which layer did the work", status = "primary",
                  solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("The result that changes the plan. "),
                  "If the deterministic layers already account for most of the catch, the model ",
                  "layer is carrying far less weight than the route diagram suggests, and the ",
                  "pass marks are reachable with a smaller dependence on Bedrock."),
                plotly::plotlyOutput(ns("layer_plot"), height = "260px"),
                uiOutput(ns("layer_verdict"))
              ),
              box(title = "Before and after", status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("Code makes every replacement. "),
                  "The model returns spans and types; it never rewrites the text. So every ",
                  "removal can be checked against its span afterwards, which is what makes ",
                  "layer 6 possible at all."),
                uiOutput(ns("example_panel"))
              )
            ),

            fluidRow(
              box(title = "Every hit, by layer", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Search and sort this. "),
                  "Each row is one span the route removed. SPURIOUS rows are the simulated ",
                  "model's false positives: they are what drives the over-redaction rate in ",
                  "objective 2."),
                DT::DTOutput(ns("hits_table"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("clipboard-check"), " Scoring & Pass Marks"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "ISSUE I2"),
              tags$h3("No direct identifier missed; at least 95% of indirect, per text type"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "The pass marks are applied exactly as written, per text type rather than ",
                "pooled. Pooling would let a strong text type hide a weak one, which is the ",
                "failure the per-type rule exists to prevent.")
            ),

            fluidRow(column(12, uiOutput(ns("verdict_panel")))),

            fluidRow(
              box(title = "Recall by text type", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("What this shows: "),
                  "the direct and indirect recall for each text type against its pass mark. ",
                  "A single missed direct identifier fails that type, whatever the indirect ",
                  "rate says."),
                plotly::plotlyOutput(ns("recall_plot"), height = "300px"),
                uiOutput(ns("score_table"))
              ),
              box(title = "What was missed", status = "danger", solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("Read the expected-layer column. "),
                  "A miss that should have been caught by layer 3 or 4 is a bug in the rules ",
                  "and is fixable now. A miss expected from layer 5 is a model limitation and ",
                  "needs either a better prompt or a different model."),
                uiOutput(ns("missed_panel"))
              )
            ),

            fluidRow(
              box(title = "Model comparison", status = "warning", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("The comparison the route plan schedules for 12-16 January. "),
                  "Both candidate models are run over the same corpus with the same ",
                  "deterministic layers, so the only difference is the model layer. The ",
                  "no-model row is the floor: what the rules achieve on their own."),
                plotly::plotlyOutput(ns("model_compare"), height = "280px"),
                uiOutput(ns("compare_table")),
                blocker_note(
                  tags$strong("These recall figures are assumptions, not measurements. "),
                  "They come from the profile table in R/utils_redaction_lab.R and stand in for ",
                  "a model that has not been called. Replace them with measured values once ",
                  "Bedrock access exists, then re-run this tab and re-read the verdict.")
              )
            )
          )
        )
      )
    ),

    reference_panel_ui(c("nice2020"))
  )
}
