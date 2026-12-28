# modules/Home/app_diagram_recommender.R
# Start Here > Diagram Recommender: asks Claude which of all the app's visualisations best fit a task and returns the
# top n (slider 1-10, default 3), each with why it fits, a suggested title and a ready brief. "Open with this brief"
# goes to that tab's Generate tab and fills the form; "Generate all" fills each tab and presses its Generate button.
# The catalogue is built from the app's own type registries, so it always matches what the app can draw.

# ---- catalogue -------------------------------------------------------------------------------------------------
hub_reco_catalog <- function() {
  B <- if (exists("BNS_ENV")) BNS_ENV else globalenv()
  get0b <- function(n) get0(n, envir = B, inherits = TRUE)
  rows <- list()
  add <- function(id, label, path, module, desc, presets = list(), text_input = NULL, group = "") rows[[length(rows) + 1]] <<-
    list(id = id, label = label, path = path, module = module, desc = desc, presets = presets, text_input = text_input, group = group)
  L <- get0b("DIAGRAM_TYPE_LABELS"); G <- get0b("DIAGRAM_TYPES_BY_GROUP"); GL <- get0b("DIAGRAM_GROUP_LABELS"); D <- get0b("DIAGRAM_TYPE_SHORT_DESC")
  for (g in names(G)) for (t in G[[g]]) add(paste0("strategy:", t), L[[t]], paste("Strategy & Analysis > Strategic Analysis > Generate >", GL[[g]]), "generate_diagram",
                                            D[[t]] %||% "", list(diagram_group_select = g, diagram_type_select = t), "user_request", "Strategy & Analysis")
  L <- get0b("SIXSIGMA_TYPE_LABELS"); G <- get0b("SIXSIGMA_TYPES_BY_GROUP"); GL <- get0b("SIXSIGMA_GROUP_LABELS"); D <- get0b("SIXSIGMA_TYPE_SHORT_DESC")
  for (g in names(G)) for (t in G[[g]]) add(paste0("sixsigma:", t), L[[t]], paste("Strategy & Analysis > Six Sigma > Generate >", GL[[g]]), "generate_sixsigma",
                                            D[[t]] %||% "", list(diagram_group_select = g, diagram_type_select = t), "user_request", "Strategy & Analysis")
  TD <- get0b("TD_CATALOG")
  fam <- list(ml_genai = c("techdesign_ml", "Architectures & Patterns > Select, Generate and Visualise > Machine Learning / GenAI Architectures"),   # 1.4.47 tab names
              data_processing = c("techdesign_data", "Architectures & Patterns > Select, Generate and Visualise > Data Processing Architectures"),
              software_patterns = c("techdesign_patterns", "Architectures & Patterns > Select, Generate and Visualise > Software Design Patterns"), algorithms = c("techdesign_algorithm", "Algorithms > Select, Generate and Visualise"))
  SOC <- get0b("SOC_SPECS"); soc_tab <- c(I = "techdesign_soc_influence", R = "techdesign_soc_romantic", B = "techdesign_soc_business", V = "techdesign_soc_investors", C = "techdesign_soc_collab")
  soc_lab <- c(I = "Influencing", R = "Romantic", B = "Business", V = "Investors", C = "Collaboration")
  for (sp in SOC %||% list()) { a <- sp$aud[1] %||% "I"
    add(paste0("td:social:", sp$id), sp$label, paste("Technical Designs > Social Dynamics > Select, Generate and Visualise >", soc_lab[[a]]), soc_tab[[a]], paste(sp$summary %||% "", "Use when:", sp$when %||% ""), list(algo = sp$id), NULL, "Technical Designs") }
  for (f in names(fam)) for (k in names(TD[[f]] %||% list())) add(paste0("td:", f, ":", k), TD[[f]][[k]]$label, paste("Technical Designs >", fam[[f]][2]), fam[[f]][1],
      sub("\n.*", "", sub("^\\s*DESIGN = ", "", TD[[f]][[k]]$guidance %||% "")), list(design_type = k), "context", "Technical Designs")
  kn <- list(c("Book summary with chapter cards and numbers", "generate_summary", "Knowledge & Library > Book Summaries > Generate", "Summarise a book chapter by chapter with formulas, numbers and references."),
             c("Comparison table", "generate_table", "Knowledge & Library > Comparison Tables > Generate", "Compare several items on the same criteria in one table."),
             c("Mind map", "generate_mindmap", "Knowledge & Library > Mind Maps > Generate", "Branch a topic into ideas and sub-ideas with cross-links."),
             c("Knowledge graph", "generate_kg", "Knowledge & Library > Knowledge Graphs > Generate", "Entities and typed relationships for a body of knowledge."),
             c("Sankey flow", "generate_sankey", "Knowledge & Library > Sankey Flows > Generate", "Quantities flowing between stages, sources and uses."),
             c("Business Model Canvas (canvas tab)", "canvas_generate", "Strategy & Analysis > Strategy Canvases > Generate", "The nine blocks of a business model, editable as a canvas."),
             c("Disciplined Entrepreneurship Canvas", "canvas_generate", "Strategy & Analysis > Strategy Canvases > Generate", "Ten sections of the Disciplined Entrepreneurship method."),
             c("Disciplined Entrepreneurship 24-step roadmap", "canvas_generate", "Strategy & Analysis > Strategy Canvases > Generate", "The 24 steps with status and gates."),
             c("Infographic", "techdesign_infographic", "Technical Designs > Studios > Infographic", "A one-page infographic with several section types and verified sources."),
             c("Market matrix", "techdesign_matrix", "Technical Designs > Studios > Market Matrix", "Players compared on scored criteria with evidence."),
             c("Funding application diagram", "claude_diagrams", "Funding & Projects > Application: Diagrams > Claude Diagrams", "A diagram for a funding application (work plan, logic model, Gantt, risk)."))
  for (k in kn) add(paste0("kn:", k[2], if (k[2] == "canvas_generate") paste0(":", gsub("\\W", "", k[1])) else ""), k[1], k[3], k[2], k[4], list(), NULL, strsplit(k[3], " > ")[[1]][1])
  rows
}
hub_reco_catalog_text <- function(cat, groups) {
  keep <- Filter(function(r) r$group %in% groups, cat)
  paste(vapply(keep, function(r) sprintf("%s | %s | %s | %s", r$id, r$label, r$path, substr(gsub("\\s+", " ", r$desc), 1, 160)), ""), collapse = "\n")
}
hub_reco_prompt <- function(task, audience, n, cat_text) paste0(
  "You are choosing visualisations for a task from a fixed catalogue of what the Atera Hub app can draw.\n\nTASK: ", task,
  if (nzchar(audience)) paste0("\nAUDIENCE AND USE: ", audience) else "",
  "\n\nCATALOGUE (id | name | where it is | what it shows):\n", cat_text,
  "\n\nReturn ONLY a JSON object, no prose, no code fences:\n{\"items\":[{\"id\":\"<catalogue id, exactly as listed>\",\"rank\":1,\"fit\":<0-100>,",
  "\"why\":\"<two sentences on why it fits this task>\",\"shows\":\"<what it would show for this task>\",\"title\":\"<suggested diagram title>\",",
  "\"brief\":\"<a complete, paste-ready request for that tab, 2-5 sentences, specific to the task, naming counts where useful>\",\"caveat\":\"<one limitation>\"}],",
  "\"complement\":\"<one sentence on how the diagrams complement each other>\"}\n",
  "Rules: exactly ", n, " items; no repeated ids; ids only from the catalogue; ranks 1..", n, " in order with fit scores not increasing; ",
  "prefer diagrams that each add a different view of the task.")
