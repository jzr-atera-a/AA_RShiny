# modules/settings/server.R - keys, connection tests, live model lists, endpoints, ffmpeg,
# background job limit, budget cap and price assumptions

PRICE_FIELDS <- list(
  claude_sonnet_in = "Claude Sonnet: USD per 1M input tokens", claude_sonnet_out = "Claude Sonnet: USD per 1M output tokens",
  claude_haiku_in = "Claude Haiku: USD per 1M input tokens", claude_haiku_out = "Claude Haiku: USD per 1M output tokens",
  claude_haiku_long_in = "Claude Haiku over 100k-token prompts: input", claude_haiku_long_out = "Claude Haiku over 100k-token prompts: output",
  claude_opus_in = "Claude Opus: USD per 1M input tokens", claude_opus_out = "Claude Opus: USD per 1M output tokens",
  claude_fable_in = "Claude Fable: USD per 1M input tokens", claude_fable_out = "Claude Fable: USD per 1M output tokens",
  openai_image = "OpenAI image: USD per image (assumption)",
  nb2_512 = "Nano Banana 2: 512 image", nb2_1k = "Nano Banana 2: 1K image", nb2_2k = "Nano Banana 2: 2K image", nb2_4k = "Nano Banana 2: 4K image",
  nbpro_1k = "Nano Banana Pro: 1K image", nbpro_2k = "Nano Banana Pro: 2K image", nbpro_4k = "Nano Banana Pro: 4K image",
  nblite_image = "Nano Banana 2 Lite: image (assumption)", nblegacy_image = "Nano Banana legacy: image (assumption)",
  nb_image_tokens_per_usd = "Nano Banana 2: image tokens per USD",
  omni_per_sec = "Gemini Omni Flash: USD per second (assumption)",
  kling_per_sec = "Kling 3.0: USD per second (no sound)", kling_audio_per_sec = "Kling 3.0: USD per second (with sound)",
  wan_480_per_sec = "Wan 2.2: USD per second at 480p", wan_580_per_sec = "Wan 2.2: USD per second at 580p", wan_720_per_sec = "Wan 2.2: USD per second at 720p",
  upscale_per_mpx = "fal upscaler: USD per output megapixel", rife_per_clip = "RIFE: USD per clip (assumption)",
  eleven_flash_per_1k = "ElevenLabs Flash: USD per 1,000 characters", eleven_multi_per_1k = "ElevenLabs Multilingual: USD per 1,000 characters"
)

ENDPOINT_FIELDS <- list(
  kling_t2v = "Kling text-to-video", kling_i2v = "Kling image-to-video",
  wan_t2v = "Wan text-to-video", wan_i2v = "Wan image-to-video",
  upscale = "Video upscaler (Real-ESRGAN)", rife = "RIFE frame interpolation"
)

