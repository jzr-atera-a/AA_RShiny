# ---- module ----------------------------------------------
# id:           canvas
# name:         Business model canvas
# icon:         table-cells-large
# description:  The nine boxes of the business model canvas for a project, drafted by Claude and edited by the team
# packages:     shiny
# -----------------------------------------------------------

CANVAS_BOXES <- c("Key partners", "Key activities", "Key resources", "Value propositions", "Customer relationships",
                  "Channels", "Customer segments", "Cost structure", "Revenue streams")

canvas_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, layout_columns(col_widths = c(6, 6), selectInput(ns("opp"), "Project", ""),
      div(class = "align-bottom btn-row", actionButton(ns("draft"), "Draft with Claude", class = "btn-ghost", icon = icon("robot")),
          actionButton(ns("save"), "Save canvas", class = "btn-brand")))),
    uiOutput(ns("grid")))
}

canvas_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    saved <- reactive({ a <- ctx$read("answers"); a <- a[a$programme_id == input$opp & a$set_id == "canvas", , drop = FALSE]; latest_by(a, "question_no") })
    output$grid <- renderUI({ req(nzchar(input$opp)); s <- isolate(saved())
      box <- function(k) { v <- s$text[s$question_no == as.character(k)]
        div(class = "canvas-box", tags$b(CANVAS_BOXES[k]), textAreaInput(ns(paste0("b_", k)), NULL, if (length(v)) v[1] else "", rows = 6, width = "100%")) }
      div(class = "canvas-grid", lapply(seq_along(CANVAS_BOXES), box)) })
    observeEvent(input$draft, {
      team_only(ctx); o <- claude_safe(ctx$data$programmes()); o <- o[o$programme_id == input$opp, ]
      if (!nrow(o)) return(showNotification("Confidential items are never sent to Claude.", type = "warning"))
      prompt <- paste0("Fill a business model canvas for: ", o$programme_name, ". ", o$summary, "\nCompany: ", ctx$settings()$company_profile,
                       "\nReply with exactly 9 lines, one per box, as '<box>: <2-4 short points separated by ;>'. Boxes: ", paste(CANVAS_BOXES, collapse = ", "))
      res <- tryCatch(withProgress(message = "Drafting...", claude_call(prompt, max_tokens = 1200)), error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL }); req(res)
      for (ln in strsplit(res$text, "\n")[[1]]) { k <- which(vapply(CANVAS_BOXES, function(b) startsWith(tolower(trimws(gsub("^[-*#\\s]+", "", ln, perl = TRUE))), tolower(b)), TRUE))
        if (length(k)) updateTextAreaInput(session, paste0("b_", k[1]), value = gsub(";\\s*", "\n", trimws(sub("^[^:]*:", "", ln)))) }
    })
    observeEvent(input$save, { team_only(ctx); req(nzchar(input$opp))
      store_append("answers", data.frame(programme_id = input$opp, set_id = "canvas", question_no = as.character(seq_along(CANVAS_BOXES)), version = "1",
        text = vapply(seq_along(CANVAS_BOXES), function(k) input[[paste0("b_", k)]] %||% "", ""), words = "", updated_by = ctx$user(), updated_at = now_ts(),
        stringsAsFactors = FALSE), user = ctx$user()); ctx$bump(); showNotification("Canvas saved.", type = "message") })
  })
}
