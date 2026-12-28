# R/api_pages.R — Claude connection, BigQuery connection and saved-designs pages (group 8).

page_shell <- function(t, g, pills, tabs) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = pills, col = col, kicker = paste(g$title, "\u203A", t$short), icon_txt = t$icon),
    do.call(tabsetPanel, c(list(id = ns("sub"), type = "pills"), tabs, list(tabPanel("\U0001F4DA Read & Cite", value = "read", topic_read_ui(t, col))))))
}

# ---- Claude -------------------------------------------------------------------------------------------------
claude_page_ui <- function(t, g) { ns <- NS(t$id)
  page_shell(t, g, c("Messages API", "Key read in place, never stored", "Model choice", "Playground"), list(
    tabPanel("\U0001F511 Connection", value = "conn", fluidRow(
      column(6, af_card("Status", icon_txt = "\U0001F7E2", uiOutput(ns("status")), tags$div(class = "af-btns", actionButton(ns("reload"), "Look for a key again", class = "af-btn-ghost"), actionButton(ns("test"), "Test connection", class = "af-btn"))),
                af_card("Use a key for this session only", icon_txt = "\U0001F510", passwordInput(ns("key"), NULL, placeholder = "sk-ant-\u2026", width = "100%"), actionButton(ns("setkey"), "Use this key", class = "af-btn-ghost"),
                        tags$p(class = "af-muted", "A pasted key is kept in memory for this session only. It is never written to disk, logs or BigQuery."))),
      column(6, af_card("Where the app looks for a key", icon_txt = "\U0001F50E", tags$ol(class = "af-list",
                  tags$li(HTML("The <code>ANTHROPIC_API_KEY</code> environment variable.")), tags$li(HTML(sprintf("A file named <code>claude*.txt</code> or <code>anthropic*.txt</code> containing a key starting <code>sk-ant-</code>, in: %s.", paste0("<code>", key_dirs(), "</code>", collapse = ", ")))),
                  tags$li(HTML("A <code>claude*.json</code> / <code>anthropic*.json</code> file with an <code>api_key</code> field in the same folders.")), tags$li("A key pasted on this page."))),
                af_card("Model", icon_txt = "\U0001F9E0", selectInput(ns("model"), NULL, setNames(names(CLAUDE_MODELS), CLAUDE_MODELS), width = "100%"),
                        tags$p(class = "af-muted", "Used for lab reviews, exit-check feedback and the Design Studio default."))))),
    tabPanel("\U0001F4AC Playground", value = "play", fluidRow(column(5, af_card("Request", textAreaInput(ns("sys"), "System prompt", "You are a concise tutor for AI-agent engineering. Answer in plain English with one example.", rows = 3, width = "100%"),
                                                                                  textAreaInput(ns("prompt"), "Message", "Explain pass^k versus pass@k in three sentences.", rows = 5, width = "100%"),
                                                                                  sliderInput(ns("temp"), "Temperature", 0, 1, 0.3, step = 0.1), numericInput(ns("maxt"), "Max tokens", 800, min = 16, max = 8000), actionButton(ns("send"), "Send", class = "af-btn"))),
                                                         column(7, af_card("Response", uiOutput(ns("reply")))))),
    tabPanel("\U0001F4CA Usage", value = "use", uiOutput(ns("usage"))),
    tabPanel("\U0001F9ED How it works", value = "how", af_card("A Claude request from this app", flow_ui(CLAUDE_FLOW)),
             callout("The app calls the Messages API directly with <code>httr</code>. Requests carry your lab code or exit answer only when you press an <i>Ask Claude</i> button.", "info"))))
}
CLAUDE_FLOW <- flow("A Claude request from this app", c(app = "This app", api = "Anthropic API", back = "Back in the app"),
  nodes = list(N("btn", "You press Ask Claude", "lab review, exit check, Studio", "actor", "app", 1), N("key", "Key from env or file", "read in place", "guard", "app", 2), N("req", "HTTPS request", "model, system, messages", "process", "app", 3),
               N("msg", "/v1/messages", "", "external", "api", 2), N("model", "Claude model", "", "model", "api", 3),
               N("parse", "Parse reply", "text or strict JSON", "process", "back", 2), N("show", "Feedback shown", "and logged as an event", "data", "back", 3)),
  edges = list(E("btn", "req"), E("key", "req", "x-api-key header", "control"), E("req", "msg"), E("msg", "model"), E("model", "parse", "reply"), E("parse", "show")),
  steps = list(S("You ask for feedback", "Nothing is sent until you press a button.", c("btn", "req"), "btn>req"), S("The key is attached", "Read from the environment or your keys folder; never stored by the app.", c("key", "req"), "key>req"),
               S("The Messages API runs the model", "Model, system prompt and your message.", c("req", "msg", "model"), c("req>msg", "msg>model")), S("The reply is parsed and shown", "JSON replies are validated before use.", c("model", "parse", "show"), c("model>parse", "parse>show"))))

