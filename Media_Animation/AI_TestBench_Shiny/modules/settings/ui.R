# modules/settings/ui.R - keys, connections, budget, prices, endpoints and tools

settings_price_card <- function(ns, title, icon_name, keys, subtitle = NULL) {
  p0 <- default_prices()
  tb_card(title, icon_name = icon_name, subtitle = subtitle,
    tb_grid(cols = 2, lapply(keys, function(k)
      numericInput(ns(paste0("p_", k)), PRICE_FIELDS[[k]], value = p0[[k]], min = 0, step = 0.001))))
}

settings_ui <- function(id) {
  ns <- NS(id)
  e0 <- default_endpoints()
  pk <- names(PRICE_FIELDS)
  tagList(
    tb_hero("Settings",
      paste("Connect providers, decide how careful the studio is with money, and keep prices and model endpoints current.",
            "Keys stay in memory for this session and reach background jobs as environment variables; they are never",
            "written to disk or saved in projects."),
      kicker = "OPERATE", icon_name = "sliders",
      pills = tagList(tb_pill("Keys never saved", "lock"), tb_pill("Live model lists", "list"), tb_pill("Editable prices", "pen"))),
    tb_subtabs(ns("tabs"),
      tb_tab("Connections", "plug",
        fluidRow(class = "tb-row",
          column(6, tb_card("API keys", icon_name = "key", class = "accent",
              subtitle = "Or put them in .Renviron so they load automatically",
            passwordInput(ns("key_anthropic"), "Anthropic (Claude)", placeholder = "sk-ant-..."),
            passwordInput(ns("key_gemini"), "Google Gemini (Nano Banana, free planner, Omni video)"),
            passwordInput(ns("key_fal"), "fal.ai (Kling, Wan, upscaling, RIFE)"),
            passwordInput(ns("key_openai"), "OpenAI (optional images)"),
            passwordInput(ns("key_elevenlabs"), "ElevenLabs (optional voice)"),
            tb_btns(tb_btn(ns("test_all"), "Test connections", "plug-circle-check", "primary"),
                    tb_btn(ns("refresh_models"), "Refresh model lists", "list", "ghost"),
                    tb_btn(ns("load_env"), "Reload from environment", "rotate", "ghost")),
            tags$div(class = "tb-note-line", "Tests and model lists use free calls, except one 5-token Claude message."))),
          column(6, tb_card("Status", icon_name = "signal", uiOutput(ns("status")), uiOutput(ns("models_info")))))),
      tb_tab("Budget & behaviour", "shield-halved",
        fluidRow(class = "tb-row",
          column(6, tb_card("Spending guard", icon_name = "wallet", class = "accent",
            uiOutput(ns("spent_ui")),
            tags$div(style = "height:12px;"),
            numericInput(ns("budget"), "Session budget cap (USD)", value = 5, min = 0, step = 0.5),
            numericInput(ns("confirm_over"), "Ask before paid requests over (USD; 0 asks for every paid request)", value = 0, min = 0, step = 0.05),
            checkboxInput(ns("free_first"), "Free first: pre-select the free planner, the built-in voice and local finishing", value = TRUE))),
          column(6, tb_card("Background jobs", icon_name = "layer-group",
            sliderInput(ns("max_jobs"), "Renders at the same time", min = 1, max = 6, value = 3),
            tb_callout("Each render runs in its own R process. Three at once suits most laptops; video providers do the heavy work.", "info"))))),
      tb_tab("Prices", "tags",
        tb_callout("These rates drive every estimate, confirmation and the budget guard. Check each provider's pricing page and update them here.", "warn"),
        tb_grid(cols = 2,
          settings_price_card(ns, "Anthropic", "asterisk", pk[grepl("^claude", pk)], "USD per 1M tokens"),
          settings_price_card(ns, "Google", "gem", pk[grepl("^(nb|omni)", pk) & pk != "nb_image_tokens_per_usd"], "Nano Banana per image, Omni per second"),
          settings_price_card(ns, "fal.ai", "bolt", pk[grepl("^(kling|wan|upscale|rife)", pk)], "Video per second, upscaling per megapixel"),
          settings_price_card(ns, "Other", "microphone-lines", pk[grepl("^(openai|eleven)", pk)], "OpenAI images and ElevenLabs voice"))),
      tb_tab("Endpoints & tools", "screwdriver-wrench",
        fluidRow(class = "tb-row",
          column(7, tb_card("fal.ai endpoints", icon_name = "route", subtitle = "Checked against fal.ai's model pages in December 2026",
            tb_grid(cols = 2, lapply(names(ENDPOINT_FIELDS), function(k) textInput(ns(paste0("ep_", k)), ENDPOINT_FIELDS[[k]], value = e0[[k]]))))),
          column(5, tb_card("ffmpeg", icon_name = "film",
            textInput(ns("ffmpeg"), "Path to ffmpeg (blank = find it automatically)", value = "", placeholder = "C:/ffmpeg/bin/ffmpeg.exe"),
            uiOutput(ns("ffmpeg_found")))))))
  )
}
