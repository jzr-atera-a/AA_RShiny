# tests/test_offline.R - pure functions: estimates, request builders, response parsers, retries.
# No network, no keys.  Rscript tests/test_offline.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")

section("App object builds")
check("shinyApp object", inherits(source("app.R", local = new.env())$value, "shiny.appobj"))

section("Architecture: registry, loader, design kit")
check("registry lists 11 enabled modules in order", length(LOADER$modules) == 11 && names(LOADER$modules)[1] == "home")
check("every module folder has ui.R and server.R", all(vapply(names(LOADER$modules), function(m)
  all(file.exists(file.path("modules", m, c("ui.R", "server.R")))), TRUE)))
check("every module defines <id>_ui and <id>_server", all(vapply(names(LOADER$modules), function(m)
  exists(paste0(m, "_ui")) && exists(paste0(m, "_server")), TRUE)))
menu <- as.character(LOADER$sidebar_menu())
check("sidebar has the four sections in order", all(diff(vapply(c("CREATE", "GENERATE", "FINISH", "OPERATE"), function(x) regexpr(x, menu)[1], 0)) > 0))
tabs <- as.character(LOADER$tab_items())
check("each page carries its accent colour", grepl("--gc:#C026D3", tabs) && grepl("--gc:#0D9488", tabs))
check("free cost chip is green, paid is amber with units",
      grepl("tb-cost free", as.character(tb_cost(quote_free()))) &&
        grepl("tb-cost paid.*1,117 image output tokens", as.character(tb_cost(quote_image("gemini", default_prices(), "gemini-3.1-flash-image", "1K")))))
check("status chips map states", grepl("tb-chip ok", tb_status_chip("video ready")) && grepl("tb-chip bad", tb_status_chip("error: x")) && grepl("tb-chip run", tb_status_chip("render queued")))
check("pipeline marks done steps with a check", grepl("tb-step done", as.character(tb_steps(list(list(label = "a", state = "done"))))))
check("stylesheet and script exist", file.exists("www/css/app.css") && file.exists("www/js/app.js") && file.exists("R/_disable_autoload.R"))

section("Cost estimates")
p <- default_prices()
check("Sonnet 5.6: 1M in + 1M out = $12", abs(est_claude_cost(1e6, 1e6, p, "claude-sonnet-5-6") - 12) < 1e-9)
check("Haiku 5.5: 100k in + 1M out = $0.51", abs(est_claude_cost(1e5, 1e6, p, "claude-haiku-5-5") - 0.51) < 1e-9)
check("Haiku long prompts use the higher rate", abs(est_claude_cost(2e5, 0, p, "claude-haiku-5-5") - 0.10) < 1e-9)
check("Opus 5.6: $4 / $20", abs(est_claude_cost(1e6, 1e6, p, "claude-opus-5-6") - 24) < 1e-9)
check("Kling 5 s no sound = 0.42", abs(est_video_cost("kling", 5, p) - 0.42) < 1e-9)
check("Kling 5 s with sound = 0.56", abs(est_video_cost("kling", 5, p, audio = TRUE) - 0.56) < 1e-9)
check("Wan 5 s at 480p = 0.20", abs(est_video_cost("wan", 5, p, "480p") - 0.20) < 1e-9)
check("Wan 5 s at 720p = 0.40", abs(est_video_cost("wan", 5, p, "720p") - 0.40) < 1e-9)
check("Omni 8 s = 0.80 at the default assumption", abs(est_video_cost("omni", 8, p) - 0.80) < 1e-9)
check("Upscale 720p x2, 10 s at 24 fps", abs(est_upscale_cost(1280, 720, 10, 24, 2, p) - (2560 * 1440 / 1e6 * 240 * 0.0008)) < 1e-9)

section("Engine presets")
check("Wan draft is 480p, final 720p", quality_preset("wan", "draft") == "480p" && quality_preset("wan", "final") == "720p")
check("Omni draft is 360p, final 1080p", quality_preset("omni", "draft") == "360p" && quality_preset("omni", "final") == "1080p")
check("Kling durations 3..15", identical(engine_durations("kling"), as.character(3:15)))
check("Wan frames: 5 s -> 81, capped at 161, floor 17",
      wan_frames(5) == 81L && wan_frames(30) == 161L && wan_frames(0.2) == 17L)

