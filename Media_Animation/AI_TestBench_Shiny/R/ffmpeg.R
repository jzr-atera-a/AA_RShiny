# R/ffmpeg.R
# ------------------------------------------------------------------
# Assembly and free local finishing with ffmpeg (no GPU needed).
# Windows: install ffmpeg with   winget install Gyan.FFmpeg
# then restart R, or set the full path to ffmpeg.exe in Settings.
# ------------------------------------------------------------------

ffmpeg_bin <- function(setting = "") {
  if (nzchar(setting %||% "")) return(setting)
  unname(Sys.which("ffmpeg"))
}

ffprobe_bin <- function(ffmpeg) {
  if (!nzchar(ffmpeg)) return("")
  dir <- dirname(ffmpeg)
  cand <- file.path(dir, if (.Platform$OS.type == "windows") "ffprobe.exe" else "ffprobe")
  if (dir != "." && file.exists(cand)) cand else unname(Sys.which("ffprobe"))
}

# Duration, size and whether the file has an audio stream
probe_clip <- function(ffprobe, path) {
  out <- suppressWarnings(system2(ffprobe, c("-v", "error", "-show_entries",
    "format=duration:stream=codec_type,width,height", "-of", "json", shQuote(path)),
    stdout = TRUE, stderr = FALSE))
  j <- jsonlite::fromJSON(paste(out, collapse = ""), simplifyVector = FALSE)
  types <- vapply(j$streams %||% list(), function(s) s$codec_type %||% "", character(1))
  v <- Filter(function(s) identical(s$codec_type, "video"), j$streams %||% list())
  list(duration = as.numeric(j$format$duration %||% NA),
       has_audio = "audio" %in% types,
       width = if (length(v)) as.numeric(v[[1]]$width) else NA,
       height = if (length(v)) as.numeric(v[[1]]$height) else NA)
}

output_size <- function(resolution, aspect) {
  h <- switch(resolution, "720p" = 720, "1080p" = 1080, "1440p" = 1440, "4k" = 2160, 1080)
  w <- round(h * 16 / 9 / 2) * 2
  if (identical(aspect, "9:16")) c(h, w) else c(w, h)
}

