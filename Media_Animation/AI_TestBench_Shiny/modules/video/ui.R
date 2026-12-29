# modules/video/ui.R - single-shot tester: Kling 3.0, Wan 2.2 or Gemini Omni Flash

video_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("Video",
      paste("Test one shot before committing a whole storyboard: Kling 3.0 for strong motion and faces, Wan 2.2 (open-source)",
            "for the cheapest drafts, or Gemini Omni Flash for up to 4K with sound. Text-to-video or animate a start frame."),
      kicker = "GENERATE \u00B7 VIDEO", icon_name = "film",
      pills = tagList(tb_pill("Kling 3.0", "bolt"), tb_pill("Wan 2.2 open-source", "code-branch"), tb_pill("Gemini Omni Flash", "gem"),
                      tb_pill("Background render", "layer-group"))),
    fluidRow(class = "tb-row",
      column(4,
        tb_card("Shot", icon_name = "pen-to-square", class = "accent",
          textAreaInput(ns("prompt"), "Prompt", rows = 6, placeholder = "Subject, action, camera move, lens, lighting."),
          tb_btns(tb_btn(ns("from_claude"), "Use Claude's last reply", "comments", "ghost")),
          tags$div(class = "tb-seg", radioButtons(ns("mode"), NULL, inline = TRUE,
            choices = c("Text to video" = "t2v", "Image to video" = "i2v"))),
          uiOutput(ns("cost_est")),
          tb_btn(ns("generate"), "Render the shot", "play", "cta", block = TRUE)),
        tb_card("Engine and format", icon_name = "sliders",
          selectInput(ns("engine"), "Video engine", choices = VIDEO_ENGINES),
          tb_grid(cols = 2,
            selectInput(ns("seconds"), "Duration (s)", choices = NULL),
            selectInput(ns("resolution"), "Resolution", choices = NULL)),
          tags$div(class = "tb-seg", radioButtons(ns("aspect"), "Aspect ratio", inline = TRUE,
            choices = c("16:9 landscape" = "16:9", "9:16 vertical" = "9:16"))),
          checkboxInput(ns("audio"), "Generate sound (Kling and Omni)", value = FALSE))),
      column(8,
        tb_card("Result", icon_name = "circle-play", tools = tb_dl(ns("download"), "Download"),
          uiOutput(ns("player")), uiOutput(ns("meta"))),
        conditionalPanel(sprintf("input['%s'] == 'i2v'", ns("mode")),
          tb_card("Start frame", icon_name = "image", subtitle = "The first frame the model animates",
            fileInput(ns("start_upload"), NULL, accept = c("image/png", "image/jpeg", "image/webp"),
                      buttonLabel = "Upload a frame", placeholder = "PNG, JPG or WebP"),
            uiOutput(ns("start_preview"))))))
  )
}
