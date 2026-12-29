# R/jobs.R
# ------------------------------------------------------------------
# Background jobs. Each render runs in its own R process (callr), so the app stays
# responsive while videos render, and several shots can render at once.
#
#   job_submit()   checks the budget (including money reserved by queued jobs) and queues
#   jobs_poll()    called every 1.5 s: starts queued jobs up to the limit, reads progress,
#                  collects results, logs cost, writes the result where it belongs
#   job_cancel()   stops the local process (the provider may still bill a started render)
#
# Keys are passed to the worker as environment variables, never written to disk.
# ------------------------------------------------------------------

API_FILES <- c("R/providers.R", "R/costs.R", "R/http.R", "R/api_claude.R", "R/api_openai.R",
               "R/api_gemini.R", "R/api_fal.R", "R/ffmpeg.R", "R/voice.R", "R/captions.R",
               "R/shorts_studio.R", "R/jobs.R")

# ---- worker (runs in the background R process) ------------------------

# Self-contained: callr runs this function in a fresh R session, so it loads the code itself.
job_worker <- function(spec, app_dir, status_file) {
  setwd(app_dir)
  for (f in c("R/providers.R", "R/costs.R", "R/http.R", "R/api_claude.R", "R/api_openai.R",
              "R/api_gemini.R", "R/api_fal.R", "R/ffmpeg.R", "R/voice.R", "R/captions.R",
              "R/shorts_studio.R", "R/jobs.R")) source(f, local = FALSE)
  report <- function(msg) try(writeLines(msg, status_file), silent = TRUE)
  run_job_spec(spec, report)
}

key_for <- function(provider) {
  k <- Sys.getenv(KEY_ENV_VARS[[provider]])
  if (!nzchar(k)) stop("No ", PROVIDER_LABELS[[provider]], " key available to the background job", call. = FALSE)
  k
}

