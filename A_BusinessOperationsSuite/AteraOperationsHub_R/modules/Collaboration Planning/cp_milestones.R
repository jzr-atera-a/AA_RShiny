# modules/Collaboration Planning/cp_milestones.R
# ---- module ----------------------------------------------
# id:           cp_milestones
# name:         Milestones and claims
# icon:         flag-checkered
# description:  Project milestones and grant claim dates with status; a missed one opens a decision
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Milestones and claims" screen (R/collab_planning05/modules/milestones.R), on the shared cp_ tables (R/suite_cp5.R).
cp_milestones_ui <- function(id) cp5_ui("milestones", id)
cp_milestones_server <- function(id, api_manager) cp5_server("milestones", id, api_manager)
