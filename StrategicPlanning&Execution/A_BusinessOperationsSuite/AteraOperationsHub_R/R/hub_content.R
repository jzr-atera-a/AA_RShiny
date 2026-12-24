# =============================================================================
# R/hub_content.R  -  one quality layer for every visualisation and post (21 Dec 2026, app 1.5.0)
#
# Shared by every main group (Knowledge & Library, Strategy & Analysis, Technical Designs, Funding & Projects,
# Communications & Web, Start Here). See docs/IMPROVEMENT_TRACKER.md for the requirement each part meets.
#
#   1. Design tokens: ONE palette, font stack and ink colours. Every renderer maps colour hints through hub_hint().
#   2. The two options on every generating tab: "Include LaTeX expressions" and "Include a reputable, verifiable
#      source URL" (hub_options_bar()), read by both Claude clients through hub_active_opts().
#   3. Prompt rules for the two options (hub_rules_text()); the reply blocks |||FORMULAS||| and |||SOURCES||| are
#      cut off the reply BEFORE any parser sees it (hub_split_reply()), so every existing parser keeps working.
#   4. Source verification by the app (hub_verify_sources()): the page must answer, stay on the same site, not be a
#      home page, contain the quoted sentence, and come from a reputable kind of site. Harvard reference built by the
#      app (hub_harvard()).
#   5. The extras store (formulas + verified sources per generated item), found again by the item's title when it
#      is drawn (hub_extras_put() / hub_extras_find()).
#   6. The caption under every visual (type, title, formulas, sources) - inside the saved area, so it is in every
#      saved format (hub_caption_html()).
#   7. File names "<Diagram type> - <Title>.<ext>" (no tab names, no time stamps) and folders
#      <root>\<Main tab group>\<Section>\<Category>\<Domain>\<Topic>\<Title> with "_Unfiled" for a missing level.
# =============================================================================

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

# ---------------------------------------------------------------------------------------------- 1. design tokens
HUB_HINT <- c(accent_teal = "#008A82", accent_blue = "#2E86C1", accent_purple = "#8E44AD", accent_orange = "#E67E22",
              accent_green = "#27AE60", accent_red = "#C0392B", accent_gold = "#B7950B", accent_dark = "#2C3E50",
              neutral_dark = "#34495E", neutral_light = "#7F8C8D")
HUB_PAL <- unname(HUB_HINT[c("accent_teal", "accent_blue", "accent_purple", "accent_orange", "accent_green", "accent_red",
                             "accent_gold", "accent_dark")])
HUB_INK <- "#002C3C"; HUB_MUTED <- "#4A5A63"; HUB_LINE <- "#D5E3E2"; HUB_BG <- "#FFFFFF"; HUB_PANEL <- "#F6FAFA"
HUB_FONT <- "'Segoe UI',Helvetica,Arial,sans-serif"
HUB_FONT_CSS <- paste0("font-family:", HUB_FONT, ";")

# A colour hint (any spelling the prompts have used) -> hex; unknown hints take the i-th palette colour.
hub_hint <- function(h, i = 1L) {
  h <- tolower(trimws(as.character(h %||% "")))
  h <- sub("^neutral_grey$|^neutral_gray$", "neutral_light", h)
  if (nzchar(h) && h %in% names(HUB_HINT)) return(HUB_HINT[[h]])
  if (grepl("^#[0-9a-f]{6}$", h)) return(toupper(h))
  HUB_PAL[((as.integer(i) - 1L) %% length(HUB_PAL)) + 1L]
}
# a light tint of a colour as a solid hex (prints the same in every format)
hub_tint <- function(hex, a = 0.12) {
  v <- grDevices::col2rgb(hex)[, 1]; v <- as.integer(round(255 - (255 - v) * a)); sprintf("#%02X%02X%02X", v[1], v[2], v[3])
}
# score lo..hi -> red .. amber .. green (higher is better unless reverse)
hub_heat <- function(s, lo = 1, hi = 10, reverse = FALSE) {
  s <- suppressWarnings(as.numeric(s)); if (!length(s) || is.na(s)) return("#95A5A6")
  t <- max(0, min(1, (s - lo) / max(1e-9, hi - lo))); if (reverse) t <- 1 - t
  a <- if (t < 0.5) c(192, 57, 43) + (c(230, 160, 30) - c(192, 57, 43)) * (t / 0.5) else c(230, 160, 30) + (c(39, 174, 96) - c(230, 160, 30)) * ((t - 0.5) / 0.5)
  a <- as.integer(round(a)); sprintf("#%02X%02X%02X", a[1], a[2], a[3])
}
hub_esc <- function(x) htmltools::htmlEscape(as.character(x %||% ""))
hub_esc_attr <- function(x) htmltools::htmlEscape(as.character(x %||% ""), attribute = TRUE)

# ------------------------------------------------------------------------------- 2. the two options on every tab
# Tabs that generate visual content with Claude (they get the options bar and open first in their section).
HUB_GENERATOR_TABS <- c(
  "generate_summary", "generate_table", "maps_generate", "maps_edit", "generate_mindmap", "message_hierarchy", "edit_mindmap", "generate_kg", "edit_kg",
  "generate_sankey", "canvas_generate", "generate_diagram",
  "generate_sixsigma", "business_consulting", "techdesign_ml", "techdesign_data", "techdesign_patterns", "techdesign_algorithm",
  "techdesign_soc_influence", "techdesign_soc_romantic", "techdesign_soc_business", "techdesign_soc_investors",
  "techdesign_soc_collab", "techdesign_editor", "techdesign_matrix", "techdesign_infographic", "claude_diagrams",
  "diagram_generator", "app_diagram_recommender")
# Posts and messages: the source option only (LinkedIn, e-mail and Slack show plain text, so no LaTeX).
HUB_POST_TABS <- c("linkedin_post", "customise_communication")

# 1.4.22: Model and Effort choice per tab, with a credit figure (Sonnet 5.5 = 1.0) and an estimate per typical call.
# Prices per million tokens (Anthropic API, checked 22 Dec 2026): input, output.
HUB_MODELS <- list(
  "claude-opus-5-5"   = list(label = "Opus 5.5",   inp = 4,   out = 20),
  "claude-sonnet-5-5" = list(label = "Sonnet 5.5", inp = 2,   out = 10),
  "claude-haiku-5-5"  = list(label = "Haiku 5.5",  inp = 0.1, out = 0.5))
# effort = how much the model thinks and writes (output_config.effort; the API default is high). Output multipliers are
# estimates from the app's own logs at "high" (a typical generate call: about 30,000 input and 14,000 output tokens).
HUB_EFFORTS <- c(low = 0.35, medium = 0.6, high = 1, xhigh = 1.5, max = 2.2)
HUB_TYPICAL_IN <- 30000; HUB_TYPICAL_OUT <- 14000
hub_credit <- function(model) { m <- HUB_MODELS[[model]]; if (is.null(m)) return(NA_real_)
  b <- HUB_MODELS[["claude-sonnet-5-5"]]; round((m$inp * HUB_TYPICAL_IN + m$out * HUB_TYPICAL_OUT) / (b$inp * HUB_TYPICAL_IN + b$out * HUB_TYPICAL_OUT), 2) }
hub_call_cost <- function(model, effort = "high") { m <- HUB_MODELS[[model]]; if (is.null(m)) return(NA_real_)
  k <- HUB_EFFORTS[[effort %||% "high"]] %||% 1; (m$inp * HUB_TYPICAL_IN + m$out * HUB_TYPICAL_OUT * k) / 1e6 }
hub_default_model_for_tab <- function(mid) if (grepl("^techdesign_", mid)) HUB_STRONG_MODEL else ""

