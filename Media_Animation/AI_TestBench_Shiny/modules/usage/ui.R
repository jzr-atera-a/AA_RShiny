# modules/usage/ui.R - usage and spend

usage_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("Usage & spend",
      "Every call this session: what it cost (estimated from Settings), how long it took and whether it worked. Check your provider dashboards for the real bill.",
      kicker = "OPERATE \u00B7 LEDGER", icon_name = "chart-line",
      pills = tagList(tb_pill("Live charts", "chart-area"), tb_pill("CSV export", "file-csv"))),
    uiOutput(ns("kpis")),
    fluidRow(class = "tb-row",
      column(6, tb_card("Cumulative spend", icon_name = "chart-area", plotlyOutput(ns("spend_time"), height = "260px"))),
      column(6, tb_card("Spend by model", icon_name = "chart-bar", plotlyOutput(ns("spend_model"), height = "260px")))),
    fluidRow(class = "tb-row",
      column(6, tb_card("Latency per call", icon_name = "stopwatch", plotlyOutput(ns("latency"), height = "260px"))),
      column(6, tb_card("Calls by type and outcome", icon_name = "circle-check", plotlyOutput(ns("calls_kind"), height = "260px")))),
    tb_card("Ledger", icon_name = "table-list",
      tools = tagList(tb_dl(ns("csv"), "CSV"), tb_btn(ns("clear"), "Clear", "broom", "danger")),
      DTOutput(ns("table"))))
}
