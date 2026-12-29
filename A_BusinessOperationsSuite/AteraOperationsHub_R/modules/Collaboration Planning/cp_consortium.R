# modules/Collaboration Planning/cp_consortium.R
# ---- module ----------------------------------------------
# id:           cp_consortium
# name:         Consortium
# icon:         people-group
# description:  Who is in each bid, their role, status, budget share and documents still owed
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Consortium" screen (R/collab_planning05/modules/consortium.R), on the shared cp_ tables (R/suite_cp5.R).
cp_consortium_ui <- function(id) cp5_ui("consortium", id)
cp_consortium_server <- function(id, api_manager) cp5_server("consortium", id, api_manager)