hub_options_bar <- function(mid, latex = TRUE) {
  idl <- paste0("hubopt_latex__", mid); ids <- paste0("hubopt_src__", mid)
  idm <- paste0("hubopt_model__", mid); ide <- paste0("hubopt_effort__", mid)
  mch <- c("App default (API settings)" = "")
  for (k in names(HUB_MODELS)) mch[sprintf("%s - %.2f credits", HUB_MODELS[[k]]$label, hub_credit(k))] <- k
  ech <- c("high (default)" = "", "low" = "low", "medium" = "medium", "high" = "high", "extra high" = "xhigh", "max" = "max")
  price_js <- jsonlite::toJSON(lapply(HUB_MODELS, function(m) c(m$inp, m$out)), auto_unbox = FALSE)
  eff_js <- jsonlite::toJSON(as.list(HUB_EFFORTS), auto_unbox = TRUE)
  est_js <- sprintf(paste0("(function(){var P=%s,E=%s,I=%d,O=%d;function up(){var b=document.querySelector('.hub-options-bar[data-hub-tab=\"%s\"]');",
    "if(!b)return;var m=(b.querySelector('select[id=\"%s\"]')||{}).value||'',e=(b.querySelector('select[id=\"%s\"]')||{}).value||'high';",
    "var o=b.querySelector('.hub-cost');if(!o)return;if(!P[m]){o.textContent='Cost: as the model set in API settings';return;}",
    "var s=P['claude-sonnet-5-5'],k=E[e]||1,c=(P[m][0]*I+P[m][1]*O*k)/1e6,cr=(P[m][0]*I+P[m][1]*O*k)/(s[0]*I+s[1]*O);",
    "o.textContent='\u2248 '+cr.toFixed(2)+' credits, \u2248 $'+c.toFixed(2)+' per typical call (Sonnet 5.5 at high effort = 1 credit)';}",
    "document.addEventListener('change',function(ev){if(ev.target&&/^hubopt_(model|effort)__/.test(ev.target.id||''))up();});",
    "$(document).on('shiny:inputchanged',function(ev){if(/^hubopt_(model|effort)__/.test(ev.name||''))setTimeout(up,0);});setTimeout(up,600);})();"),
    price_js, eff_js, HUB_TYPICAL_IN, HUB_TYPICAL_OUT, mid, idm, ide)
  shiny::div(class = "hub-options-bar", `data-hub-tab` = mid,
    style = paste0(HUB_FONT_CSS, "display:flex;flex-wrap:wrap;gap:18px;align-items:center;margin:0 0 12px 0;padding:8px 14px;",
                   "background:", HUB_PANEL, ";border:1px solid ", HUB_LINE, ";border-left:4px solid #008A82;border-radius:8px;"),
    shiny::span(style = paste0("font-weight:700;color:", HUB_INK, ";"), shiny::icon("sliders-h"), " Content options"),
    if (latex) shiny::checkboxInput(idl, "Include LaTeX expressions", value = FALSE, width = "auto"),
    shiny::checkboxInput(ids, "Include a reputable, verifiable source URL", value = TRUE, width = "auto"),
    shiny::div(class = "hub-model-pick", style = "display:flex;gap:10px;align-items:center;",
      shiny::selectInput(idm, "Model", choices = mch, selected = hub_default_model_for_tab(mid), width = "230px"),
      shiny::selectInput(ide, "Effort", choices = ech, selected = "", width = "150px"),
      shiny::span(class = "hub-cost", style = paste0("font-size:12px;color:", HUB_INK, ";max-width:260px;"), "")),
    shiny::span(style = paste0("font-size:12px;color:", HUB_MUTED, ";"),
      if (latex) "Formulas appear under the diagram and in every saved format. " else "",
      "Sources are searched on the web, checked by the app and shown as Harvard references."),
    shiny::tags$script(shiny::HTML(est_js)))
}

# The options of the tab the person is on (a module id). Works for both Claude clients.
hub_active_tab <- function(session) {
  input <- session$input
  sec <- tryCatch(input$sidebar_menu, error = function(e) NULL) %||% ""
  inner <- tryCatch(input[[paste0("tabs_", sec)]], error = function(e) NULL)
  if (!is.null(inner) && nzchar(inner)) inner else sec
}
# 1.4.21: a stronger model for the Technical Designs group (all its sections, Studio included). Every other tab
# keeps the model saved in the API settings. Change HUB_STRONG_MODEL here, or set options(hub.strong_model = "").
# to switch it off. Repairs and retries in these tabs use the strong model too (same layout rules).
HUB_STRONG_MODEL <- "claude-opus-5-5"
HUB_STRONG_SECTIONS <- "^sec_td_"
hub_model_for <- function(session, default) {
  if (is.null(session)) return(default)
  # 1.4.22: the Model drop-down of the open tab wins; "App default" falls back to the old rule
  mid <- tryCatch(shiny::isolate(hub_active_tab(session)), error = function(e) "") %||% ""
  pick <- tryCatch(shiny::isolate(session$input[[paste0("hubopt_model__", mid)]]), error = function(e) NULL)
  if (!is.null(pick) && nzchar(pick)) return(pick)
  if (!is.null(pick)) return(default)          # the person chose "App default"
  m <- getOption("hub.strong_model", HUB_STRONG_MODEL)
  if (!nzchar(m %||% "")) return(default)
  sec <- tryCatch(shiny::isolate(session$input$sidebar_menu), error = function(e) NULL) %||% ""
  if (grepl(HUB_STRONG_SECTIONS, sec)) m else default
}
# 1.4.22: the Effort drop-down of the open tab ("" = the API default, high: nothing is sent)
hub_effort_for <- function(session) {
  if (is.null(session)) return("")
  mid <- tryCatch(shiny::isolate(hub_active_tab(session)), error = function(e) "") %||% ""
  e <- tryCatch(shiny::isolate(session$input[[paste0("hubopt_effort__", mid)]]), error = function(e) "") %||% ""
  if (e %in% names(HUB_EFFORTS)) e else ""
}
# 1.4.21: repair, retry and continuation calls run inside hub_quiet(): no CONTENT OPTIONS rules and no web search for
# them (the first call already found and checked the sources; a repair only fixes the format) - quicker and cheaper.
hub_quiet <- function(expr) { op <- options(hub.off = TRUE); on.exit(options(op)); force(expr) }
hub_active_opts <- function(session) {
  if (is.null(session) || isTRUE(getOption("hub.off"))) return(NULL)
  mid <- hub_active_tab(session)
  if (!mid %in% c(HUB_GENERATOR_TABS, HUB_POST_TABS)) return(NULL)
  input <- session$input
  list(tab = mid,
       latex = isTRUE(tryCatch(input[[paste0("hubopt_latex__", mid)]], error = function(e) FALSE)) && !mid %in% HUB_POST_TABS,
       sources = !identical(tryCatch(input[[paste0("hubopt_src__", mid)]], error = function(e) TRUE), FALSE),
       kind = if (mid %in% HUB_POST_TABS) "post" else "diagram")
}

# ------------------------------------------------------------------------------------------- 3. prompt rules
HUB_REPUTABLE_HINT <- paste(
  "government and regulators, central banks, stock and derivatives exchanges, universities, peer-reviewed journals,",
  "standards bodies, statistical offices, established publishers and the original author's or organisation's own site")

hub_rules_text <- function(latex = FALSE, sources = TRUE, kind = "diagram") {
  out <- c("", "", "=== CONTENT OPTIONS (apply on top of every rule above) ===")
  if (isTRUE(sources)) {
    out <- c(out,
      "SOURCES: use the web search tool to find reputable pages that support the facts, figures, dates and claims in this content.",
      paste0("Prefer ", HUB_REPUTABLE_HINT, ". Never use forums, social media, wikis, Q&A sites, content farms or AI-written aggregators."),
      "Cite only pages you found with the search tool in this conversation. Do not write any URL in the body of the reply.",
      "In the body, mark a supported item by ending it with (S1), (S2)... Keep every other format rule of the body unchanged.",
      "After the body, on new lines, write exactly this block (1 to 6 sources):",
      "|||SOURCES|||",
      "S1 | Author or organisation | Year | Title of the page or paper | URL | One sentence copied word for word from that page that supports the content | Which items it supports",
      "(one line per source, fields separated by ' | ', nothing after the last source line)")
  } else {
    out <- c(out, "SOURCES: do not write any URL or web address anywhere in the reply. If a reference is asked for, give author, year and title only.")
  }
  if (isTRUE(latex) && kind != "post") {
    out <- c(out,
      "FORMULAS: where a formula defines a quantity used in this content (a ratio, a target, an expected value, a score, a complexity), give it.",
      "Never invent a formula just to have one. After the body (and after the sources block, if any) write:",
      "|||FORMULAS|||",
      "F1 | What it calculates (a few words) | LaTeX without dollar signs, e.g. P = \\frac{H + L + C}{3} | One line: what each symbol means",
      "(at most 8 lines; if no formula applies write the single line NONE under |||FORMULAS|||)")
  } else if (kind != "post") {
    out <- c(out, "FORMULAS: write no LaTeX and no formulas block.")
  }
  if (kind == "post") out <- c(out, "Write plain text only: no markdown, no LaTeX.")
  paste(out, collapse = "\n")
}

