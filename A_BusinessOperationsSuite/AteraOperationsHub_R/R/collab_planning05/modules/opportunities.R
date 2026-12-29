# ---- module ----------------------------------------------
# id:           opportunities
# name:         Opportunities
# icon:         layer-group
# description:  Every opportunity of every type: add, edit, label sensitivity, and move through stage gates
# packages:     shiny, DT
# -----------------------------------------------------------

opportunities_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "An opportunity is anything the company might put time or money into: a funding programme, a project, ",
         "an idea, a technology or a request to partners. They share one list, so an idea can become a project, ",
         "and a technology can lead to a grant bid."),
    card(NULL,
      layout_columns(col_widths = c(3, 3, 3, 3),
        selectInput(ns("f_type"), "Type", c("All" = "all", OPP_TYPES)),
        selectInput(ns("f_stage"), "Stage", c("All", STAGES)),
        selectInput(ns("f_ee"), "Explore or exploit", c("All" = "all", EXPLORE_EXPLOIT)),
        div(class = "align-bottom", actionButton(ns("new"), "New opportunity", class = "btn-brand", icon = icon("plus"))))),
    card(NULL, DTOutput(ns("table"))),
    uiOutput(ns("editor")))
}

opportunities_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    mode <- reactiveVal(NULL)          # NULL, "new" or a programme_id

    scored <- reactive({
      p <- ctx$data$programmes()
      if (!nrow(p)) return(cbind(p, evidence = numeric(0), rice = numeric(0)))
      p$evidence <- evidence_scores(p$programme_id, ctx$read("learning_cards"), ctx$read("insights"), ctx$read("pocs"), p)
      p$rice <- rice_score(p)
      p
    })
    filtered <- reactive({
      p <- scored()
      if (input$f_type != "all") p <- p[opp_type_of(p) == input$f_type, , drop = FALSE]
      if (input$f_stage != "All") p <- p[ifelse(p$stage %in% STAGES, p$stage, "Discover") == input$f_stage, , drop = FALSE]
      if (input$f_ee != "all") p <- p[p$explore_exploit == input$f_ee, , drop = FALSE]
      p
    })

    output$table <- renderDT({
      p <- filtered()
      d <- data.frame(Name = p$programme_name, Type = opp_type_label(opp_type_of(p)),
                      Stage = ifelse(p$stage %in% STAGES, p$stage, "Discover"),
                      Sharing = unname(sens_label(p$sensitivity)), Owner = p$owner,
                      `Explore/exploit` = p$explore_exploit, `Value GBP` = expected_value(p),
                      Evidence = p$evidence, RICE = p$rice, check.names = FALSE, stringsAsFactors = FALSE)
      datatable(d, rownames = FALSE, selection = "single", options = list(pageLength = 15, scrollX = TRUE, dom = "ftip"))
    })

    observeEvent(input$table_rows_selected, { i <- input$table_rows_selected; if (length(i)) mode(filtered()$programme_id[i]) })
    observeEvent(input$new, { team_only(ctx); mode("new") })

    current <- reactive({
      m <- mode(); if (is.null(m) || identical(m, "new")) return(NULL)
      p <- ctx$data$programmes(); r <- p[p$programme_id == m, , drop = FALSE]
      if (nrow(r)) r[1, ] else NULL
    })

    output$editor <- renderUI({
      m <- mode(); req(m)
      # built once per opened item, so data refreshes do not wipe what is being typed
      r <- if (identical(m, "new")) as.list(setNames(rep("", length(SCHEMAS$programmes)), SCHEMAS$programmes)) else isolate(current())
      req(r)
      if (!identical(m, "new")) ctx$log_view("opportunity", r$programme_id, "view", r$sensitivity)
      v <- function(k, d = "") { x <- r[[k]]; if (is.null(x) || !nzchar(x)) d else x }
      opps <- isolate(ctx$data$programmes())
      card(if (identical(m, "new")) "New opportunity" else r$programme_name,
        if (!identical(m, "new")) sens_badge(r$sensitivity),
        layout_columns(col_widths = c(4, 4, 4),
          selectInput(ns("e_type"), "Type", OPP_TYPES, selected = v("opp_type", "programme")),
          textInput(ns("e_name"), "Name", v("programme_name")),
          textInput(ns("e_owner"), "Owner (email)", v("owner", ctx$user()))),
        textAreaInput(ns("e_summary"), "What it is and why it matters", v("summary"), rows = 3, width = "100%"),
        layout_columns(col_widths = c(4, 4, 4),
          selectInput(ns("e_sens"), "Sharing", SENSITIVITY, selected = sens_of(v("sensitivity", "internal"))),
          selectInput(ns("e_ee"), "Explore or exploit", c("Not set" = "", EXPLORE_EXPLOIT), selected = v("explore_exploit")),
          numericInput(ns("e_value"), "Expected value (GBP)", num0(v("expected_value_gbp", v("max_gbp", "0"))), min = 0, step = 1000)),
        layout_columns(col_widths = c(4, 4, 4),
          textInput(ns("e_funder"), "Funder, customer or source", v("funder")),
          textInput(ns("e_closes"), "Closes or ends (YYYY-MM-DD)", v("closes_date")),
          selectInput(ns("e_link"), "Linked to", opp_choices(opps[opps$programme_id != v("programme_id"), ], empty = "Nothing"), selected = v("linked_id"))),
        p(class = "small muted", tags$b("RICE"), ": reach (people or organisations a quarter), impact (0.25 to 3), confidence (%), effort (person-months)."),
        layout_columns(col_widths = c(3, 3, 3, 3),
          numericInput(ns("e_reach"), "Reach", suppressWarnings(as.numeric(v("reach", NA)))),
          numericInput(ns("e_impact"), "Impact", suppressWarnings(as.numeric(v("impact", NA))), min = 0, max = 3, step = 0.25),
          numericInput(ns("e_conf"), "Confidence %", suppressWarnings(as.numeric(v("confidence", NA))), min = 0, max = 100, step = 10),
          numericInput(ns("e_effort"), "Effort", suppressWarnings(as.numeric(v("effort", NA))), min = 0, step = 0.5)),
        p(class = "small muted", "Confidential: only admins, the owner, the person who added it and people given access can see it, and it is never sent to Claude."),
        div(class = "btn-row",
            if (!ctx$is_partner()) actionButton(ns("save"), "Save", class = "btn-brand"),
            actionButton(ns("close"), "Close", class = "btn-ghost")),
        if (!identical(m, "new") && !ctx$is_partner()) tagList(hr(), stage_mover_ui(ns("mover"))))
    })
    stage_mover_server("mover", ctx, current)
    observeEvent(input$close, mode(NULL))

    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$e_name)) return(showNotification("Give it a name.", type = "warning"))
      if (nzchar(input$e_closes) && !grepl("^\\d{4}-\\d{2}-\\d{2}$", input$e_closes)) return(showNotification("Dates are YYYY-MM-DD.", type = "warning"))
      vals <- list(opp_type = input$e_type, programme_name = input$e_name, owner = tolower(trimws(input$e_owner)),
                   summary = input$e_summary, sensitivity = input$e_sens, explore_exploit = input$e_ee,
                   expected_value_gbp = as.character(input$e_value %||% ""), funder = input$e_funder,
                   closes_date = input$e_closes, linked_id = input$e_link,
                   reach = as.character(input$e_reach %||% ""), impact = as.character(input$e_impact %||% ""),
                   confidence = as.character(input$e_conf %||% ""), effort = as.character(input$e_effort %||% ""))
      vals <- lapply(vals, function(x) { x <- as.character(x); if (length(x) == 0 || is.na(x)) "" else x })
      if (identical(mode(), "new")) {
        row <- conform(as.data.frame(c(list(programme_id = new_id("opp"), stage = "Discover", source = "Added in app",
                                            added_by = ctx$user(), added_at = now_ts(), updated_at = now_ts(),
                                            category = opp_type_label(input$e_type)), vals), stringsAsFactors = FALSE), "programmes")
        store_append("programmes", row, user = ctx$user())
        mode(row$programme_id)
        showNotification("Opportunity added.", type = "message")
      } else {
        update_opp(mode(), vals, ctx$user(), detail = paste("edited", input$e_name))
        showNotification("Saved.", type = "message")
      }
      ctx$bump()
    })
  })
}
