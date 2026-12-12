# ---- module ----------------------------------------------
# id:           answer_library
# name:         Answer library
# icon:         book-open
# description:  Reusable answers from past bids, marked won or lost, to speed up new applications
# packages:     shiny, DT
# -----------------------------------------------------------
# Filled automatically when a result is recorded (8 Learn > Outcomes), or by hand here. Section drafts shows the most
# similar answers for each question. Saved to answer_library (latest row per snippet wins).

answer_library_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Good answers are worth reusing. Answers from finished bids are added here automatically with their result ",
         "(won answers come first). In Section drafts, press Past answers under any question to reuse one."),
    card(NULL,
      layout_columns(col_widths = c(3, 9), selectInput(ns("f_res"), "Result", c("All", "won", "lost", "general")),
                     textInput(ns("q"), "Search", width = "100%", placeholder = "e.g. impact, team, market, risk")),
      DTOutput(ns("table")), uiOutput(ns("view"))),
    layout_columns(col_widths = c(7, 5),
      card("Add an answer by hand",
        textInput(ns("a_q"), "Question it answers", width = "100%", placeholder = "e.g. What is the market opportunity?"),
        textAreaInput(ns("a_text"), "Answer", rows = 6, width = "100%"),
        layout_columns(col_widths = c(6, 3, 3), textInput(ns("a_tags"), "Tags (separated by ;)", width = "100%"),
                       textInput(ns("a_funder"), "Funder", width = "100%"), selectInput(ns("a_res"), "Result", c("general", "won", "lost"))),
        actionButton(ns("add"), "Add to the library", class = "btn-brand")),
      uiOutput(ns("import_box"))))
}

answer_library_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    lib <- reactive(latest_library(ctx$table("answer_library")()))
    shown <- reactive({
      d <- lib()
      if (ctx$is_partner()) d <- d[d$programme_id %in% ctx$programmes()$programme_id, , drop = FALSE]
      if (!identical(input$f_res, "All")) d <- d[d$result == input$f_res, , drop = FALSE]
      q <- tolower(trimws(input$q %||% ""))
      if (nzchar(q)) d <- d[grepl(q, tolower(paste(d$question, d$text, d$tags, d$funder)), fixed = TRUE), , drop = FALSE]
      d[order(c(won = 1, general = 2, lost = 3)[d$result], d$updated_at, decreasing = c(FALSE, TRUE), method = "radix"), , drop = FALSE]
    })
    output$table <- renderDT({
      d <- shown()
      datatable(data.frame(Result = d$result, Question = d$question, Funder = d$funder, Words = d$words, `Used` = d$reuse_count,
                           Tags = d$tags, Start = substr(d$text, 1, 90), check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(dom = "tip", pageLength = 10, scrollX = TRUE)) |>
        formatStyle("Result", color = styleEqual(c("won", "lost"), c("#2f9e6e", "#d6336c")), fontWeight = "bold")
    })
    sel <- reactive({ i <- input$table_rows_selected; if (length(i)) shown()[i, , drop = FALSE] else NULL })
    can_edit <- function(r) ctx$is_owner() || ctx$is_admin() || tolower(r$added_by) == tolower(ctx$user())
    output$view <- renderUI({ r <- sel(); req(r)
      tagList(tags$hr(), h5(r$question %|% "(no question)"), div(class = "mail-preview", r$text),
        if (can_edit(r)) div(class = "btn-row", style = "margin-top:8px",
          textInput(ns("e_tags"), NULL, r$tags, placeholder = "tags", width = "320px"),
          selectInput(ns("e_res"), NULL, c("general", "won", "lost"), r$result, width = "130px"),
          actionButton(ns("e_save"), "Save", class = "btn-ghost sm"), actionButton(ns("e_del"), "Delete", class = "btn-ghost sm", icon = icon("trash")))) })
    upd <- function(r) { r$updated_at <- now_ts(); store_append("answer_library", r[, SCHEMAS$answer_library], user = ctx$user()); ctx$bump() }
    observeEvent(input$e_save, { r <- sel(); req(r, can_edit(r)); r$tags <- input$e_tags; r$result <- input$e_res; upd(r); showNotification("Saved.", type = "message") })
    observeEvent(input$e_del, { r <- sel(); req(r, can_edit(r)); r$deleted <- "TRUE"; upd(r) })
    observeEvent(input$add, {
      req(!ctx$is_partner())
      if (blank(input$a_text)) return(showNotification("Paste the answer first.", type = "warning"))
      store_append("answer_library", data.frame(snippet_id = new_id("snip"), project_id = "", programme_id = "", set_id = "", question_no = "",
        question = trimws(input$a_q %||% ""), text = input$a_text, words = word_count(input$a_text), tags = trimws(input$a_tags %||% ""),
        result = input$a_res, funder = trimws(input$a_funder %||% ""), added_by = tolower(ctx$user()), added_at = now_ts(), reuse_count = "0",
        updated_at = now_ts(), deleted = "FALSE", stringsAsFactors = FALSE), user = ctx$user())
      for (f in c("a_q", "a_text", "a_tags", "a_funder")) updateTextInput(session, f, value = "")
      ctx$bump(); showNotification("Added to the library.", type = "message")
    })
    output$import_box <- renderUI({ req(ctx$is_owner() || ctx$is_admin())
      card("Add answers from finished bids",
        p(class = "small muted", "Adds the latest answers of every project whose result (won or lost) is recorded. Already added answers are updated, not copied."),
        actionButton(ns("import"), "Add from finished bids", class = "btn-ghost", icon = icon("download")), uiOutput(ns("import_status"))) })
    observeEvent(input$import, {
      req(ctx$is_owner() || ctx$is_admin())
      o <- latest_by(store_read("outcomes"), "programme_id", "recorded_at"); o <- o[o$result %in% c("won", "lost"), , drop = FALSE]
      pr <- ctx$data$projects(); n <- 0
      for (i in seq_len(nrow(o))) for (pj in pr$project_id[pr$programme_id == o$programme_id[i]]) n <- n + add_project_answers_to_library(pj, o$result[i], ctx$user())
      ctx$bump(); output$import_status <- renderUI(note("ok", sprintf("%d answer(s) added or updated from %d finished bid(s).", n, nrow(o))))
    })
  })
}
