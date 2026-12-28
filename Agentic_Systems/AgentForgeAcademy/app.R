# app.R — AgentForge Academy 2027
# The sidebar has two tracks. AI AGENTS holds six collapsible families, each holding one or more main groups;
# MACHINE LEARNING SYSTEMS holds four main groups. Every group opens on an Introduction tab followed by its topic tabs; every topic has the
# horizontal subtabs Learn · Architecture · Interactive · Code Lab · Check & Feedback · Read & Cite.
# Run with:  shiny::runApp()

if (!exists("APP_NAME") || !exists("CONTENT")) source("global.R", local = TRUE, encoding = "UTF-8")   # Shiny normally loads global.R itself

page_ui <- function(t, g) if (!is.null(t$custom)) get(paste0(t$custom, "_ui"))(t, g) else topic_ui(t, g)
page_server <- function(t, g) if (!is.null(t$custom)) get(paste0(t$custom, "_server"))(t, g) else topic_server(t)

group_menu <- function(g) {
  items <- c(list(menuSubItem("Introduction", tabName = paste0(g$id, "_intro"), icon = icon("circle-info"))),
             lapply(g$topics, function(t) menuSubItem(t$short %||% t$title, tabName = t$id, icon = icon(t$fa %||% "circle"))))
  do.call(menuItem, c(list(text = g$title, icon = icon(g$fa), startExpanded = FALSE), items))
}
# A family of groups collapses as one item; inside it each group collapses again. A one-group family shows the group directly.
super_menu <- function(s) {
  gs <- unname(CONTENT[s$groups])
  if (length(gs) == 1) return(group_menu(gs[[1]]))
  m <- do.call(menuItem, c(list(text = s$title, icon = icon(s$fa), startExpanded = FALSE), lapply(gs, group_menu)))
  m$attribs$class <- paste(m$attribs$class, "af-super"); m
}
track_menu <- function(tr) c(list(tags$li(class = "header af-track", tr$label)),
  if (!is.null(tr$supers)) lapply(unname(SUPERS[tr$supers]), super_menu) else lapply(unname(CONTENT[tr$groups]), group_menu))
sidebar <- dashboardSidebar(width = 270,
  tags$div(class = "af-brand-side", tags$div(class = "af-brand-k", "STUDY PLAN 2027"), tags$div(class = "af-brand-t", "AI agents & ML systems"),
           tags$div(class = "af-brand-s", "40 weeks \u00B7 ", length(CONTENT), " groups \u00B7 ", length(ALL_TOPICS), " topics")),
  do.call(sidebarMenu, c(list(id = "nav", menuItem("Home", tabName = "home", icon = icon("house"), selected = TRUE)), unlist(lapply(TRACKS, track_menu), recursive = FALSE))),
  tags$div(class = "af-side-foot", uiOutput("light"), tags$div(class = "af-ver", sprintf("%s %s", APP_NAME, APP_VERSION))))

gcard <- function(g) tags$div(class = "af-gcard", style = sprintf("--gc:%s;--gt:%s;", GROUP_COL[[g$id]], hex_tint(GROUP_COL[[g$id]], 0.10)), onclick = js_set("goto_tab", sprintf("'%s_intro'", g$id)),
  tags$div(class = "af-gcard-i", g$icon), tags$div(class = "af-gcard-t", g$title), tags$div(class = "af-gcard-s", HTML(g$tagline)),
  tags$div(class = "af-gcard-m", sprintf("%s \u00B7 %d topics", g$phases_label %||% "", length(g$topics))))
home_tracks <- function() tagList(lapply(TRACKS, function(tr) tagList(
  tags$div(class = "af-track-h", tr$label),
  if (!is.null(tr$supers)) lapply(unname(SUPERS[tr$supers]), function(s) tags$div(class = "af-family",
      tags$div(class = "af-family-h", icon(s$fa), tags$b(s$title), tags$span(class = "af-muted", s$blurb)),
      tags$div(class = "af-group-cards", lapply(unname(CONTENT[s$groups]), gcard))))
  else tags$div(class = "af-group-cards", lapply(unname(CONTENT[tr$groups]), gcard)))))

