# R/costs.R
# ------------------------------------------------------------------
# One place for every price, the provider's own billing unit ("credits"), and what is free.
#
#   default_prices()   editable USD rates (Settings > Prices). Sources and dates are in COST_SOURCES.
#   quote_*()          cost of one request: list(usd, credits, unit, free, note)
#   fmt_quote()        one line for the UI, e.g. "about $0.067 | 1,117 image tokens"
#   cost_catalog()     the full table shown in the Costs tab
#   request_paid()     runs free actions at once; asks before paid ones (Settings > ask above $)
#
# All figures are estimates for budgeting. The provider's bill is the truth.
# ------------------------------------------------------------------

default_prices <- function() list(
  # Anthropic, USD per 1M tokens (platform.claude.com pricing page, Dec 2026)
  claude_sonnet_in = 2,   claude_sonnet_out = 10,
  claude_haiku_in  = 0.10, claude_haiku_out = 0.50,    # prompts up to 100k tokens
  claude_haiku_long_in = 0.50, claude_haiku_long_out = 2.50,  # prompts over 100k tokens
  claude_opus_in   = 4,   claude_opus_out = 20,
  claude_fable_in  = 8,   claude_fable_out = 40,
  # OpenAI images (assumption: depends on size and quality)
  openai_image = 0.04,
  # Google Nano Banana, USD per output image (ai.google.dev pricing, Dec 2026; no free tier)
  nb2_512 = 0.045, nb2_1k = 0.067, nb2_2k = 0.101, nb2_4k = 0.151,
  nbpro_1k = 0.134, nbpro_2k = 0.134, nbpro_4k = 0.24,
  nblite_image = 0.045,        # assumption: Lite not priced on the page read
  nblegacy_image = 0.039,      # assumption: legacy 2.5 Flash Image
  nb_image_tokens_per_usd = 1e6 / 60,    # Nano Banana 2 output: $60 per 1M image tokens
  # Google video (assumption: Omni Flash price not on the pricing page read)
  omni_per_sec = 0.10,
  # fal.ai, USD (fal bills in dollars)
  kling_per_sec = 0.084, kling_audio_per_sec = 0.112,
  wan_480_per_sec = 0.04, wan_580_per_sec = 0.06, wan_720_per_sec = 0.08,
  upscale_per_mpx = 0.0008,
  rife_per_clip = 0.05,        # assumption: RIFE bills per compute second
  # ElevenLabs, USD per 1,000 characters (third-party summaries of the API page, 2026)
  eleven_flash_per_1k = 0.05, eleven_multi_per_1k = 0.10
)

COST_SOURCES <- c(
  anthropic = "platform.claude.com/docs/en/about-claude/pricing (Dec 2026)",
  gemini = "ai.google.dev/gemini-api/docs/pricing (Dec 2026)",
  fal = "fal.ai model pages (Dec 2026)",
  elevenlabs = "elevenlabs.io/pricing/api and third-party summaries (2026)",
  local = "Runs on your computer"
)

# ---- Claude ------------------------------------------------------------

claude_family <- function(model) {
  m <- tolower(model %||% "")
  if (grepl("haiku", m)) "haiku" else if (grepl("opus", m)) "opus" else if (grepl("fable|mythos", m)) "fable" else "sonnet"
}

claude_rates <- function(model, prices, in_tokens = 0) {
  f <- claude_family(model)
  if (f == "haiku" && in_tokens > 1e5) return(c(prices$claude_haiku_long_in, prices$claude_haiku_long_out))
  c(prices[[paste0("claude_", f, "_in")]], prices[[paste0("claude_", f, "_out")]])
}

est_claude_cost <- function(in_tokens, out_tokens, prices, model = "claude-sonnet-5-6") {
  r <- claude_rates(model, prices, in_tokens)
  (in_tokens * r[1] + out_tokens * r[2]) / 1e6
}

quote_claude <- function(model, in_tokens, max_out, prices) {
  list(usd = est_claude_cost(in_tokens, max_out, prices, model),
       credits = in_tokens + max_out, unit = "tokens (at most)", free = FALSE,
       note = sprintf("%s: %s in, up to %s out", model, format(in_tokens, big.mark = ","), format(max_out, big.mark = ",")))
}

# ---- images --------------------------------------------------------------

nb_family <- function(model) {
  m <- tolower(model %||% "")
  if (grepl("pro-image", m)) "pro" else if (grepl("lite", m)) "lite"
  else if (grepl("2\\.5-flash-image", m)) "legacy" else "nb2"
}

image_sizes_for <- function(model) {
  switch(nb_family(model), nb2 = c("512", "1K", "2K", "4K"), pro = c("1K", "2K", "4K"), c("1K"))
}

max_refs_for <- function(model) {
  switch(nb_family(model), nb2 = 14L, pro = 14L, lite = 14L, legacy = 3L)
}