hub_reco_parse <- function(txt, cat, n) {
  j <- sub("^[^{]*", "", sub("[^}]*$", "", gsub("```(json)?", "", txt)))
  x <- tryCatch(jsonlite::fromJSON(j, simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(x) || is.null(x$items)) return(list(ok = FALSE, problems = "The reply was not valid JSON with an items list.", items = list()))
  ids <- vapply(cat, `[[`, "", "id"); it <- x$items; P <- character(0)
  bad <- vapply(it, function(i) !(as.character(i$id %||% "") %in% ids), TRUE)
  if (any(bad)) P <- c(P, sprintf("Unknown catalogue id(s): %s", paste(vapply(it[bad], function(i) as.character(i$id %||% "?"), ""), collapse = ", ")))
  it <- it[!bad]; dup <- duplicated(vapply(it, function(i) i$id, "")); if (any(dup)) { P <- c(P, "Repeated ids."); it <- it[!dup] }
  if (length(it) != n) P <- c(P, sprintf("%d items instead of %d.", length(it), n))
  fit <- vapply(it, function(i) as.numeric(i$fit %||% NA), 0); if (length(fit) > 1 && any(diff(fit) > 0, na.rm = TRUE)) { it <- it[order(-fit)] }
  for (k in seq_along(it)) it[[k]]$rank <- k
  list(ok = !length(P), problems = P, items = utils::head(it, n), complement = x$complement %||% "")
}

# ---- UI ---------------------------------------------------------------------------------------------------------
app_diagram_recommender_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  hub_std(
    hub_box(ns("box_setup"), "Recommender setup", open = TRUE, sum = c(ns("n"), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 Where to look and how many", hub_grid(cols = 4,
        hub_cell(span = 2, checkboxGroupInput(ns("groups"), "Main groups to include:", inline = TRUE,
                                              choices = c("Knowledge & Library", "Strategy & Analysis", "Technical Designs", "Funding & Projects"),
                                              selected = c("Knowledge & Library", "Strategy & Analysis", "Technical Designs", "Funding & Projects"))),
        sliderInput(ns("n"), "Number of diagrams", min = 1, max = 10, value = 3, step = 1, width = "100%"),
        hub_note("The LaTeX and source options below are passed on to every recommended diagram."))),
      hub_row("2 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), "Diagram Recommender: which visualisations fit my task?", open = TRUE,
      hub_info("Describe the task. Claude ranks every visualisation the app can draw (Strategy, Six Sigma, Technical Designs, Knowledge, Funding) and returns the best few, each with a ready brief that opens in its Generate tab."),
      textAreaInput(ns("task"), "Task description: *", height = "110px", width = "100%",
                    placeholder = "e.g. Explain how psychological biases cause trading losses and what rules reduce them, for a university essay"),
      textInput(ns("audience"), "Audience and use (optional):", placeholder = "e.g. essay, slides, client report, LinkedIn post", width = "100%"),
      hub_btns(
        actionButton(ns("go"), "Recommend diagrams", icon = icon("magic"), class = "btn-primary btn-lg"),
        actionButton(ns("gen_all"), "Generate all", icon = icon("layer-group"), class = "btn-success btn-lg")),
      uiOutput(ns("status"))),
    hub_box(ns("box_visual"), "Recommendations", open = TRUE,
      uiOutput(ns("cards")),
      hub_sub("Save this recommendation", open = FALSE, icon_name = "file-lines", text_save_ui(ns("save_reco"), "Save recommendation"))))
}

