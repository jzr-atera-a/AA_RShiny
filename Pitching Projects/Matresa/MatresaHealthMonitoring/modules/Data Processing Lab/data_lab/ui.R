# modules/Data Processing Lab/data_lab/ui.R
# The D1 profiling pipeline as a working tool. Engine: R/utils_dataproc.R.

data_lab_ui <- function(id) {
  ns <- NS(id)
  tags$div(class = "mx-topic", style = sprintf("--gc:%s;--gt:%s;", MX_GROUP_COL[["gA"]], mx_tint(MX_GROUP_COL[["gA"]], 0.10)),
    mx_hero("Data Processing Lab",
      "Caroline Tamen's D1 profiling pipeline, ported to R and runnable here. Run it on a <b>synthetic Extract 02</b> that reproduces D1's defects, or on your own CSV export. Every check reports <b>counts, never values</b>; PHQ-4 scoring fails closed; counts of people from 1 to 4 are masked before anything is shared. Switch on fixes from the D1 issue register to see what each one recovers.",
      col = MX_GROUP_COL[["gA"]], kicker = "Data & Processing \u203A Lab", icon_txt = "\u2699",
      pills = c("7 checks", "7 fixes to simulate", "Upload or synthetic", "Shareable outputs")),
    fluidRow(
      column(4,
        mx_card("1. Source", icon_txt = "\U0001F4E5",
          radioButtons(ns("src"), NULL, c("Synthetic Extract 02 (D1 defects planted)" = "syn", "Upload CSV files" = "up"), "syn"),
          conditionalPanel(sprintf("input['%s'] == 'up'", ns("src")),
            fileInput(ns("files"), "CSV files, one per table (an ID map file is skipped)", multiple = TRUE, accept = ".csv"),
            tags$p(class = "mx-muted", "Files are read as text in this session only and are not saved. Use pseudonymised extracts approved by Matresa.")),
          conditionalPanel(sprintf("input['%s'] == 'syn'", ns("src")),
            checkboxInput(ns("plant"), "Plant an identifier in a text field, to prove the scan works", FALSE))),
        mx_card("2. Fixes from the D1 issue register", icon_txt = "\U0001F527",
          checkboxGroupInput(ns("fixes"), NULL, choiceNames = paste0(names(DP_FIXES), " \u00B7 ", unname(DP_FIXES)), choiceValues = names(DP_FIXES)),
          tags$p(class = "mx-muted", "Applies to the synthetic source: the extract is regenerated as if Blueberry or Matresa had made the fix.")),
        actionButton(ns("run"), "Run the pipeline", class = "mx-btn", icon = icon("play"), width = "100%")),
      column(8,
        mx_card("Pipeline status", icon_txt = "\U0001F6A6", uiOutput(ns("status"))),
        app_flow_block("dataproc", ns("flow"), col = MX_GROUP_COL[["gA"]]))),
    tabsetPanel(id = ns("tabs"), type = "pills",
      tabPanel("\U0001F4CB Inventory & scan", value = "inv",
        fluidRow(column(7, mx_card("1 Inventory and schema", uiOutput(ns("inv")))), column(5, mx_card("2 Identifiers and free text", uiOutput(ns("scan")))))),
      tabPanel("\U0001F517 Linkage", value = "lk",
        mx_card("3 Linkage and integrity", tags$p(class = "mx-muted", "Each child key is checked against its parent. Orphaned rows cannot reach a person and may belong to people outside the agreed population."),
                plotlyOutput(ns("lk_plot"), height = "300px"), uiOutput(ns("lk_tab")))),
      tabPanel("\U0001F50E Profile & consistency", value = "pr",
        fluidRow(column(7, mx_card("4 Table profile (columns with a finding)", uiOutput(ns("prof")))), column(5, mx_card("5 Content consistency", uiOutput(ns("cons")))))),
      tabPanel("\U0001F465 Follow-up & outcomes", value = "fu",
        mx_card("6 Follow-up and outcome availability", uiOutput(ns("fu")))),
      tabPanel("\U0001F501 Fix simulator", value = "fx",
        mx_card("What the selected fixes change (synthetic source)", tags$p(class = "mx-muted", "The pipeline runs twice: once on the extract as delivered, once with your selected fixes."),
                plotlyOutput(ns("fx_plot"), height = "320px"), uiOutput(ns("fx_tab")))),
      tabPanel("\U0001F9EE Analysis table", value = "at",
        mx_card("One row per pregnancy, predictors before the prediction point",
          sliderInput(ns("pt"), "Prediction point (weeks relative to the due date)", -30, 6, -12, 1, width = "100%"),
          uiOutput(ns("at_kpi")), uiOutput(ns("at_tab")), downloadButton(ns("at_dl"), "Download the analysis table (CSV)", class = "mx-btn-ghost"))),
      tabPanel("\U0001F4E6 Shareable outputs", value = "sh",
        mx_card("7 Disclosure control and outputs", uiOutput(ns("share")), downloadButton(ns("zip"), "Download shareable outputs (ZIP)", class = "mx-btn")))),
    mx_refs_box(c("tamen_code", "tamen_d1", "tamen_wb", "ico_pseudo", "nist_800_188"), id = ns("refs"), title = "Method and sources")
  )
}
