# modules/Project Overview/story_gallery/server.R

story_gallery_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    n <- 0
    output$player <- renderUI({
      req(input$story)
      n <<- n + 1
      td_story_ui(paste0("gal_", input$story, "_", n), STORIES[[input$story]], height = 520)
    })
  })
}
