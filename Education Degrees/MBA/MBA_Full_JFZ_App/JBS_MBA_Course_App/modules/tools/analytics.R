# modules/tools/analytics.R - views across all written work: themes, audiences, words, facts, comparison.

analytics_ui <- function(id) {
  ns <- NS(id); ids <- names(WORKS); lab <- setNames(ids, vapply(ids, function(i) paste0(WORKS[[i]]$short, " (", LAYOUT$courses[[WORKS[[i]]$course]]$code, ")"), ""))
  tagList(
    hero(kicker = "TOOLS \u00b7 ANALYTICS", title = "Patterns across the year", subtitle = "Built from what each work states: its themes, audience, figures and frameworks.", colour = JBS$gold),
    tags$div(class = "section-tabs", unique_tabset(tabsetPanel(id = "tabs_analytics", type = "tabs",
      tabPanel(tagList(icon("th"), "Theme map"), value = "a_map",
        tags$div(class = "chart-box chart-wide", tags$div(class = "cb-head", "Which themes each work deals with, coloured by term"),
                 plotly::plotlyOutput(ns("map"), height = "760px"),
                 tags$div(class = "takeaway", tags$b("What it shows: "), "AI and finance run through every term; sustainability concentrates in Michaelmas and Lent; real estate appears only in the BlackRock project."))),
      tabPanel(tagList(icon("chart-bar"), "Themes and audiences"), value = "a_themes",
        tags$div(class = "chart-grid",
          tags$div(class = "chart-box", tags$div(class = "cb-head", "How many works touch each theme"), plotly::plotlyOutput(ns("tcount"), height = "380px")),
          tags$div(class = "chart-box", tags$div(class = "cb-head", "Themes by term"), plotly::plotlyOutput(ns("tterm"), height = "380px")),
          tags$div(class = "chart-box", tags$div(class = "cb-head", "Who each work is written for"), plotly::plotlyOutput(ns("aud"), height = "380px")),
          tags$div(class = "chart-box", tags$div(class = "cb-head", "Words submitted per written work"), plotly::plotlyOutput(ns("words"), height = "560px")))),
      tabPanel(tagList(icon("table"), "Facts explorer"), value = "a_facts",
        tags$div(class = "pane on-dark", tags$p(class = "muted", "Every quantified fact recorded from the texts, with where it is stated. Use the search box to filter."),
                 DT::dataTableOutput(ns("facts")))),
      tabPanel(tagList(icon("columns"), "Compare two works"), value = "a_compare",
        fluidRow(column(6, selectInput(ns("w1"), "Work A", choices = lab, selected = "MBA10")),
                 column(6, selectInput(ns("w2"), "Work B", choices = lab, selected = "MBA12"))),
        fluidRow(column(6, uiOutput(ns("c1"))), column(6, uiOutput(ns("c2")))))))))
}

analytics_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    output$map <- plotly::renderPlotly(plot_theme_map())
    output$tcount <- plotly::renderPlotly(plot_theme_counts())
    output$tterm <- plotly::renderPlotly(plot_term_themes())
    output$aud <- plotly::renderPlotly(plot_audience())
    output$words <- plotly::renderPlotly(plot_words_by_course())
    output$facts <- DT::renderDataTable(DT::datatable(all_facts_table(), rownames = FALSE, filter = "top",
                                                      options = list(pageLength = 15, autoWidth = TRUE, dom = "ftip")))
    side <- function(wid) {
      if (is.null(wid) || is.null(WORKS[[wid]])) return(NULL)
      w <- WORKS[[wid]]; ins <- INS[[wid]]; c0 <- LAYOUT$courses[[w$course]]
      tags$div(class = "compare-col",
        tags$div(class = "cc-kicker", style = paste0("color:", TERM_COL[[c0$term]]), paste(c0$code, c0$term_label, w$kind, sep = " \u00b7 ")),
        tags$h3(class = "cc-title", w$title), headline_view(ins, TERM_COL[[c0$term]]), profile_view(ins),
        tags$div(class = "chips", lapply(w$frameworks, function(f) tags$span(class = "chip", f))),
        tags$p(go_link(paste0("w_", wid), "Open this work ", icon("arrow-right"))))
    }
    output$c1 <- renderUI(side(input$w1)); output$c2 <- renderUI(side(input$w2))
  })
}
