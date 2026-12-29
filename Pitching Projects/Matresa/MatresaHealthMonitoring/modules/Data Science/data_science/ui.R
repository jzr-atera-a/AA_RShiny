# modules/Data Science/data_science/ui.R
# Eight subtabs: the handover, D1 to D4 one tab each, the issue register,
# what it changes for us, and Sources last.
#
# Everything on the first seven tabs is taken from the delivered documents.
# The "What it changes" tab is Atera's own advice and says so.

data_science_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(column(12,
      div(class = "book-header",
        tags$h2(icon("microscope"), " Data Science"),
        tags$p(class = "author",
          "Caroline Tamen's four deliverables, final_v1.1, handed over on 23 December 2026, ",
          "with the D1 workbook. The rest of this app runs on a simulated cohort; this module ",
          "does not. Every figure, date, owner and issue here is taken from the documents as ",
          "written, and the issue register is generated from the workbook so it cannot drift. ",
          "The last tab but one is our own reading of what it all changes, and is labelled as ours.")
      )
    )),

    fluidRow(column(12, div(class = "status-strip", uiOutput(ns("headline"))))),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
        tabsetPanel(id = ns("ds_tabs"),

          # ====================================================== HANDOVER
          tabPanel(
            title = tagList(icon("inbox"), " Handover"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "THE HANDOVER"),
              tags$h3(textOutput(ns("handover_headline"), inline = TRUE)),
              p(style = "font-size:12.5px;",
                "Four deliverables, built on one extract of 23 accounts taken on 15 October 2026. ",
                "Twelve of those accounts are real beta users; the other eleven are internal test ",
                "accounts holding invented data. Caroline is explicit that with twelve people these ",
                "are patterns to act on, not rates to report."),
              uiOutput(ns("handover_badge"))
            ),

            fluidRow(column(12, app_flow_block("handover", ns("flow_handover"), title = "How the four deliverables build on each other", compact = TRUE, col = "#224B4D"))),

            fluidRow(column(12, uiOutput(ns("kpis")))),

            fluidRow(
              column(12,
                box(title = tagList(icon("list-check"), " The four deliverables"),
                    status = "primary", solidHeader = TRUE, width = 12,
                  uiOutput(ns("deliverables"))))
            ),

            fluidRow(
              column(7,
                box(title = tagList(icon("circle-question"),
                                    " Four points to settle before building a model"),
                    status = "warning", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d1_questions")))),
              column(5,
                box(title = tagList(icon("timeline"), " Where the extract came from"),
                    status = "info", solidHeader = TRUE, width = 12,
                  uiOutput(ns("provenance"))))
            ),

            concept_note(
              "Caroline's remit stopped at feasibility. Building or validating a model was ",
              "outside the engagement, and the consultancy agreement treats a conclusion that ",
              "the data cannot yet support modelling as a valid outcome.")
          ),

          # ====================================================== D1
          tabPanel(
            title = tagList(icon("database"), " D1 Data"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "D1 \u00B7 DATA COLLECTION"),
              tags$h3("The extract arrived as agreed, and still cannot support a model"),
              p(style = "font-size:12.5px;",
                "Fields match the request, IDs are pseudonymised and consistent, and no identifiers ",
                "were found. What stops the work is what the app captures, how many people use it, ",
                "and an export rule that drops about half the detail rows on the floor.")
            ),

            fluidRow(column(12, app_flow_block("d1_review", ns("flow_d1"), title = "How the extract was checked (six notebooks), and what came out", col = "#224B4D",
              note = "The same checks run live in Data & Processing \u203A Data Processing Lab."))),

            fluidRow(
              column(6,
                box(title = tagList(icon("circle-check"), " Passed"),
                    status = "success", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d1_passed")))),
              column(6,
                box(title = tagList(icon("circle-xmark"), " Missing or empty"),
                    status = "danger", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d1_missing"))))
            ),

            fluidRow(
              column(7,
                box(title = tagList(icon("link-slash"),
                                    " Detail rows that cannot reach a person"),
                    status = "danger", solidHeader = TRUE, width = 12,
                  plotlyOutput(ns("linkage_plot"), height = "260px"),
                  uiOutput(ns("linkage_note")))),
              column(5,
                box(title = tagList(icon("user-clock"), " How the beta users behaved"),
                    status = "warning", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d1_behaviour"))))
            ),

            fluidRow(column(12,
              box(title = tagList(icon("ban"), " Fields that are empty or hold 'not entered' codes"),
                  status = "warning", solidHeader = TRUE, width = 12,
                uiOutput(ns("d1_empty"))))),

            fluidRow(column(12,
              box(title = tagList(icon("screwdriver-wrench"),
                                  " The seven high-priority fixes, and the open question"),
                  status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("d1_fixes"))))),

            concept_note(
              "Every one of these is fixable at source. Caroline's framing is that the limit is ",
              "the app and its user numbers, not the analysis code.")
          ),

          # ====================================================== D2
          tabPanel(
            title = tagList(icon("clipboard-question"), " D2 Gaps"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "D2 \u00B7 RESEARCH DATA GAPS"),
              tags$h3("None of the three conditions can be researched on today's data"),
              p(style = "font-size:12.5px;",
                "Condition by condition: what to collect, when, and at what cost to the user. ",
                "Perinatal mental health was selected on 22 October as the D3 use case. For ",
                "gestational diabetes and pre-eclampsia the app's value now is recording the ",
                "condition properly and supporting NHS care, not risk scores.")
            ),

            fluidRow(column(12,
              box(title = tagList(icon("layer-group"), " The three condition areas"),
                  status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("d2_areas"))))),

            fluidRow(column(12,
              box(title = tagList(icon("brain"),
                                  " Perinatal mental health: what exists against what is needed"),
                  status = "info", solidHeader = TRUE, width = 12,
                uiOutput(ns("d2_pmh"))))),

            fluidRow(column(12,
              box(title = tagList(icon("triangle-exclamation"),
                                  " Priority collection changes, with the burden each carries"),
                  status = "warning", solidHeader = TRUE, width = 12,
                uiOutput(ns("d2_priority"))))),

            fluidRow(column(12,
              box(title = tagList(icon("gauge-high"), " Risks to check in the next collection cycle"),
                  status = "danger", solidHeader = TRUE, width = 12,
                uiOutput(ns("d2_risks"))))),

            blocker_note(
              "Caroline puts one item before all the others: agree who reviews a positive ",
              "depression or anxiety screen, how quickly, and how an answer to EPDS question 10 ",
              "(self-harm) is escalated the same day. That has to exist before any new ",
              "assessment is added, not after.")
          ),

          # ====================================================== D3
          tabPanel(
            title = tagList(icon("chart-line"), " D3 Feasibility"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "D3 \u00B7 PREDICTION FEASIBILITY"),
              tags$h3(textOutput(ns("d3_headline"), inline = TRUE)),
              p(style = "font-size:12.5px;",
                "Feasible in principle with the questions the app already asks or could add, but ",
                "not with today's data. The prediction point is deliberately left open: it depends ",
                "on what Matresa will offer a woman who is flagged, and that decision has not been ",
                "made.")
            ),

            fluidRow(column(12, app_flow_block("prediction_pipeline", ns("flow_d3plan"), title = "D3's example plan, animated", col = "#276B55"))),
            fluidRow(column(12, app_flow_block("d3_ladder", ns("flow_d3"), title = "From idea to use: the validation ladder", col = "#276B55", compact = TRUE))),

            fluidRow(column(12,
              box(title = tagList(icon("table-list"),
                                  " The use case, and how far today's data support each element"),
                  status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("d3_usecase"))))),

            fluidRow(column(12,
              box(title = tagList(icon("clock"), " Six candidate prediction points"),
                  status = "info", solidHeader = TRUE, width = 12,
                p(style = "font-size:12px; margin-bottom:10px;",
                  "Earlier points give more time to act but less signal; later points predict ",
                  "better but leave less time, and the closer the point sits to the outcome the ",
                  "more the estimate becomes detection of symptoms already present."),
                uiOutput(ns("d3_points"))))),

            fluidRow(
              column(6,
                box(title = tagList(icon("ruler"), " Candidate outcome instruments"),
                    status = "warning", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d3_outcomes")))),
              column(6,
                box(title = tagList(icon("clipboard-check"), " Readiness of Matresa's data today"),
                    status = "danger", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d3_readiness"))))
            ),

            fluidRow(
              column(6,
                box(title = tagList(icon("users"), " How many women are needed"),
                    status = "primary", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d3_sample")),
                  plotlyOutput(ns("funnel_plot"), height = "240px"))),
              column(6,
                box(title = tagList(icon("flag"), " What a flag actually means"),
                    status = "warning", solidHeader = TRUE, width = 12,
                  uiOutput(ns("d3_flag")),
                  plotlyOutput(ns("flag_plot"), height = "220px")))
            ),

            fluidRow(column(12,
              box(title = tagList(icon("diagram-project"),
                                  " Model families compared, for data like Matresa's"),
                  status = "info", solidHeader = TRUE, width = 12,
                uiOutput(ns("d3_families")),
                concept_note(
                  "On structured inputs, machine learning has not consistently beaten penalised ",
                  "regression. A 2026 review of 13 studies found no algorithm class consistently ",
                  "better, and in the largest head-to-heads regression matched or beat it. Without ",
                  "a recorded mental-health history, every model fell to the level of chance.")))),

            blocker_note(
              "Only answers recorded before the prediction point may be used. Because check-ins, ",
              "questionnaires and wearable data are not yet linked to a pregnancy, that rule ",
              "cannot be enforced on today's data at all.")
          ),

          # ====================================================== D4
          tabPanel(
            title = tagList(icon("handshake"), " D4 Routes"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "D4 \u00B7 EXTERNAL RESEARCH ROUTES"),
              tags$h3("Three UK routes to retain, and four datasets worth investigating"),
              p(style = "font-size:12.5px;",
                "None of the datasets is yet confirmed as suitable for validating a Matresa model, ",
                "and no outreach or access application has been made. Costs, access timelines and ",
                "whether the data may be used in a commercial product all remain open.")
            ),

            fluidRow(column(12, app_flow_block("d4_routes", ns("flow_d4"), title = "Routes and datasets at a glance", col = "#2E6F66"))),

            fluidRow(column(12,
              box(title = tagList(icon("building-columns"), " Three UK routes to retain"),
                  status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("d4_routes"))))),

            fluidRow(column(12,
              box(title = tagList(icon("table"), " Existing datasets worth investigating"),
                  status = "info", solidHeader = TRUE, width = 12,
                uiOutput(ns("d4_datasets"))))),

            fluidRow(column(12,
              box(title = tagList(icon("circle-minus"), " Reviewed but not shortlisted"),
                  status = "warning", solidHeader = TRUE, width = 12,
                uiOutput(ns("d4_excluded"))))),

            concept_note(
              "Build on the existing Warwick relationship first: Caroline's advice is to agree the ",
              "prediction question and outcome with Dr Agne Raneberg before approaching any ",
              "additional team.")
          ),

          # ====================================================== ISSUES
          tabPanel(
            title = tagList(icon("bug"), " Issue register"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "D1 WORKBOOK \u00B7 ISSUES TAB"),
              tags$h3(textOutput(ns("issues_headline"), inline = TRUE)),
              p(style = "font-size:12.5px;",
                "Generated from the workbook, so this table cannot drift from the source. Filter ",
                "by priority and owner; click a row to read what was found and what Caroline ",
                "recommends changing.")
            ),

            fluidRow(
              column(3, selectInput(ns("issue_priority"), "Priority:",
                                    choices = c("All", "High", "Medium", "Low"),
                                    selected = "All")),
              column(3, selectInput(ns("issue_owner"), "Owner:",
                                    choices = c("All", "Blueberry", "Matresa"),
                                    selected = "All")),
              column(6, div(style = "padding-top:25px;", uiOutput(ns("issue_counts"))))
            ),

            fluidRow(
              column(7,
                box(title = tagList(icon("list"), " Issues"), status = "primary",
                    solidHeader = TRUE, width = 12,
                  DT::dataTableOutput(ns("issues_table")))),
              column(5,
                box(title = tagList(icon("magnifying-glass"), " Selected issue"),
                    status = "info", solidHeader = TRUE, width = 12,
                  uiOutput(ns("issue_detail"))))
            ),

            fluidRow(column(12,
              box(title = tagList(icon("chart-simple"), " Where the work sits"),
                  status = "info", solidHeader = TRUE, width = 12,
                plotlyOutput(ns("issue_plot"), height = "250px"))))
          ),

          # ====================================================== IMPACT
          tabPanel(
            title = tagList(icon("arrows-split-up-and-left"), " What it changes"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "ATERA'S READING \u00B7 NOT CAROLINE'S FINDING"),
              tags$h3("Ten things the deliverables change in the plan"),
              p(style = "font-size:12.5px;",
                "This tab is our advice, not the data scientist's. Each row cites the deliverable ",
                "it rests on, so the two can be told apart, and names the part of this app it ",
                "affects."),
              sim_badge("advisory reading, not a delivered finding")
            ),

            fluidRow(column(12, uiOutput(ns("impact_cards")))),

            fluidRow(column(12,
              box(title = tagList(icon("route"), " The single structural point"),
                  status = "danger", solidHeader = TRUE, width = 12,
                blocker_note(
                  "The January redaction route is a free-text pipeline: its layers match names, ",
                  "GPs and places inside a person's own text. D1 section 3 says Extract 02 was ",
                  "structured fields only, with no free text, audio or transcripts. The voice ",
                  "material the pipeline was built for sits in D3 section 7 as a later research ",
                  "question."),
                p(style = "font-size:12.5px; margin-top:10px;",
                  "The honest version is that redaction and prediction are two independent tracks. ",
                  "What stays on the critical path is the governance half of the redaction work: ",
                  "consent, release agreements and column-dropping. What comes off it is the ",
                  "model-based redaction build, which should be re-justified on its own terms ",
                  "rather than as a prerequisite for modelling."))))
          ),

          # ====================================================== SOURCES
          tabPanel(
            title = tagList(icon("book"), " Sources"),
            br(),
            div(class = "slide-panel",
              span(class = "slide-pill", "SOURCES"),
              tags$h3("Where every figure on these tabs comes from"),
              p(style = "font-size:12.5px;",
                "The delivered documents first, then the literature Caroline cites for the ",
                "figures reproduced here. Harvard style.")
            ),

            fluidRow(column(12,
              box(title = tagList(icon("file-lines"), " Delivered documents"),
                  status = "primary", solidHeader = TRUE, width = 12,
                uiOutput(ns("src_documents"))))),

            fluidRow(column(12,
              box(title = tagList(icon("quote-left"), " Literature cited for the figures shown"),
                  status = "info", solidHeader = TRUE, width = 12,
                uiOutput(ns("src_literature"))))),

            fluidRow(column(12,
              box(title = tagList(icon("scale-balanced"), " Guidance referenced"),
                  status = "info", solidHeader = TRUE, width = 12,
                uiOutput(ns("src_guidance"))))),

            concept_note(
              "Caroline flags the limits of her own review: it is focused rather than systematic, ",
              "some figures rest on abstract-level reading, and studies differ in population, ",
              "outcome and design, so their results are not directly comparable.")
          )
        )
      )
    )
  )
}
