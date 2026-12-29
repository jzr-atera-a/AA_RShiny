# modules/Day Planner/generate_schedule.R
# ---- module ----------------------------------------------
# id:           generate_schedule
# name:         Generate Schedule
# icon:         route
# description:  AI-powered day/trip schedule generation
# packages:     shiny, shinydashboard, httr, curl, jsonlite, shinyjs
# api_required: claude
# -----------------------------------------------------------

# ---- UI ----
generate_schedule_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Day Information",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        fluidRow(
          column(6,
                 dateInput(ns("schedule_date"), "Date:", value = Sys.Date()),
                 schedule_daytype_dropdown_ui(ns),
                 bos_tz_dropdown_ui(ns)
          ),
          column(6,
                 schedule_country_city_dropdown_ui(ns),
                 p(class = "text-muted", style = "margin-top: -8px; font-size: 0.85em;",
                   icon("cloud-sun"), " Required for Travel days; optional otherwise - used to look up ",
                   "the real weather forecast for that day and plan around it."),
                 textAreaInput(ns("trip_details"), "Additional Details:", height = "140px",
                               placeholder = paste(
                                 "e.g., Start point: Hotel near Bir-Hakeim.",
                                 "End point: back at the hotel by 8pm.",
                                 "Must visit: Eiffel Tower, Louvre.",
                                 "Prefer walking over taxis.",
                                 sep = "\n"))
          )
        ),

        # 1.4.30: what the app already knows about the day goes into the plan automatically
        div(class = "well", style = "padding:10px 14px;background:#F4FAF9;border-color:#D5E3E2;",
            checkboxGroupInput(ns("auto_include"), tagList(icon("thumbtack"), " Include automatically"), inline = TRUE,
                               choices = c("Saved events that day" = "events", "Commitments due or overdue" = "commitments",
                                           "Follow-ups from sent messages" = "followups", "Zoom / calendar / travel items saved" = "plans"),
                               selected = c("events", "commitments", "followups", "plans")),
            uiOutput(ns("fixed_points"))),

        goal_link_ui(ns, "this day plan"),   # 1.4.69: optional

        hr(),

        fluidRow(
          column(3, actionButton(ns("generate"), "Plan Schedule", icon = icon("route"),
                                 class = "btn-primary btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("copy_to_bulk"), "Copy to Bulk Import", icon = icon("arrow-right"),
                                 class = "btn-info btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("parse_and_upload"), "Parse & Preview, then Upload", icon = icon("cloud-upload-alt"),
                                 class = "btn-success btn-lg", style = "width: 100%;")),
          column(3, text_save_ui(ns("save_text"), "Save text"))
        )
      )
    ),

    fluidRow(
      box(
        title = "Generated Schedule",
        status = "success",
        solidHeader = TRUE,
        width = 12,

        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"),
            h4("Planning schedule... This may take 30-90 seconds.")),

        h5("Review & Edit (re-parse after any manual fix):"),
        textAreaInput(ns("schedule_text_edit"), NULL, height = "350px",
                      placeholder = "Generated schedule will appear here - editable before upload."),
        actionButton(ns("reparse"), "Re-Parse & Update Preview", icon = icon("sync"), class = "btn-default"),

        br(), br(),
        htmlOutput(ns("status")),
        br(),
        DT::dataTableOutput(ns("preview_table"))
      )
    )
  )
}

