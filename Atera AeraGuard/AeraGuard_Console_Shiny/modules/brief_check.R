# modules/brief_check.R -- Plan > Brief check
# Every must-have, optional item, exclusion and deliverable of competition
# 2570, how AeraGuard meets it, automatic warnings from the kit, a status to
# set as evidence lands, and a link to the tab that holds the evidence.

BRIEF_KIND_LABELS <- c(must = "Must-haves", optional = "Optional", exclusion = "Not fundable (must avoid)", deliverable = "Deliverables and obligations")
BRIEF_STATUS <- c(open = "Open", planned = "Planned", evidenced = "Evidenced")
# Phone tab ids -> console module ids.
BRIEF_TAB_MODULE <- c(sapient = "sapient", alerts = "alerts", metrics = "metrics", install = "install", precompliance = "precompliance",
  brief = "brief_check", evidence = "evidence_log", documents = "documents", siting = "siting_planner", detector = "detector",
  equipment = "equipment", live_picture = "live_picture", final_report = "final_report", showcase = "showcase")

brief_check_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("From the competition brief: Innovation Funding Service, competition 2570, \"CfI: Counter UAS Demonstrations in Prison Environments\". The brief sets no detection range, false-alarm target, install time or Ofcom rule: report measured results against single-sensor baselines."),
    uiOutput(ns("kpis")),
    uiOutput(ns("list")),
    downloadButton(ns("export"), "Download the check as text")
  )
}

brief_check_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; ns <- session$ns
    reqs <- brief_requirements()
    status_of <- function(id) am$plan$brief[[id]] %||% "open"
    output$kpis <- renderUI({
      k <- kit_summary(am$plan$items)
      done <- sum(vapply(reqs, function(r) identical(status_of(r$id), "evidenced"), TRUE))
      kpi_row(kpi_card("Evidenced", sprintf("%d / %d", done, length(reqs)), NULL, "check-double", "brand"),
              kpi_card("Non-RF detection", if (k$has_non_rf_sensor) "Yes" else "No", NULL, "eye", if (k$has_non_rf_sensor) "ok" else "error"),
              kpi_card("Transmitters", length(k$rf_emitters), NULL, "broadcast-tower", if (length(k$rf_emitters) == 0) "ok" else "warn"))
    })
    output$list <- renderUI({
      k <- kit_summary(am$plan$items)
      tagList(lapply(names(BRIEF_KIND_LABELS), function(kind) {
        section_box(BRIEF_KIND_LABELS[[kind]], icon_name = switch(kind, must = "check-circle", optional = "plus-circle", exclusion = "ban", deliverable = "box"),
          lapply(Filter(function(r) r$kind == kind, reqs), function(r) {
            auto <- auto_brief_note(r$id, k); st <- status_of(r$id)
            risk <- !is.null(auto) && (startsWith(auto, "At risk") || startsWith(auto, "Check"))
            div(class = "ag-item",
              tags$b(r$text), div(class = "ag-item-sub", r$how_met),
              if (!is.null(auto)) status_pill(auto, if (risk) "warn" else "ok"),
              div(style = "margin-top:4px;font-size:12px;",
                  lapply(names(BRIEF_STATUS), function(s) tagList(
                    if (identical(s, st)) tags$b(BRIEF_STATUS[[s]]) else act_link(ns("set"), match(r$id, vapply(reqs, `[[`, "", "id")), s, BRIEF_STATUS[[s]]), " · ")),
                  act_link(ns("go"), match(r$id, vapply(reqs, `[[`, "", "id")), "go", "Open where the evidence is")))
          }))
      }))
    })
    observeEvent(input$set, { r <- reqs[[input$set$row]]; p <- am$plan; p$brief[[r$id]] <- input$set$action; am$save_plan(p) })
    observeEvent(input$go, { r <- reqs[[input$go$row]]; am$navigate(BRIEF_TAB_MODULE[[r$tab]] %||% "brief_check") })
    output$export <- downloadHandler(filename = function() "AeraGuard_brief_check.txt", content = function(f) {
      k <- kit_summary(am$plan$items); lines <- "AeraGuard: competition brief check"
      for (kind in names(BRIEF_KIND_LABELS)) {
        lines <- c(lines, "", BRIEF_KIND_LABELS[[kind]])
        for (r in Filter(function(r) r$kind == kind, reqs)) {
          a <- auto_brief_note(r$id, k)
          lines <- c(lines, sprintf("- [%s] %s: %s%s", BRIEF_STATUS[[status_of(r$id)]], r$text, r$how_met, if (is.null(a)) "" else paste0(" (", a, ")")))
        }
      }
      writeLines(lines, f)
    })
  })
}
