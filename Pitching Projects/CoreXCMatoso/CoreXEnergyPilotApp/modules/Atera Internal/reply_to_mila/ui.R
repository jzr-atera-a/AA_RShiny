# modules/CoreX Questions/reply_to_mila/ui.R
# Draft reply to Mila with the four short answers, the consolidated
# "do not commit" flags, download/copy, and optional Claude refinement.

reply_to_mila_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("envelope", "Reply to Mila",
      "Short answers to CoreX's four questions, with the points we should not commit to. Edit freely; download or copy when ready."),

    fluidRow(
      box(title = "Draft reply", status = "primary", solidHeader = TRUE, width = 7,
        textAreaInput(ns("draft"), NULL, value = MILA_REPLY, width = "100%", height = "620px", resize = "vertical"),
        uiOutput(ns("count")),
        div(style = "margin-top:8px;",
          downloadButton(ns("download"), "Download .txt", class = "btn-success"),
          actionButton(ns("copy"), "Copy to clipboard", icon = icon("copy"), class = "btn-info"),
          actionButton(ns("reset"), "Reset to original", icon = icon("undo"), class = "btn-warning"))
      ),
      box(title = "Do not commit \u2013 consolidated flags", status = "danger", solidHeader = TRUE, width = 5,
        DT::DTOutput(ns("flags")),
        concept_note(tags$strong("Tip: "), "keep these out of any acceptance-criteria annex and raise the last one with Vidina before replying to CoreX."))
    ),

    fluidRow(
      box(title = "Refine with Claude (optional)", status = "info", solidHeader = TRUE, width = 12,
        p("Needs an API key under API Configuration > Claude API Config. The draft above is sent with your instruction; nothing else leaves the app."),
        fluidRow(
          column(8, textInput(ns("instruction"), NULL, width = "100%",
                              value = "Make it 20% shorter, keep all four 'Do not commit' lines, British English, polite but assertive.")),
          column(4, actionButton(ns("refine"), "Refine draft", icon = icon("magic"), class = "btn-primary", style = "width:100%;"))),
        uiOutput(ns("refine_status")),
        textAreaInput(ns("refined"), "Claude's version", value = "", width = "100%", height = "360px", resize = "vertical"),
        actionButton(ns("use_refined"), "Use this version in the draft", icon = icon("arrow-up"), class = "btn-success")
      )
    ),
    tags$script(HTML(sprintf(
      "Shiny.addCustomMessageHandler('%s', function(txt){ navigator.clipboard.writeText(txt); });", ns("clip"))))
  )
}
