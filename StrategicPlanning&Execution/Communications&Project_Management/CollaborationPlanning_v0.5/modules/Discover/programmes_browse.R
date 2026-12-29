# ---- module ----------------------------------------------
# id:           programmes_browse
# name:         Programmes
# icon:         table
# description:  Browse funding programmes (or every opportunity), move one through a stage gate, download, or add a CSV
# packages:     shiny, DT
# -----------------------------------------------------------

programmes_browse_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL,
      layout_columns(col_widths = c(2, 3, 2, 2, 3),
        selectInput(ns("f_type"), "Type", c("Funding programmes" = "programme", "All opportunities" = "all", OPP_TYPES[-1])),
        selectInput(ns("f_stage"), "Stage", c("All", STAGES)),
        selectInput(ns("f_category"), "Category", "All"),
        selectInput(ns("f_country"), "Country", "All"),
        div(class = "align-bottom", downloadButton(ns("download"), "Download CSV", class = "btn-ghost sm")))),
    card(NULL, DTOutput(ns("table"))),
    uiOutput(ns("detail")),
    card("Add programmes from a CSV file",
      p(class = "small muted", "Columns are matched by name to the programme fields (for example programme_name, funder, ",
        "category, country, amount_text, closes_date, verified_urls). The old Funding Programmes and Grant Compass ",
        "column names are also understood. Rows already in the list (same funder and name) are skipped."),
      fileInput(ns("csv"), NULL, accept = ".csv", buttonLabel = "Choose CSV"),
      uiOutput(ns("csv_status"))))
}

