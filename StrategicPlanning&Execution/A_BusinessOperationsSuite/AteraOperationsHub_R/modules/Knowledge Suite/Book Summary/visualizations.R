# modules/Book Summary/visualizations.R
# ---- module --------------------------------------------------------------------------------------
# id:           visualizations
# name:         Rich Visualizations
# icon:         chart-line
# description:  Interactive data visualizations with charts and formulas
# packages:     shiny, shinydashboard, plotly, dplyr, stringr, tidyr
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

visualizations_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Rich Data Visualizations",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        h4("Select Book to Visualize"),
        p("Filter by Genre and Topic to find the book you want, then load its visualizations."),

        fluidRow(
          column(3, selectInput(ns("viz_genre"), "Genre:", choices = NULL)),
          column(3, selectInput(ns("viz_topic"), "Topic:", choices = NULL)),
          column(3, selectInput(ns("select_book"), "Book:", choices = NULL)),
          column(3, selectInput(ns("filter_chapter"), "Filter by Chapter (Optional):",
                                choices = c("All Chapters" = "all")))
        ),

        fluidRow(
          column(12, actionButton(ns("load_viz"), "Load Visualizations",
                                 class = "btn-success btn-lg", icon = icon("chart-bar"),
                                 style = "width: 100%;"))
        ),

        hr(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Book Overview",
        status = "info",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        htmlOutput(ns("book_header")),
        fluidRow(
          column(3, valueBoxOutput(ns("total_chapters"), width = 12)),
          column(3, valueBoxOutput(ns("total_sections"), width = 12)),
          column(3, valueBoxOutput(ns("avg_numeric"), width = 12)),
          column(3, valueBoxOutput(ns("total_entries"), width = 12))
        )
      )
    ),

    fluidRow(
      box(
        title = "Chapter-by-Chapter Breakdown",
        status = "success",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        export_controls_ui(ns, ns("export_target"), "book_summary"),
        htmlOutput(ns("chapters_html"))
      )
    ),

    uiOutput(ns("numeric_chart_section"))
  )
}

# ==== Server =======================================================================================

