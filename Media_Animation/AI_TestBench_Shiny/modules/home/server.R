# modules/home/server.R - Studio overview

home_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    observeEvent(input$open_assembly, updateTabItems(session$rootScope(), "nav", "assembly"))
    observeEvent(input$open_settings, updateTabItems(session$rootScope(), "nav", "settings"))

    shots_info <- reactive({
      s <- st$shots
      has <- function(p) nzchar(p) & file.exists(p)
      list(n = nrow(s), secs = sum(s$duration), frames = sum(has(s$frame_path)), videos = sum(has(s$video_path)))
    })

    output$hero_stats <- renderUI({
      si <- shots_info()
      tagList(
        tags$div(class = "tb-hero-stat", tags$div(class = "tb-hero-stat-v", si$n), tags$div(class = "tb-hero-stat-l", "shots planned")),
        tags$div(class = "tb-hero-stat", tags$div(class = "tb-hero-stat-v", sprintf("%d s", as.integer(si$secs))), tags$div(class = "tb-hero-stat-l", "film length")))
    })

    output$kpis <- renderUI({
      spent <- spent_total(st$ledger); cap <- st$budget; reserved <- reserved_total(st$jobs)
      led <- st$ledger
      paid <- sum(led$cost_usd > 0); free <- sum(led$status == "ok" & led$cost_usd == 0)
      n_out <- length(list.files(OUT_DIR, pattern = "\\.(mp4|png|jpg|jpeg|webp|wav|mp3)$", ignore.case = TRUE))
      si <- shots_info()
      tb_kpi_row(
        tb_kpi(fmt_usd(spent), "Spent this session", sprintf("of %s budget \u00B7 %s reserved", fmt_usd(cap, 0), fmt_usd(reserved)), "#4F46E5", "wallet"),
        tb_kpi(active_jobs(st$jobs), "Jobs rendering", sprintf("%d finished this session", sum(vapply(st$jobs, function(j) j$status == "done", TRUE))), "#0284C7", "layer-group"),
        tb_kpi(sprintf("%d / %d", si$videos, si$n), "Shots rendered", sprintf("%d start frames ready", si$frames), "#7C3AED", "film"),
        tb_kpi(sprintf("%d free \u00B7 %d paid", free, paid), "Requests", "free requests cost nothing", "#059669", "leaf"),
        tb_kpi(n_out, "Files in outputs", "images, clips, voice and films", "#0D9488", "folder-open"))
    })

    output$pipeline <- renderUI({
      si <- shots_info()
      has <- function(p) nzchar(p %||% "") && file.exists(p)
      done <- c(plan = si$n > 0, char = has(st$character_ref), frames = si$n > 0 && si$frames == si$n,
                render = si$n > 0 && si$videos == si$n, cut = has(st$last_cut), finish = has(st$last_finished), short = has(st$last_short))
      first_todo <- names(done)[!done][1]
      state <- function(k) if (done[[k]]) "done" else if (identical(k, first_todo)) "active" else "todo"
      tb_steps(list(
        list(label = "Plan shots", sub = if (si$n) sprintf("%d shots, %d s", si$n, as.integer(si$secs)) else "Claude or free Gemini", state = state("plan"), tab = "storyboard"),
        list(label = "Lock the character", sub = "Nano Banana reference", state = state("char"), tab = "storyboard"),
        list(label = "Start frames", sub = sprintf("%d of %d", si$frames, si$n), state = state("frames"), tab = "storyboard"),
        list(label = "Render shots", sub = sprintf("%d of %d in the background", si$videos, si$n), state = state("render"), tab = "storyboard"),
        list(label = "Assemble", sub = "Crossfades, music, 1080p-4K", state = state("cut"), tab = "assembly"),
        list(label = "Finish", sub = "Upscale or smooth motion", state = state("finish"), tab = "assembly"),
        list(label = "Vertical short", sub = "Voice and captions", state = state("short"), tab = "shorts")))
    })

    output$gallery <- renderUI({
      st$jobs; st$last_image; st$last_cut
      f <- recent_outputs(8)
      if (length(f) == 0) return(tb_empty("photo-film", "Nothing generated yet",
        "Your images, shots, films and shorts appear here. Start with a storyboard or a single image."))
      tags$div(class = "tb-thumbs", lapply(f, function(p) {
        is_vid <- grepl("\\.mp4$", p, ignore.case = TRUE)
        tags$div(class = "tb-thumb", title = basename(p),
          if (is_vid) tags$video(src = out_url(p), muted = NA, preload = "metadata") else tags$img(src = out_url(p)),
          tags$span(class = "tb-thumb-b", if (is_vid) "VIDEO" else "IMAGE"),
          tags$span(class = "tb-thumb-l", format(file.mtime(p), "%d %b %H:%M")))
      }))
    })

    output$ready <- renderUI({
      r <- readiness(st)
      row <- function(label, ok, on_txt, off_txt, warn = FALSE) tb_check(label, if (ok) "ok" else if (warn) "warn" else "off", if (ok) on_txt else off_txt)
      tagList(
        row("Claude (Anthropic)", r$anthropic, "Key loaded", "Optional: add ANTHROPIC_API_KEY for Claude planning and chat"),
        row("Google Gemini", r$gemini, "Key loaded: Nano Banana, free planner, Omni video", "Recommended: images, the free planner and Omni video"),
        row("fal.ai", r$fal, "Key loaded: Kling, Wan, upscaling, RIFE", "Recommended: Kling and Wan video, upscaling"),
        row("ElevenLabs", r$elevenlabs, "Key loaded", "Optional: the built-in voice is free"),
        row("ffmpeg", r$ffmpeg, "Found: assembly, shorts and local finishing", "Needed for assembly and shorts: <code>winget install Gyan.FFmpeg</code>", warn = TRUE),
        row("Built-in voice", r$voice, "Available for free voiceovers", "Not found: use ElevenLabs or no voice"))
    })
  })
}
