# modules/Collaboration Planning/cp_eligibility_check.R
# ---- module ----------------------------------------------
# id:           cp_eligibility_check
# name:         Eligibility check
# icon:         clipboard-check
# description:  Each condition of a programme marked met, unclear or not met, with evidence; Claude can suggest
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Eligibility check" screen (R/collab_planning05/modules/eligibility_check.R), on the shared cp_ tables (R/suite_cp5.R).
cp_eligibility_check_ui <- function(id) cp5_ui("eligibility_check", id)
cp_eligibility_check_server <- function(id, api_manager) cp5_server("eligibility_check", id, api_manager)
