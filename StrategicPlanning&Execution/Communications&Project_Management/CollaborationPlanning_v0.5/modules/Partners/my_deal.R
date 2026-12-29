# ---- module ----------------------------------------------
# id:           my_deal
# name:         Your deal
# icon:         handshake
# description:  For partners: what you get, what we ask, IP and payment, the bid's progress; accept, decline or ask a question
# packages:     shiny
# -----------------------------------------------------------

my_deal_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("deals")))
}

my_deal_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    mine <- reactive({ d <- deals_latest(ctx$read("deals"))
      d[tolower(d$email) == tolower(ctx$user()) & d$status %in% c("offered", "accepted", "question", "declined"), , drop = FALSE] })
    output$deals <- renderUI({
      d <- mine(); opps <- ctx$data$all_programmes()
      if (!nrow(d)) return(card("Your deal", p(class = "muted", "No deal has been offered to you yet. When the team offers you one, it appears here and you get an email.")))
      docs <- docs_latest(ctx$read("doc_requests"))
      tagList(lapply(seq_len(nrow(d)), function(i) {
        r <- d[i, ]; o <- opps[opps$programme_id == r$programme_id, , drop = FALSE]; o <- if (nrow(o)) o[1, ] else NULL
        days <- if (!is.null(o) && grepl(ISO_DATE, o$closes_date)) as.integer(as.Date(o$closes_date) - Sys.Date()) else NA
        my_docs <- docs[docs$programme_id == r$programme_id & tolower(docs$email) == tolower(ctx$user()), , drop = FALSE]
        fact <- function(l, v) if (nzchar(v %||% "")) div(class = "inv-fact", div(class = "inv-fact-l", l), div(class = "inv-fact-v", v))
        card(paste0(if (!is.null(o)) o$programme_name else "Opportunity", if (!is.null(o) && nzchar(o$funder)) paste0(" - ", o$funder)),
          div(class = "inv-facts",
            fact("Your role", r$role), fact("Budget share", if (num0(r$budget_share_pct)) paste0(num0(r$budget_share_pct), "%") else ""),
            fact("Your eligible costs", money(r$partner_cost_gbp)), fact("Grant to you", paste0(money(r$grant_gbp), if (num0(r$funding_rate_pct)) paste0(" at ", num0(r$funding_rate_pct), "%") else "")),
            fact("Time it needs", r$time_commitment), fact("Deadline", if (!is.na(days)) sprintf("%s (%d days)", o$closes_date, days) else "")),
          layout_columns(col_widths = c(6, 6),
            div(h5("What we ask of you"), p(r$obligations %||% "-"),
                if (nrow(my_docs)) tagList(h5("Documents we need from you"), tags$ul(lapply(seq_len(nrow(my_docs)), function(j)
                  tags$li(my_docs$title[j], " - due ", my_docs$due_date[j], " ", span(class = paste("pill", if (my_docs$status[j] %in% DOC_DONE) "pill-ok" else "pill-off"), my_docs$status[j])))),
                  actionLink(ns("go_docs"), "Upload them in Your documents"))),
            div(h5("Intellectual property"), p(if (nzchar(r$ip_summary)) r$ip_summary else "To be agreed in the collaboration agreement."),
                h5("When you get paid"), p(if (nzchar(r$payment_terms)) r$payment_terms else "To be agreed."))),
          div(class = "deal-status", "Status: ", tags$b(names(DEAL_STATUS)[match(r$status, DEAL_STATUS)]),
              if (nzchar(r$responded_at)) span(class = "muted", " (", substr(r$responded_at, 1, 10), ")")),
          if (r$status %in% c("offered", "question")) tagList(
            textAreaInput(ns(paste0("note_", r$deal_id)), "Message to the team (needed for a question or a decline)", rows = 2, width = "100%"),
            div(class = "btn-row",
              actionButton(ns(paste0("acc_", r$deal_id)), "Accept", class = "btn-brand", icon = icon("check"),
                           onclick = sprintf("Shiny.setInputValue('%s', {id:'%s', a:'accepted', n:Math.random()}, {priority:'event'})", ns("act"), r$deal_id)),
              actionButton(ns(paste0("q_", r$deal_id)), "Ask a question", class = "btn-ghost",
                           onclick = sprintf("Shiny.setInputValue('%s', {id:'%s', a:'question', n:Math.random()}, {priority:'event'})", ns("act"), r$deal_id)),
              actionButton(ns(paste0("dec_", r$deal_id)), "Decline", class = "btn-ghost",
                           onclick = sprintf("Shiny.setInputValue('%s', {id:'%s', a:'declined', n:Math.random()}, {priority:'event'})", ns("act"), r$deal_id)))))
      }))
    })
    observeEvent(input$go_docs, ctx$nav("partners", "my_documents"))
    observeEvent(input$act, {
      a <- input$act; d <- mine(); r <- d[d$deal_id == a$id, , drop = FALSE]; req(nrow(r), a$a %in% c("accepted", "question", "declined"))
      note_txt <- trimws(input[[paste0("note_", a$id)]] %||% "")
      if (a$a != "accepted" && !nzchar(note_txt)) return(showNotification("Please write a short message to the team.", type = "warning"))
      r$status <- a$a; r$responded_at <- now_ts(); r$response_note <- substr(note_txt, 1, 1500); r$updated_by <- ctx$user(); r$updated_at <- now_ts()
      store_append("deals", r, ctx$user())
      if (a$a == "accepted") store_append("consortium", data.frame(programme_id = r$programme_id, email = r$email, role = "partner", status = "committed",
          budget_share_pct = r$budget_share_pct, documents_owed = "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      o <- ctx$data$all_programmes(); o <- o[o$programme_id == r$programme_id, ]
      word <- c(accepted = "accepted", question = "has a question about", declined = "declined")[[a$a]]
      txt <- sprintf("%s (%s) %s the deal for %s.%s", ctx$user(), r$organisation, word, o$programme_name[1] %||% "", if (nzchar(note_txt)) paste0("\n\nTheir message: ", note_txt) else "")
      notify_event("assign", txt)
      to <- unique(c(r$offered_by[nzchar(r$offered_by)], cfg$admin_emails))
      if (mail_ready() && length(to)) tryCatch(send_email(to, paste("Deal", word, "-", r$email), paste0(txt, "\n\nTeam up > Partner deals.\n", cfg$app_url)), error = function(e) NULL)
      ctx$bump()
      showNotification(switch(a$a, accepted = "Thank you: you are now committed to this bid.", question = "Sent to the team.", declined = "Thank you for letting us know."), type = "message")
    })
  })
}
