# modules/Knowledge Suite/Mind Map/maps_browse.R
# 1.4.24: one tab with a drop-down over the tested tabs (R/bns/utils_common.R maps_wrap_ui / maps_wrap_server)
maps_browse_ui <- function(id) maps_wrap_ui(id, "Browse: *", MAPS_BROWSE_KINDS)
maps_browse_server <- function(id, api_manager) maps_wrap_server(id, MAPS_BROWSE_KINDS)
