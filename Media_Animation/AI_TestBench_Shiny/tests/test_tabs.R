# tests/test_tabs.R - Assembly, Settings, Jobs and Usage tabs render and wire up correctly.
# Rscript tests/test_tabs.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")

section("Assembly tab")
st <- make_state(budget = 5)
ffbin <- ffmpeg_bin()
v1 <- new_output_path("test_clip", "mp4"); v2 <- new_output_path("test_clip", "mp4")
if (nzchar(ffbin)) for (v in c(v1, v2)) run_ffmpeg(ffbin, c("-f", "lavfi", "-i", "testsrc2=size=640x360:rate=16:duration=1", "-pix_fmt", "yuv420p", v))
isolate({
  s <- shots_from_plan(data.frame(n = 1:3, duration = 5, camera = "c", action = "a", prompt = "p"))
  s$video_path[1:2] <- c(v1, v2)
  st$shots <- s
})
testServer(assembly_server, args = list(st = st), {
  session$setInputs(source = "story", res = "1080p", fps = "24", xfade = 0.3, fade_ends = 0.5, keep_audio = TRUE,
                    music_vol = 0.6, crf = 18, method = "upscale", scale = "2", interp_fps = "48", fin_input = v1)
  session$setInputs(export = 1)
  j <- Filter(function(x) x$kind == "assemble", st$jobs)
  if (nzchar(ffbin)) {
    check("export queued with the 2 shots that have video, in order", length(j) == 1 && identical(unlist(j[[1]]$spec$clips), c(v1, v2)))
    check("export size 1920x1080", j[[1]]$spec$opts$width == 1920 && j[[1]]$spec$opts$height == 1080)
    check("upscale estimate uses the probed size and length", grepl("640 \\u00D7 360|640 × 360", otext(output$fin_cost)) && grepl("\\$", otext(output$fin_cost)))
  } else check("ffmpeg missing is refused", length(j) == 0)
  session$setInputs(method = "local_upscale")
  check("local finishing shows as free", grepl("tb-cost free", otext(output$fin_cost)))
  session$setInputs(method = "upscale", finish = 1)
  u <- Filter(function(x) x$kind == "upscale", st$jobs)
  check("upscale job queued to fal with the endpoint", length(u) == 1 && u[[1]]$spec$endpoints$upscale == "fal-ai/video-upscaler")
  check("players render", !is.null(output$cut_player) && !is.null(output$fin_player))
})

section("Settings tab: live model lists and endpoints")
claude_list_models <- function(k) c("claude-sonnet-5-6", "claude-fable-5-2")
openai_list_image_models <- function(k) c("gpt-image-2.5-sunburst")
gemini_list_models <- function(k) list(image = c("gemini-3.1-flash-image-preview"), video = c("gemini-omni-1.1-flash", "gemini-omni-1.2-flash"))
st2 <- make_state()
testServer(settings_server, args = list(st = st2), {
  st2$keys <- list(anthropic = "a", openai = "o", gemini = "g", fal = "f")
  session$setInputs(refresh_models = 1)
  check("Claude list replaced from the API", identical(st2$models$claude, c("claude-sonnet-5-6", "claude-fable-5-2")))
  check("Omni list merged with the default", "gemini-omni-1.2-flash" %in% st2$models$omni_video && st2$models$omni_video[1] == "gemini-omni-1.1-flash")
  session$setInputs(ep_kling_i2v = "fal-ai/kling-video/o4/standard/image-to-video", budget = 7, max_jobs = 4, p_kling_per_sec = 0.1)
  check("edited endpoint flows to state", st2$endpoints$kling_i2v == "fal-ai/kling-video/o4/standard/image-to-video")
  check("budget, job limit and prices flow to state", st2$budget == 7 && st2$max_jobs == 4 && st2$prices$kling_per_sec == 0.1)
  check("blank endpoint falls back to the default", { session$setInputs(ep_rife = ""); st2$endpoints$rife == "fal-ai/rife/video" })
})

section("Costs tab")
st9 <- make_state()
testServer(costs_server, args = list(st = st9), {
  session$setInputs(shots = 12, secs = 5, engine = "wan", quality = "draft", rerolls = 0, nb_model = "gemini-3.1-flash-image",
                    nb_size = "1K", planner = "gemini", voice = "local", finish = "local")
  d <- plan()
  check("calculator: 12 Wan 480p shots of 5 s = $2.40", abs(d$`USD (estimate)`[grepl("^Video renders", d$Step)] - 2.40) < 1e-9)
  check("calculator: 13 NB2 1K images = $0.871", abs(sum(d$`USD (estimate)`[grepl("Character|Start frames", d$Step)]) - 13 * 0.067) < 1e-9)
  check("free steps are marked free", sum(d$`Provider units` == "free") == 5)
  check("total line", grepl("\\$3.27", otext(output$total)))
  check("catalog renders", !is.null(output$catalog))
})

section("Jobs and Usage tabs")
st3 <- make_state(); procs <- new.env()
isolate(job_submit(st3, "mock", "a job", list(sleep = 0), est = 0.1))
isolate(st3$ledger <- ledger_add(st3$ledger, "fal", "kling", "video", 5, 0.42, 80, "ok"))
testServer(jobs_server, args = list(st = st3, procs = procs), {
  check("jobs frame has one queued row", nrow(frame()) == 1 && grepl("queued", frame()$Status))
  check("jobs table renders", !is.null(output$table))
})
testServer(usage_server, args = list(st = st3), {
  check("usage charts render", all(vapply(c("spend_time", "spend_model", "latency", "calls_kind"), function(o) !is.null(output[[o]]), TRUE)))
})

unlink(list.files(OUT_DIR, pattern = "^test_", full.names = TRUE))
finish()
