# modules/precompliance.R -- M3 > Pre-compliance
# EMC, electrical safety and ingress protection, as the brief asks before
# March. Bought kit relies on the makers' declarations; only the Jetson
# enclosure and cabling need our own pre-scan (GBP 1,800 line).

precompliance_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Buy UKCA or CE-marked, IP66/67 cameras and mains units and file each item's declaration of conformity. Pre-scan only the Jetson enclosure and cabling at a test house."),
    checklist_panel_ui(ns, "Pre-compliance checklist"),
    section_box("Bought items and their declarations", icon_name = "certificate", DTOutput(ns("items"))),
    section_box("Test records: EMC pre-scan, IP66, electrical safety", icon_name = "bolt",
      uiOutput(ns("pnote")), DTOutput(ns("prec")),
      actionButton(ns("psim"), "Fill with simulated test sheets", icon = icon("magic")),
      actionButton(ns("pclear"), "Delete simulated records", icon = icon("trash")),
      downloadButton(ns("pcsv"), "Download CSV")))
}

precompliance_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    checklist_panel_server(input, output, session, am, "precompliance", "Pre-compliance checklist")
    pr <- reactiveVal(store_read("precompliance_records", NULL, simplify = TRUE))
    observeEvent(input$psim, { d <- sim_precompliance(); store_write("precompliance_records", d); pr(d); audit_log("precompliance_sim", nrow(d), "simulated test sheets") })
    observeEvent(input$pclear, { d <- pr(); if (!is.null(d)) { d <- as.data.frame(d); d <- d[d$Source != SIM_SOURCE, , drop = FALSE]
      if (nrow(d)) store_write("precompliance_records", d) else unlink(store_path("precompliance_records")); pr(if (nrow(d)) d else NULL) } })
    output$pnote <- renderUI({ d <- pr(); hw_note("hw_precompliance", live = !is.null(d) && !any(as.data.frame(d)$Source == SIM_SOURCE)) })
    output$prec <- renderDT({ d <- pr(); req(d); d <- as.data.frame(d); d$Pass <- ifelse(d$Pass, "pass", "FAIL")
      datatable(d, rownames = FALSE, options = list(dom = "tp", pageLength = 20)) |> DT::formatStyle("Source", color = DT::styleEqual(SIM_SOURCE, "#5B45C8")) })
    output$pcsv <- downloadHandler(filename = function() "AeraGuard_precompliance_records.csv",
                                   content = function(f) utils::write.csv(as.data.frame(pr() %||% data.frame()), f, row.names = FALSE))
    output$items <- renderDT({
      inc <- kit_summary(am$plan$items)$included
      datatable(data.frame(Item = vapply(inc, `[[`, "", "name"), Marking = vapply(inc, function(e) e$conformity %||% "", ""),
                           IP = vapply(inc, function(e) e$ip_rating %||% "", ""), Origin = vapply(inc, function(e) e$origin %||% "", ""),
                           Status = unname(EQUIP_STATUS[vapply(inc, `[[`, "", "status")])), rownames = FALSE, options = list(dom = "tp", pageLength = 25))
    })
  })
}
