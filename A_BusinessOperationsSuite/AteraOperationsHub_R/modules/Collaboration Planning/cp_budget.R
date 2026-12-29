# modules/Collaboration Planning/cp_budget.R
# ---- module ----------------------------------------------
# id:           cp_budget
# name:         Budget by partner
# icon:         sterling-sign
# description:  Costs by partner and category, the grant each partner claims, and checks against the programme's limits
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Budget by partner" screen (R/collab_planning05/modules/budget.R), on the shared cp_ tables (R/suite_cp5.R).
cp_budget_ui <- function(id) cp5_ui("budget", id)
cp_budget_server <- function(id, api_manager) cp5_server("budget", id, api_manager)
