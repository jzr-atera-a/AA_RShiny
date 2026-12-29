# modules/claude/ui.R - chat with Claude, with role presets and hand-offs to Image and Video

claude_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("Claude",
      paste("Chat with Claude to brainstorm, write image prompts or plan shots, then send any reply straight to the Image",
            "or Video page. The model, reply length and creativity are yours to set; the cost of each message is shown first."),
      kicker = "GENERATE \u00B7 ASSIST", icon_name = "comments",
      pills = tagList(tb_pill("Sonnet, Haiku, Opus", "layer-group"), tb_pill("Role presets", "masks-theater"), tb_pill("Hand-off to tools", "share-from-square"))),
    fluidRow(class = "tb-row",
      column(4,
        tb_card("Model", icon_name = "sliders", class = "accent",
          selectInput(ns("model"), "Model", choices = DEFAULT_MODELS$claude, selected = "claude-haiku-5-5"),
          sliderInput(ns("max_tokens"), "Longest reply (tokens)", min = 128, max = 4096, value = 1024, step = 128),
          sliderInput(ns("temperature"), "Creativity", min = 0, max = 1, value = 0.7, step = 0.1)),
        tb_card("Role", icon_name = "masks-theater",
          selectInput(ns("preset"), "Quick role",
                      choices = c("None (write your own)" = "", "Image prompt writer" = "img", "Video shot planner" = "vid", "Action-scene writer" = "scene")),
          textAreaInput(ns("system"), "System prompt", value = "You are a helpful assistant.", rows = 5))),
      column(8,
        tb_card("Conversation", icon_name = "comments",
          tools = tagList(tb_btn(ns("to_image"), "To Image", "image", "ghost"), tb_btn(ns("to_video"), "To Video", "film", "ghost"),
                          tb_btn(ns("clear"), "Clear", "eraser", "ghost")),
          tags$div(class = "tb-chat", id = ns("transcript_box"), uiOutput(ns("transcript"))),
          tags$div(class = "tb-composer",
            tagAppendAttributes(textAreaInput(ns("user_msg"), NULL, rows = 2, placeholder = "Message Claude  (Ctrl + Enter to send)"),
                                `data-send` = ns("send"), .cssSelector = "textarea"),
            tb_btn(ns("send"), "Send", "paper-plane", "primary")),
          uiOutput(ns("cost_line")))))
  )
}
