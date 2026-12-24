# ============================================================================================================
# Communications quality layer (WP11): LinkedIn posts and customised messages get the same control as diagrams.
#   - hub_attach_blocks(): pictures and PDFs are SENT to Claude (vision), not just named.
#   - hub_post_prompt() / hub_post_parse(): three variants, each scored, with alt text for every picture.
#   - hub_post_checks(): the pre-publish gate (limits, hook, hashtags, plain text, British spelling, links,
#     claims that need approval, alt text, near-duplicates of the last 90 days).
#   - hub_post_log(): what was posted, kept for the duplicate check (and BigQuery when connected).
# ============================================================================================================
HUB_CHANNELS <- list(
  linkedin_post = list(label = "LinkedIn post", max = 3000, target = 1300, hook = 210),
  linkedin_connection = list(label = "LinkedIn connection note", max = 300, target = 280, hook = 0),
  linkedin_message = list(label = "LinkedIn message", max = 8000, target = 1200, hook = 0),
  email = list(label = "Email", max = 20000, target = 1800, hook = 0, subject = 78),
  slack = list(label = "Slack message", max = 4000, target = 1200, hook = 0),
  sms = list(label = "Text message", max = 459, target = 300, hook = 0),
  whatsapp = list(label = "WhatsApp message", max = 4096, target = 700, hook = 0))
