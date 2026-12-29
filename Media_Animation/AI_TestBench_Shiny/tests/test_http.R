# tests/test_http.R - the real request / poll / upload / download code against a local stub
# of fal.ai and Gemini (tests/stub_server.py). Needs python3; no keys, no internet.
# Rscript tests/test_http.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")

py <- Sys.which("python3"); if (!nzchar(py)) py <- Sys.which("python")
if (!nzchar(py)) { cat("python not found: skipping\n"); quit(status = 0) }
port <- 8766
srv <- processx::process$new(py, c("tests/stub_server.py", port))
on.exit(srv$kill(), add = TRUE)
Sys.sleep(1.2)
base <- sprintf("http://127.0.0.1:%d", port)

# Point the API code at the stub. fal_run polls every 5 s, so speed it up for tests.
FAL_QUEUE <- base; FAL_REST <- base; GEMINI_BASE <- paste0(base, "/v1beta"); ELEVEN_BASE <- base
real_sleep <- base::Sys.sleep
Sys.sleep <- function(t) real_sleep(min(t, 0.05))
Sys.setenv(FAL_KEY = "f", GEMINI_API_KEY = "g", ELEVENLABS_API_KEY = "e")
last <- function() jsonlite::fromJSON(paste0(base, "/last"), simplifyVector = FALSE)

out <- file.path(tempdir(), "httptest"); dir.create(out, showWarnings = FALSE)
frame <- file.path(out, "frame.png"); writeBin(charToRaw("PNGFRAME"), frame)
ep <- default_endpoints()

section("Kling image-to-video: upload start frame, submit, poll, download")
res <- run_job_spec(list(kind = "video", engine = "kling", prompt = "Mara jumps", seconds = 6,
                         aspect = "16:9", resolution = "auto", audio = TRUE, start_image = frame,
                         endpoints = ep, out_dir = out))
check("video downloaded", file.exists(res$path) && identical(readBin(res$path, "raw", 100), charToRaw("FALVIDEO")))
check("remote url kept for later upscaling", res$remote_url == paste0(base, "/video.mp4"))
L <- last()
kb <- L[[paste0("/", ep$kling_i2v)]]
check("i2v endpoint used with the CDN url of the frame", !is.null(kb) && kb$body$image_url == paste0(base, "/cdn/1.png"))
check("Kling got duration '6' and sound on", identical(kb$body$duration, "6") && isTRUE(kb$body$generate_audio))
check("fal auth header sent", identical(kb$auth, "Key f"))

section("Wan text-to-video")
res <- run_job_spec(list(kind = "video", engine = "wan", prompt = "rooftop", seconds = 5, aspect = "16:9",
                         resolution = "480p", audio = FALSE, start_image = NULL, endpoints = ep, out_dir = out))
wb <- last()[[paste0("/", ep$wan_t2v)]]
check("Wan t2v endpoint, 81 frames, 480p", !is.null(wb) && wb$body$num_frames == 81 && wb$body$resolution == "480p" && is.null(wb$body$image_url))
check("Wan video downloaded", file.exists(res$path))

section("fal error surfaces readably")
e <- errmsg(run_job_spec(list(kind = "video", engine = "wan", prompt = "bad", seconds = 5, aspect = "16:9",
                              resolution = "480p", endpoints = ep, out_dir = out)))
check(sprintf("422 message shown (%s)", e), grepl("422", e) && grepl("prompt rejected", e))

section("Gemini Omni Flash")
res <- run_job_spec(list(kind = "video", engine = "omni", prompt = "chase", seconds = 8, aspect = "16:9",
                         resolution = "1080p", model = "gemini-omni-1.1-flash", start_image = NULL, endpoints = ep, out_dir = out))
check("inline video data written", identical(readBin(res$path, "raw", 100), charToRaw("OMNIDATA")))
ob <- last()[["/v1beta/interactions"]]
check("Omni body: model, video format, resolution", ob$body$model == "gemini-omni-1.1-flash" &&
        ob$body$response_format$type == "video" && ob$body$response_format$resolution == "1080p")
check("Omni key header sent", identical(ob$goog, "g"))
res <- run_job_spec(list(kind = "video", engine = "omni", prompt = "chase", seconds = 8, aspect = "9:16",
                         resolution = "720p", model = "gemini-omni-1.1-flash", start_image = frame, endpoints = ep, out_dir = out))
