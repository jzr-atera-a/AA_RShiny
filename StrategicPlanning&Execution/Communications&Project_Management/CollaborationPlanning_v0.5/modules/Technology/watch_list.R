# ---- module ----------------------------------------------
# id:           watch_list
# name:         Watch list
# icon:         eye
# description:  Technologies, competitors and funders that Claude checks with web search for what changed
# packages:     shiny, DT
# -----------------------------------------------------------

watch_list_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Claude searches the web for each item and writes a short 'what changed' note with links. ",
         "Each check costs a little API use, so keep the list short. shinyapps.io has no scheduler: use ",
         "'Check everything due' weekly, or run scripts/check_watch_list.R on a schedule."),
    card("Add an item",
      layout_columns(col_widths = c(4, 3, 3, 2),
        textInput(ns("item"), "What to watch", placeholder = "e.g. solid-state batteries"),
        selectInput(ns("kind"), "Kind", c("Technology", "Competitor", "Funder", "Regulation", "Other")),
        textInput(ns("query"), "Search hint (optional)"),
        numericInput(ns("freq"), "Every (days)", 7, min = 1)),
      actionButton(ns("add"), "Add", class = "btn-ghost")),
    card("Watched", DTOutput(ns("list")),
      div(class = "btn-row",
          actionButton(ns("check_one"), "Check selected now", class = "btn-brand"),
          actionButton(ns("check_due"), "Check everything due", class = "btn-ghost"))),
    uiOutput(ns("latest")))
}

watch_check <- function(w, user) {
  prompt <- paste0("Search the web for news from the last ", w$frequency_days, " days about: ", w$item,
                   " (", w$kind, ")", if (nzchar(w$query)) paste0(". Focus: ", w$query) else "",
                   ". Previous summary, to avoid repeating it: ", substr(w$last_summary, 1, 800),
                   "\nReply with at most 5 short bullet points of what changed, each with its source link. ",
                   "If nothing important changed, reply 'No important changes.'")
  out <- claude_call(prompt, max_tokens = 1200, web_search = TRUE, max_searches = 4)
  update_row("watch", "watch_id", w$watch_id, list(last_checked = now_ts(), last_summary = out$text), user, "watch check")
  out$text
}

watch_list_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    items <- reactive(ctx$read("watch"))
    output$list <- renderDT({
      w <- items()
      datatable(data.frame(Item = w$item, Kind = w$kind, `Every (days)` = w$frequency_days, `Last checked` = w$last_checked,
                           Active = w$active, check.names = FALSE), rownames = FALSE, selection = "single", options = list(dom = "tip"))
    })
    picked <- reactive({ i <- input$list_rows_selected; if (length(i)) items()[i, , drop = FALSE] else NULL })
    output$latest <- renderUI({
      r <- picked(); req(r)
      card(paste("Latest on", r$item), if (nzchar(r$last_summary)) tags$pre(class = "summary", r$last_summary) else p(class = "muted", "Not checked yet."))
    })
    observeEvent(input$add, {
      team_only(ctx)
      if (blank(input$item)) return(showNotification("Say what to watch.", type = "warning"))
      store_append("watch", data.frame(watch_id = new_id("watch"), item = input$item, kind = input$kind, query = input$query %||% "",
        frequency_days = as.character(input$freq %||% 7), last_checked = "", last_summary = "", active = "TRUE",
        added_by = ctx$user(), added_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump()
    })
    observeEvent(input$check_one, {
      team_only(ctx); r <- picked(); req(r)
      res <- tryCatch(withProgress(message = paste("Checking", r$item), watch_check(r, ctx$user())), error = function(e) safe_error_text(e))
      showNotification(substr(res, 1, 140), duration = 8); ctx$bump()
    })
    observeEvent(input$check_due, {
      team_only(ctx)
      w <- items(); w <- w[toupper(w$active) == "TRUE", , drop = FALSE]
      due <- w[!nzchar(w$last_checked) | as.Date(substr(w$last_checked, 1, 10)) + num0(w$frequency_days) <= Sys.Date(), , drop = FALSE]
      n <- 0
      withProgress(message = "Checking watch list", for (i in seq_len(nrow(due))) {
        tryCatch({ watch_check(due[i, ], ctx$user()); n <- n + 1 }, error = function(e) log_debug("[Watch] ", safe_error_text(e)))
        incProgress(1 / max(1, nrow(due)))
      })
      showNotification(sprintf("Checked %d of %d items due.", n, nrow(due)), type = "message"); ctx$bump()
    })
  })
}
