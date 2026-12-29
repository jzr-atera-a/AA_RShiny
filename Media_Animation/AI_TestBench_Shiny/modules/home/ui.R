# modules/home/ui.R - Studio overview: readiness, spend, the production pipeline and recent work

home_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("AI Video Studio",
      paste("Plan a short film with Claude or the free Gemini tier, keep one character consistent with Nano Banana,",
            "render every shot with Kling, Wan or Gemini Omni in the background, then assemble, caption and finish it",
            "with ffmpeg on this computer. Every paid request shows its price first; free options are picked by default."),
      kicker = "AI TEST BENCH", icon_name = "clapperboard",
      pills = tagList(tb_pill("No GPU needed", "laptop"), tb_pill("Free first", "leaf"), tb_pill("Background renders", "layer-group"),
                      tb_pill("Costs in $ and provider units", "coins"), tb_pill("Projects autosave", "floppy-disk")),
      right = uiOutput(ns("hero_stats"), class = "tb-hero-right")),
    uiOutput(ns("kpis")),
    tb_card("Production pipeline", icon_name = "route", subtitle = "Each step opens the page that does it. Green steps are done for the current project.",
            uiOutput(ns("pipeline"))),
    fluidRow(class = "tb-row",
      column(8,
        tb_card("Recent outputs", icon_name = "photo-film", subtitle = "Newest images and videos in your outputs folder",
                tools = tb_btn(ns("open_assembly"), "Assemble", "wand-magic-sparkles", "ghost"),
                uiOutput(ns("gallery"))),
        tb_card("Start something", icon_name = "bolt",
          tb_grid(cols = 3,
            tags$div(class = "tb-step", `data-goto` = "storyboard", tags$div(class = "tb-step-n", icon("clapperboard")),
                     tags$div(class = "tb-step-t", "A short film"), tags$div(class = "tb-step-s", "Story idea to a 60-second, multi-shot film")),
            tags$div(class = "tb-step", `data-goto` = "shorts", tags$div(class = "tb-step-n", icon("mobile-screen-button")),
                     tags$div(class = "tb-step-t", "A vertical short"), tags$div(class = "tb-step-s", "Script, voice and word-timed captions, mostly free")),
            tags$div(class = "tb-step", `data-goto` = "image", tags$div(class = "tb-step-n", icon("image")),
                     tags$div(class = "tb-step-t", "An image"), tags$div(class = "tb-step-s", "Nano Banana with references and edits"))))),
      column(4,
        tb_card("Readiness", icon_name = "plug-circle-check", subtitle = "Keys in memory and tools on this computer",
                tools = tb_btn(ns("open_settings"), "Settings", "sliders", "ghost"),
                uiOutput(ns("ready"))),
        tb_card("What is free", icon_name = "leaf",
          tb_check("Shot planning and scripts", "ok", "Gemini Flash free tier (on a key without billing)"),
          tb_check("Voiceover", "ok", "The built-in voice on this computer"),
          tb_check("Captions", "ok", "faster-whisper, or even spacing with nothing to install"),
          tb_check("Assembly and finishing", "ok", "ffmpeg: crossfades, music, 4K export, upscale, interpolation"),
          tb_check("Images and video", "warn", "Paid per image or per second. See Costs for exact prices."))))
  )
}