# ---- Server -----------------------------------------------------------------------------------------------------
app_diagram_recommender_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    res <- reactiveVal(NULL); cat_rv <- reactiveVal(NULL)
    root <- tryCatch(session$rootScope(), error = function(e) session)
    prefill <- function(it, click = FALSE, delay = 0) {
      r <- Find(function(x) x$id == it$id, cat_rv()); if (is.null(r)) return(invisible())
      nav_goto(session, r$module)
      msgs <- list()
      for (k in names(r$presets)) msgs[[length(msgs) + 1]] <- list(id = paste0(r$module, "-", k), value = r$presets[[k]], delay = delay + 400 * length(msgs))
      if (!is.null(r$text_input)) msgs[[length(msgs) + 1]] <- list(id = paste0(r$module, "-", r$text_input), value = it$brief %||% "", delay = delay + 900)
      if (nzchar(it$title %||% "")) msgs[[length(msgs) + 1]] <- list(id = paste0(r$module, "-title_hint"), value = it$title, delay = delay + 950)
      if (click) msgs[[length(msgs) + 1]] <- list(id = paste0(r$module, "-generate"), click = TRUE, delay = delay + 1600)
      root$sendCustomMessage("hub-prefill", msgs)
    }
    observeEvent(input$go, {
      task <- trimws(input$task %||% ""); if (!nzchar(task)) { output$status <- renderUI(div(class = "status-warning", "Describe the task first.")); return() }
      if (!length(input$groups)) { output$status <- renderUI(div(class = "status-warning", "Tick at least one main group.")); return() }
      cat <- hub_reco_catalog(); cat_rv(cat); n <- as.integer(input$n)
      prompt <- hub_reco_prompt(task, trimws(input$audience %||% ""), n, hub_reco_catalog_text(cat, input$groups))
      withProgress(message = "Asking Claude for the best diagrams...", value = 0.2, {
        r <- tryCatch(api_manager$call_claude(prompt = prompt, max_tokens = 6000, hub = FALSE), error = function(e) list(text = "", error = conditionMessage(e)))
        out <- hub_reco_parse(r$text %||% "", cat, n)
        if (FALSE && !out$ok) {   # 1.4.53: no repair call (one call per action)
          incProgress(0.4, message = "Checking and repairing the answer...")
          r2 <- tryCatch(api_manager$call_claude(prompt = paste0(prompt, "\n\nYOUR PREVIOUS ANSWER HAD THESE PROBLEMS: ", paste(out$problems, collapse = "; "),
                                                                  "\nPrevious answer:\n", r$text %||% "", "\nReturn the corrected JSON only."), max_tokens = 6000, hub = FALSE), error = function(e) list(text = ""))
          o2 <- hub_reco_parse(r2$text %||% "", cat, n); if (o2$ok || length(o2$items) > length(out$items)) out <- o2
        }
      })
      res(c(out, list(task = task, n = n)))
      output$status <- renderUI(if (out$ok) div(class = "status-success", icon("check-circle"), sprintf(" %d diagram(s) recommended.", length(out$items)))
                                else div(class = "status-warning", "Shown with problems: ", paste(out$problems, collapse = "; ")))
    })
    output$cards <- renderUI({
      r <- res(); if (is.null(r)) return(p(class = "text-muted", "No recommendation yet."))
      cat <- cat_rv()
      tagList(lapply(seq_along(r$items), function(k) { it <- r$items[[k]]; c0 <- Find(function(x) x$id == it$id, cat); fit <- as.numeric(it$fit %||% 0)
        below <- !is.null(c0) && exists("HUB_TRACK_STATUS") && identical(HUB_TRACK_STATUS[[it$id]], "improving")
        div(style = sprintf("border:1px solid %s;border-left:5px solid %s;border-radius:10px;padding:12px 14px;margin-bottom:10px;background:#fff", HUB_LINE, HUB_HINT[["accent_teal"]]),
          div(style = "display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap",
            div(tags$span(style = sprintf("background:%s;color:#fff;border-radius:12px;padding:2px 10px;font-weight:700;margin-right:8px", HUB_INK), paste0("#", k)),
                tags$b(style = sprintf("font-size:16px;color:%s", HUB_INK), if (!is.null(c0$label)) hub_q_label(sub(".*:", "", it$id), c0$label) else it$id), tags$div(style = "font-size:12px;color:#4A5A63;margin-top:2px", c0$path %||% "")),
            div(style = "min-width:180px", tags$div(style = "font-size:12px;color:#4A5A63", sprintf("Fit %s / 100", format(fit))),
                tags$div(style = sprintf("height:8px;background:%s;border-radius:4px", HUB_LINE), tags$div(style = sprintf("height:8px;width:%s%%;background:%s;border-radius:4px", max(0, min(100, fit)), hub_heat(fit / 10)))))),
          if (below) div(class = "status-warning", style = "margin-top:6px", "Being improved: this diagram type is still below 4 and 4."),
          tags$p(style = "margin:8px 0 4px", tags$b("Why: "), it$why %||% ""), tags$p(style = "margin:0 0 4px", tags$b("Shows: "), it$shows %||% ""),
          tags$p(style = "margin:0 0 4px", tags$b("Suggested title: "), it$title %||% ""),
          tags$div(style = sprintf("background:%s;border-radius:8px;padding:8px 10px;font-size:13px;margin:6px 0", HUB_PANEL), tags$b("Brief: "), it$brief %||% ""),
          tags$p(style = "font-size:12px;color:#4A5A63;margin:0 0 6px", tags$b("Caveat: "), it$caveat %||% ""),
          actionButton(session$ns(paste0("open_", k)), "Open with this brief", icon = icon("arrow-right"), class = "btn-primary btn-sm"))
      }), if (nzchar(r$complement %||% "")) p(style = "margin-top:8px", tags$b("How they fit together: "), r$complement))
    })
    lapply(1:10, function(k) observeEvent(input[[paste0("open_", k)]], { r <- res(); if (!is.null(r) && k <= length(r$items)) prefill(r$items[[k]]) }, ignoreInit = TRUE))
    observeEvent(input$gen_all, {
      r <- res(); if (is.null(r) || !length(r$items)) { output$status <- renderUI(div(class = "status-warning", "Get a recommendation first.")); return() }
      cat <- cat_rv(); seen <- character(0); queued <- 0; skipped <- character(0)
      for (it in r$items) { c0 <- Find(function(x) x$id == it$id, cat); if (is.null(c0)) next
        if (c0$module %in% seen) { skipped <- c(skipped, c0$label); next }   # one generation per tab at a time
        seen <- c(seen, c0$module); prefill(it, click = TRUE, delay = queued * 4000); queued <- queued + 1 }
      output$status <- renderUI(div(class = "status-success", icon("layer-group"), sprintf(" Generating %d diagram(s) in their tabs.", queued),
        if (length(skipped)) tags$div(sprintf("Open these one at a time after the first finishes (same tab): %s", paste(skipped, collapse = "; ")))))
    })
    text_save_server("save_reco", tab_id = id, spec = function() {
      r <- res(); if (is.null(r)) return(list(ready = FALSE, why = "Get a recommendation first."))
      cat <- cat_rv(); title <- substr(gsub("[[:space:]]+", " ", r$task), 1, 70)
      txt <- paste0("# Diagram Recommendation - ", title, "\n\nTask: ", r$task, "\n\n",
                    paste(vapply(seq_along(r$items), function(k) { it <- r$items[[k]]; c0 <- Find(function(x) x$id == it$id, cat)
                      sprintf("## %d. %s (fit %s/100)\nWhere: %s\nWhy: %s\nShows: %s\nSuggested title: %s\nBrief: %s\nCaveat: %s\n", k, c0$label %||% it$id, it$fit %||% "",
                              c0$path %||% "", it$why %||% "", it$shows %||% "", it$title %||% "", it$brief %||% "", it$caveat %||% "") }, ""), collapse = "\n"),
                    if (nzchar(r$complement %||% "")) paste0("\nHow they fit together: ", r$complement, "\n") else "")
      list(title = title, text = txt)
    })
  })
}