# Dispatch one job. Returns list(path, remote_url, info). Also used directly in tests.
run_job_spec <- function(spec, report = function(msg) NULL) {
  out_dir <- spec$out_dir
  switch(spec$kind,

    mock = {
      report("mock job running")
      Sys.sleep(spec$sleep %||% 1)
      if (isTRUE(spec$fail)) stop("mock failure", call. = FALSE)
      path <- new_output_path("mock", "txt", out_dir)
      writeLines("ok", path)
      list(path = path, remote_url = NULL, info = "mock")
    },

    image = {
      report(sprintf("Generating image with %s", spec$model))
      img <- if (identical(spec$provider, "openai")) {
        openai_image(key_for("openai"), spec$model, spec$prompt, spec$aspect, spec$quality %||% "medium")
      } else {
        gemini_image(key_for("gemini"), spec$model, spec$prompt, spec$aspect, spec$references %||% character(),
                     size = spec$size %||% "1K", edit_path = spec$edit_path %||% NULL)
      }
      path <- new_output_path(spec$prefix %||% "image", img$ext, out_dir)
      writeBin(img$bytes, path)
      list(path = path, remote_url = NULL, info = img$revised_prompt %||% "")
    },

    video = {
      path <- new_output_path(paste0(spec$engine, "_video"), "mp4", out_dir)
      start <- spec$start_image %||% NULL
      if (!is.null(start) && !file.exists(start)) start <- NULL
      if (identical(spec$engine, "omni")) {
        report("Gemini Omni Flash is rendering (one long request)")
        omni_generate(key_for("gemini"), spec$model, spec$prompt, spec$aspect, spec$resolution, path, start)
        return(list(path = path, remote_url = NULL, info = "omni"))
      }
      key <- key_for("fal")
      image_url <- NULL
      if (!is.null(start)) { report("Uploading start frame to fal.ai"); image_url <- fal_upload(key, start) }
      ep <- spec$endpoints
      if (identical(spec$engine, "kling")) {
        endpoint <- if (is.null(image_url)) ep$kling_t2v else ep$kling_i2v
        input <- kling_input(spec$prompt, spec$seconds, spec$aspect, spec$audio, image_url)
      } else {
        endpoint <- if (is.null(image_url)) ep$wan_t2v else ep$wan_i2v
        input <- wan_input(spec$prompt, spec$seconds, spec$aspect, spec$resolution, image_url)
      }
      res <- fal_run(key, endpoint, input, on_status = report)
      url <- parse_fal_video_url(res)
      report("Downloading video")
      download_file(url, path)
      list(path = path, remote_url = url, info = endpoint)
    },

    upscale = , rife = {
      key <- key_for("fal")
      src <- spec$remote_url %||% NULL
      if (is.null(src) || !nzchar(src)) { report("Uploading video to fal.ai"); src <- fal_upload(key, spec$input) }
      if (identical(spec$kind, "upscale")) {
        res <- fal_run(key, spec$endpoints$upscale, list(video_url = src, scale = spec$scale %||% 2), on_status = report)
      } else {
        res <- fal_run(key, spec$endpoints$rife, list(video_url = src), on_status = report)
      }
      url <- parse_fal_video_url(res)
      path <- new_output_path(paste0(spec$kind, "d"), "mp4", out_dir)
      report("Downloading result")
      download_file(url, path)
      list(path = path, remote_url = url, info = spec$kind)
    },

    assemble = {
      report("Probing clips")
      ffprobe <- ffprobe_bin(spec$ffmpeg)
      if (!nzchar(ffprobe)) stop("ffprobe was not found next to ffmpeg", call. = FALSE)
      info <- lapply(spec$clips, function(p) probe_clip(ffprobe, p))
      clips <- data.frame(path = unlist(spec$clips),
                          duration = vapply(info, function(i) i$duration, numeric(1)),
                          has_audio = vapply(info, function(i) i$has_audio, logical(1)),
                          stringsAsFactors = FALSE)
      if (any(is.na(clips$duration))) stop("Could not read the length of one of the clips", call. = FALSE)
      path <- new_output_path("final_cut", "mp4", out_dir)
      report(sprintf("Encoding %d clips (%.1f s)", nrow(clips), sum(clips$duration)))
      run_ffmpeg(spec$ffmpeg, build_assembly_args(clips, path, spec$opts))
      list(path = path, remote_url = NULL, info = sprintf("%d clips", nrow(clips)))
    },

    local_finish = {
      path <- new_output_path(paste0("local_", spec$method), "mp4", out_dir)
      report(sprintf("ffmpeg %s on this computer (CPU)", spec$method))
      run_ffmpeg(spec$ffmpeg, build_local_finish_args(spec$input, path, spec$method,
                                                       spec$scale %||% 2, spec$fps %||% 48))
      list(path = path, remote_url = NULL, info = spec$method)
    },


    tts = {
      path <- new_output_path("voice", if (spec$engine %in% names(ELEVEN_MODELS)) "mp3" else "wav", out_dir)
      if (spec$engine %in% names(ELEVEN_MODELS)) {
        report("ElevenLabs is speaking")
        tts_elevenlabs(key_for("elevenlabs"), spec$text, path, spec$voice %||% ELEVEN_DEFAULT_VOICE, ELEVEN_MODELS[[spec$engine]])
      } else {
        report("Built-in voice is speaking")
        tts_local(spec$text, path, spec$voice %||% "", spec$rate %||% 0, spec$ffmpeg %||% "")
      }
      list(path = path, remote_url = NULL, info = spec$engine)
    },

    short = {
      ff <- ffmpeg_bin(spec$ffmpeg); fp <- ffprobe_bin(ff)
      if (!nzchar(ff) || !nzchar(fp)) stop("ffmpeg and ffprobe are needed for shorts", call. = FALSE)
      report("Reading clips")
      clips <- data.frame(path = unlist(spec$clips), stringsAsFactors = FALSE)
      clips$duration <- vapply(clips$path, function(p) probe_clip(fp, p)$duration, 0)
      voice <- spec$voice %||% ""
      target <- if (nzchar(voice)) probe_clip(fp, voice)$duration + 0.4 else min(spec$max_seconds %||% 60, sum(clips$duration))
      work <- tempfile("short_"); dir.create(work)
      ass_name <- ""
      if (isTRUE(spec$captions)) {
        words <- NULL
        if (identical(spec$timing, "whisper") && nzchar(voice)) {
          report("Timing words with faster-whisper (local)")
          words <- tryCatch(whisper_words(voice, spec$whisper_model %||% "base"), error = function(e) {
            report(paste("faster-whisper unavailable, using even spacing:", conditionMessage(e))); NULL })
        }
        if (is.null(words)) words <- even_word_timings(spec$script %||% "", target - 0.4)
        writeLines(enc2utf8(build_ass(words, 1080, 1920, spec$per_line %||% 3, spec$font_size %||% NULL,
                                      spec$position %||% 0.28)), file.path(work, "captions.ass"), useBytes = TRUE)
        ass_name <- "captions.ass"
      }
      path <- new_output_path("short", "mp4", out_dir)
      report(sprintf("Rendering 1080x1920 short (%.1f s)", target))
      args <- build_short_args(clips, normalizePath(path, mustWork = FALSE), target, voice = voice,
                               music = spec$music %||% "", music_volume = spec$music_volume %||% 0.15,
                               ass_name = ass_name, fit = spec$fit %||% "blur")
      old <- setwd(work); on.exit(setwd(old), add = TRUE)
      run_ffmpeg(ff, args, log_file = file.path(work, "ffmpeg.log"))
      list(path = path, remote_url = NULL, info = sprintf("%.1f s", target))
    },

    ss_install = {
      dest <- spec$dest
      git <- Sys.which("git"); node <- Sys.which("node")
      if (!nzchar(git) || !nzchar(node)) stop("Git and Node.js 20+ are needed to install the skill pack", call. = FALSE)
      if (!dir.exists(dest)) {
        report("Cloning the skill pack")
        st <- system2(git, c("clone", "--depth", "1", SS_REPO, shQuote(dest)), stdout = TRUE, stderr = TRUE)
        if (!dir.exists(dest)) stop("git clone failed: ", paste(utils::tail(st, 3), collapse = " "), call. = FALSE)
      }
      report("Installing skills into your Claude Code folder")
      old <- setwd(dest); on.exit(setwd(old), add = TRUE)
      out <- system2(node, c("install.mjs", "claude"), stdout = TRUE, stderr = TRUE)
      list(path = dest, remote_url = NULL, info = paste(utils::tail(out, 5), collapse = "\n"))
    },

    claude_code = {
      tools <- ss_tools_status()
      if (!nzchar(tools$claude)) stop("Claude Code (the claude command) was not found. Install it, sign in once, then retry.", call. = FALSE)
      work <- spec$work_dir; dir.create(file.path(work, "final"), recursive = TRUE, showWarnings = FALSE)
      if (identical(spec$auth, "subscription")) Sys.unsetenv("ANTHROPIC_API_KEY") else key_for("anthropic")
      log <- file.path(work, sprintf("claude_run_%s.jsonl", format(Sys.time(), "%Y%m%d_%H%M%S")))
      cmd <- cmd_wrap(tools$claude, build_claude_args(spec$skill, spec$brief, spec$auth, spec$max_budget %||% 2,
                                                       spec$model %||% "", spec$allowed_tools %||% SS_ALLOWED_TOOLS,
                                                       spec$no_prompts %||% TRUE))
      t0 <- Sys.time()
      p <- processx::process$new(cmd$bin, cmd$args, wd = work, stdout = log, stderr = paste0(log, ".err"),
                                 cleanup_tree = TRUE)
      limit <- (spec$timeout_min %||% 90) * 60
      while (p$is_alive()) {
        Sys.sleep(3)
        el <- as.integer(difftime(Sys.time(), t0, units = "secs"))
        act <- tryCatch(parse_claude_stream(utils::tail(readLines(log, warn = FALSE), 40))$last_activity, error = function(e) "")
        report(sprintf("Claude Code: %d min %02d s. %s", el %/% 60, el %% 60, act))
        if (el > limit) { p$kill_tree(); stop(sprintf("Stopped after %d minutes", limit %/% 60), call. = FALSE) }
      }
      res <- parse_claude_stream(readLines(log, warn = FALSE))
      if (is.na(res$is_error)) {
        err <- paste(utils::tail(readLines(paste0(log, ".err"), warn = FALSE), 5), collapse = " ")
        stop("Claude Code did not finish: ", if (nzchar(err)) err else "no result in its output", call. = FALSE)
      }
      if (isTRUE(res$is_error)) stop("Claude Code reported an error: ", substr(res$result, 1, 400), call. = FALSE)
      hint <- sub("^.*FINAL:\\s*", "", regmatches(res$result, regexpr("FINAL:\\s*\\S+", res$result)))
      mp4 <- find_new_mp4(work, t0, if (length(hint)) hint else "")
      path <- ""
      if (nzchar(mp4)) {
        path <- new_output_path(paste0("shorts_studio_", spec$skill), "mp4", out_dir)
        file.copy(mp4, path, overwrite = TRUE)
      }
      list(path = path, remote_url = NULL,
           cost_usd = if (identical(spec$auth, "api")) (if (is.na(res$cost)) spec$max_budget else res$cost) else 0,
           info = sprintf("%s%s", substr(res$result, 1, 600),
                          if (!is.na(res$cost)) sprintf("\n(Claude Code reported $%.3f API-equivalent cost%s)", res$cost,
                                                        if (identical(spec$auth, "subscription")) "; on a Claude plan this counts against usage limits, not money" else "") else ""),
           work_dir = work)
    },

    stop("Unknown job kind: ", spec$kind, call. = FALSE)
  )
}

