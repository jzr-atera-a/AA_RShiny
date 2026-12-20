# modules/sim_publisher.R
# Publish Isaac Sim scenarios for the Atera mobile app (served by the
# scenario API as /sim-scenarios) and send one to the Quest 3 viewer.

sim_publisher_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Scenarios in this session", status = "primary", solidHeader = TRUE, width = 7,
          DT::DTOutput(ns("session")),
          div(style = "margin-top:10px;",
              actionButton(ns("publish_sel"), "Publish selected", icon = icon("mobile-alt"), class = "btn-success"),
              actionButton(ns("publish_all"), "Publish all", icon = icon("layer-group")),
              actionButton(ns("quest"), "Send selected to Quest 3", icon = icon("vr-cardboard"))),
          div(class = "suite-note", SIM_DATA_NOTE)),
      box(title = "Published for mobile", status = "primary", solidHeader = TRUE, width = 5,
          DT::DTOutput(ns("published")),
          actionButton(ns("delete"), "Delete selected", icon = icon("trash"), class = "btn-sm")))
  )
}

sim_publisher_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    refresh <- reactiveVal(0)

    summaries <- reactive({
      sc <- api_manager$omniverse_scenarios %||% list()
      lapply(sc, sim_scenario_summary)
    })

    output$session <- DT::renderDT({
      s <- summaries()
      df <- if (!length(s)) data.frame() else data.frame(
        route = vapply(s, `[[`, "", "route"), vehicle = vapply(s, `[[`, "", "vehicle"),
        weather = vapply(s, `[[`, "", "weather"), time = vapply(s, `[[`, "", "time_of_day"),
        AV = vapply(s, `[[`, "", "av_readiness"), score = vapply(s, `[[`, 0, "av_score_mean"),
        km = vapply(s, `[[`, 0, "distance_km"), points = vapply(s, `[[`, 0L, "points"), stringsAsFactors = FALSE)
      DT::datatable(df, rownames = FALSE, selection = "multiple", options = list(pageLength = 8, dom = "tp"))
    })

    publish <- function(idx) {
      sc <- api_manager$omniverse_scenarios
      ids <- vapply(sc[idx], publish_sim_scenario, "")
      api_manager$sim_published <- ids
      refresh(refresh() + 1)
      showNotification(sprintf("Published %d scenario(s)", length(ids)), type = "message")
    }

    observeEvent(input$publish_sel, {
      i <- input$session_rows_selected
      if (!length(i)) return(showNotification("Select scenarios first", type = "warning"))
      publish(i)
    })
    observeEvent(input$publish_all, {
      n <- length(api_manager$omniverse_scenarios %||% list())
      if (!n) return(showNotification("No scenarios yet: run one on the Isaac Sim tab", type = "warning"))
      publish(seq_len(n))
    })

    observeEvent(input$quest, {
      i <- input$session_rows_selected
      if (length(i) != 1) return(showNotification("Select exactly one scenario", type = "warning"))
      res <- send_to_quest(api_manager$settings$quest_server_url, quest_payload_sim(api_manager$omniverse_scenarios[[i]]))
      showNotification(res$msg, type = if (res$ok) "message" else "error", duration = 10)
    })

    published <- reactive({
      refresh(); api_manager$sim_published
      r <- list_sim_scenarios()
      if (!length(r)) return(data.frame())
      data.frame(id = vapply(r, function(x) x$id %||% "", ""),
                 route = vapply(r, function(x) x$route %||% "", ""),
                 weather = vapply(r, function(x) x$weather %||% "", ""),
                 AV = vapply(r, function(x) x$av_readiness %||% "", ""),
                 stringsAsFactors = FALSE)
    })
    output$published <- DT::renderDT(DT::datatable(published(), rownames = FALSE, selection = "single",
                                                   options = list(pageLength = 8, dom = "tp")))
    observeEvent(input$delete, {
      i <- input$published_rows_selected
      if (!length(i)) return()
      store_delete_doc("sim", published()$id[i])
      refresh(refresh() + 1)
    })
  })
}
