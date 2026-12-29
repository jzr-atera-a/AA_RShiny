# Hub (WP10): days to each deadline computed by the app, an urgency badge, and a summary + timeline for the overview.
fund_days_left <- function(x) { d <- suppressWarnings(as.Date(substr(as.character(x), 1, 10))); as.integer(d - Sys.Date()) }
fund_deadline_badge <- function(x) { n <- fund_days_left(x); if (is.na(n)) return('<span style="background:#7F8C8D;color:#fff;border-radius:10px;padding:2px 10px;font-size:12px">no date</span>')
  col <- if (n < 0) "#7F8C8D" else if (n < 14) "#C0392B" else if (n < 45) "#E67E22" else "#27AE60"
  sprintf('<span style="background:%s;color:#fff;border-radius:10px;padding:2px 10px;font-size:12px;white-space:nowrap">%s</span>', col, if (n < 0) "closed" else if (n == 0) "closes today" else sprintf("%d days left", n)) }
fund_money <- function(x) { v <- suppressWarnings(as.numeric(gsub("[^0-9.]", "", sub("(?i)\\s*(k|m)\\b.*", "\\1", as.character(x), perl = TRUE))))
  m <- ifelse(grepl("(?i)\\d\\s*m\\b|million", x, perl = TRUE), 1e6, ifelse(grepl("(?i)\\d\\s*k\\b|thousand", x, perl = TRUE), 1e3, 1)); v * m }
fund_overview_panel <- function(data) {
  if (is.null(data) || !nrow(data)) return(NULL)
  n <- fund_days_left(data$deadline); open <- !is.na(n) & n >= 0; mny <- fund_money(data$amount_of_money)
  nxt <- if (any(open)) data[open, , drop = FALSE][which.min(n[open]), ] else NULL
  up <- data[open & n <= 120, , drop = FALSE]; un <- n[open & n <= 120]; o <- order(un); up <- up[o, , drop = FALSE]; un <- un[o]
  W <- 1000; tl <- if (nrow(up)) paste0('<svg viewBox="0 0 ', W, ' 120" width="100%" style="max-width:1000px;font-family:Segoe UI,Arial"><line x1="20" y1="60" x2="980" y2="60" stroke="#D5E3E2" stroke-width="4"/>',
    paste(vapply(c(0, 30, 60, 90, 120), function(k) sprintf('<text x="%.0f" y="104" font-size="11" fill="#4A5A63" text-anchor="middle">+%d d</text>', 20 + k * 8, k), ""), collapse = ""),
    paste(vapply(seq_len(nrow(up)), function(i) { x <- 20 + un[i] * 8; col <- if (un[i] < 14) "#C0392B" else if (un[i] < 45) "#E67E22" else "#27AE60"
      sprintf('<circle cx="%.0f" cy="60" r="7" fill="%s"/><text x="%.0f" y="%d" font-size="11" fill="#002C3C" text-anchor="middle">%s</text>', x, col, x, if (i %% 2) 40 else 86, htmltools::htmlEscape(substr(as.character(up$programme_name[i]), 1, 26))) }, ""), collapse = ""), '</svg>') else ""
  htmltools::HTML(paste0('<div style="background:#F6FAFA;border:1px solid #D5E3E2;border-radius:8px;padding:10px 12px;margin-top:8px;font-size:12.5px;color:#002C3C"><b>Computed by the app</b>',
    sprintf('<div>%d programme(s): %d open, %d closed or undated; %d close within 30 days.</div>', nrow(data), sum(open), sum(!open), sum(open & n <= 30)),
    if (!is.null(nxt)) sprintf('<div>Next deadline: <b>%s</b> in %d day(s).</div>', htmltools::htmlEscape(as.character(nxt$programme_name)), min(n[open])) else "",
    if (any(!is.na(mny))) { cur <- ifelse(grepl("\u20ac|EUR", data$amount_of_money), "EUR", ifelse(grepl("\\$|USD", data$amount_of_money), "USD", "GBP")); k <- !is.na(mny)
      tot <- tapply(mny[k], cur[k], sum); sprintf('<div>Funding stated (per currency, not converted): %s across %d programme(s) that give an amount.</div>',
        paste(sprintf("%s %s", names(tot), format(tot, big.mark = ",", scientific = FALSE, trim = TRUE)), collapse = "; "), sum(k)) } else "",
    if (nzchar(tl)) paste0('<div style="margin-top:6px"><b>Deadlines in the next 120 days</b></div>', tl) else "", '</div>'))
}
# modules/Funding Programmes/funding_visualizations.R
# Updated from DaysPlanningFundingTravel (modules/Funding Programmes/funding_visualizations/ui.R + server.R)

