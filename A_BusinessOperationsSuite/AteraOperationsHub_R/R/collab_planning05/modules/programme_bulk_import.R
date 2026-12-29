# ---- module ----------------------------------------------
# id:           programme_bulk_import
# name:         Bulk import
# icon:         paste
# description:  Paste many programmes in the bracket-tag text format, preview, and save
# packages:     shiny, DT
# -----------------------------------------------------------

programme_bulk_import_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card("Paste programmes",
      p(class = "small muted", "One field per line. A new [programme_name] starts the next programme. Lines without a tag continue the field above."),
      tags$pre(class = "summary", programme_format_help),
      textAreaInput(ns("text"), NULL, rows = 12, width = "100%"),
      div(class = "btn-row", actionButton(ns("preview"), "Preview", class = "btn-ghost"), actionButton(ns("save"), "Save all", class = "btn-brand"))),
    card("Preview", DTOutput(ns("table"))))
}

programme_bulk_import_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    parsed <- eventReactive(input$preview, parse_programme_text(input$text))
    output$table <- renderDT({
      d <- parsed(); shiny::validate(need(nrow(d) > 0, "Nothing recognised yet. Check the [field]: format."))
      datatable(d, rownames = FALSE, options = list(scrollX = TRUE, dom = "tip"))
    })
    observeEvent(input$save, {
      team_only(ctx)
      d <- parse_programme_text(input$text)
      if (!nrow(d)) return(showNotification("Nothing recognised. Check the format.", type = "warning"))
      m <- map_programme_columns(d, source = "Bulk import"); m$opp_type <- "programme"
      r <- add_programmes(m, ctx$user()); ctx$bump()
      showNotification(sprintf("Saved %d; %d already in the list.", r$added, r$skipped), type = "message")
    })
  })
}
