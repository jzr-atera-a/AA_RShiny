# ---- module ----------------------------------------------
# id:           technologies
# name:         Technologies
# icon:         microchip
# description:  Each technology's ring, segment and readiness level (TRL 1 to 9) with the evidence for it
# packages:     shiny, DT
# -----------------------------------------------------------

TRL_TEXT <- c("1 Basic principles observed", "2 Technology concept formulated", "3 Experimental proof of concept",
              "4 Validated in the lab", "5 Validated in a relevant environment", "6 Demonstrated in a relevant environment",
              "7 Prototype demonstrated in an operational environment", "8 System complete and qualified",
              "9 Proven in operation")

technologies_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Technologies are opportunities of type Technology. Funders often state the TRL a project must start at or reach, ",
         "so keep the level and its evidence current here."),
    layout_columns(col_widths = c(6, 6),
      card("Technologies", DTOutput(ns("list")), actionButton(ns("new"), "Add a technology", class = "btn-ghost sm")),
      card("Details", uiOutput(ns("form")))))
}

technologies_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    sel <- reactiveVal(NULL)
    techs <- reactive({ p <- ctx$data$programmes(); p[opp_type_of(p) == "technology", , drop = FALSE] })
    output$list <- renderDT({
      p <- techs()
      datatable(data.frame(Technology = p$programme_name, Ring = p$radar_ring, Segment = p$radar_segment,
                           TRL = p$trl_current, Target = p$trl_target, By = p$trl_target_date),
                rownames = FALSE, selection = "single", options = list(pageLength = 12, dom = "ftip"))
    })
    observeEvent(input$list_rows_selected, { i <- input$list_rows_selected; if (length(i)) sel(techs()$programme_id[i]) })
    observeEvent(input$new, { team_only(ctx); sel("new") })
    output$form <- renderUI({
      s <- sel(); req(s)
      r <- if (identical(s, "new")) list() else as.list(isolate(techs())[isolate(techs())$programme_id == s, ][1, ])
      v <- function(k, d = "") { x <- r[[k]]; if (is.null(x) || is.na(x) || !nzchar(x)) d else x }
      segs <- trimws(strsplit(isolate(ctx$settings())$radar_segments, ";")[[1]])
      tagList(
        textInput(ns("name"), "Technology", v("programme_name"), width = "100%"),
        textAreaInput(ns("summary"), "What it is and what we would use it for", v("summary"), rows = 2, width = "100%"),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("ring"), "Ring", RADAR_RINGS, selected = v("radar_ring", "Assess")),
          selectInput(ns("seg"), "Segment", segs, selected = v("radar_segment", segs[1]))),
        layout_columns(col_widths = c(4, 4, 4),
          selectInput(ns("trl"), "TRL now", setNames(as.character(1:9), TRL_TEXT), selected = v("trl_current", "3")),
          selectInput(ns("trl_t"), "Target TRL", setNames(as.character(1:9), TRL_TEXT), selected = v("trl_target", "6")),
          textInput(ns("trl_d"), "Target date (YYYY-MM-DD)", v("trl_target_date"))),
        textAreaInput(ns("trl_e"), "Evidence for the current TRL", v("trl_evidence"), rows = 2, width = "100%",
                      placeholder = "e.g. bench test report, 2026-10; pilot at depot X"),
        selectInput(ns("sens"), "Sharing", SENSITIVITY, selected = sens_of(v("sensitivity", "internal"))),
        if (!ctx$is_partner()) actionButton(ns("save"), "Save", class = "btn-brand"))
    })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$name)) return(showNotification("Name the technology.", type = "warning"))
      if (nzchar(input$trl_d) && !grepl("^\\d{4}-\\d{2}-\\d{2}$", input$trl_d)) return(showNotification("Dates are YYYY-MM-DD.", type = "warning"))
      vals <- list(programme_name = input$name, summary = input$summary, radar_ring = input$ring, radar_segment = input$seg,
                   trl_current = input$trl, trl_target = input$trl_t, trl_target_date = input$trl_d, trl_evidence = input$trl_e,
                   sensitivity = input$sens)
      if (identical(sel(), "new")) {
        row <- conform(as.data.frame(c(list(programme_id = new_id("tech"), opp_type = "technology", category = "Technology",
                                            stage = "Discover", explore_exploit = "explore", owner = ctx$user(), source = "Added in app",
                                            added_by = ctx$user(), added_at = now_ts(), updated_at = now_ts()), vals),
                                     stringsAsFactors = FALSE), "programmes")
        store_append("programmes", row, user = ctx$user()); sel(row$programme_id)
      } else update_opp(sel(), vals, ctx$user(), detail = paste("technology", input$name))
      ctx$bump(); showNotification("Saved.", type = "message")
    })
  })
}