# ------------------------------------------------------------------------------- reply blocks -> body + extras
hub_split_reply <- function(text) {
  text <- as.character(text %||% "")
  res <- list(body = text, sources = hub_empty_sources(), formulas = hub_empty_formulas())
  if (!nzchar(text)) return(res)
  pos <- regexpr("\\|\\|\\|(SOURCES|FORMULAS)\\|\\|\\|", text, perl = TRUE)
  if (pos < 1) return(res)
  res$body <- sub("\\s+$", "", substr(text, 1, pos - 1))
  tail <- substr(text, pos, nchar(text))
  st <- gregexpr("\\|\\|\\|(SOURCES|FORMULAS)\\|\\|\\|", tail, perl = TRUE)[[1]]
  parts <- substring(tail, st, c(st[-1] - 1, nchar(tail)))
  for (p in parts) {
    if (startsWith(p, "|||SOURCES|||")) res$sources <- hub_parse_sources(sub("^\\|\\|\\|SOURCES\\|\\|\\|", "", p))
    if (startsWith(p, "|||FORMULAS|||")) res$formulas <- hub_parse_formulas(sub("^\\|\\|\\|FORMULAS\\|\\|\\|", "", p))
  }
  res
}
hub_empty_sources <- function() data.frame(id = character(0), author = character(0), year = character(0), title = character(0),
                                          url = character(0), quote = character(0), supports = character(0), stringsAsFactors = FALSE)
hub_empty_formulas <- function() data.frame(id = character(0), label = character(0), latex = character(0), meaning = character(0),
                                           stringsAsFactors = FALSE)
.hub_lines <- function(x) { l <- trimws(strsplit(x, "\n", fixed = TRUE)[[1]]); l[nzchar(l) & !grepl("^\\(|^```", l)] }
hub_parse_sources <- function(x) {
  out <- hub_empty_sources()
  for (l in .hub_lines(x)) {
    f <- trimws(strsplit(l, " | ", fixed = TRUE)[[1]])
    if (length(f) < 5 || !grepl("https?://", paste(f, collapse = " "))) next
    u <- regmatches(l, regexpr("https?://[^ |)>\\]]+", l, perl = TRUE)); if (!length(u)) next
    ui <- which(grepl("^https?://", f))[1]
    g <- function(i) if (!is.na(i) && i <= length(f)) f[i] else ""
    out[nrow(out) + 1, ] <- list(sub("^S?(\\d+)$", "S\\1", g(1)), g(2), g(3), g(4), sub("[.,;]+$", "", u),
                                 gsub('^"|"$', "", g(ui + 1)), g(ui + 2))
  }
  out[!duplicated(out$url), , drop = FALSE]
}
hub_parse_formulas <- function(x) {
  out <- hub_empty_formulas()
  for (l in .hub_lines(x)) {
    if (toupper(l) == "NONE") next
    f <- trimws(strsplit(l, " | ", fixed = TRUE)[[1]])
    if (length(f) < 3) next
    tex <- gsub("^\\$+|\\$+$", "", f[3]); tex <- gsub("^\\\\\\(|\\\\\\)$", "", tex)
    out[nrow(out) + 1, ] <- list(f[1], f[2], trimws(tex), if (length(f) >= 4) f[4] else "")
  }
  out
}

# A LaTeX expression MathJax can typeset: balanced braces, no text-mode junk, no dollar signs. (The full parse is
# done in the browser by MathJax; this catches what would break the page.)
hub_latex_ok <- function(tex) {
  tex <- as.character(tex %||% "")
  if (!nzchar(tex) || grepl("\\$|<|>|\\\\begin\\{document", tex)) return(FALSE)
  ch <- strsplit(gsub("\\\\[{}]", "", tex), "")[[1]]; d <- cumsum((ch == "{") - (ch == "}"))
  length(d) == 0 || (all(d >= 0) && tail(d, 1) == 0)
}

# ------------------------------------------------------------------------------------- 4. source verification
HUB_DOMAIN_REFUSE <- c("reddit.com", "quora.com", "facebook.com", "x.com", "twitter.com", "instagram.com", "tiktok.com",
  "pinterest.", "medium.com", "wikipedia.org", "wikihow.com", "answers.com", "stackexchange.com", "stackoverflow.com",
  "blogspot.", "wordpress.com", "substack.com", "scribd.com", "coursehero.com", "chegg.com", "studocu.com", "slideshare.net")
HUB_DOMAIN_TRUST <- c("\\.gov(\\.|$)", "\\.gov\\.uk$", "\\.gc\\.ca$", "\\.edu(\\.|$)", "\\.ac\\.[a-z]{2}$", "\\.europa\\.eu$",
  "\\.int$", "bankofengland\\.co\\.uk$", "federalreserve\\.gov$", "ecb\\.europa\\.eu$", "bis\\.org$", "imf\\.org$", "worldbank\\.org$",
  "oecd\\.org$", "fca\\.org\\.uk$", "sec\\.gov$", "cmegroup\\.com$", "cboe\\.com$", "lseg\\.com$", "nasdaq\\.com$", "nyse\\.com$",
  "nber\\.org$", "ons\\.gov\\.uk$", "who\\.int$", "nature\\.com$", "sciencedirect\\.com$", "springer\\.com$", "wiley\\.com$",
  "jstor\\.org$", "tandfonline\\.com$", "ssrn\\.com$", "arxiv\\.org$", "doi\\.org$", "acm\\.org$", "ieee\\.org$", "iso\\.org$",
  "nist\\.gov$", "hbr\\.org$", "mckinsey\\.com$", "bcg\\.com$", "deloitte\\.com$", "pwc\\.", "kpmg\\.", "ey\\.com$",
  "ft\\.com$", "reuters\\.com$", "bloomberg\\.com$", "economist\\.com$", "bbc\\.co\\.uk$", "spglobal\\.com$", "msci\\.com$",
  "investopedia\\.com$", "asq\\.org$", "isixsigma\\.com$", "pmi\\.org$", "aws\\.amazon\\.com$", "cloud\\.google\\.com$",
  "learn\\.microsoft\\.com$", "docs\\.python\\.org$", "martinfowler\\.com$", "anthropic\\.com$", "openai\\.com$")
hub_host <- function(u) tolower(sub("^www\\.", "", sub("^https?://([^/:?#]+).*$", "\\1", as.character(u %||% ""))))
hub_site <- function(h) { p <- strsplit(h, ".", fixed = TRUE)[[1]]; n <- length(p)
  if (n >= 3 && nchar(p[n]) == 2 && p[n - 1] %in% c("co", "ac", "gov", "org", "com", "net", "edu")) paste(tail(p, 3), collapse = ".") else paste(tail(p, 2), collapse = ".") }
