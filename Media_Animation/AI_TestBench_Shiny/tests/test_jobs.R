# tests/test_jobs.R - real background R processes (callr) and the Shiny wiring of the
# Storyboard, Image and Video tabs, with paid calls replaced by stubs. No keys, no internet.
# Rscript tests/test_jobs.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")

wait_jobs <- function(st, procs, max_s = 40) {
  t0 <- Sys.time()
  repeat {
    isolate(jobs_poll(st, procs))
    j <- isolate(st$jobs)
    if (all(!vapply(j, function(x) x$status %in% ACTIVE_STATES, logical(1)))) break
    if (as.numeric(difftime(Sys.time(), t0, units = "secs")) > max_s) break
    Sys.sleep(0.3)
  }
  isolate(st$jobs)
}

section("Background processes: success, failure, concurrency limit, cancel")
st <- make_state(budget = 10); procs <- new.env()
isolate({ st$max_jobs <- 2; st$shots <- shots_from_plan(data.frame(n = 1:2, duration = 5, camera = "c", action = "a", prompt = "p")) })
sid <- isolate(st$shots$id)
ids <- isolate(c(
  job_submit(st, "mock", "ok 1", list(sleep = 1), est = 0.4, provider = "fal", model = "mock", target = list(type = "shot_video", shot_id = sid[1])),
  job_submit(st, "mock", "fails", list(sleep = 0.5, fail = TRUE), est = 0.3, provider = "fal", model = "mock", target = list(type = "shot_video", shot_id = sid[2])),
  job_submit(st, "mock", "ok 3", list(sleep = 0.5), est = 0.2, provider = "fal", model = "mock")
))
isolate(jobs_poll(st, procs))
j <- isolate(st$jobs)
check("only 2 start at once; the third waits", sum(vapply(j, function(x) x$status == "running", TRUE)) == 2 && j[[ids[3]]]$status == "queued")
j <- wait_jobs(st, procs)
check("job 1 done", j[[ids[1]]]$status == "done" && file.exists(j[[ids[1]]]$result$path))
check("job 2 error with the worker's message", j[[ids[2]]]$status == "error" && grepl("mock failure", j[[ids[2]]]$error))
check("job 3 ran after a slot freed", j[[ids[3]]]$status == "done")
led <- isolate(st$ledger)
check("ledger: 3 rows, failed job costs 0, total 0.6", nrow(led) == 3 && abs(sum(led$cost_usd) - 0.6) < 1e-9)
sh <- isolate(st$shots)
check("shot 1 got its video path", file.exists(sh$video_path[1]) && sh$status[1] == "video ready")
check("shot 2 shows the error", grepl("^error", sh$status[2]))
check("autosave written", file.exists(file.path(PROJ_DIR, "autosave.json")))

cid <- isolate(job_submit(st, "mock", "slow", list(sleep = 30), est = 0.1))
isolate(jobs_poll(st, procs)); Sys.sleep(0.5)
isolate(job_cancel(st, cid, procs))
check("cancel stops the job", isolate(st$jobs[[cid]]$status) == "cancelled" && !exists(cid, envir = procs))
check("cancelled job releases its reservation", reserved_total(isolate(st$jobs)) == 0)

section("Keys reach the worker as environment variables only")
st2 <- make_state(keys = list(anthropic = "", openai = "", gemini = "", fal = "secret-fal"))
p2 <- new.env()
kid <- isolate(job_submit(st2, "mock", "k", list(sleep = 0), keys_needed = "fal"))
check("the key is not stored in the job spec", !grepl("secret-fal", paste(capture.output(str(isolate(st2$jobs[[kid]]$spec))), collapse = "")))
j <- wait_jobs(st2, p2)
check("job with key ran", j[[kid]]$status == "done")

