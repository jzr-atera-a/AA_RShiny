# R/state.R - the shared state of one browser session, and the readiness summary used by the
# header, the sidebar and the Studio overview.

new_state <- function() {
  shiny::reactiveValues(
    keys = list(anthropic = "", openai = "", gemini = "", fal = "", elevenlabs = ""),
    prices = default_prices(), budget = 5, ledger = ledger_empty(),
    models = DEFAULT_MODELS, endpoints = default_endpoints(), ffmpeg = "", max_jobs = 3, jobs = list(),
    handoff = "", shots = shots_empty(), story = list(), character_ref = "",
    last_image = "", last_image_info = "", image_versions = character(), start_frame = "",
    last_video = "", last_video_remote = "", last_cut = "", last_finished = "", last_finished_remote = "",
    short_voice = "", last_short = "", ss_installed = 0, ss_last = NULL,
    project_loaded = 0,
    confirm_over = 0,        # ask before any paid request above this many dollars
    free_first = TRUE,       # pre-select free options where one exists
    confirm = NULL, pend_env = new.env())
}

# What is connected: keys present and local tools found. Returns a named list of TRUE/FALSE.
readiness <- function(st) {
  k <- st$keys
  ff <- ffmpeg_bin(st$ffmpeg)
  list(anthropic = nzchar(k$anthropic %||% ""), gemini = nzchar(k$gemini %||% ""), fal = nzchar(k$fal %||% ""),
       openai = nzchar(k$openai %||% ""), elevenlabs = nzchar(k$elevenlabs %||% ""),
       ffmpeg = nzchar(ff), voice = local_tts_available())
}

active_jobs <- function(jobs) sum(vapply(jobs, function(x) x$status %in% ACTIVE_STATES, logical(1)))