claude_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  tick <- reactiveVal(0); bump <- function() tick(tick() + 1); reply <- reactiveVal(NULL)
  observe({ updateSelectInput(session, "model", selected = .cl$model) })
  observeEvent(input$model, { .cl$model <- input$model; bump() }, ignoreInit = TRUE)
  observeEvent(input$reload, { claude_autoload(); bump(); showNotification(if (claude_has_key()) paste("Key found:", .cl$from) else "No key found.", type = if (claude_has_key()) "message" else "warning") })
  observeEvent(input$setkey, { k <- trimws(input$key %||% ""); if (!grepl("^sk-ant-", k)) return(showNotification("That does not look like an Anthropic key (sk-ant-\u2026).", type = "error"))
    claude_set_key(k); updateTextInput(session, "key", value = ""); bump(); showNotification("Key set for this session.", type = "message") })
  observeEvent(input$test, { r <- withProgress(message = "Testing Claude", claude_test()); bump(); showNotification(if (isTRUE(r$ok)) "Claude replied." else paste("Failed:", r$error), type = if (isTRUE(r$ok)) "message" else "error") })
  output$status <- renderUI({ tick(); kpi_row(kpi(if (claude_has_key()) "Key found" else "No key", if (claude_has_key()) .cl$from else "see the list on the right", if (claude_has_key()) PAL$ok else PAL$err),
                                              kpi(tools::toTitleCase(.cl$status), "connection", if (isTRUE(.cl$ok)) PAL$ok else PAL$warn), kpi(.cl$model, "model", GROUP_COL[["g8"]])) })
  observeEvent(input$send, { r <- withProgress(message = "Waiting for Claude", claude_call(input$prompt, system = input$sys, max_tokens = input$maxt, temperature = input$temp)); reply(r); bump() })
  output$reply <- renderUI({ r <- reply(); if (is.null(r)) return(tags$p(class = "af-muted", "Send a message to see the reply."))
    if (!isTRUE(r$ok)) return(callout(esc(r$error), "warn"))
    tagList(tags$div(class = "af-pre", r$text), tags$p(class = "af-muted", sprintf("%s \u00B7 %s input / %s output tokens \u00B7 stop: %s", r$model, r$usage$input_tokens %||% "?", r$usage$output_tokens %||% "?", r$stop_reason %||% ""))) })
  output$usage <- renderUI({ tick(); u <- .cl$usage; ev <- events(); ai <- ev[ev$kind %in% c("exit_ai", "lab_ai", "studio"), , drop = FALSE]
    tagList(kpi_row(kpi(u$calls, "calls this session", GROUP_COL[["g8"]]), kpi(format(u$input, big.mark = ","), "input tokens", SERIES[1]), kpi(format(u$output, big.mark = ","), "output tokens", SERIES[2]), kpi(nrow(ai), "AI events in your log", PAL$mute)),
            callout("Token counts come from the API's usage field. Check current prices on Anthropic's pricing page to turn them into cost.", "info")) })
})

# ---- BigQuery -----------------------------------------------------------------------------------------------
BQ_FLOW <- flow("How progress and designs reach BigQuery", c(app = "This app", local = "This computer", bq = "BigQuery"),
  nodes = list(N("ev", "Events and designs", "every quiz, lab, save", "data", "app", 1), N("mem", "In-memory tables", "", "store", "app", 2),
               N("rds", "data/aia_store.rds", "works offline", "store", "local", 1), N("queue", "Upload queue", "rows not yet synced", "process", "local", 2), N("key", "Service-account key", "read in place", "guard", "local", 3),
               N("tabs", "aia_events, aia_designs, aia_settings", "atera-2.business_strategy", "store", "bq", 2), N("user", "Your tables", "schema for the Studio", "external", "bq", 3)),
  edges = list(E("ev", "mem"), E("mem", "rds", "save", "event"), E("mem", "queue"), E("key", "queue", "auth", "control"), E("queue", "tabs", "append"), E("tabs", "mem", "merge on connect", "feedback"), E("user", "mem", "names only", "control")),
  steps = list(S("Everything is recorded", "Quizzes, labs, exit checks and designs become rows.", c("ev", "mem"), "ev>mem"), S("Saved locally first", "The app works offline; nothing is lost.", c("mem", "rds"), "mem>rds"),
               S("Queued for upload", "New rows wait in a queue with the key.", c("mem", "queue", "key"), c("mem>queue", "key>queue")), S("Appended to BigQuery", "Tables with the aia_ prefix are created if missing.", c("queue", "tabs"), "queue>tabs"),
               S("Merged on connect", "Other devices' rows come back into the app.", c("tabs", "mem"), "tabs>mem"), S("Schema for designs", "The Studio can read your table and column names, never rows.", c("user", "mem"), "user>mem")))

