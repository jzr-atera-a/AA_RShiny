# modules/API Settings/debug_console.R
# Subtab: Debug Console (API Settings group) - ported from DaysPlanningFundingTravel
# (modules/API Configuration/debug_console/ui.R + server.R). Reads the stdout
# capture set up at the top of global.R.
# Live mirror of the R console (every cat()/print() line) in a copy-friendly
# textarea - built for selecting/copying long log output from a phone
# browser, where that's normally painful. See global.R for the sink()
# capture setup this reads from (get_debug_log_lines()/clear_debug_log()).

debug_console_ui <- function(id) {
  ns <- NS(id)
  textarea_id <- ns("debugLogTextarea")
  copy_js <- sprintf(
    "var el=document.getElementById('%s'); el.focus(); el.select(); el.setSelectionRange(0,999999); if(navigator.clipboard){navigator.clipboard.writeText(el.value);} else {document.execCommand('copy');}",
    textarea_id
  )

  tagList(
    fluidRow(
      box(title = "Debug Console", status = "primary", solidHeader = TRUE, width = 12,

        p("Live mirror of the R console: everything this app writes lands here, so it can be copied from a phone ",
          "browser. That means the key loading and API sign-ins (Titan, OpenAI, Slack, BigQuery, Claude), the ",
          "calendar, the table checks, and R's own messages, warnings and errors - those are marked ",
          tags$code("[stderr]"), " and arrive within about two seconds. What the packages said while they were ",
          "loading is marked ", tags$code("[Packages]"), ". Search for ", tags$code("ERROR"), " or ",
          tags$code("WARNING"), " to find a problem quickly."),
        p(tags$small("Titan, OpenAI and Slack connect the first time their tab group is opened, not when the app ",
                     "starts, so their lines appear then. The sidebar's API CONNECTIONS box shows where each one is up to.")),

        fluidRow(
          column(3, checkboxInput(ns("paused"), "Pause (freeze for copying)", value = FALSE)),
          column(3, actionButton(ns("clearLog"), "Clear Log", icon = icon("trash"), class = "btn-warning", width = "100%")),
          column(3, actionButton(ns("refreshNow"), "Refresh Now", icon = icon("rotate"), width = "100%")),
          column(3,
            tags$button(type = "button", class = "btn btn-primary", style = "width:100%;", onclick = copy_js,
                         icon("copy"), " Copy All")
          )
        ),

        uiOutput(ns("logMeta")),
        uiOutput(ns("logBox")),
        text_save_ui(ns("save_log"), "Save the log")
      )
    )
  )
}

# Note: takes api_manager like every other module's _server() function for
# a consistent call signature (see global.R's create_server()), but doesn't
# use it - this module reads the global get_debug_log_lines()/
# clear_debug_log() functions directly instead, since the log buffer isn't
# suite-specific.

debug_console_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    text_save_server("save_log", tab_id = id, spec = function() list(title = "Debug console log", text = paste0("```\n", paste(get_debug_log_lines(), collapse = "\n"), "\n```")))

    displayed_text <- reactiveVal("")
    last_updated   <- reactiveVal(NULL)
    line_count     <- reactiveVal(0)

    # Polls the shared buffer periodically; skips updating the displayed
    # value while paused, so the user can select/copy without text shifting.
    poll <- reactivePoll(
      1500, session,
      checkFunc = function() length(get_debug_log_lines()),
      valueFunc = function() get_debug_log_lines()
    )

    observe({
      lines <- poll()
      if (isTRUE(input$paused)) return()
      displayed_text(paste(lines, collapse = "\n"))
      line_count(length(lines))
      last_updated(format(Sys.time(), "%H:%M:%S"))
    })

    observeEvent(input$refreshNow, {
      lines <- get_debug_log_lines()
      displayed_text(paste(lines, collapse = "\n"))
      line_count(length(lines))
      last_updated(format(Sys.time(), "%H:%M:%S"))
    })

    observeEvent(input$clearLog, {
      clear_debug_log()
      displayed_text("")
      line_count(0)
      last_updated(format(Sys.time(), "%H:%M:%S"))
    })

    output$logMeta <- renderUI({
      tags$p(sprintf("%d line(s) captured \u00b7 last updated %s%s",
                      line_count(), last_updated() %||% "\u2014",
                      if (isTRUE(input$paused)) " \u00b7 PAUSED" else ""))
    })

    output$logBox <- renderUI({
      ns <- session$ns
      tags$textarea(
        id = ns("debugLogTextarea"), readonly = "readonly",
        style = "width:100%; height:520px; font-family:monospace; font-size:11.5px; line-height:1.5; background:#0b1e26; color:#c9f7f1; border:1px solid #002C3C; border-radius:8px; padding:12px; white-space:pre; overflow:auto;",
        displayed_text()
      )
    })

    session$onSessionEnded(function() {})
  })
}
