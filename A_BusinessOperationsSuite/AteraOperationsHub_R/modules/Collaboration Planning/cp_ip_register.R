# modules/Collaboration Planning/cp_ip_register.R
# ---- module ----------------------------------------------
# id:           cp_ip_register
# name:         IP register
# icon:         scale-balanced
# description:  Background IP each partner brings and foreground IP each project creates, with owner and licence terms
# packages:     shiny, DT
# -----------------------------------------------------------
# 1.4.76: CollaborationPlanning's "IP register" screen (R/collab_planning05/modules/ip_register.R), on the shared cp_ tables (R/suite_cp5.R).
cp_ip_register_ui <- function(id) cp5_ui("ip_register", id)
cp_ip_register_server <- function(id, api_manager) cp5_server("ip_register", id, api_manager)
