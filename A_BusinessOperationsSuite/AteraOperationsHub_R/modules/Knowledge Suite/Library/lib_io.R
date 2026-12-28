# modules/Library/lib_io.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_io
# name:         Library Import and Export
# label:        Import and Export
# icon:         exchange-alt
# description:  Import Kindle / Readwise highlights; export items as Markdown (Obsidian), Mermaid or CSV
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

LIB_EXPORT_SUITES <- c("Book Summary" = "books", "Strategic Analysis" = "diagram", "Six Sigma Analysis" = "sixsigma", "Mind Map" = "mindmap", "Knowledge Graph" = "kg")

lib_io_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = "Import highlights", status = "primary", solidHeader = TRUE, width = 12,
      tags$p("Kindle: copy 'documents/My Clippings.txt' from the Kindle (USB). Readwise: Export > CSV."),
      fileInput(ns("file"), "Highlights file (.txt or .csv):", accept = c(".txt", ".csv"), width = "100%"),
      uiOutput(ns("books_ui")),
      DT::DTOutput(ns("preview")),
      tags$div(style = "margin-top:8px",
        actionButton(ns("to_books"), "Send this book to Book Summary > Bulk Import", icon = icon("book")),
        actionButton(ns("to_deck"), "Make a review deck", icon = icon("layer-group"))))),
    fluidRow(box(title = "Export", status = "success", solidHeader = TRUE, width = 12,
      fluidRow(
        column(3, selectInput(ns("suite"), "From:", choices = LIB_EXPORT_SUITES)),
        column(5, selectInput(ns("item"), "Item:", choices = NULL, width = "100%")),
        column(4, radioButtons(ns("fmt"), "Format:", choices = c("Markdown (Obsidian)" = "md", "Mermaid" = "mmd", "CSV (all rows)" = "csv"), inline = TRUE))),
      downloadButton(ns("dl"), "Download"),
      actionButton(ns("preview_btn"), "Preview", icon = icon("eye")),
      tags$p(style = "color:#7f8c8d;font-size:12px;margin-top:6px",
             "Markdown files have front matter (title, type, tags) and [[links]] to the items linked in the Library, so a folder of them works as an Obsidian vault. ",
             "Mermaid text pastes into Obsidian, GitHub, Notion or mermaid.live."),
      verbatimTextOutput(ns("preview_out"))))
  )
}