hub_domain_tier <- function(u) {
  h <- hub_host(u)
  if (!nzchar(h)) return("refused")
  if (any(vapply(HUB_DOMAIN_REFUSE, function(d) grepl(d, h, fixed = TRUE), TRUE))) return("refused")
  if (any(vapply(HUB_DOMAIN_TRUST, function(d) grepl(d, h, perl = TRUE), TRUE))) return("trusted")
  "accepted"
}
.hub_norm <- function(x) { x <- tolower(gsub("<[^>]+>", " ", x)); x <- gsub("&[a-z#0-9]+;", " ", x); x <- gsub("[^a-z0-9%.]+", " ", x); trimws(gsub("\\s+", " ", x)) }
# TRUE when most of the quoted words appear, in order, in a window of the page (quotes are often lightly edited).
hub_quote_found <- function(quote, page_text) {
  q <- strsplit(.hub_norm(quote), " ", fixed = TRUE)[[1]]; q <- q[nchar(q) > 2]
  if (length(q) < 4) return(NA)
  p <- .hub_norm(page_text)
  if (grepl(paste(q, collapse = " "), p, fixed = TRUE)) return(TRUE)
  hits <- vapply(q, function(w) grepl(paste0("\\b", w, "\\b"), p, perl = TRUE), TRUE)
  mean(hits) >= 0.85
}
# fetcher(url) -> list(status, final_url, text); injectable for tests.
hub_fetch <- function(url, timeout = 10) {
  r <- tryCatch(httr::GET(url, httr::timeout(timeout), httr::user_agent("Mozilla/5.0 (AteraHub source check)")), error = function(e) e)
  if (inherits(r, "error")) return(list(status = 0L, final_url = url, text = "", error = conditionMessage(r)))
  ct <- tolower(httr::headers(r)[["content-type"]] %||% "")
  txt <- if (grepl("pdf", ct)) "" else tryCatch(httr::content(r, as = "text", encoding = "UTF-8"), error = function(e) "")
  list(status = httr::status_code(r), final_url = r$url %||% url, text = txt %||% "", pdf = grepl("pdf", ct))
}
# 1.4.21: the checks run in the app's own thread, so they have a total time limit (HUB_VERIFY_BUDGET seconds, each page
# at most what is left of it) and a cap on links (HUB_VERIFY_MAX); links not reached are listed as not checked.
HUB_VERIFY_BUDGET <- 25
HUB_VERIFY_MAX <- 8
hub_verify_sources <- function(src, fetcher = hub_fetch, progress = NULL, budget = getOption("hub.verify_budget", HUB_VERIFY_BUDGET),
                               max_links = getOption("hub.verify_max", HUB_VERIFY_MAX)) {
  if (!nrow(src)) return(cbind(src, ok = logical(0), tier = character(0), check = character(0)))
  src$ok <- FALSE; src$tier <- ""; src$check <- ""
  t0 <- Sys.time(); fetched <- 0L
  for (i in seq_len(nrow(src))) {
    u <- src$url[i]; tier <- hub_domain_tier(u); src$tier[i] <- tier
    if (tier == "refused") { src$check[i] <- "refused: not a reputable kind of site"; next }
    left <- budget - as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (fetched >= max_links || left < 1) { src$check[i] <- "not checked: time limit for checking links reached"; next }
    if (!is.null(progress)) progress(sprintf("Checking source %d of %d: %s", i, nrow(src), hub_host(u)))
    fetched <- fetched + 1L
    f <- if ("timeout" %in% names(formals(fetcher))) fetcher(u, timeout = min(10, max(1, floor(left)))) else fetcher(u)
    if (!isTRUE(f$status >= 200 && f$status < 400)) { src$check[i] <- sprintf("refused: the page did not open (HTTP %s)", f$status); next }
    if (hub_site(hub_host(f$final_url)) != hub_site(hub_host(u))) { src$check[i] <- "refused: the link redirects to another site"; next }
    path <- sub("^https?://[^/]+", "", f$final_url); path <- sub("[?#].*$", "", path)
    if (path %in% c("", "/", "/index.html", "/home")) { src$check[i] <- "refused: the link leads to a home page, not the cited page"; next }
    qf <- if (isTRUE(f$pdf)) NA else hub_quote_found(src$quote[i], f$text)
    if (identical(qf, FALSE)) { src$check[i] <- "refused: the quoted sentence is not on the page"; next }
    src$ok[i] <- TRUE
    src$check[i] <- if (is.na(qf)) "verified: page opens (quote not checkable)" else "verified: page opens and contains the quote"
  }
  src
}
# Harvard: Author/Organisation (Year) Title. Available at: URL (Accessed: 21 December 2026).
hub_harvard <- function(author, year, title, url = "", accessed = Sys.Date()) {
  y <- if (grepl("\\d{4}", year %||% "")) regmatches(year, regexpr("\\d{4}", year)) else "n.d."
  a <- if (nzchar(trimws(author %||% ""))) trimws(author) else hub_host(url)
  t <- sub("[.]+$", "", trimws(title %||% ""))
  s <- sprintf("%s (%s) %s.", a, y, t)
  if (nzchar(url %||% "")) s <- sprintf("%s Available at: %s (Accessed: %s).", s, url, format(as.Date(accessed), "%d %B %Y"))
  gsub("^0", "", s)
}

# ----------------------------------------------------------------------------------------- 5. extras store
hub_data_dir <- function() { d <- file.path(content_root(), "_hub_data"); dir.create(d, recursive = TRUE, showWarnings = FALSE); d }
hub_extras_file <- function() file.path(hub_data_dir(), "content_extras.json")
hub_extras_read <- function() {
  f <- hub_extras_file(); if (!file.exists(f)) return(list())
  tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list())
}
hub_extras_put <- function(body, sources, formulas, tab = "", opts = NULL) {
  if (!nrow(sources) && !nrow(formulas) && !isTRUE(opts$sources) && !isTRUE(opts$latex)) return(invisible(NULL))
  all <- hub_extras_read()
  rec <- list(tab = tab, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S"), key = substr(.hub_norm(body), 1, 4000),
              sources = sources, formulas = formulas, opts = opts %||% list())
  all <- c(list(rec), all)[seq_len(min(500L, length(all) + 1L))]
  try(jsonlite::write_json(all, hub_extras_file(), auto_unbox = TRUE, dataframe = "rows", pretty = FALSE), silent = TRUE)
  invisible(rec)
}
.hub_df <- function(x, empty) { if (is.null(x) || !length(x)) return(empty)
  d <- tryCatch(do.call(rbind, lapply(x, function(r) as.data.frame(lapply(r, function(v) if (is.null(v)) NA else v), stringsAsFactors = FALSE))), error = function(e) empty)
  if (is.null(d) || !nrow(d)) empty else d }
# The newest record whose generated text holds the item's title.
hub_extras_find <- function(title) {
  t <- .hub_norm(title); if (nchar(t) < 3) return(NULL)
  for (r in hub_extras_read()) if (grepl(t, r$key %||% "", fixed = TRUE))
    return(list(sources = .hub_df(r$sources, hub_empty_sources()), formulas = .hub_df(r$formulas, hub_empty_formulas()), at = r$at))
  NULL
}

# The whole step the Claude clients run on each generating call.
hub_process_reply <- function(text, opts, progress = NULL, fetcher = hub_fetch) {
  options(hub.latex = isTRUE(opts$latex))   # charts drawn from this reply show their formulas only when LaTeX is ticked
  sp <- hub_split_reply(text)
  src <- sp$sources
  if (nrow(src)) src <- hub_verify_sources(src, fetcher = fetcher, progress = progress)
  fm <- sp$formulas
  if (nrow(fm)) fm <- fm[vapply(fm$latex, hub_latex_ok, TRUE), , drop = FALSE]
  if (nrow(src) || nrow(fm) || isTRUE(opts$sources) || isTRUE(opts$latex)) hub_extras_put(sp$body, src, fm, opts$tab %||% "", opts)
  list(body = sp$body, sources = src, formulas = fm)
}

