# modules/ev_publisher.R
# Publish EV routes for the Atera mobile app (served by the scenario API as
# /ev-routes) and send them to the Quest 3 scenario viewer.

ev_publisher_ui <- function(id) {
  ns <- NS(id)
  fluidRow(
    box(title = "Current plan", status = "primary", solidHeader = TRUE, width = 5,
        uiOutput(ns("current")),
        textInput(ns("route_id"), "Publish as (letters, digits, underscores)", ""),
        actionButton(ns("publish"), "Publish to mobile", icon = icon("mobile-alt"), class = "btn-success btn-block"),
        actionButton(ns("quest"), "Send to Quest 3", icon = icon("vr-cardboard"), class = "btn-block"),
        uiOutput(ns("quest_note"))),
    box(title = "Published EV routes", status = "primary", solidHeader = TRUE, width = 7,
        DT::DTOutput(ns("published")),
        actionButton(ns("delete"), "Delete selected", icon = icon("trash"), class = "btn-sm"))
  )
}

ev_publisher_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    refresh <- reactiveVal(0)

    output$current <- renderUI({
      p <- api_manager$ev_plan
      if (is.null(p)) return(div(class = "suite-note", "Plan a route on the EV Route Planner tab first."))
      updateTextInput(session, "route_id", value = store_safe_id(paste(p$origin$label, p$destination$label, p$vehicle$id)))
      s <- p$summary
      tagList(h4(p$origin$label, " to ", p$destination$label),
              p(sprintf("%s | %.1f km | %d stop(s) | %s | arrives %.0f%%", p$vehicle$name, s$distance_km, s$stops,
                        format_minutes(s$total_min), 100 * s$arrival_soc)))
    })

    observeEvent(input$publish, {
      p <- api_manager$ev_plan
      if (is.null(p)) return(showNotification("Nothing to publish", type = "warning"))
      doc <- tryCatch(publish_ev_plan(p, input$route_id), error = function(e) e)
      if (inherits(doc, "error")) return(showNotification(conditionMessage(doc), type = "error"))
      api_manager$ev_published <- doc$route_id
      refresh(refresh() + 1)
      showNotification(paste("Published", doc$route_id), type = "message")
    })

    observeEvent(input$quest, {
      p <- api_manager$ev_plan
      if (is.null(p)) return(showNotification("Plan a route first", type = "warning"))
      res <- send_to_quest(api_manager$settings$quest_server_url, quest_payload_ev(ev_plan_to_doc(p, input$route_id)))
      showNotification(res$msg, type = if (res$ok) "message" else "error", duration = 10)
    })

    output$quest_note <- renderUI(div(class = "suite-note",
      "The Quest server runs in the Atera mobile app (Robot & Quest > Server). Address: ",
      code(api_manager$settings$quest_server_url), ", change it on the Settings tab."))

    rows <- reactive({
      refresh(); api_manager$ev_published
      r <- list_ev_routes()
      if (!length(r)) return(data.frame())
      data.frame(id = vapply(r, function(x) x$id %||% "", ""),
                 route = vapply(r, function(x) x$title %||% "", ""),
                 vehicle = vapply(r, function(x) x$vehicle %||% "", ""),
                 km = vapply(r, function(x) round(as.numeric(x$distance_km %||% NA), 1), 0),
                 stops = vapply(r, function(x) as.integer(x$stops %||% 0), 0L),
                 published = vapply(r, function(x) x$published_at %||% "", ""),
                 stringsAsFactors = FALSE)
    })

    output$published <- DT::renderDT(DT::datatable(rows(), rownames = FALSE, selection = "single",
                                                   options = list(pageLength = 8, dom = "tp")))

    observeEvent(input$delete, {
      i <- input$published_rows_selected
      if (!length(i)) return()
      store_delete_doc("ev", rows()$id[i])
      refresh(refresh() + 1)
    })
  })
}
