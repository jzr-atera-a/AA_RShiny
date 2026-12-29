# modules/Maternal Health Monitor/maternal_health_monitor/ui.R
# Five subtabs:
#   1. Continuity Gap    - the problem the programme exists to address
#   2. Measurement Spine - PHQ-9 and GAD-7 cadence, prediction time, leakage guard
#   3. Intelligence Layer- signal map with real data availability per signal
#   4. Trajectories      - per-woman PHQ-9, GAD-7 and composite over time
#   5. Study Design      - a planning simulation, not a result

maternal_health_monitor_ui <- function(id) {
  ns <- NS(id)

  tagList(

    fluidRow(
      column(12,
        div(class = "book-header",
          tags$h2(icon("heartbeat"), " Maternal Health Monitor"),
          tags$p(class = "author",
            "The continuity gap, the PHQ-9 and GAD-7 measurement spine, the signals that feed the ",
            "model and what the app can actually supply, per-woman symptom trajectories, and a ",
            "study-design simulation. Every cohort figure in this module is simulated and marked as such.")
        )
      )
    ),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,

        tabsetPanel(id = ns("mh_tabs"),

          # ════════════════════════════════════════════════════════════════
          # 1 — CONTINUITY GAP
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("stream"), " Continuity Gap"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE PROBLEM"),
              tags$h3("Maternal health is not a wellness gap, it is a continuity gap"),

              fluidRow(
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "11%"),
                  div(class = "stat-label", "Perinatal depression, UK"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "15%"),
                  div(class = "stat-label", "Perinatal anxiety disorders, UK"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "27%"),
                  div(class = "stat-label", "Any perinatal mental disorder, UK"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "1"),
                  div(class = "stat-label", "Structured postnatal mental health check in standard care")))
              ),
              p(style = "font-size:11px; color:rgba(34,64,62,0.65); text-align:center; margin-top:10px;",
                icon("circle-info"), " These four figures are drawn from the published sources at the ",
                "foot of this tab. They are the only non-simulated numbers on this tab."),

              br(),
              tags$h4("Why anxiety matters as much as depression here"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "Anxiety disorders are reported more commonly than depression in UK perinatal women. ",
                "An app that measures depression alone leaves the larger group unmeasured, which is the ",
                "main reason this build adds GAD-7 alongside PHQ-9 rather than keeping a single ",
                "depression instrument."),

              br(),
              tags$h4("Touchpoint density across the maternal journey"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.75);",
                "Baby touchpoints continue on a dense, well-defined schedule. Mother touchpoints drop to ",
                "almost nothing after birth, then stay silent through the return-to-work transition."),

              uiOutput(ns("journey_track")),

              p(style = "font-size:11px; color:rgba(34,64,62,0.55); margin-top:6px;",
                icon("circle-info"), " Filled dots are an active, structured touchpoint for that stage. ",
                "Faded dots mean no structured contact is scheduled. That is where the continuity gap lives."),

              plotly::plotlyOutput(ns("touchpoint_plot"), height = "280px"),
              concept_note(
                tags$strong("What this shows: "),
                "Structured, scheduled touchpoints per journey stage for the baby against the mother. ",
                "The gap in the Postnatal and Return to Work columns is not that mothers are unwell less ",
                "often. It is that almost nobody is structurally checking.")
            ),

            hm_flow_block(HM_FLOWS$continuity, ns("hm_continuity"), "Animated: where contact thins out, and how continuous support fills it"),
            reference_panel_ui(c("bauer2014", "woody2017", "nice2020"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 2 — MEASUREMENT SPINE
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("ruler"), " Measurement Spine"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE FOUNDATION"),
              tags$h3("A monitoring spine on a fixed cadence, and D3's outcome"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "Everything downstream depends on this one decision. Without an agreed schedule there ",
                "is no trajectory, no defined prediction time, and no outcome label. Per D1, the app ",
                "records the PHQ-4 once, at about two weeks after the birth, and the GAD-2 (with only the ",
                "first Whooley question) in the Pregnancy Questionnaire.")
            ),
            div(class = "mx-callout mx-callout-warn", style = "margin:10px 0;",
              tags$b("Since D3 (23 December 2026). "),
              "For prediction, the outcome is a single validated questionnaire at 6-8 weeks after the birth - the EPDS ",
              "(needs Royal College of Psychiatrists permission) or the PHQ-9, item by item, with the cut-off set by the ",
              "clinical adviser. Anxiety stays a secondary outcome. The repeated PHQ-9 / GAD-7 schedule below is a ",
              "monitoring proposal (Dr Agne's framework), not the prediction target."),

            fluidRow(
              box(title = "Proposed measurement schedule", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("Proposal, not a decision. "),
                  "The cadence is one of the open items for the controller to confirm. Weeks are ",
                  "relative to birth, so negative numbers are antenatal. The outcome window is 6 to 8 ",
                  "weeks postpartum; the candidate prediction times sit before it."),
                plotly::plotlyOutput(ns("schedule_plot"), height = "300px"),
                uiOutput(ns("schedule_table"))
              ),
              box(title = "Prediction time and the leakage guard", status = "warning", solidHeader = TRUE, width = 5,
                blocker_note(
                  tags$strong("The most common way a model like this fails. "),
                  "If any measurement taken at or after the prediction time is allowed into the predictor ",
                  "set, the model quietly reads the outcome and reports a discrimination figure that will ",
                  "never replicate on new women."),
                selectInput(ns("pred_time"), "Prediction time:",
                            choices = PREDICTION_TIME_OPTIONS,
                            selected = unname(PREDICTION_TIME_OPTIONS[1])),
                uiOutput(ns("leakage_panel")),
                br(),
                tags$h5(style = "color:#22403E;", "Scoring bands in use"),
                uiOutput(ns("band_tables"))
              )
            ),

            fluidRow(
              box(title = "Why repeated measures change the arithmetic", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("What this shows: "),
                  "A repeated-measures design gains power from measurements within a woman, not only ",
                  "from the number of women. This is why detection and monitoring are reachable with the ",
                  "confirmed cohort while prediction is not: the same women contribute many measurements ",
                  "to a trajectory model, but only one outcome event each to a risk model."),
                fluidRow(
                  column(4,
                    sliderInput(ns("rm_people"), "Women in the cohort:",
                                min = 20, max = 400, value = 80, step = 10),
                    sliderInput(ns("rm_measures"), "Measurements per woman:",
                                min = 2, max = 12, value = 9, step = 1),
                    sliderInput(ns("rm_icc"), "Within-woman correlation:",
                                min = 0.1, max = 0.9, value = 0.55, step = 0.05)),
                  column(8, uiOutput(ns("rm_panel")),
                         plotly::plotlyOutput(ns("rm_plot"), height = "230px"))
                )
              )
            ),

            reference_panel_ui(c("kroenke2001", "spitzer2006", "levis2020", "cox1987"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 3 — INTELLIGENCE LAYER
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("brain"), " Intelligence Layer"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE TECHNOLOGY"),
              tags$h3("The signals that feed the model, and whether we actually have them"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "The proposed framework draws its predictors from the published evidence, which is the ",
                "right place to draw them from. The app was not built to collect them. This view puts ",
                "each proposed signal next to what the product holds today, so the gap is visible rather ",
                "than assumed away.")
            ),

            fluidRow(
              box(title = "Signal availability", status = "primary", solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("Read this first. "),
                  "Green signals can be used now. Amber are collected but sparse, defective or ",
                  "unscheduled. Red are not collected at all. Grey are deferred by recommendation. ",
                  "Purple are feasible but blocked behind governance."),
                selectInput(ns("signal_select"), "Explore a signal:",
                            choices = setNames(names(SIGNAL_MAP),
                                               vapply(SIGNAL_MAP, function(s) s$label, character(1)))),
                uiOutput(ns("signal_detail")),
                br(),
                plotly::plotlyOutput(ns("availability_plot"), height = "220px")
              ),
              box(title = "From signals to outputs", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("What this shows: "),
                  "Signals on the left, the integrated longitudinal record in the middle, outputs on the ",
                  "right. Nothing feeds an output directly; everything passes through the integrated ",
                  "record, which is what lets the model compare a woman to her own history rather than ",
                  "to a population average. Faded signals are the ones we cannot supply today."),
                uiOutput(ns("twin_diagram")),
                br(),
                tags$h4(style = "color:#22403E;", "Staged delivery"),
                p(style = "font-size:11.5px; color:#55736E;",
                  "Each stage carries a heavier regulatory classification as the product moves from ",
                  "personalisation to prediction. Classification is an open item, not a settled position."),
                fluidRow(
                  column(6, div(class = "mint-card",
                    span(class = "risk-badge", style = "background:#276B55;", "Reachable with the confirmed cohort"),
                    tags$h5("Stage 1 - Monitor and detect"),
                    p(style = "font-size:12px;",
                      "Longitudinal monitoring and detection of elevated depressive and anxiety symptoms. ",
                      "Needs repeated PHQ-9 and GAD-7 and very little else. Delivers clinical value on its own."),
                    p(style = "font-size:10.5px; color:#5A726D;",
                      tags$em("Likely a lower-risk classification; opinion still to be commissioned.")))),
                  column(6, div(class = "mint-card",
                    span(class = "risk-badge", style = "background:#C4452C;", "Needs a full cohort"),
                    tags$h5("Stage 2 - Predict and prevent"),
                    p(style = "font-size:12px;",
                      "Personalised risk assessment, symptom trajectory classes, and a clinician view ",
                      "of longitudinal trends and risk estimates."),
                    p(style = "font-size:10.5px; color:#5A726D;",
                      tags$em("Risk estimates used in treatment decisions are likely a regulated device."))))
                )
              )
            ),

            fluidRow(
              box(title = "Signals to outputs, as a story", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Optional. "),
                  "Press Play to watch five signals converge on one longitudinal record and fan out to ",
                  "D3's four tasks. The real gap is the validated outcome questionnaire, which is not ",
                  "collected yet; figures are from D1."),
                app_flow_block("intelligence_layer", ns("flow_il"), col = "#224B4D")
              )
            ),

            reference_panel_ui(c("hurwitz2024", "abdalrazaq2023"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 4 — TRAJECTORIES
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("chart-line"), " Trajectories"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE BACK END"),
              tags$h3("Symptom trajectories, scored against a woman's own baseline"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "Four latent trajectory classes are simulated here: stable low, antenatal onset that ",
                "persists, postnatal onset, and antenatal onset that improves. Identifying these classes ",
                "in real data is the Stage 2 objective. On simulated data this view proves the pipeline ",
                "renders and the scoring behaves, nothing more.")
            ),

            fluidRow(
              column(3, selectInput(ns("tr_class_filter"), "Trajectory class:",
                        choices = c("All classes" = "all",
                                    setNames(TRAJECTORY_CLASSES$key, TRAJECTORY_CLASSES$label)))),
              column(3, uiOutput(ns("tr_woman_selector"))),
              column(3, sliderInput(ns("tr_retention"), "Simulated retention to outcome:",
                        min = 0.15, max = 0.90, value = 0.55, step = 0.05)),
              column(3, br(), actionButton(ns("tr_resample"), "Resample cohort",
                        class = "btn-primary", icon = icon("sync"), style = "width:100%;"))
            ),

            fluidRow(
              box(title = tagList("Scores over time for the selected woman ", sim_badge()),
                  status = "primary", solidHeader = TRUE, width = 8,
                concept_note(
                  tags$strong("What this shows: "),
                  "PHQ-9 and GAD-7 at each completed measurement, with the continuous composite ",
                  "early-warning score behind them. Dashed lines are the conventional screening ",
                  "cut-offs of 10 on each instrument. A hollow marker means the measurement was not ",
                  "completed, which is itself information: disengagement often precedes a rise."),
                plotly::plotlyOutput(ns("traj_plot"), height = "370px")
              ),
              box(title = "What drove the composite", status = "warning", solidHeader = TRUE, width = 4,
                uiOutput(ns("flag_tiles")),
                br(),
                p(style = "font-size:11px; color:#5A726D; margin-bottom:2px;",
                  "Each bar is one signal's weighted contribution at the flagged week."),
                plotly::plotlyOutput(ns("breakdown_plot"), height = "190px"),
                br(),
                uiOutput(ns("action_panel"))
              )
            ),

            fluidRow(
              box(title = "The weights are illustrative, and the data behind them is not equal",
                  status = "danger", solidHeader = TRUE, width = 12,
                blocker_note(
                  tags$strong("Important. "),
                  "These weights were not estimated from Matresa data and they are not published ",
                  "coefficients. They exist so the interface can be built before a real cohort arrives. ",
                  "Note what the availability column says: the signal carrying the heaviest weight is ",
                  "also the one with the worst data today."),
                uiOutput(ns("weights_table"))
              )
            ),

            fluidRow(
              box(title = tagList("Class trajectories, cohort mean ", sim_badge()),
                  status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "Mean PHQ-9 by latent trajectory class across the schedule. Separating these classes ",
                  "in real data is what Stage 2 sets out to do; here they were written into the ",
                  "simulation, so recovering them proves only that the pipeline works."),
                plotly::plotlyOutput(ns("class_plot"), height = "300px")
              ),
              box(title = tagList("Who is still being measured ", sim_badge()),
                  status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "Completion at each scheduled point. The simulation applies differential attrition, ",
                  "meaning higher-risk women drop out faster. That is what happens in practice, and it ",
                  "biases any analysis that ignores it: the women who most need detecting are the ones ",
                  "most likely to be missing."),
                plotly::plotlyOutput(ns("retention_plot"), height = "300px")
              )
            ),

            hm_flow_block(HM_FLOWS$trajectory, ns("hm_trajectory"), "Animated: monitoring logic and the separate safety trigger"),
            reference_panel_ui(c("kroenke2001", "spitzer2006", "woody2017"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 5 — STUDY DESIGN SIMULATION
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("flask-vial"), " Study Design"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "PLANNING, NOT RESULTS"),
              tags$h3("What a study of this design would be able to see"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "This tab is a planning instrument. You set the assumed effect, and it shows what a ",
                "study of that size and design would detect. It deliberately does not present an ",
                "effect estimate as a finding, because an effect estimate taken from fabricated data ",
                "is a fabricated effect estimate.")
            ),

            blocker_note(
              tags$strong("Read before using the numbers below. "),
              "Nothing on this tab is evidence that the product works. The separation between arms is ",
              "whatever you set it to with the slider. The useful output is the sample size required, ",
              "not the difference displayed."),

            fluidRow(
              column(3, sliderInput(ns("sd_effect"), "Assumed true effect (Cohen's d):",
                        min = 0.0, max = 1.0, value = 0.45, step = 0.05)),
              column(3, sliderInput(ns("sd_n"), "Women per arm:",
                        min = 20, max = 600, value = 80, step = 20)),
              column(3, sliderInput(ns("sd_power"), "Target power:",
                        min = 0.70, max = 0.95, value = 0.80, step = 0.05)),
              column(3, sliderInput(ns("sd_alpha"), "Significance level (two-sided):",
                        min = 0.01, max = 0.10, value = 0.05, step = 0.01))
            ),

            fluidRow(column(12, uiOutput(ns("sd_verdict")))),

            fluidRow(
              box(title = tagList("Outcome distribution by arm ", sim_badge("effect set by slider")),
                  status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "The distribution of PHQ-9 totals in each arm at the outcome window, given the effect ",
                  "you set. The overlap between the two curves is the honest picture: even a clinically ",
                  "worthwhile effect leaves most of the two distributions on top of each other, which is ",
                  "why a small study cannot settle the question."),
                plotly::plotlyOutput(ns("sd_density"), height = "320px")
              ),
              box(title = "Required sample size by outcome", status = "warning", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "How many women per arm each candidate outcome would need, using closed-form ",
                  "calculations rather than a rule of thumb. Continuous outcomes are the most ",
                  "efficient; rare binary outcomes are the least."),
                uiOutput(ns("sd_table")),
                p(style = "font-size:11px; color:#5A726D; margin-top:8px;",
                  "Continuous outcomes use the two-independent-means Normal approximation; binary ",
                  "outcomes use the two-proportions approximation. Effect-size benchmarks follow the ",
                  "conventional small, medium and large thresholds. These are planning numbers, not a ",
                  "registered sample size calculation.")
              )
            ),

            fluidRow(
              box(title = "Power against the number of women per arm", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("What this shows: "),
                  "Achieved power across cohort sizes for the effect you set. The marker is the ",
                  "confirmed cohort. Where it sits below the dashed target line, the study would most ",
                  "likely fail to detect a real effect of that size, and would do so without telling ",
                  "you that is what happened."),
                plotly::plotlyOutput(ns("sd_power_curve"), height = "300px")
              )
            ),

            hm_flow_block(HM_FLOWS$pathway, ns("hm_pathway"), "Animated: the layered intervention pathway"),
            reference_panel_ui(c("cohen1988", "julious2004", "dennis2013", "oconnor2019"))
          )
        )
      )
    )
  )
}