est_image_cost <- function(provider, prices, model = "gemini-3.1-flash-image", size = "1K") {
  if (identical(provider, "openai")) return(prices$openai_image)
  switch(nb_family(model),
    nb2 = switch(size, "512" = prices$nb2_512, "2K" = prices$nb2_2k, "4K" = prices$nb2_4k, prices$nb2_1k),
    pro = switch(size, "4K" = prices$nbpro_4k, "2K" = prices$nbpro_2k, prices$nbpro_1k),
    lite = prices$nblite_image,
    legacy = prices$nblegacy_image)
}

quote_image <- function(provider, prices, model = "", size = "1K", n = 1) {
  usd <- est_image_cost(provider, prices, model, size) * n
  if (identical(provider, "gemini") && nb_family(model) == "nb2") {
    list(usd = usd, credits = round(usd * prices$nb_image_tokens_per_usd), unit = "image output tokens",
         free = FALSE, note = sprintf("%d image(s) at %s, no free tier", n, size))
  } else {
    list(usd = usd, credits = n, unit = "image(s)", free = FALSE, note = sprintf("%s %s", provider, size))
  }
}

# ---- video and finishing -----------------------------------------------

est_video_cost <- function(engine, seconds, prices, resolution = "720p", audio = FALSE) {
  seconds <- as.numeric(seconds)
  rate <- switch(engine,
    kling = if (isTRUE(audio)) prices$kling_audio_per_sec else prices$kling_per_sec,
    wan   = switch(resolution, "480p" = prices$wan_480_per_sec, "580p" = prices$wan_580_per_sec, prices$wan_720_per_sec),
    omni  = prices$omni_per_sec,
    0)
  seconds * rate
}

quote_video <- function(engine, seconds, prices, resolution = "720p", audio = FALSE) {
  usd <- est_video_cost(engine, seconds, prices, resolution, audio)
  unit <- switch(engine, omni = "seconds of Omni video", wan = "video seconds (Wan bills at 16 fps)", "seconds of Kling video")
  list(usd = usd, credits = as.numeric(seconds), unit = unit, free = FALSE,
       note = if (engine == "omni") "Omni price is an assumption" else "fal.ai bills in US dollars")
}

est_upscale_cost <- function(width, height, seconds, fps, scale, prices) {
  (width * scale) * (height * scale) / 1e6 * seconds * fps * prices$upscale_per_mpx
}

quote_upscale <- function(width, height, seconds, fps, scale, prices) {
  mpx <- (width * scale) * (height * scale) / 1e6 * seconds * fps
  list(usd = mpx * prices$upscale_per_mpx, credits = round(mpx), unit = "output megapixels",
       free = FALSE, note = "fal.ai Real-ESRGAN")
}

# ---- voice ---------------------------------------------------------------

quote_tts <- function(engine, text, prices) {
  n <- nchar(text %||% "")
  if (!identical(engine, "elevenlabs_flash") && !identical(engine, "elevenlabs_multi")) {
    return(list(usd = 0, credits = 0, unit = "", free = TRUE, note = "Built-in voice on this computer"))
  }
  flash <- identical(engine, "elevenlabs_flash")
  list(usd = n / 1000 * (if (flash) prices$eleven_flash_per_1k else prices$eleven_multi_per_1k),
       credits = n * (if (flash) 0.5 else 1), unit = "ElevenLabs credits",
       free = FALSE, note = sprintf("%s characters (the free plan includes 10,000 credits a month)", format(n, big.mark = ",")))
}

quote_free <- function(note = "Runs on this computer") list(usd = 0, credits = 0, unit = "", free = TRUE, note = note)

quote_gemini_text <- function() list(usd = 0, credits = 0, unit = "", free = TRUE,
  note = "Free on a free-tier Gemini key (rate-limited). A key with billing turned on is charged at paid rates.")

quote_claude_code <- function(auth, max_budget) {
  if (identical(auth, "subscription")) {
    list(usd = 0, credits = 0, unit = "", free = TRUE,
         note = "Uses your Claude plan's usage limits, no per-call charge")
  } else {
    list(usd = max_budget, credits = 0, unit = "", free = FALSE,
         note = sprintf("Billed to your API key; capped at $%.2f for this run", max_budget))
  }
}

quote_sum <- function(qs) {
  if (length(qs) == 0) return(quote_free("Nothing to do"))
  list(usd = sum(vapply(qs, function(q) q$usd, 0)),
       credits = sum(vapply(qs, function(q) q$credits, 0)),
       unit = qs[[1]]$unit, free = all(vapply(qs, function(q) isTRUE(q$free), TRUE)),
       note = sprintf("%d request(s)", length(qs)))
}

fmt_quote <- function(q) {
  if (isTRUE(q$free)) return(paste("Free:", q$note))
  cr <- if (q$credits > 0 && nzchar(q$unit)) sprintf(" | %s %s", format(round(q$credits, 1), big.mark = ","), q$unit) else ""
  sprintf("Paid: about $%.3f%s. %s", q$usd, cr, q$note)
}

