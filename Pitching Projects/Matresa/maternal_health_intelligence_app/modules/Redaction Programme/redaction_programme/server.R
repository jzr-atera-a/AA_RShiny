# modules/Redaction Programme/redaction_programme/server.R

redaction_programme_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # The two dates that govern the whole plan.
    milestones <- data.frame(
      date   = c(REDACTION_STATUS$decisions_needed_by, REDACTION_STATUS$earliest_release),
      label  = c("decisions due 16 Jan", "release week 26 Jan"),
      colour = c("#C4452C", "#276B55"),
      stringsAsFactors = FALSE
    )

    # ══════════════════════════════════════════════════════════════════════
    # 1 — ROUTE & OBJECTIVES
    # ══════════════════════════════════════════════════════════════════════

    output$roles_cards <- renderUI({
      r <- REDACTION_ROLES
      cols <- c("#224B4D", "#D96A28", "#276B55", "#5A726D")
      fluidRow(lapply(seq_len(nrow(r)), function(i) {
        column(3,
          div(class = "mint-card", style = paste0("border-left:4px solid ", cols[i], ";"),
            tags$h5(style = "color:#22403E; margin-top:0;", r$role[i]),
            p(style = "font-size:12px; color:#2E6F66; margin-bottom:6px;",
              tags$strong(r$who[i])),
            p(style = "font-size:11.5px; margin-bottom:0;", r$does[i])))
      }))
    })

    output$feedback_list <- renderUI({
      f <- REDACTION_FEEDBACK
      tagList(lapply(seq_len(nrow(f)), function(i) {
        col <- STATUS_COLOURS[[f$verdict[i]]]
        div(style = paste0("background:rgba(34,64,62,0.045); border-left:3px solid ", col,
                           "; border-radius:6px; padding:9px 12px; margin-bottom:8px;"),
            div(style = "display:flex; align-items:flex-start; gap:8px;",
                tags$span(style = paste0("font-weight:700; color:", col, "; font-size:13px;"),
                          f$n[i], "."),
                div(
                  tags$strong(style = "color:#22403E; font-size:12.5px;", f$point[i]),
                  tags$div(style = "font-size:11.5px; color:#55736E; margin-top:3px;",
                           f$detail[i]))))
      }))
    })

    output$objectives_table <- renderUI({
      o <- REDACTION_OBJECTIVES
      tagList(lapply(seq_len(nrow(o)), function(i) {
        div(class = "mint-card", style = "margin-bottom:7px; padding:9px 11px;",
            tags$div(style = "display:flex; gap:8px; align-items:flex-start;",
              tags$span(class = "risk-badge",
                        style = "background:#224B4D;",
                        paste0("O", o$n[i])),
              div(
                tags$div(style = "font-size:12px; color:#22403E; font-weight:600;", o$objective[i]),
                tags$div(style = "font-size:11px; color:#5A726D; margin-top:4px;",
                         icon("ruler"), " ", o$measure[i]))))
      }))
    })

    output$route_steps <- renderUI({
      r <- REDACTION_ROUTE
      # Two rows of four and three, so seven steps read left to right on a
      # normal screen without shrinking to nothing.
      step_box <- function(i) {
        column(3,
          div(style = paste0(
                "background:#FFFFFF;",
                " border:1px solid rgba(238,113,89,0.4); border-radius:8px;",
                " padding:11px; margin-bottom:9px; min-height:112px;"),
            div(style = paste0("display:inline-block; width:22px; height:22px; border-radius:50%;",
                               " background:#C4452C; color:#fff; text-align:center;",
                               " line-height:22px; font-weight:700; font-size:12px;"),
                r$step[i]),
            tags$div(style = "color:#22403E; font-weight:700; font-size:12.5px; margin-top:6px;",
                     r$name[i]),
            tags$div(style = "font-size:11px; color:#55736E; margin-top:4px; line-height:1.4;",
                     r$detail[i])))
      }
      tagList(
        fluidRow(lapply(1:4, step_box)),
        fluidRow(lapply(5:7, step_box))
      )
    })

    output$settings_table <- renderUI({
      s <- REDACTION_SETTINGS
      df <- data.frame(Setting = s$setting, Recommendation = s$recommendation,
                       stringsAsFactors = FALSE)
      tagList(
        tags$h5(style = "color:#22403E;", "Model, region and logging"),
        simple_table(df, headers = c("Setting", "Recommendation"),
                     widths = c("28%", "72%")),
        p(style = "font-size:11.5px; color:#9A5F12; margin-top:6px;",
          icon("triangle-exclamation"), " Model IDs starting ", tags$code("eu."), " or ",
          tags$code("global."), " can process data outside the UK. Use the bare in-region ID ",
          "only, and block the others in the IAM policy.")
      )
    })

    output$link_panel <- renderUI({
      div(class = "mint-card",
        p(style = "font-size:12.5px; margin-bottom:8px;", REDACTION_TO_PREDICTION),
        p(style = "font-size:12px; color:#2E6F66; margin-bottom:0;",
          icon("arrow-right"), " In short: redaction does not change the timeline for a ",
          "validated model. It removes one gate on the way."))
    })

    # ══════════════════════════════════════════════════════════════════════
    # 2 — ROUTE PLAN
    # ══════════════════════════════════════════════════════════════════════

    output$gantt_redaction <- plotly::renderPlotly({
      gantt_plot(REDACTION_GANTT,
                 colours = GANTT_STREAM_COLOURS,
                 milestones = milestones,
                 bar_width = 18)
    })

    output$gantt_legend_note <- renderUI({
      g <- REDACTION_GANTT
      span_days <- as.numeric(max(g$end) - min(g$start)) + 1
      crit <- sum(g$critical)
      fluidRow(
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "font-size:22px;", nrow(g)),
          div(class = "stat-label", "Scheduled steps"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "font-size:22px; color:#B23B22;", crit),
          div(class = "stat-label", "On the critical path to release"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "font-size:22px;", span_days),
          div(class = "stat-label", "Days from first step to last"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "font-size:22px; color:#9A5F12;", "20"),
          div(class = "stat-label", "Days the controller decisions run")))
      )
    })

    output$schedule_table <- renderUI({
      s <- REDACTION_SCHEDULE
      df <- data.frame(
        When = s$when,
        Step = s$step,
        Carried = s$carried_out_by,
        Reviewed = s$reviewed_by,
        Done = s$done_when,
        stringsAsFactors = FALSE
      )
      simple_table(df,
                   headers = c("When", "Step", "Carried out by", "Reviewed by", "Done when"),
                   widths = c("11%", "36%", "17%", "9%", "27%"))
    })

    output$gantt_programme <- plotly::renderPlotly({
      w <- WORKSTREAMS
      df <- data.frame(
        task = paste0(w$id, " ", w$workstream),
        start = w$start, end = w$end,
        owner = w$people, stream = w$stream,
        stringsAsFactors = FALSE
      )
      gantt_plot(df, colours = WORKSTREAM_STREAM_COLOURS,
                 milestones = milestones, bar_width = 15)
    })

    # ══════════════════════════════════════════════════════════════════════
    # 3 — ISSUES & RISKS
    # ══════════════════════════════════════════════════════════════════════

    output$issue_tiles <- renderUI({
      i <- REDACTION_ISSUES
      blocking <- sum(i$blocks_live_text)
      matresa <- sum(grepl("Matresa", i$owner))
      earliest <- min(i$needed_by)
      fluidRow(
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "color:#B23B22;", blocking),
          div(class = "stat-label", "Block live text"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "color:#9A5F12;", nrow(i) - blocking),
          div(class = "stat-label", "Can close in parallel with testing"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "color:#2E6F66;", matresa),
          div(class = "stat-label", "Need a Matresa decision"))),
        column(3, div(class = "metric-box",
          div(class = "stat-number", style = "color:#276B55;",
              format(earliest, "%d %b")),
          div(class = "stat-label", "First deadline")))
      )
    })

    output$issues_table <- renderUI({
      i <- REDACTION_ISSUES
      rows <- lapply(seq_len(nrow(i)), function(k) {
        blocks <- i$blocks_live_text[k]
        tags$tr(
          tags$td(tags$strong(style = paste0("color:", if (blocks) "#B23B22" else "#2E6F66", ";"),
                              i$id[k])),
          tags$td(tags$strong(style = "color:#22403E;", i$issue[k]),
                  tags$div(style = "font-size:11.5px; color:#55736E; margin-top:3px;",
                           i$resolution[k])),
          tags$td(style = "font-size:11.5px;", i$owner[k]),
          tags$td(tags$span(class = "risk-badge",
                            style = paste0("background:", if (blocks) "#C4452C" else "#224B4D", ";"),
                            format(i$needed_by[k], "%d %b")))
        )
      })
      tagList(
        tags$table(class = "table table-condensed",
          tags$thead(tags$tr(tags$th("#"), tags$th("Issue and proposed resolution"),
                             tags$th("Owner"), tags$th("Needed by"))),
          do.call(tags$tbody, rows)),
        p(style = "font-size:11.5px; color:#B23B22; margin-top:6px;",
          icon("ban"), " I1 to I4 block live text. Until they are closed, testing continues on ",
          "fictitious data only.")
      )
    })

    output$issue_deadlines <- plotly::renderPlotly({ issue_deadline_plot() })

    output$risk_matrix <- plotly::renderPlotly({ risk_matrix_plot(REDACTION_RISKS) })

    output$risk_key <- renderUI({
      r <- REDACTION_RISKS
      act <- risk_needs_action(r$likelihood, r$impact)
      div(style = "margin-top:8px;",
        p(style = "font-size:11.5px; color:#55736E; margin-bottom:5px;",
          tags$strong(style = "color:#C4452C;", sum(act)), " of ", nrow(r),
          " risks sit in the shaded cells and need action before release."),
        div(style = "display:flex; flex-wrap:wrap; gap:5px;",
          lapply(seq_len(nrow(r)), function(i)
            tags$span(class = "risk-badge",
                      style = paste0("background:", if (act[i]) "#C4452C" else "#F5EFE6",
                                     "; font-size:10px;"),
                      paste0(r$id[i], " ", r$risk[i])))))
    })

    output$risk_table <- renderUI({
      r <- REDACTION_RISKS
      act <- risk_needs_action(r$likelihood, r$impact)
      ord <- order(-(r$likelihood + r$impact))
      rows <- lapply(ord, function(k) {
        tags$tr(
          tags$td(tags$strong(style = paste0("color:", if (act[k]) "#B23B22" else "#2E6F66", ";"),
                              r$id[k]),
                  tags$div(style = "font-size:11px; color:#55736E; margin-top:2px;", r$risk[k])),
          tags$td(style = "font-size:11.5px;", r$mitigation[k]),
          tags$td(style = "font-size:11.5px;", r$owner[k])
        )
      })
      tags$table(class = "table table-condensed",
        tags$thead(tags$tr(tags$th("Risk"), tags$th("Mitigation"), tags$th("Owner"))),
        do.call(tags$tbody, rows))
    })

    # ══════════════════════════════════════════════════════════════════════
    # 4 — DISTRIBUTION OF WORK
    # ══════════════════════════════════════════════════════════════════════

    output$raci_grid <- plotly::renderPlotly({ raci_plot() })

    output$raci_key <- renderUI({
      div(style = "display:flex; flex-wrap:wrap; gap:8px; margin-top:8px;",
        lapply(names(RACI_CODES), function(k) {
          if (k == "-") return(NULL)
          tags$span(class = "risk-badge",
                    style = paste0("background:", RACI_COLOURS[[k]], ";",
                                   if (k == "C") " color:#F7E7CC;" else ""),
                    paste0(k, " \u00B7 ", RACI_CODES[[k]]))
        }))
    })

    output$raci_load <- plotly::renderPlotly({ raci_load_plot() })

    output$concentration_panel <- renderUI({
      ld <- raci_load()
      does_work <- ld[ld$code == "R", ]
      accountable <- ld[ld$code == "A", ]
      advisor <- ld[ld$actor == RACI_ACTORS[1] & ld$code %in% c("R", "A"), ]

      tagList(
        fluidRow(
          column(6, div(class = "metric-box",
            div(class = "stat-number", style = "font-size:22px; color:#276B55;",
                does_work$n[does_work$actor == "Symran Wedge"]),
            div(class = "stat-label", "Tasks Symran carries out"))),
          column(6, div(class = "metric-box",
            div(class = "stat-number", style = "font-size:22px; color:#C4452C;",
                sum(accountable$n[accountable$actor == "Mari-Carmen (CEO)"])),
            div(class = "stat-label", "Decisions the CEO owns")))
        ),
        div(class = "mint-card", style = "margin-top:8px;",
          tags$h5(style = "color:#22403E; margin-top:0;", "What the shape says"),
          tags$ul(style = "font-size:12px; padding-left:18px; margin-bottom:0;",
            tags$li(style = "margin-bottom:5px;",
              "Delivery is concentrated on Symran and the Blueberry developers. That is ",
              "correct for the work, and it is also why R8, developer capacity, is on the ",
              "risk matrix."),
            tags$li(style = "margin-bottom:5px;",
              "Every accountable cell belongs to Matresa, except cleaning the test copy. ",
              "No decision is accountable to the advisor, which is the point of the ",
              "advisory arrangement."),
            tags$li(style = "margin-bottom:0;",
              tags$strong(style = "color:#22403E;", "The advisor holds ", sum(advisor$n),
                          " cells that carry out work or own a decision."),
              " He reviews ", sum(ld$n[ld$actor == RACI_ACTORS[1] & ld$code == "Rv"]),
              " of the nine tasks and is consulted on the other ",
              sum(ld$n[ld$actor == RACI_ACTORS[1] & ld$code == "C"]), ".")))
      )
    })

    output$reporting_panel <- renderUI({
      icons <- c("calendar-check", "bolt", "file-signature")
      cols <- c("#224B4D", "#C4452C", "#276B55")
      fluidRow(lapply(seq_along(REPORTING_RULES), function(i) {
        column(4,
          div(class = "mint-card", style = paste0("border-left:4px solid ", cols[i], ";"),
            tags$div(style = paste0("color:", cols[i], "; font-size:16px; margin-bottom:6px;"),
                     icon(icons[i])),
            p(style = "font-size:12px; margin-bottom:0;", REPORTING_RULES[i])))
      }))
    })
  })
}
