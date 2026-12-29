# modules/Collaboration Planning/cp_team_ranking.R
# ---- module ----------------------------------------------
# id:           cp_team_ranking
# name:         Team ranking
# icon:         ranking-star
# description:  Opportunities ranked by team fit, with stances, eligibility and closing date
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Team ranking" screen (R/collab_planning05/modules/team_ranking.R), on the shared cp_ tables (R/suite_cp5.R).
cp_team_ranking_ui <- function(id) cp5_ui("team_ranking", id)
cp_team_ranking_server <- function(id, api_manager) cp5_server("team_ranking", id, api_manager)