# ---- manager (runs in the Shiny session) -------------------------------

ACTIVE_STATES <- c("queued", "running")

reserved_total <- function(jobs) {
  if (length(jobs) == 0) return(0)
  sum(vapply(jobs, function(j) if (j$status %in% ACTIVE_STATES) j$est else 0, numeric(1)))
}

# Returns the job id, or stops with a readable message
job_submit <- function(st, kind, label, spec, est = 0, provider = "local", model = "",
                       units = 1, target = list(type = "none"), keys_needed = character(),
                       quote = NULL) {
  if (!is.null(quote)) est <- quote$usd
  for (k in keys_needed) if (!nzchar(isolate(st$keys[[k]]) %||% "")) {
    stop(sprintf("Add the %s key in the Settings tab first.", PROVIDER_LABELS[[k]]), call. = FALSE)
  }
  spent <- spent_total(isolate(st$ledger))
  reserved <- reserved_total(isolate(st$jobs))
  cap <- isolate(st$budget)
  if (spent + reserved + est > cap + 1e-9) {
    stop(sprintf(paste("Budget cap: spent $%.2f, reserved by queued jobs $%.2f, this job about $%.2f,",
                       "cap $%.2f. Raise the cap in Settings to continue."), spent, reserved, est, cap), call. = FALSE)
  }
  id <- paste0("j", format(Sys.time(), "%H%M%S"), sprintf("%04d", sample.int(9999, 1)))
  spec$kind <- kind
  spec$out_dir <- OUT_DIR
  job <- list(id = id, kind = kind, label = label, spec = spec, est = est, provider = provider,
              model = model, units = units, target = target, keys = keys_needed,
              credits = quote$credits %||% 0, credit_unit = quote$unit %||% "",
              status = "queued", detail = "Waiting for a free slot", created = Sys.time(),
              started = NA, finished = NA, result = NULL, error = "",
              status_file = tempfile("job_status_", fileext = ".txt"))
  jobs <- isolate(st$jobs)
  jobs[[id]] <- job
  st$jobs <- jobs
  id
}

