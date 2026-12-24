# modules/Programme Readiness/programme_readiness/ui.R
# Four subtabs:
#   1. Data Readiness  - what the real extract showed, against what the model needs
#   2. Cohort & Power  - 23 -> 80 -> 100 -> 850, and the retention question
#   3. Safeguarding    - PHQ-9 item 9, the hard stop before enrolment
#   4. Governance Gate - blockers, workstreams, decisions, labelling rule

programme_readiness_ui <- function(id) {
  ns <- NS(id)

  tagList(

    fluidRow(
      column(12,
        div(class = "book-header",
          tags$h2(icon("clipboard-check"), " Programme Readiness"),
          tags$p(class = "author",
            "Three plans meet here: the data setup, the mid-point data findings and the proposed ",
            "multimodal model. They agree on the science and are out of step on sequence. This module ",
            "shows where the gaps are, what the confirmed cohort changes, and what has to be in place ",
            "before anyone enrols.")
        )
      )
    ),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,

        tabsetPanel(id = ns("pr_tabs"),

          # ════════════════════════════════════════════════════════════════
          # 1 — DATA READINESS
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("database"), " Data Readiness"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE REAL DATA"),
              tags$h3("What the extract actually showed"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "The only non-simulated figures in this app are on this tab. They come from the ",
                "mid-point profile of the real 23-account extract and are reported exactly as ",
                "profiled, not re-derived here."),
              fluidRow(
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "23"), div(class = "stat-label", "Accounts in the extract"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "20"), div(class = "stat-label", "With pregnancy records"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "9"), div(class = "stat-label", "With medical history"))),
                column(3, div(style = "text-align:center;",
                  div(class = "stat-number", "0"), div(class = "stat-label", "With a usable outcome label")))
              )
            ),

            fluidRow(
              box(title = "Findings from the extract", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Why each finding matters. "),
                  "The consequence column is the point. A finding is only useful once someone has ",
                  "said what it does to the model."),
                uiOutput(ns("findings_table"))
              )
            ),

            fluidRow(
              box(title = "The proposed framework, component by component", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("What this shows: "),
                  "Each component of the proposed multimodal model, what the product holds today, and ",
                  "the recommended action. Around half the active predictors and nearly all the passive ",
                  "ones are not collected at present."),
                fluidRow(
                  column(8, uiOutput(ns("framework_table"))),
                  column(4, plotly::plotlyOutput(ns("framework_donut"), height = "260px"),
                         uiOutput(ns("framework_summary")))
                )
              )
            ),

            fluidRow(
              box(title = tagList("Cleaning rules, tested against the known defects ", sim_badge()),
                  status = "warning", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Why this runs on simulated data: "),
                  "The simulation deliberately reproduces the defects seen in the real extract: sleep ",
                  "hours of zero, blood pressure zeros, placeholder creation dates, and wearable ",
                  "readings concentrated in a few accounts. The cleaning rules are tested against those ",
                  "defects now, so they can be applied unchanged to the real extract later."),
                uiOutput(ns("cleaning_log"))
              )
            ),

            fluidRow(
              box(title = "Extract to analysis table, as a story", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Optional. "),
                  "Click the diagram to follow one account from the extract to the analysis ",
                  "table. Watch the orphan rows branch off on the amber link: they never ",
                  "arrive, which is the silent cohort shrinkage the profile found."),
                story_player_ui(story_get("data_readiness"), height = 260, compact = TRUE)
              )
            ),

            reference_panel_ui(c("riley2019", "collins2016"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 2 — COHORT & POWER
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("users"), " Cohort & Power"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE ARITHMETIC"),
              tags$h3("Eighty women change what is testable, not what is provable"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "Going from 23 to 80 is the difference between a programme that cannot be tested and ",
                "one that can. It is not the difference between no model and a model. The thresholds ",
                "below still stand.")
            ),

            fluidRow(
              box(title = "Where the cohort sits", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("What this shows: "),
                  "The milestones on one axis. The scale is logarithmic, because 23 and 8,500 do not ",
                  "otherwise share a chart. Only the first bar is data we hold."),
                plotly::plotlyOutput(ns("scale_plot"), height = "300px")
              ),
              box(title = "The retention question", status = "warning", solidHeader = TRUE, width = 5,
                blocker_note(
                  tags$strong("This is the number that matters most. "),
                  "The published recruitment range rests on a borrowed assumption that 10 to 20 per cent ",
                  "of users stay engaged to the outcome. Nobody has measured ours. The confirmed cohort ",
                  "is the first chance to."),
                sliderInput(ns("ret_slider"), "Assumed retention to the outcome window:",
                            min = 0.05, max = 0.80, value = 0.15, step = 0.05),
                uiOutput(ns("retention_tiles")),
                plotly::plotlyOutput(ns("retention_curve_plot"), height = "230px")
              )
            ),

            fluidRow(
              box(title = "What the confirmed cohort can and cannot do", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Honest accounting. "),
                  "Set the assumed retention and outcome rate, and this reports what the cohort would ",
                  "actually support. It is deliberately blunt about the things it does not support."),
                fluidRow(
                  column(3, sliderInput(ns("cap_n"), "Women recruited:",
                            min = 20, max = 1000, value = 80, step = 20)),
                  column(3, sliderInput(ns("cap_ret"), "Retention to outcome:",
                            min = 0.05, max = 0.90, value = 0.55, step = 0.05)),
                  column(3, sliderInput(ns("cap_prev"), "Outcome rate among those retained:",
                            min = 0.05, max = 0.35, value = 0.13, step = 0.01)),
                  column(3, sliderInput(ns("cap_preds"), "Candidate predictors:",
                            min = 3, max = 40, value = 12, step = 1))
                ),
                uiOutput(ns("capability_panel"))
              )
            ),

            reference_panel_ui(c("collins2016", "riley2019", "woody2017"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 3 — SAFEGUARDING
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("shield-heart"), " Safeguarding"),
            br(),

            div(class = "slide-panel", style = "background:#FBE6E0;",
              span(class = "slide-pill", style = "background:#ffffff; color:#9E3421;", "HARD STOP"),
              tags$h3("PHQ-9 item 9 creates a duty to respond"),
              p(style = "font-size:13px; color:rgba(34,64,62,0.9);",
                "Item 9 asks whether a woman has had thoughts that she would be better off dead, or of ",
                "hurting herself. Asking the question creates an obligation to act on the answer. ",
                "Enrolment cannot proceed until a named clinician, an agreed timeframe and a written ",
                "escalation route exist. This is not a risk to manage. It is a precondition.")
            ),

            fluidRow(
              column(12, uiOutput(ns("sg_status_panel")))
            ),

            fluidRow(
              box(title = "How the trigger works", status = "danger", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("Deterministic, by design. "),
                  "The item 9 flag is never blended into a weighted composite, never smoothed, never ",
                  "passed through a model, and never suppressed by a low total score. A woman can score ",
                  "4 overall, which reads as minimal, and still answer item 9 positively."),
                uiOutput(ns("sg_logic")),
                br(),
                tags$h5(style = "color:#22403E;", "Proposed response targets"),
                p(style = "font-size:11.5px; color:#9A5F12;",
                  icon("triangle-exclamation"), " None of these has been agreed. They are shown so the ",
                  "gap is visible."),
                uiOutput(ns("sg_sla_table"))
              ),
              box(title = tagList("Escalation queue ", sim_badge()),
                  status = "warning", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("What this shows: "),
                  "What the queue would look like in the confirmed cohort, if the schedule were live ",
                  "today. The volume is the operational point: whoever is named has to be able to ",
                  "absorb this, every week, for the length of the study."),
                uiOutput(ns("sg_volume_tiles")),
                plotly::plotlyOutput(ns("sg_queue_plot"), height = "250px"),
                br(),
                uiOutput(ns("sg_queue_table"))
              )
            ),

            reference_panel_ui(c("kroenke2001", "nice2020", "oconnor2019"))
          ),

          # ════════════════════════════════════════════════════════════════
          # 4 — GOVERNANCE GATE
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("gavel"), " Governance Gate"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "BEFORE ENROLMENT"),
              tags$h3("What has to be true before the first woman is enrolled"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.78);",
                "The costly failure here is not a weak model. It is enrolling a cohort and discovering ",
                "afterwards that the outcome was never captured on a schedule, so the data cannot be ",
                "used at all."),
              uiOutput(ns("gate_progress"))
            ),

            fluidRow(
              box(title = "Blockers", status = "danger", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Two kinds. "),
                  "A hard stop prevents enrolment. A cohort-degrading item does not stop enrolment, but ",
                  "if it is missed the cohort is permanently weaker, because these things cannot be ",
                  "back-filled."),
                uiOutput(ns("blockers_table"))
              )
            ),

            fluidRow(
              box(title = "Workstreams", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("What this shows: "),
                  "Ten streams. The first four are on the critical path to enrolment. The synthetic ",
                  "track runs in parallel and waits for nothing, which is why this app exists now ",
                  "rather than after the data arrives."),
                uiOutput(ns("workstream_table"))
              ),
              box(title = "Decisions needed, and who makes them", status = "warning",
                  solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("None of these can be resolved by analysis. "),
                  "Each needs a person to choose. Our role is advisory: these are recommendations for ",
                  "the controller to accept, amend or decline."),
                uiOutput(ns("decisions_list"))
              )
            ),

            fluidRow(
              box(title = "The synthetic-data labelling rule", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Why this rule exists. "),
                  "Showing illustrative outputs on synthetic data is the right way to demonstrate the ",
                  "concept before a cohort exists. It is also the fastest way to mislead a reader if a ",
                  "chart escapes its caption. A plausible trajectory plot built from fabricated records ",
                  "is indistinguishable from a real one at a glance."),
                uiOutput(ns("labelling_rule"))
              )
            ),

            fluidRow(
              box(title = "How the three plans fit together, as a story", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Optional. "),
                  "Click the diagram to see where the loop stops today. The gap register never ",
                  "becomes a change request, so the cycle runs once as a relay instead of ",
                  "closing."),
                story_player_ui(story_get("programme_flow"), height = 420, compact = TRUE)
              )
            ),

            reference_panel_ui(c("nice2020", "collins2016", "bauer2014"))
          )
        )
      )
    )
  )
}
