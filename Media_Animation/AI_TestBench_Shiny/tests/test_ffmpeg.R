# tests/test_ffmpeg.R - real ffmpeg runs on synthetic clips (needs ffmpeg installed; no keys).
# Rscript tests/test_ffmpeg.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")

ff <- ffmpeg_bin(); fp <- ffprobe_bin(ff)
if (!nzchar(ff) || !nzchar(fp)) { cat("ffmpeg/ffprobe not found: skipping\n"); quit(status = 0) }

dir <- file.path(tempdir(), "fftest"); dir.create(dir, showWarnings = FALSE)
mk <- function(name, secs, size, audio) {
  out <- file.path(dir, name)
  args <- c("-f", "lavfi", "-i", sprintf("testsrc2=size=%s:rate=16:duration=%s", size, secs))
  if (audio) args <- c(args, "-f", "lavfi", "-i", sprintf("sine=frequency=440:duration=%s", secs), "-c:a", "aac")
  run_ffmpeg(ff, c(args, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-shortest", out))
  out
}

section("Synthetic clips like real generator output (mixed sizes, fps 16, some silent)")
c1 <- mk("c1.mp4", 3, "854x480", TRUE)     # Wan 480p-like, with sound
c2 <- mk("c2.mp4", 2, "1280x720", FALSE)   # silent
c3 <- mk("c3.mp4", 4, "720x1280", TRUE)    # wrong orientation, gets letterboxed
music <- file.path(dir, "music.mp3")
run_ffmpeg(ff, c("-f", "lavfi", "-i", "sine=frequency=220:duration=3", "-c:a", "libmp3lame", music))
info <- lapply(c(c1, c2, c3), function(p) probe_clip(fp, p))
check("probe reads durations", all(abs(vapply(info, `[[`, 0, "duration") - c(3, 2, 4)) < 0.2))
check("probe reads audio presence", identical(vapply(info, `[[`, TRUE, "has_audio"), c(TRUE, FALSE, TRUE)))
clips <- data.frame(path = c(c1, c2, c3), duration = vapply(info, `[[`, 0, "duration"),
                    has_audio = vapply(info, `[[`, TRUE, "has_audio"))

run_case <- function(label, opts, expect_dur, expect_audio, expect_w, expect_h) {
  out <- file.path(dir, paste0(gsub("\\W", "_", label), ".mp4"))
  err <- errmsg(run_ffmpeg(ff, build_assembly_args(clips, out, opts)))
  check(paste(label, "- ffmpeg succeeds"), identical(err, ""))
  if (nzchar(err)) { cat(err, "\n"); return(invisible()) }
  o <- probe_clip(fp, out)
  check(sprintf("%s - length %.2f s (expected %.2f)", label, o$duration, expect_dur), abs(o$duration - expect_dur) < 0.25)
  check(paste(label, "- audio as expected"), identical(o$has_audio, expect_audio))
  check(sprintf("%s - size %sx%s", label, o$width, o$height), o$width == expect_w && o$height == expect_h)
}

base <- list(width = 1280, height = 720, fps = 24, crf = 23)
run_case("hard cut with clip sound", modifyList(base, list(xfade = 0, keep_audio = TRUE)), 9, TRUE, 1280, 720)
run_case("crossfade 0.5 with fades", modifyList(base, list(xfade = 0.5, keep_audio = TRUE, fade_ends = 0.5)), 8, TRUE, 1280, 720)
run_case("crossfade, no clip sound, looped music", modifyList(base, list(xfade = 0.4, keep_audio = FALSE, music = music, music_volume = 0.5)), 8.2, TRUE, 1280, 720)
run_case("clip sound plus music at 1080p", modifyList(base, list(width = 1920, height = 1080, xfade = 0.3, keep_audio = TRUE, music = music)), 8.4, TRUE, 1920, 1080)
run_case("silent export", modifyList(base, list(xfade = 0, keep_audio = FALSE)), 9, FALSE, 1280, 720)

section("Single clip and local finishing")
clips <- clips[2, ]
run_case("single silent clip", modifyList(base, list(keep_audio = TRUE)), 2, TRUE, 1280, 720)
up <- file.path(dir, "up.mp4")
check("local upscale 2x runs", identical(errmsg(run_ffmpeg(ff, build_local_finish_args(c1, up, "upscale", 2))), ""))
check("local upscale doubles the size", probe_clip(fp, up)$width == 1708)
it <- file.path(dir, "interp.mp4")
check("local motion interpolation runs", identical(errmsg(run_ffmpeg(ff, build_local_finish_args(c2, it, "interpolate", target_fps = 32))), ""))
fr <- system2(fp, c("-v", "error", "-select_streams", "v", "-show_entries", "stream=r_frame_rate", "-of", "csv=p=0", it), stdout = TRUE)
check(sprintf("interpolated frame rate is 32 (got %s)", fr), identical(trimws(fr), "32/1"))

section("Assembly through the background worker")
spec <- list(kind = "assemble", out_dir = dir, ffmpeg = ff, clips = list(c1, c3),
             opts = modifyList(base, list(xfade = 0.5, keep_audio = TRUE)))
res <- tryCatch(run_job_spec(spec), error = function(e) list(err = conditionMessage(e)))
check("worker assemble returns a file", !is.null(res$path) && file.exists(res$path))
check("ffmpeg failure is reported readably", grepl("ffmpeg failed", errmsg(run_ffmpeg(ff, c("-i", file.path(dir, "missing.mp4"), file.path(dir, "x.mp4"))))))

finish()
