# R/api_claude.R - Anthropic Messages API (same endpoint and headers as the books app)

CLAUDE_URL <- "https://api.anthropic.com/v1/messages"
claude_headers <- function(api_key) list("x-api-key" = api_key, "anthropic-version" = "2023-06-01")

claude_chat <- function(api_key, model, messages, system = "", max_tokens = 1024, temperature = 0.7) {
  body <- list(model = model, max_tokens = as.integer(max_tokens),
               temperature = temperature, messages = messages)
  if (nzchar(system)) body$system <- system
  r <- http_post_json(CLAUDE_URL, body, headers = claude_headers(api_key), timeout_s = 180)
  if (!r$ok) stop(api_error("Anthropic", r), call. = FALSE)
  parse_claude_response(r$body)
}

parse_claude_response <- function(body) {
  blocks <- Filter(function(b) identical(b$type, "text"), body$content %||% list())
  list(
    text = paste(vapply(blocks, function(b) b$text %||% "", character(1)), collapse = ""),
    input_tokens = as.numeric(body$usage$input_tokens %||% 0),
    output_tokens = as.numeric(body$usage$output_tokens %||% 0),
    stop_reason = body$stop_reason %||% ""
  )
}

claude_test <- function(api_key) {
  res <- claude_chat(api_key, "claude-haiku-5-5",
                     list(list(role = "user", content = "Reply with the single word OK.")),
                     max_tokens = 5, temperature = 0)
  invisible(nzchar(res$text))
}

# Free call: the models this key can use
claude_list_models <- function(api_key) {
  r <- http_get("https://api.anthropic.com/v1/models?limit=100", headers = claude_headers(api_key))
  if (!r$ok) stop(api_error("Anthropic", r), call. = FALSE)
  vapply(r$body$data %||% list(), function(m) m$id %||% "", character(1))
}

# ---- shot planning ---------------------------------------------------

SHOT_PLAN_SYSTEM <- paste(
  "You are a director and storyboard artist for short AI-generated films.",
  "Reply with ONLY a JSON object, no prose and no code fences, in this shape:",
  '{"title": "...", "character": "one paragraph describing the main character\'s fixed look:',
  'face, hair, build, costume, colours", "shots": [{"shot": 1, "duration": 5,',
  '"camera": "...", "action": "...", "prompt": "..."}]}.',
  "Each prompt must stand alone for a video model: describe the character's look again,",
  "the setting, the action, the camera move, lens and lighting, in 40-80 words.",
  "Keep wardrobe, lighting and colour palette consistent across shots.",
  "Durations are whole seconds and must add up to the requested total."
)

shot_plan_request <- function(idea, total_seconds, n_shots, style, min_dur, max_dur) {
  sprintf(paste(
    "Story idea: %s\nVisual style: %s\nTotal length: %d seconds across %d shots.",
    "Each shot lasts between %d and %d seconds."),
    idea, if (nzchar(style)) style else "cinematic, consistent colour grade",
    as.integer(total_seconds), as.integer(n_shots), as.integer(min_dur), as.integer(max_dur))
}

# Pure function: turn Claude's reply into a plan (list(title, character, shots data.frame))
parse_shot_plan <- function(text, min_dur = 1, max_dur = 15) {
  txt <- gsub("^```(json)?|```$", "", trimws(text))
  start <- regexpr("\\{", txt)
  end <- max(gregexpr("\\}", txt)[[1]])
  if (start < 0 || end < start) stop("Claude's reply did not contain a JSON object", call. = FALSE)
  obj <- tryCatch(jsonlite::fromJSON(substr(txt, start, end), simplifyVector = FALSE),
                  error = function(e) stop("Could not read the shot list JSON: ", conditionMessage(e), call. = FALSE))
  shots <- obj$shots %||% list()
  if (length(shots) == 0) stop("The shot list was empty", call. = FALSE)
  getc <- function(s, f) { v <- s[[f]]; if (is.null(v)) "" else as.character(v)[1] }
  df <- data.frame(
    n = seq_along(shots),
    duration = vapply(shots, function(s) {
      d <- suppressWarnings(as.numeric(s$duration %||% NA))
      if (is.na(d)) d <- min_dur
      max(min_dur, min(max_dur, round(d)))
    }, numeric(1)),
    camera = vapply(shots, getc, character(1), f = "camera"),
    action = vapply(shots, getc, character(1), f = "action"),
    prompt = vapply(shots, getc, character(1), f = "prompt"),
    stringsAsFactors = FALSE
  )
  list(title = as.character(obj$title %||% "Untitled"),
       character = as.character(obj$character %||% ""), shots = df)
}