home_ui <- function() {
  tags$div(class = "af-topic", style = "--gc:#4F46E5;--gt:rgba(79,70,229,.10);",
    af_hero("AgentForge Academy", "A 40-week path from LLM fundamentals to shipping a production agent that runs on a model you tuned yourself, plus a machine-learning systems track: ML system design, recommender systems, ML design patterns and MLOps. Every topic explains the idea, animates the architecture, lets you play with the numbers, makes you write and test code in Python and R, checks what you know, and cites its sources.",
            pills = c(sprintf("%d main groups", length(CONTENT)), "2 tracks", sprintf("%d topics", length(ALL_TOPICS)), "6 subtabs per topic", "Python + R code labs", "Animated architectures", "Claude + BigQuery design studio", "Harvard citations"),
            kicker = "Start here", icon_txt = "\U0001F393"),
    fluidRow(column(8, af_card("Your plan this week", icon_txt = "\U0001F4C5", uiOutput("home_pace")),
                       af_card(sprintf("The %d main groups, in %d families", length(CONTENT), length(SUPERS) + length(ML_GROUPS)), icon_txt = "\U0001F5C2", home_tracks())),
             column(4, af_card("Progress across the plan", icon_txt = "\U0001F4C8", uiOutput("home_prog")),
                       af_card("How every topic is organised", icon_txt = "\U0001F9E9", tags$ul(class = "af-list",
                         lapply(names(SUBTABS), function(k) tags$li(tags$b(SUBTABS[[k]]), ": ", switch(k, learn = "the idea, with concept cards, a visual and formulas",
                           arch = "an animated architecture you step through", viz = "calculators and simulations you control", lab = "write code, run hidden tests, get hints",
                           check = "quiz, exit check and your feedback", read = "chapters, papers and Harvard references"))))))))
}

ui <- dashboardPage(skin = "black", title = APP_NAME,
  dashboardHeader(title = tags$span(class = "af-logo", tags$b("Agent"), "Forge"), titleWidth = 270,
                  tags$li(class = "dropdown af-head-r", uiOutput("head_status", inline = TRUE))),
  sidebar,
  dashboardBody(
    tags$head(tags$meta(charset = "utf-8"), tags$link(rel = "stylesheet", href = "css/app.css"),
              tags$script(src = "ace/ace.js"), tags$script(HTML("ace.config.set('basePath','ace');")),
              tags$script(src = "js/flow.js"), tags$script(src = "js/app.js")),
    do.call(tabItems, c(list(tabItem(tabName = "home", home_ui())),
      unlist(lapply(unname(CONTENT), function(g) c(list(tabItem(tabName = paste0(g$id, "_intro"), intro_ui(g))),
        lapply(g$topics, function(t) tabItem(tabName = t$id, page_ui(t, g))))), recursive = FALSE)))))

server <- function(input, output, session) {
  for (g in CONTENT) { intro_server(g); for (t in g$topics) page_server(t, g) }
  observeEvent(input$goto_tab, updateTabItems(session, "nav", input$goto_tab))
  output$light <- renderUI(store_light())
  output$head_status <- renderUI({ STORE_TICK(); tags$span(class = "af-head-pills",
    tags$span(class = paste("af-hp", if (claude_has_key()) "on"), "Claude", tags$i(if (isTRUE(.cl$ok)) "\u25CF" else if (claude_has_key()) "\u25D0" else "\u25CB")),
    tags$span(class = paste("af-hp", if (.st$bq$connected) "on"), "BigQuery", tags$i(if (.st$bq$connected) "\u25CF" else "\u25CB")),
    tags$span(class = "af-hp", { w <- plan_week(); if (w < 1) sprintf("Starts %s", format(plan_start(), "%d %b")) else sprintf("Week %d", min(40, w)) })) })
  output$home_pace <- renderUI(pace_panel())
  output$home_prog <- renderUI(home_progress())
  # connect BigQuery quietly at start if a key is in the keys folder
  session$onFlushed(function() if (!isTRUE(.st$bq$connected) && !isTRUE(.st$bq$tried) && !is.null(bq_find_key()) && bq_available()) { .st$bq$tried <- TRUE; bq_connect() }, once = TRUE)
  session$onSessionEnded(function() try(bq_flush(), silent = TRUE))
}

onStop(function() try(bq_flush(), silent = TRUE))
shinyApp(ui, server)
