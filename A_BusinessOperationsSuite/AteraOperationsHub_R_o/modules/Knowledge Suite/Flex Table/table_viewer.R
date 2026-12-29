# modules/Flex Table/table_viewer.R
# ---- module --------------------------------------------------------------------------------------
# id:           table_viewer
# name:         Table Viewer
# icon:         th
# description:  Render the full scrollable comparison grid for a Category+Topic+Table Title table, with LaTeX support
# packages:     shiny, shinydashboard
# api_required: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

table_viewer_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Select Table to View",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        p("The three filters below identify a table: a single Category + Topic can hold several ",
          "tables, so the Table Title tells them apart. Once all three are chosen, the FULL grid ",
          "loads - every row, every column - using the Rows/Columns Labels of the table itself as ",
          "the axis headings. Saved files go to Category / Topic / Table Title."),

        fluidRow(
          column(4, selectInput(ns("viz_category"), "Category: *", choices = NULL)),
          column(4, selectInput(ns("viz_topic"), "Topic: *", choices = NULL)),
          column(4, selectInput(ns("table_title_select"), "Table Title: *", choices = NULL))
        ),

        fluidRow(
          column(12, actionButton(ns("load_table"), "Load Table",
                                 class = "btn-success btn-lg", icon = icon("th"),
                                 style = "width: 100%;"))
        ),

        hr(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Table Overview",
        status = "info",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        htmlOutput(ns("table_header")),
        fluidRow(
          column(3, valueBoxOutput(ns("total_rows"), width = 12)),
          column(3, valueBoxOutput(ns("total_columns"), width = 12)),
          column(3, valueBoxOutput(ns("row_dim"), width = 12)),
          column(3, valueBoxOutput(ns("col_dim"), width = 12))
        )
      )
    ),

    fluidRow(
      box(
        title = "Comparison Table (scroll left-right and up-down)",
        status = "success",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,

        text_save_ui(ns("save_download_wide_csv"), "Save"),
        br(), br(),
        export_controls_ui(ns, ns("export_target"), "comparison_table"),

        sliderInput(ns("column_width_chars"), "Column Width (characters):",
                    min = 30, max = 110, value = 30, step = 10, width = "100%"),
        p(style = "color: #7f8c8d; font-size: 12px; margin-top: -10px;",
          "Adjusts how wide each data column is before text wraps to the next line. ",
          "Words are never cut mid-word - if a word doesn't fit, it moves to the next line. ",
          "A link or other long run of characters with nowhere to break is the exception: it is wrapped onto ",
          "the next line rather than left to run over the next column."),
        br(),

        uiOutput(ns("comparison_table_html"))
      )
    )
  )
}

# ==== Server =======================================================================================

