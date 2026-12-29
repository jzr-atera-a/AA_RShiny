# modules/Collaboration Planning/cp_programme_charts.R
# ---- module ----------------------------------------------
# id:           cp_programme_charts
# name:         Charts and calendar
# icon:         chart-column
# description:  Counters, programmes by category, closing dates on a timeline, and a calendar download
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Charts and calendar" screen (R/collab_planning05/modules/programme_charts.R), on the shared cp_ tables (R/suite_cp5.R).
cp_programme_charts_ui <- function(id) cp5_ui("programme_charts", id)
cp_programme_charts_server <- function(id, api_manager) cp5_server("programme_charts", id, api_manager)
