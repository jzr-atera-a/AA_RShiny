# modules/Knowledge Suite/Mind Map/maps_generate.R
# 1.4.24: one tab with a drop-down over the tested tabs (R/bns/utils_common.R maps_wrap_ui / maps_wrap_server)
maps_generate_ui <- function(id) maps_wrap_ui(id, "What to generate: *", hub_q_choices(MAPS_GENERATE_KINDS, "maps_"))
maps_generate_server <- function(id, api_manager) maps_wrap_server(id, MAPS_GENERATE_KINDS)
