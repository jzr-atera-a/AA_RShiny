# R/providers.R
# ------------------------------------------------------------------
# Provider catalogue, default endpoints, price assumptions and cost estimates.
# Prices are ASSUMPTIONS for budgeting, not billing data. Edit them in Settings.
# Endpoint IDs were checked against provider docs in December 2026; they change,
# so every one of them can be edited in Settings without touching code.
# ------------------------------------------------------------------

`%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x

KEY_ENV_VARS <- c(
  anthropic  = "ANTHROPIC_API_KEY",
  openai     = "OPENAI_API_KEY",
  gemini     = "GEMINI_API_KEY",
  fal        = "FAL_KEY",
  elevenlabs = "ELEVENLABS_API_KEY"
)

PROVIDER_LABELS <- c(
  anthropic = "Anthropic (Claude)",
  openai    = "OpenAI (images)",
  gemini    = "Google Gemini API (images, Omni Flash video)",
  fal       = "fal.ai (Kling, Wan, upscaling, RIFE)",
  elevenlabs = "ElevenLabs (optional AI voice)"
)

# Fallback model lists. "Refresh model lists" in Settings replaces them with
# what each provider's list-models call returns for your key.
DEFAULT_MODELS <- list(
  claude = c("Claude Sonnet 5.6 \u00B7 balanced" = "claude-sonnet-5-6", "Claude Haiku 5.5 \u00B7 fastest, cheapest" = "claude-haiku-5-5",
             "Claude Opus 5.6 \u00B7 most capable" = "claude-opus-5-6", "Claude Opus 5.5" = "claude-opus-5-5"),
  openai_image = c("gpt-image-2.5-sunburst", "gpt-image-2.5-flare"),
  # Nano Banana family (IDs from Google's image-generation page, Dec 2026)
  gemini_image = c("Nano Banana 2" = "gemini-3.1-flash-image",
                   "Nano Banana Pro" = "gemini-3-pro-image",
                   "Nano Banana 2 Lite" = "gemini-3.1-flash-lite-image",
                   "Nano Banana (legacy 2.5)" = "gemini-2.5-flash-image"),
  # Free-tier text model used as the free planner (Google pricing page lists it free on the free tier)
  gemini_text = c("gemini-3.5-flash", "gemini-3.1-flash-lite"),
  omni_video = c("gemini-omni-1.1-flash")
)

# fal.ai endpoint IDs (editable in Settings)
default_endpoints <- function() list(
  kling_t2v = "fal-ai/kling-video/o3/standard/text-to-video",
  kling_i2v = "fal-ai/kling-video/o3/standard/image-to-video",
  wan_t2v   = "fal-ai/wan/v2.2-a14b/text-to-video",
  wan_i2v   = "fal-ai/wan/v2.2-a14b/image-to-video",
  upscale   = "fal-ai/video-upscaler",
  rife      = "fal-ai/rife/video"
)

# Video engines the app knows how to call
VIDEO_ENGINES <- c(
  "Kling 3.0 (fal.ai)" = "kling",
  "Wan 2.2 open-source (fal.ai)" = "wan",
  "Gemini Omni Flash (Google)" = "omni"
)

# Duration choices per engine, in seconds. Omni picks its own length.
engine_durations <- function(engine) {
  switch(engine,
    kling = as.character(3:15),
    wan   = as.character(1:10),
    omni  = c("Model decides (about 8 s)" = "8")
  )
}

engine_resolutions <- function(engine) {
  switch(engine,
    kling = c("Standard (Kling 3.0)" = "auto"),
    wan   = c("480p", "580p", "720p"),
    omni  = c("360p", "720p", "1080p", "4k")
  )
}

# Draft = cheap look-dev; Final = the keeper render
quality_preset <- function(engine, quality) {
  draft <- identical(quality, "draft")
  switch(engine,
    kling = "auto",
    wan   = if (draft) "480p" else "720p",
    omni  = if (draft) "360p" else "1080p"
  )
}

# Prices, credits and the free-first rules live in R/costs.R.

# --- mappings ----------------------------------------------------------

openai_size <- function(aspect_ratio) {
  sizes <- c("1:1" = "1024x1024", "4:3" = "1536x1024", "3:4" = "1024x1536",
             "16:9" = "1536x1024", "9:16" = "1024x1536")
  if (aspect_ratio %in% names(sizes)) unname(sizes[[aspect_ratio]]) else "1024x1024"
}

style_prompt <- function(text, style) {
  switch(style,
    art   = paste0("Create an artistic illustration of: ", text,
                   ". Style: digital art, vibrant colours, dynamic composition."),
    photo = paste0("Create a photorealistic photograph of: ", text,
                   ". Style: natural lighting, sharp focus, cinematic composition."),
    text
  )
}

mime_ext <- function(mime) {
  mime <- tolower(mime %||% "")
  if (grepl("jpeg|jpg", mime)) "jpg"
  else if (grepl("webp", mime)) "webp"
  else if (grepl("mp4|video", mime)) "mp4"
  else "png"
}

ext_mime <- function(path) {
  ext <- tolower(tools::file_ext(path))
  switch(ext, jpg = , jpeg = "image/jpeg", webp = "image/webp", png = "image/png",
         mp4 = "video/mp4", mov = "video/quicktime", mp3 = "audio/mpeg", wav = "audio/wav",
         "application/octet-stream")
}

# Timestamped path in the outputs folder (out_dir passed so background workers can use it)
new_output_path <- function(prefix, ext, out_dir = OUT_DIR) {
  stamp <- paste0(format(Sys.time(), "%Y%m%d_%H%M%S"), "_", sprintf("%03d", sample.int(999, 1)))
  file.path(out_dir, sprintf("%s_%s.%s", prefix, stamp, ext))
}
