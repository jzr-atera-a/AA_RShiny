# modules/Collaboration Planning/cp_outcomes.R
# ---- module ----------------------------------------------
# id:           cp_outcomes
# name:         Outcomes
# icon:         trophy
# description:  The result of each bid or project, the score and feedback, and lessons for next time
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Outcomes" screen (R/collab_planning05/modules/outcomes.R), on the shared cp_ tables (R/suite_cp5.R).
cp_outcomes_ui <- function(id) cp5_ui("outcomes", id)
cp_outcomes_server <- function(id, api_manager) cp5_server("outcomes", id, api_manager)
