# modules/whats_new.R
whats_new_ui <- function(id) whats_new_ui_notes()
whats_new_server <- function(id, api_manager = NULL) moduleServer(id, function(input, output, session) NULL)
