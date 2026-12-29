# modules/Collaboration Planning/cp_decisions.R
# ---- module ----------------------------------------------
# id:           cp_decisions
# name:         Decisions
# icon:         scale-balanced
# description:  Written decisions with a Driver and Approver: options, views in your own time, then a recorded outcome
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Decisions" screen (R/collab_planning05/modules/decisions.R), on the shared cp_ tables (R/suite_cp5.R).
cp_decisions_ui <- function(id) cp5_ui("decisions", id)
cp_decisions_server <- function(id, api_manager) cp5_server("decisions", id, api_manager)
