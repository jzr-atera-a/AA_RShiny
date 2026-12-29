# modules/Collaboration Planning/cp_work_packages.R
# ---- module ----------------------------------------------
# id:           cp_work_packages
# name:         Work packages
# icon:         diagram-project
# description:  Work packages and tasks with dates, owners and partners, shown as a Gantt chart; start from a template
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Work packages" screen (R/collab_planning05/modules/work_packages.R), on the shared cp_ tables (R/suite_cp5.R).
cp_work_packages_ui <- function(id) cp5_ui("work_packages", id)
cp_work_packages_server <- function(id, api_manager) cp5_server("work_packages", id, api_manager)
