# R/captions.R - word-by-word captions and the vertical (9:16) short render. Free and local.
#   Word timings: faster-whisper (tools/whisper_words.py) or, with nothing installed, the
#   script's words spread over the voiceover by word length.
#   Captions are an ASS subtitle file with karaoke timing: each word lights up as it is spoken.

python_bin <- function() {
  for (b in c("python", "python3", "py")) { p <- Sys.which(b); if (nzchar(p)) return(unname(p)) }
  ""
}

whisper_available <- function(py = python_bin()) {
  if (!nzchar(py)) return(FALSE)
  identical(suppressWarnings(system2(py, c("-c", shQuote("import faster_whisper")), stdout = FALSE, stderr = FALSE)), 0L)
}

whisper_words <- function(audio, model_size = "base", language = "auto", py = python_bin()) {
  out <- tempfile(fileext = ".json")
  log <- tempfile(fileext = ".log")
  st <- system2(py, c(shQuote(file.path(APP_DIR_FOR_TOOLS(), "tools", "whisper_words.py")), shQuote(audio),
                      shQuote(out), model_size, language), stdout = log, stderr = log)
  if (!identical(as.integer(st), 0L) || !file.exists(out)) {
    stop("faster-whisper failed: ", paste(utils::tail(readLines(log, warn = FALSE), 3), collapse = " "), call. = FALSE)
  }
  w <- jsonlite::fromJSON(out, simplifyVector = TRUE)$words
  if (is.null(w) || NROW(w) == 0) stop("No speech was found in the audio", call. = FALSE)
  data.frame(start = w$start, end = w$end, word = w$word, stringsAsFactors = FALSE)
}

# Works in the Shiny session and in background workers
APP_DIR_FOR_TOOLS <- function() if (exists("APP_DIR")) APP_DIR else getwd()

# Spread words over the audio by length (no install needed; good enough for a TTS voice)
even_word_timings <- function(text, duration, lead = 0.15, tail = 0.2) {
  words <- strsplit(trimws(gsub("\\s+", " ", text)), " ", fixed = TRUE)[[1]]
  words <- words[nzchar(words)]
  if (length(words) == 0) return(data.frame(start = numeric(), end = numeric(), word = character()))
  w <- nchar(gsub("[^[:alnum:]]", "", words)) + 2 + 3 * grepl("[.,!?;:]$", words)   # pauses after punctuation
  span <- max(0.5, duration - lead - tail)
  ends <- lead + cumsum(w) / sum(w) * span
  starts <- c(lead, utils::head(ends, -1))
  data.frame(start = round(starts, 3), end = round(ends, 3), word = words, stringsAsFactors = FALSE)
}

ass_time <- function(t) {
  t <- max(0, t)
  sprintf("%d:%02d:%05.2f", as.integer(t %/% 3600), as.integer((t %% 3600) %/% 60), t %% 60)
}

ass_escape <- function(x) gsub("([{}\\\\])", "\\\\\\1", x)

# ASS colours are &HAABBGGRR. highlight = spoken word, base = words still to come.
build_ass <- function(words, width = 1080, height = 1920, per_line = 3, font_size = NULL,
                      position = 0.28, highlight = "&H0000E5FF", base = "&H00FFFFFF", font = "Arial") {
  fs <- font_size %||% round(height * 0.052)
  margin_v <- round(height * position)   # distance from the bottom edge
  header <- c(
    "[Script Info]", "ScriptType: v4.00+", sprintf("PlayResX: %d", width), sprintf("PlayResY: %d", height),
    "WrapStyle: 0", "ScaledBorderAndShadow: yes", "",
    "[V4+ Styles]",
    "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding",
    sprintf("Style: Cap,%s,%d,%s,%s,&H00000000,&H64000000,-1,0,0,0,100,100,0,0,1,%d,2,2,60,60,%d,1",
            font, fs, highlight, base, max(3, round(fs / 12)), margin_v),
    "", "[Events]", "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text")
  if (nrow(words) == 0) return(paste(header, collapse = "\n"))
  groups <- split(seq_len(nrow(words)), ceiling(seq_len(nrow(words)) / max(1, per_line)))
  ev <- vapply(groups, function(ix) {
    s <- words$start[ix[1]]; e <- words$end[ix[length(ix)]]
    prev <- s
    parts <- vapply(ix, function(i) {
      cs <- max(1, round((words$end[i] - prev) * 100)); prev <<- words$end[i]
      sprintf("{\\k%d}%s", cs, ass_escape(toupper(words$word[i])))
    }, "")
    sprintf("Dialogue: 0,%s,%s,Cap,,0,0,0,,%s", ass_time(s), ass_time(e + 0.05), paste(parts, collapse = " "))
  }, "")
  paste(c(header, ev), collapse = "\n")
}

