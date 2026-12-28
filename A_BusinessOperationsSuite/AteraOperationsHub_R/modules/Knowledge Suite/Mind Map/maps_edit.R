# modules/Knowledge Suite/Mind Map/maps_edit.R
# 1.4.24: one tab with a drop-down over the tested tabs (R/bns/utils_common.R maps_wrap_ui / maps_wrap_server)
maps_edit_ui <- function(id) maps_wrap_ui(id, "What to edit: *", hub_q_choices(MAPS_EDIT_KINDS, "maps_"))
maps_edit_server <- function(id, api_manager) maps_wrap_server(id, MAPS_EDIT_KINDS)
