# ---- module ----------------------------------------------
# id:           my_alerts
# name:         My alerts
# icon:         bell
# description:  Your notifications, and saved searches that alert you when a matching programme is added
# packages:     shiny, DT
# -----------------------------------------------------------
# Notifications come from R/alerts.R (notify() and the daily alerts_run()). Saved searches live in saved_searches.

my_alerts_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(7, 5),
      card("Your notifications",
        div(class = "btn-row", checkboxInput(ns("unread"), "Only unread", FALSE),
            actionButton(ns("read_all"), "Mark all read", class = "btn-ghost sm")),
        DTOutput(ns("list")), uiOutput(ns("open_btn"))),
      tagList(
        card("Alert me about new programmes",
          p(class = "small muted", "When a programme matching these words is added (by anyone, or by Live search), you get a notification ",
            "and, if email is set up, a daily email. Leave country or category empty to match all."),
          textInput(ns("kw"), "Words to look for (separated by ;)", width = "100%", placeholder = "e.g. artificial intelligence; energy; logistics"),
          layout_columns(col_widths = c(6, 6), textInput(ns("cn"), "Countries (optional)", placeholder = "United Kingdom"),
                         textInput(ns("ct"), "Categories (optional)", placeholder = "Grant; Accelerator")),
          actionButton(ns("save"), "Save alert", class = "btn-brand", icon = icon("bell")),
          DTOutput(ns("searches")), uiOutput(ns("search_btns"))),
        card("What you are alerted about",
          tags$ul(class = "small",
            tags$li("Deadlines 14 and 7 days away for programmes you scored or are a partner in, with any partner documents still missing."),
            tags$li("New programmes matching your saved alerts."), tags$li("Tasks of yours due in the next 3 days."),
            tags$li("Decisions waiting for your view, notes on your ideas, analyses of your suggestions, documents uploaded to your bids.")),
          uiOutput(ns("owner_box"))))))
}

my_alerts_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    me <- reactive(tolower(ctx$user()))
    notes <- reactive({ n <- latest_notifications(ctx$table("notifications")()); n <- n[n$email == me(), , drop = FALSE]
                        if (isTRUE(input$unread)) n <- n[!nzchar(n$read_at), , drop = FALSE]; n[order(n$created_at, decreasing = TRUE), , drop = FALSE] })
    output$list <- renderDT({
      n <- notes()
      datatable(data.frame(When = substr(n$created_at, 1, 16), What = n$title, Detail = n$detail, Read = ifelse(nzchar(n$read_at), "yes", "")),
                rownames = FALSE, selection = "single", options = list(dom = "tip", pageLength = 10)) |>
        formatStyle("Read", target = "row", fontWeight = styleEqual("", "bold"))
    })
    sel <- reactive({ i <- input$list_rows_selected; if (length(i)) notes()[i, , drop = FALSE] else NULL })
    output$open_btn <- renderUI({ r <- sel(); req(r)
      div(class = "btn-row", if (nzchar(r$nav_group)) actionButton(ns("open"), "Open", class = "btn-brand sm", icon = icon("arrow-right")),
          if (!nzchar(r$read_at)) actionButton(ns("read_one"), "Mark read", class = "btn-ghost sm")) })
    observeEvent(input$open, { r <- sel(); req(r); if (!nzchar(r$read_at)) mark_read(r); ctx$bump(); ctx$nav(r$nav_group, if (nzchar(r$nav_sub)) r$nav_sub) })
    observeEvent(input$read_one, { r <- sel(); req(r); mark_read(r); ctx$bump() })
    observeEvent(input$read_all, { n <- latest_notifications(ctx$table("notifications")()); mark_read(n[n$email == me() & !nzchar(n$read_at), , drop = FALSE]); ctx$bump() })

    searches <- reactive({ s <- latest_by(ctx$table("saved_searches")(), "search_id"); s[s$email == me() & is_true_vec(s$active), , drop = FALSE] })
    observeEvent(input$save, {
      if (blank(input$kw)) return(showNotification("Add at least one word to look for.", type = "warning"))
      store_append("saved_searches", data.frame(search_id = new_id("ss"), email = me(), keywords = trimws(input$kw), countries = trimws(input$cn %||% ""),
        categories = trimws(input$ct %||% ""), active = "TRUE", created_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      updateTextInput(session, "kw", value = ""); ctx$bump(); showNotification("Alert saved.", type = "message")
    })
    output$searches <- renderDT({ s <- searches()
      datatable(data.frame(Words = s$keywords, Countries = s$countries, Categories = s$categories, Since = substr(s$created_at, 1, 10)),
                rownames = FALSE, selection = "single", options = list(dom = "t", pageLength = 20)) })
    output$search_btns <- renderUI(if (length(input$searches_rows_selected)) actionButton(ns("stop"), "Stop this alert", class = "btn-ghost sm"))
    observeEvent(input$stop, { s <- searches()[input$searches_rows_selected, , drop = FALSE]; req(nrow(s) > 0)
      s$active <- "FALSE"; s$updated_at <- now_ts(); store_append("saved_searches", s, user = ctx$user()); ctx$bump() })

    output$owner_box <- renderUI({ req(ctx$is_owner())
      tagList(tags$hr(), p(class = "small muted", "Owner: alerts run once a day when you sign in. Last run: ", ctx$settings()$alerts_last_run %|% "never", "."),
              actionButton(ns("run"), "Run alerts now", class = "btn-ghost sm", icon = icon("play")), uiOutput(ns("run_status"))) })
    observeEvent(input$run, { req(ctx$is_owner())
      r <- withProgress(message = "Checking deadlines and matches...", tryCatch(alerts_run(ctx$user(), ctx$settings()), error = function(e) list(err = safe_error_text(e))))
      ctx$bump()
      output$run_status <- renderUI(if (!is.null(r$err)) note("bad", r$err)
        else note("ok", sprintf("%d alert(s) for %d people; %d email(s) sent.", r$alerts, r$people, r$emails))) })
  })
}
