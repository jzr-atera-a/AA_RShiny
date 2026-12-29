# modules/Collaboration Planning/cp_partner_match.R
# ---- module ----------------------------------------------
# id:           cp_partner_match
# name:         Partner match
# icon:         people-arrows
# description:  People ranked by how their interests and past projects match an opportunity's areas and conditions
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Partner match" screen (R/collab_planning05/modules/partner_match.R), on the shared cp_ tables (R/suite_cp5.R).
cp_partner_match_ui <- function(id) cp5_ui("partner_match", id)
cp_partner_match_server <- function(id, api_manager) cp5_server("partner_match", id, api_manager)