# --------------------------------------------------------------------------------------------------- 6. caption
hub_caption_html <- function(type, title, extras = NULL, show_sources = TRUE) {
  src <- extras$sources %||% hub_empty_sources(); fm <- extras$formulas %||% hub_empty_formulas()
  src_ok <- if (nrow(src) && "ok" %in% names(src)) src[isTRUE_vec(src$ok), , drop = FALSE] else src[0, ]
  fm_html <- if (nrow(fm)) paste0(
    '<div class="hub-formulas" style="margin-top:10px;padding:10px 14px;background:', HUB_PANEL, ';border:1px solid ', HUB_LINE, ';border-radius:8px;">',
    '<div style="font-weight:700;color:', HUB_INK, ';margin-bottom:6px;font-size:13px;">Formulas</div>',
    paste0(vapply(seq_len(nrow(fm)), function(i) sprintf(
      '<div style="display:flex;gap:10px;align-items:baseline;margin:4px 0;font-size:13px;color:%s;"><span style="min-width:28px;font-weight:700;color:#008A82;">%s</span><span style="min-width:180px;">%s</span><span class="hub-tex" style="font-size:15px;">\\(%s\\)</span><span style="color:%s;font-size:12px;">%s</span></div>',
      HUB_INK, hub_esc(fm$id[i]), hub_esc(fm$label[i]), hub_esc(fm$latex[i]), HUB_MUTED, hub_esc(fm$meaning[i])), ""), collapse = ""),
    '</div>') else ""
  src_html <- if (show_sources && nrow(src_ok)) paste0(
    '<div class="hub-sources" style="margin-top:8px;font-size:12px;color:', HUB_MUTED, ';line-height:1.5;">',
    '<span style="font-weight:700;color:', HUB_INK, ';">Sources</span> ',
    paste0(vapply(seq_len(nrow(src_ok)), function(i) {
      ref <- hub_harvard(src_ok$author[i], src_ok$year[i], src_ok$title[i], src_ok$url[i], as.Date(substr(extras$at %||% as.character(Sys.Date()), 1, 10)))
      sprintf('<div>[%s] %s</div>', hub_esc(src_ok$id[i]),
              sub(hub_esc(src_ok$url[i]), sprintf('<a href="%s" target="_blank" rel="noopener" style="color:#2E86C1;">%s</a>', hub_esc_attr(src_ok$url[i]), hub_esc(src_ok$url[i])), hub_esc(ref), fixed = TRUE))
    }, ""), collapse = ""), '</div>') else ""
  paste0('<div class="hub-caption" style="', HUB_FONT_CSS, 'margin-top:12px;padding-top:8px;border-top:1px solid ', HUB_LINE, ';">',
         fm_html, src_html,
         '<div style="font-size:11px;color:', HUB_MUTED, ';margin-top:6px;"><b>', hub_esc(type), '</b> &middot; ', hub_esc(title), '</div></div>')
}
isTRUE_vec <- function(x) !is.na(x) & (x == TRUE | x == "TRUE" | x == "true")

# ------------------------------------------------------------------------------------- 7. names and folders
content_safe_name <- function(x, max = 90) {
  x <- as.character(x %||% "")
  x <- gsub("\\s*:\\s*", " - ", x)                       # "Trading Rules: Pivot" -> "Trading Rules - Pivot"
  x <- gsub("[\\\\/*?\"<>|[:cntrl:]]", " ", x)
  x <- trimws(gsub("\\s+", " ", x)); x <- sub("^\\.+", "", x); x <- sub("[ .]+$", "", x)
  if (nchar(x) > max) { cut <- substr(x, 1, max); sp <- regexpr(" [^ ]*$", cut); x <- if (sp > max * 0.6) substr(cut, 1, sp - 1) else cut; x <- sub("[ ,;-]+$", "", x) }
  x
}
# "<Diagram type> - <Title>.<ext>": no tab names, no time stamps.
content_file_name <- function(type, title, ext) {
  ty <- content_safe_name(type, 50); ti <- content_safe_name(title, 110)
  if (!nzchar(ti)) ti <- "Untitled"
  stem <- if (nzchar(ty) && !startsWith(tolower(ti), tolower(ty))) paste0(ty, " - ", ti) else ti
  paste0(stem, ".", tolower(ext))
}
CONTENT_UNFILED <- "_Unfiled"   # kept for old callers; no longer used as a folder (1.4.21)
# 1.4.21 folder design (owner's rule): <Group>\<Section>\<Category>\<Domain>\<Topic>, one folder per drop-down
# choice the user actually made. No "_Unfiled" folder for an empty level, no Title folder, and a level equal to the
# one above it is not repeated. The title is in the file name ("<Type> - <Title>.<ext>"), so the HTML, PDF and PNG of
# one item sit side by side in its Topic folder and sort together - one click from the topic to every file.
content_folders <- function(group, section, levels = character(0), title = "") {
  out <- c(content_safe_name(group, 60), if (nzchar(section %||% "") && !identical(tolower(section), tolower(group))) content_safe_name(section, 60))
  for (v in as.character(levels %||% character(0))) {
    if (is.na(v) || toupper(trimws(v)) %in% c("N/A", "NA", "(NOT SET)")) next
    v <- content_safe_name(v, 60)
    if (!nzchar(v) || (length(out) && identical(tolower(v), tolower(out[length(out)])))) next
    out <- c(out, v)
  }
  out[nzchar(out)]
}
# The root: ATERA_SAVE_ROOT, then the folder chosen in the app, then G:\My Drive\AteraHub when that drive exists.
content_root <- function() {
  e <- Sys.getenv("ATERA_SAVE_ROOT", "")
  if (nzchar(e)) return(e)
  f <- file.path(path.expand("~"), "AteraHub", "save_folder.txt")
  d <- if (file.exists(f)) trimws(readLines(f, n = 1, warn = FALSE)) else ""
  if (length(d) && nzchar(d)) return(d)
  g <- "G:/My Drive/AteraHub"
  if (.Platform$OS.type == "windows" && dir.exists("G:/My Drive")) return(g)
  file.path(path.expand("~"), "AteraHub", "Saved")
}

# The catalogue name of what a tab draws, for file names and captions.
HUB_TAB_TYPE <- c(
  app_diagram_recommender = "Diagram Recommendation",
  lib_links = "Links Map", visualizations = "Book Summary", table_viewer = "Comparison Table", visualize_mindmap = "Mind Map",
  generate_mindmap = "Mind Map", edit_mindmap = "Mind Map", message_hierarchy = "Message Hierarchy",
  visualize_kg_d3 = "Knowledge Graph (D3)", visualize_kg_cytoscape = "Knowledge Graph (Cytoscape)", generate_kg = "Knowledge Graph",
  edit_kg = "Knowledge Graph", sankey_visualizations = "Sankey Flow", generate_sankey = "Sankey Flow",
  bm_canvas_view = "Business Model Canvas", de_canvas_view = "Disciplined Entrepreneurship Canvas",
  de_roadmap_view = "Disciplined Entrepreneurship Roadmap", techdesign_matrix = "Market Matrix",
  techdesign_infographic = "Infographic", techdesign_compare = "Design Comparison", claude_diagrams = "Diagram",
  diagram_generator = "Diagram", funding_visualizations = "Funding Overview", app_diagram_recommender = "Diagram Recommendation")
hub_type_of <- function(tab_id, diagram_type = "") {
  if (nzchar(diagram_type %||% "")) return(as.character(diagram_type))
  t <- HUB_TAB_TYPE[tab_id]; if (!is.na(t)) return(unname(t))
  ""
}

# ============================================================================================================
# Item scores and evidence (WP4). Every item in a strategy or Six Sigma diagram may carry
#   "<item text> {{s=<1-10>}} {{e=<one line of evidence, may cite (S1)>}}"
# hub_items() splits a packed field, reads the tags, keeps a per-render log, ranks items by score and returns
# labels ending in an invisible score marker. hub_finish_visual() turns the markers into heat-coloured badges
# (HTML span or SVG tspan) and adds the computed "Scores and evidence" panel under the diagram.
# ============================================================================================================
HUB_MARK <- "\u2063"
HUB_ITEM_LOG <- new.env(parent = emptyenv()); HUB_ITEM_LOG$rows <- list(); HUB_ITEM_LOG$groups <- character(0)
# 1.4.21: items are sorted by their score only where importance order is the content (lists of factors, forces,
# strengths...). Everywhere else - steps, phases, fishbone causes, canvases, trees, tables - the reply's own order is
# kept, because there the order means something (the owner's "in this order").
HUB_RANK_TYPES <- c("swot", "pestel", "tows_matrix", "five_forces", "mckinsey_7s", "ge_mckinsey_matrix", "bcg_matrix", "ansoff_matrix",
                    "porters_generic_strategies", "blue_ocean_errc", "stakeholder_analysis", "seven_wastes", "cost_of_quality")
