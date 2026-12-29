# modules/Collaboration Planning/cp_collaborators.R
# ---- module ----------------------------------------------
# id:           cp_collaborators
# name:         Collaborators
# icon:         address-book
# description:  People you work with or might: paste a signature or CV and Claude fills the fields; invite to sign in
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Collaborators" screen (R/collab_planning05/modules/collaborators.R), on the shared cp_ tables (R/suite_cp5.R).
cp_collaborators_ui <- function(id) cp5_ui("collaborators", id)
cp_collaborators_server <- function(id, api_manager) cp5_server("collaborators", id, api_manager)
