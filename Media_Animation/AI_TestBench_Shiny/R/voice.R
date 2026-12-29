# R/voice.R - voiceover
#   Free: the computer's built-in voice (Windows System.Speech; macOS `say`; Linux espeak-ng)
#   Paid, optional: ElevenLabs (Flash = 0.5 credit per character, Multilingual = 1 credit)

ELEVEN_MODELS <- c(elevenlabs_flash = "eleven_flash_v2_5", elevenlabs_multi = "eleven_multilingual_v2")
ELEVEN_BASE <- "https://api.elevenlabs.io"
ELEVEN_DEFAULT_VOICE <- "21m00Tcm4TlvDq8ikWAM"   # a long-standing premade voice; change it in the Shorts tab

is_windows <- function() .Platform$OS.type == "windows"

ps_quote <- function(x) paste0("'", gsub("'", "''", x), "'")

local_voices <- function() {
  if (is_windows()) {
    out <- suppressWarnings(system2("powershell", c("-NoProfile", "-NonInteractive", "-Command",
      shQuote("Add-Type -AssemblyName System.Speech; (New-Object System.Speech.Synthesis.SpeechSynthesizer).GetInstalledVoices() | ForEach-Object { $_.VoiceInfo.Name }")),
      stdout = TRUE, stderr = FALSE))
    return(trimws(out[nzchar(trimws(out))]))
  }
  if (nzchar(Sys.which("say"))) return(c("Samantha", "Alex", "Daniel"))
  if (nzchar(Sys.which("espeak-ng"))) return(c("en-us", "en-gb", "en"))
  character()
}

local_tts_available <- function() is_windows() || nzchar(Sys.which("say")) || nzchar(Sys.which("espeak-ng")) || nzchar(Sys.which("espeak"))

# rate: -5 (slow) .. 5 (fast), 0 = normal. Writes a WAV and returns its path.
tts_local <- function(text, path, voice = "", rate = 0, ffmpeg = "") {
  txt <- tempfile(fileext = ".txt")
  writeLines(enc2utf8(text), txt, useBytes = TRUE)
  if (is_windows()) {
    script <- paste0(
      "Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; ",
      "$s.Rate = ", as.integer(rate), "; ",
      if (nzchar(voice)) paste0("try { $s.SelectVoice(", ps_quote(voice), ") } catch {}; ") else "",
      "$s.SetOutputToWaveFile(", ps_quote(path), "); ",
      "$s.Speak([IO.File]::ReadAllText(", ps_quote(txt), ", [Text.Encoding]::UTF8)); $s.Dispose()")
    st <- system2("powershell", c("-NoProfile", "-NonInteractive", "-Command", shQuote(script)), stdout = FALSE, stderr = FALSE)
  } else if (nzchar(Sys.which("say"))) {
    aiff <- tempfile(fileext = ".aiff")
    st <- system2("say", c(if (nzchar(voice)) c("-v", voice), "-r", 175 + 20 * rate, "-o", aiff, "-f", txt))
    if (st == 0) run_ffmpeg(ffmpeg_bin(ffmpeg), c("-i", aiff, path))
  } else {
    bin <- if (nzchar(Sys.which("espeak-ng"))) "espeak-ng" else "espeak"
    st <- system2(bin, c(if (nzchar(voice)) c("-v", voice), "-s", 165 + 20 * rate, "-w", path, "-f", txt), stdout = FALSE, stderr = FALSE)
  }
  if (!file.exists(path) || file.size(path) < 100) stop("The built-in voice did not produce audio", call. = FALSE)
  path
}

tts_elevenlabs <- function(api_key, text, path, voice_id = ELEVEN_DEFAULT_VOICE, model_id = "eleven_flash_v2_5") {
  url <- sprintf("%s/v1/text-to-speech/%s?output_format=mp3_44100_128", ELEVEN_BASE, voice_id)
  r <- with_retry(function() {
    resp <- httr::POST(url, body = jsonlite::toJSON(list(text = text, model_id = model_id), auto_unbox = TRUE),
                       encode = "raw", httr::content_type_json(), httr::add_headers("xi-api-key" = api_key),
                       httr::timeout(300))
    list(status = httr::status_code(resp), resp = resp)
  }, retry_status = 429, tries = 3)
  if (r$status >= 300) {
    txt <- httr::content(r$resp, as = "text", encoding = "UTF-8")
    body <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
    msg <- body$detail$message %||% body$detail %||% substr(txt, 1, 300)
    stop(sprintf("ElevenLabs returned HTTP %s: %s", r$status, paste(unlist(msg), collapse = " ")), call. = FALSE)
  }
  writeBin(httr::content(r$resp, as = "raw"), path)
  path
}