HUB_RANK_SHAPES <- c("grid", "quadrant")
hub_rank_now <- function() {
  ty <- HUB_ITEM_LOG$type %||% ""
  if (!nzchar(ty)) return(FALSE)
  shp <- tryCatch(get0("DIAGRAM_RENDER_SHAPE", envir = if (exists("BNS_ENV")) BNS_ENV else globalenv())[[ty]], error = function(e) NULL) %||% ""
  ty %in% HUB_RANK_TYPES || shp %in% HUB_RANK_SHAPES
}
hub_item_log_reset <- function(df = NULL) {
  HUB_ITEM_LOG$rows <- list(); HUB_ITEM_LOG$groups <- character(0)
  HUB_ITEM_LOG$type <- if (is.data.frame(df) && "diagram_type" %in% names(df) && nrow(df)) as.character(df$diagram_type[1]) else ""
  if (is.data.frame(df) && all(c("items_packed", "label_text") %in% names(df))) {
    k <- !is.na(df$items_packed) & nzchar(df$items_packed); lab <- as.character(df$label_text[k])
    lab[is.na(lab) | toupper(lab) %in% c("N/A", "NA", "")] <- ""
    HUB_ITEM_LOG$groups <- stats::setNames(lab, trimws(as.character(df$items_packed[k])))
  }
}
hub_group_of <- function(packed) { g <- HUB_ITEM_LOG$groups[trimws(as.character(packed %||% ""))]; if (length(g) && !is.na(g[1])) unname(g[1]) else "" }
hub_item_parse <- function(x) {
  x <- as.character(x %||% ""); s <- NA_real_; e <- ""
  m <- regmatches(x, regexpr("\\{\\{\\s*s\\s*=\\s*([0-9]+(\\.[0-9]+)?)\\s*\\}\\}", x, perl = TRUE))
  if (length(m)) s <- as.numeric(gsub("[^0-9.]", "", m))
  else { m2 <- regmatches(x, regexpr("[\\[(]\\s*([0-9]+(\\.[0-9]+)?)\\s*/\\s*10\\s*[\\])]\\s*$", x, perl = TRUE)); if (length(m2)) s <- as.numeric(sub("/.*", "", gsub("[^0-9./]", "", m2))) }
  m <- regmatches(x, regexpr("\\{\\{\\s*e\\s*=([^}]*)\\}\\}", x, perl = TRUE)); if (length(m)) e <- trimws(sub("^\\{\\{\\s*e\\s*=", "", sub("\\}\\}$", "", m)))
  lab <- gsub("\\{\\{\\s*[se]\\s*=[^}]*\\}\\}", "", x, perl = TRUE)
  lab <- sub("[\\[(]\\s*[0-9]+(\\.[0-9]+)?\\s*/\\s*10\\s*[\\])]\\s*$", "", lab, perl = TRUE)
  if (!is.na(s)) s <- max(1, min(10, s))
  list(label = trimws(gsub("\\s{2,}", " ", lab)), score = s, evidence = e)
}
hub_items <- function(packed, sep_regex = "\\|\\|\\|(SSITEM|DIAGITEM)\\|\\|\\|", group = hub_group_of(packed), rank = hub_rank_now()) {
  x <- as.character(packed %||% "")
  if (!length(x) || is.na(x[1]) || !nzchar(trimws(x[1])) || toupper(trimws(x[1])) %in% c("N/A", "NA", "NONE")) return(character(0))
  it <- trimws(unlist(strsplit(x[1], sep_regex, perl = TRUE))); it <- it[nzchar(it) & !toupper(it) %in% c("N/A", "NA")]
  if (!length(it)) return(character(0))
  p <- lapply(it, hub_item_parse); sc <- vapply(p, `[[`, 0, "score")
  ord <- if (rank && any(!is.na(sc))) order(-ifelse(is.na(sc), -1, sc), seq_along(sc)) else seq_along(sc)
  out <- character(0)
  for (k in ord) {
    q <- p[[k]]; if (!nzchar(q$label)) next
    HUB_ITEM_LOG$rows[[length(HUB_ITEM_LOG$rows) + 1]] <- list(group = as.character(group %||% ""), label = q$label, score = q$score, evidence = q$evidence)
    out <- c(out, if (is.na(q$score)) q$label else paste0(q$label, HUB_MARK, "S", format(q$score), HUB_MARK))
  }
  out
}
hub_strip_marks <- function(x) gsub(paste0(HUB_MARK, "S[0-9.]+", HUB_MARK), "", x)
hub_heat <- function(s, lo = 1, hi = 10, reverse = FALSE) {   # sequential teal: light (low) to deep (high)
  if (is.na(s)) return("#95A5A6"); t <- max(0, min(1, (s - lo) / (hi - lo))); if (reverse) t <- 1 - t
  a <- c(168, 214, 210) + (c(0, 82, 90) - c(168, 214, 210)) * t; a <- as.integer(round(a)); sprintf("#%02X%02X%02X", a[1], a[2], a[3])
}
hub_badge_html <- function(s) { s <- as.numeric(s); fg <- if (s >= 5) "#FFFFFF" else "#002C3C"
  sprintf('<span class="hub-score" title="Score %s of 10" style="display:inline-block;margin-left:6px;min-width:22px;padding:0 6px;border-radius:9px;background:%s;color:%s;font-size:11px;font-weight:700;line-height:17px;text-align:center;vertical-align:1px;">%s</span>', format(s), hub_heat(s), fg, format(s)) }