bq_page_ui <- function(t, g) { ns <- NS(t$id)
  page_shell(t, g, c("Service-account key", "Offline first", "Auto sync", "Schema explorer"), list(
    tabPanel("\U0001F50C Connection", value = "conn", fluidRow(
      column(6, af_card("Status", icon_txt = "\U0001F7E2", uiOutput(ns("status")), tags$div(class = "af-btns", actionButton(ns("connect"), "Connect", class = "af-btn"), actionButton(ns("sync"), "Sync now", class = "af-btn-ghost")))),
      column(6, af_card("Settings", icon_txt = "\u2699", textInput(ns("project"), "Project", .st$bq$project), textInput(ns("dataset"), "Dataset", .st$bq$dataset),
                        textInput(ns("keypath"), "Key file (blank = search the keys folders)", "", placeholder = "C:/111_SecA/_q_api/service_account.json"),
                        tags$p(class = "af-muted", HTML(sprintf("Searched: <code>AIA_BQ_KEY_FILE</code>, <code>GOOGLE_APPLICATION_CREDENTIALS</code>, then service-account JSON files in %s. Tables use the prefix <code>%s</code>.", paste0("<code>", key_dirs(), "</code>", collapse = ", "), .st$bq$prefix))))))),
    tabPanel("\U0001F5C2 Tables", value = "tabs", fluidRow(column(4, af_card("Tables in the dataset", textInput(ns("ds2"), "Dataset", .st$bq$dataset), actionButton(ns("list"), "List tables", class = "af-btn-ghost"), uiOutput(ns("tablist")))),
                                                           column(8, af_card("Schema", uiOutput(ns("schema")))))),
    tabPanel("\U0001F4DC Sync log", value = "log", af_card("Recent store activity", uiOutput(ns("log")))),
    tabPanel("\U0001F9ED Data model", value = "model", af_card("Data flow", flow_ui(BQ_FLOW)),
             af_card("Table schemas", html_table(do.call(rbind, lapply(names(ST_SCHEMA), function(k) data.frame(Table = paste0(.st$bq$prefix, k), Columns = paste(sprintf("%s <span class='af-muted'>%s</span>", names(ST_SCHEMA[[k]]), ST_SCHEMA[[k]]), collapse = ", "), stringsAsFactors = FALSE))))))))
}

bq_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  ns <- session$ns; tabs <- reactiveVal(character(0))
  observeEvent(input$connect, { k <- trimws(input$keypath %||% ""); ok <- withProgress(message = "Connecting to BigQuery", bq_connect(if (nzchar(k)) k else NULL, input$project, input$dataset))
    showNotification(if (ok) "Connected to BigQuery." else paste("Not connected:", .st$bq$last_error), type = if (ok) "message" else "error") })
  observeEvent(input$sync, { bq_flush(); showNotification(sprintf("%d row(s) still waiting.", pending_count()), type = "message") })
  output$status <- renderUI({ STORE_TICK(); b <- .st$bq
    tagList(kpi_row(kpi(if (b$connected) "Connected" else "Offline", b$status, if (b$connected) PAL$ok else PAL$warn), kpi(pending_count(), "rows waiting", if (pending_count()) PAL$warn else PAL$ok),
                    kpi(nrow(events()), "events stored", GROUP_COL[["g8"]]), kpi(nrow(designs()), "designs stored", GROUP_COL[["g8"]])),
            tags$p(class = "af-muted", sprintf("%s.%s \u00B7 %s \u00B7 last sync %s", b$project, b$dataset, if (nzchar(b$email %||% "")) b$email else "no account", if (inherits(b$last_sync, "POSIXct")) format(b$last_sync, "%H:%M:%S") else "never")),
            if (nzchar(b$last_error %||% "")) callout(esc(b$last_error), "warn"), if (!bq_available()) callout("The <code>bigrquery</code> package is not installed. Run <code>install.packages('bigrquery')</code>; the app keeps working offline meanwhile.", "tip")) })
  observeEvent(input$list, { tabs(bq_list_tables(input$ds2)); if (!length(tabs())) showNotification("No tables (or not connected).", type = "warning") })
  output$tablist <- renderUI({ tb <- tabs(); if (!length(tb)) return(tags$p(class = "af-muted", "Connect, then list tables.")); radioButtons(ns("pick"), NULL, tb) })
  output$schema <- renderUI({ req(input$pick); s <- bq_table_schema(input$ds2, input$pick); if (!length(s)) return(callout("Could not read the schema.", "warn"))
    html_table(data.frame(Column = sub(" .*$", "", s), Type = sub("^.* ", "", s), stringsAsFactors = FALSE)) })
  output$log <- renderUI({ STORE_TICK(); l <- rev(.st$log %||% character(0)); if (!length(l)) return(tags$p(class = "af-muted", "No activity yet.")); tags$pre(class = "af-pre", paste(l, collapse = "\n")) })
})

