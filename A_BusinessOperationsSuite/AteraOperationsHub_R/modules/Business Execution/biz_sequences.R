# modules/Business Execution/biz_sequences.R
# ---- module ----------------------------------------------
# id:           biz_sequences
# name:         E-mail Sequences
# icon:         stream
# description:  Follow-up sequences (day 0, day 3, ...) for chosen contacts; each step becomes a queue item; Stop when they reply
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.72. Engine: R/hub_bizexec.R (tables biz_sequences, biz_queue). Contacts: Communications & Web > Contacts.
# The app cannot see replies, so a reply is marked by hand with "Stop for this contact".

biz_sequences_ui <- function(id) {
  ns <- NS(id)
  step_ui <- function(i, day) wellPanel(style = "padding:8px 10px;margin-bottom:8px;background:#F7FBFB;border-radius:10px;",
    fluidRow(column(3, numericInput(ns(paste0("d", i)), sprintf("Step %d: day", i), value = day, min = 0)), column(9, textInput(ns(paste0("s", i)), "Subject:", width = "100%"))),
    textAreaInput(ns(paste0("b", i)), "Text:", rows = 4, width = "100%"))
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(
      box(title = tagList(icon("stream"), " Sequence"), status = "primary", solidHeader = TRUE, width = 6,
        selectInput(ns("pick"), "Sequence:", choices = c("+ New sequence" = ""), width = "100%"),
        textInput(ns("name"), "Name: *", width = "100%", placeholder = "e.g., Grant partner outreach"),
        p(class = "bx-note", "Up to 4 steps; leave a step empty to skip it. Use {first_name}, {full_name}, {company} and {job_title} in the subject and text."),
        step_ui(1, 0), step_ui(2, 3), step_ui(3, 7), step_ui(4, 14),
        actionButton(ns("save"), "Save sequence to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"), htmlOutput(ns("save_status"))),
      box(title = tagList(icon("user-plus"), " Enrol contacts"), status = "info", solidHeader = TRUE, width = 6,
        selectizeInput(ns("contacts"), "Contacts:", choices = NULL, multiple = TRUE, width = "100%", options = list(placeholder = "type a name or company")),
        fluidRow(column(6, dateInput(ns("start"), "Start on:", value = bx_today())), column(6, textInput(ns("campaign"), "Campaign:", placeholder = "defaults to the sequence name"))),
        radioButtons(ns("mode"), "Each step, when due:", choices = c("Confirm: wait for me to press Send" = "confirm", "Auto: send by itself in business hours" = "auto"), selected = bx_settings()$default_mode),
        actionButton(ns("enrol"), "Enrol", icon = icon("user-plus"), class = "btn-success", style = "width:100%;"), htmlOutput(ns("enrol_status")), hr(),
        h4(icon("hand-paper"), " They replied? Stop the rest"),
        fluidRow(column(8, selectInput(ns("stop_who"), NULL, choices = NULL, width = "100%")), column(4, actionButton(ns("stop"), "Stop", icon = icon("stop"), style = "width:100%;"))),
        htmlOutput(ns("stop_status")), hr(), DT::DTOutput(ns("progress"))))
  )
}

