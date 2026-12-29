# ---- module ----------------------------------------------
# id:           programme_search
# name:         Live search
# icon:         magnifying-glass
# description:  Claude searches the live web for funding programmes and returns them with source links
# packages:     shiny
# -----------------------------------------------------------

programme_search_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Claude searches the web now, not from memory, and gives a source link for each programme. ",
         "Programmes without a link are saved as unverified. Always confirm dates and amounts on the funder's page."),
    card("Search",
      layout_columns(col_widths = c(3, 3, 3, 3),
        selectInput(ns("category"), "Category", c("Grant", "Incubator", "Accelerator", "Competition", "Loan or investment", "Any")),
        textInput(ns("country"), "Country", "United Kingdom"),
        textInput(ns("region"), "City or region", "All"),
        numericInput(ns("n"), "How many (1-8)", 4, min = 1, max = 8)),
      textInput(ns("focus"), "Focus", width = "100%", placeholder = "e.g. AI for energy networks, SME, feasibility stage, open in the next 3 months"),
      checkboxInput(ns("use_profile"), "Use the company profile from General settings to match eligibility", TRUE),
      actionButton(ns("go"), "Search the web", class = "btn-brand", icon = icon("magnifying-glass"))),
    uiOutput(ns("results")))
}

programme_search_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    found <- reactiveVal(NULL)
    observeEvent(input$go, {
      team_only(ctx)
      prof <- if (isTRUE(input$use_profile)) ctx$settings()$company_profile else ""
      prompt <- paste0(
        "Find up to ", input$n, " currently open or upcoming ", if (input$category == "Any") "funding programmes" else paste(input$category, "programmes"),
        " in ", input$country, if (!input$region %in% c("", "All")) paste0(" (", input$region, ")") else "",
        if (nzchar(input$focus)) paste0(", focused on: ", input$focus) else "", ".\n",
        if (nzchar(prof)) paste0("The applicant: ", prof, "\n") else "",
        "Search the web. Only include programmes you found on a live page in this search; never add any from memory. ",
        "For each, reply in exactly this format, one field per line, with no other text:\n", programme_format_help,
        "\n[source_url]: the page you took the dates and amount from\n",
        "Use YYYY-MM-DD for dates when the page gives an exact date; otherwise write what the page says (for example 'Rolling').")
      res <- tryCatch(withProgress(message = "Searching the web...", claude_call(prompt, max_tokens = 4000, web_search = TRUE, max_searches = 8)),
                      error = function(e) { showNotification(safe_error_text(e), type = "error", duration = 10); NULL })
      req(res)
      df <- parse_programme_text(res$text)
      if (!nrow(df)) { showNotification("No programmes came back in the expected format. Try a broader search.", type = "warning"); return() }
      df$category[!nzchar(df$category %||% "")] <- input$category
      found(df)
    })
    output$results <- renderUI({
      df <- found(); req(df)
      card(sprintf("%d programme(s) found", nrow(df)),
        lapply(seq_len(nrow(df)), function(i) {
          r <- df[i, ]
          src <- c(r$source_url %||% "", strsplit(r$verified_urls %||% "", "[, ]+")[[1]]); src <- unique(src[grepl("^https?://", src)])
          div(class = "gate-item",
            checkboxInput(ns(paste0("pick_", i)), tags$b(r$programme_name), TRUE),
            div(class = "small muted", paste(c(r$funder %||% "", r$amount_of_money %||% "", paste("Deadline:", r$deadline %||% "?")), collapse = " - ")),
            if (nzchar(r$conditions %||% "")) p(class = "small", tags$b("Conditions: "), r$conditions),
            if (length(src)) p(lapply(src, function(u) tags$a(href = u, target = "_blank", rel = "noopener", class = "link-chip", u)))
            else note("warn", "No source link: will be saved as unverified."))
        }),
        actionButton(ns("save"), "Save selected", class = "btn-brand"))
    })
    observeEvent(input$save, {
      team_only(ctx); df <- found(); req(df)
      keep <- vapply(seq_len(nrow(df)), function(i) isTRUE(input[[paste0("pick_", i)]]), TRUE)
      df <- df[keep, , drop = FALSE]; req(nrow(df))
      m <- map_programme_columns(df, source = "Live search")
      has <- grepl("^https?://", m$source_url) | grepl("https?://", m$verified_urls)
      m$verified_at[has] <- now_ts(); m$verified_by[has] <- "Claude web search"; m$opp_type <- "programme"
      r <- add_programmes(m, ctx$user()); ctx$bump()
      showNotification(sprintf("Saved %d; %d already in the list.", r$added, r$skipped), type = "message")
    })
  })
}
