# modules/Story Diagrams/story_diagrams/ui.R
# One tab per diagram, plus a tab explaining the rules the engine enforces.

story_diagrams_ui <- function(id) {
  ns <- NS(id)

  keys <- names(STORY_DESIGNS)

  tagList(
    fluidRow(column(12,
      div(class = "book-header",
        tags$h2(icon("circle-play"), " Story Diagrams"),
        tags$p(class = "author",
          "Every diagram here is a correct technical picture first and an animation second. ",
          "Nothing autoplays: click a diagram to play its story, and set the speed with the ",
          "slider. Packets travel only along links that exist, in their real direction, at one ",
          "constant speed, and colour always means link type.")
      )
    )),

    fluidRow(
      box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
        tabsetPanel(id = ns("sd_tabs"),

          tabPanel(title = tagList(icon("shield-halved"), " Redaction route"), br(),
            concept_note(
              tags$strong("Watch the model layer. ",
                          .noWS = c("after-begin", "before-end")),
              "The story shows a diary entry crossing all seven layers, then what happens when ",
              "every record waits on one model call. The fix is the finding from the Redaction ",
              "Lab: put the deterministic layers first and the model carries far less."),
            story_player_ui(story_get("redaction_route"), height = 300)),

          tabPanel(title = tagList(icon("brain"), " Intelligence layer"), br(),
            concept_note(
              tags$strong("Watch the fan-in. ", .noWS = c("after-begin", "before-end")),
              "Five signals converge on one longitudinal record, and only then split to the ",
              "outputs. The overload scene is the real gap: three of the five signals are not ",
              "collected yet, so the record cannot feed what depends on it."),
            story_player_ui(story_get("intelligence_layer"), height = 360)),

          tabPanel(title = tagList(icon("diagram-project"), " Prediction pipeline"), br(),
            concept_note(
              tags$strong("Watch the prediction time. ", .noWS = c("after-begin", "before-end")),
              "The flow stops at the cut-off on purpose: only measurements taken before it may ",
              "become predictors. The overload is the honest one, eighty women giving about ",
              "five outcome events."),
            story_player_ui(story_get("prediction_pipeline"), height = 320)),

          tabPanel(title = tagList(icon("users-gear"), " Programme flow"), br(),
            concept_note(
              tags$strong("Watch the loop. ", .noWS = c("after-begin", "before-end")),
              "The red feedback link is the step that does not happen today: the gap register ",
              "never becomes a change request, so the cycle runs once as a relay and stops."),
            story_player_ui(story_get("programme_flow"), height = 300)),

          tabPanel(title = tagList(icon("database"), " Data readiness"), br(),
            concept_note(
              tags$strong("Watch what leaves the flow. ", .noWS = c("after-begin", "before-end")),
              "Orphan rows branch off on an event link and never reach the analysis table. ",
              "That is the silent cohort shrinkage the extract profile found."),
            story_player_ui(story_get("data_readiness"), height = 300)),

          tabPanel(title = tagList(icon("book"), " How it works"), br(),
            fluidRow(
              box(title = "The three layers", status = "primary", solidHeader = TRUE, width = 6,
                uiOutput(ns("layers_panel"))),
              box(title = "The move vocabulary", status = "primary", solidHeader = TRUE, width = 6,
                concept_note(
                  tags$strong("Every motion maps to a move. ",
                              .noWS = c("after-begin", "before-end")),
                  "There is no decorative animation anywhere: if it moves, it is one of these ",
                  "eight, and it carries a caption saying why it matters."),
                uiOutput(ns("moves_table")))
            ),
            fluidRow(
              box(title = "Meaning rules the engine enforces", status = "warning",
                  solidHeader = TRUE, width = 12,
                uiOutput(ns("rules_panel")))
            ),
            fluidRow(
              box(title = "Validation applied to every storyboard", status = "primary",
                  solidHeader = TRUE, width = 12,
                concept_note(
                  tags$strong("The planner repairs rather than fails. ",
                              .noWS = c("after-begin", "before-end")),
                  "A bad storyboard never breaks the page. It is corrected, and every ",
                  "correction appears in the notes under that player."),
                uiOutput(ns("validation_panel")))
            )
          )
        )
      )
    )
  )
}
