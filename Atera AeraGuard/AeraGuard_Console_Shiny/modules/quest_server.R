# modules/quest_server.R -- Connections > Quest server
# The Quest 3 viewer is served by the phone (HTTPS, token, certificate pushed
# to the phone). The console links to it and prepares scenarios (M4 > Showcase).

quest_server_ui <- function(id) {
  ns <- NS(id)
  tagList(section_box("Phone's Quest server", icon_name = "vr-cardboard",
    textInput(ns("url"), "Address shown on the phone's Quest server tab", width = "100%"), actionButton(ns("save"), "Save"),
    uiOutput(ns("link")),
    data_note("On the Quest 3 browser, open the phone's address and enter the token shown on the phone. That viewer's token and certificate stay on the phone."),
    data_note("The console also has its own Quest viewer, with every map, the live picture, the test drone's path and dashboards: Meta Quest · 3D > Quest 3D.")))
}

quest_server_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    observe(updateTextInput(session, "url", value = am$cfg$quest_server_url))
    observeEvent(input$save, { c0 <- am$cfg; c0$quest_server_url <- trimws(input$url); am$cfg <- c0 })
    output$link <- renderUI(p(tags$a(href = am$cfg$quest_server_url, target = "_blank", icon("external-link-alt"), " Open the viewer")))
  })
}
