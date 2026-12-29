# ---- module ----------------------------------------------
# id:           programme_add
# name:         Add entry
# icon:         plus
# description:  Add one funding programme by hand, with real dates and amounts
# packages:     shiny
# -----------------------------------------------------------

programme_add_ui <- function(id) {
  ns <- NS(id)
  card("Add a programme",
    layout_columns(col_widths = c(6, 6), textInput(ns("name"), "Programme name", width = "100%"), textInput(ns("funder"), "Funder", width = "100%")),
    layout_columns(col_widths = c(4, 4, 4),
      selectInput(ns("category"), "Category", c("Grant", "Incubator", "Accelerator", "Competition", "Loan or investment", "Other")),
      textInput(ns("country"), "Country", "United Kingdom"), textInput(ns("region"), "City or region", "All")),
    layout_columns(col_widths = c(3, 3, 3, 3),
      numericInput(ns("min"), "Minimum GBP", NA, min = 0), numericInput(ns("max"), "Maximum GBP", NA, min = 0),
      numericInput(ns("rate"), "Funding rate %", NA, min = 0, max = 100), textInput(ns("amount"), "Amount as written")),
    layout_columns(col_widths = c(4, 4, 4),
      dateInput(ns("opens"), "Opens", NA), dateInput(ns("closes"), "Closes", NA), checkboxInput(ns("rolling"), "Rolling (no fixed close)", FALSE)),
    textAreaInput(ns("conditions"), "Conditions (one per line)", rows = 3, width = "100%"),
    textInput(ns("themes"), "Areas (separate with ;)", width = "100%"),
    textAreaInput(ns("tips"), "Tips for applying", rows = 2, width = "100%"),
    textInput(ns("url"), "Source page (https://...)", width = "100%"),
    checkboxInput(ns("checked"), "I checked these details on the source page today", FALSE),
    actionButton(ns("save"), "Save", class = "btn-brand"))
}

programme_add_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$name)) return(showNotification("Give the programme a name.", type = "warning"))
      d <- function(x) if (length(x) && !is.na(x)) format(x) else ""
      n <- function(x) if (length(x) && !is.na(x)) as.character(x) else ""
      raw <- data.frame(programme_name = input$name, funder = input$funder, category = input$category, country = input$country,
                        city_region = input$region, amount_text = input$amount, min_gbp = n(input$min), max_gbp = n(input$max),
                        funding_rate_pct = n(input$rate), opens_date = d(input$opens), closes_date = if (isTRUE(input$rolling)) "" else d(input$closes),
                        deadline = if (isTRUE(input$rolling)) "Rolling" else "", conditions = input$conditions, themes = input$themes,
                        recommendations = input$tips, source_url = input$url, verified_urls = input$url, stringsAsFactors = FALSE)
      m <- map_programme_columns(raw, source = "Added by hand"); m$opp_type <- "programme"
      if (isTRUE(input$checked) && grepl("^https?://", input$url)) { m$verified_at <- now_ts(); m$verified_by <- ctx$user() }
      r <- add_programmes(m, ctx$user()); ctx$bump()
      showNotification(if (r$added) "Programme added." else "Already in the list (same funder and name).", type = if (r$added) "message" else "warning")
    })
  })
}
