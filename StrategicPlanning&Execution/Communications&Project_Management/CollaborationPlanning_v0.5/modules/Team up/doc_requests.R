# ---- module ----------------------------------------------
# id:           doc_requests
# name:         Document requests
# icon:         file-arrow-up
# description:  Ask partners for letters of support, finance forms and other documents by a date; they upload them, you accept or send back
# packages:     shiny, DT
# -----------------------------------------------------------

doc_requests_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("storage_note")),
    card("Ask for a document",
      layout_columns(col_widths = c(4, 4, 4),
        selectInput(ns("opp"), "Opportunity", character(0)),
        selectizeInput(ns("who"), "From", character(0), multiple = TRUE, options = list(create = TRUE, placeholder = "Partners on this bid")),
        selectInput(ns("type"), "Document", DOC_TYPES)),
      layout_columns(col_widths = c(5, 5, 2),
        textInput(ns("title"), "Title", width = "100%", placeholder = "e.g. Letter of support on headed paper"),
        textInput(ns("detail"), "What it must say or include", width = "100%"),
        dateInput(ns("due"), "Due by", value = Sys.Date() + 7)),
      checkboxInput(ns("email"), "Email them now with an upload link", TRUE),
      actionButton(ns("ask"), "Ask", class = "btn-brand", icon = icon("paper-plane"))),
    card("Requests", checkboxInput(ns("open_only"), "Only ones not yet accepted", TRUE), DTOutput(ns("list")), uiOutput(ns("actions"))))
}