# ---- Saved designs ------------------------------------------------------------------------------------------
saved_page_ui <- function(t, g) { ns <- NS(t$id)
  page_shell(t, g, c("Every saved design", "Reload and present", "Export JSON"), list(
    tabPanel("\U0001F5BC Gallery", value = "gal", uiOutput(ns("gallery"))),
    tabPanel("\U0001F9ED Viewer", value = "view", uiOutput(ns("pickui")), uiOutput(ns("view"))),
    tabPanel("\U0001F4E4 Export", value = "exp", af_card("Download", downloadButton(ns("all"), "All designs (JSON)", class = "af-btn"), downloadButton(ns("csv"), "Index (CSV)", class = "af-btn-ghost")))))
}

saved_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  ns <- session$ns
  output$gallery <- renderUI({ d <- designs(); if (!nrow(d)) return(callout("No saved designs yet. Create one in the Design Studio.", "info")); d <- d[rev(seq_len(nrow(d))), ]
    tags$div(class = "af-topic-cards", lapply(seq_len(nrow(d)), function(i) tags$div(class = "af-tcard", onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns("open"), d$id[i]),
      tags$div(class = "af-tcard-i", if (identical(d$source[i], "claude")) "\u2728" else "\U0001F9F1"),
      tags$div(class = "af-tcard-b", tags$div(class = "af-tcard-t", d$title[i]), tags$div(class = "af-tcard-s", sprintf("%s \u00B7 %s", d$industry[i], TEMPLATES[[d$template[i]]]$title %||% d$template[i])),
               tags$div(class = "af-tcard-m", badge(d$ts[i], PAL$mute), badge(if (identical(d$source[i], "claude")) d$model[i] else "template", GROUP_COL[["g8"]])))))) })
  observeEvent(input$open, { updateSelectInput(session, "pick", selected = input$open); updateTabsetPanel(session, "sub", selected = "view") })
  output$pickui <- renderUI({ d <- designs(); if (!nrow(d)) return(NULL); selectInput(ns("pick"), "Design", setNames(rev(d$id), rev(paste(d$ts, "\u00B7", d$title))), width = "100%") })
  output$view <- renderUI({ d <- designs(); req(nrow(d), input$pick); r <- d[d$id == input$pick, ][1, ]; req(!is.na(r$id))
    spec <- jsonlite::fromJSON(r$spec_json, simplifyVector = FALSE); nar <- tryCatch(jsonlite::fromJSON(r$narrative_json, simplifyVector = FALSE), error = function(e) list())
    tagList(af_card(r$title, icon_txt = "\U0001F9ED", flow_ui(spec)), narrative_ui(nar)) })
  output$all <- downloadHandler(filename = function() sprintf("agentforge_designs_%s.json", Sys.Date()), content = function(f) { d <- designs()
    writeLines(jsonlite::toJSON(lapply(seq_len(nrow(d)), function(i) list(id = d$id[i], ts = d$ts[i], title = d$title[i], problem = d$problem[i], template = d$template[i], source = d$source[i], model = d$model[i],
      spec = jsonlite::fromJSON(d$spec_json[i], simplifyVector = FALSE), narrative = tryCatch(jsonlite::fromJSON(d$narrative_json[i], simplifyVector = FALSE), error = function(e) NULL))), auto_unbox = TRUE, pretty = TRUE), f) })
  output$csv <- downloadHandler(filename = function() sprintf("agentforge_designs_%s.csv", Sys.Date()), content = function(f) utils::write.csv(designs()[, c("id", "ts", "title", "problem", "industry", "template", "source", "model")], f, row.names = FALSE))
})