biz_sequences_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session)
    open_id <- reactiveVal("")   # the item being edited (set when picked and when saved; the dropdown may lag behind)
    st <- function(out, ok, txt) output[[out]] <- renderUI(tags$div(class = if (ok) "status-success" else "status-error", txt))
    sq <- reactive({ rev(); req(bx_opened(session, "biz_sequences")); if (!bx_connected(m)) return(data.frame()); tryCatch(bx_load(m, "sequences"), error = function(e) data.frame()) })
    q <- reactive({ rev(); req(bx_opened(session, "biz_sequences")); if (!bx_connected(m)) return(data.frame()); tryCatch(bx_load(m, "queue", all = TRUE), error = function(e) data.frame()) })
    contacts <- reactive({ rev(); req(bx_opened(session, "biz_sequences")); cc <- tryCatch(m$contacts_cache, error = function(e) NULL); if (is.null(cc) && bx_connected(m)) cc <- tryCatch(m$bq_load_contacts(), error = function(e) NULL)
      if (is.null(cc) || !nrow(cc)) return(data.frame()); cc[nzchar(cc$email %||% ""), , drop = FALSE] })
    observe({ s <- sq(); updateSelectInput(session, "pick", choices = c("+ New sequence" = "", if (NROW(s)) setNames(s$sequence_id, paste(s$sequence_id, "-", s$name))), selected = isolate(open_id())) })
    observe({ cc <- contacts(); if (!NROW(cc)) return()
      updateSelectizeInput(session, "contacts", choices = setNames(cc$contact_id, sprintf("%s (%s, %s)", cc$full_name, cc$company, cc$email)), server = TRUE) })
    observe({ d <- q(); s <- sq(); if (!NROW(d)) return(); d <- d[nzchar(d$sequence_id) & d$status %in% c("approved", "draft", "failed"), ]
      k <- unique(paste(d$sequence_id, d$recipients, sep = "|")); updateSelectInput(session, "stop_who", choices = setNames(k, sub("\\|", "  ", k))) })
    observeEvent(input$pick, { open_id(input$pick %||% ""); s <- sq(); r <- s[s$sequence_id == input$pick, ]; steps <- if (nrow(r)) bx_steps_parse(r$steps_json) else list()
      updateTextInput(session, "name", value = if (nrow(r)) r$name else "")
      for (i in 1:4) { x <- if (i <= length(steps)) steps[[i]] else list(day = c(0, 3, 7, 14)[i], subject = "", body = "")
        updateNumericInput(session, paste0("d", i), value = x$day); updateTextInput(session, paste0("s", i), value = x$subject); updateTextAreaInput(session, paste0("b", i), value = x$body) } }, ignoreInit = TRUE)
    observeEvent(input$save, {
      steps <- Filter(Negate(is.null), lapply(1:4, function(i) { s <- input[[paste0("s", i)]]; b <- input[[paste0("b", i)]]
        if (!nzchar(trimws(s %||% "")) && !nzchar(trimws(b %||% ""))) NULL else list(day = as.integer(input[[paste0("d", i)]]), subject = s, body = b) }))
      r <- tryCatch(bx_save_sequence(m, input$name, steps, open_id()), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(st("save_status", FALSE, attr(r, "err")))
      st("save_status", TRUE, sprintf("Saved %s with %d step(s) (biz_sequences).", r, length(steps))); bx_bump(session); open_id(r); updateSelectInput(session, "pick", selected = r) })
    observeEvent(input$enrol, {
      if (!nzchar(open_id())) return(st("enrol_status", FALSE, "Pick (or save) the sequence first."))
      cc <- contacts(); cc <- cc[cc$contact_id %in% input$contacts, , drop = FALSE]
      start <- as.POSIXct(paste(input$start, bx_settings()$start), tz = "")
      r <- tryCatch(bx_enrol(m, open_id(), cc, start, input$mode, input$campaign), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(st("enrol_status", FALSE, attr(r, "err")))
      st("enrol_status", TRUE, sprintf("%d e-mail(s) scheduled for %d contact(s) (contacts already in this sequence were skipped). See them in Posts & E-mails.", length(r), nrow(cc)))
      bx_bump(session) })
    observeEvent(input$stop, { k <- strsplit(input$stop_who %||% "", "\\|")[[1]]; if (length(k) != 2) return(st("stop_status", FALSE, "Pick the contact."))
      n <- tryCatch(bx_stop(m, k[1], k[2]), error = function(e) conditionMessage(e))
      if (is.numeric(n)) { st("stop_status", TRUE, sprintf("%d remaining step(s) cancelled for %s.", n, k[2])); bx_bump(session) } else st("stop_status", FALSE, n) })
    output$progress <- DT::renderDT({ d <- q(); if (!NROW(d)) return(NULL); d <- d[nzchar(d$sequence_id), ]; if (!nrow(d)) return(NULL)
      a <- stats::aggregate(item_id ~ sequence_id + recipients, d, length); names(a)[3] <- "Steps"
      a$Sent <- vapply(seq_len(nrow(a)), function(i) sum(d$sequence_id == a$sequence_id[i] & d$recipients == a$recipients[i] & d$status == "sent"), 0L)
      a$Next <- vapply(seq_len(nrow(a)), function(i) { x <- d[d$sequence_id == a$sequence_id[i] & d$recipients == a$recipients[i] & d$status == "approved", ]; if (nrow(x)) min(x$scheduled_at) else "" }, "")
      a$Stopped <- vapply(seq_len(nrow(a)), function(i) any(d$sequence_id == a$sequence_id[i] & d$recipients == a$recipients[i] & d$status == "cancelled"), TRUE)
      names(a)[1:2] <- c("Sequence", "Contact")
      DT::datatable(a, rownames = FALSE, options = list(dom = "tp", pageLength = 8)) })
  })
}
