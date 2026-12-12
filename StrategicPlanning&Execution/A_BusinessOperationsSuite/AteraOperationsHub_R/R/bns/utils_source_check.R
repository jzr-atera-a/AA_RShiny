# R/utils_source_check.R
# ============================================================
# Where in the source is it? Shared by the Market Matrix, the Book Summary source check and the Infographic Studio.
#   sc_fetch_pages(url)        -> list(pages = character(), pdf = TRUE/FALSE) ; PDFs one string per page (pdftools)
#   sc_locate(claim, pages)    -> list(page, passage, score) : the passage of the page that best matches the claim
#   sc_link(url, passage, page)-> a link that opens the source AT the passage: #page=N for PDFs, a text fragment
#                                 (#:~:text=...) for web pages, so Chrome / Edge scroll to and highlight it
#   sc_highlight(passage, claim) -> HTML with the words of the claim marked
# The quote rule of the Market Matrix (tdm_quote_in_page) is unchanged; this only shows WHERE the match is.
# ============================================================

sc_words <- function(x) { w <- strsplit(tdm_norm_text(x), " ", fixed = TRUE)[[1]]; w[nzchar(w)] }

SC_STOP <- c("the", "a", "an", "and", "or", "of", "to", "in", "on", "for", "is", "are", "was", "were", "be", "by", "with", "as", "at", "that", "this",
             "it", "its", "from", "but", "not", "they", "their", "can", "will", "has", "have", "had", "which", "who", "what", "how", "you", "your", "we", "our")

# pages of a URL: a PDF gives one element per page, a web page one element
sc_fetch_pages <- function(url, timeout_s = 20, max_bytes = 15e6) {
  out <- list(pages = character(), pdf = FALSE, error = "")
  if (!grepl("^https?://", url %||% "")) { out$error <- "not a web address"; return(out) }
  r <- tryCatch(httr::GET(url, httr::timeout(timeout_s), httr::user_agent("Mozilla/5.0 (BooksNetworksStrategySixS source check)")), error = function(e) e)
  if (inherits(r, "error")) { out$error <- conditionMessage(r); return(out) }
  if (httr::status_code(r) >= 400) { out$error <- sprintf("HTTP %d", httr::status_code(r)); return(out) }
  raw <- httr::content(r, as = "raw"); if (length(raw) > max_bytes) raw <- raw[seq_len(max_bytes)]
  ctype <- tolower(httr::headers(r)[["content-type"]] %||% "")
  is_pdf <- grepl("pdf", ctype) || grepl("\\.pdf($|\\?)", tolower(url)) || (length(raw) > 4 && identical(rawToChar(raw[1:5]), "%PDF-"))
  if (is_pdf) {
    out$pdf <- TRUE
    if (!requireNamespace("pdftools", quietly = TRUE)) { out$error <- "PDF: install the pdftools package to read PDFs"; return(out) }
    p <- tryCatch(pdftools::pdf_text(raw), error = function(e) NULL)
    if (is.null(p) || !length(p)) { out$error <- "PDF could not be read (scanned or protected)"; return(out) }
    out$pages <- p; return(out)
  }
  txt <- tryCatch(rawToChar(raw), error = function(e) "")
  Encoding(txt) <- "UTF-8"
  txt <- gsub("(?is)<(script|style|noscript)[^>]*>.*?</\\1>", " ", txt, perl = TRUE)
  txt <- gsub("<[^>]+>", " ", txt)
  txt <- gsub("&nbsp;", " ", gsub("&amp;", "&", gsub("&quot;", "\"", gsub("&#39;|&rsquo;|&lsquo;", "'", txt))))
  out$pages <- gsub("\\s+", " ", txt)
  out
}

