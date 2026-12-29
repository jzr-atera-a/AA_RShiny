# modules/Exercise Tracker/generate_workout.R
# ---- module ----------------------------------------------
# id:           generate_workout
# name:         Generate Workout
# icon:         dumbbell
# description:  AI-generated workout plan
# packages:     shiny, shinydashboard, httr, curl, jsonlite, shinyjs, DT
# api_required: claude
# -----------------------------------------------------------

# ---- UI ----
generate_workout_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Session Information",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        fluidRow(
          column(6,
                 dateInput(ns("workout_date"), "Date:", value = Sys.Date()),
                 session_type_dropdown_ui(ns),
                 bos_tz_dropdown_ui(ns),
                 selectInput(ns("fitness_level"), "Fitness Level:",
                             choices = c("Beginner", "Intermediate", "Advanced"), selected = "Intermediate"),
                 numericInput(ns("duration_minutes"), "Target Duration (minutes, optional):",
                              value = NA, min = 10, max = 240, step = 5)
          ),
          column(6,
                 textAreaInput(ns("session_notes"), "Additional Notes / Goals:", height = "170px",
                               placeholder = paste(
                                 "e.g., Focus on upper body,",
                                 "recovering from a minor knee issue,",
                                 "training for a 10k race",
                                 sep = "\n"))
          )
        ),

        goal_link_ui(ns, "this workout"),   # 1.4.69: optional

        hr(),

        fluidRow(
          column(3, actionButton(ns("generate"), "Plan Workout", icon = icon("dumbbell"),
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
        title = "Generated Workout Plan",
        status = "success",
        solidHeader = TRUE,
        width = 12,

        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"),
            h4("Planning workout... This may take 30-60 seconds.")),

        h5("Review & Edit (re-parse after any manual fix):"),
        textAreaInput(ns("workout_text_edit"), NULL, height = "350px",
                      placeholder = "Generated workout plan will appear here - editable before upload."),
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
generate_workout_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    parsed_preview <- reactiveVal(NULL)
    session_type_react <- setup_session_type_cascade(input, output, session, api_manager)
    gl_save <- goal_link_server(input, session, api_manager, function() input$workout_date)   # 1.4.69

    run_parse_preview <- function(text, quiet = FALSE) {
      if (trimws(text) == "") {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        return(invisible(NULL))
      }
      tryCatch({
        df <- parse_exercise_text(text, default_tz = input$time_zone)
        parsed_preview(df)
        output$preview_table <- DT::renderDataTable({
          DT::datatable(df, options = list(pageLength = 10, scrollX = TRUE), rownames = FALSE)
        })

        warnings <- c()
        if (!"Summary" %in% df$row_type) warnings <- c(warnings, "No Summary row found - the session total/insights row is missing.")
        if (!"Exercise" %in% df$row_type) warnings <- c(warnings, "No Exercise row found - is this really a full session?")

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

      st <- session_type_react()
      if (nchar(st) == 0) { showNotification("Please select or enter a Session Type!", type = "error"); return() }

      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "workout_text_edit", value = "")

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg())
      })

      prompt <- tryCatch({
        bos_tz_wrap_prompt(generate_workout_prompt(
          as.character(input$workout_date), st,
          input$session_notes, input$fitness_level, input$duration_minutes
        ), input$time_zone, input$workout_date)
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Failed to build prompt: ", e$message)
        })
        NULL
      })
      if (is.null(prompt)) return()

      tryCatch({
        result <- api_manager$call_claude(
          prompt = prompt,
          progress_callback = function(msg) { progress_msg(msg) }
        )

        workout_text <- bos_tz_set_header(overwrite_workout_header(
          result$text, as.character(input$workout_date), st, input$session_notes
        ), input$time_zone)

        updateTextAreaInput(session, "workout_text_edit", value = workout_text)
        shinyjs::hide("loading_spinner")

        run_parse_preview(workout_text, quiet = TRUE)

        truncation_note <- if (isTRUE(result$truncated)) {
          tagList(tags$br(), tags$span(style = "color: #f39c12;",
                                        "⚠️ Response truncated - increase Max Tokens and try again"))
        } else NULL

        output$status <- renderUI({
          tags$div(class = if (isTRUE(result$truncated)) "status-warning" else "status-success",
                   tags$i(class = if (isTRUE(result$truncated)) "fa fa-exclamation-triangle" else "fa fa-check-circle"),
                   " ✓ Workout planned!", truncation_note)
        })

        showNotification("✓ Workout plan generated successfully!", type = "message")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Planning Failed: ", e$message)
        })
        showNotification(paste("Error:", e$message), type = "error", duration = 15)
      })
    })

    observeEvent(input$reparse, {
      run_parse_preview(input$workout_text_edit)
    })

    observeEvent(input$copy_to_bulk, {
      current_text <- input$workout_text_edit
      if (nchar(trimws(current_text %||% "")) > 0) {
        api_manager$set_pending_bulk_text_exercise(current_text)
        nav_goto(session, "exercise_bulk_import")
        showNotification("✓ Workout copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No workout to copy. Generate first.", type = "warning")
      }
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$workout_text_edit, suite = NULL, cut_text = NULL, handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      current_text <- input$workout_text_edit
      if (nchar(trimws(current_text %||% "")) == 0) { showNotification("No workout to upload. Generate first.", type = "warning"); return() }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and uploading...")
      })

      tryCatch({
        parsed_df <- parse_exercise_text(current_text, default_tz = input$time_zone)
        rows_uploaded <- api_manager$bq_insert_exercise(parsed_df)
        api_manager$trigger_state_update_exercise()
        wd <- as.character(parsed_df$workout_date[1] %||% input$workout_date); wst <- as.character(parsed_df$session_type[1] %||% "")   # 1.4.69: optional goal link
        gl_save("exercise_log", paste(wd, wst, sep = "|"), paste0("Workout ", wd, " (", wst, ")"), wd)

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
      .t <- paste(input$workout_text_edit %||% "", collapse = "\n")
      list(title = "Workout plan", text = .t, folders = save_text_folders(.t))
    }, drive = "hub")

    output$status <- renderUI({ tags$div() })
    output$preview_table <- DT::renderDataTable({})

    session$onSessionEnded(function() {})
  })
}
