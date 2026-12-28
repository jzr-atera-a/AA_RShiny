# modules/Knowledge Suite/Mind Map/maps_view.R
# 1.4.26: one View tab - mind map tree view, D3 network graph or Cytoscape network graph (R/bns/utils_common.R)
maps_view_ui <- function(id) maps_wrap_ui(id, "Show as: *", hub_q_choices(MAPS_VIEW_KINDS, "maps_"), MAPS_VIEW_NOTE)
maps_view_server <- function(id, api_manager) maps_wrap_server(id, MAPS_VIEW_KINDS)
