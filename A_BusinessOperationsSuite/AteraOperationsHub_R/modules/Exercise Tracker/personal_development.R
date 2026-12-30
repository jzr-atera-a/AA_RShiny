# modules/Exercise Tracker/personal_development.R
# ---- module ----------------------------------------------
# id:           personal_development
# name:         Personal Development
# icon:         seedling
# description:  20 areas of personal development in 5 categories (evidence, practices, measures, your subcategories), linked both ways to the annual goals
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.70. Content: seed/personal_development.json (shared with the phone). Goals and their areas: R/dpet/utils_goals.R
# (BigQuery tables goals_annual and goal_dev_areas). The 12 official goals of a year should each serve at least one
# area and together cover all 20 (16 in 1.4.70); this tab shows the coverage and links goals to an area (the other way round from
# Annual Goals).

PD_CSS <- "
.pd-nav{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px;margin-bottom:10px}
.pd-nav-cat{border-top:3px solid var(--gd-c);background:#fff;border-radius:10px;padding:6px 8px;box-shadow:0 3px 10px rgba(0,44,60,.08)}
.pd-nav-h{font-size:12.5px;font-weight:700;color:var(--gd-c);margin-bottom:4px}
.pd-nav-b{display:inline-flex;align-items:center;gap:5px;margin:2px 4px 2px 0;padding:3px 10px;border-radius:14px;border:1px solid var(--gd-c);background:#fff;color:var(--gd-c);font-size:12.5px;cursor:pointer;transition:all .15s}
.pd-nav-b:hover{box-shadow:0 2px 8px rgba(0,44,60,.18)}.pd-nav-b.pd-on{background:var(--gd-c);color:#fff}
.pd-nav-n{font-size:10.5px;font-weight:700;border-radius:8px;padding:0 5px;background:rgba(0,0,0,.08)}.pd-on .pd-nav-n{background:rgba(255,255,255,.3)}
.pd-nav-b.pd-miss{border-style:dashed}.pd-nav-b.pd-miss .pd-nav-n{background:#fdebd0;color:#b3261e}
"

personal_development_ui <- function(id) {
  ns <- NS(id); cont <- goals_dev_content(); ar <- goals_dev_areas()
  src <- function(s) tags$li(tags$a(href = s$url, target = "_blank", s$title))
  tagList(
    tags$style(HTML(paste0(GOALS_CSS, GOALS_CSS2, PD_CSS, ".pd-ev li{margin:4px 0}.pd-h{font-weight:700;color:#002C3C;margin:10px 0 4px}.pd-ex{background:#F4ECF7;border-left:4px solid #6C3483;padding:8px 12px;border-radius:0}"))),
    fluidRow(box(title = "Personal Development", status = "primary", solidHeader = TRUE, width = 12,
      p(cont$intro),
      tags$div(class = "pd-h", "How it works with your goals"),
      tags$ol(lapply(cont$how_to_use, tags$li)),
      tags$ul(style = "font-size:12px;", lapply(cont$how_to_use_sources, src)),
      fluidRow(column(3, selectInput(ns("year"), "Year:", choices = 2026:2030, selected = goals_default_year()))),
      htmlOutput(ns("coverage")), htmlOutput(ns("load_status")))),
    fluidRow(
      box(title = "Area", status = "info", solidHeader = TRUE, width = 7,
        uiOutput(ns("area_nav")),   # 1.4.71: the 20 areas by category
        uiOutput(ns("area_body"))),
      box(title = "Goals serving this area", status = "primary", solidHeader = TRUE, width = 5,
        htmlOutput(ns("serving")),
        tags$div(class = "pd-h", "Link annual goals to this area"),
        p(style = "font-size:12.5px;color:#4A5A63;", "Tick the goals of the year that serve this area. Official goals: until 31 January, then add an annex in Annual Goals. A goal can serve several areas."),
        selectizeInput(ns("goals"), NULL, choices = NULL, multiple = TRUE, width = "100%", options = list(placeholder = "annual goals of the year")),
        actionButton(ns("save"), "Save links to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"),
        htmlOutput(ns("save_status")),
        tags$div(class = "pd-h", style = "margin-top:16px;", "Your subcategories of this area"),
        p(style = "font-size:12.5px;color:#4A5A63;", "Split the area your own way (e.g. Physical: Strength, Running, Mobility). Subcategories do not map to annual goals: pick them on monthly and weekly plans (Plans & Calendar > Goals)."),
        htmlOutput(ns("subs_list")),
        selectInput(ns("sub_pick"), "Subcategory:", choices = c("+ New subcategory" = ""), width = "100%"),
        textInput(ns("sub_name"), "Name: *", width = "100%", placeholder = "e.g., Strength"),
        textInput(ns("sub_desc"), "What it covers (optional):", width = "100%"),
        fluidRow(column(8, actionButton(ns("sub_save"), "Save subcategory to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;")),
                 column(4, actionButton(ns("sub_remove"), "Remove", icon = icon("trash"), style = "width:100%;"))),
        htmlOutput(ns("sub_status")))),
    fluidRow(box(title = "All areas and the goals serving them", status = "primary", solidHeader = TRUE, width = 12, DT::DTOutput(ns("matrix"))))
  )
}

personal_development_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- api_manager; rev <- goals_changed(session); cont <- goals_dev_content(); ar <- goals_dev_areas()
    cur_area <- reactiveVal(names(ar)[1]); observeEvent(input$area_click, cur_area(input$area_click))
    area_in <- reactive(cur_area())
    output$area_nav <- renderUI({ a0 <- area_in(); t <- tree(); cv <- if (!is.null(t$annual)) goals_coverage(t)
      tags$div(class = "pd-nav", lapply(goals_dev_categories(), function(c) tags$div(class = "pd-nav-cat", style = sprintf("--gd-c:%s;", goals_cat_color(c$id)),
        tags$div(class = "pd-nav-h", icon(c$icon), " ", c$name),
        lapply(unlist(c$areas), function(a) { n <- if (!is.null(cv)) length(cv$by_area[[a]]$official) else NA
          tags$button(type = "button", class = paste("pd-nav-b", if (identical(a, a0)) "pd-on", if (!is.na(n) && n == 0) "pd-miss"),
                      onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", session$ns("area_click"), a),
                      ar[[a]], if (!is.na(n)) tags$span(class = "pd-nav-n", n)) })))) })
    tree <- reactive({
      rev(); req(m$tab_open("personal_development")); y <- as.integer(input$year)
      if (!goals_connected(m)) return(structure(list(), err = "BigQuery is not connected yet (API Settings). Goals are stored there; the areas below can still be read."))
      tryCatch(goals_tree(m, y), error = function(e) structure(list(), err = conditionMessage(e)))
    })
    output$load_status <- renderUI({ e <- attr(tree(), "err"); if (!is.null(e)) tags$div(class = "status-error", icon("exclamation-triangle"), " ", e) })
    output$coverage <- renderUI({ t <- tree(); if (is.null(t$annual)) return(NULL); HTML(goals_status_html(t)) })
    output$area_body <- renderUI({
      a <- cont$areas[[match(area_in(), names(ar))]]
      tagList(
        tags$h3(style = "margin-top:6px;color:#002C3C;", icon(a$icon), " ", a$name), p(tags$em(a$what)),
        tags$div(class = "pd-h", "What the research shows"), tags$ul(class = "pd-ev", lapply(a$evidence, tags$li)),
        tags$div(class = "pd-h", "Practices that work"), tags$ul(lapply(a$practices, tags$li)),
        tags$div(class = "pd-h", "How to measure progress"), tags$ul(lapply(a$measures, tags$li)),
        tags$div(class = "pd-h", "Example annual goal"), tags$div(class = "pd-ex", a$example_goal),
        tags$div(class = "pd-h", "Sources"), tags$ul(style = "font-size:12.5px;", lapply(a$sources, function(s) tags$li(tags$a(href = s$url, target = "_blank", s$title)))))
    })
    output$serving <- renderUI({
      t <- tree(); if (is.null(t$annual)) return(NULL); cv <- goals_coverage(t); x <- cv$by_area[[area_in()]]
      row <- function(g) { r <- t$annual[t$annual$goal_id == g, ]; tags$li(tags$b(g), " ", r$title, tags$span(class = "gl-lk", paste0(" (", r$status, ")"))) }
      tagList(
        if (length(x$official)) tags$div(class = "gl-lock gl-open", sprintf("Served by %d official goal%s.", length(x$official), if (length(x$official) > 1) "s" else ""))
        else tags$div(class = "gl-lock gl-closed", "No official goal serves this area yet."),
        if (length(x$official)) tagList(tags$b("Official"), tags$ul(lapply(x$official, row))),
        if (length(x$unofficial)) tagList(tags$b("Unofficial"), tags$ul(lapply(x$unofficial, row))))
    })
    observe({   # the goals picker: every goal of the year not dropped, with those serving the area ticked
      t <- tree(); a <- area_in(); if (is.null(t$annual) || is.null(a)) return()
      A <- t$annual[t$annual$status != "Dropped", , drop = FALSE]
      ch <- setNames(A$goal_id, paste0(A$goal_id, " - ", A$title, " (", A$goal_type, ")"))
      updateSelectizeInput(session, "goals", choices = ch, selected = A$goal_id[vapply(A$goal_id, function(g) a %in% (t$areas[[g]] %||% character(0)), TRUE)])
    })
    observeEvent(input$save, {
      if (!goals_connected(m)) return(output$save_status <- renderUI(tags$div(class = "status-error", "Connect BigQuery first (API Settings).")))
      t <- isolate(tree()); a <- area_in(); y <- as.integer(input$year); want <- input$goals %||% character(0)
      A <- t$annual[t$annual$status != "Dropped", , drop = FALSE]; done <- character(0); errs <- character(0)
      for (g in A$goal_id) {
        cur <- t$areas[[g]] %||% character(0); has <- a %in% cur; should <- g %in% want
        if (has == should) next
        new <- if (should) c(cur, a) else setdiff(cur, a)
        r <- tryCatch({ goals_set_areas(m, y, g, new); NULL }, error = function(e) paste0(g, ": ", conditionMessage(e)))
        if (is.null(r)) done <- c(done, g) else errs <- c(errs, r)
      }
      output$save_status <- renderUI(tagList(
        if (length(done)) tags$div(class = "status-success", sprintf("Saved to BigQuery (goal_dev_areas): %s.", paste(done, collapse = ", "))),
        if (!length(done) && !length(errs)) tags$div(class = "status-info", "Nothing changed."),
        lapply(errs, function(e) tags$div(class = "status-error", e))))
      if (length(done)) rev(rev() + 1L)
    })
    # ---- subcategories (yours) -----------------------------------------------------------------------------------
    area_subs <- reactive({ t <- tree(); a <- area_in(); if (is.null(t$subs)) return(NULL); s <- t$subs[t$subs$area_id == a, , drop = FALSE]; s[order(tolower(s$name)), , drop = FALSE] })
    observe({ s <- area_subs(); ch <- if (NROW(s)) setNames(s$sub_id, s$name) else character(0)
      updateSelectInput(session, "sub_pick", choices = c("+ New subcategory" = "", ch), selected = if (isTRUE(isolate(input$sub_pick) %in% ch)) isolate(input$sub_pick) else "") })
    observeEvent(input$sub_pick, { s <- isolate(area_subs()); r <- if (NROW(s)) s[s$sub_id == input$sub_pick, , drop = FALSE] else NULL
      updateTextInput(session, "sub_name", value = if (NROW(r)) r$name else ""); updateTextInput(session, "sub_desc", value = if (NROW(r)) r$description else "") }, ignoreInit = TRUE)
    output$subs_list <- renderUI({ t <- tree(); s <- area_subs(); if (is.null(s)) return(NULL)
      if (!nrow(s)) return(tags$p(class = "gl-empty", "No subcategories yet for this area."))
      plans <- function(id) { k <- names(t$plan_subs)[vapply(t$plan_subs, function(x) id %in% x, TRUE)]
        mo <- sub("^monthly\\|", "", k[startsWith(k, "monthly|")]); wk <- sub("^weekly\\|", "", k[startsWith(k, "weekly|")])
        mo <- mo[mo %in% t$monthly$plan_id]; wk <- wk[wk %in% t$weekly$plan_id]
        if (!length(mo) && !length(wk)) return(tags$span(class = "gl-lk", " no plan yet"))
        tags$ul(lapply(mo, function(x) tags$li(tags$b(x), " ", t$monthly$title[t$monthly$plan_id == x])), lapply(wk, function(x) tags$li(tags$b(x), " ", t$weekly$title[t$weekly$plan_id == x]))) }
      tags$ul(lapply(seq_len(nrow(s)), function(i) tags$li(tags$span(class = "gl-sch", s$name[i]), if (nzchar(s$description[i])) tags$span(class = "gl-lk", paste0(" ", s$description[i])), plans(s$sub_id[i])))) })
    sub_do <- function(active) {
      if (!goals_connected(m)) return(output$sub_status <- renderUI(tags$div(class = "status-error", "Connect BigQuery first (API Settings).")))
      if (!active && !nzchar(input$sub_pick %||% "")) return(output$sub_status <- renderUI(tags$div(class = "status-error", "Pick the subcategory to remove.")))
      nm <- if (!active) area_subs()$name[area_subs()$sub_id == input$sub_pick] else input$sub_name
      r <- tryCatch(goals_save_sub(m, area_in(), nm, if (active) input$sub_desc else area_subs()$description[area_subs()$sub_id == input$sub_pick], sub_id = input$sub_pick, active = active),
                    error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(output$sub_status <- renderUI(tags$div(class = "status-error", attr(r, "err"))))
      output$sub_status <- renderUI(tags$div(class = "status-success", sprintf(if (active) "Saved %s to BigQuery (goal_dev_subareas)." else "Removed %s (kept in the history; plans no longer show it).", r)))
      rev(rev() + 1L); if (active) updateSelectInput(session, "sub_pick", selected = r)
    }
    observeEvent(input$sub_save, sub_do(TRUE)); observeEvent(input$sub_remove, sub_do(FALSE))
    output$matrix <- DT::renderDT({
      t <- tree(); if (is.null(t$annual)) return(NULL); cv <- goals_coverage(t)
      df <- data.frame(Area = unname(ar), `Official goals` = vapply(names(ar), function(a) paste(cv$by_area[[a]]$official, collapse = ", "), ""),
                       `Unofficial goals` = vapply(names(ar), function(a) paste(cv$by_area[[a]]$unofficial, collapse = ", "), ""),
                       `Your subcategories` = vapply(names(ar), function(a) paste(sort(t$subs$name[t$subs$area_id == a]), collapse = ", "), ""),
                       Served = ifelse(vapply(names(ar), function(a) length(cv$by_area[[a]]$official) > 0, TRUE), "yes", "NO"), check.names = FALSE)
      DT::datatable(df, rownames = FALSE, options = list(dom = "t", pageLength = 50)) |>
        DT::formatStyle("Served", color = DT::styleEqual(c("yes", "NO"), c("#117A65", "#B03A2E")), fontWeight = "bold")
    })
  })
}
