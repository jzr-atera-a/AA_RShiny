# R/api_gemini.R - Google Gemini API: images (Nano Banana) and video (Gemini Omni Flash)
#
# Video note: Google shut down the Veo 3.1 preview models in the Gemini API on
# 22 October 2026 and points to Gemini Omni Flash, which uses the Interactions endpoint:
#   POST /v1beta/interactions  {model, input, response_format, generation_config}
# Docs: https://ai.google.dev/gemini-api/docs/omni

GEMINI_BASE <- "https://generativelanguage.googleapis.com/v1beta"
gemini_headers <- function(api_key) list("x-goog-api-key" = api_key)

gemini_test <- function(api_key) {
  r <- http_get(paste0(GEMINI_BASE, "/models"), headers = gemini_headers(api_key), timeout_s = 30)
  if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
  invisible(TRUE)
}

# Free call. Returns list(image = <ids>, video = <ids>)
gemini_list_models <- function(api_key) {
  r <- http_get(paste0(GEMINI_BASE, "/models?pageSize=1000"), headers = gemini_headers(api_key), timeout_s = 30)
  if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
  ids <- sub("^models/", "", vapply(r$body$models %||% list(), function(m) m$name %||% "", character(1)))
  list(image = sort(ids[grepl("image", ids)]), video = sort(ids[grepl("omni|veo", ids)]),
       text = sort(ids[grepl("flash", ids) & !grepl("image|tts|audio|live|omni|embed|veo", ids)]))
}

# ---- images (Nano Banana) -------------------------------------------
# Google's REST examples put size and aspect ratio in generationConfig.responseFormat.image;
# older examples (and the SDKs) use generationConfig.imageConfig. The app sends the
# documented REST form first and retries once with the older form if Google rejects it.

parse_gemini_image <- function(body) {
  part <- NULL
  for (cand in body$candidates %||% list()) {
    for (p in cand$content$parts %||% list()) {
      if (isTRUE(p$thought)) next                 # skip draft images from thinking
      d <- p$inlineData %||% p$inline_data
      if (!is.null(d)) part <- d                  # keep the last final image
    }
  }
  if (is.null(part)) {
    reason <- body$candidates[[1]]$finishReason %||% body$promptFeedback$blockReason %||% ""
    stop("Gemini returned no image", if (nzchar(reason)) paste0(" (", reason, ")") else
         " (the prompt may have been blocked by safety filters)", call. = FALSE)
  }
  mime <- part$mimeType %||% part$mime_type %||% "image/png"
  list(bytes = base64enc::base64decode(part$data), mime = mime, ext = mime_ext(mime), revised_prompt = "")
}

image_part <- function(path) list(inline_data = list(mime_type = ext_mime(path), data = base64enc::base64encode(path)))

# reference_paths: images sent with the prompt so the same character, costume, place or
# style carries into the new image. edit_path: an image to change by instruction.
gemini_image_body <- function(prompt, aspect_ratio, reference_paths = character(), size = "1K",
                              edit_path = NULL, legacy_config = FALSE) {
  parts <- lapply(reference_paths, image_part)
  if (!is.null(edit_path)) {
    parts <- c(list(image_part(edit_path)), parts)
    prompt <- paste("Edit the first attached image. Keep everything else the same. Change:", prompt)
  } else if (length(reference_paths) > 0) {
    prompt <- paste("Use the attached image(s) as references for the character's face, hair, build,",
                    "costume, the location and the style. Keep them identical. New image:", prompt)
  }
  parts[[length(parts) + 1L]] <- list(text = prompt)
  img_cfg <- list(aspectRatio = aspect_ratio)
  if (!is.null(size) && nzchar(size)) img_cfg$imageSize <- size
  gc <- list(responseModalities = list("TEXT", "IMAGE"))
  if (legacy_config) gc$imageConfig <- img_cfg else gc$responseFormat <- list(image = img_cfg)
  list(contents = list(list(role = "user", parts = parts)), generationConfig = gc)
}

gemini_image <- function(api_key, model, prompt, aspect_ratio, reference_paths = character(),
                         size = "1K", edit_path = NULL) {
  if (nb_family(model) %in% c("lite", "legacy")) size <- NULL     # these take no size setting
  if (!is.null(size) && !(size %in% image_sizes_for(model))) size <- "1K"
  url <- sprintf("%s/models/%s:generateContent", GEMINI_BASE, model)
  body <- gemini_image_body(prompt, aspect_ratio, reference_paths, size, edit_path)
  r <- http_post_json(url, body, headers = gemini_headers(api_key), timeout_s = 300)
  if (!r$ok && r$status == 400 && grepl("responseFormat|response_format|Unknown name|Invalid JSON", r$raw)) {
    body <- gemini_image_body(prompt, aspect_ratio, reference_paths, size, edit_path, legacy_config = TRUE)
    r <- http_post_json(url, body, headers = gemini_headers(api_key), timeout_s = 300)
  }
  if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
  parse_gemini_image(r$body)
}

