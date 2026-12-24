# modules/Communications/send_email.R
# Subtab: Send Email (under the "Communications" main tab)
# Prefilled automatically when arriving from Customise Communication's
# "Send Email" button (reads to/subject/body off the shared api_manager).

send_email_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(title = "Compose Email", status = "info", solidHeader = TRUE, width = 12,
          radioButtons(ns("via"), "Send with:", inline = TRUE, c("SMTP Settings" = "smtp", "The Titan mailbox" = "titan")),
          textInput(ns("email_to"), "To:", placeholder = "recipient@example.com", width = "100%"),
          helpText("Separate multiple addresses with commas"),
          textInput(ns("email_cc"), "CC (optional, comma-separated):", placeholder = "colleague@example.com", width = "100%"),
          radioButtons(ns("mode"), NULL, inline = TRUE,
                       c("Regular email" = "regular", "Invite (calendar invitation)" = "invite")),
          textInput(ns("email_subject"), "Subject:", placeholder = "Enter subject", width = "100%"),
          br(),
          textAreaInput(ns("email_body"), "Message:", placeholder = "Type message...", height = "300px", width = "100%"),
          conditionalPanel(sprintf("input['%s'] == 'invite'", ns("mode")),
            hr(),
            h4(icon("calendar-check"), " Calendar invitation"),
            p("The email carries a calendar invitation (.ics): the recipient's email app shows ",
              tags$strong("Yes / No / Maybe"), " buttons and can add the meeting to their calendar. ",
              "Answers are emailed back to the sending mailbox (SMTP Settings). The same .ics is also attached as a file."),
            textInput(ns("inv_title"), "Meeting title (empty = the Subject)", value = "", width = "100%"),
            fluidRow(
              column(3, dateInput(ns("inv_date"), "Date", Sys.Date(), weekstart = 1)),
              column(2, textInput(ns("inv_start"), "Start (HH:MM)", "10:00")),
              column(2, numericInput(ns("inv_duration"), "Minutes", 60, min = 5, step = 5)),
              column(5, selectInput(ns("inv_tz"), "Time zone", BOS_TIMEZONES, selected = bos_tz_local_default()))
            ),
            textInput(ns("inv_location"), "Location / video-call link", value = "", width = "100%"),
            tags$details(tags$summary("Show the invitation (.ics) that will be sent"),
                         verbatimTextOutput(ns("ics_preview")))
          ),
          br(),
          h4(icon("paperclip"), " Attachments"),
          fluidRow(
            column(6, shinyFiles::shinyFilesButton(ns("saved_files"), "Add saved files (save folder)", "Saved files to attach", multiple = TRUE, icon = icon("folder-open"))),
            column(6, actionButton(ns("drive_files"), "Add files from Google Drive", icon = icon("google-drive")))),
          br(),
          div(class = "file-upload-box",
              fileInput(ns("email_attachments"), "Attach other files:", multiple = TRUE, buttonLabel = "Browse...", placeholder = "No files selected")),
          uiOutput(ns("att_list")),
          checkboxInput(ns("as_links"), "Over 20 MB: send the files as Google Drive links (each link opens only for the recipients - the To and CC addresses)", TRUE),
          hub_outreach_options_ui(ns, "email"),
          br(),
          fluidRow(column(12, actionButton(ns("send_email_btn"), "Send Email", icon = icon("paper-plane"),
                                            class = "btn-primary", width = "100%", style = "font-size: 18px; padding: 15px;")))
      )
    )
  )
}

