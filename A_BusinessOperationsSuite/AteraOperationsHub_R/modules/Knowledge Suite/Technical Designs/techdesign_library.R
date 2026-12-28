# modules/Technical Designs/techdesign_library.R
# ---- module --------------------------------------------------------------------------------------
# id:           techdesign_library
# name:         Design Library
# icon:         layer-group
# description:  Browse and visualize all saved designs, version history, restore, delete, handoffs
# packages:     shiny, shinydashboard, shinyjs, jsonlite, DT
# api_optional: claude, bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

techdesign_library_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Design Library", status = "primary", solidHeader = TRUE, width = 12,
          fluidRow(
            column(4, selectInput(ns("group"), "Group:", choices = setNames(TD_GROUPS, unlist(TD_GROUP_LABELS[TD_GROUPS])))),
            column(5, textInput(ns("search"), "Search (optional, narrows the lists):", placeholder = "e.g., streaming")),
            column(3, br(), actionButton(ns("refresh"), "Refresh", icon = icon("sync"), class = "btn-default"))
          ),
          td_chain_ui(ns, "lib"),
          uiOutput(ns("picked")),
          br(),
          fluidRow(
            column(3, actionButton(ns("show"), "Show Diagram", icon = icon("eye"), class = "btn-primary", style = "width:100%;")),
            column(3, actionButton(ns("open_editor"), "Open in Editor", icon = icon("edit"), class = "btn-info", style = "width:100%;")),
            column(3, actionButton(ns("delete"), "Delete", icon = icon("trash"), class = "btn-danger", style = "width:100%;")),
            column(3, actionButton(ns("generate_similar"), "Generate Another", icon = icon("magic"), class = "btn-default", style = "width:100%;"))
          ),
          htmlOutput(ns("status"))
      )
    ),
    fluidRow(
      box(title = "Diagram", status = "info", solidHeader = TRUE, width = 12,
          export_controls_ui(ns, ns("export_target"), "technical_design"),
          uiOutput(ns("diagram")))
    ),
    fluidRow(
      box(title = "Use This Design Elsewhere", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
          td_actions_ui(ns))
    ),
    fluidRow(
      box(title = "Version History", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE,
          p(style = "color:#7f8c8d;font-size:12px;", "Every save appends a version; nothing is overwritten. Select a version to view it, or restore it as the newest version."),
          DT::dataTableOutput(ns("versions")),
          br(),
          fluidRow(
            column(3, actionButton(ns("view_version"), "View This Version", icon = icon("eye"), class = "btn-primary", style = "width:100%;")),
            column(3, actionButton(ns("restore_version"), "Restore as Newest", icon = icon("undo"), class = "btn-warning", style = "width:100%;"))
          ))
    )
  )
}

# ==== Server =======================================================================================

