# modules/Collaboration Planning/cp_win_rate.R
# ---- module ----------------------------------------------
# id:           cp_win_rate
# name:         Win rate
# icon:         chart-pie
# description:  Win rate by funder, category and theme; fit score of won against lost bids; lessons in one place
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Win rate" screen (R/collab_planning05/modules/win_rate.R), on the shared cp_ tables (R/suite_cp5.R).
cp_win_rate_ui <- function(id) cp5_ui("win_rate", id)
cp_win_rate_server <- function(id, api_manager) cp5_server("win_rate", id, api_manager)
