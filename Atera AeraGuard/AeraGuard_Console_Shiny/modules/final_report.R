# modules/final_report.R -- M4 > Final report
# Status of each report section (due 31 March 2027) and an outline drafted
# from the records: kit, metrics, results, brief check, cost per site and the
# commercialisation plan the brief asks for.

final_report_ui <- function(id) {
  ns <- NS(id)
  tagList(section_box("Sections", icon_name = "tasks", DTOutput(ns("sections")),
      selectInput(ns("status"), NULL, setNames(names(REPORT_STATUS), REPORT_STATUS), width = "160px", selectize = FALSE),
      actionButton(ns("set"), "Set status of selected")),
    section_box("Outline", icon_name = "file-signature", downloadButton(ns("outline"), "Download report outline (Markdown)")))
}

final_report_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    output$sections <- renderDT({
      st <- vapply(REPORT_SECTIONS, function(s) REPORT_STATUS[[am$report[[s]] %||% "notStarted"]], "")
      datatable(data.frame(Section = REPORT_SECTIONS, Status = st), rownames = FALSE, selection = "multiple", options = list(dom = "t"))
    })
    observeEvent(input$set, { r <- am$report; for (i in input$sections_rows_selected) r[[REPORT_SECTIONS[i]]] <- input$status; am$save_report(r) })
    output$outline <- downloadHandler(filename = function() "AeraGuard_final_report_outline.md", content = function(f) {
      p <- am$plan; k <- kit_summary(p$items); m <- compute_metrics(hub$site, hub$history, hub$truth(), hub$alerts); r <- am$trial_results
      sp <- tryCatch(plan_siting_cached(hub$site, 0.85, max_sensors = 6), error = function(e) NULL)
      writeLines(c("# AeraGuard: final report (outline)", "", sprintf("Drafted %s from the console's records%s.", format(Sys.Date(), "%d %B %Y"), if (hub$mode == "demo") " (metrics are DEMO)" else ""),
        "", "## Summary and recommendation", "_To write._",
        "", "## System as tested", paste0("- ", vapply(k$included, function(e) paste0(e$qty, " x ", e$name), "")),
        sprintf("- %d sensor positions, %d masts, about %.0f W, %d transmitters.", as.integer(k$sensor_positions), as.integer(k$masts), k$typical_power_w, length(k$rf_emitters)),
        "", "## Self-verification results (M3)", sprintf("- Detection probability: %s", fmt_pct(m$pd_overall)),
        sprintf("- False tracks per hour: %s", if (is.na(m$false_per_hour)) "-" else sprintf("%.1f", m$false_per_hour)),
        sprintf("- Median crossing-to-alert time: %s s (%s under 2 s)", if (is.na(m$median_latency)) "-" else sprintf("%.2f", m$median_latency), fmt_pct(m$share_under_2s)),
        "", "## Independent test results (M4)", vapply(names(TRIAL_RESULT_FIELDS), function(x) sprintf("- %s: %s", TRIAL_RESULT_FIELDS[[x]], r[[x]] %||% "to enter"), ""),
        "", "## Against the brief: must-haves", vapply(Filter(function(x) x$kind == "must", brief_requirements()), function(x) sprintf("- %s: %s (%s)", x$text, x$how_met, p$brief[[x$id]] %||% "open"), ""),
        "", "## Cost per site and estate roll-out",
        if (!is.null(sp)) { inp <- cost_inputs(store_read("cost_inputs", list())); wl <- site_whole_life_from_layout(sp$layout, inp); es <- estate_rollout(wl, inp)
          c(sprintf("- Siting planner for %s: %d sensors (%d cameras, %d acoustic / radar), %s coverage of the crossing band.", hub$site$name, nrow(sp$layout),
                    wl$n_camera, wl$n_acoustic, fmt_pct(sp$coverage)),
            sprintf("- Per site: %s upfront (hardware %s, survey %s, install %s), %s a year; whole-life over %d years %s (discounted at %.1f%%).",
                    gbp0(wl$upfront), gbp0(wl$hardware), gbp0(wl$survey), gbp0(wl$install), gbp0(wl$annual), wl$years, gbp0(wl$npv), 100 * cost_v(inp, "discount_rate")),
            sprintf("- Estate (%d prisons and YOIs): whole-life %s; roll-out %s.", es$sites, gbp0(es$npv_all),
                    paste(sprintf("%d %d sites", es$schedule$year, es$schedule$new_sites), collapse = ", ")),
            if (length(cost_assumptions(inp))) sprintf("- NEEDS REVISION: still assumptions: %s.", paste(gsub("_", " ", cost_assumptions(inp)), collapse = ", "))) }
        else "- Run the Siting planner.",
        "", "## Commercialisation plan and route to market",
        "- Per-site package: site survey and siting plan from the digital twin; sensors at cost or reused through SAPIENT; an annual software subscription (fusion, alerts, evidence, model updates).",
        "- Route: MoJ / HMPPS procurement after the trial; SAPIENT lets prisons reuse sensors they own.",
        "", "## Risks, issues and next steps",
        { rd <- raid_df(raid_load()); op <- rd[rd$status != "closed", , drop = FALSE]
          if (nrow(op)) sprintf("- %s %s (%s, owner %s): %s", op$id, op$title, op$type, op$owner, op$mitigation) else "- No open items in the RAID log." },
        "", "## Items that still need revision", vapply(REVISION_ITEMS, function(x) sprintf("- %s: %s", x$area, x$text), "")), f)
    })
  })
}
