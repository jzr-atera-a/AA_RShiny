# modules/flight_plan.R -- M3 > Flight plan
# Self-verification flights: pattern, drone, pilot, planned time, weather,
# status and notes. The same patterns the phone flies on Tello / RoboMaster TT.

flight_plan_ui <- function(id) {
  ns <- NS(id)
  tagList(section_box("Patterns", icon_name = "route", DTOutput(ns("patterns"))),
    section_box("Planned flights", icon_name = "calendar-alt", DTOutput(ns("flights")),
      fluidRow(
        column(3, selectInput(ns("pattern"), "Pattern", setNames(FLIGHT_PATTERNS$id, FLIGHT_PATTERNS$name))),
        column(3, selectInput(ns("drone"), "Drone", choices = NULL)),
        column(2, textInput(ns("pilot"), "Pilot", "Nexus Nine")),
        column(2, dateInput(ns("date"), "Date", as.Date("2027-02-22"))),
        column(2, textInput(ns("time"), "Time", "10:00"))),
      textInput(ns("notes"), "Notes", width = "100%"),
      actionButton(ns("add"), "Add flight", class = "btn-primary", icon = icon("plus")),
      selectInput(ns("status"), NULL, c("planned", "flown", "cancelled", "weather"), width = "140px", selectize = FALSE),
      actionButton(ns("set_status"), "Set status of selected"), actionButton(ns("delete"), "Delete selected")))
}

flight_plan_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    observe({ ds <- Filter(function(d) isTRUE(d$included), am$plan$drones); updateSelectInput(session, "drone", choices = vapply(ds, `[[`, "", "name")) })
    output$patterns <- renderDT(datatable(FLIGHT_PATTERNS[, c("name", "description")], rownames = FALSE, colnames = c("Pattern", "What it flies"), options = list(dom = "t")))
    flights_df <- reactive({
      f <- am$flights; if (length(f) == 0) return(data.frame())
      data.frame(Flight = vapply(f, `[[`, "", "id"), Planned = vapply(f, `[[`, "", "planned"), Pattern = vapply(f, `[[`, "", "pattern"),
                 Drone = vapply(f, `[[`, "", "drone"), Pilot = vapply(f, `[[`, "", "pilot"), Status = vapply(f, `[[`, "", "status"),
                 Notes = vapply(f, function(x) x$notes %||% "", ""), stringsAsFactors = FALSE)
    })
    output$flights <- renderDT({ df <- flights_df(); req(nrow(df) > 0); datatable(df, rownames = FALSE, selection = "multiple", options = list(dom = "tp", pageLength = 20)) })
    observeEvent(input$add, {
      f <- am$flights
      f[[length(f) + 1]] <- list(id = sprintf("F%03d", length(f) + 1), planned = paste(format(input$date), input$time),
                                 pattern = FLIGHT_PATTERNS$name[FLIGHT_PATTERNS$id == input$pattern], drone = input$drone %||% "", pilot = input$pilot,
                                 status = "planned", notes = input$notes, weather = "")
      am$save_flights(f)
    })
    observeEvent(input$set_status, { f <- am$flights; for (i in input$flights_rows_selected) f[[i]]$status <- input$status; am$save_flights(f) })
    observeEvent(input$delete, { f <- am$flights; if (length(input$flights_rows_selected)) f <- f[-input$flights_rows_selected]; am$save_flights(f) })
  })
}