hub_brand_voice <- function() {
  f <- file.path(content_root(), "_hub_data", "brand_voice.txt")
  if (file.exists(f)) return(paste(readLines(f, warn = FALSE), collapse = "\n"))
  paste("Atera Analytics Ltd is a UK data, analytics and AI consultancy. Voice: clear, practical, evidence-led and warm; no hype;",
        "plain British English; short sentences; one idea per paragraph; we show results with numbers; we never promise investment returns.")
}
hub_attach_blocks <- function(paths, names = basename(paths), max_images = 6) {
  out <- list(); notes <- character(0); n_img <- 0
  for (i in seq_along(paths)) {
    e <- tolower(tools::file_ext(names[i])); p <- paths[i]
    if (e %in% c("png", "jpg", "jpeg", "gif", "webp") && n_img < max_images) {
      b64 <- tryCatch({ im <- magick::image_read(p); g <- magick::image_info(im)
        if (max(g$width, g$height) > 1568) im <- magick::image_scale(im, "1568x1568>")
        openssl::base64_encode(magick::image_write(im, format = "png")) }, error = function(e) NULL)
      if (!is.null(b64)) { out[[length(out) + 1]] <- list(type = "image", source = list(type = "base64", media_type = "image/png", data = b64)); n_img <- n_img + 1
        notes <- c(notes, sprintf("Picture %d: %s", n_img, names[i])) }
    } else if (e == "pdf" && file.exists(p) && file.size(p) < 30e6) {
      out[[length(out) + 1]] <- list(type = "document", source = list(type = "base64", media_type = "application/pdf", data = openssl::base64_encode(readBin(p, "raw", file.size(p)))))
      notes <- c(notes, sprintf("Document: %s", names[i]))
    } else notes <- c(notes, sprintf("%s (not readable by Claude; described by its name only)", names[i]))
  }
  list(blocks = out, notes = notes, n_images = n_img)
}
hub_post_prompt <- function(page, topic, tone, notes, n_images, voice = hub_brand_voice(), channel = "linkedin_post", n = 3) {
  ch <- HUB_CHANNELS[[channel]]
  paste0("Write ", n, " alternative ", ch$label, "s for the company page \"", page, "\".\n\nBRAND VOICE:\n", voice, "\n\nTOPIC / NOTES: ", topic, "\nTONE: ", tone,
         "\nAUDIENCE: business decision makers and clients.\n",
         if (length(notes)) paste0("ATTACHED MATERIAL (you can see it above; use what it actually shows):\n- ", paste(notes, collapse = "\n- "), "\n") else "",
         "\nEach variant must have: a hook first line under ", ch$hook, " characters (it shows before \"see more\"); a body with at least one concrete fact or figure; ",
         "proof (a result, an example or a source); one clear call to action; 3-5 relevant hashtags at the end. Under ", ch$target, " characters in total. ",
         "Plain text only: no markdown, no asterisks, no bullet symbols other than line breaks. British English spelling. ",
         "Never promise returns, guarantees or results; never name a client.\n\n",
         "Return ONLY JSON, no code fences: {\"variants\":[{\"angle\":\"<2-4 words>\",\"text\":\"<the full post>\",",
         "\"scores\":{\"hook\":<1-10>,\"clarity\":<1-10>,\"value\":<1-10>,\"proof\":<1-10>,\"cta\":<1-10>},\"facts\":[\"<each factual claim made>\"]",
         if (n_images) paste0(",\"alt_text\":[", paste(rep("\"<alt text, under 120 characters, describing what the picture shows>\"", n_images), collapse = ","), "]") else "",
         "}]}")
}
hub_post_parse <- function(txt) {
  j <- sub("^[^{]*", "", sub("[^}]*$", "", gsub("```(json)?", "", txt)))
  x <- tryCatch(jsonlite::fromJSON(j, simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(x$variants)) return(list())
  lapply(x$variants, function(v) { sc <- unlist(v$scores %||% list()); v$overall <- if (length(sc)) round(mean(as.numeric(sc)), 1) else NA
    v$text <- gsub("\\*\\*?([^*]+)\\*\\*?", "\\1", trimws(as.character(v$text %||% ""))); v })
}
HUB_US_UK <- c(color = "colour", colors = "colours", organize = "organise", organized = "organised", organization = "organisation", organizations = "organisations",
               analyze = "analyse", analyzed = "analysed", analyzing = "analysing", center = "centre", behavior = "behaviour", favorite = "favourite",
               optimize = "optimise", optimized = "optimised", optimization = "optimisation", recognize = "recognise", realize = "realise", license = "licence",
               catalog = "catalogue", modeling = "modelling", labeled = "labelled", traveling = "travelling", defense = "defence", program = "programme")
HUB_APPROVAL_WORDS <- c("guarantee", "guaranteed", "risk-free", "risk free", "no risk", "returns of", "double your", "get rich", "100% accurate", "best in the world", "cure")
hub_post_checks <- function(text, channel = "linkedin_post", n_images = 0, alt = character(0), history = hub_post_history(), link_check = TRUE, subject = NULL) {
  ch <- HUB_CHANNELS[[channel]]; t <- trimws(text %||% ""); R <- list()
  add <- function(level, what, detail = "") R[[length(R) + 1]] <<- list(level = level, what = what, detail = detail)
  n <- nchar(t)
  if (!n) add("block", "The text is empty.")
  if (n > ch$max) add("block", sprintf("%d characters: over the %s limit of %s.", n, ch$label, format(ch$max, big.mark = ",")))
  else if (n > ch$target) add("warn", sprintf("%d characters: above the %s target of %s.", n, ch$label, format(ch$target, big.mark = ",")))
  else add("ok", sprintf("%d characters (target %s, limit %s).", n, format(ch$target, big.mark = ","), format(ch$max, big.mark = ",")))
  if (ch$hook > 0) { first <- strsplit(t, "\n")[[1]][1] %||% ""; if (nchar(first) > ch$hook) add("warn", sprintf("The first line is %d characters; only about %d show before \"see more\".", nchar(first), ch$hook)) else add("ok", "The hook fits before \"see more\".") }
  if (!is.null(ch$subject) && !is.null(subject) && nchar(subject) > ch$subject) add("warn", sprintf("Subject is %d characters (keep under %d).", nchar(subject), ch$subject))
  if (channel == "linkedin_post") { h <- regmatches(t, gregexpr("(^|\\s)#[A-Za-z][A-Za-z0-9_]*", t))[[1]]
    if (length(h) < 3 || length(h) > 5) add("warn", sprintf("%d hashtags (use 3-5).", length(h))) else add("ok", sprintf("%d hashtags.", length(h))) }
  if (grepl("\\*\\*|__|^#{1,6}\\s|\\[[^]]+\\]\\(http", t, perl = TRUE)) add("block", "Markdown found (** , __, # headings or [text](link)): LinkedIn shows it as raw symbols.")
  w <- tolower(unlist(strsplit(gsub("[^A-Za-z' -]", " ", t), "\\s+"))); us <- intersect(w, names(HUB_US_UK))
  if (length(us)) add("warn", "American spelling: ", paste(sprintf("%s -> %s", us, HUB_US_UK[us]), collapse = ", ")) else add("ok", "British spelling.")
  ap <- HUB_APPROVAL_WORDS[vapply(HUB_APPROVAL_WORDS, function(k) grepl(k, tolower(t), fixed = TRUE), TRUE)]
  if (length(ap)) add("block", "Claims that need approval before posting: ", paste(ap, collapse = ", "))
  urls <- unique(regmatches(t, gregexpr("https?://[^\\s)]+", t, perl = TRUE))[[1]]); urls <- sub("[.,;:!?]+$", "", urls)
  if (link_check && length(urls)) for (u in urls) { st <- tryCatch(httr::status_code(httr::GET(u, httr::timeout(8), httr::user_agent("Mozilla/5.0 AteraHub link check"))), error = function(e) NA)
    if (is.na(st) || st >= 400) add("block", sprintf("Link does not open (%s): %s", if (is.na(st)) "no answer" else paste("HTTP", st), u)) else add("ok", sprintf("Link opens: %s", u)) }
  if (n_images) { a <- trimws(alt[seq_len(n_images)]); a[is.na(a)] <- ""
    if (any(!nzchar(a) | grepl("\\.(png|jpe?g|gif)$", a, ignore.case = TRUE))) add("block", "Every picture needs real alt text (not empty, not a file name).") else add("ok", "Alt text on every picture.") }
  sim <- hub_post_similarity(t, history); if (!is.null(sim) && sim$score >= 0.6) add("block", sprintf("Near-copy (%.0f%% the same) of a post from %s.", sim$score * 100, sim$date))
  else add("ok", "Not a copy of a post from the last 90 days.")
  R
}
hub_post_ok <- function(R) !any(vapply(R, function(r) r$level == "block", TRUE))
hub_post_checks_ui <- function(R) {
  ic <- c(ok = "circle-check", warn = "triangle-exclamation", block = "circle-xmark"); col <- c(ok = HUB_HINT[["accent_green"]], warn = HUB_HINT[["accent_orange"]], block = HUB_HINT[["accent_red"]])
  htmltools::div(style = sprintf("background:%s;border:1px solid %s;border-radius:8px;padding:8px 10px;margin-top:8px", HUB_PANEL, HUB_LINE),
    htmltools::tags$b(if (hub_post_ok(R)) "Pre-publish checks: ready" else "Pre-publish checks: fix the red items before publishing"),
    lapply(R, function(r) htmltools::div(style = "font-size:12.5px;margin:3px 0", shiny::icon(ic[[r$level]], style = sprintf("color:%s", col[[r$level]])), " ", r$what, r$detail)))
}
hub_shingles <- function(t, k = 4) { w <- tolower(unlist(strsplit(gsub("[^A-Za-z0-9 ]", " ", t), "\\s+"))); w <- w[nzchar(w)]; if (length(w) < k) return(paste(w, collapse = " ")); vapply(seq_len(length(w) - k + 1), function(i) paste(w[i:(i + k - 1)], collapse = " "), "") }
hub_post_similarity <- function(t, history) {
  if (!length(history)) return(NULL); a <- unique(hub_shingles(t)); best <- NULL
  for (h in history) { b <- unique(hub_shingles(h$text)); s <- length(intersect(a, b)) / max(1, length(union(a, b))); if (is.null(best) || s > best$score) best <- list(score = s, date = h$date) }
  best
}
hub_post_log_file <- function() file.path(content_root(), "_hub_data", "posts_log.json")
hub_post_history <- function(days = 90) {
  f <- hub_post_log_file(); if (!file.exists(f)) return(list())
  x <- tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list())
  Filter(function(h) tryCatch(as.Date(h$date) >= Sys.Date() - days, error = function(e) FALSE), x)
}
hub_post_log <- function(channel, text, url = "", alt = character(0), checks = list()) {
  f <- hub_post_log_file(); dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  x <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
  x[[length(x) + 1]] <- list(date = format(Sys.Date()), time = format(Sys.time(), "%H:%M"), channel = channel, text = text, url = url, alt = as.list(alt),
                             warnings = as.list(vapply(Filter(function(r) r$level == "warn", checks), function(r) paste0(r$what, r$detail), "")))
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE), f); invisible(TRUE)
}