section("Request builders")
k1 <- kling_input("a chase", 5, "16:9", audio = TRUE)
check("Kling text-to-video sends aspect ratio and string duration", identical(k1$duration, "5") && k1$aspect_ratio == "16:9" && isTRUE(k1$generate_audio))
k2 <- kling_input("a chase", 7, "16:9", image_url = "https://x/f.png")
check("Kling image-to-video sends image_url, no aspect ratio", k2$image_url == "https://x/f.png" && is.null(k2$aspect_ratio))
w <- wan_input("a chase", 5, "16:9", "480p", image_url = "data:image/png;base64,AA")
check("Wan input carries frames, fps, resolution and image", w$num_frames == 81L && w$frames_per_second == 16L && w$resolution == "480p" && startsWith(w$image_url, "data:"))

tmp_img <- tempfile(fileext = ".png"); writeBin(charToRaw("PNGDATA"), tmp_img)
gb <- gemini_image_body("Mara on a roof", "16:9", tmp_img)
check("Gemini body puts the reference image before the text", !is.null(gb$contents[[1]]$parts[[1]]$inline_data) && !is.null(gb$contents[[1]]$parts[[2]]$text))
check("Gemini body uses responseFormat.image with aspect and size",
      "IMAGE" %in% unlist(gb$generationConfig$responseModalities) && gb$generationConfig$responseFormat$image$aspectRatio == "16:9" &&
        gb$generationConfig$responseFormat$image$imageSize == "1K")
gl <- gemini_image_body("x", "9:16", size = "4K", legacy_config = TRUE)
check("legacy body uses imageConfig", gl$generationConfig$imageConfig$imageSize == "4K" && is.null(gl$generationConfig$responseFormat))
ge <- gemini_image_body("make it night", "16:9", tmp_img, edit_path = tmp_img)
check("edit body: image to edit first, then references, then the instruction",
      length(ge$contents[[1]]$parts) == 3 && grepl("^Edit the first attached image", ge$contents[[1]]$parts[[3]]$text))
ob <- omni_body("gemini-omni-1.1-flash", "a chase", "16:9", "1080p")
check("Omni text-to-video body", ob$input == "a chase" && ob$response_format$type == "video" && ob$generation_config$video_config$task == "text_to_video")
ob2 <- omni_body("gemini-omni-1.1-flash", "a chase", "9:16", "720p", start_image = tmp_img)
check("Omni image-to-video body: image item then text item",
      ob2$input[[1]]$type == "image" && ob2$input[[1]]$mime_type == "image/png" && ob2$input[[2]]$type == "text" &&
        ob2$generation_config$video_config$task == "image_to_video")
js <- jsonlite::toJSON(ob2, auto_unbox = TRUE)
check("Omni body serialises with input as an array", grepl('"input":\\[\\{"type":"image"', js))

section("Response parsers")
cl <- parse_claude_response(list(content = list(list(type = "text", text = "Hi "), list(type = "text", text = "there")),
                                 usage = list(input_tokens = 12, output_tokens = 3)))
check("Claude text joins", cl$text == "Hi there" && cl$output_tokens == 3)

plan_txt <- '```json
{"title": "Rooftop Run", "character": "Mara, 30s, cropped black hair, red jacket",
 "shots": [{"shot": 1, "duration": 6, "camera": "wide crane down", "action": "Mara on roof", "prompt": "Wide shot..."},
           {"shot": 2, "duration": "40", "camera": "handheld", "action": "runs", "prompt": "Handheld..."},
           {"shot": 3, "camera": "close", "action": "jumps", "prompt": "Close..."}]}
