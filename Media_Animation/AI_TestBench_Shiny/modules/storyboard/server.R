# modules/mod_storyboard.R
# ------------------------------------------------------------------
# The film pipeline:
#   1. Claude turns a story idea into a shot list (editable table) and a character description
#   2. A character reference image is generated (or uploaded)
#   3. A start frame is generated for each shot, using the character reference, so the
#      same person appears in every shot
#   4. Each shot is animated (image-to-video) in the background; bad shots are re-rolled
#   5. The Assembly tab joins the finished shots into one film
# ------------------------------------------------------------------

storyboard_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    refresh_projects <- function(selected = NULL) {
      updateSelectInput(session, "proj_pick", choices = list_projects(), selected = selected)
    }
    refresh_projects()

    observeEvent(st$free_first, {
      updateRadioButtons(session, "planner", selected = if (isTRUE(st$free_first)) "gemini" else "claude")
    }, once = TRUE)
    observe(updateSelectInput(session, "gemini_text_model", choices = st$models$gemini_text,
                              selected = isolate(input$gemini_text_model)))
    observeEvent(input$image_model, {
      sz <- image_sizes_for(input$image_model)
      updateSelectInput(session, "frame_size", choices = sz, selected = if (isTRUE(isolate(input$frame_size) %in% sz)) isolate(input$frame_size) else "1K")
    })
    extra_refs <- reactiveVal(character())
    observeEvent(input$extra_refs, {
      f <- input$extra_refs
      extra_refs(vapply(seq_len(nrow(f)), function(i) {
        d <- new_output_path("story_ref", tolower(tools::file_ext(f$name[i]))); file.copy(f$datapath[i], d, overwrite = TRUE); d
      }, ""))
    })
    output$extra_info <- renderUI({
      n <- length(extra_refs()); if (n == 0) return(NULL)
      tagList(tags$div(class = "tb-ref-strip", lapply(extra_refs(), function(p) tags$img(src = out_url(p)))),
              tags$div(class = "tb-note-line", sprintf("%d extra reference(s). Up to %d images in total go with each frame.", n, max_refs_for(input$image_model %||% ""))))
    })

    # model lists follow Settings > Refresh model lists
    observe(updateSelectInput(session, "claude_model", choices = st$models$claude,
                              selected = isolate(input$claude_model)))
    observe({
      ch <- if (identical(input$frame_provider, "openai")) st$models$openai_image else st$models$gemini_image
      updateSelectInput(session, "image_model", choices = ch)
    })

    # keep story inputs in shared state so projects save them
    observe({
      st$story <- list(idea = input$idea, style = input$style, total = input$total, n_shots = input$n_shots,
                       character = input$character, engine = input$engine, quality = input$quality,
                       aspect = input$aspect, i2v = input$i2v, audio = input$audio,
                       title = isolate(st$story$title) %||% "Untitled film")
    })

    observeEvent(st$project_loaded, {
      s <- st$story
      if (length(s) == 0) return()
      updateTextAreaInput(session, "idea", value = s$idea %||% "")
      updateTextAreaInput(session, "style", value = s$style %||% "")
      updateTextAreaInput(session, "character", value = s$character %||% "")
      updateSliderInput(session, "total", value = s$total %||% 60)
      updateSliderInput(session, "n_shots", value = s$n_shots %||% 12)
      updateSelectInput(session, "engine", selected = s$engine %||% "kling")
      updateRadioButtons(session, "quality", selected = s$quality %||% "draft")
      updateRadioButtons(session, "aspect", selected = s$aspect %||% "16:9")
      updateCheckboxInput(session, "i2v", value = isTRUE(s$i2v %||% TRUE))
      updateCheckboxInput(session, "audio", value = isTRUE(s$audio))
    }, ignoreInit = TRUE)

    output$title <- renderText(sprintf("%s \u00B7 double-click a cell to edit; select rows to act on them", st$story$title %||% "Untitled film"))

    output$hero_stats <- renderUI({
      s <- st$shots
      has <- function(p) nzchar(p) & file.exists(p)
      tagList(
        tags$div(class = "tb-hero-stat", tags$div(class = "tb-hero-stat-v", nrow(s)), tags$div(class = "tb-hero-stat-l", "shots")),
        tags$div(class = "tb-hero-stat", tags$div(class = "tb-hero-stat-v", sprintf("%d s", as.integer(sum(s$duration)))), tags$div(class = "tb-hero-stat-l", "length")),
        tags$div(class = "tb-hero-stat", tags$div(class = "tb-hero-stat-v", sprintf("%d/%d", sum(has(s$video_path)), nrow(s))), tags$div(class = "tb-hero-stat-l", "rendered")))
    })

    output$engine_note <- renderText({
      switch(input$engine,
        kling = "Kling 3.0: 3 to 15 s per shot, strong motion and faces.",
        wan = "Wan 2.2 (open-source): 1 to 10 s per shot, cheapest; 480p draft, 720p final.",
        omni = "Gemini Omni Flash: the model picks the clip length (about 8 s); up to 4K; sound included.")
    })

    engine_limits <- function(engine) switch(engine, kling = c(3, 15), wan = c(1, 10), omni = c(8, 8))

    # ---- projects ------------------------------------------------------

    observeEvent(input$save, {
      name <- safe_project_name(input$proj_name)
      save_project(st, file.path(PROJ_DIR, paste0(name, ".json")))
      refresh_projects(name)
      showNotification(sprintf("Saved project '%s'.", name), type = "message")
    })

    observeEvent(input$load, {
      name <- input$proj_pick
      if (!nzchar(name %||% "")) return(showNotification("No saved projects yet.", type = "warning"))
      ok <- tryCatch({ load_project(st, file.path(PROJ_DIR, paste0(name, ".json"))); TRUE },
                     error = function(e) { showNotification(conditionMessage(e), type = "error"); FALSE })
      if (ok) {
        updateTextInput(session, "proj_name", value = name)
        showNotification(sprintf("Loaded '%s'.", name), type = "message")
      }
    })

    observeEvent(input$new, {
      st$shots <- shots_empty(); st$character_ref <- ""
      s <- isolate(st$story); s$title <- "Untitled film"; st$story <- s
      updateTextAreaInput(session, "character", value = "")
      showNotification("Started a new storyboard. The spend ledger is kept.", type = "message")
    })

    # ---- 1. plan with Claude ------------------------------------------

    plan_quote <- reactive({
      if (identical(input$planner, "gemini")) return(quote_gemini_text())
      quote_claude(input$claude_model %||% "claude-sonnet-5-6", 1500, 4096, st$prices)
    })
    output$plan_cost <- renderUI(tb_cost(plan_quote()))

    observeEvent(input$plan, {
      use_gemini <- identical(input$planner, "gemini")
      key <- if (use_gemini) st$keys$gemini else st$keys$anthropic
      if (!nzchar(key)) return(showNotification(sprintf("Add your %s key in Settings first.", if (use_gemini) "Gemini" else "Anthropic"), type = "error"))
      lim <- engine_limits(input$engine)
      n <- input$n_shots
      total <- if (identical(input$engine, "omni")) n * 8 else input$total
      req_txt <- shot_plan_request(input$idea, total, n, input$style, lim[1], lim[2])
      q <- plan_quote()
      model <- if (use_gemini) input$gemini_text_model else input$claude_model
      run_plan <- function() {
        res <- withProgress(message = "Planning the shots...", value = 0.5, {
          run_paid_call(st, if (use_gemini) "gemini" else "anthropic", model, "text", 1, q$usd, function() {
            r <- if (use_gemini) gemini_text(key, model, req_txt, SHOT_PLAN_SYSTEM, 4096, 0.7)
                 else claude_chat(key, model, list(list(role = "user", content = req_txt)), SHOT_PLAN_SYSTEM, 4096, 0.7)
            list(value = r, credits = r$input_tokens + r$output_tokens,
                 cost = if (use_gemini) 0 else est_claude_cost(r$input_tokens, r$output_tokens, st$prices, model))
          })
        })
        if (!res$ok) return(showNotification(res$msg, type = "error", duration = 12))
        plan <- tryCatch(parse_shot_plan(res$value$text, lim[1], lim[2]),
                         error = function(e) { showNotification(conditionMessage(e), type = "error", duration = 12); NULL })
        if (is.null(plan)) return()
        st$shots <- shots_from_plan(plan$shots)
        s <- isolate(st$story); s$title <- plan$title; st$story <- s
        if (nzchar(plan$character)) updateTextAreaInput(session, "character", value = plan$character)
        showNotification(sprintf("Planned %d shots, %d s in total.", nrow(plan$shots), sum(plan$shots$duration)), type = "message")
      }
      request_paid(st, q, sprintf("Plan %d shots with %s", n, model), run_plan)
    })

    # ---- table ---------------------------------------------------------

    display <- reactive({
      s <- st$shots
      tick <- function(ok) ifelse(ok, '<span class="tb-chip ok">\u2713</span>', '<span class="tb-chip idle">\u2013</span>')
      data.frame(Shot = s$n, Seconds = s$duration, Camera = s$camera, Action = s$action,
                 Prompt = s$prompt, Status = vapply(s$status, tb_status_chip, ""),
                 Frame = tick(nzchar(s$frame_path) & file.exists(s$frame_path)),
                 Video = tick(nzchar(s$video_path) & file.exists(s$video_path)),
                 stringsAsFactors = FALSE)
    })
    editable_cols <- c("Seconds" = "duration", "Camera" = "camera", "Action" = "action", "Prompt" = "prompt")

    output$shots <- renderDT({
      datatable(isolate(display()), rownames = FALSE, selection = "multiple", escape = c(3, 4, 5),
                class = "tb-dt compact hover",
                editable = list(target = "cell", disable = list(columns = c(0, 5, 6, 7))),
                options = list(pageLength = 20, dom = "tp", autoWidth = FALSE,
                               language = list(emptyTable = "No shots yet. Plan them on the Plan tab, or add one."),
                               ordering = FALSE,
                               columnDefs = list(list(width = "36%", targets = 4), list(width = "13%", targets = c(2, 3)),
                                                 list(className = "dt-center", targets = c(0, 1, 6, 7)))))
    })
    proxy <- dataTableProxy("shots")
    observe(replaceData(proxy, display(), rownames = FALSE, resetPaging = FALSE, clearSelection = "none"))

    observeEvent(input$shots_cell_edit, {
      e <- input$shots_cell_edit
      col_name <- names(display())[e$col + 1]
      field <- editable_cols[[col_name]]
      if (is.null(field)) return()
      s <- st$shots
      if (field == "duration") {
        v <- suppressWarnings(as.numeric(e$value))
        lim <- engine_limits(input$engine)
        if (is.na(v)) return(showNotification("Seconds must be a number.", type = "warning"))
        s$duration[e$row] <- max(lim[1], min(lim[2], round(v)))
      } else {
        s[[field]][e$row] <- as.character(e$value)
      }
      st$shots <- s
    })

    observeEvent(input$add, {
      s <- st$shots
      n <- if (nrow(s)) max(s$n) + 1L else 1L
      new <- shots_from_plan(data.frame(n = n, duration = 5, camera = "static medium shot",
                                        action = "", prompt = "Describe the shot", stringsAsFactors = FALSE))
      st$shots <- rbind(s, new)
    })

    observeEvent(input$delete, {
      i <- input$shots_rows_selected
      if (length(i) == 0) return(showNotification("Select the shots to delete.", type = "warning"))
      s <- st$shots[-i, , drop = FALSE]
      if (nrow(s)) s$n <- seq_len(nrow(s))
      st$shots <- s
    })

    target_rows <- function(need) {
      s <- st$shots
      sel <- input$shots_rows_selected
      if (length(sel)) return(sel)
      which(need(s))
    }

    busy_ids <- function() {
      j <- st$jobs
      ids <- vapply(j, function(x) if (x$status %in% ACTIVE_STATES && !is.null(x$target$shot_id)) x$target$shot_id else "", "")
      ids[nzchar(ids)]
    }

    # ---- 2. character reference ---------------------------------------

    full_char <- function() trimws(input$character %||% "")

    observeEvent(input$make_ref, {
      ch <- full_char()
      if (!nzchar(ch)) return(showNotification("Write or plan a character description first.", type = "warning"))
      prompt <- paste("Character reference sheet, full body and clear face, neutral pose, plain studio background:",
                      ch, "Style:", input$style)
      request_paid(st, frame_quote(1), "Character reference image", function()
        submit_image(prompt, references = character(), target = list(type = "character"),
                     label = "Character reference", prefix = "character_ref"))
    })

    observeEvent(input$upload_ref, {
      f <- input$upload_ref
      ext <- tolower(tools::file_ext(f$name))
      dest <- new_output_path("character_upload", if (nzchar(ext)) ext else "png")
      file.copy(f$datapath, dest, overwrite = TRUE)
      st$character_ref <- dest
      showNotification("Reference image saved and will be used for start frames.", type = "message")
    })

    output$ref_preview <- renderUI({
      u <- out_url(st$character_ref)
      if (is.null(u)) return(tb_empty("user-astronaut", "No character reference yet",
        "Generate one from the description, or upload a photo or drawing. Every start frame is made with it attached."))
      tb_media(u, "image", caption = tagList(tags$span("Character reference"), tags$code(basename(st$character_ref))))
    })

    frame_quote <- function(n = 1) quote_image(input$frame_provider, st$prices, input$image_model %||% "", input$frame_size %||% "1K", n)

    submit_image <- function(prompt, references, target, label, prefix) {
      provider <- input$frame_provider
      refs <- if (provider == "gemini") utils::head(c(references, extra_refs()), max_refs_for(input$image_model)) else character()
      tryCatch(job_submit(st, "image", label,
        spec = list(provider = provider, model = input$image_model, prompt = prompt,
                    aspect = input$aspect, quality = "high", size = input$frame_size %||% "1K",
                    references = refs, prefix = prefix),
        quote = frame_quote(1), provider = provider, model = input$image_model,
        target = target, keys_needed = provider),
        error = function(e) { showNotification(conditionMessage(e), type = "error", duration = 10); NULL })
    }

    # ---- 4. start frames ----------------------------------------------

    observeEvent(input$frames, {
      s <- st$shots
      if (nrow(s) == 0) return(showNotification("Plan or add shots first.", type = "warning"))
      rows <- target_rows(function(s) !(nzchar(s$frame_path) & file.exists(s$frame_path)))
      rows <- rows[!s$id[rows] %in% busy_ids()]
      if (length(rows) == 0) return(showNotification("Every shot already has a start frame. Select shots to redo them.", type = "message"))
      refs <- if (nzchar(st$character_ref) && file.exists(st$character_ref)) st$character_ref else character()
      if (length(refs) == 0 && input$frame_provider == "gemini")
        showNotification("No character reference yet, so faces may vary between shots.", type = "warning")
      do_frames <- function() {
        s <- st$shots
        n_ok <- 0
        for (i in rows) {
          prompt <- paste("Cinematic film still, first frame of the shot.", s$prompt[i],
                          "Camera:", s$camera[i], "Character:", full_char(), "Style:", input$style)
          id <- submit_image(prompt, refs, list(type = "shot_frame", shot_id = s$id[i]),
                             sprintf("Start frame, shot %d", s$n[i]), sprintf("frame_shot%02d", s$n[i]))
          if (is.null(id)) break
          n_ok <- n_ok + 1
          s$status[i] <- "frame queued"
        }
        st$shots <- s
        if (n_ok) showNotification(sprintf("Queued %d start frame(s).", n_ok), type = "message")
      }
      request_paid(st, frame_quote(length(rows)), sprintf("%d start frame(s) with %s at %s", length(rows),
                   input$image_model, input$frame_size %||% "1K"), do_frames)
    })

    # ---- 5. render ------------------------------------------------------

    shot_seconds <- function(d) { lim <- engine_limits(input$engine); max(lim[1], min(lim[2], d)) }

    queue_renders <- function(rows) {
      s <- st$shots
      rows <- rows[!s$id[rows] %in% busy_ids()]
      if (length(rows) == 0) return(showNotification("Nothing to render (shots may already be rendering).", type = "message"))
      engine <- input$engine
      res <- quality_preset(engine, input$quality)
      qs <- lapply(rows, function(i) quote_video(engine, shot_seconds(s$duration[i]), st$prices, res, input$audio))
      request_paid(st, quote_sum(qs), sprintf("Render %d shot(s) with %s (%s)", length(rows), engine, res),
                   function() do_renders(rows, engine, res))
    }

    do_renders <- function(rows, engine, res) {
      s <- st$shots
      n_ok <- 0
      for (i in rows) {
        has_frame <- nzchar(s$frame_path[i]) && file.exists(s$frame_path[i])
        start <- if (isTRUE(input$i2v) && has_frame) s$frame_path[i] else NULL
        secs <- shot_seconds(s$duration[i])
        prompt <- paste(s$prompt[i], "Camera:", s$camera[i], "Style:", input$style)
        spec <- list(engine = engine, prompt = prompt, seconds = secs, aspect = input$aspect,
                     resolution = res, audio = isTRUE(input$audio), start_image = start,
                     endpoints = isolate(st$endpoints), model = st$models$omni_video[1])
        id <- tryCatch(job_submit(st, "video", sprintf("Shot %d (%s%s)", s$n[i], engine, if (is.null(start)) "" else ", from frame"),
                                  spec, quote = quote_video(engine, secs, st$prices, res, input$audio),
                                  provider = if (engine == "omni") "gemini" else "fal",
                                  model = engine, units = secs,
                                  target = list(type = "shot_video", shot_id = s$id[i]),
                                  keys_needed = if (engine == "omni") "gemini" else "fal"),
                       error = function(e) { showNotification(conditionMessage(e), type = "error", duration = 12); NULL })
        if (is.null(id)) break
        n_ok <- n_ok + 1
        s$status[i] <- "render queued"
      }
      st$shots <- s
      if (n_ok) showNotification(sprintf("Queued %d render(s). Progress is in the Jobs tab.", n_ok), type = "message")
      if (isTRUE(input$i2v) && any(!(nzchar(s$frame_path[rows]) & file.exists(s$frame_path[rows]))))
        showNotification("Some shots had no start frame, so they were rendered from text only.", type = "warning")
    }

    observeEvent(input$render, {
      if (nrow(st$shots) == 0) return(showNotification("Plan or add shots first.", type = "warning"))
      queue_renders(target_rows(function(s) !(nzchar(s$video_path) & file.exists(s$video_path))))
    })

    observeEvent(input$reroll, {
      i <- input$shots_rows_selected
      if (length(i) == 0) return(showNotification("Select the shots to re-roll.", type = "warning"))
      queue_renders(i)
    })

    output$cost_line <- renderUI({
      s <- st$shots
      if (nrow(s) == 0) return(NULL)
      res <- quality_preset(input$engine, input$quality)
      missing <- !(nzchar(s$video_path) & file.exists(s$video_path))
      secs <- vapply(s$duration, shot_seconds, 0)
      vq <- quote_sum(lapply(secs[missing], function(x) quote_video(input$engine, x, st$prices, res, input$audio)))
      nf <- sum(!(nzchar(s$frame_path) & file.exists(s$frame_path)))
      fq <- frame_quote(nf)
      tagList(
        tb_kpi_row(
          tb_kpi(sum(missing), "Renders to do", sprintf("%s s of %s%s", fmt_n(vq$credits), input$engine, if (res == "auto") "" else paste(" at", res)), icon_name = "film"),
          tb_kpi(fmt_usd(vq$usd), "Render cost", "estimate, before re-rolls", icon_name = "coins"),
          tb_kpi(nf, "Frames to make", sprintf("%s at %s", if (nf) fmt_usd(fq$usd) else "$0.00", input$frame_size %||% "1K"), icon_name = "image")),
        tb_callout(sprintf("Still to spend: <b>about %s</b>. Assembly, captions and local finishing are free.", fmt_usd(vq$usd + (if (nf) fq$usd else 0))), "info"))
    })

    # ---- visual storyboard strip ------------------------------------------

    output$strip <- renderUI({
      s <- st$shots
      if (nrow(s) == 0) return(tb_empty("clapperboard", "No shots yet", "Plan the film on the <b>Plan</b> tab, or add shots by hand."))
      sel <- input$shots_rows_selected
      tags$div(class = "tb-thumbs", lapply(seq_len(nrow(s)), function(i) {
        has_v <- nzchar(s$video_path[i]) && file.exists(s$video_path[i])
        has_f <- nzchar(s$frame_path[i]) && file.exists(s$frame_path[i])
        tags$div(class = paste("tb-thumb", if (i %in% sel) "on"), title = s$prompt[i],
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", session$ns("pick_shot"), i),
          if (has_v) tags$video(src = out_url(s$video_path[i]), muted = NA, preload = "metadata")
          else if (has_f) tags$img(src = out_url(s$frame_path[i]))
          else tags$div(style = "height:100%;display:flex;align-items:center;justify-content:center;color:#64748B;font-size:12px;padding:8px;text-align:center;", s$camera[i]),
          tags$span(class = "tb-thumb-b", if (has_v) "VIDEO" else if (has_f) "FRAME" else "PLAN"),
          tags$span(class = "tb-thumb-l", sprintf("Shot %d \u00B7 %ds", s$n[i], as.integer(s$duration[i]))))
      }))
    })
    observeEvent(input$pick_shot, selectRows(proxy, input$pick_shot))

    # ---- preview of the selected shot ----------------------------------

    sel_row <- reactive({
      i <- input$shots_rows_selected
      if (length(i) == 0) return(NULL)
      s <- st$shots
      if (i[length(i)] > nrow(s)) return(NULL)
      s[i[length(i)], ]
    })

    output$sel_frame <- renderUI({
      r <- sel_row()
      if (is.null(r)) return(tb_empty("hand-pointer", "Select a shot", "Click a row or a card in the strip to preview its frame and video."))
      u <- out_url(r$frame_path)
      if (is.null(u)) tb_empty("image", sprintf("Shot %d has no start frame", r$n), "Generate start frames to animate from them.")
      else tb_media(u, "image", caption = tagList(tags$span(sprintf("Start frame \u00B7 shot %d", r$n)), tags$code(basename(r$frame_path))))
    })

    output$sel_video <- renderUI({
      r <- sel_row()
      if (is.null(r)) return(NULL)
      u <- out_url(r$video_path)
      if (is.null(u)) tb_empty("film", sprintf("Shot %d is not rendered yet", r$n), htmltools::htmlEscape(r$status))
      else tb_media(u, "video", caption = tagList(tags$span(sprintf("Shot %d \u00B7 %d s", r$n, as.integer(r$duration))), tags$code(basename(r$video_path))))
    })
  })
}