# Send Email: checks shown in a preview dialog before anything leaves (WP11).
hub_email_checks <- function(to, cc = character(0), subject = "", body = "", n_attachments = 0, link_check = TRUE) {
  R <- list(); add <- function(level, what) R[[length(R) + 1]] <<- list(level = level, what = what, detail = "")
  all <- unique(c(to, cc)); bad <- all[!grepl("^[^@\\s<>]+@[^@\\s<>]+\\.[A-Za-z]{2,}$", all, perl = TRUE)]
  if (length(bad)) add("block", paste("Not valid e-mail address(es):", paste(bad, collapse = ", ")))
  if (length(all) > 50) add("block", sprintf("%d recipients: send to a list or in smaller batches.", length(all)))
  else if (length(all) > 10) add("warn", sprintf("%d recipients can see each other's addresses.", length(all))) else add("ok", sprintf("%d recipient(s).", length(all)))
  if (nchar(subject) > 78) add("warn", sprintf("Subject is %d characters (keep under 78).", nchar(subject)))
  if (!nzchar(trimws(subject))) add("block", "The subject is empty.")
  if (n_attachments == 0 && grepl("\\b(attached|attachment|enclosed|see the file|find the file)", tolower(body))) add("block", "The message mentions an attachment, but nothing is attached.")
  else if (n_attachments > 0) add("ok", sprintf("%d attachment(s).", n_attachments))
  if (grepl("\\[(name|company|date|x|xx|insert[^]]*)\\]|\\{\\{|<name>|lorem ipsum", tolower(paste(subject, body)))) add("block", "Placeholder text left in the message (e.g. [Name], {{...}}).")
  inner <- hub_post_checks(body, "email", link_check = link_check, history = list(), subject = subject)
  inner <- Filter(function(r) !grepl("characters|hook|hashtags", r$what), inner)
  c(R, inner)
}