section("Storyboard: plan with Claude (stubbed), edit, frames and renders queue correctly")
claude_chat <- function(api_key, model, messages, system = "", max_tokens = 1024, temperature = 0.7) {
  list(text = '{"title":"Rooftop Run","character":"Mara, red jacket","shots":[
    {"shot":1,"duration":5,"camera":"wide","action":"a","prompt":"Wide rooftop"},
    {"shot":2,"duration":7,"camera":"close","action":"b","prompt":"Close on Mara"},
    {"shot":3,"duration":20,"camera":"drone","action":"c","prompt":"Explosion"}]}',
       input_tokens = 500, output_tokens = 400, stop_reason = "end_turn")
}
st3 <- make_state(budget = 10)
testServer(storyboard_server, args = list(st = st3), {
  session$setInputs(idea = "chase", style = "neo-noir", total = 20, n_shots = 3, claude_model = "claude-haiku-5-5", planner = "claude",
                    frame_size = "1K",
                    character = "", frame_provider = "gemini", image_model = "gemini-3.1-flash-image-preview",
                    engine = "kling", quality = "draft", aspect = "16:9", i2v = TRUE, audio = FALSE, proj_name = "t1")
  session$setInputs(plan = 1)
  s <- st3$shots
  check("3 shots planned, long shot clamped to Kling's 15 s", nrow(s) == 3 && s$duration[3] == 15)
  check("title stored", st3$story$title == "Rooftop Run")
  check("plan cost logged", nrow(st3$ledger) == 1 && st3$ledger$provider[1] == "anthropic")

  session$setInputs(shots_cell_edit = list(row = 2, col = 4, value = "Close on Mara, rain on her face"))
  check("cell edit updates the prompt", st3$shots$prompt[2] == "Close on Mara, rain on her face")
  session$setInputs(shots_cell_edit = list(row = 1, col = 1, value = "1"))
  check("duration edit is clamped to Kling's 3 s minimum", st3$shots$duration[1] == 3)

  # pretend a character reference and a start frame for shot 1 exist
  ref <- new_output_path("test_ref", "png"); writeBin(charToRaw("x"), ref); st3$character_ref <- ref
  session$setInputs(character = "Mara, red jacket")
  session$setInputs(frames = 1)
  j <- st3$jobs
  check("3 start-frame jobs queued", length(j) == 3 && all(vapply(j, function(x) x$kind == "image", TRUE)))
  check("frames use the character reference", all(vapply(j, function(x) identical(x$spec$references, ref), TRUE)))
  check("frame prompts include style and character", grepl("neo-noir", j[[1]]$spec$prompt) && grepl("red jacket", j[[1]]$spec$prompt))

  fr <- new_output_path("test_frame", "png"); writeBin(charToRaw("x"), fr)
  s <- st3$shots; s$frame_path[1] <- fr; st3$shots <- s
  st3$jobs <- list()
  session$setInputs(render = 1)
  j <- st3$jobs
  vids <- Filter(function(x) x$kind == "video", j)
  check("3 render jobs queued", length(vids) == 3)
  v1 <- Filter(function(x) x$target$shot_id == st3$shots$id[1], vids)[[1]]
  check("shot 1 renders from its start frame", identical(v1$spec$start_image, fr))
  v3 <- Filter(function(x) x$target$shot_id == st3$shots$id[3], vids)[[1]]
  check("shot without a frame falls back to text-to-video", is.null(v3$spec$start_image))
  check("estimate uses the shot length (15 s x 0.084)", abs(v3$est - 15 * 0.084) < 1e-9)
  check("render job records provider units (15 seconds)", v3$credits == 15)
  session$setInputs(render = 2)
  check("pressing render again does not double-queue busy shots", length(Filter(function(x) x$kind == "video", st3$jobs)) == 3)

  st3$jobs <- list(); st3$budget <- 0.5
  session$setInputs(render = 3)
  check("budget cap stops the queue part-way", length(st3$jobs) < 3)

  session$setInputs(save = 1)
  check("project saved", file.exists(file.path(PROJ_DIR, "t1.json")))
})

section("Storyboard: free Gemini planner, frame size, and ask-before-paying")
gemini_text <- function(api_key, model, prompt, system = "", max_tokens = 4096, temperature = 0.7)
  list(text = '{"title":"Free Plan","character":"C","shots":[{"shot":1,"duration":4,"camera":"c","action":"a","prompt":"p"}]}',
       input_tokens = 200, output_tokens = 100)
st6 <- make_state(budget = 10)
isolate(st6$confirm_over <- 0)
testServer(storyboard_server, args = list(st = st6), {
  session$setInputs(idea = "x", style = "s", total = 10, n_shots = 1, planner = "gemini", gemini_text_model = "gemini-3.5-flash",
                    character = "C", frame_provider = "gemini", image_model = "gemini-3.1-flash-image", frame_size = "2K",
                    engine = "wan", quality = "draft", aspect = "16:9", i2v = TRUE, audio = FALSE)
  session$setInputs(plan = 1)
  check("free planner runs without asking", nrow(st6$shots) == 1 && st6$story$title == "Free Plan")
  check("free plan logged at $0 with its tokens", st6$ledger$cost_usd[1] == 0 && st6$ledger$credits[1] == 300)
  session$setInputs(frames = 1)
  check("paid start frame asks first: nothing queued yet", length(st6$jobs) == 0 && !is.null(st6$confirm))
  check("the dialog shows the NB2 2K price", abs(st6$confirm$quote$usd - 0.101) < 1e-9)
  st6$pend_env$fn()
  j <- st6$jobs[[1]]
  check("after confirming, the 2K frame job is queued", length(st6$jobs) == 1 && j$spec$size == "2K" && j$credit_unit == "image output tokens")
})

