# R/api_fal.R - fal.ai: hosted Kling, Wan (open-source), Real-ESRGAN upscaling, RIFE
# Queue flow: POST queue.fal.run/<endpoint> -> poll status_url -> GET response_url.
# Auth header: "Authorization: Key <FAL_KEY>"

FAL_QUEUE <- "https://queue.fal.run"
FAL_REST  <- "https://rest.alpha.fal.ai"
fal_headers <- function(api_key) list(Authorization = paste("Key", api_key))

fal_submit <- function(api_key, endpoint, input) {
  r <- http_post_json(paste0(FAL_QUEUE, "/", endpoint), input,
                      headers = fal_headers(api_key), timeout_s = 180)
  if (!r$ok) stop(api_error("fal.ai", r), call. = FALSE)
  list(status_url = r$body$status_url, response_url = r$body$response_url,
       request_id = r$body$request_id %||% "")
}

fal_status <- function(api_key, status_url) {
  r <- http_get(status_url, headers = fal_headers(api_key), timeout_s = 60)
  if (!r$ok) stop(api_error("fal.ai", r), call. = FALSE)
  r$body$status %||% ""
}

fal_result <- function(api_key, response_url) {
  r <- http_get(response_url, headers = fal_headers(api_key), timeout_s = 120)
  if (!r$ok) stop(api_error("fal.ai", r), call. = FALSE)
  r$body
}

parse_fal_video_url <- function(result) {
  url <- result$video$url %||% result$video_url
  if (is.null(url)) stop("fal.ai result has no video URL", call. = FALSE)
  url
}

# Submit, poll until done, return the result body. on_status(msg) reports progress.
fal_run <- function(api_key, endpoint, input, on_status = function(msg) NULL, max_min = 20) {
  sub <- fal_submit(api_key, endpoint, input)
  t0 <- Sys.time()
  repeat {
    Sys.sleep(5)
    s <- fal_status(api_key, sub$status_url)
    el <- as.integer(difftime(Sys.time(), t0, units = "secs"))
    on_status(sprintf("%s: %s (%d s)", endpoint, s, el))
    if (identical(s, "COMPLETED")) break
    if (!s %in% c("IN_QUEUE", "IN_PROGRESS")) stop("fal.ai job ended with status: ", s, call. = FALSE)
    if (el > max_min * 60) stop(sprintf("Timed out after %d minutes", max_min), call. = FALSE)
  }
  fal_result(api_key, sub$response_url)
}

# ---- uploads ---------------------------------------------------------
# Local files (start frames, Omni clips, your final cut) must be reachable by fal.
# First try fal's CDN upload; if that fails, fall back to a data URI (fine for images,
# slower for large videos).
fal_upload <- function(api_key, path) {
  url <- tryCatch({
    init <- http_post_json(
      paste0(FAL_REST, "/storage/upload/initiate?storage_type=fal-cdn-v3"),
      list(content_type = ext_mime(path), file_name = basename(path)),
      headers = fal_headers(api_key), timeout_s = 60)
    if (!init$ok) stop(api_error("fal.ai upload", init))
    put <- httr::PUT(init$body$upload_url, body = httr::upload_file(path, type = ext_mime(path)),
                     httr::timeout(600))
    if (httr::status_code(put) >= 300) stop("upload PUT failed")
    init$body$file_url
  }, error = function(e) NULL)
  if (!is.null(url)) return(url)
  if (file.size(path) > 30 * 1024^2) stop("Could not upload the file to fal.ai and it is too large for a data URI", call. = FALSE)
  file_data_uri(path)
}

# ---- request builders (pure, tested offline) --------------------------

kling_input <- function(prompt, seconds, aspect_ratio, audio = FALSE, image_url = NULL) {
  x <- list(prompt = prompt, duration = as.character(as.integer(seconds)),
            generate_audio = isTRUE(audio))
  if (is.null(image_url)) x$aspect_ratio <- aspect_ratio else x$image_url <- image_url
  x
}

# Wan is billed and generated at 16 fps: frames = seconds * 16 + 1, limited to 17..161
wan_frames <- function(seconds) as.integer(max(17, min(161, round(as.numeric(seconds) * 16) + 1)))

wan_input <- function(prompt, seconds, aspect_ratio, resolution = "720p", image_url = NULL,
                      negative = "blurry, distorted face, extra limbs, low quality, text, watermark") {
  x <- list(prompt = prompt, num_frames = wan_frames(seconds), frames_per_second = 16L,
            resolution = resolution, aspect_ratio = aspect_ratio, negative_prompt = negative,
            interpolator_model = "film", num_interpolated_frames = 1L,
            adjust_fps_for_interpolation = TRUE, video_quality = "high")
  if (!is.null(image_url)) x$image_url <- image_url
  x
}
