# modules/Collaboration Planning/cp_programme_bulk_import.R
# ---- module ----------------------------------------------
# id:           cp_programme_bulk_import
# name:         Bulk import
# icon:         paste
# description:  Paste many programmes in the bracket-tag text format, preview, and save
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "Bulk import" screen (R/collab_planning05/modules/programme_bulk_import.R), on the shared cp_ tables (R/suite_cp5.R).
cp_programme_bulk_import_ui <- function(id) cp5_ui("programme_bulk_import", id)
cp_programme_bulk_import_server <- function(id, api_manager) cp5_server("programme_bulk_import", id, api_manager)
