# modules/Contract Objectives/data_exchanges/ui.R
# Schedule 3: the 20 dated exchanges, the Final Report countdown and the exchange rules.

data_exchanges_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("exchange-alt", "Data exchanges",
      "Twenty dated handovers between Digital2win and Atera, each with a check the receiver runs within one working day. The same schedule sits in both partners' agreements."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", CONTRACT_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("project-diagram"), " Exchange map"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHO SENDS WHAT, WHEN"),
            tags$h3("Atera sends 11 items and receives 9; most handovers cluster around the two gates"),
            uiOutput(ns("kpis")),
            plotly::plotlyOutput(ns("swim"), height = "420px"),
            plotly::plotlyOutput(ns("week"), height = "230px"),
            concept_note("Each arrow runs from sender to receiver on its due date; dashed rings mark items that repeat weekly or daily in Phase 2. The receiver checks within one working day; the sender fixes within two. If one partner is late, the other's dependent dates move day for day (clause 4.5).")
          )),
        tabPanel(title = tagList(icon("table"), " Register"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SCHEDULE 3"),
            fluidRow(column(4, radioButtons(ns("who"), "Show", c("All", "Atera sends", "Atera receives"), inline = TRUE))),
            DT::DTOutput(ns("reg"))
          )),
        tabPanel(title = tagList(icon("hourglass-half"), " Final Report countdown"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "LAST WEEK OF THE PILOT"),
            tags$h3("Seven days from outline to Final Report"),
            plotly::plotlyOutput(ns("countdown"), height = "300px"),
            DT::DTOutput(ns("cd_table"))
          )),
        tabPanel(title = tagList(icon("clipboard-list"), " Rules"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "RULES FOR EVERY EXCHANGE"),
            fluidRow(
              column(6, div(class = "mint-card", tags$h5(icon("folder-open"), " Handling"), tags$ul(style = "font-size:12.5px;",
                tags$li("Only in the shared project workspace inside the Client's chosen environment; no email or personal storage for Site data"),
                tags$li("CSV, Parquet or the Platform interface; Historian tag names, stated units, time stamps with time zone"),
                tags$li("Every file labelled with exchange number, date, version and author; simulated data always marked"),
                tags$li("Nothing overwritten: a correction is a new version with one line on what changed")))),
              column(6, div(class = "mint-card", tags$h5(icon("comments"), " Cadence"), tags$ul(style = "font-size:12.5px;",
                tags$li("30-minute technical call every Tuesday in Phase 1; Tuesday and Thursday in Phase 2"),
                tags$li("Weekly call with the Supplier on progress, late items and progress to 1% and 5%"),
                tags$li("Joint review two working days before each gate"),
                tags$li("A changed tag, meter, calibration or formula is reported the same working day"))))),
            br(),
            div(class = "concept-note", "Joseph works directly with Michael Setton on technical questions, without routing them through the Supplier (clause 4.1). Technical disagreements of more than two working days go to the Supplier, after hearing the modelling lead; no one changes a measured figure (clause 4.7).")
          )),
        tabPanel(title = tagList(icon("film"), " Story"), br(),
          story_panel("story_exchanges", STORIES$exchanges, "Animated: the data exchanges that keep both partners in step")),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("agreement_d2", "d2w2026", "cesmii2026")))
      )))
  )
}
