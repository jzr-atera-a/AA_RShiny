# modules/Collaboration Planning/cp_meet_by_exception.R
# ---- module ----------------------------------------------
# id:           cp_meet_by_exception
# name:         Meet by exception
# icon:         calendar-check
# description:  An agenda built only from what needs people together: objections, blocked work, missed milestones
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Meet by exception" screen (R/collab_planning05/modules/meet_by_exception.R), on the shared cp_ tables (R/suite_cp5.R).
cp_meet_by_exception_ui <- function(id) cp5_ui("meet_by_exception", id)
cp_meet_by_exception_server <- function(id, api_manager) cp5_server("meet_by_exception", id, api_manager)