# procs: a plain environment holding callr process handles, keyed by job id
job_start <- function(st, job, procs) {
  keys <- isolate(st$keys)
  env_keys <- unlist(lapply(job$keys, function(k) stats::setNames(keys[[k]], KEY_ENV_VARS[[k]])))
  proc <- callr::r_bg(job_worker, args = list(spec = job$spec, app_dir = APP_DIR, status_file = job$status_file),
                      env = c(callr::rcmd_safe_env(), env_keys), supervise = TRUE)
  assign(job$id, proc, envir = procs)
  job$status <- "running"; job$detail <- "Starting"; job$started <- Sys.time()
  job
}

jobs_poll <- function(st, procs) {
  jobs <- isolate(st$jobs)
  if (length(jobs) == 0) return(invisible(FALSE))
  changed <- FALSE
  for (id in names(jobs)) {
    j <- jobs[[id]]
    if (!identical(j$status, "running")) next
    proc <- get0(id, envir = procs)
    if (file.exists(j$status_file)) {
      d <- tryCatch(readLines(j$status_file, warn = FALSE)[1], error = function(e) NA)
      if (!is.na(d) && !identical(d, j$detail)) { j$detail <- d; changed <- TRUE }
    }
    if (is.null(proc) || proc$is_alive()) { jobs[[id]] <- j; next }
    res <- tryCatch(list(ok = TRUE, value = proc$get_result()),
                    error = function(e) list(ok = FALSE, msg = clean_callr_error(e)))
    j$finished <- Sys.time()
    latency <- as.numeric(difftime(j$finished, j$started, units = "secs"))
    if (res$ok) {
      j$status <- "done"; j$result <- res$value; j$detail <- "Finished"
    } else {
      j$status <- "error"; j$error <- res$msg; j$detail <- res$msg
    }
    # a job may report its real cost (Claude Code does); otherwise the estimate is logged
    actual <- if (res$ok) (res$value$cost_usd %||% j$est) else 0
    st$ledger <- ledger_add(isolate(st$ledger), j$provider, j$model, j$kind, j$units,
                            actual, latency, if (res$ok) "ok" else "error",
                            credits = if (res$ok) j$credits else 0, credit_unit = j$credit_unit)
    rm(list = id, envir = procs)
    unlink(j$status_file)
    jobs[[id]] <- j
    apply_job_result(st, j)
    changed <- TRUE
  }
  # start queued jobs while slots are free
  running <- sum(vapply(jobs, function(j) identical(j$status, "running"), logical(1)))
  for (id in names(jobs)) {
    if (running >= isolate(st$max_jobs)) break
    if (identical(jobs[[id]]$status, "queued")) {
      jobs[[id]] <- tryCatch(job_start(st, jobs[[id]], procs), error = function(e) {
        j <- jobs[[id]]; j$status <- "error"; j$error <- conditionMessage(e); j$detail <- j$error; j
      })
      running <- running + 1L; changed <- TRUE
    }
  }
  if (changed) st$jobs <- jobs
  invisible(changed)
}

