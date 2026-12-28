# modules/Strategy Canvases/canvas_generate.R
# 1.4.22 (22 Dec 2026): ONE Generate tab for the three Strategy Canvases (Business Model Canvas, Disciplined
# Entrepreneurship Canvas, DE Roadmap), like Six Sigma / Strategic Analysis:
#   1. Canvas drop-down (with how many of each are saved in BigQuery)
#   2. Category / Domain / Topic drop-downs from BigQuery (the canvases' business_area / project / business_focus),
#      or "+ Add New" and type a new one
#   3. the Describe box, then Generate
# The three tested Generate modules (bm_canvas_generate, de_canvas_generate, de_roadmap_generate) still do the work:
# their servers run from here, their own Category / Domain / Topic boxes and Describe box are hidden and kept in step
# with the drop-downs above, and the Generate button presses theirs. Parse, Submit to BigQuery, Save, draw & export
# and Clear are theirs, unchanged.

CANVAS_KINDS <- c("Business Model Canvas" = "bm", "Disciplined Entrepreneurship Canvas" = "de", "Disciplined Entrepreneurship Roadmap" = "roadmap")
CANVAS_INNER <- list(
  bm      = list(mod = "bm_canvas_generate",  area = "business_area",         proj = "project",         focus = "business_focus",         desc = "business_description",         gen = "generate_bm_canvas", parse = "parseCanvas",   submit = "submitCanvas",   status = "bulkStatus"),
  de      = list(mod = "de_canvas_generate",  area = "de_business_area",      proj = "de_project",      focus = "de_business_focus",      desc = "de_business_description",      gen = "generate_de_canvas", parse = "parseDECanvas", submit = "submitDECanvas", status = "deBulkStatus"),
  roadmap = list(mod = "de_roadmap_generate", area = "roadmap_business_area", proj = "roadmap_project", focus = "roadmap_business_focus", desc = "roadmap_business_description", gen = "generate_roadmap",   parse = "parseRoadmap",  submit = "submitRoadmap",  status = "roadmapBulkStatus"))
CANVAS_NEW <- "__ADD_NEW__"

