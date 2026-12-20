# modules/Flex Table/flex_table_about.R
# ---- module --------------------------------------------------------------------------------------
# id:           flex_table_about
# name:         About
# icon:         info-circle
# description:  Application information, schema, and delimiter format documentation
# packages:     shiny, shinydashboard
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

flex_table_about_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Flexible Comparison Table Suite",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        h4("What this app does"),
        p("Generates and stores comparison tables via the Editing Tool API where the ",
          "NUMBER OF COLUMNS is decided by the Editing Tool at generation time and can be ",
          "different every time - e.g. 12 ML models for one query, 8 markets for another - ",
          "without changing the BigQuery table schema."),

        h4("BigQuery Schema"),
        tags$pre(
"id                      INTEGER   auto-generated, sequential
created_at              TIMESTAMP auto-generated
source                  STRING    'claude' or 'manual'
category                STRING    top-level domain, e.g. 'Finance'
topic                   STRING    specific comparison, e.g. 'ML Models for Asset Class Price Forecasting'
table_title             STRING    display title for the table
row_dimension_label     STRING    what the ROWS represent, e.g. 'Financial Asset Class'
column_dimension_label  STRING    what the COLUMNS represent, e.g. 'Machine Learning Model'
row_index               STRING    the specific row label, e.g. 'Equities'
columns_data            STRING    delimited text holding an EVER-CHANGING number of columns for this row
notes                   STRING    optional free-text note about the row"
        ),

        h4("The columns_data delimiter contract"),
        p("One physical BigQuery row = one row of the rendered table. All of that row's columns are ",
          "packed into a single STRING using two literal separator tokens that the Editing Tool is instructed ",
          "never to use elsewhere:"),
        tags$ul(
          tags$li(tags$code("|||COL|||"), " separates one column entry from the next"),
          tags$li(tags$code("|||KV|||"), " separates a column's header from its value")
        ),
        tags$pre(
"Model A|||KV|||Fast to train but sensitive to regime shifts|||COL|||Model B|||KV|||Slower, more stable across regimes"
        ),
        p("The Table Viewer tab requires four compulsory, cascading filters - Category, Topic, ",
          "Rows Label (", tags$code("row_dimension_label"), "), and Columns Label (",
          tags$code("column_dimension_label"), "). A single Category+Topic can contain several ",
          "distinct subtables (e.g. Columns Label 'Arms Top 3' vs 'Legs Top 7' under the same ",
          "Topic), so all four together uniquely identify one subtable. Once selected, the FULL ",
          "grid loads - every row, every column - reading back each row's ", tags$code("columns_data"),
          ", taking the union of column headers across all matching rows, and rendering a wide, ",
          "scrollable HTML table labeled with the stored Rows/Columns Label text, with no schema ",
          "migration needed no matter how many columns the Editing Tool generated."),

        h4("LaTeX / MathJax"),
        p("Any cell value may contain inline ($...$) or display ($$...$$) LaTeX. MathJax is loaded ",
          "globally and re-typeset after every table render."),
        p(tags$strong("Money is safe (18 Dec 2026)."), " A cell may also hold prices such as ",
          tags$code("$46,000 - $47,000"), ". Those dollar signs used to start a formula, which dropped the ",
          "spaces and set the letters in a maths italic, on screen and in every saved file. A $...$ pair is ",
          "now treated as LaTeX only when what is between the two signs holds ", tags$code("\\"), ", ",
          tags$code("^"), ", ", tags$code("_"), " or ", tags$code("{"), " - so ", tags$code("$E = mc^2$"),
          " and ", tags$code("$\\alpha$"), " still typeset, and prices stay prices. A formula with none of ",
          "those marks and a number first, such as ", tags$code("$2x$"), ", should be written ",
          tags$code("\\(2x\\)"), "."),

        h4("Category / Topic taxonomy"),
        p("Category is the broad domain (e.g. Finance, Healthcare, Marketing). Topic is the specific ",
          "table instance within that domain. Selecting an existing Topic in Generate Table or Add ",
          "Single Entry auto-fills the Row/Column dimension labels so a topic's meaning stays consistent ",
          "across multiple generation runs."),

        h4("Tabs"),
        tags$ul(
          tags$li(tags$strong("BigQuery Setup"), " - connect to your dataset (auto-creates the table)"),
          tags$li(tags$strong("Editing Tool API Config"), " - credentials, model, timeout"),
          tags$li(tags$strong("Generate Table"), " - describe the comparison, the Editing Tool decides the column count"),
          tags$li(tags$strong("Bulk Import"), " - paste/parse/upload raw generated text"),
          tags$li(tags$strong("Add Single Entry"), " - manually add or correct one row"),
          tags$li(tags$strong("Browse Data"), " - raw backup view + CSV export"),
          tags$li(tags$strong("Table Viewer"), " - the rendered, scrollable, LaTeX-aware comparison grid for one Category+Topic+Rows Label+Columns Label subtable")
        )
      )
    )
  )
}

# ==== Server =======================================================================================

flex_table_about_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
  })
}
