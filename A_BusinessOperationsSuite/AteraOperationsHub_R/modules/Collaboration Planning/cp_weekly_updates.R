# modules/Collaboration Planning/cp_weekly_updates.R
# ---- module ----------------------------------------------
# id:           cp_weekly_updates
# name:         Weekly updates
# icon:         calendar-week
# description:  Each person's done, next, blockers and thanks for a project, once a week; blockers go on the meeting agenda
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Weekly updates" screen (R/collab_planning05/modules/weekly_updates.R), on the shared cp_ tables (R/suite_cp5.R).
cp_weekly_updates_ui <- function(id) cp5_ui("weekly_updates", id)
cp_weekly_updates_server <- function(id, api_manager) cp5_server("weekly_updates", id, api_manager)
