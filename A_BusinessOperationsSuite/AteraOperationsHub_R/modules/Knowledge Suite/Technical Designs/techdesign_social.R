# modules/Knowledge Suite/Technical Designs/techdesign_social.R
# ---- module --------------------------------------------------------------------------------------
# id:           techdesign_social
# name:         Select, Generate and Visualise (Social Dynamics)
# icon:         magic
# description:  1.4.46: the Influencing, Romantic, Business, Investors and Collaborators tabs in one tab: Design Group, then Algorithm
# packages:     shiny
# api_optional: claude, bigquery
# --------------------------------------------------------------------------------------------------
techdesign_social_ui <- function(id) td_wrap_ui(id, TD_SOCIAL_KINDS)
techdesign_social_server <- function(id, api_manager) maps_wrap_server(id, TD_SOCIAL_KINDS)
