# ---- module ----------------------------------------------
# id:           organisations
# name:         Organisations
# icon:         building
# description:  Partner organisations with a simple health signal: last contact, documents owed, agreements, open bids
# packages:     shiny, DT
# -----------------------------------------------------------

organisations_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Health: green = contact in the last 30 days and nothing owed; amber = 31 to 90 days or documents owed; ",
         "red = over 90 days or no contact recorded."),
    layout_columns(col_widths = c(7, 5),
      card("Organisations", DTOutput(ns("list"))),
      card("Add or update",
        textInput(ns("name"), "Name", width = "100%"),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("kind"), "Kind", c("University", "Company", "Public body", "Investor", "Research organisation", "Other")),
          textInput(ns("site"), "Website")),
        layout_columns(col_widths = c(6, 6),
          textInput(ns("contact"), "Main contact email"), dateInput(ns("last"), "Last contact", Sys.Date())),
        textInput(ns("owed"), "Documents owed", width = "100%", placeholder = "e.g. letter of support; finance form"),
        textAreaInput(ns("notes"), "Notes", rows = 2, width = "100%"),
        selectInput(ns("sens"), "Sharing", SENSITIVITY),
        actionButton(ns("save"), "Save", class = "btn-brand"))))
}

org_health <- function(o) {
  d <- suppressWarnings(as.numeric(Sys.Date() - as.Date(o$last_contact_date)))
  ifelse(is.na(d) | d > 90, "red", ifelse(d > 30 | nzchar(trimws(o$documents_owed)), "amber", "green"))
}

organisations_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    orgs <- reactive({ o <- ctx$read("organisations"); latest_by(o, "org_id") })
    output$list <- renderDT({
      o <- orgs(); a <- ctx$read("agreements")
      datatable(data.frame(Organisation = o$name, Kind = o$kind, Health = org_health(o), `Last contact` = o$last_contact_date,
                           Owed = o$documents_owed, Agreements = vapply(o$org_id, function(x) sum(a$org_id == x), 0),
                           Contact = o$contact_email, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 12, dom = "ftip")) |>
        formatStyle("Health", color = styleEqual(c("green", "amber", "red"), c("#2f9e6e", "#b07c00", "#d6336c")), fontWeight = "bold")
    })
    observeEvent(input$list_rows_selected, {
      o <- orgs()[input$list_rows_selected, ]
      updateTextInput(session, "name", value = o$name); updateSelectInput(session, "kind", selected = o$kind)
      updateTextInput(session, "site", value = o$website); updateTextInput(session, "contact", value = o$contact_email)
      if (nzchar(o$last_contact_date)) updateDateInput(session, "last", value = as.Date(o$last_contact_date))
      updateTextInput(session, "owed", value = o$documents_owed); updateTextAreaInput(session, "notes", value = o$notes)
      updateSelectInput(session, "sens", selected = sens_of(o$sensitivity))
    })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$name)) return(showNotification("Give the organisation a name.", type = "warning"))
      o <- orgs(); hit <- o$org_id[tolower(o$name) == tolower(trimws(input$name))]
      store_append("organisations", data.frame(org_id = if (length(hit)) hit[1] else new_id("org"), name = trimws(input$name),
        kind = input$kind, website = input$site, contact_email = tolower(trimws(input$contact)), last_contact_date = format(input$last),
        documents_owed = input$owed, notes = input$notes, sensitivity = input$sens, updated_by = ctx$user(), updated_at = now_ts(),
        stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Saved.", type = "message")
    })
  })
}