lib_io_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    hl <- reactiveVal(NULL)
    observeEvent(input$file, {
      f <- input$file; if (is.null(f)) return()
      d <- if (grepl("\\.csv$", tolower(f$name))) lib_parse_readwise(f$datapath) else lib_parse_kindle(paste(readLines(f$datapath, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
      if (is.null(d) || !nrow(d)) { showNotification("No highlights found in this file.", type = "warning"); return() }
      hl(d); showNotification(sprintf("%d highlights from %d book(s).", nrow(d), length(unique(d$book))), type = "message")
    })
    output$books_ui <- renderUI({ d <- hl(); if (is.null(d)) return(NULL)
      cnt <- table(d$book); selectInput(session$ns("book"), "Book:", choices = setNames(names(cnt), sprintf("%s (%d)", names(cnt), as.integer(cnt))), width = "100%") })
    sel <- reactive({ d <- hl(); if (is.null(d) || is.null(input$book)) NULL else d[d$book == input$book, , drop = FALSE] })
    output$preview <- DT::renderDT({ s <- sel(); if (is.null(s)) return(NULL); DT::datatable(s[, c("location", "text", "added")], rownames = FALSE, options = list(pageLength = 5, scrollX = TRUE)) })
    observeEvent(input$to_books, {
      s <- sel(); if (is.null(s)) return()
      api_manager$set_pending_bulk_text_books(lib_highlights_to_summary(s)); app_nav(session, "books_bulk_import")
      showNotification("Opened Book Summary > Bulk Import with the highlights: check the genre and topic, then import.", type = "message", duration = 8)
    })
    observeEvent(input$to_deck, {
      s <- sel(); if (is.null(s)) return()
      o <- lib_put(api_manager, list(kind = "deck", title = paste(s$book[1], "(highlights)"), source = list(suite = "import", ref = s$book[1]),
                                     cards = lib_cards_from_highlights(s), summary = sprintf("%d highlights", nrow(s)), tags = "highlights"), "deck")
      showNotification(sprintf("Deck '%s' made (%d cards). Review it in Review Cards.", o$title, nrow(s)), type = "message", duration = 6)
    })

    # ---- export ----
    observe({
      if (!lib_bq_on(api_manager)) return()
      s <- input$suite
      tax <- tryCatch(switch(s, books = api_manager$bq_get_books_taxonomy(), diagram = api_manager$bq_get_diagram_taxonomy(), sixsigma = api_manager$bq_get_sixsigma_taxonomy(),
                             mindmap = api_manager$bq_get_mindmap_taxonomy(), kg = api_manager$bq_get_kg_taxonomy()), error = function(e) NULL)
      if (!is.data.frame(tax) || !nrow(tax)) { updateSelectInput(session, "item", choices = c("(nothing saved yet)" = "")); return() }
      ch <- switch(s, books = setNames(unique(tax$book_name), unique(tax$book_name)),
                   diagram = , sixsigma = setNames(tax$diagram_id, paste(tax$title, "-", tax$diagram_type)),
                   mindmap = { u <- tax[!duplicated(tax$map_id), ]; setNames(u$map_id, u$map_title) },
                   kg = { u <- tax[!duplicated(tax$graph_id), ]; setNames(u$graph_id, u$graph_title) })
      updateSelectInput(session, "item", choices = ch)
    })

    build <- function() {
      s <- input$suite; id <- input$item; f <- input$fmt
      if (is.null(id) || !nzchar(id)) stop("Pick an item to export (BigQuery must be connected).")
      links <- lib_all(api_manager, "link")
      if (s %in% c("diagram", "sixsigma")) {
        comp <- if (s == "diagram") api_manager$bq_get_diagram_components(id) else api_manager$bq_get_sixsigma_components(id)
        return(list(name = lib_slug(comp$title[1] %||% id), csv = comp, text = switch(f, md = lib_components_md(comp, s, links), mmd = lib_components_mermaid(comp), NULL)))
      }
      if (s == "books") {
        rows <- api_manager$bq_query(sprintf("SELECT * FROM `%s` WHERE book_name = '%s' ORDER BY id", api_manager$bq_full_table_books, safe_sql_escape(id)))
        mmd <- paste(c("mindmap", sprintf("  root((%s))", gsub("[()]", " ", id)),
                       unlist(lapply(unique(rows$chapter), function(ch) c(sprintf("    %s", gsub("[][()]", " ", ch)), sprintf("      %s", gsub("[][()]", " ", rows$section[rows$chapter == ch])))))), collapse = "\n")
        return(list(name = lib_slug(id), csv = rows, text = switch(f, md = lib_book_md(rows, links), mmd = mmd, NULL)))
      }
      if (s == "mindmap") {
        st <- api_manager$get_current_tree_state(id); nodes <- st$nodes
        md <- paste(c("---", sprintf("title: \"%s\"", st$map_title), "tags: [bnss, mindmap]", "---", "", paste("#", st$map_title), "",
                      vapply(seq_len(nrow(nodes)), function(i) { depth <- 0; p <- nodes$parent_node_id[i]; while (has_real_value(p) && depth < 12) { depth <- depth + 1; p <- nodes$parent_node_id[match(p, nodes$node_id)] }
                        paste0(strrep("  ", depth), "- **", nodes$node_label[i], "**", if (has_real_value(nodes$node_content[i])) paste0(": ", gsub("\n", " ", nodes$node_content[i])) else "") }, ""),
                      "", lib_links_md(links, id)), collapse = "\n")
        return(list(name = lib_slug(st$map_title), csv = nodes, text = switch(f, md = md, mmd = lib_tree_mermaid(nodes), NULL)))
      }
      st <- api_manager$get_current_graph_state(id)
      md <- paste(c("---", sprintf("title: \"%s\"", st$graph_title), "tags: [bnss, knowledge-graph]", "---", "", paste("#", st$graph_title), "", "## Entities",
                    sprintf("- **%s** (%s): %s", st$entities$entity_label, st$entities$entity_type, st$entities$entity_description), "", "## Relationships",
                    sprintf("- %s **%s** %s", st$entities$entity_label[match(st$relationships$source_entity_id, st$entities$entity_id)], st$relationships$predicate,
                            st$entities$entity_label[match(st$relationships$target_entity_id, st$entities$entity_id)]), "", lib_links_md(links, id)), collapse = "\n")
      list(name = lib_slug(st$graph_title), csv = st$relationships, text = switch(f, md = md, mmd = lib_graph_mermaid(st$entities, st$relationships), NULL))
    }
    observeEvent(input$preview_btn, {
      x <- tryCatch(build(), error = function(e) { showNotification(app_err_text(e), type = "warning"); NULL }); if (is.null(x)) return()
      output$preview_out <- renderText(if (!is.null(x$text)) (if (nchar(x$text) > 6000) paste0(substr(x$text, 1, 6000), sprintf('\n\n... (preview shows the first 6,000 of %d characters; the whole text is used)', nchar(x$text))) else x$text) else paste(utils::capture.output(utils::head(x$csv, 8)), collapse = "\n"))
    })
    output$dl <- downloadHandler(
      filename = function() { x <- tryCatch(build(), error = function(e) list(name = "export")); paste0(x$name, ".", input$fmt) },
      content = function(file) {
        x <- build()
        if (input$fmt == "csv") utils::write.csv(x$csv, file, row.names = FALSE, fileEncoding = "UTF-8") else writeLines(x$text, file, useBytes = TRUE)
      })
  })
}
