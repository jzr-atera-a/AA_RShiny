# R/api_openai.R - OpenAI Images API (gpt-image models)
# DALL-E does not appear in the current model lists found during research, so the
# defaults are gpt-image models. "Refresh model lists" in Settings shows what your key can use.

openai_headers <- function(api_key) list(Authorization = paste("Bearer", api_key))

openai_test <- function(api_key) {
  r <- http_get("https://api.openai.com/v1/models", headers = openai_headers(api_key), timeout_s = 30)
  if (!r$ok) stop(api_error("OpenAI", r), call. = FALSE)
  invisible(TRUE)
}

openai_list_image_models <- function(api_key) {
  r <- http_get("https://api.openai.com/v1/models", headers = openai_headers(api_key), timeout_s = 30)
  if (!r$ok) stop(api_error("OpenAI", r), call. = FALSE)
  ids <- vapply(r$body$data %||% list(), function(m) m$id %||% "", character(1))
  sort(ids[grepl("image", ids)])
}

parse_openai_image <- function(body) {
  item <- body$data[[1]] %||% list()
  b64 <- item$b64_json
  if (is.null(b64)) stop("OpenAI returned no image data", call. = FALSE)
  list(bytes = base64enc::base64decode(b64), mime = "image/png", ext = "png",
       revised_prompt = item$revised_prompt %||% "")
}

openai_image <- function(api_key, model, prompt, aspect_ratio, quality = "medium") {
  body <- list(model = model, prompt = prompt, size = openai_size(aspect_ratio),
               quality = quality, n = 1L, output_format = "png")
  r <- http_post_json("https://api.openai.com/v1/images/generations", body,
                      headers = openai_headers(api_key), timeout_s = 300)
  if (!r$ok) stop(api_error("OpenAI", r), call. = FALSE)
  parse_openai_image(r$body)
}
