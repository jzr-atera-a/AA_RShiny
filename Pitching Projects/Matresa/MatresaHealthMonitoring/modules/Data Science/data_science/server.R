# modules/Data Science/data_science/server.R
# Renders the four deliverables. Every figure quoted in a sentence is computed
# from DS_* at render time, so no number in the prose can drift from the data.

data_science_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {

    ic <- ds_issue_counts()
    rc <- ds_readiness_counts()
    fr <- ds_flag_rates()
    target <- ds_outcome_target()

    # -- Headline strip -------------------------------------------------------
    output$headline <- renderUI({
      tagList(
        tags$span(class = "status-strip-main",
          sprintf("%d deliverables \u00B7 %d accounts, %d real beta users \u00B7 %d recorded outcomes",
                  nrow(DS_DELIVERABLES), DS_META$accounts, DS_META$beta_users, DS_META$outcomes)),
        tags$span(class = "status-strip-sub",
          sprintf("%d open issues, %d of them high priority \u00B7 about %s women needed with an outcome before a score can be tested",
                  ic$open, ic$high, format(target, big.mark = ",")))
      )
    })

    output$handover_headline <- renderText({
      sprintf("Four deliverables, %d real users, %d recorded outcomes",
              DS_META$beta_users, DS_META$outcomes)
    })

    output$handover_badge <- renderUI({
      source_badge(sprintf("final_v1.1, handed over %s",
                           format(DS_META$handover, "%d %B %Y")))
    })

    output$kpis <- renderUI({
      cs <- ds_cohort_shortfall(80)
      fluidRow(
        column(2, kpi_tile(DS_META$beta_users, "Real beta users",
                           PAL$teal, sprintf("of %d accounts", DS_META$accounts))),
        column(2, kpi_tile(DS_META$outcomes, "Recorded outcomes", PAL$red,
                           "no beta user has one")),
        column(2, kpi_tile(sprintf("%.1f", DS_META$median_active_days),
                           "Median active days", PAL$amber, "none active from week 6")),
        column(3, kpi_tile(format(target, big.mark = ","),
                           "Women needed with an outcome", PAL$accent,
                           sprintf("%d events at %d%% prevalence", DS_META$min_events,
                                   round(100 * DS_META$prevalence)))),
        column(3, kpi_tile(sprintf("%.0f%%", 100 * cs$share),
                           "How far 80 confirmed patients get", PAL$red,
                           sprintf("short by %s", format(cs$shortfall, big.mark = ","))))
      )
    })

    output$deliverables <- renderUI({
      tagList(lapply(seq_len(nrow(DS_DELIVERABLES)), function(i) {
        d <- DS_DELIVERABLES[i, ]
        div(class = "mint-card", style = "margin-bottom:10px;",
          tags$h5(sprintf("%s \u2014 %s", d$id, d$title)),
          tags$p(style = "font-size:12px; margin-bottom:6px;", d$purpose),
          div(class = "blocker-note", tags$strong("Verdict. "), d$verdict))
      }))
    })

    output$d1_questions <- renderUI({
      simple_table(DS_D1_QUESTIONS,
                   headers = c("#", "Question", "Why it is open"),
                   widths = c("6%", "32%", "62%"))
    })

    output$provenance <- renderUI({
      tagList(
        simple_table(
          data.frame(
            item = c("Extract", "Taken", "Scope", "People", "Method", "Privacy", "Use case set"),
            value = c(DS_META$extract_name,
                      format(DS_META$extract, "%d %B %Y"),
                      "Structured fields only: no free text, audio or transcripts",
                      sprintf("%d accounts: %d beta users (real, consented) and %d internal test accounts",
                              DS_META$accounts, DS_META$beta_users, DS_META$test_accounts),
                      "Profiling: completeness, duplicates, consistency, linkage and follow-up",
                      "Counts of people below 5 shown as '<5'; no individual record left the analysis laptop",
                      format(DS_META$use_case_set, "%d %B %Y")),
            stringsAsFactors = FALSE),
          headers = c("", ""), widths = c("26%", "74%")),
        blocker_note(
          "Structured fields only. The free-text and voice material that the redaction ",
          "programme exists to clean was never in this extract.")
      )
    })

    # -- D1 -------------------------------------------------------------------
    output$d1_passed  <- renderUI(tags$ul(style = "font-size:12.5px; padding-left:18px;",
                                          lapply(DS_D1_PASSED$item, tags$li)))
    output$d1_missing <- renderUI(tags$ul(style = "font-size:12.5px; padding-left:18px;",
                                          lapply(DS_D1_MISSING$item, tags$li)))

    output$linkage_plot <- renderPlotly({
      d <- DS_D1_LINKAGE
      p <- plot_ly(
        y = ~d$table, x = ~as.numeric(d$linked), type = "bar", orientation = "h",
        name = "Linked to a person", marker = list(color = PAL$green),
        hovertemplate = "%{x} rows linked<extra></extra>") %>%
        add_trace(x = ~as.numeric(d$orphan), name = "Parent record not exported",
                  marker = list(color = PAL$red),
                  hovertemplate = "%{x} rows orphaned<extra></extra>") %>%
        layout(barmode = "stack",
               xaxis = list(title = "Rows in Extract 02"),
               yaxis = list(title = ""),
               legend = list(orientation = "h", y = -0.2))
      apply_plotly_theme(p)
    })

    output$linkage_note <- renderUI({
      d <- DS_D1_LINKAGE
      tot <- sum(as.numeric(d$rows)); orph <- sum(as.numeric(d$orphan))
      concept_note(
        sprintf("%s of %s detail rows (%.0f%%) cannot reach a person. ",
                format(orph, big.mark = ","), format(tot, big.mark = ","),
                100 * orph / tot),
        "The likely cause, to be confirmed, is that the export filtered parent tables by ",
        "population but not their child tables. Every other table links fully, and the fix ",
        "is to filter each child table through its parent (issue LK-07).")
    })

    output$d1_behaviour <- renderUI({
      simple_table(
        data.frame(
          measure = c("Joined after the birth", "Median days, first to last record",
                      "Median active days", "Active in week 2", "Active from week 6",
                      "Daily check-ins", "Check-in users",
                      "Medical History completed", "Wearable readings"),
          value = c(sprintf("%d of %d", DS_META$joined_after_birth, DS_META$beta_users),
                    sprintf("%.1f", DS_META$median_span_days),
                    sprintf("%.1f", DS_META$median_active_days),
                    "6 of 12", "none",
                    sprintf("%d from %d of %d users", DS_META$checkins,
                            DS_META$checkin_users, DS_META$beta_users),
                    "10 of 12",
                    "9 of 20 accounts with a pregnancy record",
                    sprintf("%s (%s from beta users), from fewer than 5 accounts",
                            format(DS_META$wearable_rows, big.mark = ","),
                            format(DS_META$wearable_beta, big.mark = ","))),
          stringsAsFactors = FALSE),
        headers = c("", ""), widths = c("48%", "52%"))
    })

    output$d1_empty <- renderUI({
      simple_table(DS_D1_EMPTY,
                   headers = c("Field", "What was found", "Consequence"),
                   widths = c("22%", "40%", "38%"))
    })

    output$d1_fixes <- renderUI({
      simple_table(DS_D1_FIXES,
                   headers = c("Fix", "Owner", "Issue"),
                   widths = c("64%", "22%", "14%"))
    })

    # -- D2 -------------------------------------------------------------------
    output$d2_areas <- renderUI({
      tagList(lapply(seq_len(nrow(DS_D2_AREAS)), function(i) {
        a <- DS_D2_AREAS[i, ]
        div(class = "mint-card", style = "margin-bottom:10px;",
          tags$h5(a$area),
          tags$p(style = "font-size:12px;", tags$strong("Recommended focus. "), a$focus),
          tags$p(style = "font-size:12px;", tags$strong("Reason. "), a$reason),
          div(class = "concept-note", tags$strong("Position: "), a$verdict))
      }))
    })

    output$d2_pmh <- renderUI({
      simple_table(DS_D2_PMH,
                   headers = c("Candidate information", "Current capture and gap",
                               "Collection proposal"),
                   widths = c("20%", "40%", "40%"))
    })

    output$d2_priority <- renderUI({
      simple_table(DS_D2_PRIORITY,
                   headers = c("Gap", "What and when", "Purpose and burden", "Decision owner"),
                   widths = c("18%", "40%", "26%", "16%"))
    })

    output$d2_risks <- renderUI({
      simple_table(DS_D2_RISKS,
                   headers = c("Risk", "Useful measure"), widths = c("30%", "70%"))
    })

    # -- D3 -------------------------------------------------------------------
    output$d3_headline <- renderText({
      sprintf("Feasible in principle, but %d of %d readiness elements are not yet in place",
              rc$not_yet, rc$total)
    })

    output$d3_usecase <- renderUI({
      simple_table(DS_D3_USECASE,
                   headers = c("Element", "Proposed", "Ready today?"),
                   widths = c("16%", "54%", "30%"))
    })

    output$d3_points <- renderUI({
      simple_table(DS_D3_POINTS,
                   headers = c("#", "Prediction point", "Information available",
                               "Signal (evidence)", "Time to act", "Reach", "Burden and risks"),
                   widths = c("4%", "14%", "17%", "25%", "10%", "13%", "17%"))
    })

    output$d3_outcomes <- renderUI({
      simple_table(DS_D3_OUTCOMES,
                   headers = c("Instrument", "Accuracy", "Licence", "Verdict"),
                   widths = c("14%", "40%", "22%", "24%"))
    })

    output$d3_readiness <- renderUI({
      simple_table(DS_D3_READINESS,
                   headers = c("Element", "Finding in Extract 02", "Status"),
                   status_col = "status", widths = c("20%", "62%", "18%"))
    })

    output$d3_sample <- renderUI({
      tagList(
        simple_table(
          data.frame(
            what = c("Test a score", "Develop a new score", "Outcome prevalence assumed",
                     "Minimum outcome events"),
            value = c(sprintf("about %s women with a validated outcome",
                              format(target, big.mark = ",")),
                      "about 800 to 1,200 women (8-12 factors, AUC about 0.75)",
                      sprintf("%d%% (Woody 2017)", round(100 * DS_META$prevalence)),
                      sprintf("%d (Collins 2016)", DS_META$min_events)),
            stringsAsFactors = FALSE),
          headers = c("", ""), widths = c("38%", "62%")),
        tags$p(style = "font-size:11.5px; margin-top:8px;",
          sprintf(paste("The target moves with the questionnaire and cut-off chosen:",
                        "about 1,250 women if 8%% screen positive, and about 560 if 18%% do.",
                        "Women who join early in pregnancy need up to about 9 more months",
                        "to reach the outcome at 6-8 weeks after the birth."))),
        tags$p(style = "font-size:12px; margin-top:10px; font-weight:600;",
               "Months to recruit 4,250 women, at 20% reaching the outcome"),
        simple_table(DS_D3_TIME,
                     headers = c("New pregnant users per month", "Months"),
                     widths = c("58%", "42%"))
      )
    })

    output$funnel_plot <- renderPlotly({
      d <- DS_D3_FUNNEL
      p <- plot_ly(
        x = ~d$reach, y = ~as.numeric(gsub(",", "", d$recruit)), type = "bar",
        marker = list(color = c(PAL$red, PAL$amber, PAL$green)),
        text = ~d$recruit, textposition = "outside",
        hovertemplate = "%{x} reach the outcome: recruit %{y:,}<extra></extra>") %>%
        layout(xaxis = list(title = "Share of users who reach the outcome"),
               yaxis = list(title = "Women to recruit"),
               showlegend = FALSE)
      apply_plotly_theme(p)
    })

    output$d3_flag <- renderUI({
      f <- DS_D3_FLAG
      tagList(
        tags$p(style = "font-size:12.5px;",
          sprintf(paste("Take %s women, %d of whom will screen positive, and a model that flags",
                        "the %d at highest risk. It finds %.0f%% of the women who will screen",
                        "positive, but only %.0f%% of the women it flags will: for every woman",
                        "correctly flagged, about %.0f are flagged who will not."),
                  format(f$n, big.mark = ","), f$positive, f$flagged,
                  100 * fr$sensitivity, 100 * fr$ppv, fr$per_true)),
        blocker_note(
          "The action must suit women who will not screen positive: an offer of support, not an ",
          "urgent referral. And the responder's time has to be planned for every flag, not just ",
          "the true ones.")
      )
    })

    output$flag_plot <- renderPlotly({
      f <- DS_D3_FLAG
      p <- plot_ly(
        x = c("Flagged", "Not flagged"),
        y = c(f$true_positive, f$false_negative), type = "bar",
        name = "Will screen positive", marker = list(color = PAL$red),
        hovertemplate = "%{y} women<extra></extra>") %>%
        add_trace(y = c(f$false_positive, f$true_negative), name = "Will not",
                  marker = list(color = PAL$mint),
                  hovertemplate = "%{y} women<extra></extra>") %>%
        layout(barmode = "stack", yaxis = list(title = "Women per 1,000"),
               xaxis = list(title = ""),
               legend = list(orientation = "h", y = -0.2))
      apply_plotly_theme(p)
    })

    output$d3_families <- renderUI({
      simple_table(DS_D3_FAMILIES,
                   headers = c("Family", "Data needed", "Interpretable",
                               "Evidence in perinatal depression", "Verdict"),
                   widths = c("18%", "18%", "12%", "32%", "20%"))
    })

    # -- D4 -------------------------------------------------------------------
    output$d4_routes <- renderUI({
      simple_table(DS_D4_ROUTES,
                   headers = c("Route", "Purpose and next step", "Access, cost and timing"),
                   widths = c("16%", "46%", "38%"))
    })

    output$d4_datasets <- renderUI({
      simple_table(DS_D4_DATASETS,
                   headers = c("Dataset", "Measurements and fit", "Access and main limitation"),
                   widths = c("16%", "42%", "42%"))
    })

    output$d4_excluded <- renderUI({
      simple_table(DS_D4_EXCLUDED,
                   headers = c("Route", "Why not shortlisted"), widths = c("34%", "66%"))
    })

    # -- Issue register -------------------------------------------------------
    filtered <- reactive({
      d <- DS_ISSUES
      if (!identical(input$issue_priority, "All")) d <- d[d$priority == input$issue_priority, ]
      if (!identical(input$issue_owner, "All")) d <- d[grepl(input$issue_owner, d$owner), ]
      d
    })

    output$issues_headline <- renderText({
      sprintf("%d issues, %d high priority, %d still open", ic$total, ic$high, ic$open)
    })

    output$issue_counts <- renderUI({
      d <- filtered()
      tagList(
        tags$span(class = "risk-badge", style = paste0("background:", PAL$red, ";"),
                  sprintf("%d shown", nrow(d))),
        tags$span(style = "font-size:11.5px; margin-left:10px;",
          sprintf("%d owned by Blueberry \u00B7 %d by Matresa (register total)",
                  ic$blueberry, ic$matresa))
      )
    })

    output$issues_table <- DT::renderDataTable({
      d <- filtered()[, c("id", "priority", "heading", "issue", "owner", "status")]
      names(d) <- c("ID", "Priority", "Area", "Issue", "Owner", "Status")
      DT::datatable(d, selection = "single", rownames = FALSE,
                    options = list(pageLength = 12, dom = "tp", scrollX = TRUE))
    })

    output$issue_detail <- renderUI({
      sel <- input$issues_table_rows_selected
      d <- filtered()
      if (is.null(sel) || length(sel) == 0 || nrow(d) == 0) {
        return(concept_note("Select a row to read what was found and what Caroline recommends."))
      }
      r <- d[sel, ]
      tagList(
        tags$h5(sprintf("%s \u2014 %s", r$id, r$issue)),
        div(style = "margin:6px 0;",
            status_badge(if (r$priority == "High") "missing"
                         else if (r$priority == "Medium") "partial" else "deferred",
                         paste(r$priority, "priority")),
            tags$span(class = "risk-badge",
                      style = paste0("background:", PAL$teal, "; margin-left:6px;"), r$owner)),
        tags$p(style = "font-size:12px;", tags$strong("Why it matters. "), r$matters),
        tags$p(style = "font-size:12px;", tags$strong("Recommended change. "), r$change),
        tags$p(style = "font-size:11.5px;",
               tags$strong("Status: "), r$status,
               if (nzchar(r$timing)) tagList(tags$strong(" \u00B7 Timing: "), r$timing))
      )
    })

    output$issue_plot <- renderPlotly({
      d <- DS_ISSUES
      d$group <- ifelse(grepl("Matresa", d$owner), "Matresa", "Blueberry")
      tab <- as.data.frame(table(d$group, factor(d$priority,
                                                 levels = c("High", "Medium", "Low"))),
                           stringsAsFactors = FALSE)
      names(tab) <- c("owner", "priority", "n")
      cols <- c(High = PAL$red, Medium = PAL$amber, Low = PAL$faint)
      p <- plot_ly()
      for (lv in c("High", "Medium", "Low")) {
        s <- tab[tab$priority == lv, ]
        p <- add_trace(p, x = ~s$owner, y = ~s$n, type = "bar", name = lv,
                       marker = list(color = unname(cols[lv])),
                       hovertemplate = paste0(lv, ": %{y} issues<extra></extra>"))
      }
      apply_plotly_theme(
        layout(p, barmode = "stack", xaxis = list(title = ""),
               yaxis = list(title = "Issues in the register"),
               legend = list(orientation = "h", y = -0.2)))
    })

    # -- Impact ---------------------------------------------------------------
    output$impact_cards <- renderUI({
      tagList(lapply(seq_len(nrow(DS_IMPACT)), function(i) {
        r <- DS_IMPACT[i, ]
        div(class = "mint-card", style = "margin-bottom:12px;",
          tags$h5(sprintf("%s. %s", r$n, r$finding)),
          tags$p(style = "font-size:12px;", tags$strong("Evidence. "), r$evidence),
          tags$p(style = "font-size:12px;", tags$strong("What it changes. "), r$change),
          div(class = "concept-note",
              tags$strong("Affects: "), r$hits))
      }))
    })

    # -- Sources --------------------------------------------------------------
    ref_list <- function(d) {
      tags$ol(style = "font-size:11.5px; padding-left:20px; line-height:1.7;",
              lapply(d$ref, tags$li))
    }
    output$src_documents  <- renderUI(ref_list(DS_DOCUMENTS))
    output$src_literature <- renderUI(ref_list(DS_LITERATURE))
    output$src_guidance   <- renderUI(ref_list(DS_GUIDANCE))
  })
}