# ---- Server ----
generate_schedule_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    parsed_preview <- reactiveVal(NULL)
    gl_save <- goal_link_server(input, session, api_manager, function() input$schedule_date)   # 1.4.69
    day_type_react <- setup_schedule_daytype_cascade(input, output, session, api_manager)
    country_city_react <- setup_schedule_country_city_cascade(input, output, session, api_manager)

    # Receives a commitment's full context from Browse Commitments'
    # "Send to Generate Schedule" button - appended (not replacing) onto
    # whatever the person has already typed, since they may already have
    # their own trip details in progress.
    # ---- 1.4.30: the day's fixed points (events, commitments, follow-ups, saved Zoom / calendar / travel items) ----
    fixed_points <- reactive({
      req(input$schedule_date)
      inc <- input$auto_include %||% character(0); if (!length(inc)) return(NULL)
      tryCatch(hub_day_fixed_points(api_manager, input$schedule_date, inc), error = function(e) NULL)
    })
    output$fixed_points <- renderUI({
      fp <- fixed_points()
      if (is.null(fp) || !nrow(fp)) return(tags$small(style = "color:#7F8C8D;", "Nothing known for this date yet (or BigQuery is not connected)."))
      tags$div(tags$small(style = "color:#4A5A63;", sprintf("%d item(s) will be given to Claude as fixed points:", nrow(fp))),
               tags$ul(style = "margin:4px 0 0 18px;font-size:12.5px;", lapply(seq_len(nrow(fp)), function(i)
                 tags$li(tags$b(fp$kind[i]), if (nzchar(fp$when[i])) paste0(" (", fp$when[i], ")"), ": ", fp$what[i]))))
    })

    observeEvent(api_manager$pending_commitment_context(), {
      incoming <- api_manager$pending_commitment_context()
      if (nchar(trimws(incoming)) > 0) {
        current <- input$trip_details %||% ""
        combined <- if (nchar(trimws(current)) > 0) paste0(current, "\n\n", incoming) else incoming
        updateTextAreaInput(session, "trip_details", value = combined)
        api_manager$set_pending_commitment_context("")
      }
    }, ignoreInit = TRUE)

    run_parse_preview <- function(text, quiet = FALSE) {
      if (trimws(text) == "") {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        return(invisible(NULL))
      }
      tryCatch({
        df <- parse_schedule_text(text, default_tz = input$time_zone)
        parsed_preview(df)
        output$preview_table <- DT::renderDataTable({
          DT::datatable(df, options = list(pageLength = 10, scrollX = TRUE), rownames = FALSE)
        })

        warnings <- c()
        if (!"Summary" %in% df$row_type) warnings <- c(warnings, "No Summary row found - the day total/insights row is missing.")
        if (!"Location" %in% df$row_type) warnings <- c(warnings, "No Location row found - is this really a full day plan?")

        if (!quiet) {
          output$status <- renderUI({
            tagList(
              tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                       sprintf(" Parsed %d row(s)", nrow(df))),
              if (length(warnings) > 0) tags$div(class = "status-warning",
                       tags$i(class = "fa fa-exclamation-triangle"),
                       paste(" Warning:", paste(warnings, collapse = "; "))) else NULL
            )
          })
        }
      }, error = function(e) {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        if (!quiet) {
          output$status <- renderUI({
            tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
                     " Parse issue (blocking): ", e$message)
          })
        }
      })
    }

    observeEvent(input$generate, {

      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Claude API credentials first!", type = "error", duration = 10)
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-exclamation-triangle"),
                   " Please configure Claude API in the Claude API Config tab first!")
        })
        return()
      }

      dt <- day_type_react()
      if (nchar(dt) == 0) { showNotification("Please select or enter a Type of Day!", type = "error"); return() }

      is_travel <- identical(dt, "Travel")
      cc <- country_city_react()

      if (is_travel) {
        if (nchar(cc$country) == 0 || nchar(cc$city) == 0) {
          showNotification("Please select or enter both Country and City for a Travel day!", type = "error"); return()
        }
      }
      # Country/City are optional for non-Travel days - when provided, they're
      # used to look up the real weather forecast and are stored on the row;
      # when left blank, weather lookup is skipped gracefully (see
      # generate_schedule_prompt()).
      country <- if (nchar(cc$country) > 0) cc$country else "N/A"
      city    <- if (nchar(cc$city) > 0) cc$city else "N/A"

      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "schedule_text_edit", value = "")

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg())
      })

      prompt <- tryCatch({
        bos_tz_wrap_prompt(
          generate_schedule_prompt(as.character(input$schedule_date), dt, country, city,
                                   paste0(input$trip_details %||% "", hub_day_fixed_points_text(fixed_points()))),
          input$time_zone, input$schedule_date)
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Failed to build prompt: ", e$message)
        })
        NULL
      })
      if (is.null(prompt)) return()

      tryCatch({
        # enable_web_search = TRUE - the prompt instructs Claude to look up
        # the real weather forecast for the day/location before planning
        # (see generate_schedule_prompt's WEATHER RESEARCH step).
        result <- api_manager$call_claude(
          prompt = prompt,
          progress_callback = function(msg) { progress_msg(msg) },
          enable_web_search = TRUE
        )

        schedule_text <- bos_tz_set_header(overwrite_schedule_header(
          result$text, as.character(input$schedule_date), dt, country, city, input$trip_details
        ), input$time_zone)

        updateTextAreaInput(session, "schedule_text_edit", value = schedule_text)
        shinyjs::hide("loading_spinner")

        run_parse_preview(schedule_text, quiet = TRUE)

        truncation_note <- if (isTRUE(result$truncated)) {
          tagList(tags$br(), tags$span(style = "color: #f39c12;",
                                        "⚠️ Response truncated - increase Max Tokens and try again"))
        } else NULL

        output$status <- renderUI({
          tags$div(class = if (isTRUE(result$truncated)) "status-warning" else "status-success",
                   tags$i(class = if (isTRUE(result$truncated)) "fa fa-exclamation-triangle" else "fa fa-check-circle"),
                   " ✓ Schedule planned!", truncation_note)
        })

        showNotification("✓ Schedule planned successfully!", type = "message")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Planning Failed: ", e$message)
        })
        showNotification(paste("Error:", e$message), type = "error", duration = 15)
      })
    })

    observeEvent(input$reparse, {
      run_parse_preview(input$schedule_text_edit)
    })

    observeEvent(input$copy_to_bulk, {
      current_text <- input$schedule_text_edit
      if (nchar(trimws(current_text %||% "")) > 0) {
        api_manager$set_pending_bulk_text_schedule(current_text)
        nav_goto(session, "schedule_bulk_import")
        showNotification("✓ Schedule copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No schedule to copy. Generate first.", type = "warning")
      }
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$schedule_text_edit, suite = NULL, cut_text = NULL, handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      current_text <- input$schedule_text_edit
      if (nchar(trimws(current_text %||% "")) == 0) { showNotification("No schedule to upload. Generate first.", type = "warning"); return() }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and uploading...")
      })

      tryCatch({
        parsed_df <- parse_schedule_text(current_text, default_tz = input$time_zone)
        rows_uploaded <- api_manager$bq_insert_schedule(parsed_df)
        api_manager$trigger_state_update_schedule()
        gd <- as.character(parsed_df$schedule_date[1] %||% input$schedule_date)   # 1.4.69: optional goal link (the day plan = its date)
        gl_save("day_scheduler", gd, paste0("Day plan ", gd, " (", parsed_df$day_type[1] %||% "", ", ", parsed_df$city[1] %||% "", ")"), gd)

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Successfully uploaded %d rows!", rows_uploaded))
        })
        showNotification(sprintf("✓ Uploaded %d rows!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", e$message)
        })
        showNotification(paste("Error:", e$message), type = "error")
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$schedule_text_edit %||% "", collapse = "\n")
      list(title = "Schedule", text = .t, folders = save_text_folders(.t))
    }, drive = "hub")

    output$status <- renderUI({ tags$div() })
    output$preview_table <- DT::renderDataTable({})

    session$onSessionEnded(function() {})
  })
}
