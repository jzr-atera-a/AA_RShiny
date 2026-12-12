# ---- module ----------------------------------------------
# id:           partner_documents
# name:         Partner documents
# icon:         folder-open
# description:  Partners upload letters of support, finance forms and CVs to a bid; files go to Google Drive and tick off what is owed
# packages:     shiny, DT
# -----------------------------------------------------------
# Files are saved on Google Drive under Bids/<bid>/<partner>/ (R/drive.R, either mode). Each upload is a row in documents,
# and the partner's consortium entry gets the document added to "received" (a new consortium row: same columns as before).
# Partners see and upload only their own documents; the team sees all of a bid's documents.

DOC_TYPES <- c("Letter of support", "Finance form", "CV", "Partnership agreement", "Quote", "Other")
DOC_MAX_MB <- 20

partner_documents_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("drive_note")),
    card(NULL, layout_columns(col_widths = c(6, 6),
      selectInput(ns("pid"), "Bid", NULL, width = "100%"),
      uiOutput(ns("who_ui")))),
    layout_columns(col_widths = c(5, 7),
      card("Upload a document",
        uiOutput(ns("owed")),
        selectInput(ns("dtype"), "What is it", DOC_TYPES, width = "100%"),
        fileInput(ns("file"), NULL, accept = c(".pdf", ".docx", ".doc", ".xlsx", ".xls", ".png", ".jpg", ".jpeg", ".txt"), buttonLabel = "Choose file"),
        textInput(ns("note"), "Note (optional)", width = "100%"),
        actionButton(ns("upload"), "Upload", class = "btn-brand", icon = icon("cloud-arrow-up")),
        uiOutput(ns("status"))),
      card("Documents for this bid", DTOutput(ns("list")),
        div(class = "btn-row", downloadButton(ns("dl"), "Download selected", class = "btn-ghost sm"),
            uiOutput(ns("del_btn"), inline = TRUE)))))
}

