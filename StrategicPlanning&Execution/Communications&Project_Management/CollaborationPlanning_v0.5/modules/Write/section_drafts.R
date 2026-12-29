# ---- module ----------------------------------------------
# id:           section_drafts
# name:         Section drafts
# icon:         pen-to-square
# description:  One box per application question with a live word count; Claude drafts from the plan; every save is a version
# packages:     shiny
# -----------------------------------------------------------

section_drafts_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL,
      layout_columns(col_widths = c(5, 5, 2),
        selectInput(ns("opp"), "Project", ""), selectInput(ns("set"), "Question set", ""),
        div(class = "align-bottom", downloadButton(ns("dl"), "Download (.md)", class = "btn-ghost sm"))),
      p(class = "small muted", "Claude drafts from the opportunity, company profile, consortium, work packages, risks and budget. ",
        "Confidential items are left out. Edit everything: a draft is a start, not an answer.")),
    uiOutput(ns("questions")))
}

section_drafts_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe({ q <- ctx$data$question_sets(); ids <- unique(q$set_id)
      updateSelectInput(session, "set", choices = setNames(ids, q$set_name[match(ids, q$set_id)]), selected = isolate(input$set)) })
    qs <- reactive({ q <- ctx$data$question_sets(); q <- q[q$set_id == input$set, , drop = FALSE]; q[order(num0(q$question_no)), , drop = FALSE] })
    ans <- reactive({ a <- ctx$read("answers"); a[a$programme_id == input$opp & a$set_id == input$set, , drop = FALSE] })
    wc <- function(x) length(strsplit(trimws(x %||% ""), "\\s+")[[1]][nzchar(strsplit(trimws(x %||% ""), "\\s+")[[1]])])
    output$questions <- renderUI({
      q <- qs(); req(nrow(q), nzchar(input$opp)); a <- isolate(ans())
      tagList(lapply(seq_len(nrow(q)), function(i) {
        prev <- a[a$question_no == q$question_no[i], , drop = FALSE]; prev <- prev[order(-num0(prev$version)), , drop = FALSE]
        card(paste0(q$question_no[i], ". ", q$question[i]),
          if (nzchar(q$guidance[i])) p(class = "small muted", q$guidance[i]),
          textAreaInput(ns(paste0("t_", i)), NULL, if (nrow(prev)) prev$text[1] else "", rows = 8, width = "100%"),
          div(class = "btn-row", uiOutput(ns(paste0("wc_", i)), inline = TRUE),
              span(class = "small muted", if (nrow(prev)) paste0("version ", prev$version[1], ", ", prev$updated_by[1]) else "no saved version"),
              actionButton(ns(paste0("d_", i)), "Draft with Claude", class = "btn-ghost sm",
                           onclick = sprintf("Shiny.setInputValue('%s', %d, {priority:'event'})", ns("draft"), i)),
              actionButton(ns(paste0("s_", i)), "Save version", class = "btn-brand sm",
                           onclick = sprintf("Shiny.setInputValue('%s', %d, {priority:'event'})", ns("save"), i))))
      }))
    })
    observe({ q <- qs(); for (i in seq_len(nrow(q))) local({ k <- i; lim <- num0(q$word_limit[k])
      output[[paste0("wc_", k)]] <- renderUI({ n <- wc(input[[paste0("t_", k)]])
        span(class = if (lim > 0 && n > lim) "pill pill-confidential" else "pill pill-ok", sprintf("%d / %s words", n, if (lim > 0) lim else "-")) }) }) })
    context_text <- function() {
      o <- claude_safe(ctx$data$programmes()); o <- o[o$programme_id == input$opp, ]
      t <- latest_by(ctx$read("tasks"), "task_id"); t <- t[t$project_id == input$opp, ]
      r <- claude_safe(latest_by(ctx$read("risks"), "risk_id")); r <- r[r$programme_id == input$opp, ]
      c <- latest_by(ctx$read("consortium"), c("programme_id", "email")); c <- c[c$programme_id == input$opp & c$status != "declined", ]
      pe <- latest_by(ctx$read("people"), "person_id")
      b <- latest_by(ctx$read("budget"), "budget_id"); b <- b[b$programme_id == input$opp & b$category != "deleted", ]
      ins <- claude_safe(ctx$read("insights")); ins <- ins[ins$programme_id == input$opp, ]
      if (!nrow(o)) stop("This opportunity is confidential, so it is not sent to Claude.")
      paste0("Opportunity: ", o$programme_name, " (", o$funder, "). ", o$summary, "\nConditions: ", o$conditions,
             "\nCompany: ", ctx$settings()$company_profile,
             "\nConsortium: ", paste(sprintf("%s (%s, %s)", pe$organisation[match(c$email, tolower(pe$email))], c$role, c$email), collapse = "; "),
             "\nWork packages: ", paste(unique(t$work_package), collapse = "; "), "\nTasks: ", paste(t$task, collapse = "; "),
             "\nRisks: ", paste(r$risk, "->", r$mitigation, collapse = "; "),
             "\nBudget: GBP ", format(sum(num0(b$amount_gbp)), big.mark = ","), " total",
             "\nEvidence: ", paste(ins$text, collapse = "; "))
    }
    observeEvent(input$draft, {
      team_only(ctx); i <- input$draft; q <- qs()[input$draft, ]
      txt <- tryCatch(context_text(), error = function(e) { showNotification(safe_error_text(e), type = "warning"); NULL }); req(txt)
      prompt <- paste0("Draft the answer to this grant application question.\nQuestion: ", q$question, "\nGuidance: ", q$guidance,
                       "\nWord limit: ", q$word_limit, " (stay under it).\nUse only the facts below; where a fact is missing, write [ADD: what is needed] instead of inventing it.\n\n",
                       txt, "\n\nBritish English, plain and specific. Reply with the answer text only.")
      res <- tryCatch(withProgress(message = "Drafting...", claude_call(prompt, max_tokens = 2000)), error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL }); req(res)
      updateTextAreaInput(session, paste0("t_", i), value = trimws(res$text))
      showNotification("Draft added. Check every [ADD: ...] gap before saving.", type = "message", duration = 8)
    })
    observeEvent(input$save, {
      team_only(ctx); i <- input$save; q <- qs()[i, ]; txt <- input[[paste0("t_", i)]] %||% ""
      v <- max(c(0, num0(ans()$version[ans()$question_no == q$question_no]))) + 1
      store_append("answers", data.frame(programme_id = input$opp, set_id = input$set, question_no = q$question_no, version = as.character(v),
        text = txt, words = as.character(wc(txt)), updated_by = ctx$user(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification(paste("Saved version", v), type = "message")
    })
    output$dl <- downloadHandler(filename = function() paste0("application_", Sys.Date(), ".md"), content = function(f) {
      q <- qs(); a <- ans(); o <- ctx$data$programmes(); o <- o[o$programme_id == input$opp, ]
      out <- c(paste("#", o$programme_name), "")
      for (i in seq_len(nrow(q))) { x <- a[a$question_no == q$question_no[i], ]; x <- x[order(-num0(x$version)), ]
        out <- c(out, paste0("## ", q$question_no[i], ". ", q$question[i], " (", if (nrow(x)) x$words[1] else 0, "/", q$word_limit[i], " words)"), "",
                 if (nrow(x)) x$text[1] else "_Not written yet._", "") }
      ctx$log_view("answers", input$opp, "download"); writeLines(out, f) })
  })
}
