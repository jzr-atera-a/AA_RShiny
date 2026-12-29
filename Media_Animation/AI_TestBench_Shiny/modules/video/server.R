# modules/mod_video.R - single-shot video tester: Kling 3.0, Wan 2.2 or Gemini Omni Flash,
# text-to-video or image-to-video. Runs in the background; see the Jobs tab for progress.

video_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    observeEvent(input$engine, {
      updateSelectInput(session, "seconds", choices = engine_durations(input$engine),
                        selected = if (input$engine == "kling") "5" else if (input$engine == "wan") "5" else "8")
      updateSelectInput(session, "resolution", choices = engine_resolutions(input$engine),
                        selected = quality_preset(input$engine, "draft"))
    }, ignoreInit = FALSE)

    observeEvent(input$from_claude, {
      if (nzchar(st$handoff)) updateTextAreaInput(session, "prompt", value = st$handoff)
      else showNotification("Nothing from Claude yet.", type = "warning")
    })

    observeEvent(input$start_upload, {
      f <- input$start_upload
      d <- new_output_path("start_frame", tolower(tools::file_ext(f$name)))
      file.copy(f$datapath, d, overwrite = TRUE)
      st$start_frame <- d
    })

    output$start_preview <- renderUI({
      u <- out_url(st$start_frame %||% "")
      if (is.null(u)) tb_empty("image", "No start frame", "Upload one, or press <b>Start frame for Video</b> on the Image page.")
      else tb_media(u, "image", caption = tagList(tags$span("Start frame"), tags$code(basename(st$start_frame))))
    })

    secs <- reactive(as.numeric(input$seconds %||% 5))

    vquote <- reactive(quote_video(input$engine, secs(), st$prices, input$resolution %||% "720p", input$audio))
    output$cost_est <- renderUI(tb_cost(vquote()))

    observeEvent(input$generate, {
      prompt <- trimws(input$prompt %||% "")
      if (!nzchar(prompt)) return(showNotification("Please enter a prompt.", type = "error"))
      engine <- input$engine
      start <- NULL
      if (identical(input$mode, "i2v")) {
        start <- st$start_frame %||% ""
        if (!nzchar(start) || !file.exists(start)) return(showNotification("Choose a start frame first.", type = "warning"))
      }
      res <- input$resolution %||% "720p"
      q <- vquote()
      request_paid(st, q, sprintf("Render a %s s %s video", secs(), engine), function() tryCatch({
        job_submit(st, "video", sprintf("Video test (%s, %s)", engine, if (is.null(start)) "text" else "from image"),
                   spec = list(engine = engine, prompt = prompt, seconds = secs(), aspect = input$aspect,
                               resolution = res, audio = isTRUE(input$audio), start_image = start,
                               endpoints = isolate(st$endpoints), model = st$models$omni_video[1]),
                   quote = q,
                   provider = if (engine == "omni") "gemini" else "fal", model = engine, units = secs(),
                   target = list(type = "video_tab"), keys_needed = if (engine == "omni") "gemini" else "fal")
        showNotification("Render queued. You can keep working; progress is in the Jobs tab.", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error", duration = 12)))
    })

    output$player <- renderUI({
      u <- out_url(st$last_video)
      if (is.null(u)) return(tb_empty("film", "No video yet", "Renders run in the background; follow them in the Jobs tab. The newest result plays here.", tall = TRUE))
      tb_media(u, "video", caption = tagList(tags$span("Latest render"), tags$code(basename(st$last_video))))
    })

    output$meta <- renderUI({
      p <- st$last_video
      if (!nzchar(p)) return(NULL)
      NULL
    })

    output$download <- downloadHandler(
      filename = function() { p <- isolate(st$last_video); if (nzchar(p)) basename(p) else "video.mp4" },
      content = function(file) { p <- isolate(st$last_video); if (!nzchar(p)) stop("Nothing yet"); file.copy(p, file) }
    )
  })
}
