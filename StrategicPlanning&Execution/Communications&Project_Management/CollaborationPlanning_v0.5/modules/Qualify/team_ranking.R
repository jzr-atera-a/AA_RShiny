# ---- module ----------------------------------------------
# id:           team_ranking
# name:         Team ranking
# icon:         ranking-star
# description:  Opportunities ranked by team fit, with stances, eligibility and closing date
# packages:     shiny, DT
# -----------------------------------------------------------

team_ranking_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, checkboxInput(ns("open_only"), "Only Discover, Qualify and Team up", TRUE), DTOutput(ns("rank")),
         uiOutput(ns("actions"))))
}

team_ranking_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    ranked <- reactive({
      p <- ctx$data$programmes()
      if (isTRUE(input$open_only)) p <- p[ifelse(p$stage %in% STAGES, p$stage, "Discover") %in% c("Discover", "Qualify", "Team up"), , drop = FALSE]
      f <- fit_summary(ctx$read("priorities"), ctx$settings())
      p$fit <- f$fit[match(p$programme_id, f$programme_id)]; p$scorers <- f$scorers[match(p$programme_id, f$programme_id)]
      p$lp <- (f$lead + f$partner)[match(p$programme_id, f$programme_id)]; p$pass <- f$pass[match(p$programme_id, f$programme_id)]
      p$elig <- eligibility_status(p$programme_id, ctx$read("eligibility"))
      p[order(-ifelse(is.na(p$fit), -1, p$fit)), , drop = FALSE]
    })
    output$rank <- renderDT({
      p <- ranked()
      datatable(data.frame(Opportunity = p$programme_name, Type = opp_type_label(opp_type_of(p)), Stage = p$stage, Fit = p$fit,
                           Scorers = p$scorers, `Lead/partner` = p$lp, Pass = p$pass,
                           Eligibility = unname(c(eligible = "eligible", ineligible = "NOT eligible", unclear = "unclear")[p$elig]),
                           Closes = p$closes_date, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 15, dom = "ftip"))
    })
    picked <- reactive({ i <- input$rank_rows_selected; if (length(i)) ranked()[i, , drop = FALSE] else NULL })
    output$actions <- renderUI({ r <- picked(); req(r, !ctx$is_partner())
      div(class = "btn-row", span(tags$b(r$programme_name)),
          actionButton(ns("decide"), "Decide whether to bid", class = "btn-brand", icon = icon("scale-balanced"))) })
    observeEvent(input$decide, {
      team_only(ctx); r <- picked(); req(r)
      id <- create_bid_decision(r, ctx$user()); ctx$bump()
      showNotification("Decision opened in 4 Decide.", type = "message"); ctx$nav("decide", "decisions")
    })
  })
}