# ---- catalogue (Costs tab) ---------------------------------------------

cost_catalog <- function(p) {
  row <- function(service, provider, unit, price, credits, free_alt, note)
    data.frame(Service = service, Provider = provider, `Billed per` = unit, `Price (USD)` = price,
               `Provider units` = credits, `Free alternative` = free_alt, Notes = note,
               check.names = FALSE, stringsAsFactors = FALSE)
  rbind(
    row("Shot planning / chat", "Anthropic Claude Sonnet 5.6", "1M tokens in / out", sprintf("%.2f / %.2f", p$claude_sonnet_in, p$claude_sonnet_out), "tokens", "Gemini 3.5 Flash free tier", "A 12-shot plan is about 5k tokens: under $0.05"),
    row("Shot planning / chat", "Anthropic Claude Haiku 5.5", "1M tokens in / out", sprintf("%.2f / %.2f", p$claude_haiku_in, p$claude_haiku_out), "tokens", "Gemini 3.5 Flash free tier", "Higher rate above 100k-token prompts"),
    row("Shot planning / chat", "Anthropic Claude Opus 5.6", "1M tokens in / out", sprintf("%.2f / %.2f", p$claude_opus_in, p$claude_opus_out), "tokens", "Gemini 3.5 Flash free tier", ""),
    row("Shot planning", "Google Gemini 3.5 Flash", "request", "0 (free tier)", "rate-limited requests", "is free", "Charged if your key has billing turned on"),
    row("Image", "Nano Banana 2", "image", sprintf("%.3f / %.3f / %.3f / %.3f", p$nb2_512, p$nb2_1k, p$nb2_2k, p$nb2_4k), "image tokens ($60 per 1M)", "none (no free tier)", "Prices for 512 / 1K / 2K / 4K"),
    row("Image", "Nano Banana Pro", "image", sprintf("%.3f / %.3f", p$nbpro_1k, p$nbpro_4k), "image", "none", "Prices for 1K-2K / 4K"),
    row("Image", "OpenAI gpt-image", "image", sprintf("%.3f", p$openai_image), "image", "none", "Assumption; depends on size and quality"),
    row("Video", "Kling 3.0 on fal.ai", "second", sprintf("%.3f (sound %.3f)", p$kling_per_sec, p$kling_audio_per_sec), "USD", "none", "A 5 s shot is about $0.42"),
    row("Video", "Wan 2.2 on fal.ai (open-source)", "second", sprintf("%.2f / %.2f / %.2f", p$wan_480_per_sec, p$wan_580_per_sec, p$wan_720_per_sec), "USD", "run Wan on your own GPU", "Prices for 480p / 580p / 720p"),
    row("Video", "Gemini Omni Flash", "second", sprintf("%.2f", p$omni_per_sec), "seconds", "none", "Assumption; check Google's pricing page"),
    row("Upscale", "Real-ESRGAN on fal.ai", "output megapixel", sprintf("%.4f", p$upscale_per_mpx), "megapixels", "ffmpeg lanczos (free)", "60 s at 1080p to 4K is about $9.55"),
    row("Frame interpolation", "RIFE on fal.ai", "clip", sprintf("%.2f", p$rife_per_clip), "compute seconds", "ffmpeg minterpolate (free, slow)", "Assumption"),
    row("Voiceover", "ElevenLabs Flash", "1,000 characters", sprintf("%.2f", p$eleven_flash_per_1k), "0.5 credit per character", "Windows built-in voice (free)", "Free plan: 10,000 credits a month"),
    row("Voiceover", "ElevenLabs Multilingual", "1,000 characters", sprintf("%.2f", p$eleven_multi_per_1k), "1 credit per character", "Windows built-in voice (free)", ""),
    row("Captions", "faster-whisper (local)", "-", "0", "-", "is free", "Runs on your CPU; needs Python"),
    row("Assembly, local finishing", "ffmpeg (local)", "-", "0", "-", "is free", "CPU time only"),
    row("Shorts Studio skills", "Claude Code + Remotion (local)", "run", "0 on a Claude plan", "plan usage", "is free to render", "With an API key the run is billed; the app caps it"),
    row("ElevenLabs inside Shorts Studio", "ElevenLabs", "1,000 characters", sprintf("%.2f", p$eleven_flash_per_1k), "credits", "skill's own free voice options", "Only if you set ELEVENLABS_API_KEY")
  )
}

# ---- ask before paying ----------------------------------------------------

# Runs `run()` now if the quote is free or under the threshold; otherwise opens the
# confirmation dialog (handled in app.R) and runs it when the user presses "Run it".
request_paid <- function(st, quote, label, run) {
  over <- isolate(st$confirm_over) %||% 0
  if (isTRUE(quote$free) || quote$usd <= over) return(invisible(run()))
  pend <- isolate(st$pend_env)
  pend$fn <- run
  st$confirm <- list(label = label, quote = quote, seq = (isolate(st$confirm$seq) %||% 0) + 1)
  invisible(NULL)
}
