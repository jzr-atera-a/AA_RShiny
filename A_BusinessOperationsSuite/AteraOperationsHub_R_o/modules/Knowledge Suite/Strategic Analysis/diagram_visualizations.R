# modules/Strategic Analysis/diagram_visualizations.R
# ---- module --------------------------------------------------------------------------------------
# id:           diagram_visualizations
# name:         Diagram Visualizations
# label:        Visualizations
# icon:         project-diagram
# description:  Render a selected diagram using the type-appropriate generic renderer (HTML grid / SVG / plotly)
# packages:     shiny, shinydashboard, plotly
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

diagram_visualizations_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(title = "Select a Diagram to View", status = "primary", solidHeader = TRUE, width = 12,
          fluidRow(
            column(3, selectInput(ns("viz_category"), "Category: *", choices = NULL)),
            column(3, selectInput(ns("viz_domain"), "Domain: *", choices = NULL)),
            column(3, selectInput(ns("viz_topic"), "Topic: *", choices = NULL)),
            column(3, selectInput(ns("viz_diagram_id"), "Diagram: *", choices = NULL))
          ),
          fluidRow(
            column(8, actionButton(ns("view"), "Render Diagram", icon = icon("eye"),
                                   class = "btn-primary btn-lg", style = "width: 100%;")),
            column(4, actionButton(ns("refresh"), "Refresh List from BigQuery", icon = icon("sync"),
                                   class = "btn-default btn-lg", style = "width: 100%;"))
          ),
          p(style = "color: #7f8c8d; font-size: 12px; margin-top: 8px;",
            "The dropdowns automatically jump to the most recently uploaded diagram. If you don't see a ",
            "diagram you just uploaded, click Refresh List to force a fresh pull from BigQuery.")
      )
    ),
    fluidRow(
      box(title = "Rendered Diagram", status = "success", solidHeader = TRUE, width = 12,
          htmlOutput(ns("status")),
          export_controls_ui(ns, ns("export_target"), "strategy_diagram"),
          de_toolbar_ui(ns),   # tap-to-edit, undo / redo, versions, text version (R/utils_diagram_editor.R)
          hub_empty('Choose a saved diagram above and press "Render Diagram"; it is drawn here.', uiOutput(ns("diagram_output")))
      )
    )
  )
}

# ==== Server =======================================================================================

