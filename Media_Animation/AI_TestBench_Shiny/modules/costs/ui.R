# modules/costs/ui.R - prices, provider units, free alternatives, and a budget calculator

costs_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tb_hero("Costs",
      paste("What every API and tool costs, in dollars and in the provider's own units (tokens, image tokens, seconds,",
            "megapixels, ElevenLabs credits), next to the free alternative. Prices come from Settings and drive every",
            "estimate, confirmation and the budget guard."),
      kicker = "OPERATE \u00B7 SPEND", icon_name = "coins",
      pills = tagList(tb_pill("Dollars and provider units", "scale-balanced"), tb_pill("Free alternatives", "leaf"), tb_pill("Editable prices", "pen"))),
    tb_subtabs(ns("tabs"),
      tb_tab("Budget calculator", "calculator",
        fluidRow(class = "tb-row",
          column(4, tb_card("Your film", icon_name = "sliders", class = "accent",
            tb_grid(cols = 2, sliderInput(ns("shots"), "Shots", 1, 24, 12), sliderInput(ns("secs"), "Seconds each", 2, 15, 5)),
            selectInput(ns("engine"), "Video engine", VIDEO_ENGINES),
            tags$div(class = "tb-seg", radioButtons(ns("quality"), "Quality", c("Draft" = "draft", "Final" = "final"), inline = TRUE)),
            sliderInput(ns("rerolls"), "Re-rolls (% of shots rendered twice)", 0, 100, 25, step = 5),
            tb_grid(cols = 2,
              selectInput(ns("nb_model"), "Start frames", DEFAULT_MODELS$gemini_image),
              selectInput(ns("nb_size"), "Frame size", c("512", "1K", "2K", "4K"), selected = "1K")),
            selectInput(ns("planner"), "Planner", c("Gemini 3.5 Flash (free tier)" = "gemini", "Claude Sonnet 5.6" = "claude-sonnet-5-6", "Claude Haiku 5.5" = "claude-haiku-5-5")),
            selectInput(ns("voice"), "Voiceover", c("Built-in voice (free)" = "local", "ElevenLabs Flash" = "elevenlabs_flash", "ElevenLabs Multilingual" = "elevenlabs_multi", "None" = "none")),
            selectInput(ns("finish"), "Finishing", c("None" = "none", "Local ffmpeg (free)" = "local", "fal.ai upscale 2x of a 1080p cut" = "upscale")))),
          column(8,
            tb_card("Estimated total", icon_name = "receipt", uiOutput(ns("total")), plotlyOutput(ns("chart"), height = "260px")),
            tb_card("Breakdown", icon_name = "list", class = "flush", tags$div(style = "padding:12px;", DTOutput(ns("breakdown"))))))),
      tb_tab("Price list", "tags",
        tb_card("Every service", icon_name = "tags", subtitle = "Edit the prices under Settings \u2192 Prices",
          DTOutput(ns("catalog")))),
      tb_tab("Spent so far", "wallet",
        tb_card("By provider", icon_name = "building", subtitle = "Estimated from the ledger of this session",
          DTOutput(ns("by_provider")))))
  )
}
