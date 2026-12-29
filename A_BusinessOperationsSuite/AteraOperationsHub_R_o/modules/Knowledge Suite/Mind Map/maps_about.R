# modules/Knowledge Suite/Mind Map/maps_about.R
# 1.4.24: one tab with a drop-down over the tested tabs (R/bns/utils_common.R maps_wrap_ui / maps_wrap_server)
maps_about_ui <- function(id) maps_wrap_ui(id, "About: *", MAPS_ABOUT_KINDS)
maps_about_server <- function(id, api_manager) maps_wrap_server(id, MAPS_ABOUT_KINDS)
