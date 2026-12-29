# modules/Collaboration Planning/cp_portfolio_map.R
# ---- module ----------------------------------------------
# id:           cp_portfolio_map
# name:         Portfolio map
# icon:         chart-area
# description:  Opportunities placed by expected value against evidence, split into explore and exploit
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Portfolio map" screen (R/collab_planning05/modules/portfolio_map.R), on the shared cp_ tables (R/suite_cp5.R).
cp_portfolio_map_ui <- function(id) cp5_ui("portfolio_map", id)
cp_portfolio_map_server <- function(id, api_manager) cp5_server("portfolio_map", id, api_manager)
