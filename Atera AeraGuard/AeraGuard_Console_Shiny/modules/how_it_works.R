# modules/how_it_works.R -- Overview > How it works
# Every architecture diagram of the console in one place. Each is a still design (blocks and links); Animate plays
# its story (build, flows, drill-downs, problem and fix, result) at 0.25x to 2x, and can record a Wide or
# LinkedIn 4:5 video. The same diagrams sit under the tabs they explain.

how_it_works_ui <- function(id) {
  ns <- NS(id)
  ids <- story_ids()
  ds <- lapply(ids, story_load)
  ch <- setNames(ids, vapply(ds, function(d) d$title, ""))
  tagList(
    fluidRow(
      column(4, section_box("Diagrams", icon_name = "project-diagram",
        radioButtons(ns("pick"), NULL, ch, selected = "system"),
        uiOutput(ns("where")),
        downloadButton(ns("dl_text"), "Design text"),
        p(class = "help-block", style = "margin-top:8px;", "Each diagram is a design (blocks and links) and a story (scenes). The app checks the story against the design before playing it and lists anything it changed under the player."))),
      column(8, uiOutput(ns("box"))))
  )
}

how_it_works_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    d <- reactive(story_load(input$pick %||% "system"))
    output$box <- renderUI({ req(d()); story_box(session$ns("g"), d()$id, title = d()$title) })
    output$where <- renderUI({ req(d()); p(tags$b("Also under: "), d()$where) })
    output$dl_text <- downloadHandler(function() paste0("diagram_", input$pick %||% "system", ".txt"),
                                      function(file) writeLines(story_to_text(d()), file))
  })
}
