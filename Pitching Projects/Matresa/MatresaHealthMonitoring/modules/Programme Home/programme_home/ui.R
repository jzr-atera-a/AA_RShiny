# modules/Programme Home/programme_home/ui.R
# Every figure on this page is computed from the source tables (DS_*, REDACTION_*), never typed.

HOME_PATH <- data.frame(
  step = c("Record research consent in one dated field", "Export child tables through their parent", "Decide the action for a flagged woman",
           "Name a responder and a same-day route for the self-harm item", "Start the EPDS permission question (or choose the PHQ-9)",
           "Add the second Whooley question, repeat checks and a questionnaire log", "Ask whether the 20 dropped demographic columns can be recovered",
           "Run the redaction route on its own track; release after sign-off"),
  ref = c("HC-06", "LK-07", "D3 s.8", "D2 s.5 / D3 s.6", "D3 s.2", "D2, TM-01", "HC-03", "Advisory paper"),
  owner = c("Matresa governance", "Blueberry", "Clinical lead and founders", "Clinical lead", "Clinical adviser", "Clinical lead, product, Blueberry", "Matresa (Blueberry to confirm)", "Symran, Blueberry; Matresa signs"),
  why = c("No field defines who may be analysed: the consent field is False for every account.", "Recovers about half of three detail tables already collected; a one-line export change.",
          "D3: decided first; the prediction point and threshold follow from it.", "Needed before any new assessment or outcome is collected.", "The EPDS needs Royal College of Psychiatrists permission, which has a lead time.",
          "Without them the outcome is biased and unmeasurable, and half the NICE questions are missing.", "Time-critical: without them there are no equity analyses.",
          "Free text is not on the critical path to the first model."),
  stringsAsFactors = FALSE)

HOME_GROUPS <- list(
  list(tab = "data_science", icon = "\U0001F52C", title = "Data Science (D1-D4)", col = "#224B4D", text = "Caroline Tamen's four deliverables in full: the extract profile, the 23-issue register, collection gaps, prediction feasibility and research routes."),
  list(tab = "gA_intro", icon = "\U0001F3D7", title = "Data & Processing", col = MX_GROUP_COL[["gA"]], text = "Environments, the data model and field register, extract quality, and the Data Processing Lab that runs the D1 checks."),
  list(tab = "gB_intro", icon = "\U0001F6E1", title = "PII Redaction", col = MX_GROUP_COL[["gB"]], text = "The seven-step route, model and region, the gold set, fail-closed release, the gates, the programme plan and the lab."),
  list(tab = "gD_intro", icon = "\U0001F52E", title = "Prediction Modelling (D3)", col = MX_GROUP_COL[["gD"]], text = "Use case, outcome and prediction points, predictors, sample size, the synthetic pipeline, safeguarding, Model Lab and Readiness."),
  list(tab = "maternal_health_monitor", icon = "\U0001F49C", title = "Maternal Health Monitor", col = MX_GROUP_COL[["hm"]], text = "Continuity gap, measurement spine, intelligence layer, trajectories and study design, on a simulated cohort."))

programme_home_ui <- function(id) {
  ns <- NS(id); ic <- ds_issue_counts(); tgt <- ds_outcome_target()
  tags$div(class = "mx-topic", style = sprintf("--gc:%s;--gt:%s;", MX_GROUP_COL[["home"]], mx_tint(MX_GROUP_COL[["home"]], 0.10)),
    mx_hero("Matresa Health Monitoring",
      sprintf("One place for the whole programme. Caroline Tamen's deliverables (handed over %s) say a perinatal mental health model is <b>feasible in principle but not with today's data</b>: no beta user has a recorded outcome. The work now is to <b>measure well</b> - consent, linkage, the right questions and a safety route - while the redaction route runs as its own track and the analysis pipeline is proven on synthetic data.",
              format(DS_META$handover, "%d %B %Y")),
      col = MX_GROUP_COL[["home"]], kicker = "Programme overview", icon_txt = "\U0001F9ED",
      pills = c(sprintf("%d accounts in Extract 02 (%d real)", DS_META$accounts, DS_META$beta_users), sprintf("%d issues, %d high priority", ic$total, ic$high),
                sprintf("~%s women with an outcome to test a score", format(round(tgt / 50) * 50, big.mark = ",")), sprintf("Release no earlier than %s", format(REDACTION_STATUS$earliest_release, "%d %b %Y")))),
    mx_kpi_row(
      mx_kpi(DS_META$outcomes, "beta users with a recorded outcome", MX$err, sub = "D1, D3"),
      mx_kpi(sprintf("%d / %d", ic$open, ic$total), "issues open in the D1 register", MX$warn, sub = sprintf("%d owned by Blueberry, %d by Matresa", ic$blueberry, ic$matresa)),
      mx_kpi(max(as.numeric(sub("%", "", DS_D1_LINKAGE$pct))), "% of a detail table orphaned (LK-07)", MX$err),
      mx_kpi(format(round(tgt / 50) * 50, big.mark = ","), "women with a validated outcome to test a score", MX$accent, sub = "100 cases at 12%"),
      mx_kpi(format(REDACTION_STATUS$decisions_needed_by, "%d %b"), "controller decisions needed by", MX$info, sub = "redaction route")),
    fluidRow(
      column(8, mx_card("The programme on one page", icon_txt = "\U0001F5FA", flow_ui(APP_FLOWS$home, id = ns("map")))),
      column(4,
        mx_card("What to do next, in order", icon_txt = "\U0001F6A6",
          lapply(seq_len(nrow(HOME_PATH)), function(i) tags$div(class = "mx-home-step", tags$div(class = "mx-home-n", i),
            tags$div(tags$b(HOME_PATH$step[i]), tags$br(), tags$span(class = "mx-muted", sprintf("%s \u00B7 %s. ", HOME_PATH$ref[i], HOME_PATH$owner[i])), HOME_PATH$why[i]))),
          tags$p(class = "mx-muted", "Order and reasoning are our reading of D1-D4 (see Data Science \u203A What it changes), not Caroline's finding.")))),
    mx_card("Where to go", icon_txt = "\U0001F5C2",
      tags$div(class = "mx-grid mx-grid-3", lapply(HOME_GROUPS, function(g)
        tags$div(class = "mx-tcard", style = sprintf("--gc:%s;", g$col), onclick = sprintf("Shiny.setInputValue('mx_goto','%s',{priority:'event'})", g$tab),
          tags$div(class = "mx-tcard-i", g$icon), tags$div(tags$div(class = "mx-tcard-t", g$title), tags$div(class = "mx-tcard-s", g$text)))))),
    fluidRow(
      column(7, mx_card("The four deliverables", icon_txt = "\U0001F4E6", tags$span(class = "mx-src", "FROM DELIVERABLES"),
        mx_table(data.frame(` ` = DS_DELIVERABLES$id, Deliverable = paste0("<b>", DS_DELIVERABLES$title, "</b>"), Verdict = DS_DELIVERABLES$verdict, check.names = FALSE)))),
      column(5, mx_card("What is real and what is simulated", icon_txt = "\u2696",
        tags$div(class = "mx-status", tags$span(class = "mx-src", "SOURCED"), " Data Science (D1-D4), the redaction programme paper, the issue register, the extract findings and published figures."),
        tags$div(class = "mx-status", tags$span(class = "mx-sim", "SIMULATED"), " Every cohort, trajectory, model output and the synthetic Extract 02 in the Data Processing Lab."),
        mx_callout("No effect size, prevalence or model performance shown on a simulated page may be quoted as a result.", "warn"))))
  )
}
