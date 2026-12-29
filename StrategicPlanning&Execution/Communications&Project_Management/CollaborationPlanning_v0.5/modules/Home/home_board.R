# ---- module ----------------------------------------------
# id:           home_board
# name:         Pipeline board
# icon:         table-columns
# description:  Every programme as a card in the column of its stage, plus a setup checklist for admins
# packages:     shiny, bslib
# -----------------------------------------------------------

home_board_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("setup")),
    uiOutput(ns("attention")),
    uiOutput(ns("counts")),
    div(class = "btn-row board-tools",
        selectInput(ns("type"), NULL, c("All types" = "all", OPP_TYPES), width = "200px"),
        downloadButton(ns("ics"), "Calendar (.ics)", class = "btn-ghost sm")),
    uiOutput(ns("board")))
}

home_board_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    progs <- reactive({
      p <- ctx$data$programmes()
      if (!is.null(input$type) && input$type != "all") p <- p[opp_type_of(p) == input$type, , drop = FALSE]
      p$stage[!p$stage %in% STAGES] <- "Discover"
      p
    })

    output$setup <- renderUI({
      req(ctx$is_admin())
      st <- store_status(); s <- ctx$settings()
      users <- nrow(get_users())
      steps <- list(
        list(ok = isTRUE(st$sheet_ok), txt = "Google Sheet connected (approved users and team tables)"),
        list(ok = isTRUE(st$bq_ok), txt = "BigQuery connected (full history)"),
        list(ok = nzchar(cfg$anthropic_key) || nzchar(session_key_get("anthropic")), txt = "Claude API key set"),
        list(ok = nzchar(cfg$trello_key) && nzchar(cfg$trello_token), txt = "Trello key and token set"),
        list(ok = users > 1, txt = sprintf("Team added to the approved list (%d so far)", users)),
        list(ok = nrow(progs()) > 0, txt = "Opportunities imported or added"))
      done <- sum(vapply(steps, `[[`, TRUE, "ok"))
      if (done == length(steps)) return(NULL)
      card(sprintf("Setup: %d of %d done", done, length(steps)),
           tags$ul(class = "checklist", lapply(steps, function(s)
             tags$li(class = if (s$ok) "done" else "", icon(if (s$ok) "circle-check" else "circle"), " ", s$txt))),
           p(class = "small muted", "Open Admin to finish setup. Only admins see this box."),
           class = "setup-card")
    })

    output$attention <- renderUI({
      items <- build_digest(ctx$user(), ctx$role(), 14)
      if (!length(items)) return(NULL)
      card("Needs you", div(class = "attn", lapply(names(items), function(s) div(class = "attn-sec", tags$b(s),
        tags$ul(lapply(utils::head(items[[s]], 5), tags$li))))), class = "attn-card")
    })
    output$ics <- downloadHandler(filename = function() "collaboration_planning.ics",
      content = function(f) writeLines(build_ics(calendar_events(ctx$data$programmes())), f, useBytes = TRUE))

    output$counts <- renderUI({
      p <- progs()
      n <- table(factor(p$stage, levels = STAGES))
      div(class = "stat-row",
          div(class = "stat", div(class = "stat-n", nrow(p)), div(class = "stat-l", "opportunities")),
          div(class = "stat", div(class = "stat-n", sum(n[c("Qualify", "Team up", "Decide")])), div(class = "stat-l", "being assessed")),
          div(class = "stat", div(class = "stat-n", sum(n[c("Plan", "Write")])), div(class = "stat-l", "bids in progress")),
          div(class = "stat", div(class = "stat-n", n[["Deliver"]]), div(class = "stat-l", "projects running")))
    })

    output$board <- renderUI({
      p <- progs()
      if (!nrow(p)) return(card("No programmes yet",
        p("Programmes appear here as cards, one column per stage. ",
          "An admin can import the existing Funding Programmes and Grant Compass data in Admin > Data import, ",
          "or add a CSV in 1 Discover > Programmes.")))
      div(class = "board",
          lapply(STAGES, function(s) {
            rows <- p[p$stage == s, , drop = FALSE]
            rows <- rows[order(rows$closes_date == "", rows$closes_date), , drop = FALSE]
            div(class = "board-col",
                div(class = "board-h", span(s), span(class = "board-n", nrow(rows))),
                lapply(seq_len(min(nrow(rows), 12)), function(i) {
                  r <- rows[i, ]
                  div(class = "prog-card",
                      div(class = "pc-t", r$programme_name),
                      div(class = "pc-m", paste(c(r$funder, r$country)[nzchar(c(r$funder, r$country))], collapse = " - ")),
                      div(class = "pc-f",
                          if (nzchar(r$closes_date)) span(icon("calendar"), " ", r$closes_date)
                          else if (nzchar(r$deadline_text)) span(icon("calendar"), " ", substr(r$deadline_text, 1, 30)),
                          span(class = "small", opp_type_label(opp_type_of(r))),
                          if (sens_of(r$sensitivity) != "internal") sens_badge(r$sensitivity),
                          if (is_true(r$is_example)) example_badge()))
                }),
                if (nrow(rows) > 12) div(class = "small muted", sprintf("+ %d more", nrow(rows) - 12)))
          }))
    })
  })
}
