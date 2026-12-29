# modules/Collaboration Planning/cp_go_no_go.R
# ---- module ----------------------------------------------
# id:           cp_go_no_go
# name:         Go/no-go tree
# icon:         code-branch
# description:  Expected value of bidding against not bidding, from grant size, chance of winning and cost of the bid
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Go/no-go tree" screen (R/collab_planning05/modules/go_no_go.R), on the shared cp_ tables (R/suite_cp5.R).
cp_go_no_go_ui <- function(id) cp5_ui("go_no_go", id)
cp_go_no_go_server <- function(id, api_manager) cp5_server("go_no_go", id, api_manager)