```'
pl <- parse_shot_plan(plan_txt, 3, 15)
check("Shot plan: title and character read", pl$title == "Rooftop Run" && grepl("red jacket", pl$character))
check("Shot plan: three shots, durations clamped and filled", nrow(pl$shots) == 3 && identical(pl$shots$duration, c(6, 15, 3)))
check("Shot plan: bad reply gives a clear error", grepl("JSON", errmsg(parse_shot_plan("Sorry, I cannot."))))
sh <- shots_from_plan(pl$shots)
check("Shots table gets ids and empty file columns", nrow(sh) == 3 && all(nzchar(sh$id)) && all(sh$video_path == ""))

b64 <- base64enc::base64encode(charToRaw("PNGDATA"))
check("OpenAI image decodes", identical(parse_openai_image(list(data = list(list(b64_json = b64))))$bytes, charToRaw("PNGDATA")))
gi <- parse_gemini_image(list(candidates = list(list(content = list(parts = list(list(text = "x"), list(inlineData = list(mimeType = "image/jpeg", data = b64))))))))
check("Gemini image (camelCase) decodes as jpg", gi$ext == "jpg")
gi2 <- parse_gemini_image(list(candidates = list(list(content = list(parts = list(list(inline_data = list(mime_type = "image/png", data = b64))))))))
check("Gemini image (snake_case) decodes as png", gi2$ext == "png")

rest_shape <- list(id = "i1", status = "completed", steps = list(
  list(type = "user_input", content = list(list(type = "text", text = "p"))),
  list(type = "model_output", content = list(list(type = "video", mime_type = "video/mp4", data = "QUJD")))))
check("Omni REST shape: video data found in steps", parse_omni_video(rest_shape)$data == "QUJD")
check("Omni SDK shape: output_video uri found", parse_omni_video(list(output_video = list(uri = "https://g/files/abc")))$uri == "https://g/files/abc")
check("Omni no video: clear error", grepl("no video", errmsg(parse_omni_video(list(status = "failed")))))
check("fal video url read", parse_fal_video_url(list(video = list(url = "https://fal/v.mp4"))) == "https://fal/v.mp4")

section("Errors and retries")
check("OpenAI error text", grepl("HTTP 401: Bad key", api_error("OpenAI", list(status = 401, body = list(error = list(message = "Bad key")), raw = ""))))
check("fal validation list error text", grepl("field required", api_error("fal.ai", list(status = 422, body = list(detail = list(list(msg = "field required"))), raw = ""))))
n <- 0
r <- with_retry(function() { n <<- n + 1; list(status = if (n < 3) 429 else 200) }, base_wait = 0.01)
check("429 is retried until success", r$status == 200 && n == 3)
n <- 0
r <- with_retry(function() { n <<- n + 1; list(status = 400) }, base_wait = 0.01)
check("400 is not retried", r$status == 400 && n == 1)
n <- 0
r <- with_retry(function() { n <<- n + 1; if (n == 1) stop("timeout") else list(status = 200) }, base_wait = 0.01)
check("network error is retried", r$status == 200 && n == 2)

section("Budget reservation")
st <- make_state(budget = 1)
isolate({
  id <- job_submit(st, "mock", "m1", list(sleep = 0), est = 0.7)
  check("first job queued", st$jobs[[id]]$status == "queued")
  check("second job blocked by the reserved amount", grepl("Budget cap", errmsg(job_submit(st, "mock", "m2", list(), est = 0.5))))
  check("missing key refused before queueing",
        grepl("key", errmsg(job_submit(make_state(keys = list(anthropic = "", openai = "", gemini = "", fal = "")), "mock", "m", list(), keys_needed = "fal"))))
})

section("ffmpeg argument builder (no ffmpeg needed)")
clips <- data.frame(path = c("a.mp4", "b.mp4", "c.mp4"), duration = c(5, 6, 4), has_audio = c(TRUE, FALSE, TRUE))
a <- build_assembly_args(clips, "out.mp4", list(width = 1920, height = 1080, fps = 24, xfade = 0.5, keep_audio = TRUE, crf = 18))
fc <- a[which(a == "-filter_complex") + 1]
check("silent track added for the clip without sound", sum(a == "anullsrc=r=48000:cl=stereo") == 1)
check("two video crossfades and two audio crossfades", lengths(regmatches(fc, gregexpr("xfade=", fc))) == 2 + 0 && grepl("acrossfade", fc))
check("total length = 15 - 2 x 0.5 = 14", a[which(a == "-t")[length(which(a == "-t"))] + 1] == "14.000")
a0 <- build_assembly_args(clips, "out.mp4", list(width = 1280, height = 720, fps = 24, xfade = 0, keep_audio = FALSE))
check("hard cut uses concat and drops audio", grepl("concat=n=3:v=1:a=0", a0[which(a0 == "-filter_complex") + 1]) && "-an" %in% a0)
check("4K 9:16 output size", identical(output_size("4k", "9:16"), c(2160, 3840)))

section("Costs: units, free options and quotes")
check("Nano Banana 2 prices by size", est_image_cost("gemini", p, "gemini-3.1-flash-image", "512") == 0.045 &&
        est_image_cost("gemini", p, "gemini-3.1-flash-image", "4K") == 0.151)
check("Nano Banana Pro 4K", est_image_cost("gemini", p, "gemini-3-pro-image", "4K") == 0.24)
qi <- quote_image("gemini", p, "gemini-3.1-flash-image", "1K", 2)
check("NB2 quote: 2 images = $0.134 = 2,233 image tokens", abs(qi$usd - 0.134) < 1e-9 && qi$credits == 2233)
check("sizes and reference limits per model", identical(image_sizes_for("gemini-3-pro-image"), c("1K", "2K", "4K")) &&
        max_refs_for("gemini-3.1-flash-image") == 14 && max_refs_for("gemini-2.5-flash-image") == 3)
qt <- quote_tts("elevenlabs_flash", strrep("a", 1000), p)
check("ElevenLabs Flash: 1,000 chars = 500 credits = $0.05", qt$credits == 500 && abs(qt$usd - 0.05) < 1e-9)
check("built-in voice is free", isTRUE(quote_tts("local", "hello", p)$free))
check("Gemini free tier planner is free", isTRUE(quote_gemini_text()$free))
check("Claude Code on a plan is free; with an API key it is the cap",
      isTRUE(quote_claude_code("subscription", 2)$free) && quote_claude_code("api", 3)$usd == 3)
qs <- quote_sum(list(quote_video("kling", 5, p), quote_video("kling", 10, p)))
check("summed video quote: 15 s, $1.26", qs$credits == 15 && abs(qs$usd - 1.26) < 1e-9)
check("fmt_quote marks paid and free", startsWith(fmt_quote(qs), "Paid: about $1.260") && startsWith(fmt_quote(quote_free()), "Free"))
cc <- cost_catalog(p)
check("catalog lists every service with a free-alternative column", nrow(cc) >= 15 && "Free alternative" %in% names(cc))

section("Ask before paying")
st <- make_state(); isolate(st$confirm_over <- 0)
ran <- 0
isolate(request_paid(st, quote_free(), "free", function() ran <<- ran + 1))
check("free action runs at once", ran == 1)
isolate(request_paid(st, list(usd = 0.2, credits = 0, unit = "", free = FALSE, note = ""), "paid", function() ran <<- ran + 10))
check("paid action waits for confirmation", ran == 1 && !is.null(isolate(st$confirm)) && is.function(isolate(st$pend_env)$fn))
isolate(st$pend_env$fn())
check("confirmed action runs", ran == 11)
isolate(st$confirm_over <- 1)
isolate(request_paid(st, list(usd = 0.2, credits = 0, unit = "", free = FALSE, note = ""), "cheap", function() ran <<- ran + 100))
check("paid action under the threshold runs at once", ran == 111)

section("Gemini text, captions, scripts")
gt <- parse_gemini_text(list(candidates = list(list(content = list(parts = list(list(text = "thinking", thought = TRUE), list(text = "{\"a\":1}"))))),
                        usageMetadata = list(promptTokenCount = 10, candidatesTokenCount = 5)))
check("Gemini text skips thought parts", gt$text == "{\"a\":1}" && gt$output_tokens == 5)
gi3 <- parse_gemini_image(list(candidates = list(list(content = list(parts = list(
  list(thought = TRUE, inlineData = list(mimeType = "image/png", data = base64enc::base64encode(charToRaw("DRAFT")))),
  list(inlineData = list(mimeType = "image/png", data = b64))))))))
check("Gemini image skips the thinking draft", identical(gi3$bytes, charToRaw("PNGDATA")))
w <- even_word_timings("Octopuses have three hearts. Really!", 4)
check("even timings: 5 words inside the audio, in order", nrow(w) == 5 && w$start[1] >= 0.1 && max(w$end) <= 4 && all(diff(w$start) > 0))
check("punctuation gets a longer slot", (w$end[4] - w$start[4]) > (w$end[1] - w$start[1]) * 0.9)
ass <- build_ass(w, per_line = 2)
check("ASS has 3 caption events with karaoke timing", length(gregexpr("Dialogue:", ass)[[1]]) == 3 && grepl("\\\\k[0-9]+\\}OCTOPUSES", ass))
check("ASS escapes braces", grepl("\\\\\\{", build_ass(data.frame(start = 0, end = 1, word = "{x}"))))
check("ASS time format", ass_time(65.5) == "0:01:05.50")
sc <- parse_short_script('{"title": "Octo", "hook": "Wait.", "script": "Wait. Octopuses...", "visuals": ["a", "b"]}')
check("short script parsed", sc$title == "Octo" && startsWith(sc$script, "Wait.") && grepl("b", sc$visuals))
check("plain-text reply becomes the script", parse_short_script("Just words.")$script == "Just words.")

section("Shorts Studio via Claude Code")
a1 <- build_claude_args("cartoon-3d-short", "robot dances", auth = "api", max_budget = 1.5)
check("print mode, stream-json, the skill as a slash command", a1[1] == "-p" && startsWith(a1[2], "/cartoon-3d-short robot dances") &&
        "stream-json" %in% a1 && "--verbose" %in% a1)
check("API runs carry a hard budget cap", a1[which(a1 == "--max-budget-usd") + 1] == "1.50")
check("edits auto-accepted, tools restricted, no prompts", "acceptEdits" %in% a1 && any(grepl("Bash\\(npx", a1)) && "--permission-prompts" %in% a1)
a2 <- build_claude_args("captions", "x", auth = "subscription", no_prompts = FALSE)
check("plan runs have no budget flag; prompts flag optional", !("--max-budget-usd" %in% a2) && !("--permission-prompts" %in% a2))
log <- c('{"type":"system","subtype":"init"}',
         '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"npx remotion render"}}]}}',
         'not json', '{"type":"result","subtype":"success","is_error":false,"result":"Done. FINAL: final/short.mp4","total_cost_usd":0.42}')
pc <- parse_claude_stream(log)
check("stream parsed: result, cost, last tool", pc$cost == 0.42 && !pc$is_error && grepl("FINAL", pc$result) && grepl("remotion", pc$last_activity))
wd <- file.path(tempdir(), "ssw"); dir.create(file.path(wd, "final"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(wd, "node_modules"), showWarnings = FALSE)
t0 <- Sys.time() - 5
writeBin(charToRaw("a"), file.path(wd, "node_modules", "x.mp4")); writeBin(charToRaw("bb"), file.path(wd, "scratch.mp4"))
writeBin(charToRaw("ccc"), file.path(wd, "final", "out.mp4"))
check("finds the MP4 in final/, ignores node_modules", basename(find_new_mp4(wd, t0)) == "out.mp4")
check("FINAL hint wins", basename(find_new_mp4(wd, t0, "scratch.mp4")) == "scratch.mp4")
check("cmd shims wrapped on Windows only", if (is_windows()) cmd_wrap("x.cmd", "a")$bin == "cmd.exe" else cmd_wrap("x.cmd", "a")$bin == "x.cmd")

finish()
