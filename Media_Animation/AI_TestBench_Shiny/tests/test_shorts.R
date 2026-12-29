# tests/test_shorts.R - real voiceover and vertical-short renders (needs ffmpeg; a built-in
# voice or espeak-ng for the voice part). No keys, no internet.  Rscript tests/test_shorts.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")
ff <- ffmpeg_bin(); fp <- ffprobe_bin(ff)
if (!nzchar(ff)) { cat("ffmpeg not found: skipping\n"); quit(status = 0) }
dir <- file.path(tempdir(), "shorts"); dir.create(dir, showWarnings = FALSE)

frame_rgb <- function(video, t, w = 1080, h = 1920) {
  tmp <- tempfile(fileext = ".rgb")
  system2(ff, c("-v", "error", "-y", "-ss", t, "-i", video, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", tmp))
  as.integer(readBin(tmp, "raw", w * h * 3))
}

section("Built-in voice (free)")
voice <- file.path(dir, "voice.wav")
if (local_tts_available()) {
  e <- errmsg(tts_local("Octopuses have three hearts and blue blood. Two hearts pump blood to the gills.", voice))
  check("built-in voice made a WAV", identical(e, "") && file.size(voice) > 10000)
  vd <- probe_clip(fp, voice)$duration
  check(sprintf("voice length is plausible (%.1f s)", vd), vd > 2 && vd < 15)
} else { cat("  (no built-in voice here: making a tone instead)\n")
  run_ffmpeg(ff, c("-f", "lavfi", "-i", "sine=frequency=300:duration=5", voice)); vd <- 5 }

section("Landscape clips to a 1080x1920 short")
c1 <- file.path(dir, "a.mp4"); c2 <- file.path(dir, "b.mp4")
run_ffmpeg(ff, c("-f", "lavfi", "-i", "testsrc2=size=1280x720:rate=16:duration=2", "-pix_fmt", "yuv420p", c1))
run_ffmpeg(ff, c("-f", "lavfi", "-i", "smptebars=size=854x480:rate=24:duration=1.5", "-pix_fmt", "yuv420p", c2))
music <- file.path(dir, "m.mp3"); run_ffmpeg(ff, c("-f", "lavfi", "-i", "sine=frequency=220:duration=2", music))
script <- "Octopuses have three hearts and blue blood. Two hearts pump blood to the gills."
base_spec <- list(kind = "short", out_dir = dir, ffmpeg = ff, clips = list(c1, c2), voice = voice, script = script,
                  timing = "even", per_line = 3, position = 0.3, music = music, music_volume = 0.15)
r1 <- tryCatch(run_job_spec(modifyList(base_spec, list(captions = TRUE, fit = "blur"))), error = function(e) list(err = conditionMessage(e)))
check(paste("blur + captions render", r1$err %||% ""), !is.null(r1$path) && file.exists(r1$path))
o <- probe_clip(fp, r1$path)
check(sprintf("1080x1920, length = voice + 0.4 s (%.2f vs %.2f)", o$duration, vd + 0.4), o$width == 1080 && o$height == 1920 && abs(o$duration - (vd + 0.4)) < 0.3)
check("has a sound track (voice + music)", o$has_audio)
check("short visuals loop to cover the voice (clips total 3.5 s)", o$duration > 3.5 || vd + 0.4 <= 3.5)
r2 <- run_job_spec(modifyList(base_spec, list(captions = FALSE, fit = "blur")))
# compare the caption band of the two renders at 1.5 s
a <- frame_rgb(r1$path, 1.5); b <- frame_rgb(r2$path, 1.5)
band <- function(x) { m <- matrix(x, nrow = 3); rows <- ((1:1920) > 1920 * 0.55 & (1:1920) < 1920 * 0.85); m[, rep(rows, each = 1080)] }
diff_band <- mean(abs(band(a) - band(b))); diff_top <- mean(abs(matrix(a, nrow = 3)[, 1:(1080 * 300)] - matrix(b, nrow = 3)[, 1:(1080 * 300)]))
check(sprintf("captions are burned into the lower third (band diff %.1f, top diff %.1f)", diff_band, diff_top), diff_band > 2 && diff_top < 1)
r3 <- run_job_spec(modifyList(base_spec, list(captions = TRUE, fit = "crop", timing = "whisper", whisper_model = "tiny")))
check("crop mode with whisper timing falls back to even spacing when no model is available", file.exists(r3$path) && probe_clip(fp, r3$path)$height == 1920)
r4 <- run_job_spec(modifyList(base_spec, list(voice = "", music = "", captions = FALSE, max_seconds = 60)))
o4 <- probe_clip(fp, r4$path)
check(sprintf("no voice: length = visuals (%.2f s), silent", o4$duration), abs(o4$duration - 3.5) < 0.3 && !o4$has_audio)

section("Voice job through the worker")
rv <- tryCatch(run_job_spec(list(kind = "tts", out_dir = dir, engine = "local", text = "Hello from the test bench.", voice = "", rate = 0)),
               error = function(e) list(err = conditionMessage(e)))
check(paste("tts job writes audio", rv$err %||% ""), if (local_tts_available()) file.exists(rv$path) else TRUE)
finish()
