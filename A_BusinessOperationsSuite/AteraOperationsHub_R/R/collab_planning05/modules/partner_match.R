# ---- module ----------------------------------------------
# id:           partner_match
# name:         Partner match
# icon:         people-arrows
# description:  People ranked by how their interests and past projects match an opportunity's areas and conditions
# packages:     shiny, DT
# -----------------------------------------------------------

partner_match_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Match = words shared between a person's interests and past projects and the opportunity's areas, summary and conditions ",
         "(common words ignored). It is a starting point: check fit and conflicts yourself."),
    card(NULL, selectInput(ns("opp"), "Opportunity", ""), DTOutput(ns("ranked")),
         div(class = "btn-row", actionButton(ns("add"), "Add selected to the consortium (asked)", class = "btn-brand"))))
}

STOP_WORDS <- c("the", "and", "for", "with", "from", "that", "this", "are", "our", "your", "into", "will", "must", "have", "has",
                "uk", "project", "projects", "business", "businesses", "organisation", "organisations", "work", "use", "new", "can", "all")
words_of <- function(x) { w <- unique(tolower(unlist(strsplit(x, "[^A-Za-z0-9-]+")))); w[nchar(w) > 2 & !w %in% STOP_WORDS] }

partner_match_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    ranked <- reactive({
      req(nzchar(input$opp)); o <- ctx$data$programmes(); o <- o[o$programme_id == input$opp, ][1, ]
      target <- words_of(paste(o$themes, o$summary, o$conditions, o$programme_name))
      p <- latest_by(ctx$read("people"), "person_id"); p <- p[p$type != "team", , drop = FALSE]
      if (!nrow(p)) return(cbind(p, score = numeric(0), shared = character(0)))
      sh <- lapply(seq_len(nrow(p)), function(i) intersect(words_of(paste(p$interests[i], p$past_projects[i], p$role_title[i])), target))
      p$score <- lengths(sh); p$shared <- vapply(sh, paste, "", collapse = ", ")
      p[order(-p$score), , drop = FALSE]
    })
    output$ranked <- renderDT({
      p <- ranked(); c <- ctx$read("consortium"); c <- latest_by(c[c$programme_id == input$opp, , drop = FALSE], "email")
      datatable(data.frame(Name = p$name, Organisation = p$organisation, Match = p$score, `Shared words` = p$shared,
                           `In consortium` = c$status[match(tolower(p$email), tolower(c$email))], check.names = FALSE),
                rownames = FALSE, selection = "multiple", options = list(pageLength = 15, dom = "ftip"))
    })
    observeEvent(input$add, {
      team_only(ctx); i <- input$ranked_rows_selected
      if (!length(i)) return(showNotification("Select people first.", type = "warning"))
      p <- ranked()[i, , drop = FALSE]; p <- p[nzchar(p$email), , drop = FALSE]
      if (!nrow(p)) return(showNotification("Those people have no email; add one in Collaborators.", type = "warning"))
      store_append("consortium", data.frame(programme_id = input$opp, email = tolower(p$email), role = "partner", status = "asked",
        budget_share_pct = "", documents_owed = "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification(sprintf("%d added to the consortium as 'asked'.", nrow(p)), type = "message")
    })
  })
}
