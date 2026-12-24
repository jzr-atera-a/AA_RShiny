# modules/equipment.R -- Plan > Equipment
# The trial kit ranked by impact. Select a row to include or exclude it,
# set its status or edit it; totals, budget lines and the QinetiQ answers
# update. The plan JSON is the same format as the phone's "Copy plan".

equipment_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Planning values: nothing is bought yet. Prices exclude VAT and come from typical Amazon UK listings; check the live listing, order on 1 February 2027 and keep every VAT invoice. Kit kept after the project is deducted from the claim."),
    uiOutput(ns("kpis")),
    fluidRow(
      column(4, section_box("Non-RF sensor", icon_name = "wave-square",
        p("The application says \"radar or acoustic\". Acoustic is passive and needs no licence; a radar adds range but transmits, so its band, licence and coexistence must be agreed with QinetiQ."),
        radioButtons(ns("non_rf"), NULL, c("Acoustic array" = "acoustic", "Radar" = "radar"), inline = TRUE))),
      column(8, section_box("Budget by Q12 line", icon_name = "wallet", uiOutput(ns("budget"))))
    ),
    section_box("Ranked kit", icon_name = "list-ol",
      div(style = "margin-bottom:8px;",
          actionButton(ns("toggle"), "Include / exclude", icon = icon("toggle-on")),
          selectInput(ns("status"), NULL, choices = setNames(names(EQUIP_STATUS), EQUIP_STATUS), width = "160px", selectize = FALSE),
          actionButton(ns("set_status"), "Set status"),
          actionButton(ns("edit"), "Edit", icon = icon("edit")),
          actionButton(ns("add"), "Add item", icon = icon("plus"), class = "btn-primary")),
      DTOutput(ns("table")),
      uiOutput(ns("detail"))),
    section_box("Plan file", icon_name = "file-code",
      downloadButton(ns("export"), "Download plan (JSON)"),
      fileInput(ns("import"), "Load a plan exported from the phone or another console", accept = ".json"),
      actionButton(ns("reset"), "Reset to defaults", icon = icon("undo")))
  )
}