partner_documents_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    output$drive_note <- renderUI(if (!drive_ready(ctx$settings()))
      note("warn", "Google Drive is not set up yet, so documents cannot be stored. The owner can set it up in Admin > Google Drive."))
    observe({ ch <- programme_choices(ctx$programmes(), c("Team up", "Decide", "Plan", "Write", "Deliver"))
              updateSelectInput(session, "pid", choices = ch, selected = pick_sel(isolate(input$pid), ch, ctx$handoff$programme)) })
    members <- reactive({ c <- ctx$data$consortium(); c[c$programme_id == (input$pid %||% "") & c$status != "declined", , drop = FALSE] })
    output$who_ui <- renderUI({
      m <- members()
      if (ctx$is_partner()) return(p(class = "small", "Uploading as ", tags$b(ctx$user())))
      selectInput(ns("who"), "Partner", named(m$email, paste0(ifelse(nzchar(m$name), m$name, m$email), ifelse(nzchar(m$organisation), paste0(" (", m$organisation, ")"), ""))), width = "100%")
    })
    who <- reactive(if (ctx$is_partner()) tolower(ctx$user()) else tolower(input$who %||% ""))
    output$owed <- renderUI({
      m <- members(); r <- m[m$email == who(), , drop = FALSE]; if (!nrow(r)) return(NULL)
      left <- setdiff(split_list(r$documents_owed), split_list(r$documents_received))
      if (length(left)) { updateSelectInput(session, "dtype", choices = unique(c(left, DOC_TYPES)), selected = left[1])
                          note("info", "Still to come from ", r$name %|% r$email, ": ", paste(left, collapse = ", "), ".") }
      else note("ok", "Everything owed has been received.")
    })
    docs <- reactive({
      d <- latest_by(ctx$table("documents")(), "doc_id", "uploaded_at"); d <- d[!is_true_vec(d$deleted) & d$programme_id == (input$pid %||% ""), , drop = FALSE]
      if (ctx$is_partner()) d <- d[d$email == tolower(ctx$user()), , drop = FALSE]
      d[order(d$uploaded_at, decreasing = TRUE), , drop = FALSE]
    })
    output$list <- renderDT({ d <- docs()
      datatable(data.frame(Partner = d$email, Document = d$doc_type, File = d$file_name, `Size (KB)` = round(num(d$size_bytes) / 1024),
                           Uploaded = substr(d$uploaded_at, 1, 16), By = d$uploaded_by, Note = d$note, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(dom = "tip", pageLength = 10, scrollX = TRUE)) })
    sel <- reactive({ i <- input$list_rows_selected; if (length(i)) docs()[i, , drop = FALSE] else NULL })
    output$del_btn <- renderUI({ r <- sel(); req(r, !ctx$is_partner() || tolower(r$uploaded_by) == tolower(ctx$user()))
      actionButton(ns("del"), "Remove from the list", class = "btn-ghost sm", icon = icon("trash")) })
    observeEvent(input$del, { r <- sel(); req(r); r$deleted <- "TRUE"; store_append("documents", r[, SCHEMAS$documents], user = ctx$user()); ctx$bump() })

    observeEvent(input$upload, {
      f <- input$file; pid <- input$pid %||% ""; e <- who()
      if (is.null(f)) return(output$status <- renderUI(note("warn", "Choose a file first.")))
      if (!nzchar(pid) || !valid_email(e)) return(output$status <- renderUI(note("warn", "Choose the bid and the partner.")))
      if (ctx$is_partner() && !e %in% members()$email) return(output$status <- renderUI(note("bad", "You are not in this bid's consortium.")))
      if (f$size > DOC_MAX_MB * 1024^2) return(output$status <- renderUI(note("bad", sprintf("The file is over %d MB.", DOC_MAX_MB))))
      if (!drive_ready(ctx$settings())) return(output$status <- renderUI(note("bad", "Google Drive is not set up (Admin > Google Drive).")))
      prog <- ctx$programmes(); pname <- prog$programme_name[prog$programme_id == pid][1]
      m <- members(); r <- m[m$email == e, , drop = FALSE]
      partner_label <- if (nrow(r) && nzchar(r$organisation)) paste(r$organisation, "-", e) else e
      ext <- tolower(tools::file_ext(f$name))
      mime <- switch(ext, pdf = "application/pdf", docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                     doc = "application/msword", xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                     xls = "application/vnd.ms-excel", png = "image/png", jpg = , jpeg = "image/jpeg", txt = "text/plain", "application/octet-stream")
      fname <- paste0(safe_name(input$dtype, 40), " - ", safe_name(tools::file_path_sans_ext(f$name), 80), if (nzchar(ext)) paste0(".", ext))
      res <- withProgress(message = "Uploading to Google Drive...", tryCatch(
        drive_save_file(c("Bids", safe_name(pname, 80), safe_name(partner_label, 80)), fname, readBin(f$datapath, "raw", f$size), mime, ctx$settings()),
        error = function(err) list(err = safe_error_text(err))))
      if (!is.null(res$err)) return(output$status <- renderUI(note("bad", res$err)))
      store_append("documents", data.frame(doc_id = new_id("doc"), programme_id = pid, email = e, doc_type = input$dtype, file_name = fname,
        drive_path = res$path, drive_id = res$id, size_bytes = as.character(f$size), uploaded_by = tolower(ctx$user()), uploaded_at = now_ts(),
        note = trimws(input$note %||% ""), deleted = "FALSE", stringsAsFactors = FALSE), user = ctx$user())
      # tick it off in the consortium (a newer row with the same columns)
      if (nrow(r)) { r$documents_received <- paste(unique(c(split_list(r$documents_received), input$dtype)), collapse = "; ")
                     r$documents_owed <- paste(unique(c(split_list(r$documents_owed), input$dtype)), collapse = "; ")
                     r$updated_at <- now_ts(); r$updated_by <- ctx$user(); store_append("consortium", r, user = ctx$user()) }
      notify(c(cfg$admin_emails, m$email[m$role == "lead"]), "document", paste(input$dtype, "received for", pname),
             paste("From", partner_label, "-", fname), "teamup", "partner_documents", pid, skip = ctx$user())
      updateTextInput(session, "note", value = ""); ctx$bump()
      output$status <- renderUI(note("ok", "Uploaded to Google Drive: ", res$path, ". Marked as received."))
    })
    output$dl <- downloadHandler(filename = function() sel()$file_name %||% "document", content = function(file) {
      r <- sel(); req(r); writeBin(drive_get_raw(r$drive_id, ctx$settings()), file) })
  })
}
