# modules/Collaboration Planning/cp_risk_register.R
# ---- module ----------------------------------------------
# id:           cp_risk_register
# name:         Risk register
# icon:         triangle-exclamation
# description:  Risks with cause, effect, likelihood x impact score, owner and mitigation, highest first
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Risk register" screen (R/collab_planning05/modules/risk_register.R), on the shared cp_ tables (R/suite_cp5.R).
cp_risk_register_ui <- function(id) cp5_ui("risk_register", id)
cp_risk_register_server <- function(id, api_manager) cp5_server("risk_register", id, api_manager)
