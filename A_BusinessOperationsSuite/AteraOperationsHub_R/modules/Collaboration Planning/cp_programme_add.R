# modules/Collaboration Planning/cp_programme_add.R
# ---- module ----------------------------------------------
# id:           cp_programme_add
# name:         Add entry
# icon:         plus
# description:  Add one funding programme by hand, with real dates and amounts
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Add entry" screen (R/collab_planning05/modules/programme_add.R), on the shared cp_ tables (R/suite_cp5.R).
cp_programme_add_ui <- function(id) cp5_ui("programme_add", id)
cp_programme_add_server <- function(id, api_manager) cp5_server("programme_add", id, api_manager)
