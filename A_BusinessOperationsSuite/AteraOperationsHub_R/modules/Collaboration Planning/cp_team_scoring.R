# modules/Collaboration Planning/cp_team_scoring.R
# ---- module ----------------------------------------------
# id:           cp_team_scoring
# name:         Team scoring
# icon:         star-half-stroke
# description:  Each person scores alignment, interest and capability (1 to 5) and picks a stance
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Team scoring" screen (R/collab_planning05/modules/team_scoring.R), on the shared cp_ tables (R/suite_cp5.R).
cp_team_scoring_ui <- function(id) cp5_ui("team_scoring", id)
cp_team_scoring_server <- function(id, api_manager) cp5_server("team_scoring", id, api_manager)