table_viewer_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    wide_data <- reactiveVal(NULL)  # data.frame used for CSV download

    # Column width slider: applies INSTANTLY via a CSS custom property,
    # no need to re-query BigQuery or re-render the table HTML.
    observeEvent(input$column_width_chars, {
      shinyjs::runjs(sprintf(
        "document.documentElement.style.setProperty('--flex-col-width', '%dch');",
        input$column_width_chars
      ))
    })

    # ------------------------------------------------------------
    # Level 1: Category -> Level 2: Topic
    #
    # Uses observe() rather than observeEvent(input$viz_category, ...):
    # observeEvent isolates everything in its handler body except the
    # event expression itself, so a read of viz_taxonomy() inside it is
    # NOT a real dependency. That means if a new table is uploaded under
    # a Category string that happens to already be selected, the Topic
    # (and downstream Row/Column Label) dropdowns would never refresh to
    # show it. observe() tracks every reactive read in its body, so it
    # correctly re-cascades whenever EITHER the taxonomy changes OR the
    # relevant parent selection changes.
    # ------------------------------------------------------------
    viz_taxonomy <- reactive({
      api_manager$state_trigger_flex()
      if (!api_manager$bq_authenticated) return(api_manager$empty_flex_taxonomy())
      tryCatch(api_manager$bq_get_flex_taxonomy(), error = function(e) api_manager$empty_flex_taxonomy())
    })

    observe({
      tax <- viz_taxonomy()
      categories <- sort(unique(tax$category[nchar(trimws(tax$category)) > 0]))

      current <- isolate(input$viz_category)

      if (length(categories) == 0) {
        updateSelectInput(session, "viz_category", choices = c("(no categories yet)" = ""))
      } else {
        selected <- if (!is.null(current) && current %in% categories) current else categories[1]
        updateSelectInput(session, "viz_category", choices = setNames(categories, categories), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      cat_val <- input$viz_category

      if (is.null(cat_val) || cat_val == "") {
        updateSelectInput(session, "viz_topic", choices = c("(select a category first)" = ""))
        return()
      }

      topics <- sort(unique(tax$topic[tax$category == cat_val & nchar(trimws(tax$topic)) > 0]))

      if (length(topics) == 0) {
        updateSelectInput(session, "viz_topic", choices = c("(no topics for this category)" = ""))
      } else {
        current <- isolate(input$viz_topic)
        selected <- if (!is.null(current) && current %in% topics) current else topics[1]
        updateSelectInput(session, "viz_topic", choices = setNames(topics, topics), selected = selected)
      }
    })

    # ------------------------------------------------------------
    # Level 3: Table Title, from the taxonomy already in memory
    # (18 Dec 2026). A single Category + Topic can hold several
    # tables, and the title is what the owner recognises them by -
    # it is also the folder every saved file goes into
    # (Category / Topic / Title). It replaces the old Rows Label +
    # Columns Label filters: those describe the axes of a table, so
    # they are a poor way to find one, and they are now optional on
    # the Generate tab.
    #
    # bq_get_flex_taxonomy() ALREADY selects table_title and is
    # cached per session, so the titles are read from it rather than
    # asking BigQuery again. The first version of this filter ran its
    # own "SELECT DISTINCT table_title ..." on every Category/Topic
    # change: about 2.5 seconds and 10 MB billed per click, for data
    # already in memory (owner's log, 18 Dec 2026). The phone app
    # always read them from the taxonomy; now both do.
    # ------------------------------------------------------------
    observe({
      tax <- viz_taxonomy()
      cat_val <- input$viz_category
      top_val <- input$viz_topic

      if (is.null(cat_val) || is.null(top_val) || cat_val == "" || top_val == "") {
        updateSelectInput(session, "table_title_select", choices = c("(select a topic first)" = ""))
        return()
      }
      titles <- character(0)
      if ("table_title" %in% names(tax)) {
        titles <- trimws(as.character(tax$table_title[tax$category == cat_val & tax$topic == top_val]))
        titles <- sort(unique(titles[!is.na(titles) & nzchar(titles)]))
      }
      if (length(titles) > 0) {
        current <- isolate(input$table_title_select)
        selected <- if (!is.null(current) && current %in% titles) current else titles[1]
        updateSelectInput(session, "table_title_select", choices = setNames(titles, titles), selected = selected)
      } else {
        updateSelectInput(session, "table_title_select", choices = c("(no titled table here)" = ""))
      }
    })

    # ------------------------------------------------------------
    # Load and render the FULL comparison grid for this exact
    # Category + Topic + Table Title combination
    # ------------------------------------------------------------
    # "Save, draw & export" (R/utils_upload_gate.R): opens the table just saved, as Load Table does
    auto_pick <- reactiveVal(NULL); load_go <- reactiveVal(0)
    auto_show_register(session, "flex", function(cap) {
      r <- cap$rows
      auto_pick(list(category = as.character(r$category[1]), topic = as.character(r$topic[1]), title = as.character(r$table_title[1])))
      load_go(isolate(load_go()) + 1)
    })
    observeEvent(list(input$load_table, load_go()), {
      ap <- auto_pick(); auto_pick(NULL)
      sel_category <- ap$category %||% input$viz_category; sel_topic <- ap$topic %||% input$viz_topic; sel_title <- ap$title %||% input$table_title_select

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }

      missing <- c()
      if (is.null(sel_category) || sel_category == "") missing <- c(missing, "Category")
      if (is.null(sel_topic) || sel_topic == "") missing <- c(missing, "Topic")
      if (is.null(sel_title) || sel_title == "") missing <- c(missing, "Table Title")

      if (length(missing) > 0) {
        showNotification(paste("Please select:", paste(missing, collapse = ", ")), type = "warning")
        output$status <- renderUI({
          tags$div(class = "status-warning",
                   tags$i(class = "fa fa-exclamation-triangle"),
                   sprintf(" All three filters are required. Missing: %s", paste(missing, collapse = ", ")))
        })
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " Loading table data...")
      })

      tryCatch({
        safe_category <- safe_sql_escape(sel_category)
        safe_topic <- safe_sql_escape(sel_topic)
        safe_title <- safe_sql_escape(sel_title)

        query <- sprintf(
          "SELECT * FROM `%s` WHERE category = '%s' AND topic = '%s' AND table_title = '%s' ORDER BY id",
          api_manager$bq_full_table_flex, safe_category, safe_topic, safe_title
        )

        data <- api_manager$bq_query(query)

        # Older rows were saved before the title was compulsory, so one title can still cover more than
        # one table (different Rows/Columns Labels). Merging them would mix two grids into one, so show
        # the first and say what was left out, rather than a silently wrong table.
        extra_note <- NULL
        if (nrow(data) > 0) {
          pair <- paste(trimws(as.character(data$row_dimension_label)), "/",
                        trimws(as.character(data$column_dimension_label)))
          if (length(unique(pair)) > 1) {
            others <- setdiff(unique(pair), pair[1])
            data <- data[pair == pair[1], , drop = FALSE]
            extra_note <- sprintf("This title covers %d tables. Showing '%s'; also here: %s. Give them separate titles on the Generate tab to split them.",
                                  length(others) + 1L, pair[1], paste(others, collapse = "; "))
          }
        }

        if (nrow(data) == 0) {
          output$status <- renderUI({
            tags$div(class = "status-warning",
                     tags$i(class = "fa fa-exclamation-triangle"),
                     " No data found for this combination")
          })
          return()
        }

        # ------------------------------------------------------------
        # Reassemble the flexible column set: union of column headers
        # across ALL rows, preserving first-seen order.
        # ------------------------------------------------------------
        per_row_cols <- lapply(seq_len(nrow(data)), function(i) parse_columns_data(data$columns_data[i]))

        all_headers <- character(0)
        for (cols in per_row_cols) {
          new_headers <- setdiff(cols$header, all_headers)
          all_headers <- c(all_headers, new_headers)
        }

        has_notes <- any(!is.na(data$notes) & trimws(as.character(data$notes)) != "")

        # Build a wide data.frame for CSV export
        wide_df <- data.frame(Row = data$row_index, stringsAsFactors = FALSE)
        for (h in all_headers) {
          wide_df[[h]] <- vapply(per_row_cols, function(cols) {
            match_idx <- which(cols$header == h)
            if (length(match_idx) > 0) cols$value[match_idx[1]] else ""
          }, character(1))
        }
        if (has_notes) wide_df[["Notes"]] <- as.character(data$notes)
        wide_data(wide_df)

        # The Rows/Columns Labels are optional (18 Dec 2026): when a table was made without them,
        # show a plain word instead of an empty heading. Everything else is exactly as stored.
        row_dim_label <- { v <- trimws(as.character(data$row_dimension_label[1])); if (is.na(v) || !nzchar(v)) "Rows" else v }
        col_dim_label <- { v <- trimws(as.character(data$column_dimension_label[1])); if (is.na(v) || !nzchar(v)) "Columns" else v }

        # Table header - uses the table title, with the axis meanings below it.
        output$table_header <- renderUI({
          tags$div(class = "book-header",
                   tags$h2(data$table_title[1]),
                   tags$div(class = "author",
                            tags$i(class = "fa fa-tag"), " ", data$category[1], " › ", data$topic[1]))
        })

        output$total_rows <- renderValueBox({
          valueBox(nrow(data), row_dim_label, icon = icon("list-ol"), color = "aqua")
        })
        output$total_columns <- renderValueBox({
          valueBox(length(all_headers), col_dim_label, icon = icon("columns"), color = "blue")
        })
        output$row_dim <- renderValueBox({
          valueBox(row_dim_label, "Rows Represent", icon = icon("bars"), color = "green")
        })
        output$col_dim <- renderValueBox({
          valueBox(col_dim_label, "Columns Represent", icon = icon("border-all"), color = "yellow")
        })

        # ------------------------------------------------------------
        # Build the scrollable HTML comparison table
        # ------------------------------------------------------------
        output$comparison_table_html <- renderUI({

          html <- c()
          html <- c(html, sprintf(
            '<div class="flex-table-outer"><p>%s columns detected <span class="flex-column-count-badge">%d columns</span></p><div class="flex-table-scroll"><table class="flex-comparison-table"><thead><tr>',
            htmltools::htmlEscape(col_dim_label), length(all_headers)
          ))

          # Hub (WP6): numbers read per column for heat shading, a computed footer and a summary panel
          M <- sapply(all_headers, function(h) vapply(seq_len(nrow(data)), function(i) { cl <- per_row_cols[[i]]; k <- which(cl$header == h); if (length(k)) as.character(cl$value[k[1]]) else "" }, ""))
          if (!is.matrix(M)) M <- matrix(M, nrow = nrow(data), dimnames = list(NULL, all_headers))
          num <- function(v) suppressWarnings(as.numeric(gsub("[,\u00a3$\u20ac%\\s]", "", v)))
          N <- apply(M, 2, num); if (!is.matrix(N)) N <- matrix(N, nrow = nrow(data))
          numeric_col <- apply(N, 2, function(c) sum(!is.na(c)) >= max(2, ceiling(0.6 * length(c))))
          heat <- function(v, c) { if (!numeric_col[c] || is.na(v)) return(""); r <- range(N[, c], na.rm = TRUE); t <- if (diff(r) > 0) (v - r[1]) / diff(r) else 0.5; sprintf(' style="background:%s"', hub_tint("#008A82", 0.05 + 0.35 * t)) }
          leaders <- vapply(which(numeric_col), function(c) sprintf("%s: highest %s (%s)", all_headers[c], data$row_index[which.max(N[, c])], format(max(N[, c], na.rm = TRUE), big.mark = ",")), "")
          html <- c(sprintf('<div style="background:#F6FAFA;border:1px solid #D5E3E2;border-radius:8px;padding:10px 12px;margin-bottom:10px;font-size:12.5px;color:#002C3C"><b>Computed by the app:</b> %d %s x %d %s; %d numeric column(s).%s</div>',
                            nrow(data), htmltools::htmlEscape(tolower(row_dim_label)), length(all_headers), htmltools::htmlEscape(tolower(col_dim_label)), sum(numeric_col),
                            if (length(leaders)) paste0("<br>", paste(htmltools::htmlEscape(leaders), collapse = " &middot; ")) else ""), html)
          html <- c(html, sprintf('<th>%s</th>', htmltools::htmlEscape(row_dim_label)))
          for (h in all_headers) {
            html <- c(html, sprintf('<th>%s</th>', math_safe_html(h)))
          }
          if (has_notes) html <- c(html, '<th>Notes</th>')
          html <- c(html, '</tr></thead><tbody>')

          for (i in seq_len(nrow(data))) {
            cols <- per_row_cols[[i]]
            html <- c(html, '<tr>')
            html <- c(html, sprintf('<th class="row-index-cell">%s</th>', data$row_index[i]))

            for (h in all_headers) {
              match_idx <- which(cols$header == h)
              val <- if (length(match_idx) > 0) cols$value[match_idx[1]] else ""
              # NOT html-escaped on purpose: values may legitimately contain
              # $...$ / $$...$$ LaTeX which MathJax needs to see as literal
              # text in the DOM. Content comes from our own Claude prompt /
              # manual entry form, not arbitrary third-party HTML.
              # math_safe_html() escapes the $ signs that are money, so a price
              # is never turned into a formula (R/utils_math_safe.R).
              html <- c(html, sprintf('<td%s>%s</td>', heat(N[i, match(h, all_headers)], match(h, all_headers)), math_safe_html(val)))
            }
            if (has_notes) {
              html <- c(html, sprintf('<td>%s</td>', math_safe_html(as.character(data$notes[i]))))
            }
            html <- c(html, '</tr>')
          }

          html <- c(html, '</tbody>')
          if (any(numeric_col)) html <- c(html, '<tfoot><tr style="background:#E7F3F2;font-weight:700"><th>Mean (computed)</th>',
            vapply(seq_along(all_headers), function(c) if (numeric_col[c]) sprintf('<td>%s</td>', format(round(mean(N[, c], na.rm = TRUE), 2), big.mark = ",")) else '<td></td>', ""), if (has_notes) '<td></td>', '</tr></tfoot>')
          html <- c(html, '</table></div></div>')
          html <- c(html, '<script>if (typeof MathJax !== "undefined") { MathJax.Hub.Queue(["Typeset", MathJax.Hub]); }</script>')

          export_capture_wrapper(session$ns, HTML(paste0('<div data-anim-type="comparison_table">', paste(html, collapse = ""), '</div>')), data$table_title[1], meta = data, type = "Comparison Table")
        })

        output$status <- renderUI({
          tagList(
            tags$div(class = "status-success",
                     tags$i(class = "fa fa-check-circle"),
                     sprintf(" Loaded '%s' (%d rows x %d columns)", data$table_title[1], nrow(data), length(all_headers))),
            if (!is.null(extra_note)) tags$div(class = "status-warning", tags$i(class = "fa fa-exclamation-triangle"), " ", extra_note))
        })

        showNotification("✓ Table loaded!", type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    }, ignoreInit = TRUE)   # list(): the button or "Save, draw & export"

    text_save_server("save_download_wide_csv", tab_id = id, spec = function() list(title = "Comparison table", data = wide_data(), folders = gd_save_path(wide_data(), "")), drive = "bns")

    # Default outputs
    output$status <- renderUI({ tags$div() })
    output$table_header <- renderUI({ tags$div() })
    output$comparison_table_html <- renderUI({
      tags$div(class = "status-info", "Select Category, Topic and Table Title above, then click 'Load Table'.")
    })
    output$total_rows <- renderValueBox({ valueBox(0, "Rows", icon = icon("list-ol"), color = "aqua") })
    output$total_columns <- renderValueBox({ valueBox(0, "Columns", icon = icon("columns"), color = "blue") })
    output$row_dim <- renderValueBox({ valueBox("-", "Rows Represent", icon = icon("bars"), color = "green") })
    output$col_dim <- renderValueBox({ valueBox("-", "Columns Represent", icon = icon("border-all"), color = "yellow") })

  })
}
