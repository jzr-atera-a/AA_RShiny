# modules/Collaboration Planning/cp_decision_log.R
# ---- module ----------------------------------------------
# id:           cp_decision_log
# name:         Decision log
# icon:         book-open
# description:  Every recorded decision with its rationale and when to revisit it
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Decision log" screen (R/collab_planning05/modules/decision_log.R), on the shared cp_ tables (R/suite_cp5.R).
cp_decision_log_ui <- function(id) cp5_ui("decision_log", id)
cp_decision_log_server <- function(id, api_manager) cp5_server("decision_log", id, api_manager)