diagram_visualizations_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    # tap-to-edit (R/utils_diagram_editor.R): redraws the edited rows the same way a loaded diagram is drawn
    de_draw <- function(rows) {
      t <- if (has_real_value(rows$title[1])) rows$title[1] else rows$diagram_type[1]
      output$diagram_output <- renderUI({ export_capture_wrapper(session$ns, render_diagram(rows, rows$diagram_type[1]), t, meta = rows) })
    }
    de <- de_server(input, output, session, api_manager, "diagram", de_draw)
    auto_show_register(session, "diagram", function(cap) de_draw(cap$rows))   # "Save, draw & export" (R/utils_upload_gate.R)

    # ------------------------------------------------------------
    # Category -> Domain -> Topic -> Diagram cascade.
    #
    # This is ONE unified observe() block (not four separate observers
    # each keyed on a different input) precisely to eliminate the failure
    # mode that kept surfacing: a fresh diagram appearing in the CHOICES
    # of a dropdown while the SELECTED value stayed on whatever the
    # person had picked before, because "preserve the current selection
    # if it's still valid" is exactly what silently hides a new upload -
    # the new topic/diagram is technically present in the list, but
    # nothing ever points the screen at it. A single block computing the
    # whole cascade top-to-bottom every time is easier to reason about
    # and test than four interdependent observers, and it lets one rule
    # apply consistently everywhere: whenever a GENUINELY NEW diagram
    # appears (its created_at is newer than the newest one we'd already
    # seen), every dropdown jumps straight to it. Otherwise (the person
    # is just manually browsing older diagrams), the current selection at
    # each level is preserved if it's still valid, same as before.
    #
    # It depends on viz_taxonomy() (so it reruns on every fresh BigQuery
    # pull) AND on input$viz_category / input$viz_domain / input$viz_topic
    # (so it also reruns when the person manually changes an upstream
    # dropdown) - observe() tracks every reactive read in its body, so
    # both triggers are covered without needing separate observers.
    # ------------------------------------------------------------
    viz_taxonomy <- reactive({
      api_manager$state_trigger_diagram()
      if (!api_manager$bq_authenticated) return(api_manager$empty_diagram_taxonomy())
      tryCatch(api_manager$bq_get_diagram_taxonomy(), error = function(e) api_manager$empty_diagram_taxonomy())
    })

    newest_seen_created_at <- reactiveVal(NULL)

    observe({
      tax <- viz_taxonomy()

      cat("--------------------------------------------------------\n")
      cat(sprintf("🔎 [Strategic Analysis][DEBUG] Visualizations cascade recomputed: taxonomy has %d diagram(s)\n", nrow(tax)))

      if (nrow(tax) == 0) {
        updateSelectInput(session, "viz_category", choices = c("(no categories yet)" = ""))
        updateSelectInput(session, "viz_domain", choices = c("(select a category first)" = ""))
        updateSelectInput(session, "viz_topic", choices = c("(select a domain first)" = ""))
        updateSelectInput(session, "viz_diagram_id", choices = c("(select a topic first)" = ""))
        cat("    no diagrams in BigQuery yet - all dropdowns cleared\n")
        return()
      }

      # ---- Detect a genuinely new upload since the last time this block
      #     ran, and if so, force every level to point at it. ----
      newest_row <- tax[which.max(tax$created_at), ]
      previous_newest <- isolate(newest_seen_created_at())
      is_new_upload <- is.null(previous_newest) || newest_row$created_at > previous_newest
      if (is_new_upload) {
        newest_seen_created_at(newest_row$created_at)
        cat(sprintf("    NEW upload detected -> jumping to diagram_id=%s (topic: %s)\n", newest_row$diagram_id, newest_row$topic))
      }

      # ---- Category ----
      categories <- sort(unique(tax$category[nchar(trimws(tax$category)) > 0]))
      cur_cat <- input$viz_category   # 1.4.34: read live, so changing this dropdown re-runs the cascade (it was isolate(): the lower dropdowns never followed)
      target_cat <- if (is_new_upload) {
        newest_row$category
      } else if (!is.null(cur_cat) && cur_cat %in% categories) {
        cur_cat
      } else {
        categories[1]
      }
      updateSelectInput(session, "viz_category", choices = setNames(categories, categories), selected = target_cat)

      # ---- Domain ----
      domains <- sort(unique(tax$domain[tax$category == target_cat & nchar(trimws(tax$domain)) > 0]))
      if (length(domains) == 0) {
        updateSelectInput(session, "viz_domain", choices = c("(no domains found)" = ""))
        updateSelectInput(session, "viz_topic", choices = c("(select a domain first)" = ""))
        updateSelectInput(session, "viz_diagram_id", choices = c("(select a topic first)" = ""))
        return()
      }
      cur_dom <- input$viz_domain   # 1.4.34: read live, so changing this dropdown re-runs the cascade (it was isolate(): the lower dropdowns never followed)
      target_dom <- if (is_new_upload) {
        newest_row$domain
      } else if (!is.null(cur_dom) && cur_dom %in% domains) {
        cur_dom
      } else {
        domains[1]
      }
      updateSelectInput(session, "viz_domain", choices = setNames(domains, domains), selected = target_dom)

      # ---- Topic ----
      topics <- sort(unique(tax$topic[tax$category == target_cat & tax$domain == target_dom & nchar(trimws(tax$topic)) > 0]))
      if (length(topics) == 0) {
        updateSelectInput(session, "viz_topic", choices = c("(no topics found)" = ""))
        updateSelectInput(session, "viz_diagram_id", choices = c("(select a topic first)" = ""))
        return()
      }
      cur_top <- input$viz_topic   # 1.4.34: read live, so changing this dropdown re-runs the cascade (it was isolate(): the lower dropdowns never followed)
      target_top <- if (is_new_upload) {
        newest_row$topic
      } else if (!is.null(cur_top) && cur_top %in% topics) {
        cur_top
      } else {
        topics[1]
      }
      updateSelectInput(session, "viz_topic", choices = setNames(topics, topics), selected = target_top)

      # ---- Diagram ----
      diagrams <- tax[tax$category == target_cat & tax$domain == target_dom & tax$topic == target_top, , drop = FALSE]
      if (nrow(diagrams) == 0) {
        updateSelectInput(session, "viz_diagram_id", choices = c("(no diagrams found)" = ""))
        return()
      }
      labels <- sprintf("%s - %s (%s)", hub_q_by_name(diagrams$diagram_name), diagrams$title,
                        ifelse(diagrams$is_template, "template", "generated"))
      cur_diag <- isolate(input$viz_diagram_id)
      target_diag <- if (is_new_upload) {
        newest_row$diagram_id
      } else if (!is.null(cur_diag) && cur_diag %in% diagrams$diagram_id) {
        cur_diag
      } else {
        diagrams$diagram_id[1]
      }
      updateSelectInput(session, "viz_diagram_id", choices = setNames(diagrams$diagram_id, labels), selected = target_diag)

      cat(sprintf("    resolved: Category=%s | Domain=%s | Topic=%s | diagram_id=%s\n", target_cat, target_dom, target_top, target_diag))
      cat("--------------------------------------------------------\n")
    })

    # Explicit manual fallback: clears the taxonomy cache and forces a
    # genuinely fresh BigQuery pull, in case anything upstream (a browser
    # tab that's been open a while, a slow-to-propagate trigger) left the
    # in-memory taxonomy stale. This bypasses every layer of automatic
    # reactivity above and unconditionally re-fetches.
    observeEvent(input$refresh, {
      cat("🔄 [Strategic Analysis][DEBUG] Manual refresh requested - clearing taxonomy cache and re-querying BigQuery\n")
      api_manager$diagram_taxonomy_cache <- NULL
      api_manager$trigger_state_update_diagram()
      showNotification("Diagram list refreshed from BigQuery.", type = "message")
    })


    # ------------------------------------------------------------
    # Pull + render the selected diagram
    # ------------------------------------------------------------
    observeEvent(input$view, {
      diag_id <- input$viz_diagram_id
      if (is.null(diag_id) || nchar(trimws(diag_id)) == 0) {
        showNotification("No diagram selected.", type = "warning")
        return()
      }

      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Loading diagram...") })

      # ---- DEBUG: printed every time a diagram is pulled from BigQuery
      #     for display, including timing for the query itself. ----------
      cat("========================================================\n")
      cat("📥 [Strategic Analysis][DEBUG] Visualizations tab: pulling diagram from BigQuery\n")
      cat(sprintf("    diagram_id : %s\n", diag_id))
      t0 <- Sys.time()

      tryCatch({
        components <- api_manager$bq_get_diagram_components(diag_id)
        query_elapsed <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)

        if (nrow(components) == 0) {
          cat(sprintf("    result     : 0 rows returned in %ss - nothing to render\n", query_elapsed))
          cat("========================================================\n")
          output$status <- renderUI({
            tags$div(class = "status-warning", tags$i(class = "fa fa-exclamation-triangle"), " No components found for this diagram_id.")
          })
          output$diagram_output <- renderUI({ tags$div() })
          return()
        }

        diagram_type <- components$diagram_type[1]
        component_type_counts <- table(components$component_type)

        cat(sprintf("    result     : %d row(s) returned in %ss\n", nrow(components), query_elapsed))
        cat(sprintf("    diagram_type : %s\n", diagram_type))
        cat(sprintf("    diagram_name : %s | title: %s\n", components$diagram_name[1], components$title[1]))
        cat(sprintf("    category/domain/topic : %s / %s / %s\n", components$category[1], components$domain[1], components$topic[1]))
        cat("    component_type breakdown:\n")
        for (ct_name in names(component_type_counts)) {
          cat(sprintf("      - %-20s : %d\n", ct_name, component_type_counts[[ct_name]]))
        }
        # Sanity check: any grid_col/grid_row without a matching diagram_type
        # would indicate a bad upload - flagged here, not silently rendered.
        if (diagram_type %in% c("grid", "table") && all(is.na(components$grid_col))) {
          cat("    ⚠️  WARNING: diagram_type expects grid_col but all values are NA - layout may be degenerate\n")
        }
        cat("========================================================\n")

        render_t0 <- Sys.time()
        rendered <- render_diagram(components, diagram_type)
        render_elapsed <- round(as.numeric(difftime(Sys.time(), render_t0, units = "secs")), 3)
        cat(sprintf("🎨 [Strategic Analysis][DEBUG] render_diagram() completed in %ss\n", render_elapsed))

        export_title <- if (has_real_value(components$title[1])) components$title[1] else diagram_type
        output$diagram_output <- renderUI({ export_capture_wrapper(session$ns, rendered, export_title, meta = components) })
        de$start(components)
        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Rendered %d component(s) as '%s'", nrow(components), diagram_type))
        })

      }, error = function(e) {
        cat(sprintf("❌ [Strategic Analysis][DEBUG] Visualization failed: %s\n", app_err_text(e)))
        cat("========================================================\n")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        output$diagram_output <- renderUI({ tags$div() })
      })
    })

    output$status <- renderUI({ tags$div() })
    output$diagram_output <- renderUI({ tags$div() })
  })
}
