# modules/install.R -- M4 > Install
# One-day install at the range (M4: installed and alerting within one day):
# a start/stop timer and the install checklist.

install_ui <- function(id) {
  ns <- NS(id)
  tagList(section_box("Install timer", icon_name = "stopwatch", uiOutput(ns("timer")),
            actionButton(ns("start"), "Start install", class = "btn-primary", icon = icon("play")),
            actionButton(ns("stop"), "Installed and alerting", class = "btn-success", icon = icon("flag-checkered")),
            actionButton(ns("reset"), "Reset")),
          section_box("Install rehearsal, step by step", icon_name = "list-ol", uiOutput(ns("inote")), DTOutput(ns("isteps")),
            actionButton(ns("isim"), "Fill with a simulated rehearsal", icon = icon("magic")), actionButton(ns("iclear"), "Clear the rehearsal")),
          checklist_panel_ui(ns, "Install checklist"))
}

install_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    checklist_panel_server(input, output, session, am, "install", "Install checklist")
    rec <- reactiveVal(store_read("install", list()))
    save <- function(x) { store_write("install", x); rec(x) }
    observeEvent(input$start, save(list(start = as.numeric(Sys.time()))))
    observeEvent(input$stop, { r <- rec(); if (!is.null(r$start)) { r$end <- as.numeric(Sys.time()); save(r) } })
    observeEvent(input$reset, save(list()))
    observeEvent(input$isim, { st <- sim_install(); t0 <- as.numeric(as.POSIXct("2027-01-27 08:30:00"))
      save(list(start = t0, end = t0 + 60 * sum(st$`Actual (min)`), steps = st, source = SIM_SOURCE)); audit_log("install_sim", sprintf("%.1f h", sum(st$`Actual (min)`) / 60), "simulated") })
    observeEvent(input$iclear, { r <- rec(); r$steps <- NULL; if (identical(r$source, SIM_SOURCE)) r <- list(); save(r) })
    output$inote <- renderUI(hw_note("hw_install", live = !is.null(rec()$start) && !identical(rec()$source, SIM_SOURCE)))
    output$isteps <- renderDT({ s <- rec()$steps; req(s); datatable(as.data.frame(s), rownames = FALSE, options = list(dom = "t", pageLength = 20)) })
    output$timer <- renderUI({
      invalidateLater(1000); r <- rec()
      if (is.null(r$start)) return(p("Not started. Target: installed and alerting within one working day (", fmt_n(as.numeric(am$plan$config$install_hours)), " hours planned)."))
      end <- r$end %||% as.numeric(Sys.time()); h <- (end - r$start) / 3600
      kpi_row(kpi_card("Elapsed", sprintf("%d h %02d min", floor(h), round((h %% 1) * 60)), if (is.null(r$end)) "running" else "finished", "clock",
                       if (h <= as.numeric(am$plan$config$install_hours)) "ok" else "warn"),
              kpi_card("Started", fmt_time(r$start, "%d %b %H:%M"), NULL, "play"))
    })
  })
}