clean_callr_error <- function(e) {
  parent <- e$parent %||% NULL
  msg <- if (!is.null(parent)) conditionMessage(parent) else conditionMessage(e)
  trimws(sub("^.*callr subprocess failed: ", "", msg))
}

job_cancel <- function(st, id, procs) {
  jobs <- isolate(st$jobs)
  j <- jobs[[id]]
  if (is.null(j) || !j$status %in% ACTIVE_STATES) return(invisible(FALSE))
  proc <- get0(id, envir = procs)
  if (!is.null(proc)) { try(proc$kill(), silent = TRUE); rm(list = id, envir = procs) }
  j$status <- "cancelled"; j$detail <- "Cancelled (a render already started may still be billed)"
  j$finished <- Sys.time()
  jobs[[id]] <- j
  st$jobs <- jobs
  apply_job_result(st, j)
  invisible(TRUE)
}

# Write a finished job's file where it belongs (a shot, the Video tab, the final cut...)
apply_job_result <- function(st, j) {
  t <- j$target %||% list(type = "none")
  ok <- identical(j$status, "done")
  path <- if (ok) j$result$path else NULL
  if (t$type %in% c("shot_video", "shot_frame")) {
    shots <- isolate(st$shots)
    i <- which(shots$id == t$shot_id)
    if (length(i) == 1) {
      if (ok && t$type == "shot_video") {
        shots$video_path[i] <- path; shots$remote_url[i] <- j$result$remote_url %||% ""
        shots$status[i] <- "video ready"
      } else if (ok) {
        shots$frame_path[i] <- path; shots$status[i] <- "frame ready"
      } else {
        shots$status[i] <- paste(j$status, if (nzchar(j$error)) paste0(": ", substr(j$error, 1, 120)) else "")
      }
      st$shots <- shots
    }
  } else if (ok) {
    switch(t$type,
      character = { st$character_ref <- path },
      image_tab = { st$last_image <- path; st$last_image_info <- j$result$info %||% "";
                    st$image_versions <- c(isolate(st$image_versions), path) },
      video_tab = { st$last_video <- path; st$last_video_remote <- j$result$remote_url %||% "" },
      cut       = { st$last_cut <- path },
      finished  = { st$last_finished <- path; st$last_finished_remote <- j$result$remote_url %||% "" },
      nb_edit   = { st$last_image <- path; st$image_versions <- c(isolate(st$image_versions), path) },
      voice     = { st$short_voice <- path },
      short     = { st$last_short <- path },
      ss_install = { st$ss_installed <- (isolate(st$ss_installed) %||% 0) + 1 },
      claude_code = { st$ss_last <- j$result },
      NULL)
  }
  if (j$status %in% c("done", "error")) try(autosave_project(st), silent = TRUE)
  invisible(TRUE)
}