canvas_generate_ui <- function(id) {
  ns <- NS(id)
  hide_css <- paste(unlist(lapply(CANVAS_INNER, function(k) {
    ids <- paste0(k$mod, "-", c(k$area, k$proj, k$focus, k$desc, k$gen))
    # only the inner row that holds the box itself (not the outer rows around the whole module)
    sprintf(".canvas-embed .row:has(> div > .form-group > #%s)", ids[c(1, 4)])
  })), collapse = ", ")
  new_box <- function(sel, txt, lab, ph) tagList(
    selectInput(ns(sel), lab, choices = c("+ Add New" = CANVAS_NEW), width = "100%"),
    conditionalPanel(sprintf("input['%s'] == '%s'", ns(sel), CANVAS_NEW),
                     textInput(ns(txt), NULL, placeholder = ph, width = "100%")))
  tagList(
    tags$head(tags$style(HTML(paste0(hide_css, " { display: none !important; }")))),
    tags$script(HTML(sprintf("Shiny.addCustomMessageHandler('%s', function(id){ setTimeout(function(){ var b = document.getElementById(id); if (b) b.click(); }, 400); });", ns("press")))),
    # 1.4.23: parse first (press the canvas's Parse button and wait for its green status), then store / run the pipeline
    tags$script(HTML(sprintf(paste0("Shiny.addCustomMessageHandler('%s', function(m){ setTimeout(function(){",
      " var st = document.getElementById(m.status); if (st) st.innerHTML = ''; var p = document.getElementById(m.parse); if (p) p.click(); var t0 = Date.now();",
      " (function wait(){ var s2 = document.getElementById(m.status); var ok = s2 && s2.querySelector('.status-success'), bad = s2 && s2.querySelector('.status-error');",
      "   if (ok) { if (m.input) Shiny.setInputValue(m.input, Date.now(), {priority: 'event'}); else { var b = document.getElementById(m.click); if (b) b.click(); } return; }",
      "   if (bad || Date.now() - t0 > 15000) { if (s2 && s2.scrollIntoView) s2.scrollIntoView({block: 'center'}); return; } setTimeout(wait, 250); })(); }, 400); });"), ns("store")))),
    # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
    hub_std(
      hub_box(ns("box_setup"), "Canvas setup", open = TRUE, sum = c(ns("kind"), paste0(ns("area"), "+", ns("proj"), "+", ns("focus")), paste0("hubopt_model__", id)),
        hub_row("1 \u00b7 Canvas", hub_grid(cols = 4,
          hub_cell(span = 2, selectInput(ns("kind"), "Canvas to generate: *", choices = hub_q_choices(CANVAS_KINDS, "canvas_"), width = "100%")),
          hub_cell(span = 2, hub_note("Each canvas keeps its own review box and its own view tab.")))),
        hub_row("2 \u00b7 File this canvas under",
          hub_note("Pick a Category, Domain and Topic used before (from BigQuery) or choose '+ Add New' and type a new one (max 80 characters)."),
          hub_grid(cols = 3,
            div(new_box("area", "area_new", "Category - Business Area: *", "e.g., Technology, Healthcare")),
            div(new_box("proj", "proj_new", "Domain - Project: *", "e.g., Mobile App Development")),
            div(new_box("focus", "focus_new", "Topic - Business Focus: *", "e.g., B2B SaaS")))),
        hub_row("3 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
      hub_box(ns("box_generate"), "Generate a Strategy Canvas", open = TRUE,
        textAreaInput(ns("desc"), "Describe the business idea: *", width = "100%", height = "170px",
                      placeholder = "Target customers, the problem you solve, your solution, competitive advantages, revenue model and any other relevant details..."),
        hub_anim_strip(ns),
        hub_btns(
          actionButton(ns("generate"), "Generate with Claude", icon = icon("magic"), class = "btn-primary btn-lg"),
          actionButton(ns("bq"), "Save to BigQuery", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg"),
          actionButton(ns("pipe"), "Save, draw & export (HTML, PDF, PNG)", icon = icon("wand-magic-sparkles"), class = "btn-warning btn-lg",
                       title = "Save to BigQuery, open it in its view tab, then save HTML, PDF and PNG in the save folder")),
        uiOutput(ns("note")),
        hub_note("Both save buttons read the text in the review box below first (no need to press Parse). Edit it there before saving if you wish.")),
      hub_box(ns("box_data"), "Generated canvas (review, edit and preview)", open = TRUE,
        # the chosen canvas's own module: review, edit, parse, submit, Save, draw & export
        div(class = "canvas-embed",
      conditionalPanel(sprintf("input['%s'] == 'bm'", ns("kind")), bm_canvas_generate_ui("bm_canvas_generate")),
      conditionalPanel(sprintf("input['%s'] == 'de'", ns("kind")), de_canvas_generate_ui("de_canvas_generate")),
      conditionalPanel(sprintf("input['%s'] == 'roadmap'", ns("kind")), de_roadmap_generate_ui("de_roadmap_generate")))))
  )
}

canvas_generate_server <- function(id, api_manager) {
  bm_canvas_generate_server("bm_canvas_generate", api_manager)
  de_canvas_generate_server("de_canvas_generate", api_manager)
  de_roadmap_generate_server("de_roadmap_generate", api_manager)
  moduleServer(id, function(input, output, session) {
    root <- session$rootScope()
    tax <- reactive({
      api_manager$state_trigger_canvas()
      if (!isTRUE(api_manager$bq_authenticated)) return(api_manager$empty_canvas_taxonomy())
      tryCatch(api_manager$bq_get_canvas_taxonomy(), error = function(e) api_manager$empty_canvas_taxonomy())
    })
    opts <- function(v) { v <- sort(unique(trimws(as.character(v)))); v <- v[nzchar(v) & !is.na(v)]; c("+ Add New" = CANVAS_NEW, setNames(v, v)) }
    keep <- function(cur, ch) if (!is.null(cur) && cur %in% ch) cur else if (length(ch) > 1) ch[[2]] else CANVAS_NEW
    # the Canvas drop-down shows how many of each are saved
    observeEvent(tax(), {
      t <- tax(); n <- vapply(CANVAS_KINDS, function(k) if ("kind" %in% names(t)) length(unique(paste(t$business_area, t$project, t$business_focus)[t$kind == k])) else 0L, 0L)
      ch <- setNames(CANVAS_KINDS, sprintf("%s (%d saved)", names(hub_q_choices(CANVAS_KINDS, "canvas_")), n))
      updateSelectInput(session, "kind", choices = ch, selected = isolate(input$kind) %||% "bm")
    }, ignoreNULL = FALSE)
    observeEvent(tax(), { ch <- opts(tax()$business_area); updateSelectInput(session, "area", choices = ch, selected = keep(isolate(input$area), ch)) }, ignoreNULL = FALSE)
    observe({ t <- tax(); a <- input$area %||% ""
      ch <- opts(t$project[t$business_area == a]); updateSelectInput(session, "proj", choices = ch, selected = keep(isolate(input$proj), ch)) })
    observe({ t <- tax(); a <- input$area %||% ""; p <- input$proj %||% ""
      ch <- opts(t$business_focus[t$business_area == a & t$project == p]); updateSelectInput(session, "focus", choices = ch, selected = keep(isolate(input$focus), ch)) })
    val <- function(sel, txt) { v <- input[[sel]] %||% ""; if (identical(v, CANVAS_NEW)) v <- input[[txt]] %||% ""; substr(trimws(v), 1, 80) }
    # keep the chosen canvas's hidden boxes in step with the drop-downs and the Describe box
    push <- function() {
      k <- CANVAS_INNER[[input$kind %||% "bm"]]; if (is.null(k)) return(invisible())
      id <- function(x) paste0(k$mod, "-", x)
      updateTextInput(root, id(k$area), value = val("area", "area_new"))
      updateTextInput(root, id(k$proj), value = val("proj", "proj_new"))
      updateTextInput(root, id(k$focus), value = val("focus", "focus_new"))
      updateTextAreaInput(root, id(k$desc), value = input$desc %||% "")
    }
    observe({ input$kind; input$area; input$area_new; input$proj; input$proj_new; input$focus; input$focus_new; input$desc; push() })
    observeEvent(input$generate, {
      miss <- c("Category" = val("area", "area_new"), "Domain" = val("proj", "proj_new"), "Topic" = val("focus", "focus_new"), "Description" = trimws(input$desc %||% ""))
      miss <- names(miss)[!nzchar(miss)]
      if (length(miss)) { output$note <- renderUI(tags$div(class = "status-error", style = "margin-top:10px;", icon("exclamation-triangle"), " Please fill in: ", paste(miss, collapse = ", "))); return() }
      output$note <- renderUI(tags$div(class = "status-info", style = "margin-top:10px;", icon("spinner", class = "fa-spin"), " Generating - the result appears below."))
      push()
      k <- CANVAS_INNER[[input$kind]]
      session$sendCustomMessage(session$ns("press"), paste0(k$mod, "-", k$gen))
    })
    store <- function(pipe) {
      push(); k <- CANVAS_INNER[[input$kind %||% "bm"]]; id <- function(x) paste0(k$mod, "-", x)
      output$note <- renderUI(tags$div(class = "status-info", style = "margin-top:10px;", icon("spinner", class = "fa-spin"),
        if (pipe) " Reading the text, saving to BigQuery, drawing and saving the files..." else " Reading the text and saving to BigQuery..."))
      session$sendCustomMessage(session$ns("store"), list(parse = id(k$parse), status = id(k$status),
        input = if (pipe) id(paste0(k$submit, "_auto")) else NULL, click = id(k$submit)))
    }
    observeEvent(input$pipe, store(TRUE))
    observeEvent(input$bq, store(FALSE))
  })
}