check("uri delivery: waits for ACTIVE then downloads", identical(readBin(res$path, "raw", 100), charToRaw("OMNIURIDATA")))
ob <- last()[["/v1beta/interactions"]]
check("image-to-video sent the frame as an image item", ob$body$input[[1]]$type == "image" &&
        ob$body$input[[1]]$data == base64enc::base64encode(charToRaw("PNGFRAME")))

section("Upscale reuses the remote url (no re-upload)")
res <- run_job_spec(list(kind = "upscale", input = frame, remote_url = paste0(base, "/video.mp4"), scale = 2,
                         endpoints = ep, out_dir = out))
ub <- last()[[paste0("/", ep$upscale)]]
check("upscaler got the existing url and scale 2", ub$body$video_url == paste0(base, "/video.mp4") && ub$body$scale == 2)
check("upscaled file downloaded", file.exists(res$path))

section("Nano Banana image: sizes, references, edits, format fallback")
ref <- file.path(out, "ref.png"); writeBin(charToRaw("REFIMG"), ref)
res <- run_job_spec(list(kind = "image", provider = "gemini", model = "gemini-3.1-flash-image", prompt = "Mara on a roof",
                         aspect = "16:9", size = "2K", references = c(ref, frame), out_dir = out))
check("final image kept, thinking draft skipped", identical(readBin(res$path, "raw", 100), charToRaw("NBIMAGE")))
gb <- last()[["/v1beta/models/gemini-3.1-flash-image:generateContent"]]$body
check("2K size and aspect sent in responseFormat.image", gb$generationConfig$responseFormat$image$imageSize == "2K" &&
        gb$generationConfig$responseFormat$image$aspectRatio == "16:9")
check("both references sent before the text", length(gb$contents[[1]]$parts) == 3 && !is.null(gb$contents[[1]]$parts[[1]]$inline_data))
res <- run_job_spec(list(kind = "image", provider = "gemini", model = "gemini-3-pro-image", prompt = "make it night",
                         aspect = "16:9", size = "512", edit_path = frame, out_dir = out))
eb <- last()[["/v1beta/models/gemini-3-pro-image:generateContent"]]$body
check("edit sends the current image first; Pro has no 512 so 1K is used",
      eb$contents[[1]]$parts[[1]]$inline_data$data == base64enc::base64encode(charToRaw("PNGFRAME")) &&
        eb$generationConfig$responseFormat$image$imageSize == "1K")
res <- run_job_spec(list(kind = "image", provider = "gemini", model = "oldapi-image", prompt = "x", aspect = "1:1",
                         size = "1K", out_dir = out))
ob3 <- last()[["/v1beta/models/oldapi-image:generateContent"]]$body
check("rejected responseFormat retried with imageConfig", file.exists(res$path) && !is.null(ob3$generationConfig$imageConfig))

section("Free Gemini text planner")
gt <- gemini_text("g", "gemini-3.5-flash", "plan", system = "sys")
check("plan text and token counts returned", grepl("shots", gt$text) && gt$input_tokens == 100)
tb <- last()[["/v1beta/models/gemini-3.5-flash:generateContent"]]$body
check("system instruction sent", tb$systemInstruction$parts[[1]]$text == "sys")

section("ElevenLabs voice")
res <- run_job_spec(list(kind = "tts", engine = "elevenlabs_flash", text = "Hello there", voice = "VOICE1", out_dir = out))
check("mp3 saved", identical(readBin(res$path, "raw", 100), charToRaw("ID3MP3DATA")) && grepl("\\.mp3$", res$path))
eb2 <- last()[["/v1/text-to-speech/VOICE1"]]
check("Flash model and text sent", eb2$body$model_id == "eleven_flash_v2_5" && eb2$body$text == "Hello there")
Sys.setenv(ELEVENLABS_API_KEY = "bad")
check("ElevenLabs bad key reported", grepl("401.*Invalid API key", errmsg(run_job_spec(list(kind = "tts", engine = "elevenlabs_multi", text = "x", out_dir = out)))))

section("Bad keys")
Sys.setenv(FAL_KEY = "wrong")
e <- errmsg(run_job_spec(list(kind = "rife", input = frame, remote_url = paste0(base, "/video.mp4"), endpoints = ep, out_dir = out)))
check(sprintf("fal 401 reported (%s)", e), grepl("401", e))
Sys.setenv(FAL_KEY = "")
check("missing key reported", grepl("No fal.ai", errmsg(run_job_spec(list(kind = "rife", input = frame, endpoints = ep, out_dir = out)))))

finish()
