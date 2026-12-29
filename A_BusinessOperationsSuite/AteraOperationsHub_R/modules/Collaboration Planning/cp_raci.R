# modules/Collaboration Planning/cp_raci.R
# ---- module ----------------------------------------------
# id:           cp_raci
# name:         RACI
# icon:         table-cells
# description:  Who is Responsible, Accountable, Consulted and Informed for each task; exactly one A per task
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "RACI" screen (R/collab_planning05/modules/raci.R), on the shared cp_ tables (R/suite_cp5.R).
cp_raci_ui <- function(id) cp5_ui("raci", id)
cp_raci_server <- function(id, api_manager) cp5_server("raci", id, api_manager)