send_email_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    # Prefill whenever this tab becomes visible with pending handoff data
    observeEvent(api_manager$generated_message(), {
      msg <- api_manager$generated_message()
      if (!is.null(msg) && nchar(msg) > 0) {
        updateTextAreaInput(session, "email_body", value = msg)
        if (!is.null(api_manager$selected_contact_email())) {
          updateTextInput(session, "email_to", value = api_manager$selected_contact_email())
        }
        if (nchar(api_manager$pending_email_subject()) > 0) {
          updateTextInput(session, "email_subject", value = api_manager$pending_email_subject())
        }
      }
    }, ignoreInit = TRUE)

    split_addr <- function(x) { a <- trimws(unlist(strsplit(x %||% "", "[,;]"))); a[nzchar(a)] }

    # ---- attachments: saved files (save folder), Google Drive files (the app's own), uploaded files; 20 MB in all
    LIMIT <- 20 * 1024^2
    picked <- reactiveVal(data.frame(path = character(0), name = character(0), stringsAsFactors = FALSE))
    drive_sel <- reactiveVal(data.frame(id = character(0), name = character(0), size = numeric(0), stringsAsFactors = FALSE))
    roots <- c("Save folder" = std_save_folder(TRUE), get_volume_roots())
    roots <- roots[vapply(roots, function(r) { dir.create(r, recursive = TRUE, showWarnings = FALSE); dir.exists(r) }, TRUE)]
    shinyFiles::shinyFileChoose(input, "saved_files", roots = roots, session = session)
    observeEvent(input$saved_files, {
      f <- tryCatch(shinyFiles::parseFilePaths(roots, input$saved_files), error = function(e) NULL)
      if (is.null(f) || !nrow(f)) return()
      d <- rbind(picked(), data.frame(path = as.character(f$datapath), name = as.character(f$name), stringsAsFactors = FALSE))
      picked(d[!duplicated(d$path), , drop = FALSE])
    })
    observeEvent(input$drive_files, {
      fl <- tryCatch(gd_session_client(session)$recent_files(), error = function(e) e)
      if (inherits(fl, "error")) return(showNotification(paste("Google Drive:", conditionMessage(fl)), type = "error", duration = 10))
      if (!nrow(fl)) return(showNotification("No files saved to Google Drive by the app yet.", type = "warning"))
      showModal(modalDialog(title = "Files saved to Google Drive", size = "l", easyClose = TRUE,
        checkboxGroupInput(session$ns("drive_pick"), NULL, choiceNames = sprintf("%s (%.1f MB)", fl$name, fl$size / 1024^2), choiceValues = fl$id, selected = drive_sel()$id, width = "100%"),
        footer = tagList(modalButton("Cancel"), actionButton(session$ns("drive_ok"), "Add", class = "btn-primary"))))
      session$userData$drive_list <- fl
    })
    observeEvent(input$drive_ok, {
      fl <- session$userData$drive_list
      drive_sel(fl[fl$id %in% (input$drive_pick %||% character(0)), c("id", "name", "size"), drop = FALSE]); removeModal()
    })
    att_size <- function() {
      up <- input$email_attachments
      sum(file.size(picked()$path), na.rm = TRUE) + sum(drive_sel()$size, na.rm = TRUE) + (if (is.null(up)) 0 else sum(up$size))
    }
    output$att_list <- renderUI({
      p <- picked(); d <- drive_sel(); tot <- att_size()
      tagList(
        if (nrow(p)) tags$div(tags$b("Saved files: "), paste(p$name, collapse = ", "), " ", actionLink(session$ns("clear_saved"), "(remove)")),
        if (nrow(d)) tags$div(tags$b("From Google Drive: "), paste(d$name, collapse = ", "), " ", actionLink(session$ns("clear_drive"), "(remove)")),
        tags$div(style = if (tot > LIMIT) "color:#c0392b" else "color:#5b6475", sprintf("Total: %.1f MB of 20 MB that can be attached.", tot / 1024^2)))
    })
    observeEvent(input$clear_saved, picked(picked()[0, , drop = FALSE]))
    observeEvent(input$clear_drive, drive_sel(drive_sel()[0, , drop = FALSE]))

    # the invitation, built from the form (NULL + message when something is missing)
    invite_text <- function() {
      title <- trimws(input$inv_title %||% ""); if (!nzchar(title)) title <- trimws(input$email_subject %||% "")
      if (!nzchar(title)) stop("Give the meeting a title (or a Subject).")
      if (is.null(input$inv_date) || is.na(input$inv_date)) stop("Pick the meeting date.")
      st <- trimws(input$inv_start %||% "")
      if (!grepl("^([01]?[0-9]|2[0-3]):[0-5][0-9]$", st)) stop("Start time must be HH:MM, e.g. 10:00.")
      p <- as.integer(strsplit(st, ":")[[1]])
      dur <- suppressWarnings(as.integer(input$inv_duration)); if (is.na(dur) || dur < 5) dur <- 60L
      ics_invite_text(uid = paste0(uuid::UUIDgenerate(), "@business-operations-suite"), title = title,
                      date = as.Date(input$inv_date), start_min = p[1] * 60 + p[2], duration_min = dur,
                      tz = input$inv_tz, organizer_email = api_manager$smtp_username %||% "organizer@example.com",
                      to = split_addr(input$email_to), cc = split_addr(input$email_cc),
                      location = trimws(input$inv_location %||% ""), description = input$email_body %||% "")
    }
    output$ics_preview <- renderText({
      req(identical(input$mode, "invite"))
      tryCatch(invite_text(), error = function(e) paste("Not ready yet:", conditionMessage(e)))
    })

    # Preview with checks, then send only on confirmation (Hub WP11)
    observeEvent(input$send_email_btn, {
      to <- split_addr(input$email_to); cc <- split_addr(input$email_cc)
      n_att <- (if (is.null(input$email_attachments)) 0 else nrow(input$email_attachments)) + nrow(picked()) + nrow(drive_sel())
      chk <- hub_email_checks(to, cc, input$email_subject %||% "", input$email_body %||% "", n_att)
      showModal(modalDialog(title = "Send this e-mail?", size = "l", easyClose = TRUE,
        tags$p(tags$b("To: "), paste(to, collapse = ", "), if (length(cc)) tagList(tags$br(), tags$b("Cc: "), paste(cc, collapse = ", "))),
        tags$p(tags$b("Subject: "), input$email_subject),
        tags$div(style = "white-space:pre-wrap;background:#F6FAFA;border:1px solid #D5E3E2;border-radius:8px;padding:10px;max-height:280px;overflow:auto", input$email_body),
        hub_post_checks_ui(chk),
        footer = tagList(modalButton("Cancel"), if (hub_post_ok(chk)) actionButton(session$ns("send_email_ok"), "Send", icon = icon("paper-plane"), class = "btn-primary"))))
    })
    observeEvent(input$send_email_ok, {
      removeModal()
      titan <- identical(input$via, "titan")
      tc <- if (titan) tryCatch(api_manager$dpet$titan_credentials(), error = function(e) list(user = "", pass = "")) else NULL
      if (titan && !nzchar(tc$user %||% "")) {
        showNotification("⚠ Sign in to the Titan mailbox first (Plans > Titan sign-in, or authenticateT.R in the keys folder).", type = "error", duration = 8)
        return()
      }
      if (!titan && !api_manager$smtp_connected) {
        showNotification("⚠ Open connection first in SMTP Configuration tab", type = "error", duration = 5)
        return()
      }
      if (input$email_to == "" || input$email_subject == "" || input$email_body == "") {
        showNotification("Fill To, Subject, Message", type = "error", duration = 5)
        return()
      }

      showNotification("📧 Sending...", type = "message", duration = NULL, id = "sending")

      tryCatch({
        to_addresses <- split_addr(input$email_to)
        cc_addresses <- split_addr(input$email_cc)
        calendar <- if (identical(input$mode, "invite")) list(text = invite_text(), method = "REQUEST", filename = "invite.ics") else NULL

        attachments <- list()
        if (!is.null(input$email_attachments)) {
          attachments <- lapply(seq_len(nrow(input$email_attachments)), function(i) {
            list(path = input$email_attachments$datapath[i], name = input$email_attachments$name[i])
          })
        }
        p <- picked(); for (i in seq_len(nrow(p))) attachments[[length(attachments) + 1]] <- list(path = p$path[i], name = p$name[i])
        d <- drive_sel(); body <- input$email_body
        if (att_size() <= LIMIT) {
          if (nrow(d)) { g <- gd_session_client(session)
            for (i in seq_len(nrow(d))) { f <- tempfile(); writeBin(g$download(d$id[i]), f); attachments[[length(attachments) + 1]] <- list(path = f, name = d$name[i]) } }
        } else {
          if (!isTRUE(input$as_links)) stop(sprintf("The attachments are %.1f MB - more than 20 MB. Remove some, or tick 'send as Google Drive links'.", att_size() / 1024^2))
          # too big to attach: every file goes as a Drive link that only the recipients can open
          g <- gd_session_client(session)
          folder <- g$ensure_path(g$app_folder(), c("Email attachments", format(Sys.Date())))
          ids <- if (nrow(d)) data.frame(id = d$id, name = d$name, stringsAsFactors = FALSE) else data.frame(id = character(0), name = character(0))
          for (a in attachments) { up <- g$upload(folder, a$name, readBin(a$path, "raw", file.size(a$path)), gd_mime(tools::file_ext(a$name)))
                                   ids <- rbind(ids, data.frame(id = up$id, name = a$name, stringsAsFactors = FALSE)) }
          links <- vapply(seq_len(nrow(ids)), function(i) { l <- ""; for (r in unique(c(to_addresses, cc_addresses))) l <- g$share_with(ids$id[i], r); paste0(ids$name[i], ": ", l) }, "")
          body <- paste0(body, "\n\nFiles (open with your e-mail address):\n", paste(links, collapse = "\n"))
          attachments <- list()
        }
        if (!length(attachments)) attachments <- NULL
        # 1.4.30: one send step (R/hub_outreach.R) - same engines, plus campaign tags, the log and a follow-up
        fu <- input$ob_follow; fu <- if (length(fu) && !is.na(fu[1]) && nzchar(as.character(fu[1]))) as.Date(fu[1]) else NA
        sel <- tryCatch(shiny::isolate(api_manager$selected_contact()), error = function(e) NULL)
        res <- hub_send_mail(api_manager, to_addresses, input$email_subject, body, cc = cc_addresses, attachments = attachments,
                             calendar = calendar, account = if (titan) "titan" else "smtp",
                             campaign = input$ob_campaign %||% "", tag_links = isTRUE(input$ob_tag),
                             contact_id = if (!is.null(sel) && nrow(sel) && tolower(sel$email %||% "") %in% tolower(to_addresses)) sel$contact_id else "",
                             follow_up = fu)

        removeNotification(id = "sending")
        showNotification(paste0(if (is.null(calendar)) "✓ Sent to: " else "✓ Invitation sent to: ",
                                paste(c(to_addresses, cc_addresses), collapse = ", "),
                                " · campaign ", res$campaign, if (nzchar(res$commitment_id)) " · follow-up added to Commitments" else ""), type = "message", duration = 6)

        updateTextInput(session, "email_to", value = "")
        updateTextInput(session, "email_subject", value = "")
        updateTextAreaInput(session, "email_body", value = "")

      }, error = function(e) {
        removeNotification(id = "sending")
        showNotification(paste("✗ Failed:", e$message), type = "error", duration = 7)
      })
    })
  })
}