hub_badge_svg <- function(s) sprintf('<tspan font-weight="700" fill="%s"> \u25CF%s</tspan>', hub_heat(as.numeric(s)), format(as.numeric(s)))
hub_marks_to_html <- function(html) {
  html <- paste(as.character(html), collapse = "\n"); if (!grepl(HUB_MARK, html, fixed = TRUE)) return(html)
  pat <- paste0(HUB_MARK, "S([0-9.]+)", HUB_MARK)
  # SVG parts first (inside <svg>...</svg>), then the rest
  parts <- regmatches(html, gregexpr("<svg\\b.*?</svg>", html, perl = TRUE))[[1]]
  for (sv in unique(parts)) {
    sv2 <- sv; m <- gregexpr(pat, sv2, perl = TRUE)[[1]]
    if (m[1] > 0) { vals <- regmatches(sv2, list(m))[[1]]; for (v in unique(vals)) sv2 <- gsub(v, hub_badge_svg(gsub("[^0-9.]", "", v)), sv2, fixed = TRUE) }
    html <- gsub(sv, sv2, html, fixed = TRUE)
  }
  vals <- unique(regmatches(html, gregexpr(pat, html, perl = TRUE))[[1]])
  for (v in vals) html <- gsub(v, hub_badge_html(gsub("[^0-9.]", "", v)), html, fixed = TRUE)
  html
}
hub_evidence_panel <- function(rows = HUB_ITEM_LOG$rows, max_rows = 40) {
  if (!length(rows)) return("")
  df <- data.frame(group = vapply(rows, `[[`, "", "group"), label = vapply(rows, `[[`, "", "label"),
                   score = vapply(rows, function(r) as.numeric(r$score), 0), evidence = vapply(rows, `[[`, "", "evidence"), stringsAsFactors = FALSE)
  df <- df[!duplicated(paste(df$group, df$label)), , drop = FALSE]
  if (all(is.na(df$score)) && !any(nzchar(df$evidence))) return("")
  scored <- df[!is.na(df$score), , drop = FALSE]
  head_txt <- ""
  if (nrow(scored)) {
    top <- scored[order(-scored$score), , drop = FALSE][seq_len(min(3, nrow(scored))), ]
    grp <- if (any(nzchar(scored$group))) { a <- stats::aggregate(score ~ group, scored[nzchar(scored$group), ], function(v) c(mean = mean(v), n = length(v)))
             a <- data.frame(group = a$group, mean = a$score[, "mean"], n = a$score[, "n"]); a[order(-a$mean), ] } else NULL
    head_txt <- paste0('<div style="display:flex;gap:16px;flex-wrap:wrap;margin-bottom:8px;">',
      sprintf('<div style="flex:1;min-width:260px;"><div style="font-weight:700;color:%s;font-size:12.5px;margin-bottom:4px;">Highest-scoring items (computed)</div>%s</div>', HUB_INK,
        paste(sprintf('<div style="font-size:12px;color:%s;margin:2px 0;">%d. %s%s</div>', HUB_INK, seq_len(nrow(top)), hub_esc(top$label), vapply(top$score, hub_badge_html, "")), collapse = "")),
      if (!is.null(grp) && nrow(grp) > 1) sprintf('<div style="flex:1;min-width:260px;"><div style="font-weight:700;color:%s;font-size:12.5px;margin-bottom:4px;">Average score by group (computed)</div>%s</div>', HUB_INK,
        paste(sprintf('<div style="display:flex;align-items:center;gap:8px;margin:3px 0;font-size:12px;color:%s;"><div style="width:150px;">%s</div><div style="flex:1;height:10px;background:%s;border-radius:5px;"><div style="width:%.0f%%;height:10px;border-radius:5px;background:%s;"></div></div><div style="width:64px;text-align:right;">%.1f (%d)</div></div>',
          HUB_INK, hub_esc(grp$group), HUB_LINE, grp$mean * 10, vapply(grp$mean, hub_heat, ""), grp$mean, as.integer(grp$n)), collapse = "")) else "",
      '</div>')
  }
  df <- df[order(df$group != "" , -ifelse(is.na(df$score), -1, df$score)), , drop = FALSE]
  if (any(nzchar(df$group))) df <- df[order(match(df$group, unique(vapply(rows, `[[`, "", "group"))), -ifelse(is.na(df$score), -1, df$score)), , drop = FALSE]
  df <- utils::head(df, max_rows)
  trs <- paste(sprintf('<tr><td style="padding:3px 8px;color:%s;white-space:nowrap;">%s</td><td style="padding:3px 8px;color:%s;">%s</td><td style="padding:3px 8px;text-align:center;">%s</td><td style="padding:3px 8px;color:%s;">%s</td></tr>',
                       HUB_MUTED, hub_esc(df$group), HUB_INK, hub_esc(df$label), vapply(df$score, function(s) if (is.na(s)) "&ndash;" else hub_badge_html(s), ""), HUB_MUTED,
                       ifelse(nzchar(df$evidence), hub_esc(df$evidence), "&ndash;")), collapse = "")
  paste0('<div class="hub-evidence" style="margin-top:14px;padding:12px 14px;background:', HUB_PANEL, ';border:1px solid ', HUB_LINE, ';border-radius:10px;font-family:', HUB_FONT, ';">',
         '<div style="font-weight:700;color:', HUB_INK, ';font-size:13.5px;margin-bottom:8px;">Scores and evidence</div>', head_txt,
         '<table style="width:100%;border-collapse:collapse;font-size:11.5px;"><thead><tr style="border-bottom:1px solid ', HUB_LINE, ';">',
         '<th style="text-align:left;padding:3px 8px;color:', HUB_MUTED, ';">Group</th><th style="text-align:left;padding:3px 8px;color:', HUB_MUTED, ';">Item</th><th style="padding:3px 8px;color:', HUB_MUTED,
         ';">Score (1-10)</th><th style="text-align:left;padding:3px 8px;color:', HUB_MUTED, ';">Evidence</th></tr></thead><tbody>', trs, '</tbody></table>',
         '<div style="font-size:10.5px;color:', HUB_MUTED, ';margin-top:6px;">Scores come from the reply; ranks, averages and colours are computed by the app. Darker means a higher score.</div></div>')
}
hub_finish_visual <- function(vis) {
  if (inherits(vis, "htmlwidget")) return(htmltools::tagList(vis, htmltools::HTML(hub_evidence_panel())))
  html <- hub_marks_to_html(as.character(vis))
  htmltools::HTML(paste0(html, hub_evidence_panel()))
}
# Prompt rule appended to every strategy and Six Sigma prompt (WP4 complexity).
hub_item_rule_text <- function() paste0(
  "\n\nSCORES AND EVIDENCE (required on every list item, i.e. every entry inside items_packed): end each item with ",
  "{{s=N}} where N is 1-10 for its importance / impact / strength in this context (10 = highest), then {{e=one short line of why, ",
  "with a figure where possible}}. Example: Moves stop-loss after entry {{s=9}} {{e=Journal shows 14 of 22 losing trades had the stop moved}}. ",
  "Do not put scores in label_text or sub_text. Keep each item under 70 characters before the tags.")

# ============================================================================================================
# Validate and repair (quality check 7). Every strategy / Six Sigma reply is parsed and checked; one automatic
# repair call fixes what failed; anything still wrong is shown to the person before saving.
# ============================================================================================================
HUB_MIN_BODY <- c(swot = 4, pestel = 6, five_forces = 6, mckinsey_7s = 7, bcg_matrix = 4, ansoff_matrix = 4, porters_generic_strategies = 4,
                  ge_mckinsey_matrix = 9, blue_ocean_errc = 4, business_model_canvas = 9, lean_canvas = 9, pdca_cycle = 4, dmaic_process = 5,
                  dmadv_process = 5, five_s = 5, five_lean_principles = 5, sipoc = 5, cost_of_quality = 4, value_chain = 9, stakeholder_analysis = 4,
                  balanced_scorecard = 4, seven_wastes = 7, fishbone = 5, five_whys = 5, frame_diagnose_choose_act = 4, strategy_diamond = 5)
HUB_UNSCORED <- c("spider_chart", "venn_diagram", "issue_tree", "pyramid_principle", "feedback_loop", "supply_chain_map", "customer_funnel", "experience_curve", "marketing_mix", "bsc_strategy_map", "rules_table", "fmea_table", "decision_tree", "decision_questions_wheel", "vrio", "poka_yoke_devices", "smed_analysis", "house_of_quality",
                  "check_sheet", "doe_table", "raci_matrix", "pugh_matrix", "weighted_decision_matrix", "andon_board", "process_map", "five_whys")
hub_validate_components <- function(df, type) {
  P <- character(0)
  if (!is.data.frame(df) || !nrow(df)) return("No component blocks could be read.")
  body <- df[df$component_type != "title", , drop = FALSE]
  if (!any(df$component_type == "title")) P <- c(P, "The title block is missing.")
  mn <- HUB_MIN_BODY[type]; if (!is.na(mn) && nrow(body) < mn) P <- c(P, sprintf("Only %d component blocks; this diagram needs at least %d.", nrow(body), mn))
  lab <- as.character(body$label_text); long <- which(nchar(lab) > 110 & !body$component_type %in% c("table_cell"))
  if (length(long)) P <- c(P, sprintf("%d label(s) are longer than 110 characters (shorten them; put detail in sub_text).", length(long)))
  ip <- as.character(body$items_packed); ip <- ip[!is.na(ip) & nzchar(ip) & !toupper(ip) %in% c("N/A", "NA")]
  if (length(ip) && !type %in% HUB_UNSCORED) {
    it <- trimws(unlist(strsplit(ip, "\\|\\|\\|(SSITEM|DIAGITEM)\\|\\|\\|", perl = TRUE))); it <- it[nzchar(it)]
    sc <- grepl("\\{\\{\\s*s\\s*=\\s*[0-9]", it); if (length(it) && mean(sc) < 0.8) P <- c(P, sprintf("%d of %d list items have no {{s=N}} score.", sum(!sc), length(it)))
  }
  if (type %in% c("current_reality_tree", "ctq_tree", "voice_of_customer")) {
    refs <- trimws(as.character(body$component_ref %||% character(0))); par <- as.character(body$parent_ref %||% character(0))
    pr <- trimws(unlist(strsplit(par[!is.na(par) & toupper(par) != "N/A"], "[,;|]"))); bad <- setdiff(pr[nzchar(pr)], refs)
    if (length(bad)) P <- c(P, sprintf("parent_ref names unknown node(s): %s.", paste(unique(bad), collapse = ", ")))
    if (length(unique(stats::na.omit(suppressWarnings(as.integer(body$grid_row))))) < 2) P <- c(P, "The tree needs at least two levels (grid_row).")
  }
  dp <- body[body$component_type == "data_point", , drop = FALSE]
  if (nrow(dp) && sum(is.finite(suppressWarnings(as.numeric(dp$value_numeric)))) < min(3, nrow(dp))) P <- c(P, "Data points need numeric value_numeric values.")
  if (any(body$component_type == "region_quadrant") && type %in% c("bcg_matrix", "ansoff_matrix", "porters_generic_strategies", "stakeholder_analysis")) {
    q <- unique(stats::na.omit(as.character(body$quadrant_position))); if (length(q) < 4) P <- c(P, "All four quadrant_position values (top_left, top_right, bottom_left, bottom_right) are needed.")
  }
  P
}
# parse_fn(text) -> components df; call_fn(prompt) -> text. Returns the (possibly repaired) text with attribute
# "hub_problems" (character, empty when clean) and "hub_repaired" (TRUE when a repair call was made).
hub_validate_repair <- function(text, type, prompt, parse_fn, call_fn, progress = NULL) {
  chk <- function(t) tryCatch(hub_validate_components(parse_fn(t), type), error = function(e) paste("The reply could not be read:", conditionMessage(e)))
  p1 <- chk(text); repaired <- FALSE
  if (length(p1)) {
    if (is.function(progress)) progress(sprintf("Checking the reply: %d problem(s) found, asking Claude to repair it once...", length(p1)))
    fix <- tryCatch(hub_quiet(call_fn(paste0(prompt, "\n\nYOUR PREVIOUS REPLY HAD THESE PROBLEMS:\n- ", paste(p1, collapse = "\n- "),
                                   "\n\nHere is that reply:\n", text, "\n\nReturn the complete corrected reply in the same format, from the metadata lines on."))), error = function(e) NULL)
    if (!is.null(fix) && nzchar(as.character(fix))) { p2 <- chk(fix); if (length(p2) <= length(p1)) { text <- fix; p1 <- p2; repaired <- TRUE } }
  }
  attr(text, "hub_problems") <- p1; attr(text, "hub_repaired") <- repaired; text
}
hub_problems_ui <- function(p, repaired = FALSE) {
  if (!length(p)) return(if (repaired) htmltools::div(class = "status-success", htmltools::tags$i(class = "fa fa-check-circle"), " The reply was repaired automatically and now passes every check.") else NULL)
  htmltools::div(class = "status-warning", style = "margin-top:6px;", htmltools::tags$b("Quality check: "), sprintf("%d problem(s) remain after %s. Fix them in the text box before saving:", length(p), if (repaired) "one automatic repair" else "checking"),
                 htmltools::tags$ul(lapply(p, htmltools::tags$li)))
}

