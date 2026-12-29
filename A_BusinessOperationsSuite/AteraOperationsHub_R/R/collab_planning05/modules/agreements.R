# ---- module ----------------------------------------------
# id:           agreements
# name:         Agreements
# icon:         file-signature
# description:  NDAs, heads of terms, collaboration and consortium agreements, licences: status and dates
# packages:     shiny, DT
# -----------------------------------------------------------

AGREEMENT_TYPES <- c("NDA", "Heads of terms", "Collaboration agreement", "Consortium agreement", "Licence", "Subcontract", "Other")
LAMBERT_MODELS <- c("Not used" = "", "Lambert 1 (university owns IP, company has non-exclusive licence)" = "Lambert 1",
                    "Lambert 2 (university owns IP, company may negotiate a licence)" = "Lambert 2",
                    "Lambert 3 (university owns IP, company may negotiate assignment)" = "Lambert 3",
                    "Lambert 4 (company owns IP, university may publish)" = "Lambert 4",
                    "Lambert 5 (contract research, company owns IP)" = "Lambert 5",
                    "Consortium A to D (multi-party)" = "Lambert consortium")

agreements_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Innovate UK asks for a signed collaboration agreement within 30 days of a grant offer for collaborative projects. ",
         "The Lambert Toolkit (gov.uk/lambert-toolkit) has free model agreements for university and multi-party work. ",
         "This is a record of agreements, not legal advice."),
    layout_columns(col_widths = c(5, 7),
      card("Add or update",
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("type"), "Type", AGREEMENT_TYPES), selectInput(ns("org"), "Organisation", "")),
        selectInput(ns("opp"), "Opportunity (optional)", ""),
        selectInput(ns("lambert"), "Model used", LAMBERT_MODELS),
        layout_columns(col_widths = c(4, 4, 4),
          selectInput(ns("status"), "Status", c("Draft" = "draft", "Sent" = "sent", "Signed" = "signed", "Expired" = "expired")),
          textInput(ns("signed"), "Signed (YYYY-MM-DD)"), textInput(ns("end"), "Ends (YYYY-MM-DD)")),
        textInput(ns("link"), "Link to the document (Drive, SharePoint...)", width = "100%"),
        selectInput(ns("sens"), "Sharing", SENSITIVITY, selected = "confidential"),
        textAreaInput(ns("notes"), "Notes", rows = 2, width = "100%"),
        actionButton(ns("save"), "Save", class = "btn-brand")),
      card("Agreements", DTOutput(ns("list")), uiOutput(ns("missing")))))
}

agreements_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    orgs <- reactive(latest_by(ctx$read("organisations"), "org_id"))
    observe({ o <- orgs(); updateSelectInput(session, "org", choices = c("Choose..." = "", setNames(o$org_id, o$name)), selected = isolate(input$org)) })
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    ags <- reactive({ a <- latest_by(ctx$read("agreements"), "agreement_id"); a[order(a$end_date), , drop = FALSE] })
    output$list <- renderDT({
      a <- ags(); o <- orgs()
      soon <- nzchar(a$end_date) & a$end_date <= format(Sys.Date() + 60) & a$status == "signed"
      datatable(data.frame(Type = a$type, Organisation = o$name[match(a$org_id, o$org_id)],
                           Opportunity = ifelse(nzchar(a$programme_id), opp_name(a$programme_id, ctx$data$all_programmes()), ""),
                           Status = a$status, Signed = a$signed_date, Ends = a$end_date, `Ends soon` = ifelse(soon, "yes", ""),
                           Model = a$lambert_model, Sharing = unname(sens_label(a$sensitivity)), check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
    observeEvent(input$list_rows_selected, {
      a <- ags()[input$list_rows_selected, ]
      ctx$log_view("agreement", a$agreement_id, "view", a$sensitivity)
      updateSelectInput(session, "type", selected = a$type); updateSelectInput(session, "org", selected = a$org_id)
      updateSelectInput(session, "opp", selected = a$programme_id); updateSelectInput(session, "lambert", selected = a$lambert_model)
      updateSelectInput(session, "status", selected = a$status); updateTextInput(session, "signed", value = a$signed_date)
      updateTextInput(session, "end", value = a$end_date); updateTextInput(session, "link", value = a$link)
      updateSelectInput(session, "sens", selected = sens_of(a$sensitivity)); updateTextAreaInput(session, "notes", value = a$notes)
    })
    # partners on a bid at Plan or later with no signed NDA
    output$missing <- renderUI({
      acc <- active_access(ctx$data$access()); p <- ctx$data$programmes()
      late <- p$programme_id[match(p$stage, STAGES) >= match("Plan", STAGES) & !is.na(match(p$stage, STAGES))]
      users <- ctx$data$users(); a <- ags(); o <- orgs()
      gaps <- character(0)
      for (pid in late) for (em in acc$email[acc$programme_id == pid]) {
        org <- users$organisation[tolower(users$email) == tolower(em)][1]
        oid <- o$org_id[tolower(o$name) == tolower(org %||% "")]
        has <- any(a$org_id %in% oid & a$type == "NDA" & a$status == "signed")
        if (!has) gaps <- c(gaps, sprintf("%s (%s) on %s", em, org %||% "no organisation", opp_name(pid, p)))
      }
      if (length(gaps)) note("warn", tags$b("No signed NDA recorded for: "), paste(gaps, collapse = "; "))
    })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$org)) return(showNotification("Choose the organisation (add it in Organisations first).", type = "warning"))
      for (d in c(input$signed, input$end)) if (nzchar(d) && !grepl("^\\d{4}-\\d{2}-\\d{2}$", d)) return(showNotification("Dates are YYYY-MM-DD.", type = "warning"))
      sel <- input$list_rows_selected
      aid <- if (length(sel)) ags()$agreement_id[sel] else new_id("agr")
      store_append("agreements", data.frame(agreement_id = aid, programme_id = input$opp, org_id = input$org, type = input$type,
        lambert_model = input$lambert, status = input$status, signed_date = input$signed, end_date = input$end, link = input$link,
        sensitivity = input$sens, notes = input$notes, updated_by = ctx$user(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Agreement saved.", type = "message")
    })
  })
}