visualizations_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns   # used by the numeric-data chart, which is built here in the server

    viz_data <- reactiveVal(NULL)

    # Genre -> Topic -> Book cascade, refreshed whenever state_trigger fires
    # (e.g. after any new BigQuery upload elsewhere in the app)
    #
    # Uses observe() rather than observeEvent(input$viz_genre, ...):
    # observeEvent isolates everything in its handler body except the
    # event expression itself, so a read of viz_taxonomy() inside it is
    # NOT a real dependency. That means if a new book is uploaded under a
    # Genre string that happens to already be selected, Topic/Book would
    # never refresh to show it. observe() tracks every reactive read in
    # its body, so it correctly re-cascades whenever EITHER the taxonomy
    # changes OR the relevant parent selection changes.
    viz_taxonomy <- reactive({
      api_manager$state_trigger_books()
      if (!api_manager$bq_authenticated) {
        return(data.frame(genre = character(), topic = character(),
                           book_name = character(), author = character(),
                           stringsAsFactors = FALSE))
      }
      tryCatch(api_manager$bq_get_books_taxonomy(), error = function(e) {
        data.frame(genre = character(), topic = character(),
                   book_name = character(), author = character(),
                   stringsAsFactors = FALSE)
      })
    })

    observe({
      tax <- viz_taxonomy()
      genres <- sort(unique(tax$genre[nchar(trimws(tax$genre)) > 0]))

      current <- isolate(input$viz_genre)

      if (length(genres) == 0) {
        updateSelectInput(session, "viz_genre", choices = c("(no genres yet)" = ""))
      } else {
        selected <- if (!is.null(current) && current %in% genres) current else genres[1]
        updateSelectInput(session, "viz_genre", choices = setNames(genres, genres), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      genre_val <- input$viz_genre

      if (is.null(genre_val) || genre_val == "") {
        updateSelectInput(session, "viz_topic", choices = c("(select a genre first)" = ""))
        return()
      }

      topics <- sort(unique(tax$topic[tax$genre == genre_val & nchar(trimws(tax$topic)) > 0]))

      if (length(topics) == 0) {
        updateSelectInput(session, "viz_topic", choices = c("(no topics for this genre)" = ""))
      } else {
        current <- isolate(input$viz_topic)
        selected <- if (!is.null(current) && current %in% topics) current else topics[1]
        updateSelectInput(session, "viz_topic", choices = setNames(topics, topics), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      genre_val <- input$viz_genre
      topic_val <- input$viz_topic

      if (is.null(genre_val) || is.null(topic_val) ||
          genre_val == "" || topic_val == "") {
        updateSelectInput(session, "select_book", choices = c("(select a topic first)" = ""))
        return()
      }

      subset_rows <- tax[tax$genre == genre_val & tax$topic == topic_val, ]
      subset_rows <- unique(subset_rows[, c("book_name", "author")])

      if (nrow(subset_rows) == 0) {
        updateSelectInput(session, "select_book", choices = c("(no books found)" = ""))
      } else {
        labels <- paste0(subset_rows$book_name, " — ", subset_rows$author)
        current <- isolate(input$select_book)
        choices <- setNames(subset_rows$book_name, labels)
        selected <- if (!is.null(current) && current %in% subset_rows$book_name) current else subset_rows$book_name[1]
        updateSelectInput(session, "select_book", choices = choices, selected = selected)
      }
    })

    # Update chapter dropdown when book selected
    observeEvent(input$select_book, {
      if (!api_manager$bq_authenticated || is.null(input$select_book) || input$select_book == "") return()

      tryCatch({
        safe_book <- safe_sql_escape(input$select_book)
        query <- sprintf("SELECT DISTINCT chapter FROM `%s` WHERE book_name = '%s' ORDER BY chapter",
                         api_manager$bq_full_table_books, safe_book)
        chapters <- api_manager$bq_query(query)

        if (nrow(chapters) > 0) {
          updateSelectInput(session, "filter_chapter",
                            choices = c("All Chapters" = "all",
                                        setNames(chapters$chapter, chapters$chapter)))
        }
      }, error = function(e) {})
    })

    # Load visualizations
    # "Save, draw & export" (R/utils_upload_gate.R): opens the book just saved (all chapters), as Load does
    auto_pick <- reactiveVal(NULL); load_go <- reactiveVal(0)
    auto_show_register(session, "books", function(cap) {
      auto_pick(list(book = as.character(cap$rows$book_name[1]), chapter = "all")); load_go(isolate(load_go()) + 1)
    })
    observeEvent(list(input$load_viz, load_go()), {
      ap <- auto_pick(); auto_pick(NULL)
      sel_book <- ap$book %||% input$select_book; sel_chapter <- ap$chapter %||% input$filter_chapter %||% "all"

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }

      if (is.null(sel_book) || sel_book == "") {
        showNotification("Please select a book!", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " Loading visualization data...")
      })

      tryCatch({
        safe_book <- safe_sql_escape(sel_book)

        if (sel_chapter == "all") {
          query <- sprintf("SELECT * FROM `%s` WHERE book_name = '%s' ORDER BY chapter, section",
                           api_manager$bq_full_table_books, safe_book)
        } else {
          safe_chapter <- safe_sql_escape(sel_chapter)
          query <- sprintf("SELECT * FROM `%s` WHERE book_name = '%s' AND chapter = '%s' ORDER BY section",
                           api_manager$bq_full_table_books, safe_book, safe_chapter)
        }

        data <- api_manager$bq_query(query)

        if (nrow(data) == 0) {
          output$status <- renderUI({
            tags$div(class = "status-warning",
                     tags$i(class = "fa fa-exclamation-triangle"),
                     " No data found")
          })
          return()
        }

        viz_data(data)

        # Book header
        output$book_header <- renderUI({
          tags$div(class = "book-header",
                   tags$h2(data$book_name[1]),
                   tags$div(class = "author", tags$i(class = "fa fa-user"), " ", data$author[1]))
        })

        # Metrics
        output$total_chapters <- renderValueBox({
          valueBox(length(unique(data$chapter)), "Chapters", icon = icon("book-open"), color = "aqua")
        })

        output$total_sections <- renderValueBox({
          valueBox(length(unique(data$section)), "Sections", icon = icon("list-ol"), color = "blue")
        })

        avg_numeric_raw <- tryCatch({
          all_nums <- unlist(lapply(data$numeric_data, function(x) {
            if (!has_real_value(x)) return(NULL)
            as.numeric(unlist(strsplit(as.character(x), ",")))
          }))
          if (length(all_nums) == 0) NA else round(mean(all_nums, na.rm = TRUE), 1)
        }, error = function(e) { NA })

        output$avg_numeric <- renderValueBox({
          if (is.na(avg_numeric_raw)) {
            valueBox("N/A", "Avg Metric", icon = icon("chart-line"), color = "light-blue")
          } else {
            valueBox(avg_numeric_raw, "Avg Metric", icon = icon("chart-line"), color = "yellow")
          }
        })

        # Numeric Data Trends chart only appears at all if this book
        # actually has numeric data on at least one row
        book_has_numeric <- any(sapply(data$numeric_data, has_real_value))

        output$numeric_chart_section <- renderUI({
          if (!book_has_numeric) return(NULL)

          fluidRow(
            box(
              title = "Numeric Data Trends",
              status = "warning",
              solidHeader = TRUE,
              width = 12,
              collapsible = TRUE,
              plotlyOutput(ns("numeric_chart"), height = "500px")
            )
          )
        })

        output$total_entries <- renderValueBox({
          valueBox(nrow(data), "Total Entries", icon = icon("database"), color = "green")
        })

        # Chapters HTML - Generate as HTML strings with proper type handling
        output$chapters_html <- renderUI({

          html_parts <- c()

          if (sel_chapter != "all") {
            # Single chapter - ONE viz-card with all sections

            html_parts <- c(html_parts, sprintf('<div class="viz-card">'))
            html_parts <- c(html_parts, sprintf('<div class="chapter-title"><i class="fa fa-bookmark"></i> %s</div>',
                                                as.character(data$chapter[1])))

            for (i in seq_len(nrow(data))) {
              row <- data[i, ]

              # Section tag and content
              html_parts <- c(html_parts, sprintf('<div class="section-tag">%s</div>', as.character(row$section)))
              html_parts <- c(html_parts, sprintf('<div class="details-text">%s</div>', as.character(row$main_details)))

              # Formula
              if (!is.na(row$formula) && trimws(as.character(row$formula)) != "" &&
                  !tolower(trimws(as.character(row$formula))) %in% c("n/a", "na")) {

                html_parts <- c(html_parts, '<div class="formula-box">')
                html_parts <- c(html_parts, '<h5><i class="fa fa-calculator"></i> Mathematical Formula:</h5>')
                html_parts <- c(html_parts, sprintf('<div style="font-size: 1.2em; margin: 10px 0; padding: 10px; background: white; border-radius: 5px;">%s</div>',
                                                    as.character(row$formula)))

                if (!is.na(row$formula_explanation) && trimws(as.character(row$formula_explanation)) != "") {
                  html_parts <- c(html_parts, sprintf('<p style="color: #555; font-style: italic; margin-top: 10px;">%s</p>',
                                                      as.character(row$formula_explanation)))
                }
                html_parts <- c(html_parts, '</div>')
              }

              # Reference
              if (!is.na(row$reference_url) && trimws(as.character(row$reference_url)) != "") {
                html_parts <- c(html_parts, '<div class="reference-box">')
                html_parts <- c(html_parts, '<h5><i class="fa fa-link"></i> Reference Resource:</h5>')
                html_parts <- c(html_parts, sprintf('<a href="%s" target="_blank">%s <i class="fa fa-external-link-alt" style="margin-left: 5px; font-size: 0.8em;"></i></a>',
                                                    as.character(row$reference_url), as.character(row$reference_url)))

                if (!is.na(row$reference_description) && trimws(as.character(row$reference_description)) != "") {
                  html_parts <- c(html_parts, sprintf('<p style="margin-top: 8px; color: #555;">%s</p>',
                                                      as.character(row$reference_description)))
                }
                html_parts <- c(html_parts, '</div>')
              }

              # Metrics
              if (has_real_value(row$numeric_data)) {
                nums <- as.numeric(unlist(strsplit(as.character(row$numeric_data), ",")))
                if (length(nums) > 0) {
                  html_parts <- c(html_parts, '<div style="margin-top: 15px;">')
                  html_parts <- c(html_parts, '<h5><i class="fa fa-chart-bar"></i> Metrics:</h5>')

                  if (has_real_value(row$numeric_data_description)) {
                    html_parts <- c(html_parts, sprintf('<p style="color: #666; font-size: 0.9em; font-style: italic; margin-bottom: 10px; background: #f8f9fa; padding: 8px; border-radius: 5px;"><i class="fa fa-info-circle"></i> %s</p>',
                                                        as.character(row$numeric_data_description)))
                  }

                  for (j in seq_along(nums)) {
                    html_parts <- c(html_parts, sprintf('<div class="metric-box"><div class="metric-label">METRIC %d</div><div class="metric-value">%s</div></div>',
                                                        j, nums[j]))
                  }

                  html_parts <- c(html_parts, '</div>')
                }
              }

              # Add separator if not last
              if (i < nrow(data)) {
                html_parts <- c(html_parts, '<hr style="margin: 20px 0; border-top: 1px solid #e0e0e0;">')
              }
            }

            html_parts <- c(html_parts, '</div>')

          } else {
            # All chapters - ONE viz-card per chapter
            chapters <- unique(data$chapter)

            for (chap in chapters) {
              chapter_data <- data[data$chapter == chap, ]

              html_parts <- c(html_parts, '<div class="viz-card">')
              html_parts <- c(html_parts, sprintf('<div class="chapter-title"><i class="fa fa-bookmark"></i> %s</div>',
                                                  as.character(chap)))

              for (i in seq_len(nrow(chapter_data))) {
                row <- chapter_data[i, ]

                # Section tag and content
                html_parts <- c(html_parts, sprintf('<div class="section-tag">%s</div>', as.character(row$section)))
                html_parts <- c(html_parts, sprintf('<div class="details-text">%s</div>', as.character(row$main_details)))

                # Formula
                if (!is.na(row$formula) && trimws(as.character(row$formula)) != "" &&
                    !tolower(trimws(as.character(row$formula))) %in% c("n/a", "na")) {

                  html_parts <- c(html_parts, '<div class="formula-box">')
                  html_parts <- c(html_parts, '<h5><i class="fa fa-calculator"></i> Mathematical Formula:</h5>')
                  html_parts <- c(html_parts, sprintf('<div style="font-size: 1.2em; margin: 10px 0; padding: 10px; background: white; border-radius: 5px;">%s</div>',
                                                      as.character(row$formula)))

                  if (!is.na(row$formula_explanation) && trimws(as.character(row$formula_explanation)) != "") {
                    html_parts <- c(html_parts, sprintf('<p style="color: #555; font-style: italic; margin-top: 10px;">%s</p>',
                                                        as.character(row$formula_explanation)))
                  }
                  html_parts <- c(html_parts, '</div>')
                }

                # Reference
                if (!is.na(row$reference_url) && trimws(as.character(row$reference_url)) != "") {
                  html_parts <- c(html_parts, '<div class="reference-box">')
                  html_parts <- c(html_parts, '<h5><i class="fa fa-link"></i> Reference Resource:</h5>')
                  html_parts <- c(html_parts, sprintf('<a href="%s" target="_blank">%s <i class="fa fa-external-link-alt" style="margin-left: 5px; font-size: 0.8em;"></i></a>',
                                                      as.character(row$reference_url), as.character(row$reference_url)))

                  if (!is.na(row$reference_description) && trimws(as.character(row$reference_description)) != "") {
                    html_parts <- c(html_parts, sprintf('<p style="margin-top: 8px; color: #555;">%s</p>',
                                                        as.character(row$reference_description)))
                  }
                  html_parts <- c(html_parts, '</div>')
                }

                # Metrics
                if (has_real_value(row$numeric_data)) {
                  nums <- as.numeric(unlist(strsplit(as.character(row$numeric_data), ",")))
                  if (length(nums) > 0) {
                    html_parts <- c(html_parts, '<div style="margin-top: 15px;">')
                    html_parts <- c(html_parts, '<h5><i class="fa fa-chart-bar"></i> Metrics:</h5>')

                    if (has_real_value(row$numeric_data_description)) {
                      html_parts <- c(html_parts, sprintf('<p style="color: #666; font-size: 0.9em; font-style: italic; margin-bottom: 10px; background: #f8f9fa; padding: 8px; border-radius: 5px;"><i class="fa fa-info-circle"></i> %s</p>',
                                                          as.character(row$numeric_data_description)))
                    }

                    for (j in seq_along(nums)) {
                      html_parts <- c(html_parts, sprintf('<div class="metric-box"><div class="metric-label">METRIC %d</div><div class="metric-value">%s</div></div>',
                                                          j, nums[j]))
                    }

                    html_parts <- c(html_parts, '</div>')
                  }
                }

                # Add separator if not last
                if (i < nrow(chapter_data)) {
                  html_parts <- c(html_parts, '<hr style="margin: 20px 0; border-top: 1px solid #e0e0e0;">')
                }
              }

              html_parts <- c(html_parts, '</div>')
            }
          }

          # Add MathJax script
          html_parts <- c(html_parts, '<script>if (typeof MathJax !== "undefined") { MathJax.Hub.Queue(["Typeset", MathJax.Hub]); }</script>')

          # Combine all parts and return as HTML
          export_capture_wrapper(session$ns, HTML(paste(html_parts, collapse = "")), data$book_name[1], meta = data)
        })

        # Numeric chart
        output$numeric_chart <- renderPlotly({
          chart_data <- data.frame(chapter = character(), metric = character(), value = numeric(),
                                   stringsAsFactors = FALSE)

          for (i in seq_len(nrow(data))) {
            row <- data[i, ]
            if (has_real_value(row$numeric_data)) {
              nums <- as.numeric(unlist(strsplit(as.character(row$numeric_data), ",")))
              if (length(nums) > 0) {
                for (j in seq_along(nums)) {
                  chart_data <- rbind(chart_data, data.frame(
                    chapter = paste("Ch", i),
                    metric = paste("Metric", j),
                    value = nums[j],
                    stringsAsFactors = FALSE
                  ))
                }
              }
            }
          }

          if (nrow(chart_data) == 0) {
            return(plot_ly() %>% layout(title = "No numeric data available"))
          }

          plot_ly(chart_data, x = ~chapter, y = ~value, color = ~metric,
                  type = 'scatter', mode = 'lines+markers') %>%
            layout(title = "Numeric Data Trends Across Chapters",
                   xaxis = list(title = "Chapter"),
                   yaxis = list(title = "Value"))
        })

        output$status <- renderUI({
          tags$div(class = "status-success",
                   tags$i(class = "fa fa-check-circle"),
                   sprintf(" Loaded visualizations for '%s' (%d entries)", data$book_name[1], nrow(data)))
        })

        showNotification("✓ Visualizations loaded!", type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    }, ignoreInit = TRUE)   # list(): the button or "Save, draw & export"

    # Default outputs
    output$status <- renderUI({ tags$div() })
    output$book_header <- renderUI({ tags$div() })
    output$chapters_html <- renderUI({ tags$div() })
    output$numeric_chart_section <- renderUI({ tags$div() })
    output$numeric_chart <- renderPlotly({ plot_ly() })

    output$total_chapters <- renderValueBox({
      valueBox(0, "Chapters", icon = icon("book-open"), color = "aqua")
    })
    output$total_sections <- renderValueBox({
      valueBox(0, "Sections", icon = icon("list-ol"), color = "blue")
    })
    output$avg_numeric <- renderValueBox({
      valueBox(0, "Avg Metric", icon = icon("chart-line"), color = "yellow")
    })
    output$total_entries <- renderValueBox({
      valueBox(0, "Total Entries", icon = icon("database"), color = "green")
    })

  })
}
