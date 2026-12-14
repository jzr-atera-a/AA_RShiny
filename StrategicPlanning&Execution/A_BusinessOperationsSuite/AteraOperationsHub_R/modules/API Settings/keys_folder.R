# modules/API Settings/keys_folder.R
# Subtab: Keys Folder (API Settings) - same as the Android app's tab: where the app finds the keys it loads by itself at
# start-up (a BigQuery service-account .json, ap_claude_1_line.txt, ap_openai_1_line.txt, google_drive.json) and a button
# to read them again. The folder chosen here is saved in <home>/AteraHub/keys_folder.txt; the LAT_CRED_DIR environment
# variable, if set, still wins. Key files are only listed by name, never shown.

keys_folder_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Keys folder", status = "primary", solidHeader = TRUE, width = 12,
        p("Read automatically every time the app starts. Expected files: a BigQuery service-account ", tags$code(".json"), ", ",
          tags$code("ap_claude_1_line.txt"), ", ", tags$code("ap_openai_1_line.txt"), " and (optional) ", tags$code("google_drive.json"), "."),
        uiOutput(ns("current")),
        textInput(ns("dir"), "Folder:", value = cred_dir(), width = "100%", placeholder = "e.g. C:/111_SecA/_q_api"),
        actionButton(ns("save"), "Use this folder", icon = icon("folder-open"), class = "btn-success"),
        actionButton(ns("reload"), "Reload keys", icon = icon("rotate"), class = "btn-primary"),
        br(), br(),
        uiOutput(ns("files"))
      )
    ),
    fluidRow(
      box(title = "Save folder (all Save bars)", status = "primary", solidHeader = TRUE, width = 12,
        p("Every Save bar in the app saves here (\"Save to folder\"), set once. Like the Android app, the files go in folders that follow the menu and the data:"),
        tags$pre(style = "font-size:12px", paste0("<save folder>/Knowledge & Library/Book Summaries/<Genre>/<Topic>/<Book>/books_visualizations_<title>_<date_time>.pdf\n",
                                                   "<save folder>/Knowledge & Library/Comparison Tables/<Category>/<Topic>/<Table>/...\n",
                                                   "<save folder>/Cloud & Data/Costs & Savings/Costs/...   (the tab name when the item has no folders)")),
        uiOutput(ns("save_current")),
        textInput(ns("save_dir"), "Save folder:", value = std_save_folder(TRUE), width = "100%"),
        actionButton(ns("save_use"), "Use this folder", icon = icon("check"), class = "btn-success"),
        actionButton(ns("save_browse"), "Browse...", icon = icon("folder-open"), onclick = "bosChooseFolder();"),
        actionButton(ns("save_default"), "Back to the default", icon = icon("rotate-left")),
        actionButton(ns("save_open"), "Open the folder", icon = icon("up-right-from-square")))
    ),
    fluidRow(
      box(title = "Session log folder", status = "info", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
        p("Session log files (API Settings > Debug Console > Session Logs) are written to:"),
        tags$code(session_log_dir()))
    )
  )
}

keys_folder_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0)

    output$current <- renderUI({
      tick()
      env <- Sys.getenv("LAT_CRED_DIR", "")
      d <- cred_dir()
      p(tags$b("In use: "), if (nzchar(d)) tags$code(d) else tags$em("none (choose one below)"),
        if (nzchar(env)) tags$span(class = "text-muted", " - set by the LAT_CRED_DIR environment variable, which wins over the folder saved here"))
    })

    output$files <- renderUI({
      tick()
      d <- cred_dir()
      if (!nzchar(d)) return(p(class = "text-muted", "No folder chosen."))
      if (!dir.exists(d)) return(p(style = "color:#c62828;", "Folder not found: ", tags$code(d)))
      f <- list.files(d, pattern = "\\.(json|txt)$", ignore.case = TRUE)
      lc <- tryCatch(cred_local(d, api_manager$bq_project_id), error = function(e) list(notes = conditionMessage(e)))
      tagList(
        p(tags$b(sprintf("%d key file(s) found:", length(f)))),
        if (length(f)) tags$ul(lapply(f, tags$li)),
        if (length(lc$notes)) p(class = "text-muted", paste(lc$notes, collapse = " ")))
    })

    observeEvent(input$save, {
      d <- trimws(gsub("\\\\", "/", input$dir %||% ""))
      if (!nzchar(d) || !dir.exists(d)) { showNotification(paste("Folder not found:", d), type = "error"); return() }
      dir.create(dirname(cred_dir_file()), recursive = TRUE, showWarnings = FALSE)
      writeLines(d, cred_dir_file())
      cat("[Keys] keys folder set to", d, "\n")
      tick(tick() + 1)
      showNotification("Keys folder saved. Press 'Reload keys' to connect with the keys in it.", type = "message")
    })

    # ---- save folder (shared by every Save bar: <home>/AteraHub/save_folder.txt)
    save_tick <- reactiveVal(0)
    set_save <- function(d) {
      d <- normalizePath(trimws(gsub("\\\\", "/", d)), winslash = "/", mustWork = FALSE)
      if (!nzchar(d)) return(showNotification("Type a folder first.", type = "error"))
      ok <- dir.exists(d) || dir.create(d, recursive = TRUE, showWarnings = FALSE)
      if (!ok) return(showNotification(paste("The folder could not be made:", d), type = "error"))
      std_set_save_folder(d); updateTextInput(session, "save_dir", value = d)
      session$sendCustomMessage("bos-save-folder", list(path = d)); save_tick(save_tick() + 1)
      cat("[Save] save folder set to", d, "\n"); showNotification(paste("Every Save bar now saves in", d), type = "message")
    }
    observeEvent(input$save_use, set_save(input$save_dir))
    observeEvent(input$save_default, set_save(std_default_folder()))
    observeEvent(session$rootScope()$input$bos_save_dir, { save_tick(save_tick() + 1); updateTextInput(session, "save_dir", value = std_save_folder(TRUE)) }, ignoreInit = TRUE)
    observeEvent(input$save_open, {
      d <- std_save_folder(TRUE); dir.create(d, recursive = TRUE, showWarnings = FALSE)
      tryCatch(if (.Platform$OS.type == "windows") shell.exec(d) else utils::browseURL(d), error = function(e) showNotification(conditionMessage(e), type = "error"))
    })
    output$save_current <- renderUI({
      save_tick(); d <- std_save_folder(FALSE)
      tags$p(if (nzchar(d)) tagList("Now: ", tags$code(d)) else tagList("Now: the default ", tags$code(std_default_folder()), " (used until you choose another)"))
    })

    observeEvent(input$reload, {
      st <- tryCatch(cred_startup(api_manager), error = function(e) { cat("[Keys] reload failed:", conditionMessage(e), "\n"); NULL })
      b <- session$userData$bns
      if (!is.null(b$api)) tryCatch(BNS_ENV$app_cred_autoload(b$api), error = function(e) cat("[Knowledge Suite] key reload failed:", conditionMessage(e), "\n"))
      tick(tick() + 1)
      showNotification(if (is.null(st)) "Reload failed: see the Debug Console." else
        "Keys read again. Connections that were already working are kept; see the API CONNECTIONS lights.", type = if (is.null(st)) "error" else "message")
    })
  })
}