# Pure function: build the ffmpeg argument vector for the final cut.
# clips: data.frame(path, duration, has_audio)
# opts: width, height, fps, xfade, keep_audio, music, music_volume, music_fade,
#       fade_ends, crf
build_assembly_args <- function(clips, out, opts) {
  n <- nrow(clips)
  if (n == 0) stop("No clips to assemble", call. = FALSE)
  W <- opts$width; H <- opts$height; fps <- opts$fps
  xd <- max(0, opts$xfade %||% 0)
  if (n > 1 && xd > 0) xd <- min(xd, min(clips$duration) / 2) else xd <- 0
  keep_audio <- isTRUE(opts$keep_audio)
  music <- opts$music %||% ""
  has_music <- nzchar(music) && file.exists(music)

  args <- character()
  for (p in clips$path) args <- c(args, "-i", p)
  sil_index <- integer(n)
  next_in <- n
  if (keep_audio) {
    for (i in seq_len(n)) if (!clips$has_audio[i]) {
      args <- c(args, "-f", "lavfi", "-t", sprintf("%.3f", clips$duration[i]),
                "-i", "anullsrc=r=48000:cl=stereo")
      sil_index[i] <- next_in; next_in <- next_in + 1L
    }
  }
  music_index <- NA
  if (has_music) {
    args <- c(args, "-stream_loop", "-1", "-i", music)
    music_index <- next_in
  }

  f <- character()
  for (i in seq_len(n)) {
    k <- i - 1L
    f <- c(f, sprintf(paste0("[%d:v]scale=%d:%d:force_original_aspect_ratio=decrease,",
      "pad=%d:%d:(ow-iw)/2:(oh-ih)/2:color=black,setsar=1,fps=%d,format=yuv420p,",
      "trim=0:%.3f,setpts=PTS-STARTPTS[v%d]"), k, W, H, W, H, fps, clips$duration[i], k))
    if (keep_audio) {
      src <- if (clips$has_audio[i]) k else sil_index[i]
      f <- c(f, sprintf(paste0("[%d:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,",
        "apad,atrim=0:%.3f,asetpts=PTS-STARTPTS[a%d]"), src, clips$duration[i], k))
    }
  }

  total <- sum(clips$duration) - (n - 1) * xd
  if (n == 1) {
    vlab <- "v0"; alab <- if (keep_audio) "a0" else NA
  } else if (xd == 0) {
    ins <- paste0(vapply(0:(n - 1), function(k) paste0("[v", k, "]", if (keep_audio) paste0("[a", k, "]") else ""), character(1)), collapse = "")
    f <- c(f, sprintf("%sconcat=n=%d:v=1:a=%d[vcat]%s", ins, n, as.integer(keep_audio), if (keep_audio) "[acat]" else ""))
    vlab <- "vcat"; alab <- if (keep_audio) "acat" else NA
  } else {
    prev_v <- "v0"; prev_a <- "a0"; offset <- 0
    for (k in 1:(n - 1)) {
      offset <- offset + clips$duration[k] - xd
      f <- c(f, sprintf("[%s][v%d]xfade=transition=fade:duration=%.3f:offset=%.3f[vx%d]", prev_v, k, xd, offset, k))
      prev_v <- paste0("vx", k)
      if (keep_audio) {
        f <- c(f, sprintf("[%s][a%d]acrossfade=d=%.3f[ax%d]", prev_a, k, xd, k))
        prev_a <- paste0("ax", k)
      }
    }
    vlab <- prev_v; alab <- if (keep_audio) prev_a else NA
  }

  fe <- opts$fade_ends %||% 0
  if (fe > 0) {
    f <- c(f, sprintf("[%s]fade=t=in:st=0:d=%.2f,fade=t=out:st=%.3f:d=%.2f[vfin]", vlab, fe, max(0, total - fe), fe))
    vlab <- "vfin"
  }

  if (has_music) {
    mf <- opts$music_fade %||% 1
    f <- c(f, sprintf("[%d:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,atrim=0:%.3f,afade=t=in:st=0:d=%.2f,afade=t=out:st=%.3f:d=%.2f,volume=%.2f[mus]",
                      music_index, total, mf, max(0, total - mf), mf, opts$music_volume %||% 0.6))
    if (!is.na(alab)) {
      f <- c(f, sprintf("[%s][mus]amix=inputs=2:duration=first:normalize=0[amix]", alab))
      alab <- "amix"
    } else alab <- "mus"
  }

  args <- c(args, "-filter_complex", paste(f, collapse = ";"), "-map", paste0("[", vlab, "]"))
  if (!is.na(alab)) args <- c(args, "-map", paste0("[", alab, "]"), "-c:a", "aac", "-b:a", "192k") else args <- c(args, "-an")
  c(args, "-c:v", "libx264", "-preset", "medium", "-crf", as.character(opts$crf %||% 18),
    "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-t", sprintf("%.3f", total), out)
}

# Free CPU finishing. upscale: lanczos + light sharpen. interpolate: motion-compensated
# frame interpolation (good results, but slow on a laptop: minutes per 10 s of video).
build_local_finish_args <- function(input, out, method, scale = 2, target_fps = 48) {
  vf <- switch(method,
    upscale = sprintf("scale=iw*%s:ih*%s:flags=lanczos,unsharp=5:5:0.6:5:5:0.0", scale, scale),
    interpolate = sprintf("minterpolate=fps=%d:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1", as.integer(target_fps)),
    stop("Unknown finishing method", call. = FALSE))
  c("-i", input, "-vf", vf, "-c:v", "libx264", "-preset", "slow", "-crf", "17",
    "-pix_fmt", "yuv420p", "-c:a", "copy", "-movflags", "+faststart", out)
}

run_ffmpeg <- function(bin, args, log_file = tempfile(fileext = ".log")) {
  if (!nzchar(bin)) stop("ffmpeg was not found. Install it (winget install Gyan.FFmpeg) or set its path in Settings.", call. = FALSE)
  status <- system2(bin, c("-y", "-hide_banner", "-loglevel", "error", vapply(args, shQuote, character(1))),
                    stdout = log_file, stderr = log_file)
  if (!identical(as.integer(status), 0L)) {
    tail_txt <- paste(utils::tail(readLines(log_file, warn = FALSE), 8), collapse = "\n")
    stop("ffmpeg failed:\n", tail_txt, call. = FALSE)
  }
  invisible(TRUE)
}
