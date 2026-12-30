# ---- module ----------------------------------------------
# id:           raci
# name:         RACI
# icon:         table-cells
# description:  Who is Responsible, Accountable, Consulted and Informed for each task; exactly one A per task
# packages:     shiny
# -----------------------------------------------------------

raci_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "R = does the work, A = answers for it (exactly one per task), C = asked before, I = told after. People come from the consortium and the team."),
    card(NULL, selectInput(ns("opp"), "Project", ""), uiOutput(ns("grid")), uiOutput(ns("warn")),
         actionButton(ns("save"), "Save RACI", class = "btn-brand")))
}

raci_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", projects_only(ctx$data$programmes())))   # 1.4.82: a project starts at Decide
    tasks <- reactive({ t <- latest_by(ctx$read("tasks"), "task_id"); t[t$project_id == input$opp & t$status != "deleted", , drop = FALSE] })
    people <- reactive({
      c <- latest_by(ctx$read("consortium"), c("programme_id", "email")); c <- c[c$programme_id == input$opp & c$status != "declined", , drop = FALSE]
      u <- get_users(); team <- u$email[u$role %in% c("admin", "member")]
      unique(c(tolower(c$email), team, tolower(tasks()$owner_email[nzchar(tasks()$owner_email)])))
    })
    output$grid <- renderUI({
      t <- tasks(); pp <- people(); req(nrow(t), length(pp))
      r <- latest_by(isolate(ctx$read("raci")), c("programme_id", "task_id", "email"), "updated_at"); r <- r[r$programme_id == input$opp, , drop = FALSE]
      tags$div(style = "overflow-x:auto", tags$table(class = "qs-table raci",
        tags$thead(tags$tr(tags$th("Task"), lapply(pp, function(e) tags$th(sub("@.*", "", e))))),
        tags$tbody(lapply(seq_len(nrow(t)), function(i) tags$tr(tags$td(t$task[i], tags$br(), span(class = "small muted", t$work_package[i])),
          lapply(seq_along(pp), function(j) { cur <- r$letter[r$task_id == t$task_id[i] & r$email == pp[j]]
            tags$td(selectInput(ns(paste0("c_", i, "_", j)), NULL, c("", "R", "A", "C", "I"), selected = if (length(cur)) cur[1] else "", width = "64px", selectize = FALSE)) }))))))
    })
    letters_now <- reactive({ t <- tasks(); pp <- people(); req(nrow(t), length(pp))
      expand <- expand.grid(i = seq_len(nrow(t)), j = seq_along(pp))
      data.frame(task_id = t$task_id[expand$i], email = pp[expand$j],
                 letter = vapply(seq_len(nrow(expand)), function(k) input[[paste0("c_", expand$i[k], "_", expand$j[k])]] %||% "", ""), stringsAsFactors = FALSE) })
    output$warn <- renderUI({ l <- letters_now(); t <- tasks()
      bad <- t$task[vapply(t$task_id, function(x) sum(l$letter[l$task_id == x] == "A") != 1, TRUE)]
      if (length(bad)) note("warn", "Tasks without exactly one A: ", paste(bad, collapse = "; ")) else note("ok", "Every task has one A.") })
    observeEvent(input$save, { team_only(ctx); l <- letters_now()
      store_append("raci", data.frame(programme_id = input$opp, task_id = l$task_id, email = l$email, letter = l$letter, updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("RACI saved.", type = "message") })
  })
}
