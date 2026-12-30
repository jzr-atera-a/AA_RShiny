# modules/tools/about.R - how the app is organised and how to add weekly content.

about_ui <- function(id) {
  tagList(
    hero(kicker = "TOOLS \u00b7 ABOUT", title = "How this app is organised", subtitle = paste("Version", APP_VERSION), colour = JBS$gold),
    fluidRow(
      jbs_box("Structure", icon_name = "sitemap", width = 6,
        tags$ul(
          tags$li(tags$b("Sidebar: "), "one main group per term (Michaelmas, Lent, Easter, Summer); inside each, the courses taken. From Lent onwards only the electives actually taken are listed."),
          tags$li(tags$b("Course page: "), "the units of the course as horizontal tabs: Course & guidelines, one tab per written work, Frameworks, then the weekly units."),
          tags$li(tags$b("Written work: "), "Summary (argument, 5W1H profile, frameworks), Analysis (discussion, facts table, critique, links), Insights (charts of what the text states) and Slides for decks."),
          tags$li(tags$b("Animated diagrams: "), "every diagram has an optional 'Animate this diagram' button: packets flow along the real links, blocks build, zoom and swap, with captions and a 0.25x-2x speed slider."),
          tags$li(tags$b("Tools: "), "theme map, audiences, facts explorer and comparison across all works; programme rules; Admin extraction of course folders (free and offline)."))),
      jbs_box("Adding weekly content", icon_name = "calendar-plus", width = 6,
        tags$ol(
          tags$li("Create ", tags$code("data/weeks/<course id>/w1.md"), " (Markdown, with an optional header for date, topics, key ideas, readings, related work and diagrams)."),
          tags$li("List it under the course's ", tags$code("weeks:"), " key in ", tags$code("data/courses.yml"), " with an id, a tab label and a title."),
          tags$li("Restart the app. The week appears as a new horizontal tab; the 'Weekly units' placeholder disappears."),
          tags$li("New framework diagrams go in ", tags$code("data/diagrams.yml"), " and are referenced by id from a course or a week."),
          tags$li("To build weekly units from the raw course folders, run ", tags$b("Tools > Admin"), " first: it writes one text file per term with all the material, ready to turn into summaries, tables and diagrams.")))),
    fluidRow(jbs_box("Sources and conventions", icon_name = "book", width = 12,
      tags$p("All content is drawn from the submitted work and the MBA Programme Handbook. Page numbers in fact tables refer to the numbered 'Works and Essays' compendium (letter edition, v2), or to the slide number for presentations. ",
             "Where the official assignment brief was not available, the guidelines tab says that the task is described as addressed in the submission."))))
}
