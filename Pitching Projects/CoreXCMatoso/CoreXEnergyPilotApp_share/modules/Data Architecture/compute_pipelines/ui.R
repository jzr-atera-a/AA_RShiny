# modules/Data Architecture/compute_pipelines/ui.R
# Six computations, each walked through the same seven stages, with an animated pipeline, the formula,
# the stage-by-stage decisions and headline figures from the simulated data.

pipe_kpis <- function(k) {
  N <- PN
  switch(k,
    baseline = list(c(fmt_pct(N$cv_hi), "Worst CV(RMSE) (limit 15%)"), c(fmt_pct(N$nmbe_hi, 2), "Worst |NMBE| (limit 5%)"),
                    c("6 of 6", "Units inside the limits"), c(fmt_int(N$n), "Days per unit")),
    quick = list(c(sum(!is.na(N$qs$saving_pct)), "Opportunities with a % saving"), c(fmt_usd_m(sum(N$qs$usd_yr, na.rm = TRUE)), "Value per year (all five)"),
                 c(fmt_pct(max(N$qs$saving_pct, na.rm = TRUE) / 100), "Largest unit saving"), c(sum(N$qs$confidence == "High"), "High confidence")),
    fuelcost = list(c(paste0("US$", fmt_int(N$cost_tni)), "Fuel cost per t Ni (last 30 days)"), c(paste0("US$", fmt_int(N$cost_tni_contr)), "If all gas were contracted"),
                    c(fmt_pct(N$cost_tni / N$cost_tni_contr - 1, 0), "Premium from the gas cut"), c("X16", "Screen check before display")),
    twin = list(c(fmt_pct(N$twin_before), "Mean CV(RMSE) before"), c(fmt_pct(N$twin_after), "Mean CV(RMSE) after"),
                c(paste(N$twin_pass, "of 6"), "Units passing"), c(TWIN$stats$shifts[1], "Shifts replayed per unit")),
    measure = list(c(N$cr$n_days, "Counted days"), c(fmt_pct(N$cr$result_pct / 100, 2), "Result (committed 1%)"),
                   c(fmt_pct(N$cr$fsu, 0), "Uncertainty (limit 50%)"), c(paste0("US$", fmt_int(N$cr$net)), "Net Savings")),
    route = list(c(fmt_pct(N$pot_in / 100), "Potential of changes in the pilot"), c(fmt_pct(N$fc78 / 100), "Forecast at 78% uptake"),
                 c(fmt_pct(N$pot_all / 100), "Potential of all families"), c(fmt_pct(max(0, 5 - N$fc78) / 100), "Gap to 5% at 78% uptake")))
}

pipe_tab <- function(k) {
  P <- PIPES[[k]]
  st <- data.frame(Stage = vapply(P$spec$steps, `[[`, "", "title"), `What happens and why` = vapply(P$spec$steps, `[[`, "", "why"),
                   check.names = FALSE, stringsAsFactors = FALSE)
  tabPanel(title = tagList(icon(P$icon), " ", P$short), br(),
    div(class = "slide-panel",
      span(class = "slide-pill", paste("DELIVERABLES", P$deliv)),
      tags$h3(P$spec$title),
      fluidRow(lapply(pipe_kpis(k), function(v) stat_block(v[1], v[2]))), br(),
      arch_block(P$spec),
      tags$h4("Formula", style = "color:#fff;"), formula_box(P$formula),
      tags$h4("The seven stages", style = "color:#fff;"), cx_table(st),
      concept_note(sim_badge(), " Figures come from the app's simulated data. Full analysis and charts: ", tags$strong(P$page), ".")))
}

compute_pipelines_ui <- function(id) {
  ns <- NS(id)
  cards <- lapply(names(PIPES), function(k) dcard(PIPES[[k]]$short,
    sprintf("<b>Deliverables:</b> %s<br><b>In the app:</b> %s<br><span style='font-family:monospace;color:#f5c26b;'>%s</span>",
            PIPES[[k]]$deliv, PIPES[[k]]$page, htmltools::htmlEscape(strsplit(PIPES[[k]]$formula, "\n")[[1]][1])), "#4a90e2"))
  tagList(
    page_header("project-diagram", "Calculation pipelines",
      "Six computations behind the deliverables, each walked through the same seven stages: question and rule, data in, checks and features, model or calculation, test, output and hand-off, monitor."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", contract_badge(), " ", ARCH_NOTE),
      do.call(tabsetPanel, c(list(id = ns("tabs")),
        list(tabPanel(title = tagList(icon("th"), " Side by side"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SAME SEVEN STAGES"),
            tags$h3("Every number the client pays for goes through a test before it is handed over"),
            cx_table(PIPE_SIDE),
            plotly::plotlyOutput(ns("tests"), height = "300px"),
            design_cards(cards)))),
        lapply(names(PIPES), pipe_tab),
        list(tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("ashrae2014", "evo2022", "evo2020", "touzani2019", "montgomery2019", "romero2022", "agreement_d2")))))))
    ))
}
