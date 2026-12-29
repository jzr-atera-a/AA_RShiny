# ---- module ----------------------------------------------
# id:           trello_board
# name:         Trello board
# icon:         trello
# description:  Send a project's tasks to Trello (one list per work package) and pull their status back
# packages:     shiny, httr
# -----------------------------------------------------------

trello_board_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Uses the board chosen in Admin > Trello. Each work package becomes a list and each task a card with its due date. ",
         "Sending again updates the same cards instead of making copies. 'Pull status' marks tasks done when their card is complete or in a list named Done."),
    card(NULL, selectInput(ns("opp"), "Project", ""), uiOutput(ns("status")),
      div(class = "btn-row", actionButton(ns("send"), "Send tasks to Trello", class = "btn-brand", icon = icon("upload")),
          actionButton(ns("pull"), "Pull status from Trello", class = "btn-ghost", icon = icon("download")))),
    uiOutput(ns("result")))
}

trello_call <- function(method, path, query = list()) {
  q <- c(list(key = trello_key(), token = trello_token()), query)
  r <- switch(method, POST = httr::POST(paste0("https://api.trello.com/1/", path), query = q, httr::timeout(20)),
              PUT = httr::PUT(paste0("https://api.trello.com/1/", path), query = q, httr::timeout(20)),
              GET = httr::GET(paste0("https://api.trello.com/1/", path), query = q, httr::timeout(20)))
  if (httr::status_code(r) >= 300) stop("Trello: ", httr::content(r, as = "text", encoding = "UTF-8"))
  httr::content(r, as = "parsed")
}

trello_board_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    tasks <- reactive({ t <- latest_by(ctx$read("tasks"), "task_id"); t[t$project_id == input$opp & t$status != "deleted", , drop = FALSE] })
    board <- reactive(ctx$settings()$trello_board_id)
    output$status <- renderUI({ t <- tasks()
      p(class = "small", sprintf("%d task(s), %d already on Trello. Board: %s", nrow(t), sum(nzchar(t$trello_card_id)), if (nzchar(board())) board() else "not chosen (Admin > Trello)")) })
    observeEvent(input$send, {
      team_only(ctx); t <- tasks(); req(nrow(t))
      if (!nzchar(board())) return(showNotification("Choose a board in Admin > Trello first.", type = "warning"))
      res <- tryCatch(withProgress(message = "Sending to Trello...", {
        lists <- trello_call("GET", paste0("boards/", board(), "/lists"), list(fields = "name"))
        lid <- setNames(vapply(lists, `[[`, "", "id"), vapply(lists, `[[`, "", "name"))
        made <- 0; upd <- 0; pname <- opp_name(input$opp)
        for (i in seq_len(nrow(t))) {
          wp <- t$work_package[i]
          if (is.na(lid[wp])) { nl <- trello_call("POST", "lists", list(name = wp, idBoard = board(), pos = "bottom")); lid[wp] <- nl$id }
          q <- list(name = t$task[i], desc = sprintf("%s\nOwner: %s\nPartner: %s\nFrom Collaboration Planning", pname, t$owner_email[i], t$partner[i]),
                    due = if (grepl("^\\d{4}-", t$end_date[i])) paste0(t$end_date[i], "T17:00:00.000Z") else "", idList = lid[[wp]])
          if (nzchar(t$trello_card_id[i])) { trello_call("PUT", paste0("cards/", t$trello_card_id[i]), q); upd <- upd + 1 }
          else { c <- trello_call("POST", "cards", q); r <- t[i, ]; r$trello_card_id <- c$id; r$updated_at <- now_ts(); store_append("tasks", r, user = ctx$user()); made <- made + 1 }
          incProgress(1 / nrow(t))
        }
        sprintf("Created %d card(s), updated %d.", made, upd) }), error = function(e) paste("Failed:", safe_error_text(e)))
      ctx$bump(); output$result <- renderUI(note(if (startsWith(res, "Failed")) "bad" else "ok", res))
    })
    observeEvent(input$pull, {
      team_only(ctx); t <- tasks(); t <- t[nzchar(t$trello_card_id), , drop = FALSE]; req(nrow(t))
      res <- tryCatch({
        lists <- trello_call("GET", paste0("boards/", board(), "/lists"), list(fields = "name")); lname <- setNames(vapply(lists, `[[`, "", "name"), vapply(lists, `[[`, "", "id"))
        cards <- trello_call("GET", paste0("boards/", board(), "/cards"), list(fields = "idList,dueComplete,closed"))
        n <- 0
        for (cd in cards) { i <- which(t$trello_card_id == cd$id); if (!length(i)) next
          done <- isTRUE(cd$dueComplete) || grepl("done", tolower(lname[[cd$idList]] %||% ""))
          new <- if (done) "done" else if (t$status[i] == "done") "doing" else t$status[i]
          if (!identical(new, t$status[i])) { r <- t[i, ]; r$status <- new; r$updated_at <- now_ts(); store_append("tasks", r, user = ctx$user()); n <- n + 1 } }
        sprintf("Updated %d task(s) from Trello.", n) }, error = function(e) paste("Failed:", safe_error_text(e)))
      ctx$bump(); output$result <- renderUI(note(if (startsWith(res, "Failed")) "bad" else "ok", res))
    })
  })
}
