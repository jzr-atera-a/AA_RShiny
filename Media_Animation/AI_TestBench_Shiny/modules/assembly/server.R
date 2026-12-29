# modules/mod_assembly.R
# ------------------------------------------------------------------
# Join shots into one film with ffmpeg (crossfades, fades, music, 720p to 4K export),
# then optionally finish it: fal.ai Real-ESRGAN upscaling or RIFE frame interpolation
# (hosted, no GPU), or free local ffmpeg equivalents (CPU, slower).
# ------------------------------------------------------------------

assembly_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    ff <- reactive(ffmpeg_bin(st$ffmpeg))

    output$ffmpeg_status <- renderUI({
      b <- ff()
      if (nzchar(b)) tb_check("ffmpeg ready", "ok", sprintf("<code>%s</code>", b))
      else tb_callout("ffmpeg was not found. On Windows run <code>winget install Gyan.FFmpeg</code>, restart R, or set its path in Settings.", "warn")
    })

    refresh_files <- function() {
      v <- output_videos()
      updateSelectizeInput(session, "files", choices = v, selected = isolate(input$files), server = FALSE)
      cur <- isolate(input$fin_input)
      fin_choices <- v
      updateSelectInput(session, "fin_input", choices = fin_choices,
                        selected = if (!is.null(cur) && cur %in% fin_choices) cur else
                          (if (nzchar(st$last_cut) && file.exists(st$last_cut)) st$last_cut else NULL))
    }
    observeEvent(input$refresh, refresh_files())
    # refresh when any job finishes (new files appear)
    observe({
      j <- st$jobs
      sum(vapply(j, function(x) identical(x$status, "done"), logical(1)))
      refresh_files()
    })

    music_path <- reactiveVal("")
    observeEvent(input$music, {
      f <- input$music
      dest <- new_output_path("music", tolower(tools::file_ext(f$name)))
      file.copy(f$datapath, dest, overwrite = TRUE)
      music_path(dest)
    })

    clip_list <- function() {
      if (identical(input$source, "story")) {
        s <- st$shots
        p <- s$video_path[nzchar(s$video_path) & file.exists(s$video_path)]
        if (nrow(s) > 0 && length(p) < nrow(s))
          showNotification(sprintf("%d of %d shots have no video yet; they are skipped.", nrow(s) - length(p), nrow(s)), type = "warning")
        p
      } else {
        input$files %||% character()
      }
    }

    observeEvent(input$export, {
      if (!nzchar(ff())) return(showNotification("ffmpeg is needed for assembly. See the note at the top of this panel.", type = "error"))
      clips <- clip_list()
      if (length(clips) == 0) return(showNotification("No clips to assemble yet.", type = "warning"))
      size <- output_size(input$res, isolate(st$story$aspect) %||% "16:9")
      opts <- list(width = size[1], height = size[2], fps = as.integer(input$fps), xfade = input$xfade,
                   keep_audio = input$keep_audio, music = music_path(), music_volume = input$music_vol,
                   music_fade = 1.5, fade_ends = input$fade_ends, crf = input$crf)
      tryCatch({
        job_submit(st, "assemble", sprintf("Assemble %d clips at %s", length(clips), input$res),
                   spec = list(clips = as.list(clips), opts = opts, ffmpeg = ff()),
                   est = 0, provider = "local", model = "ffmpeg", units = length(clips),
                   target = list(type = "cut"))
        showNotification("Export started in the background.", type = "message")
      }, error = function(e) showNotification(conditionMessage(e), type = "error"))
    })

    # ---- finishing --------------------------------------------------------

    fin_estimate <- reactive({
      path <- input$fin_input
      if (is.null(path) || !nzchar(path) || !file.exists(path)) return(NULL)
      info <- tryCatch(probe_clip(ffprobe_bin(ff()), path), error = function(e) NULL)
      w <- info$width %||% 1920; h <- info$height %||% 1080; d <- info$duration %||% 60
      if (is.na(w)) w <- 1920; if (is.na(h)) h <- 1080; if (is.na(d)) d <- 60
      q <- switch(input$method,
        upscale = quote_upscale(w, h, d, as.numeric(input$fps), as.numeric(input$scale), st$prices),
        rife = list(usd = st$prices$rife_per_clip, credits = 1, unit = "clip", free = FALSE, note = "fal.ai RIFE (price is an assumption)"),
        quote_free("ffmpeg on this computer"))
      list(w = w, h = h, d = d, cost = q$usd, quote = q)
    })

    output$fin_cost <- renderUI({
      e <- fin_estimate()
      if (is.null(e)) return(tb_callout("Export a film first, or pick any video from outputs.", "info"))
      dims <- sprintf("%.0f s of %d \u00D7 %d video", e$d, e$w, e$h)
      if (input$method %in% c("local_upscale", "local_interp"))
        return(tb_cost(quote_free(paste0("Runs on this computer's CPU: ", dims, if (input$method == "local_interp") ". Expect several minutes." else "."))))
      q <- e$quote; q$note <- paste0(q$note, " \u00B7 ", dims)
      tb_cost(q)
    })

    observeEvent(input$finish, {
      path <- input$fin_input
      if (is.null(path) || !file.exists(path)) return(showNotification("Pick a video to finish.", type = "warning"))
      e <- fin_estimate()
      m <- input$method
      go <- function() { res <- tryCatch({
        if (m %in% c("upscale", "rife")) {
          remote <- if (identical(path, st$last_finished)) st$last_finished_remote else ""
          job_submit(st, m, sprintf("%s %s", if (m == "upscale") "Upscale" else "RIFE", basename(path)),
                     spec = list(input = path, remote_url = remote, scale = as.numeric(input$scale),
                                 endpoints = isolate(st$endpoints)),
                     quote = e$quote, provider = "fal", model = m, units = e$d,
                     target = list(type = "finished"), keys_needed = "fal")
        } else {
          if (!nzchar(ff())) stop("ffmpeg is needed for local finishing.", call. = FALSE)
          job_submit(st, "local_finish", sprintf("Local %s %s", sub("local_", "", m), basename(path)),
                     spec = list(input = path, method = if (m == "local_upscale") "upscale" else "interpolate",
                                 scale = as.numeric(input$scale), fps = as.integer(input$interp_fps), ffmpeg = ff()),
                     est = 0, provider = "local", model = "ffmpeg", units = e$d, target = list(type = "finished"))
        }
        TRUE
      }, error = function(err) { showNotification(conditionMessage(err), type = "error", duration = 10); FALSE })
      if (isTRUE(res)) showNotification("Finishing pass started in the background.", type = "message") }
      request_paid(st, e$quote, sprintf("Finishing pass: %s", m), go)
    })

    # ---- players and downloads --------------------------------------------

    player <- function(path) {
      u <- out_url(path)
      if (is.null(u)) return(tb_empty("film", "Nothing yet", "Results play here as soon as the background job finishes."))
      tb_media(u, "video", caption = tagList(tags$span(format(file.mtime(path), "%d %b %Y %H:%M")), tags$code(basename(path))))
    }
    output$cut_player <- renderUI(player(st$last_cut))
    output$fin_player <- renderUI(player(st$last_finished))

    dl <- function(get_path) downloadHandler(
      filename = function() { p <- get_path(); if (nzchar(p)) basename(p) else "video.mp4" },
      content = function(file) { p <- get_path(); if (!nzchar(p) || !file.exists(p)) stop("Nothing to download yet"); file.copy(p, file) }
    )
    output$dl_cut <- dl(function() isolate(st$last_cut))
    output$dl_fin <- dl(function() isolate(st$last_finished))
  })
}