settings_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {
    status <- reactiveVal(list())
    models_msg <- reactiveVal(NULL)

    st$keys <- lapply(KEY_ENV_VARS, Sys.getenv)

    typed <- c(anthropic = "key_anthropic", openai = "key_openai", gemini = "key_gemini", fal = "key_fal",
               elevenlabs = "key_elevenlabs")
    for (p in names(typed)) local({
      prov <- p
      observeEvent(input[[typed[[prov]]]], {
        val <- input[[typed[[prov]]]]
        if (nzchar(val %||% "")) st$keys[[prov]] <- trimws(val)
      }, ignoreInit = TRUE)
    })

    observeEvent(input$load_env, {
      for (p in names(typed)) { v <- Sys.getenv(KEY_ENV_VARS[[p]]); if (nzchar(v)) st$keys[[p]] <- v }
      showNotification("Keys reloaded from the environment.", type = "message")
    })

    observe({
      st$budget <- num_or(input$budget, 0)
      st$confirm_over <- num_or(input$confirm_over, 0)
      st$free_first <- isTRUE(input$free_first %||% TRUE)
      st$max_jobs <- num_or(input$max_jobs, 3)
      st$ffmpeg <- trimws(input$ffmpeg %||% "")
      st$prices <- lapply(stats::setNames(names(PRICE_FIELDS), names(PRICE_FIELDS)), function(k)
        num_or(input[[paste0("p_", k)]], default_prices()[[k]]))
      st$endpoints <- lapply(stats::setNames(names(ENDPOINT_FIELDS), names(ENDPOINT_FIELDS)), function(k) {
        v <- trimws(input[[paste0("ep_", k)]] %||% "")
        if (nzchar(v)) v else default_endpoints()[[k]]
      })
    })

    # A loaded project brings its prices, budget and endpoints back into the inputs
    observeEvent(st$project_loaded, {
      updateNumericInput(session, "budget", value = st$budget)
      for (k in names(PRICE_FIELDS)) updateNumericInput(session, paste0("p_", k), value = st$prices[[k]])
      for (k in names(ENDPOINT_FIELDS)) updateTextInput(session, paste0("ep_", k), value = st$endpoints[[k]])
    }, ignoreInit = TRUE)

    output$ffmpeg_found <- renderUI({
      b <- ffmpeg_bin(st$ffmpeg)
      if (nzchar(b)) tb_check("ffmpeg found", "ok", sprintf("<code>%s</code>", b))
      else tb_check("ffmpeg not found", "warn", "On Windows: <code>winget install Gyan.FFmpeg</code>, then restart R, or enter the full path above.")
    })

    observeEvent(input$test_all, {
      results <- list()
      tests <- list(anthropic = claude_test, openai = openai_test, gemini = gemini_test)
      withProgress(message = "Testing connections", value = 0.5, {
        for (p in names(tests)) {
          key <- st$keys[[p]]
          results[[p]] <- if (!nzchar(key)) list(ok = FALSE, msg = "No key entered") else
            tryCatch({ tests[[p]](key); list(ok = TRUE, msg = "Connected") },
                     error = function(e) list(ok = FALSE, msg = conditionMessage(e)))
        }
        results$fal <- if (nzchar(st$keys$fal)) list(ok = TRUE, msg = "Key saved. fal.ai has no free check; the first job will show any problem.")
                       else list(ok = FALSE, msg = "No key entered")
      })
      status(results)
    })

    observeEvent(input$refresh_models, {
      m <- isolate(st$models)
      notes <- character()
      try_list <- function(label, key, f) {
        if (!nzchar(key)) { notes <<- c(notes, paste(label, ": no key")); return(NULL) }
        tryCatch(f(key), error = function(e) { notes <<- c(notes, paste(label, ":", conditionMessage(e))); NULL })
      }
      withProgress(message = "Fetching model lists", value = 0.5, {
        cl <- try_list("Anthropic", st$keys$anthropic, claude_list_models)
        if (length(cl)) { m$claude <- cl; notes <- c(notes, sprintf("Anthropic: %d models", length(cl))) }
        oi <- try_list("OpenAI", st$keys$openai, openai_list_image_models)
        if (length(oi)) { m$openai_image <- oi; notes <- c(notes, sprintf("OpenAI: %d image models", length(oi))) }
        gm <- try_list("Gemini", st$keys$gemini, gemini_list_models)
        if (length(gm$image)) {
          known <- DEFAULT_MODELS$gemini_image
          extra <- setdiff(gm$image, known)
          m$gemini_image <- c(known[known %in% gm$image], stats::setNames(extra, extra))
          if (length(m$gemini_image) == 0) m$gemini_image <- known
          notes <- c(notes, sprintf("Gemini: %d image models", length(gm$image)))
        }
        if (length(gm$text)) m$gemini_text <- unique(c(intersect(DEFAULT_MODELS$gemini_text, gm$text), gm$text))
        if (length(gm$video)) {
          m$omni_video <- unique(c(DEFAULT_MODELS$omni_video, gm$video))
          notes <- c(notes, sprintf("Gemini video: %s", paste(gm$video, collapse = ", ")))
        }
      })
      st$models <- m
      models_msg(notes)
    })

    output$models_info <- renderUI({
      n <- models_msg()
      if (is.null(n)) return(NULL)
      tagList(tb_divider("Model lists"), lapply(n, function(x) tb_check(x, if (grepl(": [0-9]+ |video:", x)) "ok" else "warn")))
    })

    output$status <- renderUI({
      s <- status()
      keys <- st$keys
      provs <- c("anthropic", "gemini", "fal", "openai", "elevenlabs")
      tagList(lapply(provs, function(p) {
        r <- s[[p]]
        if (!is.null(r)) tb_check(PROVIDER_LABELS[[p]], if (r$ok) "ok" else "bad", htmltools::htmlEscape(r$msg))
        else tb_check(PROVIDER_LABELS[[p]], if (nzchar(keys[[p]] %||% "")) "warn" else "off",
                      if (nzchar(keys[[p]] %||% "")) "Key loaded, not tested yet" else "No key")
      }))
    })

    output$spent_ui <- renderUI({
      spent <- spent_total(st$ledger); reserved <- reserved_total(st$jobs); cap <- st$budget
      frac <- if (cap > 0) (spent + reserved) / cap else 0
      tagList(
        tags$div(class = "tb-calc-total", tags$span(class = "v", fmt_usd(spent)),
                 tags$span(class = "l", sprintf("spent \u00B7 %s reserved \u00B7 cap %s", fmt_usd(reserved), fmt_usd(cap)))),
        tb_meter(frac, sprintf("%d%%", as.integer(round(100 * min(1, frac))))))
    })
  })
}
