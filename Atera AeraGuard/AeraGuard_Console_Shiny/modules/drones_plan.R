# modules/drones_plan.R -- Plan > Drones
# Atera's own programmable drone for early software tests, and the operator's
# drones for the flights that count, each checked against the requirements.

drones_plan_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("A cheap programmable drone lets the team test the pipeline (detection, SAPIENT, alert, timing) from week 1 and keeps the operator's 15 days for two-drone and representative flights. It is small and quiet, so its results are for debugging, not for reporting performance."),
    fluidRow(
      column(5, section_box("Buying requirements (Amazon UK)", icon_name = "list-check", uiOutput(ns("reqs")),
        p(style = "font-size:12px;", "Also buy: 3 to 4 spare batteries and a multi-charger, spare propellers, prop guards, a case. UKCA or CE marked, UK seller, VAT invoice dated on or after 1 February 2027 if claimed. About GBP 100 to 250 in all."))),
      column(7, section_box("Drones", icon_name = "paper-plane", uiOutput(ns("cards")),
        actionButton(ns("add"), "Add drone", icon = icon("plus"), class = "btn-primary")))),
    data_note("Rules: never fly within 400 m of a prison; keep clear of Bournemouth Airport's flight restriction zone unless the range has permission; check on the CAA site whether an Operator ID or Flyer ID is needed for the drone's weight and camera.", warn = TRUE)
  )
}

drones_plan_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; ns <- session$ns
    reqs <- equipment_defaults()$drone_requirements
    output$reqs <- renderUI(tagList(lapply(reqs, function(r) div(class = "ag-item",
      status_pill(if (isTRUE(r$must)) "Must" else "Nice", if (isTRUE(r$must)) "brand" else "idle"), " ", r$text))))

    output$cards <- renderUI({
      ds <- am$plan$drones
      tagList(lapply(seq_along(ds), function(i) {
        d <- ds[[i]]; sub <- drone_is_subcontract(d)
        musts <- Filter(function(r) isTRUE(r$must), reqs)
        failed <- sum(vapply(musts, function(r) identical(drone_check(r$id, d), FALSE), TRUE))
        div(class = paste("ag-item", if (!isTRUE(d$included)) "ag-off"),
          tags$b(d$name), " ",
          status_pill(d$source, "idle"),
          if (as.numeric(d$weight_g) > 0) status_pill(sprintf("%.0f g", as.numeric(d$weight_g)), "idle"),
          if (as.numeric(d$cost_gbp) > 0) status_pill(sprintf("%s for %d", gbp(as.numeric(d$cost_gbp) * as.numeric(d$qty)), as.integer(d$qty)), "idle"),
          if (!sub) status_pill(if (failed == 0) "Meets all musts" else sprintf("%d must(s) missing", failed), if (failed == 0) "ok" else "error"),
          if (isTRUE(d$flown_at_range)) status_pill("Flies at Hurn", "brand"),
          if (!sub) div(lapply(reqs, function(r) {
            v <- drone_check(r$id, d)
            span(style = "margin-right:10px;font-size:12px;", class = if (isTRUE(v)) "ag-check-ok" else if (identical(v, FALSE)) "ag-check-bad" else "ag-check-na",
                 icon(if (isTRUE(v)) "check-circle" else if (identical(v, FALSE)) "times-circle" else "question-circle"), r$id)
          })),
          if (nzchar(d$notes %||% "")) div(class = "ag-item-sub", d$notes),
          div(act_link(ns("act"), i, "toggle", if (isTRUE(d$included)) "Exclude" else "Include"), " · ", act_link(ns("act"), i, "edit", "Edit")))
      }))
    })

    save_drone <- function(i, d) { p <- am$plan; if (i > length(p$drones)) p$drones[[i]] <- d else p$drones[[i]] <- d; am$save_plan(p) }
    editing <- reactiveVal(NA_integer_)
    open_editor <- function(i, d) {
      editing(i)
      showModal(modalDialog(title = "Drone", size = "m", easyClose = TRUE,
        textInput(ns("d_name"), "Name", d$name, width = "100%"), textInput(ns("d_source"), "Source (Atera, or Nexus Nine subcontract)", d$source, width = "100%"),
        fluidRow(column(6, numericInput(ns("d_weight"), "Weight (g)", as.numeric(d$weight_g))), column(6, numericInput(ns("d_min"), "Flight time (min)", as.numeric(d$flight_min)))),
        fluidRow(column(6, numericInput(ns("d_cost"), "Unit cost GBP", as.numeric(d$cost_gbp))), column(6, numericInput(ns("d_qty"), "Quantity", as.integer(d$qty)))),
        textInput(ns("d_radio"), "Radio", d$radio, width = "100%"),
        checkboxInput(ns("d_prog"), "Programmable (open SDK)", isTRUE(d$programmable)),
        checkboxInput(ns("d_tello"), "Uses the Tello SDK (works with the phone app)", identical(d$sdk, "tello_udp")),
        checkboxInput(ns("d_telem"), "Live telemetry", isTRUE(d$telemetry)),
        checkboxInput(ns("d_hover"), "Holds position without GPS", isTRUE(d$vision_hover)),
        checkboxInput(ns("d_gps"), "Has GPS", isTRUE(d$gps)),
        checkboxInput(ns("d_station"), "Joins our Wi-Fi (station mode)", isTRUE(d$station_mode)),
        checkboxInput(ns("d_range"), "Flies at the Hurn trial", isTRUE(d$flown_at_range)),
        textAreaInput(ns("d_notes"), "Notes", d$notes %||% "", width = "100%"),
        footer = tagList(actionButton(ns("d_delete"), "Delete", class = "btn-danger"), modalButton("Cancel"), actionButton(ns("d_save"), "Save", class = "btn-primary"))))
    }
    observeEvent(input$act, {
      i <- as.integer(input$act$row); d <- am$plan$drones[[i]]
      if (identical(input$act$action, "toggle")) { d$included <- !isTRUE(d$included); save_drone(i, d) } else open_editor(i, d)
    })
    observeEvent(input$add, {
      d <- equipment_defaults()$drones[[1]]
      d$id <- paste0("drone_", length(am$plan$drones) + 1); d$name <- "New drone"; d$notes <- ""
      open_editor(length(am$plan$drones) + 1, d)
    })
    observeEvent(input$d_save, {
      i <- editing(); d <- if (i <= length(am$plan$drones)) am$plan$drones[[i]] else equipment_defaults()$drones[[1]]
      if (i > length(am$plan$drones)) d$id <- paste0("drone_", i)
      d$name <- input$d_name; d$source <- input$d_source; d$weight_g <- input$d_weight; d$flight_min <- input$d_min
      d$cost_gbp <- input$d_cost; d$qty <- as.integer(input$d_qty); d$radio <- input$d_radio; d$programmable <- input$d_prog
      d$sdk <- if (isTRUE(input$d_tello)) "tello_udp" else if (isTRUE(input$d_prog)) "other" else "none"
      d$telemetry <- input$d_telem; d$vision_hover <- input$d_hover; d$gps <- input$d_gps; d$station_mode <- input$d_station
      d$flown_at_range <- input$d_range; d$notes <- input$d_notes; d$included <- d$included %||% TRUE
      save_drone(i, d); removeModal()
    })
    observeEvent(input$d_delete, {
      i <- editing(); p <- am$plan
      if (i <= length(p$drones)) { p$drones <- p$drones[-i]; am$save_plan(p) }
      removeModal()
    })
  })
}