programmes_browse_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    shown_cols <- c("programme_name", "funder", "category", "country", "amount_text", "closes_date", "deadline_text", "stage", "sensitivity")

    observe({
      p <- ctx$data$programmes()
      updateSelectInput(session, "f_category", choices = c("All", sort(unique(p$category[nzchar(p$category)]))),
                        selected = isolate(input$f_category))
      updateSelectInput(session, "f_country", choices = c("All", sort(unique(p$country[nzchar(p$country)]))),
                        selected = isolate(input$f_country))
    })

    filtered <- reactive({
      p <- ctx$data$programmes()
      p$stage[!p$stage %in% STAGES] <- "Discover"
      if (!identical(input$f_type %||% "programme", "all")) p <- p[opp_type_of(p) == (input$f_type %||% "programme"), , drop = FALSE]
      if (!identical(input$f_stage, "All")) p <- p[p$stage == input$f_stage, , drop = FALSE]
      if (!is.null(input$f_category) && input$f_category != "All") p <- p[p$category == input$f_category, , drop = FALSE]
      if (!is.null(input$f_country) && input$f_country != "All") p <- p[p$country == input$f_country, , drop = FALSE]
      p
    })

    output$table <- renderDT({
      d <- filtered()[, shown_cols, drop = FALSE]
      d$sensitivity <- unname(sens_label(d$sensitivity))
      names(d) <- c("Name", "Funder", "Category", "Country", "Amount", "Closes", "Deadline note", "Stage", "Sharing")
      datatable(d, rownames = FALSE, selection = "single", filter = "none",
                options = list(pageLength = 15, scrollX = TRUE, dom = "ftip"))
    })

    picked <- reactive({
      i <- input$table_rows_selected
      if (!length(i)) return(NULL)
      filtered()[i, , drop = FALSE]
    })

    output$detail <- renderUI({
      input$table_rows_selected; r <- isolate(picked()); req(r)
      ns <- session$ns
      field <- function(label, v) if (nzchar(v)) tags$tr(tags$th(label), tags$td(v))
      links <- strsplit(r$verified_urls, "[,\n ]+")[[1]]
      links <- links[grepl("^https?://", links)]
      ctx$log_view("opportunity", r$programme_id, "view", r$sensitivity)
      card(r$programme_name,
        sens_badge(r$sensitivity),
        if (is_true(r$is_example)) example_badge(),
        if (!nzchar(r$verified_at)) note("warn", "Not checked at source yet. Confirm amounts and dates on the funder's site."),
        tags$table(class = "kv",
          field("Funder", r$funder), field("Category", r$category),
          field("Where", paste(c(r$country, r$city_region)[nzchar(c(r$country, r$city_region))], collapse = ", ")),
          field("Amount", r$amount_text), field("Opens", r$opens_date), field("Closes", r$closes_date),
          field("Deadline note", r$deadline_text), field("Conditions", r$conditions),
          field("Areas", r$themes), field("Sponsors", r$key_sponsors), field("Tips", r$recommendations),
          field("Source", r$source), field("Last checked", r$verified_at)),
        if (length(links)) p(lapply(links, function(u) tags$a(href = u, target = "_blank", rel = "noopener", class = "link-chip", u))),
        if (!ctx$is_partner()) tagList(
          div(class = "btn-row", actionButton(ns("recheck"), "Re-check at source", class = "btn-ghost", icon = icon("rotate"))),
          uiOutput(ns("recheck_out")),
          stage_mover_ui(ns("mover"))))
    })
    rechecked <- reactiveVal(NULL)
    observeEvent(input$recheck, {
      team_only(ctx); r <- picked(); req(r)
      if (identical(sens_of(r$sensitivity), "confidential")) return(showNotification("Confidential items are never sent to Claude.", type = "warning"))
      url <- c(r$source_url, strsplit(r$verified_urls, "[, \n]+")[[1]]); url <- url[grepl("^https?://", url)][1]
      prompt <- paste0("Check the current details of this funding programme on the web",
                       if (!is.na(url)) paste0(", starting from ", url) else "", ".\nProgramme: ", r$programme_name, " (", r$funder, ").\n",
                       "Reply in exactly this format with what the live page says now:\n", programme_format_help,
                       "\n[source_url]: the page you used")
      res <- tryCatch(withProgress(message = "Checking the source...", claude_call(prompt, max_tokens = 1500, web_search = TRUE, max_searches = 4)),
                      error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL })
      req(res)
      d <- parse_programme_text(res$text)
      if (!nrow(d)) return(showNotification("Could not read the answer. Try again.", type = "warning"))
      rechecked(list(id = r$programme_id, new = map_programme_columns(d[1, , drop = FALSE], source = r$source)))
    })
    output$recheck_out <- renderUI({
      x <- rechecked(); r <- picked(); req(x, r, identical(x$id, r$programme_id))
      f <- c("amount_text", "opens_date", "closes_date", "deadline_text", "conditions", "source_url")
      rows <- lapply(f, function(k) { old <- r[[k]]; new <- x$new[[k]][1]
        tags$tr(class = if (!identical(old, new) && nzchar(new)) "changed" else "", tags$th(k), tags$td(old), tags$td(new)) })
      card("What the source says now",
        tags$table(class = "qs-table", tags$thead(tags$tr(tags$th("Field"), tags$th("Saved"), tags$th("Now"))), tags$tbody(rows)),
        actionButton(ns("accept"), "Accept changes", class = "btn-brand"))
    })
    observeEvent(input$accept, {
      team_only(ctx); x <- rechecked(); req(x)
      f <- c("amount_text", "opens_date", "closes_date", "deadline_text", "conditions", "source_url")
      ch <- lapply(setNames(f, f), function(k) x$new[[k]][1]); ch <- ch[nzchar(unlist(ch))]
      update_opp(x$id, c(ch, list(verified_at = now_ts(), verified_by = paste("Claude web search for", ctx$user()))), ctx$user(), "re-checked at source")
      rechecked(NULL); ctx$bump(); showNotification("Updated and marked as checked today.", type = "message")
    })
    stage_mover_server("mover", ctx, picked)

    output$download <- downloadHandler(
      filename = function() paste0("programmes_", format(Sys.Date(), "%Y%m%d"), ".csv"),
      content = function(file) { ctx$log_view("opportunities", "list", "download", "internal"); utils::write.csv(filtered(), file, row.names = FALSE) })

    observeEvent(input$csv, {
      team_only(ctx)
      res <- tryCatch({
        raw <- utils::read.csv(input$csv$datapath, stringsAsFactors = FALSE, colClasses = "character", check.names = FALSE)
        add_programmes(map_programme_columns(raw, source = "CSV upload"), ctx$user())
      }, error = function(e) list(added = 0, skipped = 0, error = safe_error_text(e)))
      output$csv_status <- renderUI(
        if (!is.null(res$error)) note("bad", res$error)
        else note("ok", sprintf("Added %d programme(s); skipped %d already in the list.", res$added, res$skipped)))
      ctx$bump()
    })
  })
}