doc_requests_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    output$storage_note <- renderUI(if (!drive_ready()) note("warn", "Uploaded files are kept on this server only. On shinyapps.io they are lost when the app restarts: ",
      "set a Google shared-drive folder in Admin > General settings (Drive folder for uploads) and share it with the service account."))
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe({ req(nzchar(input$opp %||% ""))
      cons <- latest_by(ctx$read("consortium"), c("programme_id", "email")); cons <- cons[cons$programme_id == input$opp & cons$status != "declined", ]
      dl <- deals_latest(ctx$read("deals")); dl <- dl[dl$programme_id == input$opp & dl$status %in% c("offered", "accepted"), ]
      em <- unique(tolower(c(cons$email, dl$email))); updateSelectizeInput(session, "who", choices = choices_of(em, em)) })
    observeEvent(input$type, { if (!nzchar(input$title %||% "")) updateTextInput(session, "title", value = names(DOC_TYPES)[DOC_TYPES == input$type]) })
    reqs <- reactive({ d <- docs_latest(ctx$read("doc_requests")); d <- d[d$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      if (isTRUE(input$open_only)) d <- d[d$status != "accepted", , drop = FALSE]; d[order(d$due_date), , drop = FALSE] })

    observeEvent(input$ask, {
      team_only(ctx); req(nzchar(input$opp %||% ""))
      who <- unique(tolower(trimws(input$who %||% character(0)))); who <- who[grepl("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", who, perl = TRUE)]
      if (!length(who)) return(showNotification("Pick at least one person.", type = "warning"))
      if (!nzchar(trimws(input$title))) return(showNotification("Give the document a title.", type = "warning"))
      o <- ctx$data$programmes(); o <- o[o$programme_id == input$opp, ]
      sent <- 0
      for (x in who) {
        rid <- new_doc_request(input$opp, x, input$type, trimws(input$title), trimws(input$detail %||% ""), format(input$due), ctx$user())
        if (isTRUE(input$email)) sent <- sent + tryCatch({ send_email(x, paste0("Document needed by ", format(input$due), ": ", trimws(input$title)),
          paste0("Hello,\n\nFor our bid to ", o$programme_name, " we need from you:\n\n  ", trimws(input$title), "\n  ",
                 trimws(input$detail %||% ""), "\n  Due by: ", format(input$due, "%d %B %Y"), "\n\nYou can upload it straight into the app:\n",
                 link_line(x, "partners/my_documents", ctx$user()), "\n\nThank you,\n", ctx$settings()$org_name, "\n")); 1 },
          error = function(e) { showNotification(paste("Not emailed to", x, ":", safe_error_text(e)), type = "warning"); 0 })
      }
      ctx$bump(); showNotification(sprintf("%d request(s) made%s.", length(who), if (isTRUE(input$email)) sprintf(", %d emailed", sent) else ""), type = "message")
      updateTextInput(session, "title", value = ""); updateTextInput(session, "detail", value = "")
    })
    output$list <- renderDT({
      d <- reqs(); late <- d$due_date < today_chr() & !d$status %in% DOC_DONE
      datatable(data.frame(Due = d$due_date, From = d$email, Document = d$title, Opportunity = opp_name(d$programme_id, ctx$data$programmes()),
        Status = ifelse(late, "LATE", d$status), File = d$file_name, Uploaded = substr(d$uploaded_at, 1, 16), Note = d$review_note, check.names = FALSE),
        rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip", scrollX = TRUE)) |>
        formatStyle("Status", color = styleEqual(c("LATE", "uploaded", "accepted", "rejected"), c("#c0392b", "#d68910", "#2f9e6e", "#c0392b")), fontWeight = "bold")
    })
    picked <- reactive({ k <- input$list_rows_selected; d <- reqs(); if (length(k) && k <= nrow(d)) d[k, ] else NULL })
    output$actions <- renderUI({
      r <- picked(); req(r)
      tagList(hr(), p(tags$b(r$title), " from ", r$email, " - ", r$status),
        div(class = "btn-row",
          if (nzchar(r$file_ref)) downloadButton(ns("get"), paste("Download", r$file_name), class = "btn-ghost sm"),
          if (r$status == "uploaded") actionButton(ns("accept"), "Accept", class = "btn-brand sm"),
          if (r$status %in% c("uploaded", "requested")) actionButton(ns("reject"), if (r$status == "uploaded") "Send back" else "Chase", class = "btn-ghost sm"),
          actionButton(ns("cancel"), "Cancel request", class = "btn-ghost sm")),
        textInput(ns("why"), "Note to them (for Send back)", width = "100%"))
    })
    output$get <- downloadHandler(filename = function() picked()$file_name, content = function(file) {
      r <- picked(); ctx$log_view("document", r$request_id, "download", "shared"); file_get(r$file_ref, r$file_where, file) })
    observeEvent(input$accept, { team_only(ctx); r <- picked(); req(r)
      update_doc(r, list(status = "accepted", reviewed_by = ctx$user(), reviewed_at = now_ts(), review_note = ""), ctx$user()); ctx$bump()
      tryCatch(send_email(r$email, paste("Received, thank you:", r$title), paste0("Hello,\n\nWe have your ", r$title, ". Thank you.\n\n", ctx$settings()$org_name, "\n")), error = function(e) NULL) })
    observeEvent(input$reject, { team_only(ctx); r <- picked(); req(r)
      why <- trimws(input$why %||% "")
      if (r$status == "uploaded") { if (!nzchar(why)) return(showNotification("Say what needs changing.", type = "warning"))
        update_doc(r, list(status = "rejected", reviewed_by = ctx$user(), reviewed_at = now_ts(), review_note = why), ctx$user()) }
      ok <- tryCatch({ send_email(r$email, paste(if (r$status == "uploaded") "Please send a new version:" else "Reminder:", r$title),
        paste0("Hello,\n\n", if (nzchar(why)) paste0(why, "\n\n") else "", r$title, " is due by ", r$due_date, ".\n\n",
               link_line(r$email, "partners/my_documents", ctx$user()), "\n\n", ctx$settings()$org_name, "\n")); TRUE },
        error = function(e) { showNotification(safe_error_text(e), type = "warning"); FALSE })
      ctx$bump(); if (ok) showNotification("Sent.", type = "message") })
    observeEvent(input$cancel, { team_only(ctx); r <- picked(); req(r); update_doc(r, list(status = "cancelled"), ctx$user()); ctx$bump() })
  })
}
