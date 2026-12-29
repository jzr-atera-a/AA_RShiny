# modules/Collaboration Planning/cp_programme_search.R
# ---- module ----------------------------------------------
# id:           cp_programme_search
# name:         Live search
# icon:         magnifying-glass
# description:  Claude searches the live web for funding programmes and returns them with source links
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Live search" screen (R/collab_planning05/modules/programme_search.R), on the shared cp_ tables (R/suite_cp5.R).
cp_programme_search_ui <- function(id) cp5_ui("programme_search", id)
cp_programme_search_server <- function(id, api_manager) cp5_server("programme_search", id, api_manager)
