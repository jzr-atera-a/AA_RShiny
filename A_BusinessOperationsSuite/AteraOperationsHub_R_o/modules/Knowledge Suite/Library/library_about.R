# modules/Library/library_about.R
# ---- module --------------------------------------------------------------------------------------
# id:           library_about
# name:         About the Library
# label:        About
# icon:         info-circle
# description:  What the Library does, where it keeps things, and the comfort features used on every tab
# packages:     shiny, shinydashboard
# --------------------------------------------------------------------------------------------------

library_about_ui <- function(id) {
  ns <- NS(id)
  li <- function(b, t) tags$li(tags$b(b), " ", t)
  fluidRow(box(title = "About the Library", status = "primary", solidHeader = TRUE, width = 12,
    tags$p("The Library is where everything the app has saved comes together: find it, link it, learn it, decide with it and reuse it."),
    tags$ul(
      li("Search and Ask:", "search every suite's table, the files saved to Google Drive and the Library itself; link any two results; ask a question and the Editing Tool answers only from the results, citing them as [1], [2] ..."),
      li("Links Map:", "the links between items as a map and a list. Links also appear as [[links]] in Markdown exports."),
      li("Review Cards:", "decks from a book summary (one card per section, or written by the Editing Tool) or from imported highlights, reviewed with spaced repetition (SM-2: Again / Hard / Good / Easy). The app tells you when cards are due when it opens."),
      li("Decision Journal:", "record a decision with its options, reasoning, confidence and a review date (or start from a saved Hard Decision Questions Wheel); run a pre-mortem; at the review date record what happened. The journal compares your average confidence with how often decisions went well."),
      li("Templates and Examples:", "every Strategic Analysis framework, Six Sigma tool and technical design, and the worked examples that come with the app, in one filterable gallery."),
      li("Import and Export:", "Kindle (My Clippings.txt) and Readwise (CSV) highlights into Book Summary or a review deck; any book, diagram, mind map or knowledge graph out as Markdown for Obsidian, Mermaid or CSV; decks for Anki; the decision journal as Markdown.")),
    h4("Where it is kept"),
    tags$p("Links, decks and decisions are saved in the Technical Designs BigQuery table (design_group lib_link, lib_deck, lib_decision; the item as JSON in extras_json; the newest row of an id wins, a 'delete' row removes it), so the phone app sees the same Library. ",
           "A copy is kept on this computer too, so the Library works without BigQuery; items made offline are uploaded the next time BigQuery is connected."),
    h4("Also new on other tabs"),
    tags$ul(
      li("Edit by tapping:", "on the Strategic Analysis and Six Sigma Visualisations tabs, turn on 'Edit by tapping' and tap any text of the diagram to change, delete or duplicate that part, or let the Editing Tool suggest more items. Undo, Redo and Versions step through the changes; 'Save as new version' keeps the original."),
      li("Text version:", "the same toolbar shows the diagram as plain text, for screen readers, reading aloud and copying."),
      li("Source passages:", "the Market Matrix and Infographic evidence tables show where each quote or figure is: the passage (PDF page number too) and a link that opens the source at it. Book Summary > Browse and Visualise > Source Check does the same for each summary row's reference."),
      li("Header buttons:", "read aloud (the selected text, or the open tab's diagram), stop, smaller / larger text, dark mode. A microphone appears on the text box you are typing in, for dictation (Chrome or Edge)."))))
}

library_about_server <- function(id, api_manager) moduleServer(id, function(input, output, session) NULL)