funding_visualizations_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Filter Funding Programmes",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        p("Filter by location and/or date range, then load results. Leave a filter at its default to ignore it."),

        fluidRow(
          column(3, selectInput(ns("viz_category"), "Category:", choices = c("All" = "all"))),
          column(3, selectInput(ns("viz_country"), "Country:", choices = c("All" = "all"))),
          column(3, selectInput(ns("viz_cityregion"), "City / Region:", choices = c("All" = "all"))),
          column(3, br(), actionButton(ns("load_viz"), "Load Programmes",
                                       class = "btn-success btn-lg", icon = icon("chart-bar"), style = "width: 100%;"))
        ),

        fluidRow(
          column(6,
                 checkboxInput(ns("filter_start_date"), "Filter by Start Date for Applying", value = FALSE),
                 conditionalPanel(
                   condition = sprintf("input['%s']", ns("filter_start_date")),
                   dateRangeInput(ns("start_date_range"), "Start Date Range:", start = Sys.Date(), end = Sys.Date() + 365)
                 )
          ),
          column(6,
                 checkboxInput(ns("filter_deadline"), "Filter by Deadline", value = FALSE),
                 conditionalPanel(
                   condition = sprintf("input['%s']", ns("filter_deadline")),
                   dateRangeInput(ns("deadline_range"), "Deadline Range:", start = Sys.Date(), end = Sys.Date() + 365)
                 )
          )
        ),

        div(class = "alert alert-info", style = "font-size: 0.9em;",
            tags$strong("Note:"), " Date filters only match programmes with a specific YYYY-MM-DD date in ",
            "that field. Programmes marked \"Rolling basis\" or \"Not confirmed\" won't match a date range ",
            "filter but will still appear when no date filter is applied."),

        hr(), htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(title = "Overview", status = "info", solidHeader = TRUE, width = 12, collapsible = TRUE,
          tags$div(id = ns("overview_area"), fluidRow(
            column(3, valueBoxOutput(ns("total_programmes"), width = 12)),
            column(3, valueBoxOutput(ns("total_categories"), width = 12)),
            column(3, valueBoxOutput(ns("total_countries"), width = 12)),
            column(3, valueBoxOutput(ns("upcoming_deadlines"), width = 12))
          ), uiOutput(ns("hub_overview"))),
          diagram_save_ui(ns("save_overview"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"))
      )
    ),

    fluidRow(
      box(title = "Programmes by Category", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE,
          plotlyOutput(ns("category_chart"), height = "400px"),
          diagram_save_ui(ns("save_chart"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv")))
    ),

    fluidRow(
      box(title = "Programme Details", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE,
          htmlOutput(ns("programme_cards")))
    ),

    generic_export_box_ui(ns, title = "Save These Programmes", ics = TRUE,
                          ics_extra_ui = checkboxInput(ns("ics_include_opens"), "Also add application-open dates", value = TRUE)),
    fluidRow(column(12, uiOutput(ns("titan_buttons"))))   # Titan calendar buttons (Events Scheduling > Events to Calendar)
  )
}

# bar chart of programmes per category (shown in the tab and saved by "Save diagram")
funding_category_plot <- function(data) {
  cat_counts <- as.data.frame(table(data$category), stringsAsFactors = FALSE)
  names(cat_counts) <- c("category", "count")
  plot_ly(cat_counts, x = ~category, y = ~count, type = "bar", marker = list(color = "#008A82")) %>%
    layout(title = "Programme Count by Category", xaxis = list(title = ""), yaxis = list(title = "Count"))
}

funding_visualizations_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    viz_data <- reactiveVal(NULL)

    # Add to Calendar (.ics): deadlines (+ application-open dates) in each programme's saved time zone - R/utils_ics.R
    ics_result <- reactive({
      ics_safe_build(ics_events_funding, viz_data(), include_opens = isTRUE(input$ics_include_opens), alarms = isTRUE(input$ics_alarms))
    })
    output$export_ics_status <- renderUI(ics_status_html(ics_result(), loaded = !is.null(viz_data())))
    output$export_ics <- downloadHandler(
      filename = function() ics_filename("funding_deadlines"),
      content = function(file) ics_write_safe(function() ics_result()$events, "Funding Programmes", file),
      contentType = "text/calendar")
    # the same deadlines straight into the Titan calendar (DaysPlanningExerciseTravel engine, R/suite_dpet.R)
    DPET_ENV$titan_viz_hook(input, output, session, dpet_manager(api_manager), ics_result, "Funding Programmes")

    # Save diagram bars (Google Drive / zip)
    viz_filters <- function() paste(c(
      paste("Category:", if (is.null(input$viz_category) || input$viz_category == "all") "All" else input$viz_category),
      paste("Country:", if (is.null(input$viz_country) || input$viz_country == "all") "All" else input$viz_country),
      if (!is.null(input$viz_cityregion) && input$viz_cityregion != "all") paste("Region:", input$viz_cityregion)), collapse = " | ")
    no_data <- list(ready = FALSE, why = "Load programmes first (Apply Filters) - nothing to save yet.")
    # the same files also go to CollaborationPlanning's <Country>/<Category>/<Topic> folder (when that folder is set up)
    to_collab <- function(base) function(files) {
      lv <- collab_output_levels(isolate(input$viz_country), isolate(input$viz_category))
      p <- collab_write_outputs(lv, base, files)
      if (is.null(p)) NULL else sprintf("Also in CollaborationPlanning's folder: %s/ (%d file(s))", paste(lv, collapse = "/"), length(p))
    }
    # the save folders: the drop-down choices (Category / Country / City-Region; "All" is no folder)
    viz_folders <- function() { v <- c(isolate(input$viz_category), isolate(input$viz_country), isolate(input$viz_cityregion)); v <- v[!is.na(v) & nzchar(v) & v != "all"]; v }
    diagram_save_server("save_chart", "funding_visualizations", session$ns("category_chart"), "plotly", function() {
      d <- isolate(viz_data()); if (is.null(d) || !nrow(d)) return(no_data)
      counts <- as.data.frame(table(category = d$category), stringsAsFactors = FALSE); names(counts) <- c("category", "programmes")
      list(title = "Programmes by Category", folders = viz_folders(), subtitle = paste(isolate(viz_filters()), "|", nrow(d), "programme(s)"), plot = funding_category_plot(d), data = counts)
    }, also = to_collab("funding_programmes_by_category"))
    diagram_save_server("save_overview", "funding_visualizations", session$ns("overview_area"), "html", function() {
      d <- isolate(viz_data()); if (is.null(d) || !nrow(d)) return(no_data)
      dd <- as.data.frame(d); dd$days_to_deadline <- fund_days_left(dd$deadline); dd <- dd[order(is.na(dd$days_to_deadline), dd$days_to_deadline), , drop = FALSE]
      list(title = "Funding Overview", folders = viz_folders(), subtitle = paste(isolate(viz_filters()), "|", nrow(d), "programme(s)"), data = dd, bg = "#ffffff", type = "Funding Overview")
    }, also = to_collab("funding_overview"))

    viz_taxonomy <- reactive({
      api_manager$state_trigger_funding()
      if (!api_manager$bq_authenticated) return(data.frame(category = character(), country = character(), city_region = character(), stringsAsFactors = FALSE))
      tryCatch(api_manager$bq_get_funding_taxonomy(), error = function(e) data.frame(category = character(), country = character(), city_region = character(), stringsAsFactors = FALSE))
    })

    observeEvent(viz_taxonomy(), {
      tax <- viz_taxonomy()
      categories <- sort(unique(tax$category[nchar(trimws(tax$category)) > 0]))
      updateSelectInput(session, "viz_category", choices = c("All" = "all", setNames(categories, categories)))
      countries <- sort(unique(tax$country[nchar(trimws(tax$country)) > 0]))
      updateSelectInput(session, "viz_country", choices = c("All" = "all", setNames(countries, countries)))
      updateSelectInput(session, "viz_cityregion", choices = c("All" = "all"))
    }, ignoreNULL = FALSE)

    observeEvent(input$viz_country, {
      tax <- viz_taxonomy()
      if (is.null(input$viz_country) || input$viz_country == "all") {
        updateSelectInput(session, "viz_cityregion", choices = c("All" = "all"))
        return()
      }
      regions <- sort(unique(tax$city_region[tax$country == input$viz_country & nchar(trimws(tax$city_region)) > 0 & tax$city_region != "All"]))
      updateSelectInput(session, "viz_cityregion", choices = c("All" = "all", setNames(regions, regions)))
    }, ignoreInit = TRUE)

    observeEvent(input$load_viz, {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Loading...") })

      tryCatch({
        conditions <- c()
        if (!is.null(input$viz_category) && input$viz_category != "all") conditions <- c(conditions, sprintf("category = '%s'", safe_sql_escape(input$viz_category)))
        if (!is.null(input$viz_country) && input$viz_country != "all") conditions <- c(conditions, sprintf("country = '%s'", safe_sql_escape(input$viz_country)))
        if (!is.null(input$viz_cityregion) && input$viz_cityregion != "all") conditions <- c(conditions, sprintf("city_region = '%s'", safe_sql_escape(input$viz_cityregion)))
        if (isTRUE(input$filter_start_date) && !is.null(input$start_date_range)) {
          conditions <- c(conditions, sprintf("start_date_for_applying BETWEEN '%s' AND '%s'",
            format(input$start_date_range[1], "%Y-%m-%d"), format(input$start_date_range[2], "%Y-%m-%d")))
        }
        if (isTRUE(input$filter_deadline) && !is.null(input$deadline_range)) {
          conditions <- c(conditions, sprintf("deadline BETWEEN '%s' AND '%s'",
            format(input$deadline_range[1], "%Y-%m-%d"), format(input$deadline_range[2], "%Y-%m-%d")))
        }

        where_clause <- if (length(conditions) > 0) paste("WHERE", paste(conditions, collapse = " AND ")) else ""
        query <- sprintf("SELECT * FROM `%s` %s ORDER BY deadline ASC", api_manager$bq_full_table_funding, where_clause)
        data <- api_manager$bq_query(query)

        if (nrow(data) == 0) {
          viz_data(NULL)
          output$status <- renderUI({ tags$div(class = "status-warning", tags$i(class = "fa fa-exclamation-triangle"), " No programmes match these filters") })
          output$programme_cards <- renderUI({ tags$div() })
          return()
        }

        viz_data(data)

        output$total_programmes <- renderValueBox({ valueBox(nrow(data), "Programmes", icon = icon("hand-holding-usd"), color = "aqua") })
        output$total_categories <- renderValueBox({ valueBox(length(unique(data$category)), "Categories", icon = icon("layer-group"), color = "blue") })
        output$total_countries <- renderValueBox({ valueBox(length(unique(data$country)), "Countries", icon = icon("globe"), color = "green") })

        today_str <- format(Sys.Date(), "%Y-%m-%d")
        upcoming <- sum(grepl("^\\d{4}-\\d{2}-\\d{2}$", data$deadline) & data$deadline >= today_str, na.rm = TRUE)
        output$upcoming_deadlines <- renderValueBox({ valueBox(upcoming, "Upcoming Deadlines", icon = icon("clock"), color = "yellow") })

        output$category_chart <- renderPlotly(funding_category_plot(data))

        output$hub_overview <- renderUI(fund_overview_panel(data))
        output$programme_cards <- renderUI({
          html_parts <- c()
          data <- data[order(is.na(fund_days_left(data$deadline)), fund_days_left(data$deadline)), , drop = FALSE]   # Hub: soonest deadline first
          for (i in seq_len(nrow(data))) {
            row <- data[i, ]
            html_parts <- c(html_parts, '<div class="viz-card">')
            html_parts <- c(html_parts, sprintf('<div class="chapter-title" style="display:flex;justify-content:space-between;gap:10px"><span><i class="fa fa-hand-holding-usd"></i> %s</span>%s</div>', htmltools::htmlEscape(as.character(row$programme_name)), fund_deadline_badge(row$deadline)))
            html_parts <- c(html_parts, sprintf(
              '<div class="section-tag">%s</div> <div class="section-tag">%s%s</div>',
              as.character(row$category), as.character(row$country),
              if (!is.na(row$city_region) && row$city_region != "All") paste0(" - ", row$city_region) else ""
            ))
            if (!is.na(row$conditions) && trimws(row$conditions) != "") {
              html_parts <- c(html_parts, sprintf('<div class="details-text">%s</div>', as.character(row$conditions)))
            }
            metrics <- c()
            if (!is.na(row$amount_of_money) && trimws(row$amount_of_money) != "") {
              metrics <- c(metrics, sprintf('<div class="metric-box"><div class="metric-label">Amount</div><div class="metric-value" style="font-size:1em;">%s</div></div>', as.character(row$amount_of_money)))
            }
            if (!is.na(row$start_date_for_applying) && trimws(row$start_date_for_applying) != "") {
              metrics <- c(metrics, sprintf('<div class="metric-box"><div class="metric-label">Opens</div><div class="metric-value" style="font-size:1em;">%s</div></div>', as.character(row$start_date_for_applying)))
            }
            if (!is.na(row$deadline) && trimws(row$deadline) != "") {
              metrics <- c(metrics, sprintf('<div class="metric-box"><div class="metric-label">Deadline</div><div class="metric-value" style="font-size:1em;">%s</div></div>', as.character(row$deadline)))
            }
            if (length(metrics) > 0) html_parts <- c(html_parts, paste(metrics, collapse = ""))

            if (!is.na(row$key_sponsors) && trimws(row$key_sponsors) != "") {
              html_parts <- c(html_parts, sprintf('<p style="margin-top:12px;"><strong>Key Sponsors:</strong> %s</p>', as.character(row$key_sponsors)))
            }
            if (!is.na(row$key_organiser_profiles) && trimws(row$key_organiser_profiles) != "") {
              html_parts <- c(html_parts, sprintf('<p><strong>Key Organiser Profiles:</strong> %s</p>', as.character(row$key_organiser_profiles)))
            }
            if (!is.na(row$areas_of_application) && trimws(row$areas_of_application) != "") {
              html_parts <- c(html_parts, sprintf('<p><strong>Areas of Application:</strong> %s</p>', as.character(row$areas_of_application)))
            }
            if (!is.na(row$recommendations_for_applying) && trimws(row$recommendations_for_applying) != "") {
              html_parts <- c(html_parts, '<div class="reference-box">')
              html_parts <- c(html_parts, '<h5><i class="fa fa-lightbulb"></i> Recommendations for Applying</h5>')
              html_parts <- c(html_parts, sprintf('<p style="margin-top:8px; color:#555;">%s</p>', as.character(row$recommendations_for_applying)))
              html_parts <- c(html_parts, '</div>')
            }
            if (!is.na(row$verified_urls) && trimws(row$verified_urls) != "") {
              urls <- trimws(strsplit(as.character(row$verified_urls), ",")[[1]])
              url_links <- paste(sprintf('<a href="%s" target="_blank">%s</a>', urls, urls), collapse = "<br>")
              html_parts <- c(html_parts, '<div class="formula-box">')
              html_parts <- c(html_parts, '<h5>Verified URLs</h5>')
              html_parts <- c(html_parts, sprintf('<p style="margin-top:8px;">%s</p>', url_links))
              html_parts <- c(html_parts, '</div>')
            }
            html_parts <- c(html_parts, '</div>')
          }
          HTML(paste(html_parts, collapse = ""))
        })

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"), sprintf(" Loaded %d programme(s)", nrow(data)))
        })
        showNotification("✓ Visualizations loaded!", type = "message")

      }, error = function(e) {
        output$status <- renderUI({ tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", e$message) })
        showNotification(paste("Error:", e$message), type = "error")
      })
    })

    output$status <- renderUI({ tags$div() })
    output$programme_cards <- renderUI({ tags$div() })
    output$category_chart <- renderPlotly({ plot_ly() })
    output$total_programmes <- renderValueBox({ valueBox(0, "Programmes", icon = icon("hand-holding-usd"), color = "aqua") })
    output$total_categories <- renderValueBox({ valueBox(0, "Categories", icon = icon("layer-group"), color = "blue") })
    output$total_countries <- renderValueBox({ valueBox(0, "Countries", icon = icon("globe"), color = "green") })
    output$upcoming_deadlines <- renderValueBox({ valueBox(0, "Upcoming Deadlines", icon = icon("clock"), color = "yellow") })

    # ── Save as HTML/PDF (shared generic exporter, see R/utils_export.R) ──
    output$export_download <- downloadHandler(
      filename = function() {
        paste0("funding_programmes_", format(Sys.Date(), "%Y%m%d"), if (identical(input$export_format, "pdf")) ".pdf" else ".html")
      },
      content = function(file) {
        # Wrapped defensively end-to-end: downloadHandler's content() runs
        # outside the normal reactive context, so an uncaught error here
        # previously surfaced as Shiny's generic "An error has occurred!"
        # page instead of any usable file. Any failure now writes a plain,
        # readable HTML explanation to `file` instead, and logs the real
        # cause via cat() (visible in Debug Console, API Configuration group).
        tryCatch({
          d <- viz_data()
          if (is.null(d) || nrow(d) == 0) {
            writeLines("<html><body><p>No data loaded - load some programmes first.</p></body></html>", file)
            return()
          }

          cols <- c("programme_name", "category", "country", "city_region", "amount_of_money", "deadline", "verified_urls")
          labels <- c("Programme", "Category", "Country", "City/Region", "Amount", "Deadline", "URLs")
          subtitle <- sprintf("%d programme(s)", nrow(d))

          if (identical(input$export_format, "pdf")) {
            ok <- generate_generic_pdf(file, "Funding Programmes", subtitle, d, cols, labels)
            if (!isTRUE(ok)) stop("PDF generation failed internally - see console log above for the real cause")
          } else {
            result <- generate_generic_html("Funding Programmes", subtitle, d, cols, labels)
            writeLines(std_add_page_controls(paste(result$content, collapse = "\n")), file)
          }
        }, error = function(e) {
          cat("\u274c [funding_visualizations export] Error:", e$message, "\n")
          writeLines(c("<html><body>", "<h2>Export failed</h2>",
                       paste0("<p>", htmltools::htmlEscape(e$message), "</p>"),
                       "<p>Check the Debug Console (API Configuration group) for full detail.</p>",
                       "</body></html>"), file)
        })
      }
    )
    output$export_status <- renderUI({ tags$div() })

    session$onSessionEnded(function() {})
  })
}