section("Project round trip")
st4 <- make_state()
isolate(load_project(st4, file.path(PROJ_DIR, "t1.json")))
s4 <- isolate(st4$shots)
check("shots restored with edits", nrow(s4) == 3 && s4$prompt[2] == "Close on Mara, rain on her face" && s4$duration[1] == 3)
check("story and ledger restored", isolate(st4$story$title) == "Rooftop Run" && nrow(isolate(st4$ledger)) == 1)
check("keys are not in the project file", !any(grepl("\"keys\"", readLines(file.path(PROJ_DIR, "t1.json")))))
unlink(file.path(PROJ_DIR, c("t1.json", "autosave.json")))

section("Image and Video tabs queue background jobs")
st5 <- make_state()
testServer(image_server, args = list(st = st5), {
  session$setInputs(provider = "gemini", model = "gemini-3.1-flash-image-preview", prompt = "a fox", style = "photo",
                    aspect = "16:9", quality = "medium", use_char = FALSE)
  session$setInputs(generate = 1)
  j <- st5$jobs[[1]]
  check("image job queued with the photo style", j$kind == "image" && grepl("photorealistic", j$spec$prompt))
})
testServer(video_server, args = list(st = st5), {
  session$setInputs(engine = "wan", prompt = "rooftop", mode = "i2v", aspect = "16:9", seconds = "5", resolution = "480p", audio = FALSE)
  session$setInputs(generate = 1)
  check("i2v without a start frame is refused", length(Filter(function(x) x$kind == "video", st5$jobs)) == 0)
  f <- new_output_path("test_start", "png"); writeBin(charToRaw("x"), f); st5$start_frame <- f
  session$setInputs(generate = 2)
  v <- Filter(function(x) x$kind == "video", st5$jobs)
  check("i2v job queued with the start frame", length(v) == 1 && identical(v[[1]]$spec$start_image, f) && v[[1]]$target$type == "video_tab")
})

section("Shorts tab")
gemini_text <- function(...) list(text = '{"title":"Octo","hook":"Wait.","script":"Wait. Octopuses have three hearts.","visuals":"x"}',
                                 input_tokens = 50, output_tokens = 40)
st7 <- make_state()
isolate(st7$keys$gemini <- "g")
testServer(shorts_server, args = list(st = st7), {
  session$setInputs(topic = "octopus", tone = "fun", seconds = 30, writer = "gemini", script = "", voice_engine = "local",
                    local_voice = "", rate = 0, eleven_voice = "v", visuals = "pick", files = NULL, fit = "blur",
                    captions = TRUE, timing = "even", per_line = 3, position = 0.3, music_vol = 0.15,
                    ss_skill = "cartoon-3d-short", ss_brief = "robot", ss_auth = "subscription", ss_budget = 2,
                    ss_model = "", ss_tools = SS_ALLOWED_TOOLS, ss_no_prompts = TRUE, ss_timeout = 30)
  session$setInputs(write = 1)
  check("script written with the free planner and logged at $0", nrow(st7$ledger) == 1 && st7$ledger$cost_usd[1] == 0)
  session$setInputs(script = "Wait. Octopuses have three hearts.")
  check("built-in voice quoted as free", grepl("tb-cost free", otext(output$voice_cost)))
  session$setInputs(voice_engine = "elevenlabs_flash")
  check("ElevenLabs quoted in credits and money", grepl("About \\$0.002", otext(output$voice_cost)) && grepl("17 ElevenLabs credits", otext(output$voice_cost)))
  session$setInputs(voice_engine = "local", make_voice = 1)
  tts <- Filter(function(x) x$kind == "tts", st7$jobs)
  check("free voice job queued without asking", if (local_tts_available()) length(tts) == 1 && tts[[1]]$est == 0 else TRUE)
  f <- new_output_path("test_clip", "mp4"); writeBin(charToRaw("x"), f)
  session$setInputs(files = f, render = 1)
  sh <- Filter(function(x) x$kind == "short", st7$jobs)
  check("short render queued (free) with captions settings", length(sh) == 1 && sh[[1]]$est == 0 && isTRUE(sh[[1]]$spec$captions) && sh[[1]]$spec$fit == "blur")
  check("Shorts Studio on a plan is quoted free", grepl("Uses your Claude plan", otext(output$ss_cost)) && grepl("tb-cost free", otext(output$ss_cost)))
  session$setInputs(ss_auth = "api", ss_budget = 1.25)
  check("Shorts Studio with an API key quoted at the cap", grepl("About \\$1.250", otext(output$ss_cost)))
  check("status table renders", !is.null(output$ss_status))
})

unlink(list.files(OUT_DIR, pattern = "^(mock|test_)", full.names = TRUE))
finish()
