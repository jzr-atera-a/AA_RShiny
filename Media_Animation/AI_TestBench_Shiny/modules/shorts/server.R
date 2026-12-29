# modules/mod_shorts.R
# ------------------------------------------------------------------
# Vertical shorts (1080x1920), two ways:
#   A. Quick Short, built in and free-first: script (free Gemini tier or Claude) ->
#      voiceover (built-in voice free, ElevenLabs optional) -> word-by-word captions
#      (faster-whisper free, or even spacing) -> 9:16 render with ffmpeg.
#   B. Shorts Studio skill pack: runs the open-source Claude Code skills (cartoon 3D story,
#      captions, Minecraft) in the background and brings the finished MP4 into outputs/.
# ------------------------------------------------------------------

shorts_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    # ---- defaults and lists ----------------------------------------------
    observeEvent(st$free_first, {
      updateRadioButtons(session, "writer", selected = if (isTRUE(st$free_first)) "gemini" else "claude")
    }, once = TRUE)
    observe(updateSelectInput(session, "claude_model", choices = st$models$claude,
                              selected = isolate(input$claude_model) %||% "claude-haiku-5-5"))
    voices <- tryCatch(local_voices(), error = function(e) character())
    updateSelectInput(session, "local_voice", choices = c("Default" = "", voices))

    refresh_files <- function() updateSelectizeInput(session, "files", choices = output_videos(), selected = isolate(input$files), server = FALSE)
    observeEvent(input$refresh, refresh_files())
    observe({ st$jobs; refresh_files() })

    output$whisper_note <- renderUI({
      if (!identical(input$timing, "whisper")) return(NULL)
      if (whisper_ok()) tb_check("faster-whisper found", "ok", "Words are timed from the voiceover itself.")
      else tb_check("faster-whisper not found", "warn", "Install with <code>pip install faster-whisper</code>. Until then the app spaces words evenly.")
    })
    whisper_ok <- reactiveVal(whisper_available())

    # ---- 1. script -----------------------------------------------------------
    script_quote <- reactive({
      if (identical(input$writer, "gemini")) quote_gemini_text()
      else quote_claude(input$claude_model %||% "claude-haiku-5-5", 400, 1200, st$prices)
    })
    output$script_cost <- renderUI(tb_cost(script_quote()))

    observeEvent(input$write, {
      gem <- identical(input$writer, "gemini")
      key <- if (gem) st$keys$gemini else st$keys$anthropic
      if (!nzchar(key)) return(showNotification(sprintf("Add your %s key in Settings.", if (gem) "Gemini" else "Anthropic"), type = "error"))
      req_txt <- short_script_request(input$topic, input$seconds, input$tone)
      model <- if (gem) st$models$gemini_text[1] else input$claude_model
      q <- script_quote()
      request_paid(st, q, sprintf("Write a %d s script with %s", input$seconds, model), function() {
        res <- withProgress(message = "Writing the script...", value = 0.5,
          run_paid_call(st, if (gem) "gemini" else "anthropic", model, "text", 1, q$usd, function() {
            r <- if (gem) gemini_text(key, model, req_txt, SHORT_SCRIPT_SYSTEM, 1500, 0.8)
                 else claude_chat(key, model, list(list(role = "user", content = req_txt)), SHORT_SCRIPT_SYSTEM, 1200, 0.8)
            list(value = r, credits = r$input_tokens + r$output_tokens,
                 cost = if (gem) 0 else est_claude_cost(r$input_tokens, r$output_tokens, st$prices, model))
          }))
        if (!res$ok) return(showNotification(res$msg, type = "error", duration = 12))
        sc <- parse_short_script(res$value$text)
        updateTextAreaInput(session, "script", value = sc$script)
        showNotification(sprintf("Script ready: %s (%d words).", sc$title, length(strsplit(sc$script, "\\s+")[[1]])), type = "message")
      })
    })

    # ---- 2. voice ------------------------------------------------------------
    voice_quote <- reactive({
      if (identical(input$voice_engine, "none")) return(quote_free("No voiceover"))
      quote_tts(input$voice_engine, input$script %||% "", st$prices)
    })
    output$voice_cost <- renderUI(tb_cost(voice_quote()))

    observeEvent(input$make_voice, {
      txt <- trimws(input$script %||% "")
      if (!nzchar(txt)) return(showNotification("Write or paste a script first.", type = "warning"))
      eng <- input$voice_engine
      if (eng == "none") { st$short_voice <- ""; return(showNotification("No voiceover will be used.", type = "message")) }
      if (eng == "local" && !local_tts_available()) return(showNotification("No built-in voice was found on this computer.", type = "error"))
      q <- voice_quote()
      request_paid(st, q, sprintf("Voiceover with %s (%d characters)", eng, nchar(txt)), function() tryCatch({
        job_submit(st, "tts", sprintf("Voiceover (%s)", eng),
                   spec = list(engine = eng, text = txt, voice = if (eng == "local") input$local_voice else input$eleven_voice,
                               rate = input$rate, ffmpeg = isolate(st$ffmpeg)),
                   quote = q, provider = if (eng == "local") "local" else "elevenlabs", model = eng,
                   units = nchar(txt), target = list(type = "voice"),
                   keys_needed = if (eng == "local") character() else "elevenlabs")
        showNotification("Voiceover queued.", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error", duration = 10)))
    })

    output$voice_player <- renderUI({
      u <- out_url(st$short_voice)
      if (is.null(u)) return(NULL)
      tags$div(style = "margin-top:10px;", tb_media(u, "audio", caption = tagList(tags$span("Voiceover"), tags$code(basename(st$short_voice)))))
    })

    # ---- 3/4. render ----------------------------------------------------------
    music_path <- reactiveVal("")
    observeEvent(input$music, {
      f <- input$music
      d <- new_output_path("short_music", tolower(tools::file_ext(f$name)))
      file.copy(f$datapath, d, overwrite = TRUE); music_path(d)
    })

    visual_clips <- function() {
      switch(input$visuals,
        story = { s <- st$shots; s$video_path[nzchar(s$video_path) & file.exists(s$video_path)] },
        cut = if (nzchar(st$last_cut) && file.exists(st$last_cut)) st$last_cut else character(),
        input$files %||% character())
    }

    observeEvent(input$render, {
      ff <- ffmpeg_bin(st$ffmpeg)
      if (!nzchar(ff)) return(showNotification("ffmpeg is needed. Windows: winget install Gyan.FFmpeg", type = "error"))
      clips <- visual_clips()
      if (length(clips) == 0) return(showNotification("No visuals yet. Render storyboard shots, or pick files.", type = "warning"))
      voice <- if (input$voice_engine != "none" && nzchar(st$short_voice) && file.exists(st$short_voice)) st$short_voice else ""
      if (input$voice_engine != "none" && !nzchar(voice)) showNotification("No voiceover yet, so the short will have no voice.", type = "warning")
      tryCatch({
        job_submit(st, "short", sprintf("Short (%d clips)", length(clips)),
                   spec = list(clips = as.list(clips), voice = voice, script = input$script %||% "",
                               captions = isTRUE(input$captions), timing = input$timing %||% "even",
                               per_line = input$per_line, position = input$position,
                               music = music_path(), music_volume = input$music_vol, fit = input$fit,
                               max_seconds = 60, ffmpeg = ff),
                   quote = quote_free(), provider = "local", model = "ffmpeg", units = length(clips),
                   target = list(type = "short"))
        showNotification("Rendering the short in the background (free).", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error"))
    })

    output$short_player <- renderUI({
      u <- out_url(st$last_short)
      if (is.null(u)) return(tags$div(class = "tb-phone-empty", icon("mobile-screen-button"), tags$div("Your 1080 \u00D7 1920 short plays here")))
      tags$video(src = u, controls = NA, preload = "metadata")
    })
    output$dl_short <- downloadHandler(
      filename = function() { p <- isolate(st$last_short); if (nzchar(p)) basename(p) else "short.mp4" },
      content = function(file) { p <- isolate(st$last_short); if (!nzchar(p)) stop("Nothing yet"); file.copy(p, file) })

    # ---- B. Shorts Studio ---------------------------------------------------
    status <- reactive({ input$ss_check; st$ss_installed; list(tools = ss_tools_status(), skills = ss_skills_installed()) })

    output$ss_status <- renderUI({
      s <- status()
      t <- s$tools
      st_of <- function(ok) if (ok) "ok" else "off"
      tagList(
        tb_check("Claude Code", st_of(nzchar(t$claude)), if (nzchar(t$claude)) sprintf("<code>%s</code>", t$claude) else "Install from code.claude.com, then run <code>claude</code> once to sign in"),
        tb_check("Node.js 20+", st_of(nzchar(t$node) && nzchar(t$npx)), if (nzchar(t$node)) "node and npx found" else "<code>winget install OpenJS.NodeJS.LTS</code>"),
        tb_check("Git", st_of(nzchar(t$git)), if (nzchar(t$git)) "found" else "<code>winget install Git.Git</code>"),
        tb_check("Python 3", st_of(nzchar(t$python)), "Used by the captions skill"),
        tb_check("ffmpeg", st_of(nzchar(t$ffmpeg)), if (nzchar(t$ffmpeg)) "found" else "<code>winget install Gyan.FFmpeg</code>"),
        tb_divider("Skills"),
        lapply(seq_along(s$skills), function(i) tb_check(names(SS_SKILLS)[i], st_of(isTRUE(s$skills[[i]])),
          if (isTRUE(s$skills[[i]])) sprintf("<code>%s</code> installed", SS_SKILLS[[i]]) else sprintf("<code>%s</code> not installed", SS_SKILLS[[i]]))))
    })

    ss_dest <- file.path(APP_DIR, "tools", "shorts-studio-skills")
    output$ss_cmds <- renderUI(tags$pre(class = "tb-pre", paste(ss_install_commands(ss_dest), collapse = "\n")))

    observeEvent(input$ss_install, {
      showModal(modalDialog(title = "Install the Shorts Studio skill pack?",
        p("This downloads the open-source pack from GitHub and runs its installer, which copies four skills into",
          tags$code(claude_skills_dir()), ". It runs these commands on this computer:"),
        tags$pre(class = "tb-pre", paste(ss_install_commands(ss_dest), collapse = "\n")),
        p(tags$small("Free. The installer stops rather than overwrite skills that already exist.")),
        footer = tagList(modalButton("Cancel"), actionButton(session$ns("ss_install_ok"), "Install", icon = icon("download"), class = "tb-btn tb-btn-primary"))))
    })
    observeEvent(input$ss_install_ok, {
      removeModal()
      tryCatch({
        job_submit(st, "ss_install", "Install Shorts Studio skills", spec = list(dest = ss_dest),
                   quote = quote_free(), provider = "local", model = "git+node", target = list(type = "ss_install"))
        showNotification("Installing in the background. See the Jobs tab.", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error"))
    })

    ss_quote <- reactive(quote_claude_code(input$ss_auth, num_or(input$ss_budget, 2)))
    output$ss_cost <- renderUI(tb_cost(ss_quote()))

    observeEvent(input$ss_run, {
      s <- status()
      if (!nzchar(s$tools$claude)) return(showNotification("Claude Code was not found. See the checklist on the left.", type = "error"))
      if (!isTRUE(s$skills[[input$ss_skill]])) showNotification("That skill does not look installed; Claude Code may not find it.", type = "warning")
      brief <- trimws(input$ss_brief %||% "")
      if (!nzchar(brief)) return(showNotification("Write a brief first.", type = "warning"))
      work <- file.path(SS_DIR, sprintf("%s_%s", input$ss_skill, format(Sys.time(), "%Y%m%d_%H%M%S")))
      q <- ss_quote()
      request_paid(st, q, sprintf("Run the %s skill with Claude Code (API key)", input$ss_skill), function() tryCatch({
        job_submit(st, "claude_code", sprintf("Shorts Studio: %s", input$ss_skill),
                   spec = list(skill = input$ss_skill, brief = brief, auth = input$ss_auth,
                               max_budget = num_or(input$ss_budget, 2), model = trimws(input$ss_model %||% ""),
                               allowed_tools = input$ss_tools, no_prompts = isTRUE(input$ss_no_prompts),
                               timeout_min = num_or(input$ss_timeout, 90), work_dir = work),
                   quote = q, provider = if (input$ss_auth == "api") "anthropic" else "claude-plan",
                   model = "claude-code", target = list(type = "claude_code"),
                   keys_needed = if (input$ss_auth == "api") "anthropic" else character())
        showNotification("Claude Code is working in the background. Progress is in the Jobs tab.", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error", duration = 10)))
    })

    output$ss_result <- renderUI({
      r <- st$ss_last
      if (is.null(r)) return(tb_empty("wand-magic-sparkles", "No skill run yet", "Run a skill: progress shows in the Jobs tab and the finished MP4 appears here."))
      tagList(
        if (nzchar(r$path %||% "") && file.exists(r$path)) tb_media(out_url(r$path), "video", vertical = TRUE, caption = tagList(tags$span("Shorts Studio"), tags$code(basename(r$path))))
        else tb_callout("Claude Code finished but no MP4 was found. Check the work folder below.", "warn"),
        tags$dl(class = "tb-kv", style = "margin-top:12px;", tags$dt("Work folder"), tags$dd(tags$code(r$work_dir %||% ""))),
        tags$details(class = "tb-details", tags$summary("Claude Code's summary"), tags$pre(class = "tb-pre", r$info %||% "")))
    })
  })
}