# ---- free text model (shot planning on a free-tier key) ------------------

gemini_text <- function(api_key, model, prompt, system = "", max_tokens = 4096, temperature = 0.7) {
  body <- list(contents = list(list(role = "user", parts = list(list(text = prompt)))),
               generationConfig = list(maxOutputTokens = as.integer(max_tokens), temperature = temperature))
  if (nzchar(system)) body$systemInstruction <- list(parts = list(list(text = system)))
  r <- http_post_json(sprintf("%s/models/%s:generateContent", GEMINI_BASE, model), body,
                      headers = gemini_headers(api_key), timeout_s = 180)
  if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
  parse_gemini_text(r$body)
}

parse_gemini_text <- function(body) {
  parts <- body$candidates[[1]]$content$parts %||% list()
  txt <- paste(vapply(Filter(function(p) !isTRUE(p$thought) && !is.null(p$text), parts),
                      function(p) p$text, ""), collapse = "")
  if (!nzchar(txt)) stop("Gemini returned no text", call. = FALSE)
  list(text = txt,
       input_tokens = as.numeric(body$usageMetadata$promptTokenCount %||% 0),
       output_tokens = as.numeric(body$usageMetadata$candidatesTokenCount %||% 0))
}

# ---- video: Gemini Omni Flash -----------------------------------------

omni_body <- function(model, prompt, aspect_ratio, resolution, start_image = NULL) {
  input <- if (is.null(start_image)) prompt else list(
    list(type = "image", data = base64enc::base64encode(start_image), mime_type = ext_mime(start_image)),
    list(type = "text", text = prompt)
  )
  list(
    model = model,
    input = input,
    response_format = list(type = "video", aspect_ratio = aspect_ratio, resolution = resolution),
    generation_config = list(video_config = list(task = if (is.null(start_image)) "text_to_video" else "image_to_video"))
  )
}

# Pure function: find the video in an interaction response. Google documents two shapes
# (SDK: output_video; REST: steps[] -> model_output -> content[] type "video"), so search
# the whole response for the first item of type "video" carrying data or a uri.
parse_omni_video <- function(body) {
  if (!is.null(body$output_video)) {
    ov <- body$output_video
    if (!is.null(ov$data) || !is.null(ov$uri)) return(list(data = ov$data, uri = ov$uri))
  }
  found <- NULL
  walk <- function(x) {
    if (!is.null(found) || !is.list(x)) return(invisible())
    if (identical(x$type, "video") && (!is.null(x$data) || !is.null(x$uri))) {
      found <<- list(data = x$data, uri = x$uri)
      return(invisible())
    }
    for (el in x) walk(el)
  }
  walk(body)
  if (is.null(found)) {
    st <- body$status %||% "unknown"
    stop(sprintf("Omni returned no video (status: %s). The prompt may have been filtered.", st), call. = FALSE)
  }
  found
}

# Files API: wait until ACTIVE then download (used when the video comes back as a uri)
gemini_download_file <- function(api_key, uri, path, max_wait_s = 300) {
  file_id <- sub("^.*files/([^/:?]+).*$", "\\1", uri)
  t0 <- Sys.time()
  repeat {
    r <- http_get(sprintf("%s/files/%s", GEMINI_BASE, file_id), headers = gemini_headers(api_key))
    if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
    state <- r$body$state %||% "ACTIVE"
    if (identical(state, "ACTIVE")) break
    if (identical(state, "FAILED")) stop("Gemini file processing failed", call. = FALSE)
    if (as.numeric(difftime(Sys.time(), t0, units = "secs")) > max_wait_s) stop("Timed out waiting for the video file", call. = FALSE)
    Sys.sleep(5)
  }
  download_file(sprintf("%s/files/%s:download?alt=media", GEMINI_BASE, file_id), path,
                headers = gemini_headers(api_key))
}

# One synchronous call (Omni returns when the clip is ready, so the timeout is long).
# Runs inside a background worker, so the app stays responsive.
omni_generate <- function(api_key, model, prompt, aspect_ratio, resolution, path, start_image = NULL) {
  body <- omni_body(model, prompt, aspect_ratio, resolution, start_image)
  r <- http_post_json(paste0(GEMINI_BASE, "/interactions"), body,
                      headers = gemini_headers(api_key), timeout_s = 900)
  if (!r$ok) stop(api_error("Gemini", r), call. = FALSE)
  v <- parse_omni_video(r$body)
  if (!is.null(v$data)) {
    writeBin(base64enc::base64decode(v$data), path)
  } else {
    gemini_download_file(api_key, v$uri, path)
  }
  path
}
