# modules/Collaboration Planning/cp_programmes_browse.R
# ---- module ----------------------------------------------
# id:           cp_programmes_browse
# name:         Programmes
# icon:         table
# description:  Browse funding programmes (or every opportunity), move one through a stage gate, download, or add a CSV
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Programmes" screen (R/collab_planning05/modules/programmes_browse.R), on the shared cp_ tables (R/suite_cp5.R).
cp_programmes_browse_ui <- function(id) cp5_ui("programmes_browse", id)
cp_programmes_browse_server <- function(id, api_manager) cp5_server("programmes_browse", id, api_manager)
