# modules/Knowledge Suite/Technical Designs/techdesign_arch.R
# ---- module --------------------------------------------------------------------------------------
# id:           techdesign_arch
# name:         Select, Generate and Visualise (Architectures & Patterns)
# icon:         magic
# description:  1.4.46: the ML / GenAI, Data Processing and Software Patterns tabs in one tab: Design Group, then Design
# packages:     shiny
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------
# The three tested tabs keep their ids, inputs and server code; this tab shows the one chosen in Design Group
# (R/bns/utils_techdesign_module.R td_wrap_ui; maps_wrap_server starts them).
techdesign_arch_ui <- function(id) td_wrap_ui(id, TD_ARCH_KINDS)
techdesign_arch_server <- function(id, api_manager) maps_wrap_server(id, TD_ARCH_KINDS)
