# modules/jobs/ui.R - background renders

jobs_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("Jobs",
      paste("Every render runs in its own background R process, so the studio never freezes and several shots render at",
            "once. Queued jobs start as slots free up. Cancelling stops the local process; a render the provider already",
            "started may still be billed."),
      kicker = "OPERATE", icon_name = "list-check",
      pills = tagList(tb_pill("Parallel renders", "layer-group"), tb_pill("Live progress", "signal"), tb_pill("Retries built in", "rotate"))),
    uiOutput(ns("kpis")),
    fluidRow(class = "tb-row",
      column(8, tb_card("Queue", icon_name = "list-check",
        tools = tagList(tb_btn(ns("cancel"), "Cancel selected", "ban", "danger"), tb_btn(ns("clear"), "Clear finished", "broom", "ghost")),
        DTOutput(ns("table")))),
      column(4, tb_card("Details", icon_name = "circle-info", uiOutput(ns("error_box"))))))
}
