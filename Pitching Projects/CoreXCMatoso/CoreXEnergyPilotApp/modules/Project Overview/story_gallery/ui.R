# modules/Project Overview/story_gallery/ui.R
# Every animated story in one place: pick one, play it, record it for LinkedIn.

story_gallery_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("film", "Animated stories",
      "Twelve animated stories of the pilot, including three on the Draft 2 contract. Each is a correct design (components and links) with a storyboard on top: one move per scene, one caption that says why it matters."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      fluidRow(
        column(5, selectInput(ns("story"), "Story", choices = setNames(names(STORY_TITLES), STORY_TITLES), width = "100%")),
        column(7, div(class = "concept-note", style = "margin-top:22px;",
          "Also shown in context on each page (look for the ", icon("film"), " story tabs). Record video exports a Wide 16:9 or LinkedIn 4:5 clip with title band, caption band, legend and footer; SVG and PNG export a still for documents. For system architectures (layers, stores, checks) see Data & Compute Architecture."))),
      uiOutput(ns("player")),
      fluidRow(
        column(6, div(class = "mint-card", tags$h5(icon("ruler"), " Meaning rules the player follows"),
          tags$ul(style = "font-size:12.5px;",
            tags$li("Packets only travel along links that exist, in their real direction; replies only on two-way links"),
            tags$li("One constant packet speed (160 px/s at 1\u00d7): a longer link takes longer"),
            tags$li("Colour = link type everywhere; the legend shows the types used"),
            tags$li("Blocks build in the order data reaches them; a link draws only when both ends are visible"),
            tags$li("Fan-out is real fan-out; arrival makes the block pulse"),
            tags$li("One thing moves at a time, then the scene holds long enough to read")))),
        column(6, div(class = "mint-card", tags$h5(icon("shield-alt"), " Problem \u2192 fix and numbers"),
          tags$ul(style = "font-size:12.5px;",
            tags$li("Scale must follow an overload on the same block; swap needs the new technology; drill needs 2\u20135 parts"),
            tags$li("Anything that breaks a rule becomes a spotlight, with a note under the player"),
            tags$li("No invented numbers: figures come from referenced sources or the app's own (simulated) calculations"),
            tags$li("Deterministic: the same story gives the same video"),
            tags$li("Never autoplays; with reduced motion, a click shows each scene's final state"))))),
      reference_panel_ui(c("grieves2017", "d2w2026", "agreement_d2", "evo2022", "ashrae2014"))
    ))
  )
}
