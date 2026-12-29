# modules/Project Overview/project_overview/ui.R
# Four subtabs: Context | Partners & roles | Timeline | Energy flows

project_overview_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("globe-americas", "CoreX energy pilot \u2013 Cerro Matoso",
      "Why the pilot matters, who does what, when it runs, and where the energy goes in the RKEF line. Public figures are referenced; operating data are simulated until the PI export arrives."),

    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      tabsetPanel(id = ns("tabs"),

        tabPanel(title = tagList(icon("fire"), " Context"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "THE PROBLEM"),
            tags$h3("A gas-constrained ferronickel line where every 1% of fuel is worth about US$0.87m a year"),
            fluidRow(
              stat_block("16,000", "Million BTU/day of gas contracted"),
              stat_block("1,641", "Million BTU/day delivered on 3 Dec 2026 (4,500 on 1 Dec)"),
              stat_block("~9,500", "Million BTU/day needed to run one line"),
              stat_block("~US$87m", "Fuel per line per year at ~US$25/million BTU imported gas")),
            br(),
            plotly::plotlyOutput(ns("gas_plot"), height = "300px"),
            concept_note(tags$strong("What this shows: "),
              "Contracted gas against what was actually delivered in early December and what one line needs. ",
              "The gap is covered by imported gas and LPG at higher prices, so saving fuel per tonne is worth more now than at any point in the line's history.")
          ),
          fluidRow(
            column(4, div(class = "mint-card", tags$h5(icon("bullseye"), " Pilot aim"),
              p("Reduce fuel and power per tonne of nickel without hurting throughput, recovery or quality, and prove the saving with an agreed, independent method."))),
            column(4, div(class = "mint-card", tags$h5(icon("layer-group"), " What already exists"),
              p("An APC advisory system on the furnace, an ongoing retrofit, and CoreX's own improvement programme. The pilot must count only what is added on top."))),
            column(4, div(class = "mint-card", tags$h5(icon("percent"), " Planning range"),
              p("1\u20133% fuel saving as the planning case, 5% as an upper case; 1% \u2248 US$0.87m/year per line at current imported-gas prices.")))
          ),
          reference_panel_ui(c("forbes2026", "portafolio2026", "south32_2024", "south32_2025"))
        ),

        tabPanel(title = tagList(icon("sitemap"), " Partners & roles"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHO DOES WHAT"),
            tags$h3("CoreX sees one team and one contract; inside it, each partner owns a distinct part"),
            uiOutput(ns("partners")),
            concept_note(tags$strong("Why it matters for CoreX's questions: "),
              "Michael runs the platform the numbers live on; Joseph owns the numbers CoreX pays for; Gordon checks them independently; Mila is CoreX's only point of contact. ",
              "See Delivery plan & roles for the full split.")
          ),
          reference_panel_ui(c("cesmii2026", "grieves2017"))
        ),

        tabPanel(title = tagList(icon("calendar-alt"), " Timeline"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "THE PLAN"),
            tags$h3("18 weeks, read-only: Phase 1 on a simulated plant while the retrofit finishes, Phase 2 on real post-retrofit data"),
            plotly::plotlyOutput(ns("gantt"), height = "440px"),
            concept_note(tags$strong("The gate matters: "),
              "IT and Operations sign Phase 1 acceptance by 2 April, and the M&V rules are signed before kick-off. Phase 2 starts when site engineers confirm post-retrofit data is stable, and moves with the retrofit. ",
              "Joseph's lanes (green) show where the analytics days fall: light in Phase 1, concentrated in Phase 2.")
          ),
          reference_panel_ui(c("evo2022"))
        ),

        tabPanel(title = tagList(icon("random"), " Energy flows"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHERE THE ENERGY GOES"),
            tags$h3("Per dry tonne of ore: the kiln dominates, and about half the energy input is lost"),
            fluidRow(
              stat_block("6,176 MJ", "Energy input per dry tonne (fuel + electricity)", 4),
              stat_block("53.3%", "Energy efficiency of an RKEF line", 4),
              stat_block("15.7%", "Exergy efficiency \u2013 combustion losses dominate", 4)),
            plotly::plotlyOutput(ns("sankey"), height = "420px"),
            concept_note(tags$strong("Reading the Sankey: "),
              "inputs (left) flow through the dryer, kiln and furnace (middle) into useful process energy or losses (right). ",
              "Unit energy is from Hatch's RKEF benchmarks; the useful/loss split is illustrative, calibrated to the 53.3% overall efficiency reported by Rong et al. ",
              "It will be replaced by site figures from PI in Phase 1.")
          ),
          reference_panel_ui(c("kashani_nd", "rong2017", "norgate2011")),
          story_panel("story_line", STORIES$line, "Animated: the journey of one tonne of ore, and where the fuel goes", c("kashani_nd", "rong2017"))
        ),

        tabPanel(title = tagList(icon("project-diagram"), " Architecture story"), br(),
          story_panel("story_arch", STORIES$arch, "How data moves from the plant to a measured saving \u2013 read-only, end to end", c("cesmii2026", "grieves2017", "south32_2024"))
        )
      )
    ))
  )
}
