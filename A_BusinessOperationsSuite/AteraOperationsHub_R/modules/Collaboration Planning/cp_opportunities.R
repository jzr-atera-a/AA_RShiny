# modules/Collaboration Planning/cp_opportunities.R
# ---- module ----------------------------------------------
# id:           cp_opportunities
# name:         Opportunities
# icon:         layer-group
# description:  Every opportunity of every type: add, edit, label sensitivity, and move through stage gates
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Opportunities" screen (R/collab_planning05/modules/opportunities.R), on the shared cp_ tables (R/suite_cp5.R).
cp_opportunities_ui <- function(id) cp5_ui("opportunities", id)
cp_opportunities_server <- function(id, api_manager) cp5_server("opportunities", id, api_manager)