equipment_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    ranked <- reactive({
      it <- am$plan$items
      o <- order(vapply(it, function(e) as.integer(e$rank), 0L), !vapply(it, function(e) isTRUE(e$included), TRUE), vapply(it, `[[`, "", "name"))
      it[o]
    })
    summary <- reactive(kit_summary(am$plan$items))

    observe({ k <- summary(); updateRadioButtons(session, "non_rf", selected = if ((k$sensor_counts$radar %||% 0) > 0) "radar" else "acoustic") })
    observeEvent(input$non_rf, {
      k <- isolate(summary()); now_radar <- (k$sensor_counts$radar %||% 0) > 0
      if (identical(input$non_rf == "radar", now_radar)) return()
      p <- am$plan; p$items <- choose_non_rf_sensor(p$items, input$non_rf == "radar"); am$save_plan(p)
    }, ignoreInit = TRUE)

    output$kpis <- renderUI({
      k <- summary()
      kpi_row(
        kpi_card("Materials", gbp(k$materials_gbp), paste("of", gbp(materials_budget()), "(Q12)"), "shopping-cart", if (k$over_budget) "error" else "brand"),
        kpi_card("Power", sprintf("%.0f W", k$typical_power_w), sprintf("peak about %.0f W", k$peak_power_w), "bolt", "brand"),
        kpi_card("RF transmitters", length(k$rf_emitters), if (k$licence_needed) "Ofcom licence needed" else if (k$licence_tbc) "licence to confirm" else "no licence needed",
                 "broadcast-tower", if (length(k$rf_emitters) == 0) "ok" else "warn"),
        kpi_card("Masts / positions", sprintf("%d / %d", as.integer(k$masts), as.integer(k$sensor_positions)), "masts / sensor positions", "map-pin", "brand"))
    })

    output$budget <- renderUI({
      k <- summary()
      tagList(lapply(budget_lines(), function(b) {
        spent <- k$spent_by_line[[b$id]] %||% 0; over <- spent > b$gbp + 0.01
        div(div(style = "display:flex;justify-content:space-between;font-size:13px;", span(b$label),
                span(style = if (over) "color:#C0392B" else "", sprintf("%s / %s", gbp(spent), gbp(b$gbp)))),
            div(class = paste("ag-bar", if (over) "over"), div(style = sprintf("width:%.0f%%", min(100, 100 * spent / b$gbp)))))
      }),
      tags$b(sprintf("Total materials: %s of %s", gbp(k$materials_gbp), gbp(materials_budget()))),
      if (length(k$lines_over)) data_note(paste("Over its line:", paste(vapply(k$lines_over, `[[`, "", "label"), collapse = "; "),
                                                 ". Lines can move within the total if the Monitoring Officer agrees."), warn = TRUE))
    })

    output$table <- renderDT({
      it <- ranked()
      df <- data.frame(Rank = vapply(it, function(e) as.integer(e$rank), 0L),
        Category = unname(EQUIP_CATEGORIES[vapply(it, `[[`, "", "category")]),
        Item = vapply(it, `[[`, "", "name"), Qty = vapply(it, function(e) as.integer(e$qty), 0L),
        Cost = vapply(it, function(e) gbp(as.numeric(e$qty) * as.numeric(e$unit_cost_gbp)), ""),
        Power = vapply(it, function(e) { w <- as.numeric(e$qty) * as.numeric(e$power_w); if (w > 0) sprintf("%.0f W", w) else "" }, ""),
        RF = vapply(it, function(e) if (isTRUE(e$emits_rf)) (e$rf_band %||% "band TBC") else "", ""),
        Licence = unname(LICENCE_LABELS[vapply(it, `[[`, "", "licence")]),
        `Budget line` = vapply(it, function(e) budget_label(e$budget_line), ""),
        Status = unname(EQUIP_STATUS[vapply(it, `[[`, "", "status")]),
        Included = ifelse(vapply(it, function(e) isTRUE(e$included), TRUE), "Yes", "No"), check.names = FALSE)
      datatable(df, rownames = FALSE, selection = "single", options = list(dom = "t", pageLength = 100, ordering = FALSE)) |>
        formatStyle("Included", target = "row", opacity = styleEqual(c("No", "Yes"), c(0.55, 1)))
    })

    selected <- reactive({ i <- input$table_rows_selected; if (length(i) == 0) NULL else ranked()[[i]] })

    output$detail <- renderUI({
      e <- selected(); if (is.null(e)) return(data_note("Select a row to see why it ranks there, or to change it."))
      div(class = "ag-item", tags$b(e$name), div(class = "ag-item-sub", sprintf("%s · %s · origin %s · %s · %s", e$supplier, e$conformity, e$origin, e$ip_rating %||% "", budget_label(e$budget_line))),
          if (nzchar(e$why %||% "")) p(e$why), if (nzchar(e$notes %||% "")) p(tags$em(e$notes)))
    })

    update_item <- function(new) {
      p <- am$plan
      i <- which(vapply(p$items, `[[`, "", "id") == new$id)
      if (length(i)) p$items[[i]] <- new else p$items[[length(p$items) + 1]] <- new
      am$save_plan(p)
    }

    observeEvent(input$toggle, {
      e <- selected(); req(e)
      e$included <- !isTRUE(e$included)
      if (e$included && e$status == "option") e$status <- "chosen"
      if (!e$included && e$status == "chosen") e$status <- "option"
      update_item(e)
    })
    observeEvent(input$set_status, { e <- selected(); req(e); e$status <- input$status; update_item(e) })

    editor <- function(e, title) {
      showModal(modalDialog(title = title, size = "l", easyClose = TRUE,
        textAreaInput(session$ns("f_name"), "Name and key specification", e$name, rows = 2, width = "100%"),
        fluidRow(
          column(4, selectInput(session$ns("f_category"), "Category", setNames(names(EQUIP_CATEGORIES), EQUIP_CATEGORIES), e$category)),
          column(2, numericInput(session$ns("f_qty"), "Quantity", as.numeric(e$qty), min = 0)),
          column(3, numericInput(session$ns("f_cost"), "Unit cost GBP (ex VAT)", as.numeric(e$unit_cost_gbp), min = 0)),
          column(3, numericInput(session$ns("f_rank"), "Rank", as.integer(e$rank), min = 1, max = 99))),
        fluidRow(
          column(4, numericInput(session$ns("f_power"), "Power per unit (W)", as.numeric(e$power_w), min = 0)),
          column(4, numericInput(session$ns("f_range"), "Planning range (m)", as.numeric(e$range_m), min = 0)),
          column(4, numericInput(session$ns("f_height"), "Mount height (m)", as.numeric(e$mount_height_m), min = 0))),
        fluidRow(
          column(4, selectInput(session$ns("f_budget"), "Q12 budget line",
            c(setNames(vapply(budget_lines(), `[[`, "", "id"), vapply(budget_lines(), `[[`, "", "label")), "Not charged to materials" = "none",
              "Drone operator subcontract" = "subcontract"), e$budget_line)),
          column(2, checkboxInput(session$ns("f_rf"), "Transmits RF", isTRUE(e$emits_rf))),
          column(3, textInput(session$ns("f_band"), "Band", e$rf_band %||% "")),
          column(3, numericInput(session$ns("f_eirp"), "EIRP (dBm)", as.numeric(e$rf_eirp_dbm %||% 0)))),
        fluidRow(
          column(3, selectInput(session$ns("f_licence"), "Licence", setNames(names(LICENCE_LABELS), LICENCE_LABELS), e$licence)),
          column(3, textInput(session$ns("f_ip"), "IP rating", e$ip_rating %||% "")),
          column(3, textInput(session$ns("f_conf"), "Conformity marking", e$conformity %||% "")),
          column(3, textInput(session$ns("f_origin"), "Country of origin", e$origin %||% ""))),
        textInput(session$ns("f_supplier"), "Supplier", e$supplier %||% "", width = "100%"),
        textAreaInput(session$ns("f_why"), "Why it ranks here", e$why %||% "", rows = 2, width = "100%"),
        textAreaInput(session$ns("f_notes"), "Notes", e$notes %||% "", rows = 2, width = "100%"),
        footer = tagList(actionButton(session$ns("f_delete"), "Delete", class = "btn-danger"), modalButton("Cancel"),
                         actionButton(session$ns("f_save"), "Save", class = "btn-primary"))))
    }
    editing <- reactiveVal(NULL)
    observeEvent(input$edit, { e <- selected(); req(e); editing(e); editor(e, EQUIP_CATEGORIES[[e$category]]) })
    observeEvent(input$add, {
      ids <- vapply(am$plan$items, `[[`, "", "id"); n <- 1; while (paste0("item_", n) %in% ids) n <- n + 1
      e <- equipment_defaults()$items[[1]]
      e[c("id", "name", "category", "rank", "included", "status", "qty", "unit_cost_gbp", "power_w", "emits_rf", "rf_band", "rf_eirp_dbm", "licence",
          "range_m", "mount_height_m", "ip_rating", "budget_line", "why", "notes")] <-
        list(paste0("item_", n), "New item", "other", 10L, TRUE, "chosen", 1L, 0, 0, FALSE, "", 0, "none", 0, 0, "", "none", "", "")
      editing(e); editor(e, "New item")
    })
    observeEvent(input$f_save, {
      e <- editing(); req(e)
      e$name <- trimws(input$f_name); e$category <- input$f_category; e$qty <- as.integer(input$f_qty %||% 1)
      e$unit_cost_gbp <- as.numeric(input$f_cost %||% 0); e$rank <- as.integer(input$f_rank %||% 10); e$power_w <- as.numeric(input$f_power %||% 0)
      e$range_m <- as.numeric(input$f_range %||% 0); e$mount_height_m <- as.numeric(input$f_height %||% 0); e$budget_line <- input$f_budget
      e$emits_rf <- isTRUE(input$f_rf); e$rf_band <- input$f_band; e$rf_eirp_dbm <- as.numeric(input$f_eirp %||% 0)
      e$licence <- if (e$emits_rf) input$f_licence else "none"; e$ip_rating <- input$f_ip; e$conformity <- input$f_conf
      e$origin <- input$f_origin; e$supplier <- input$f_supplier; e$why <- input$f_why; e$notes <- input$f_notes
      update_item(e); removeModal()
    })
    observeEvent(input$f_delete, {
      e <- editing(); req(e)
      p <- am$plan; p$items <- Filter(function(x) !identical(x$id, e$id), p$items); am$save_plan(p); removeModal()
    })

    output$export <- downloadHandler(filename = function() "aeraguard_equipment_plan.json",
      content = function(file) writeLines(jsonlite::toJSON(am$plan, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA), file))
    observeEvent(input$import, {
      j <- tryCatch(jsonlite::fromJSON(input$import$datapath, simplifyVector = FALSE), error = function(e) NULL)
      if (is.null(j) || !identical(j$schema, "aeraguard.equipment_plan.v1")) { showNotification("Not an AeraGuard equipment plan", type = "error"); return() }
      am$save_plan(normalise_plan(j)); showNotification("Plan loaded")
    })
    observeEvent(input$reset, {
      showModal(modalDialog("Equipment, drones, test set-up, edited answers and brief ticks go back to the defaults.", title = "Reset the plan?",
        footer = tagList(modalButton("Cancel"), actionButton(session$ns("reset_ok"), "Reset", class = "btn-danger"))))
    })
    observeEvent(input$reset_ok, { am$save_plan(default_plan()); removeModal() })
  })
}
