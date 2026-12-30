# modules/about.R - About: organisation, sources, palette and how to add content.

about_ui <- function(id) {
  ntabs <- sum(vapply(UNITS, function(u) length(u$tabs), 0L))
  tagList(
    hero(kicker = "TOOLS", num = "/ i", title = "About the app", subtitle = "How it is organised, where the content comes from and how to extend it.",
         badges = c(paste0("v", APP_VERSION), "R + Shiny", "Works offline")),
    fluidRow(
      column(6, pbox("Organisation", icon_name = "sitemap", status = "primary",
        tags$ul(class = "gold-list",
          tags$li(HTML("<b>Modules</b>: one sidebar entry per module; inside, one horizontal tab per folder of your material plus animated diagram, concepts and formulas, simulator, self-assessment and bibliography.")),
          tags$li(HTML("<b>Research Thesis</b>: an at-a-glance page and one entry per chapter of <i>Active Bayesian Learning of Dynamic Systems</i>.")),
          tags$li(HTML("<b>Research Publications</b>: the ICRA paper, with one horizontal tab per section.")),
          tags$li(HTML("<b>PostDoc Research Publications</b>: the Montevideo and Besan\u00e7on conference papers, one entry each, with one horizontal tab per section.")),
          tags$li(HTML("<b>Extract material</b>: reads your folders and writes their text, group by group, so it can be mapped to modules.")),
          tags$li(HTML("<b>Search</b> (lens or Ctrl+K): modules, topics, formulas, thesis chapters and paper sections."))))),
      column(6, pbox("Where the content comes from", icon_name = "book", status = "info",
        tags$ul(class = "gold-list",
          tags$li("Thesis and papers: the four original research apps (thesis, ICRA, Montevideo, Besan\u00e7on), loaded from the papers/ folder with only their ids and colours adapted; every section, equation, table and chart is kept."),
          tags$li("At-a-glance pages: headline numbers, contributions, animated pipelines and charts drawn from values stated in each work."),
          tags$li("Plots in the original apps that redraw signals or curves are illustrative reconstructions; their tables report the published values."),
          tags$li(paste0("Modules: four modules (", ntabs, " tabs) built from the text extracted from your folders Algorithmic Foundations of Modern Robotics, Articles-Papers, Books and Complementary Material. Your own work is shown in full; course notes and papers by outline and first-page text; books by their structure only.")))))),
    fluidRow(
      column(6, pbox("Adding content", icon_name = "edit", status = "dark",
        tags$p(HTML("A module is one entry in <code>data/plan.json</code>, one file <code>data/units/&lt;id&gt;.json</code> with its overview and tabs, and optionally <code>data/sources/&lt;id&gt;/&lt;tab&gt;.json</code> with the source material of each folder tab. A new paper is one single-file Shiny app in <code>papers/</code> plus one line in <code>PAPERS</code> (<code>R/papers.R</code>).")),
        tags$p(HTML("Extracted text is written to <code>data/extracted/USYD_MPhil_&lt;Group&gt;_content.txt</code> (Modules, Thesis, Publications, Other).")))),
      column(6, pbox("Palette", icon_name = "palette", status = "teal",
        tags$div(class = "palette-row", lapply(list(c("ACFR indigo", "#324CA0"), c("ACFR sky blue", "#3E8CCA"), c("ACFR periwinkle", "#5570B5"), c("ACFR red", "#EE243C"), c("White", "#FFFFFF")),
          function(p) tags$div(class = "pal-swatch", tags$div(class = "pal-chip", style = paste0("background:", p[2])), tags$b(p[1]), tags$br(), tags$code(p[2])))),
        tags$p(class = "small-p", style = "margin-top:10px", "Taken from the logo of the Australian Centre for Field Robotics; red is kept for accents and faulty classes.")))))
}
