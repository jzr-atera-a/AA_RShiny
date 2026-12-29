# modules/Collaboration Planning/cp_organisations.R
# ---- module ----------------------------------------------
# id:           cp_organisations
# name:         Organisations
# icon:         building
# description:  Partner organisations with a simple health signal: last contact, documents owed, agreements, open bids
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Organisations" screen (R/collab_planning05/modules/organisations.R), on the shared cp_ tables (R/suite_cp5.R).
cp_organisations_ui <- function(id) cp5_ui("organisations", id)
cp_organisations_server <- function(id, api_manager) cp5_server("organisations", id, api_manager)
