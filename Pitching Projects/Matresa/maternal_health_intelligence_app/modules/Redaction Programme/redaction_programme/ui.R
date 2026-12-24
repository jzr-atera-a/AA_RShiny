# modules/Redaction Programme/redaction_programme/ui.R
# Four subtabs:
#   1. Route & Objectives   - roles, feedback, the seven steps, model settings
#   2. Route Plan           - the January to March Gantt, plus the programme Gantt
#   3. Issues & Risks       - the twelve issues and the risk matrix
#   4. Distribution of Work - the RACI grid, workload and reporting

redaction_programme_ui <- function(id) {
  ns <- NS(id)

  tagList(

    fluidRow(
      column(12,
        div(class = "book-header",
          tags$h2(icon("shield-halved"), " Redaction Programme"),
          tags$p(class = "author",
            "Free-text PII redaction: feedback, objectives and the route from January 2027. ",
            "Advisory paper of 22 December 2026. Nothing on these four tabs is simulated: every ",
            "date, owner, issue and risk is taken from the paper as written.")
        )
      )
    ),

    fluidRow(
      column(12,
        div(class = "status-strip",
          fluidRow(
            column(3, div(style = "text-align:center;",
              div(class = "stat-number", style = "color:#276B55;", "Confirmed"),
              div(class = "stat-label", "For set-up and testing"))),
            column(3, div(style = "text-align:center;",
              div(class = "stat-number", style = "color:#B23B22;", "Not confirmed"),
              div(class = "stat-label", "For sharing the live extract"))),
            column(3, div(style = "text-align:center;",
              div(class = "stat-number", style = "color:#9A5F12;", "16 Jan"),
              div(class = "stat-label", "Four controller decisions needed by"))),
            column(3, div(style = "text-align:center;",
              div(class = "stat-number", style = "color:#2E6F66;", "26 Jan"),
              div(class = "stat-label", "Earliest realistic release week")))
          )
        )
      )
    ),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,

        tabsetPanel(id = ns("rp_tabs"),

          # ════════════════════════════════════════════════════════════════
          # 1 — ROUTE & OBJECTIVES
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("route"), " Route & Objectives"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "THE POSITION"),
              tags$h3("Confirmed for building and testing, not for sharing the live extract"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "The technical team can start the set-up in the first week of January. The extract ",
                "stays inside Matresa's environment until the redaction has passed its test and ",
                "Matresa has signed off in writing. If the steps hold, the earliest realistic ",
                "release of redacted data is the week of 26 January 2027.")
            ),

            fluidRow(
              box(title = "Who does what", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("The split matters. "),
                  "All technical work is carried out by Symran Wedge and the Blueberry ",
                  "developers. The advisor's role is limited to recommendations and review: he ",
                  "writes no code, runs no step and handles no raw data. Matresa, as data ",
                  "controller, decides what counts as personal information, what level of risk ",
                  "is acceptable, and when data may be released."),
                uiOutput(ns("roles_cards"))
              )
            ),

            fluidRow(
              box(title = "Feedback on the work so far", status = "warning",
                  solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("The main open point is the order of work, not the method. "),
                  "Good progress has been made on the design. Green items are settled; amber ",
                  "need a change of sequence; red are open gaps."),
                uiOutput(ns("feedback_list"))
              ),
              box(title = "Objectives, and how each is measured", status = "primary",
                  solidHeader = TRUE, width = 5,
                concept_note(
                  tags$strong("What the redaction exists to do. "),
                  "Make free text safe to reuse for research and for keeping deactivated ",
                  "accounts, without exposing the women and babies it describes. It also makes ",
                  "diary and Second Ear text usable as predictors for the perinatal mental ",
                  "health model."),
                uiOutput(ns("objectives_table"))
              )
            ),

            fluidRow(
              box(title = "The seven-step route", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Each step catches what the one before cannot. "),
                  "The model returns a list of what it found and its type; code makes the ",
                  "replacement. So the model never rewrites the text, and every removal can be ",
                  "checked afterwards."),
                uiOutput(ns("route_steps")),
                p(style = "font-size:11.5px; color:#2E6F66; margin-top:10px;",
                  icon("lock"), " Steps 1 to 7 run in Matresa's AWS account, London region ",
                  "(eu-west-2). Only released output from step 7 leaves it."),
                br(),
                uiOutput(ns("settings_table"))
              )
            ),

            fluidRow(
              box(title = "The route, as a story", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Optional. "),
                  "The diagram below is the same seven-step route as a correct static picture. ",
                  "Click it to watch a diary entry travel the whole route, then what happens ",
                  "when every record waits on one model call. Speed is on the slider."),
                story_player_ui(story_get("redaction_route"), height = 300, compact = TRUE)
              )
            ),

            fluidRow(
              box(title = "How this links to the prediction work", status = "primary",
                  solidHeader = TRUE, width = 12,
                uiOutput(ns("link_panel"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          # 2 — ROUTE PLAN (GANTT)
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("calendar-days"), " Route Plan"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "JANUARY TO MARCH 2027"),
              tags$h3("Each step starts only when the one before it is done"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "Dates are proposals and need agreeing with the owners. The step most likely to ",
                "slip is the controller decisions: without them, testing on fictitious data can ",
                "continue, but live text cannot be used. No data is released before written ",
                "sign-off at the end of January.")
            ),

            fluidRow(
              box(title = "Redaction route plan", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Reading the chart: "),
                  "colour is the stream of work, not priority. The dotted lines are the two ",
                  "dates that govern everything: the controller decisions on 16 January and the ",
                  "release week beginning 26 January. Hover a bar for its owner and duration."),
                plotly::plotlyOutput(ns("gantt_redaction"), height = "380px"),
                uiOutput(ns("gantt_legend_note"))
              )
            ),

            fluidRow(
              box(title = "The same plan, step by step", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("The 'done when' column is the point. "),
                  "Each step has a test that says whether it finished, rather than a date that ",
                  "says it should have."),
                uiOutput(ns("schedule_table"))
              )
            ),

            fluidRow(
              box(title = "Wider programme, same calendar", status = "warning",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("What this shows: "),
                  "the ten programme workstreams on the same January calendar, so the redaction ",
                  "route can be read against the enrolment blockers it sits beside. Red bars are ",
                  "the four blockers on the critical path to enrolment; purple is this redaction ",
                  "programme. Dates are anchored on the redaction plan and are proposals."),
                plotly::plotlyOutput(ns("gantt_programme"), height = "420px")
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          # 3 — ISSUES & RISKS
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("triangle-exclamation"), " Issues & Risks"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "BEFORE RELEASE"),
              tags$h3("Twelve issues, four of which block live text"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "The first four must be closed before any live text is processed. The rest can ",
                "be closed in parallel with testing.")
            ),

            fluidRow(
              column(12, uiOutput(ns("issue_tiles")))
            ),

            fluidRow(
              box(title = "Issues to solve", status = "danger", solidHeader = TRUE, width = 8,
                concept_note(
                  tags$strong("Read the owner column. "),
                  "Seven of the twelve are Matresa's or need a Matresa decision. That is the ",
                  "reason R1, decisions arriving late, is the highest-likelihood risk on the ",
                  "matrix."),
                uiOutput(ns("issues_table"))
              ),
              box(title = "When each is needed", status = "warning", solidHeader = TRUE, width = 4,
                concept_note(
                  tags$strong("What this shows: "),
                  "the issues grouped by the date they are needed. Four deadlines carry the ",
                  "whole load, and the 16 January bar is the one that decides whether live text ",
                  "can be touched at all."),
                plotly::plotlyOutput(ns("issue_deadlines"), height = "280px")
              )
            ),

            fluidRow(
              box(title = "Risk matrix", status = "danger", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("How to read it: "),
                  "likelihood up the side, impact along the bottom, exactly as plotted in the ",
                  "advisory paper. The shaded cells need action before release; the others need ",
                  "a named owner and a check during testing. Hover a label for the full risk."),
                plotly::plotlyOutput(ns("risk_matrix"), height = "340px"),
                uiOutput(ns("risk_key"))
              ),
              box(title = "Mitigation and owner", status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("Every risk has a named owner. "),
                  "A risk without one is a risk nobody is watching."),
                uiOutput(ns("risk_table"))
              )
            )
          ),

          # ════════════════════════════════════════════════════════════════
          # 4 — DISTRIBUTION OF WORK
          # ════════════════════════════════════════════════════════════════
          tabPanel(
            title = tagList(icon("users-gear"), " Distribution of Work"),
            br(),

            div(class = "slide-panel",
              span(class = "slide-pill", "WHO DOES WHAT"),
              tags$h3("Execution sits with the technical team; the advisor reviews"),
              p(style = "font-size:12.5px; color:rgba(34,64,62,0.8);",
                "R carries out the work, A is accountable for the decision, Rv reviews, ",
                "C is consulted, I is kept informed. The advisor reviews and advises only: he ",
                "writes no code, runs no step and handles no raw data.")
            ),

            fluidRow(
              box(title = "RACI grid", status = "primary", solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("What this shows: "),
                  "nine tasks against five parties. Read down a column to see one person's load; ",
                  "read across a row to see who is involved in one task. Hover a cell for the ",
                  "full wording."),
                plotly::plotlyOutput(ns("raci_grid"), height = "430px"),
                uiOutput(ns("raci_key"))
              )
            ),

            fluidRow(
              box(title = "Workload by person", status = "primary", solidHeader = TRUE, width = 7,
                concept_note(
                  tags$strong("What this shows: "),
                  "how many of the nine tasks each party holds, split by the kind of ",
                  "involvement. The shape is the check: delivery concentrated on Symran and ",
                  "Blueberry, decisions concentrated on Mari-Carmen, and the advisor appearing ",
                  "only as a reviewer or consultee."),
                plotly::plotlyOutput(ns("raci_load"), height = "300px")
              ),
              box(title = "Concentration check", status = "warning", solidHeader = TRUE, width = 5,
                uiOutput(ns("concentration_panel"))
              )
            ),

            fluidRow(
              box(title = "Keeping the CEO informed", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("Three commitments. "),
                  "A routine note, an exception route, and one signature."),
                uiOutput(ns("reporting_panel"))
              )
            )
          )
        )
      )
    ),

    reference_panel_ui(c("nice2020", "collins2016"))
  )
}
