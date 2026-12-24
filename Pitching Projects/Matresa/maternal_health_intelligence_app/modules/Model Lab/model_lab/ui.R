# modules/Model Lab/model_lab/ui.R
# Four subtabs: the fitted model, leakage, sample size, trajectory recovery.
# Plus exports, because nothing in the app could previously leave it.

model_lab_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(column(12,
      div(class = "book-header",
        tags$h2(icon("chart-line"), " Model Lab"),
        tags$p(class = "author",
          "The rest of the app asserts that the confirmed cohort cannot support a prediction ",
          "model. This module fits one and shows why. Everything here runs on the simulated ",
          "cohort, so no number is a finding about Matresa users. What transfers is the shape: ",
          "how far apparent performance overstates real performance at small n, and what ",
          "leakage costs.")
      )
    )),

    fluidRow(column(12, div(class = "status-strip", uiOutput(ns("headline"))))),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
        tabsetPanel(id = ns("ml_tabs"),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("diagram-project"), " Risk Model"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "FITTED, NOT ASSERTED"),
              tags$h3("Apparent performance is not performance"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "A logistic regression is fitted at the chosen prediction time, then validated ",
                "against itself by bootstrap: refit on each resample, score that fit on the ",
                "resample and on the original, and average the difference. That difference is ",
                "the optimism, and subtracting it gives the honest figure.")
            ),

            fluidRow(
              column(3, selectInput(ns("pred_week"), "Prediction time:",
                        choices = PREDICTION_TIME_OPTIONS,
                        selected = unname(PREDICTION_TIME_OPTIONS[1]))),
              column(3, sliderInput(ns("n_cohort"), "Women recruited:",
                        min = 60, max = 1000, value = 80, step = 20)),
              column(3, sliderInput(ns("retention"), "Retention to outcome:",
                        min = 0.3, max = 0.95, value = 0.75, step = 0.05)),
              column(3, sliderInput(ns("n_boot"), "Bootstrap resamples:",
                        min = 40, max = 300, value = 120, step = 20))
            ),

            fluidRow(column(12, uiOutput(ns("model_verdict")))),

            fluidRow(
              box(title = tagList("Discrimination ", sim_badge()), status = "primary",
                  solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "the ROC curve of the fitted model on its own data. It is the optimistic ",
                  "picture by construction, which is why the corrected figure sits beside it ",
                  "rather than under it."),
                plotly::plotlyOutput(ns("roc_plot"), height = "300px")
              ),
              box(title = tagList("Calibration ", sim_badge()), status = "warning",
                  solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("Discrimination is the easy half. "),
                  "Calibration asks whether a predicted 20% risk happens 20% of the time. ",
                  "At pilot scale it usually collapses: predictions pile up near 0 and 1 and ",
                  "whole groups contain no events at all."),
                plotly::plotlyOutput(ns("calib_plot"), height = "300px"),
                uiOutput(ns("calib_note"))
              )
            ),

            fluidRow(
              box(title = "The pipeline, as a story", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Optional. "),
                  "Click the diagram to watch one woman move through the pipeline. The flow ",
                  "stops at the prediction time on purpose, and the overload scene is the ",
                  "honest one: eighty women give about five outcome events."),
                story_player_ui(story_get("prediction_pipeline"), height = 260, compact = TRUE)
              )
            ),

            fluidRow(
              box(title = "Coefficients", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Read the standard errors, not the estimates. "),
                  "When events per variable falls below about ten, coefficients inflate and ",
                  "their standard errors blow up. A very large estimate with a very large ",
                  "standard error is the model separating, not a strong predictor."),
                DT::DTOutput(ns("coef_table"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("triangle-exclamation"), " Leakage"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "THE SILENT FAILURE"),
              tags$h3("Same cohort, same model, one rule changed"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "The clean model uses only measurements taken strictly before the prediction ",
                "time. The leaky model is allowed the most recent measurement before the ",
                "outcome window, which in practice means a score taken after the point at ",
                "which a real prediction would have to be made.")
            ),
            fluidRow(column(12, uiOutput(ns("leak_panel")))),
            fluidRow(
              box(title = tagList("Clean against leaky ", sim_badge()), status = "danger",
                  solidHeader = TRUE, width = 7,
                plotly::plotlyOutput(ns("leak_plot"), height = "300px")
              ),
              box(title = "Why this is the dangerous one", status = "danger",
                  solidHeader = TRUE, width = 5,
                uiOutput(ns("leak_explain"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("arrow-up-right-dots"), " Sample Size"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "THE CENTRAL CLAIM, TESTED"),
              tags$h3("The gap between apparent and corrected closes as the cohort grows"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "The same model is fitted at increasing cohort sizes. At pilot scale the two ",
                "lines are far apart: the model is fitting noise and scoring itself on it. As ",
                "n rises they converge, and only at the top does the cohort reach the hundred ",
                "outcome events a validation needs.")
            ),
            fluidRow(
              column(4, sliderInput(ns("sweep_ret"), "Retention assumed throughout:",
                        min = 0.3, max = 0.95, value = 0.75, step = 0.05)),
              column(4, sliderInput(ns("sweep_boot"), "Bootstrap resamples per point:",
                        min = 30, max = 150, value = 60, step = 10)),
              column(4, br(), actionButton(ns("run_sweep"), "Run the sweep",
                        class = "btn-primary", icon = icon("play"), width = "100%"),
                     p(style = "font-size:10.5px; color:#5A726D; margin-top:6px;",
                       "Five cohorts, each fitted and bootstrapped. Takes a few seconds."))
            ),
            fluidRow(
              box(title = tagList("Apparent against corrected ", sim_badge()), status = "primary",
                  solidHeader = TRUE, width = 7,
                plotly::plotlyOutput(ns("sweep_plot"), height = "320px")
              ),
              box(title = "Events per variable", status = "warning", solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("The number behind the gap. "),
                  "Events per variable is outcome events divided by candidate predictors. Below ",
                  "about ten, coefficients are unstable. The sweep shows EPV climbing out of ",
                  "that range long after the cohort stops being a pilot."),
                plotly::plotlyOutput(ns("epv_plot"), height = "250px")
              )
            ),
            fluidRow(
              box(title = "The sweep in numbers", status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("sweep_table"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("layer-group"), " Trajectories"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "STAGE 2 OBJECTIVE"),
              tags$h3("Describing a trajectory is easy; recovering who belongs to which is not"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "Four latent classes were written into the simulation. This tab tries to recover ",
                "them from the score series alone and scores the attempt with the adjusted Rand ",
                "index, which is 0 for chance agreement and 1 for a perfect match.")
            ),
            fluidRow(
              box(title = tagList("Recovery against cohort size ", sim_badge()),
                  status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("A caution about this chart. "),
                  "The classes here were written into the data as clean, well-separated shapes. ",
                  "Real trajectories overlap far more, so treat this as an upper bound on what ",
                  "recovery would achieve, not an estimate of it."),
                plotly::plotlyOutput(ns("ari_plot"), height = "300px"),
                uiOutput(ns("ari_table"))
              ),
              box(title = tagList("Recovered shapes ", sim_badge()), status = "primary",
                  solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("What this shows: "),
                  "the cluster centres the algorithm found, at the current cohort size. Compare ",
                  "their shapes with the four classes on the Trajectories screen."),
                plotly::plotlyOutput(ns("centres_plot"), height = "300px")
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("download"), " Exports"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "TAKE IT WITH YOU"),
              tags$h3("Every table in the app, as a file"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "Objective 5 of the redaction programme is a clear decision trail. An app whose ",
                "contents cannot leave it does not support one. Everything below downloads as ",
                "CSV, and the run record captures the parameters that produced what you are ",
                "looking at.")
            ),
            fluidRow(
              box(title = "Programme content", status = "primary", solidHeader = TRUE, width = 6,
                p(style = "font-size:12px; color:#55736E;",
                  "Not simulated. These are the tables from the advisory paper and the ",
                  "mid-point review."),
                uiOutput(ns("export_content"))
              ),
              box(title = tagList("Simulated data ", sim_badge()), status = "warning",
                  solidHeader = TRUE, width = 6,
                p(style = "font-size:12px; color:#55736E;",
                  "Fabricated. Every file carries a header row saying so, because a CSV ",
                  "separated from this app has no banner to warn the reader."),
                uiOutput(ns("export_sim"))
              )
            ),
            fluidRow(
              box(title = "Run record", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Reproducibility. "),
                  "Seeds, parameters and package versions for the current state of the app. ",
                  "Paste this beside any figure taken from a screenshot."),
                verbatimTextOutput(ns("run_record")),
                downloadButton(ns("dl_record"), "Download the run record",
                               class = "btn-primary")
              )
            )
          )
        )
      )
    ),

    reference_panel_ui(c("collins2016", "riley2019", "cohen1988"))
  )
}