# ---- vertical short ---------------------------------------------------
# clips: data.frame(path, duration). Visuals are repeated until they cover `target` seconds.
# fit: "blur" (blurred copy fills the frame behind the fitted clip) or "crop" (fill and crop).
# ass_name: a subtitle file name in the ffmpeg working folder (relative, avoids Windows path escaping).
build_short_args <- function(clips, out, target, voice = "", music = "", music_volume = 0.15,
                             ass_name = "", fit = "blur", width = 1080, height = 1920, fps = 30, crf = 20) {
  if (nrow(clips) == 0) stop("No visuals for the short", call. = FALSE)
  if (any(!is.finite(clips$duration)) || any(clips$duration <= 0)) stop("A clip has no readable length", call. = FALSE)
  idx <- integer(); acc <- 0
  while (acc < target && length(idx) < 200) for (i in seq_len(nrow(clips))) {
    if (acc >= target) break
    idx <- c(idx, i); acc <- acc + clips$duration[i]
  }
  args <- character()
  for (i in idx) args <- c(args, "-i", clips$path[i])
  n <- length(idx)
  vin <- n; min_ <- NA
  if (nzchar(voice)) { args <- c(args, "-i", voice); vin <- n }
  if (nzchar(music)) { args <- c(args, "-stream_loop", "-1", "-i", music); min_ <- n + as.integer(nzchar(voice)) }
  f <- character()
  for (k in seq_len(n) - 1L) {
    d <- clips$duration[idx[k + 1]]
    if (identical(fit, "crop")) {
      f <- c(f, sprintf("[%d:v]scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,setsar=1,fps=%d,format=yuv420p,trim=0:%.3f,setpts=PTS-STARTPTS[v%d]",
                        k, width, height, width, height, fps, d, k))
    } else {
      f <- c(f, sprintf(paste0("[%d:v]split=2[bg%d][fg%d];",
        "[bg%d]scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,gblur=sigma=30,eq=brightness=-0.08[bgb%d];",
        "[fg%d]scale=%d:%d:force_original_aspect_ratio=decrease[fgs%d];",
        "[bgb%d][fgs%d]overlay=(W-w)/2:(H-h)/2,setsar=1,fps=%d,format=yuv420p,trim=0:%.3f,setpts=PTS-STARTPTS[v%d]"),
        k, k, k, k, width, height, width, height, k, k, width, height, k, k, k, fps, d, k))
    }
  }
  f <- c(f, sprintf("%sconcat=n=%d:v=1:a=0[vcat]", paste0("[v", seq_len(n) - 1L, "]", collapse = ""), n))
  vlab <- "vcat"
  if (nzchar(ass_name)) { f <- c(f, sprintf("[vcat]ass=%s[vsub]", ass_name)); vlab <- "vsub" }
  alab <- NA
  if (nzchar(voice)) {
    f <- c(f, sprintf("[%d:a]aresample=48000,aformat=channel_layouts=stereo,apad,atrim=0:%.3f[vo]", vin, target))
    alab <- "vo"
  }
  if (nzchar(music)) {
    f <- c(f, sprintf("[%d:a]aresample=48000,aformat=channel_layouts=stereo,atrim=0:%.3f,afade=t=out:st=%.3f:d=1.5,volume=%.2f[mu]",
                      min_, target, max(0, target - 1.5), music_volume))
    if (!is.na(alab)) { f <- c(f, "[vo][mu]amix=inputs=2:duration=first:normalize=0[am]"); alab <- "am" } else alab <- "mu"
  }
  args <- c(args, "-filter_complex", paste(f, collapse = ";"), "-map", paste0("[", vlab, "]"))
  if (!is.na(alab)) args <- c(args, "-map", paste0("[", alab, "]"), "-c:a", "aac", "-b:a", "192k") else args <- c(args, "-an")
  c(args, "-c:v", "libx264", "-preset", "medium", "-crf", as.character(crf), "-pix_fmt", "yuv420p",
    "-movflags", "+faststart", "-t", sprintf("%.3f", target), out)
}

# ---- script writing -----------------------------------------------------

SHORT_SCRIPT_SYSTEM <- paste(
  "You write voiceover scripts for vertical short videos (YouTube Shorts, TikTok, Reels).",
  "Reply with ONLY a JSON object: {\"title\": \"...\", \"hook\": \"first line, under 12 words\",",
  "\"script\": \"the full voiceover, starting with the hook\", \"visuals\": \"one line per beat describing what is on screen\"}.",
  "Plain spoken language, short sentences, no emojis, no hashtags, no stage directions inside the script.")

short_script_request <- function(topic, seconds, tone) {
  sprintf("Topic: %s\nTone: %s\nLength: %d seconds of speech, about %d words.", topic,
          if (nzchar(tone)) tone else "energetic and clear", as.integer(seconds), as.integer(round(seconds * 2.5)))
}

parse_short_script <- function(text) {
  txt <- gsub("^```(json)?|```$", "", trimws(text))
  s <- regexpr("\\{", txt); e <- max(gregexpr("\\}", txt)[[1]])
  obj <- if (s > 0 && e > s) tryCatch(jsonlite::fromJSON(substr(txt, s, e), simplifyVector = TRUE), error = function(e) NULL) else NULL
  if (is.null(obj) || is.null(obj$script)) return(list(title = "Short", hook = "", script = trimws(txt), visuals = ""))
  list(title = as.character(obj$title %||% "Short"), hook = as.character(obj$hook %||% ""),
       script = as.character(obj$script), visuals = paste(unlist(obj$visuals %||% ""), collapse = "\n"))
}