# best passage (about 60 words) for a claim; score = share of the claim's content words found in it
sc_locate <- function(claim, pages, window = 60) {
  cw <- unique(setdiff(sc_words(claim), SC_STOP)); cw <- cw[nchar(cw) > 2]
  best <- list(page = NA_integer_, passage = "", score = 0)
  if (!length(cw) || !length(pages)) return(best)
  for (pi in seq_along(pages)) {
    tok <- strsplit(gsub("\\s+", " ", pages[[pi]]), " ", fixed = TRUE)[[1]]; tok <- tok[nzchar(tok)]
    if (!length(tok)) next
    nt <- vapply(tok, function(t) tdm_norm_text(t), "", USE.NAMES = FALSE)
    hit <- as.integer(nt %in% cw)
    if (!any(hit)) next
    w <- min(window, length(tok)); cs <- c(0, cumsum(hit)); sums <- cs[(w + 1):(length(tok) + 1)] - cs[1:(length(tok) - w + 1)]
    st <- which.max(sums)
    seg <- st:(st + w - 1); found <- unique(nt[seg][nt[seg] %in% cw]); sc <- length(found) / length(cw)
    if (sc > best$score) best <- list(page = pi, passage = paste(tok[seg], collapse = " "), score = sc)
  }
  best
}

sc_label <- function(score) if (is.na(score) || score <= 0) "not found" else if (score >= 0.7) "found" else if (score >= 0.4) "partly" else "weak"

# link that opens the source at the passage
sc_link <- function(url, passage = "", page = NA, pdf = FALSE) {
  if (!nzchar(url %||% "")) return("")
  base <- sub("#.*$", "", url)
  if (isTRUE(pdf)) return(if (!is.na(page)) sprintf("%s#page=%d", base, as.integer(page)) else base)
  w <- strsplit(trimws(passage), "\\s+")[[1]]; w <- w[nzchar(w)]
  if (length(w) < 4) return(base)
  mid <- max(1, floor(length(w) / 2) - 3); frag <- paste(w[mid:min(length(w), mid + 6)], collapse = " ")
  frag <- gsub("[^[:alnum:] .,'-]", "", frag)
  sprintf("%s#:~:text=%s", base, utils::URLencode(frag, reserved = TRUE))
}

sc_highlight <- function(passage, claim) {
  cw <- unique(setdiff(sc_words(claim), SC_STOP)); cw <- cw[nchar(cw) > 2]
  tok <- strsplit(passage, " ", fixed = TRUE)[[1]]
  paste(vapply(tok, function(t) { e <- htmltools::htmlEscape(t); if (tdm_norm_text(t) %in% cw) paste0("<mark>", e, "</mark>") else e }, "", USE.NAMES = FALSE), collapse = " ")
}

# ---- Book Summary: does each row's reference page support what the row says? --------------------------
# rows: book rows (chapter, section, main_details, reference_url). Pages are fetched once per URL.
sc_check_book_rows <- function(rows, fetcher = sc_fetch_pages, progress = NULL) {
  urls <- unique(rows$reference_url[vapply(rows$reference_url, function(u) grepl("^https?://", u %||% ""), TRUE)])
  cache <- list()
  for (k in seq_along(urls)) { if (is.function(progress)) progress(k, length(urls), urls[k]); cache[[urls[k]]] <- fetcher(urls[k]) }
  out <- lapply(seq_len(nrow(rows)), function(i) {
    u <- rows$reference_url[i] %||% ""; claim <- paste(rows$main_details[i], rows$formula[i] %||% "")
    if (!grepl("^https?://", u)) return(data.frame(Chapter = rows$chapter[i], Section = rows$section[i], Support = "no source", Page = NA, Passage = "", Link = "", Error = "", stringsAsFactors = FALSE))
    p <- cache[[u]]
    if (!length(p$pages)) return(data.frame(Chapter = rows$chapter[i], Section = rows$section[i], Support = "could not read", Page = NA, Passage = "", Link = u, Error = p$error, stringsAsFactors = FALSE))
    b <- sc_locate(claim, p$pages)
    data.frame(Chapter = rows$chapter[i], Section = rows$section[i], Support = sc_label(b$score), Page = if (p$pdf) b$page else NA, Passage = b$passage,
               Link = sc_link(u, b$passage, b$page, p$pdf), Error = "", Score = round(b$score, 2), stringsAsFactors = FALSE)[, c("Chapter", "Section", "Support", "Page", "Passage", "Link", "Error")]
  })
  d <- do.call(rbind, out); d$Claim <- rows$main_details; d
}