# A quick filter for card pages (handbooks, overview cards, guides): hides cards whose text does not contain the query.
hub_card_filter_ui <- function(id, placeholder = "Filter the cards (e.g. graph, negotiation, O(log n))") {
  htmltools::div(style = "margin:4px 0 10px", htmltools::tags$input(id = id, type = "search", class = "form-control", placeholder = placeholder, style = "max-width:520px",
    oninput = "var q=this.value.toLowerCase(),root=this.closest('.tab-pane')||document;root.querySelectorAll('.hb-card,.td-guide-card,.box').forEach(function(c){if(c.contains(this))return;var b=c.closest('.col-sm-6,.col-sm-4,.col-sm-3')||c;b.style.display=(!q||c.textContent.toLowerCase().indexOf(q)>=0)?'':'none';},this);"))
}

# Quality checks for the Knowledge and Technical Designs Generate tabs (R11), used with hub_gate().
# 1.4.21: the same quality checks for replies PASTED into Bulk Import or Add Single (they skip the Generate tab's gate).
# Shown in the Parse & Preview dialog as a note that does not block the upload. `inserts`: the rows the dry run caught.
hub_preview_checks <- function(suite, inserts, text = "") {
  P <- character(0)
  for (it in inserts) {
    r <- it$rows; if (!is.data.frame(r) || !nrow(r)) next
    if (all(c("diagram_type", "diagram_id") %in% names(r)) && exists("hub_validate_components")) {
      for (did in unique(as.character(r$diagram_id))) {
        x <- r[as.character(r$diagram_id) == did, , drop = FALSE]
        P <- c(P, tryCatch(hub_validate_components(x, as.character(x$diagram_type[1])), error = function(e) character(0)))
      }
    }
  }
  key <- c(books = "summary", flex = "table", mindmap = "mindmap", kg = "kg", techdesign = "techdesign")[as.character(suite %||% "")]
  if (!is.na(key) && nzchar(text %||% "")) P <- c(P, tryCatch(hub_suite_check(key, text), error = function(e) character(0)))
  unique(P)
}

hub_suite_check <- function(suite, text) {
  B <- if (exists("BNS_ENV")) BNS_ENV else globalenv(); f <- function(n) get(n, envir = B)
  P <- character(0); t <- as.character(text)
  r <- tryCatch(switch(suite,
    summary = { d <- f("parse_summary_text")(t); n <- if (is.data.frame(d)) nrow(d) else length(d$entries %||% list())
      if (n < 3) P <- c(P, sprintf("Only %d summary entries; at least 3 are needed.", n)) },
    table = { d <- f("parse_table_text")(t); n <- if (is.data.frame(d)) length(unique(d$row_index %||% seq_len(nrow(d)))) else length(d$rows %||% list())
      if (n < 2) P <- c(P, sprintf("Only %d table row(s); at least 2 are needed.", n)) },
    mindmap = { d <- f("parse_mindmap_creation_text")(t); n <- nrow(d$nodes)
      if (n < 5) P <- c(P, sprintf("Only %d mind-map node(s); at least 5 are needed.", n))
      if (!is.null(d$truncated_node_id) && nzchar(d$truncated_node_id %||% "")) P <- c(P, sprintf("Node %s is incomplete (the reply was cut off).", d$truncated_node_id))
      bad <- setdiff(d$nodes$parent_node_id, c(d$nodes$node_id, "ROOT", "")); if (length(bad)) P <- c(P, sprintf("Parent id(s) not found: %s.", paste(bad, collapse = ", "))) },
    kg = { d <- f("parse_kg_creation_text")(t); en <- d$entities %||% d$nodes; rl <- d$relationships %||% d$links
      if (is.data.frame(en) && nrow(en) < 5) P <- c(P, sprintf("Only %d entities; at least 5 are needed.", nrow(en)))
      if (is.data.frame(en) && is.data.frame(rl) && nrow(rl)) { ids <- en[[grep("id", names(en))[1]]]; s <- rl[[grep("source", names(rl))[1]]]; g <- rl[[grep("target", names(rl))[1]]]
        bad <- setdiff(c(s, g), ids); if (length(bad)) P <- c(P, sprintf("Relationships point to unknown entities: %s.", paste(head(bad, 5), collapse = ", "))) } },
    techdesign = { d <- f("parse_techdesign_text")(t); w <- d$warnings %||% character(0)
      w <- w[grepl("dropped|without any connection|incomplete", w)]; P <- c(P, w)
      if (nrow(d$steps) < 3) P <- c(P, "Fewer than 3 flow steps."); if (nrow(d$components) < 4) P <- c(P, "Fewer than 4 components.") },
    NULL), error = function(e) P <<- c(P, paste("The reply could not be read:", conditionMessage(e))))
  P
}
# Parse and check a reply, one repair call when it fails, the problems shown as a notification. Returns the text to use.
hub_gate <- function(text, suite, prompt, call_fn, progress = NULL) {
  if (is.null(text) || !nzchar(as.character(text))) return(text)
  p1 <- hub_suite_check(suite, text); if (!length(p1)) return(text)
  if (is.function(progress)) progress(sprintf("Checking the reply: %d problem(s), asking Claude to repair it once...", length(p1)))
  fix <- tryCatch(hub_quiet(call_fn(paste0(prompt, "\n\nYOUR PREVIOUS REPLY HAD THESE PROBLEMS:\n- ", paste(p1, collapse = "\n- "), "\n\nHere is that reply:\n", text,
                                 "\n\nReturn the complete corrected reply in the same format."))), error = function(e) NULL)
  out <- text
  if (!is.null(fix) && nzchar(as.character(fix))) { p2 <- hub_suite_check(suite, fix); if (length(p2) <= length(p1)) { out <- fix; p1 <- p2 } }
  try(if (length(p1)) shiny::showNotification(htmltools::tagList(htmltools::tags$b("Quality check: "), paste(p1, collapse = " ")), type = "warning", duration = 15)
      else shiny::showNotification("The reply was repaired automatically and now passes every check.", type = "message", duration = 6), silent = TRUE)
  out
}
