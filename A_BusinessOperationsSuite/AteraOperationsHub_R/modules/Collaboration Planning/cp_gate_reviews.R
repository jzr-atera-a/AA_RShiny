# modules/Collaboration Planning/cp_gate_reviews.R
# ---- module ----------------------------------------------
# id:           cp_gate_reviews
# name:         Gate reviews
# icon:         door-open
# description:  Stage-gate requests waiting for an admin, with the checklist, and the history of decisions
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Gate reviews" screen (R/collab_planning05/modules/gate_reviews.R), on the shared cp_ tables (R/suite_cp5.R).
cp_gate_reviews_ui <- function(id) cp5_ui("gate_reviews", id)
cp_gate_reviews_server <- function(id, api_manager) cp5_server("gate_reviews", id, api_manager)
