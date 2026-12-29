# modules/Data Processing Lab/data_lab/server.R

data_lab_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    st_col <- c(pass = MX$ok, warn = MX$warn, fail = MX$err)
    st_lab <- c(pass = "Pass", warn = "Attention", fail = "Problem")

    source_tables <- function(fixes) {
      if (identical(input$src, "up")) { tb <- dp_read_uploads(input$files); shiny::validate(need(length(tb) > 0, "Upload one or more CSV files, then run the pipeline.")); tb }
      else dp_make_extract(fixes = fixes, plant_identifier = isTRUE(input$plant))
    }
    res <- eventReactive(input$run, dp_run(source_tables(input$fixes %||% character(0))), ignoreNULL = FALSE)
    base <- eventReactive(input$run, if (!identical(input$src, "up")) dp_run(dp_make_extract(character(0), isTRUE(input$plant))) else NULL, ignoreNULL = FALSE)

    output$status <- renderUI({ r <- res(); s <- r$steps
      tagList(tags$div(style = "margin-bottom:6px;", if (identical(input$src, "up")) tags$span(class = "mx-src", "YOUR EXTRACT") else tags$span(class = "mx-sim", "SYNTHETIC EXTRACT 02"),
                       tags$span(class = "mx-muted", sprintf("  run at %s", format(r$run_at, "%H:%M:%S")))),
        lapply(seq_len(nrow(s)), function(i) tags$div(class = "mx-status", mx_badge(st_lab[[s$status[i]]], st_col[[s$status[i]]]), tags$b(s$step[i], ": "), s$headline[i]))) })

    output$inv <- renderUI({ x <- res()$inventory; mx_table(data.frame(Table = paste0("<code>", x$Table, "</code>"), Rows = ifelse(is.na(x$Rows), "\u2013", format(x$Rows, big.mark = ",")),
      Columns = ifelse(is.na(x$Columns), "\u2013", x$Columns), Status = ifelse(x$Status == "Received", x$Status, paste0("<b>", x$Status, "</b>")), check.names = FALSE)) })
    output$scan <- renderUI({ x <- res()$scan
      if (!nrow(x)) mx_callout("No values matching email, UK phone, NHS number, postcode or web-link patterns in any text column.", "ok")
      else tagList(mx_callout("Identifier patterns found. Stop, do not share the extract, and report it to the controller.", "warn"),
                   mx_table(data.frame(Table = x$Table, Column = paste0("<code>", x$Column, "</code>"), Pattern = x$Pattern, `Values matching` = x$Values, check.names = FALSE))) })

    output$lk_plot <- renderPlotly({ x <- res()$linkage; req(!is.null(x)); x <- x[order(x$`Orphaned %`), ]
      plot_ly(y = factor(x$Relationship, levels = x$Relationship), x = x$Linked, type = "bar", orientation = "h", name = "linked", marker = list(color = "#276B55")) %>%
        add_trace(x = x$Orphaned, name = "orphaned", marker = list(color = "#B23B22")) %>% mx_layout(xt = "rows") %>% plotly::layout(barmode = "stack") })
    output$lk_tab <- renderUI({ x <- res()$linkage; req(!is.null(x)); mx_table(x) })

    output$prof <- renderUI({ x <- res()$profile
      x <- x[x$`Placeholder dates` > 0 | (!is.na(x$`Zeros meaning 'not entered'`) & x$`Zeros meaning 'not entered'` > 0) | (!is.na(x$`Out of range`) & x$`Out of range` > 0) | x$`Missing %` == 100, ]
      if (!nrow(x)) return(mx_callout("No column has placeholder dates, 'not entered' zeros, out-of-range values or is entirely empty.", "ok"))
      x$Column <- paste0("<code>", x$Column, "</code>"); x[is.na(x)] <- "\u2013"; mx_table(x) })
    output$cons <- renderUI({ x <- res()$consistency; if (is.null(x)) return(mx_callout("Not assessable with these tables.", "info"))
      mx_table(data.frame(Check = x$Check, Count = x$Count, Of = ifelse(is.na(x$Of), "\u2013", x$Of), check.names = FALSE)) })

    output$fu <- renderUI({ f <- res()$followup; if (is.null(f)) return(mx_callout("Needs an AspNetUsers table.", "info"))
      tagList(
        mx_kpi_row(mx_kpi(f$beta, "beta (non-test) accounts", MX$info), mx_kpi(f$consented, "with recorded research consent", if (f$consented) MX$ok else MX$err, sub = "HC-06"),
                   mx_kpi(dp_mask(f$after_birth), "joined after the birth", MX$warn), mx_kpi(ifelse(is.na(f$median_span), "\u2013", sprintf("%.1f days", f$median_span)), "median first-to-last record", MX$accent),
                   mx_kpi(ifelse(is.na(f$median_active), "\u2013", sprintf("%.1f", f$median_active)), "median active days", MX$accent)),
        mx_kpi_row(mx_kpi(dp_mask(f$six_total), "6-8 Week checks in the extract", MX$info), mx_kpi(dp_mask(f$six_scoreable), "scoreable after fail-closed rules", MX$ok),
                   mx_kpi(f$six_beta, "from beta users", if (f$six_beta) MX$ok else MX$err), mx_kpi(if (f$questionnaire_log) "present" else "absent", "questionnaire log (TM-01)", if (f$questionnaire_log) MX$ok else MX$err)),
        if (length(f$six_reasons)) mx_callout(paste0("<b>Scoring outcomes:</b> ", paste(names(table(f$six_reasons)), table(f$six_reasons), sep = ": ", collapse = "; "),
                                                    ". An unknown response code is never guessed: the assessment is 'unknown', not negative."), "info"),
        mx_callout(if (f$consented == 0) "No account has a recorded research consent, so nobody can yet be defined as analysable. This is a Matresa decision (HC-06), and it comes before any modelling or release."
                   else "Research consent is recorded; analyses can be restricted to consented accounts.", if (f$consented == 0) "warn" else "ok"),
        mx_callout("Fewer than five baseline/outcome pairs exist under these working definitions. This is not a validated prediction cohort.", "tip")) })

    output$fx_plot <- renderPlotly({ b <- base(); shiny::validate(need(!is.null(b), "The fix simulator runs on the synthetic source.")); a <- res()
      mb <- dp_metrics(b); ma <- dp_metrics(a)
      plot_ly(y = names(mb), x = as.numeric(mb), type = "bar", orientation = "h", name = "as delivered", marker = list(color = "#B0D4CC")) %>%
        add_trace(x = as.numeric(ma), name = "with selected fixes", marker = list(color = "#224B4D")) %>% mx_layout(xt = "count") %>% plotly::layout(barmode = "group", yaxis = list(autorange = "reversed")) })
    output$fx_tab <- renderUI({ b <- base(); req(!is.null(b)); a <- res(); mb <- dp_metrics(b); ma <- dp_metrics(a)
      fx <- input$fixes %||% character(0)
      tagList(if (!length(fx)) mx_callout("Select one or more fixes on the left and press <b>Run the pipeline</b>.", "info"),
        mx_table(data.frame(Metric = names(mb), `As delivered` = as.numeric(mb), `With fixes` = as.numeric(ma), Change = sprintf("%+d", as.integer(ma - mb)), check.names = FALSE)),
        if (length(fx)) tags$div(lapply(fx, function(k) { i <- DS_ISSUES[DS_ISSUES$id == k, ]
          if (nrow(i)) tags$div(class = "mx-status", mx_badge(k, MX$accent), tags$b(i$issue, ": "), i$change, tags$span(class = "mx-muted", paste0(" Owner: ", i$owner, ".")))
          else tags$div(class = "mx-status", mx_badge(k, MX$accent), DP_FIXES[[k]]) }))) })

    at <- reactive(dp_analysis_table(res(), input$pt))
    output$at_kpi <- renderUI({ x <- at(); req(!is.null(x))
      mx_kpi_row(mx_kpi(nrow(x), "pregnancies", MX$info), mx_kpi(sum(x$checkins_before_point), "check-ins usable as predictors", MX$ok),
                 mx_kpi(sum(x$checkins_excluded), "check-ins excluded (after the point)", MX$warn), mx_kpi(sum(x$outcome_6_8_weeks != "missing" & x$beta), "beta pregnancies with any 6-8 Week record", MX$err)) })
    output$at_tab <- renderUI({ x <- at(); req(!is.null(x)); mx_table(head(x, 25)) })
    output$at_dl <- downloadHandler(filename = function() paste0("analysis_table_", if (identical(input$src, "up")) "upload" else "synthetic", ".csv"),
                                    content = function(file) utils::write.csv(at(), file, row.names = FALSE))

    output$share <- renderUI({ r <- res()
      tagList(mx_callout("Shared files contain counts and field names only. Counts of people from 1 to 4 are written as '&lt;5'. Check each file before it leaves the analysis machine.", "info"),
              tags$ul(class = "mx-list", tags$li(tags$code("findings_log.csv"), " one line per finding"), tags$li(tags$code("inventory.csv"), " tables and rows"),
                      tags$li(tags$code("linkage_summary.csv"), " orphans per relationship, masked"), tags$li(tags$code("profile_columns.csv"), " missing, placeholders, zeros, ranges"),
                      tags$li(tags$code("consistency_check.csv")), tags$li(tags$code("manifest.json"), " snapshot time and row counts")),
              mx_table(head(dp_findings(r), 12))) })
    output$zip <- downloadHandler(filename = function() paste0("dp_shareable_outputs_", format(Sys.time(), "%Y%m%d_%H%M"), ".zip"),
                                  content = function(file) dp_share_zip(res(), file), contentType = "application/zip")
  })
}
