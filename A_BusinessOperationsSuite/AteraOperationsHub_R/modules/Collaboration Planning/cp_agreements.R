# modules/Collaboration Planning/cp_agreements.R
# ---- module ----------------------------------------------
# id:           cp_agreements
# name:         Agreements
# icon:         file-signature
# description:  NDAs, heads of terms, collaboration and consortium agreements, licences: status and dates
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Agreements" screen (R/collab_planning05/modules/agreements.R), on the shared cp_ tables (R/suite_cp5.R).
cp_agreements_ui <- function(id) cp5_ui("agreements", id)
cp_agreements_server <- function(id, api_manager) cp5_server("agreements", id, api_manager)
