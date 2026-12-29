# modules/Data Architecture/reference_architecture/ui.R
# The end-to-end data and compute architecture: layers, components, data by layer, who does what, design decisions.

reference_architecture_ui <- function(id) {
  ns <- NS(id)
  n_nodes <- length(ARCH_REF$nodes); n_links <- length(ARCH_REF$edges)
  tagList(
    page_header("sitemap", "Reference architecture",
      "How site data becomes a signed-off saving: five layers, the components in each, the data they hold or move, and who provides, runs, checks and signs off each one."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", ARCH_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("sitemap"), " Architecture"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "END TO END"),
            tags$h3("Data is read, checked, modelled and measured in separate layers, and three different people calculate, check and sign off"),
            fluidRow(stat_block(length(ARCH_REF$lanes), "Layers"), stat_block(n_nodes, "Components"),
                     stat_block(n_links, "Links"), stat_block(nrow(EXCHANGES), "Dated exchanges (Schedule 3)")),
            br(),
            arch_block(ARCH_REF),
            concept_note(tags$strong("How to read it: "), "columns are layers, boxes are coloured by kind (store, gateway, model, guardrail...). ",
                         "Press Play or click the picture to walk through the eight steps; each lights the parts involved and says why. ",
                         "Hover a box while it is stopped to see what it connects to. Export with SVG or PNG for documents."))),
        tabPanel(title = tagList(icon("layer-group"), " Data by layer"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHAT EACH LAYER HOLDS"),
            tags$h3("Each layer has one job; the Decision Log and the workspace are the two stores everything else depends on"),
            cx_table(ARCH_LAYERS),
            plotly::plotlyOutput(ns("exch"), height = "300px"),
            concept_note("The chart counts the 20 dated exchanges in Schedule 3 by the layer they feed. Phase 1 builds the models; Phase 2 runs the data layer and reporting every week."))),
        tabPanel(title = tagList(icon("users-cog"), " Who does what"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "PROVIDE, RUN, CHECK, SIGN OFF"),
            tags$h3("No component is both run and signed off by the same party"),
            plotly::plotlyOutput(ns("raci"), height = "470px"),
            concept_note(tags$strong("P"), " provides,  ", tags$strong("R"), " runs,  ", tags$strong("C"), " checks,  ", tags$strong("S"), " signs off. ",
                         "Roles follow Draft 2 (Schedules 3 and 5) and the Digital2win proposal; the modelling lead is appointed by the Supplier and works under Atera's direction."))),
        tabPanel(title = tagList(icon("lightbulb"), " Decisions and risks"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHY IT IS BUILT THIS WAY"),
            tags$h3("Six design decisions, and the risks each part of the architecture is built to absorb"),
            design_cards(ARCH_DECISIONS),
            cx_table(ARCH_RISKS))),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("d2w2026", "agreement_d2", "cesmii2026", "evo2022", "ashrae2014", "grieves2017")))
      )))
  )
}
