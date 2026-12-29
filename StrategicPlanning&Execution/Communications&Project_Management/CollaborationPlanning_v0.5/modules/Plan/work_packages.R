# ---- module ----------------------------------------------
# id:           work_packages
# name:         Work packages
# icon:         diagram-project
# description:  Work packages and tasks with dates, owners and partners, shown as a Gantt chart; start from a template
# packages:     shiny, DT
# -----------------------------------------------------------

WP_TEMPLATE <- list(
  "WP1 Project management" = c("Kick-off and project plan", "Monitoring reports", "Final report"),
  "WP2 Technical work" = c("Requirements and design", "Build", "Integration"),
  "WP3 Testing and validation" = c("Test plan", "Pilot or trial", "Results analysis"),
  "WP4 Dissemination and exploitation" = c("Exploitation plan", "Customer and partner engagement", "Publication or launch"))

work_packages_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL,
      layout_columns(col_widths = c(5, 3, 4),
        selectInput(ns("opp"), "Project", ""), dateInput(ns("start"), "Project start", Sys.Date() + 30),
        div(class = "align-bottom", actionButton(ns("template"), "Add the standard work packages", class = "btn-ghost"))),
      plotOutput(ns("gantt"), height = "360px")),
    layout_columns(col_widths = c(5, 7),
      card("Add or update a task",
        layout_columns(col_widths = c(6, 6), textInput(ns("wp"), "Work package", "WP2 Technical work"), textInput(ns("task"), "Task")),
        layout_columns(col_widths = c(6, 6), dateInput(ns("s"), "Start"), dateInput(ns("e"), "End", Sys.Date() + 60)),
        layout_columns(col_widths = c(6, 6), textInput(ns("owner"), "Owner (email)"), textInput(ns("partner"), "Partner organisation")),
        selectInput(ns("status"), "Status", c("Not started" = "todo", "In progress" = "doing", "Done" = "done", "Blocked" = "blocked")),
        actionButton(ns("save"), "Save task", class = "btn-brand")),
      card("Tasks", DTOutput(ns("list")))))
}

work_packages_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", { p <- ctx$data$programmes(); p[ifelse(p$stage %in% STAGES, match(p$stage, STAGES), 1) >= match("Decide", STAGES), , drop = FALSE] }))
    tasks <- reactive({ t <- latest_by(ctx$read("tasks"), "task_id"); t <- t[t$project_id == input$opp & t$status != "deleted", , drop = FALSE]; t[order(t$work_package, t$start_date), , drop = FALSE] })
    output$gantt <- renderPlot({
      t <- tasks(); t <- t[grepl("^\\d{4}-", t$start_date) & grepl("^\\d{4}-", t$end_date), , drop = FALSE]
      par(mar = c(3, 16, 1, 1))
      if (!nrow(t)) { plot.new(); text(.5, .5, "No tasks yet. Choose a project and add the standard work packages.", col = "#5b6b77"); return() }
      s <- as.Date(t$start_date); e <- as.Date(t$end_date); y <- rev(seq_len(nrow(t)))
      plot(NA, xlim = range(c(s, e)), ylim = c(.5, nrow(t) + .5), yaxt = "n", ylab = "", xlab = "", bty = "n", xaxt = "n")
      axis.Date(1, at = seq(min(s), max(e), by = "month"), format = "%b %y", col.axis = "#5b6b77", cex.axis = .8)
      col <- c(todo = "#9aa8b2", doing = "#1a9aa8", done = "#2f9e6e", blocked = "#d6336c")[t$status]; col[is.na(col)] <- "#9aa8b2"
      rect(s, y - .35, e, y + .35, col = col, border = NA)
      axis(2, at = y, labels = substr(paste0(sub(" .*", "", t$work_package), " ", t$task), 1, 30), las = 1, tick = FALSE, cex.axis = .8, col.axis = "#1d2b36")
      abline(v = Sys.Date(), col = "#d6336c", lty = 2)
    }, res = 96)
    output$list <- renderDT(datatable(data.frame(WP = tasks()$work_package, Task = tasks()$task, Start = tasks()$start_date, End = tasks()$end_date,
      Owner = tasks()$owner_email, Partner = tasks()$partner, Status = tasks()$status), rownames = FALSE, selection = "single", options = list(pageLength = 12, dom = "tip")))
    observeEvent(input$list_rows_selected, { r <- tasks()[input$list_rows_selected, ]
      updateTextInput(session, "wp", value = r$work_package); updateTextInput(session, "task", value = r$task)
      if (nzchar(r$start_date)) updateDateInput(session, "s", value = as.Date(r$start_date)); if (nzchar(r$end_date)) updateDateInput(session, "e", value = as.Date(r$end_date))
      updateTextInput(session, "owner", value = r$owner_email); updateTextInput(session, "partner", value = r$partner); updateSelectInput(session, "status", selected = r$status) })
    observeEvent(input$template, {
      team_only(ctx); req(nzchar(input$opp))
      if (nrow(tasks())) return(showNotification("This project already has tasks.", type = "warning"))
      st <- input$start; rows <- list(); k <- 0
      for (wp in names(WP_TEMPLATE)) for (j in seq_along(WP_TEMPLATE[[wp]])) { k <- k + 1
        s0 <- if (grepl("WP1|WP4", wp)) st else st + 60 * (j - 1); e0 <- if (grepl("WP1|WP4", wp)) st + 270 else s0 + 75
        rows[[k]] <- data.frame(task_id = new_id("task"), project_id = input$opp, work_package = wp, task = WP_TEMPLATE[[wp]][j], start_date = format(s0),
          end_date = format(e0), owner_email = "", partner = "", status = "todo", trello_card_id = "", updated_at = now_ts(), stringsAsFactors = FALSE) }
      store_append("tasks", do.call(rbind, rows), user = ctx$user()); ctx$bump()
      showNotification("12 tasks added in 4 work packages. Adjust dates and owners.", type = "message")
    })
    observeEvent(input$save, {
      team_only(ctx); req(nzchar(input$opp)); if (blank(input$task)) return(showNotification("Name the task.", type = "warning"))
      sel <- input$list_rows_selected; old <- if (length(sel)) tasks()[sel, ] else NULL
      store_append("tasks", data.frame(task_id = if (!is.null(old)) old$task_id else new_id("task"), project_id = input$opp, work_package = input$wp, task = input$task,
        start_date = format(input$s), end_date = format(input$e), owner_email = tolower(trimws(input$owner)), partner = input$partner, status = input$status,
        trello_card_id = if (!is.null(old)) old$trello_card_id else "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Task saved.", type = "message")
    })
  })
}