techdesign_library_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    current_design <- reactiveVal(NULL)
    current_id <- reactiveVal(NULL)
    set_status <- function(cls, msg) output$status <- renderUI(tags$div(class = cls, msg))

    lib <- reactive({
      api_manager$state_trigger_techdesign()
      input$refresh
      if (!api_manager$bq_authenticated) return(data.frame())
      api_manager$bq_get_techdesign_list()
    })

    filtered <- reactive({
      df <- lib()
      if (nrow(df) == 0) return(df)
      df <- df[df$design_group == (input$group %||% TD_GROUPS[1]), , drop = FALSE]
      q <- tolower(trimws(input$search %||% ""))
      if (nzchar(q) && nrow(df) > 0) {
        hay <- tolower(paste(df$title, df$tags, df$design_type, df$variant, df$summary))
        df <- df[grepl(q, hay, fixed = TRUE), , drop = FALSE]
      }
      df
    })

    chosen <- td_chain_server(input, session, filtered, "lib")
    output$picked <- renderUI({
      did <- chosen(); df <- filtered()
      if (!nrow(df)) return(tags$div(class = "status-info", style = "padding:6px", if (api_manager$bq_authenticated) "No saved designs in this group (or none match the search)." else "Authenticate with BigQuery to see saved designs."))
      r <- df[df$design_id == did, , drop = FALSE]; if (!nrow(r)) return(NULL)
      tags$p(style = "color:#7f8c8d;font-size:12px", paste(c(TD_GROUP_LABELS[[r$design_group[1]]], r$design_type[1], r$complexity_level[1], r$tags[1])[nzchar(c(TD_GROUP_LABELS[[r$design_group[1]]] %||% "", r$design_type[1] %||% "", r$complexity_level[1] %||% "", r$tags[1] %||% ""))], collapse = " \u00b7 "))
    })

    selected_id <- function() {
      did <- chosen()
      if (!nzchar(did)) { showNotification("Choose the Category, Domain, Topic and Title of a design first.", type = "warning"); return(NULL) }
      did
    }

    draw <- function(d) {
      current_design(d)
      output$diagram <- renderUI(export_capture_wrapper(session$ns, render_techdesign(d), d$meta$title, meta = d))
    }

    load_versions <- function(did) {
      output$versions <- DT::renderDataTable({
        v <- api_manager$bq_get_techdesign_versions(did)
        if (nrow(v) == 0) return(NULL)
        DT::datatable(data.frame(Row = v$id, Saved = format(v$created_at, "%Y-%m-%d %H:%M:%S"), Change = v$change_type, Title = v$title,
                                 Variant = v$variant, By = v$created_by, stringsAsFactors = FALSE),
                      rownames = FALSE, selection = "single", options = list(pageLength = 8, dom = "tp"))
      })
    }

    observeEvent(input$show, {
      did <- selected_id(); if (is.null(did)) return()
      row <- api_manager$bq_get_techdesign(did)
      if (nrow(row) == 0) { showNotification("Could not load that design.", type = "error"); return() }
      current_id(did); draw(techdesign_from_row(row)); load_versions(did)
      set_status("status-success", sprintf("Showing '%s' (design_id: %s).", row$title[1], did))
    })
    observeEvent(chosen(), {
      did <- chosen(); if (nzchar(did)) load_versions(did)
    }, ignoreInit = TRUE)

    td_actions_server(input, session, api_manager, function() current_design(), on_story = function(d) {
      draw(d)
      # 1.4.31: a saved design keeps its storyboard (BigQuery extras_json; the design itself is unchanged)
      did <- current_id()
      if (!is.null(did) && nzchar(did) && isTRUE(api_manager$bq_authenticated)) tryCatch({
        api_manager$bq_insert_techdesign(techdesign_to_row(d, did, td_design_name(d$meta$design_group, d$meta$design_type, d$meta$title), change_type = "update"))
        showNotification("Storyboard saved with the design.", type = "message")
      }, error = function(e) showNotification(paste("Story shown but not saved:", conditionMessage(e)), type = "warning"))
    })

    observeEvent(input$open_editor, {
      did <- selected_id(); if (is.null(did)) return()
      api_manager$set_pending_techdesign_load(list(key = paste0("db:", did)))
      td_nav(session, "techdesign_editor")
    })

    observeEvent(input$generate_similar, {
      did <- selected_id(); if (is.null(did)) return()
      df <- filtered(); r <- df[df$design_id == did, ][1, ]
      td_goto_generate(api_manager, session, r$design_group, r$design_type)
    })

    version_row_id <- function() {
      i <- input$versions_rows_selected
      if (is.null(i) || is.null(current_id())) { showNotification("Show a design and select a version first.", type = "warning"); return(NULL) }
      v <- api_manager$bq_get_techdesign_versions(current_id())
      if (nrow(v) < i) return(NULL)
      v$id[i]
    }
    observeEvent(input$view_version, {
      rid <- version_row_id(); if (is.null(rid)) return()
      row <- api_manager$bq_get_techdesign_row(rid)
      if (nrow(row) == 0) return()
      draw(techdesign_from_row(row))
      set_status("status-info", sprintf("Showing stored version (row %s, %s). This is not yet the newest version unless you restore it.", rid, row$change_type[1]))
    })
    observeEvent(input$restore_version, {
      rid <- version_row_id(); if (is.null(rid)) return()
      row <- api_manager$bq_get_techdesign_row(rid)
      if (nrow(row) == 0) return()
      tryCatch({
        row$change_type <- "update"; row$created_by <- "restore"
        row$id <- NULL; row$created_at <- NULL
        api_manager$bq_insert_techdesign(row)
        draw(techdesign_from_row(row)); load_versions(current_id())
        set_status("status-success", sprintf("Restored row %s as the newest version.", rid))
      }, error = function(e) set_status("status-error", paste("Restore failed:", app_err_text(e))))
    })

    observeEvent(input$delete, {
      did <- selected_id(); if (is.null(did)) return()
      showModal(modalDialog(title = "Delete this design?",
        "A 'delete' version is appended and the design disappears from the lists; the history stays in BigQuery and can be restored from the table.",
        footer = tagList(modalButton("Cancel"), actionButton(session$ns("confirm_delete"), "Delete", class = "btn-danger"))))
    })
    observeEvent(input$confirm_delete, {
      removeModal()
      did <- selected_id(); if (is.null(did)) return()
      row <- api_manager$bq_get_techdesign(did)
      if (nrow(row) == 0) return()
      row$change_type <- "delete"; row$id <- NULL; row$created_at <- NULL
      tryCatch({
        api_manager$bq_insert_techdesign(row)
        set_status("status-success", "Design deleted.")
      }, error = function(e) set_status("status-error", paste("Delete failed:", app_err_text(e))))
    })

    output$status <- renderUI(tags$div())
    output$diagram <- renderUI(tags$div(class = "status-info", "Select a design and click 'Show Diagram'."))
  })
}
