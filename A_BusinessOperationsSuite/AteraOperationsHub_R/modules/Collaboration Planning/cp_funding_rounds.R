# modules/Collaboration Planning/cp_funding_rounds.R
# ---- module ----------------------------------------------
# id:           cp_funding_rounds
# name:         Metered funding
# icon:         coins
# description:  Release time and money in small rounds, each asking for evidence before the next
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Metered funding" screen (R/collab_planning05/modules/funding_rounds.R), on the shared cp_ tables (R/suite_cp5.R).
cp_funding_rounds_ui <- function(id) cp5_ui("funding_rounds", id)
cp_funding_rounds_server <- function(id, api_manager) cp5_server("funding_rounds", id, api_manager)
