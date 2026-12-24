# modules/drones_connection.R -- Connections > Drones
# Test drones are flown from the phone app (Tello / RoboMaster TT SDK over
# UDP on the drones' Wi-Fi), or by the CAA-registered operator. The console
# does not fly them: it receives their flights as ground truth (BigQuery
# flight_points, or a CSV) and shows when test drones are on (feed level 6).

drones_connection_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Flying stays on the phone: it must be next to the drones, on their Wi-Fi, with the emergency stop under the pilot's thumb. The console gets the flights afterwards as ground truth."),
    fluidRow(column(6, section_box("How drones connect", icon_name = "wifi", tags$ol(
        tags$li("Each drone joins the test Wi-Fi in station mode (SDK command 'ap ssid password'), or the phone joins the drone's own Wi-Fi."),
        tags$li("The phone sends SDK commands over UDP 8889 and reads state on UDP 8890; a watchdog lands the drone if the link drops."),
        tags$li("Flight patterns (Flight plan tab) are run from the phone's Test drones tab."),
        tags$li("The phone writes each flight's points to BigQuery flight_points; the operator's logs are imported as CSV in M3 > Test drones.")))),
      column(6, section_box("Drones in the plan", icon_name = "paper-plane", DTOutput(ns("drones")),
        checkboxInput(ns("on"), "Test drones powered on (tells the demo hub to run at level 6 when quiet)")))))
}

drones_connection_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    output$drones <- renderDT({ ds <- am$plan$drones
      datatable(data.frame(Drone = vapply(ds, `[[`, "", "name"), Source = vapply(ds, `[[`, "", "source"), SDK = vapply(ds, `[[`, "", "sdk"),
                           Included = ifelse(vapply(ds, function(d) isTRUE(d$included), TRUE), "Yes", "No")), rownames = FALSE, options = list(dom = "t")) })
    observeEvent(input$on, { if (!is.null(hub$demo)) hub$demo$test_drones_on <- isTRUE(input$on) }, ignoreInit = TRUE)
  })
}
