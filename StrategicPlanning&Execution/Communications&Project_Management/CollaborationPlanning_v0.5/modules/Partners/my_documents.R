# ---- module ----------------------------------------------
# id:           my_documents
# name:         Your documents
# icon:         file-arrow-up
# description:  Documents the team has asked you for, with due dates; upload each one here
# packages:     shiny, DT
# -----------------------------------------------------------

my_documents_ui <- function(id) {
  ns <- NS(id)
  tagList(card("Documents we need from you", DTOutput(ns("list")), uiOutput(ns("upload_box"))))
}

my_documents_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    mine <- reactive({ d <- docs_latest(ctx$read("doc_requests")); d <- d[tolower(d$email) == tolower(ctx$user()), , drop = FALSE]; d[order(d$status == "accepted", d$due_date), , drop = FALSE] })
    output$list <- renderDT({
      d <- mine(); o <- ctx$data$all_programmes()
      datatable(data.frame(Due = d$due_date, `Days left` = as.integer(as.Date(d$due_date) - Sys.Date()), Document = d$title, `What it must include` = d$detail,
        For = o$programme_name[match(d$programme_id, o$programme_id)], Status = d$status, `Note from the team` = d$review_note, `Your file` = d$file_name, check.names = FALSE),
        rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "tip", scrollX = TRUE, language = list(emptyTable = "Nothing is needed from you right now."))) |>
        formatStyle("Days left", color = styleInterval(c(-1, 3), c("#c0392b", "#d68910", "inherit")), fontWeight = "bold")
    })
    picked <- reactive({ k <- input$list_rows_selected; d <- mine(); if (length(k) && k <= nrow(d)) d[k, ] else NULL })
    output$upload_box <- renderUI({
      r <- picked()
      if (is.null(r)) return(p(class = "muted small", "Choose a row to upload its document."))
      if (r$status == "accepted") return(note("ok", "The team has accepted this one. Thank you."))
      tagList(hr(), h5(r$title),
        if (r$status == "rejected") note("warn", "The team asked for a new version: ", r$review_note),
        fileInput(ns("file"), paste0("Choose the file (", paste(head(UPLOAD_TYPES, 10), collapse = ", "), "...; up to ", ctx$settings()$max_upload_mb, " MB)"), width = "100%"),
        actionButton(ns("send"), "Upload", class = "btn-brand", icon = icon("upload")))
    })
    observeEvent(input$send, {
      r <- picked(); f <- input$file; req(r)
      if (is.null(f)) return(showNotification("Choose a file first.", type = "warning"))
      ext <- tolower(tools::file_ext(f$name)); mb <- f$size / 1024^2
      if (!ext %in% UPLOAD_TYPES) { unlink(f$datapath); return(showNotification(paste("Files of type", ext, "cannot be uploaded here."), type = "error")) }
      if (mb > max(1, num0(ctx$settings()$max_upload_mb))) { unlink(f$datapath); return(showNotification(sprintf("The file is %.1f MB; the limit is %s MB.", mb, ctx$settings()$max_upload_mb), type = "error")) }
      res <- tryCatch(withProgress(message = "Uploading...", file_put(f$datapath, f$name, f$type %||% "application/octet-stream")), error = function(e) e)
      unlink(f$datapath)
      if (inherits(res, "error")) return(showNotification(safe_error_text(res), type = "error", duration = 10))
      update_doc(r, list(status = "uploaded", file_name = safe_file_name(f$name), file_ref = res$ref, file_where = res$where,
                         file_size = as.character(round(f$size)), uploaded_at = now_ts(), review_note = ""), ctx$user())
      txt <- sprintf("%s uploaded %s (%s).", ctx$user(), r$title, safe_file_name(f$name))
      if (mail_ready() && nzchar(r$requested_by)) tryCatch(send_email(r$requested_by, paste("Uploaded:", r$title), paste0(txt, "\n\nTeam up > Document requests to accept it.\n", cfg$app_url)), error = function(e) NULL)
      notify_event("assign", txt); ctx$bump(); showNotification("Uploaded. Thank you: the team has been told.", type = "message")
    })
  })
}