# ---- Infographic: where in the supplied facts each "applicant" figure comes from ------------------------
sc_fact_passage <- function(facts, value, label = "", width = 90) {
  facts <- as.character(facts %||% ""); v <- as.character(value %||% "")
  if (!nzchar(facts) || !nzchar(v)) return("")
  num <- gsub("[^0-9.]", "", v); num <- sub("\\.$", "", num)
  pos <- if (nzchar(num)) regexpr(num, facts, fixed = TRUE) else -1
  if (pos < 0 && nzchar(label)) { b <- sc_locate(label, facts, window = 18); return(if (b$score > 0) b$passage else "") }
  if (pos < 0) return("")
  s <- max(1, pos - width); e <- min(nchar(facts), pos + attr(pos, "match.length") + width)
  paste0(if (s > 1) "..." else "", gsub("\\s+", " ", substr(facts, s, e)), if (e < nchar(facts)) "..." else "")
}

# ---- tables shown in the studios: the evidence table plus "where it is" ----------------------------------
sc_a <- function(href, label = "open at passage") ifelse(nzchar(href), sprintf("<a href='%s' target='_blank' rel='noopener'>%s</a>", htmltools::htmlEscape(href), label), "")

# Market Matrix: tdm_cells_table + Page, Source passage (quote words marked) and a link that opens the source at it
sc_matrix_table <- function(d) {
  t <- tdm_cells_table(d)
  n <- nrow(t); page <- rep(NA_integer_, n); pas <- rep("", n); link <- rep("", n)
  ev <- d$evidence
  srcurl <- setNames(d$sources$url, d$sources$id)
  for (i in seq_len(n)) {
    k <- if (is.data.frame(ev) && nrow(ev)) which(ev$row == d$cells$row[i] & ev$col == d$cells$col[i])[1] else NA
    if (!is.na(k)) { page[i] <- suppressWarnings(as.integer(ev$page[k])); pas[i] <- sc_highlight(ev$passage[k], d$cells$quote[i]); link[i] <- ev$link[k]; next }
    q <- d$cells$quote[i]; ids <- trimws(strsplit(d$cells$source_ids[i], ",", fixed = TRUE)[[1]]); u <- unname(srcurl[ids[ids %in% names(srcurl)]][1])
    if (nzchar(q %||% "") && length(u) && !is.na(u)) link[i] <- sc_link(u, q, NA, grepl("\\.pdf($|\\?)", tolower(u)))
  }
  t$Page <- page; t$Source_passage <- pas; t$Open <- sc_a(link)
  t
}

# Infographic: ig_facts_table + where the figure is in the supplied facts, or a link to the quote in its source
sc_ig_table <- function(d) {
  t <- ig_facts_table(d); if (!nrow(t)) { t$Source_passage <- character(); t$Open <- character(); return(t) }
  srcurl <- setNames(d$sources$url, d$sources$id)
  t$Source_passage <- vapply(seq_len(nrow(t)), function(i) {
    if (nzchar(t$Quote[i])) return(htmltools::htmlEscape(t$Quote[i]))
    p <- sc_fact_passage(d$meta$facts, t$Value[i], t$Item[i]); if (nzchar(p)) sc_highlight(p, paste(t$Value[i], t$Item[i])) else ""
  }, "")
  t$Open <- vapply(seq_len(nrow(t)), function(i) {
    ids <- trimws(strsplit(t$Sources[i], ",", fixed = TRUE)[[1]]); u <- unname(srcurl[ids[ids %in% names(srcurl)]][1])
    if (!nzchar(t$Quote[i]) || !length(u) || is.na(u)) "" else sc_a(sc_link(u, t$Quote[i], NA, grepl("\\.pdf($|\\?)", tolower(u))))
  }, "")
  t
}
