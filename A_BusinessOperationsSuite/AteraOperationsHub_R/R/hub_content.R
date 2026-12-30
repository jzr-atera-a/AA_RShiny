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
# 1.4.47: tabs shown inside a combined tab use the Content options of that tab (its Setup box holds the only set).
# Before, the Mind Maps & Knowledge Graphs kinds looked for options of their own that were never on the page.
HUB_OPT_OWNER <- list(generate_mindmap = "maps_generate", message_hierarchy = "maps_generate", generate_kg = "maps_generate",
                      edit_mindmap = "maps_edit", edit_kg = "maps_edit")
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
    shiny::div(class = "hub-nsrc", style = "width:190px;margin-top:-6px;",   # 1.4.44: how many URLs (owner, 24 Dec 2026)
      shiny::sliderInput(paste0("hubopt_nsrc__", mid), "Number of URLs", min = 1, max = 8, value = 1, step = 1, ticks = TRUE, width = "180px")),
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
  # 1.4.42: the tab is the module that is making the call. The sidebar value can stay on the Start page (app_home)
  # while another tab is on screen; the source, explanation and LaTeX rules were then silently left out of the prompt.
  d <- shiny::getDefaultReactiveDomain()
  own <- tryCatch(strsplit(d$ns("x"), "-", fixed = TRUE)[[1]], error = function(e) character(0))
  own <- own[own %in% c(HUB_GENERATOR_TABS, HUB_POST_TABS)]
  if (length(own)) { o <- own[[length(own)]]; return(HUB_OPT_OWNER[[o]] %||% o) }
  input <- session$input
  sec <- tryCatch(input$sidebar_menu, error = function(e) NULL) %||% ""
  inner <- tryCatch(input[[paste0("tabs_", sec)]], error = function(e) NULL)
  if (!is.null(inner) && nzchar(inner)) inner else sec
}
# 1.4.21: a stronger model for the Technical Designs group (all its sections, Studio included). Every other tab
# keeps the model saved in the API settings. Change HUB_STRONG_MODEL here, or set options(hub.strong_model = "").
# to switch it off. Repairs and retries in these tabs use the strong model too (same layout rules).
HUB_STRONG_MODEL <- "claude-sonnet-5-5"   # 1.4.46 (owner, 24 Dec 2026): Technical Designs start on Sonnet 5.5 (was Opus 5.5); the Model drop-down still picks any
HUB_STRONG_SECTIONS <- "^sec_td_"
hub_model_for <- function(session, default) {
  if (is.null(session)) return(default)
  # 1.4.22: the Model drop-down of the open tab wins; "App default" falls back to the old rule
  mid <- tryCatch(shiny::isolate(hub_active_tab(session)), error = function(e) "") %||% ""
  pick <- tryCatch(shiny::isolate(session$input[[paste0("hubopt_model__", mid)]]), error = function(e) NULL)
  if (!is.null(pick) && nzchar(pick) && pick %in% names(HUB_MODELS)) return(pick)
  if (!is.null(pick)) return(default)          # the person chose "App default" (or a ChatGPT model: Claude calls keep the default, 1.4.47)
  m <- getOption("hub.strong_model", HUB_STRONG_MODEL)
  if (!nzchar(m %||% "")) return(default)
  sec <- tryCatch(shiny::isolate(session$input$sidebar_menu), error = function(e) NULL) %||% ""
  if (grepl(HUB_STRONG_SECTIONS, sec) || grepl("^techdesign_", mid)) m else default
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
  # 1.4.48: a tab inside a combined tab has its own animation row (its Generate box); the rest is the combined tab's
  own <- tryCatch(strsplit(shiny::getDefaultReactiveDomain()$ns("x"), "-", fixed = TRUE)[[1]], error = function(e) character(0))
  own <- own[own %in% names(HUB_OPT_OWNER)]; am <- if (length(own) && !is.null(input[[paste0("hubopt_anim__", own[[length(own)]])]])) own[[length(own)]] else mid
  list(tab = mid,
       latex = isTRUE(tryCatch(input[[paste0("hubopt_latex__", mid)]], error = function(e) FALSE)) && !mid %in% HUB_POST_TABS,
       sources = !identical(tryCatch(input[[paste0("hubopt_src__", mid)]], error = function(e) TRUE), FALSE),
       n_src = hub_nsrc_value(tryCatch(input[[paste0("hubopt_nsrc__", mid)]], error = function(e) NULL)),
       kind = if (mid %in% HUB_POST_TABS) "post" else "diagram",
       explain = !mid %in% HUB_POST_TABS,                       # 1.4.38: every diagram comes with its explanation
       anim = !identical(tryCatch(input[[paste0("hubopt_anim__", am)]], error = function(e) TRUE), FALSE),
       anim_speed = hub_speed_value(tryCatch(input[[paste0("hubopt_speed__", am)]], error = function(e) NULL)))
}
hub_nsrc_value <- function(x) { v <- suppressWarnings(as.integer(x %||% 1L)); if (length(v) != 1 || is.na(v)) 1L else max(1L, min(8L, v)) }   # 1.4.53: 1-8 for the whole diagram, default 1
hub_speed_value <- function(x) { v <- suppressWarnings(as.numeric(sub("x$", "", as.character(x %||% "1x")))); if (length(v) != 1 || is.na(v) || !v %in% c(.25, .5, 1, 2)) 1 else v }
# 1.4.38: one full-width row right above the Generate button of EVERY Generate tab: Include animation + default speed.
# Global input ids (hubopt_anim__<tab>, hubopt_speed__<tab>), read with the other Content options (hub_active_opts).
hub_anim_row <- function(ns) {
  mid <- sub("-.*$", "", ns("x"))
  shiny::div(class = "hub-anim-row", `data-hub-tab` = mid,
    style = paste0(HUB_FONT_CSS, "display:flex;flex-wrap:wrap;gap:6px 26px;align-items:center;margin:4px 0 12px;padding:8px 14px;border:2px solid #00A39A;border-radius:8px;background:#F4FAF9;"),
    shiny::div(style = "font-weight:700;font-size:15px;color:#002C3C;",
               shiny::checkboxInput(paste0("hubopt_anim__", mid), shiny::tagList(shiny::icon("play-circle"), " Include animation"), value = TRUE, width = "auto")),
    shiny::div(style = "width:260px;", shinyWidgets::sliderTextInput(paste0("hubopt_speed__", mid), "Default speed", choices = c("0.25x", "0.5x", "1x", "2x"), selected = "1x", grid = TRUE, width = "240px")),
    shiny::span(style = "font-size:12px;color:#4A5A63;", "Saved with the diagram. It plays only when Play is pressed."))
}
# the root session's options, from inside any module
hub_opts_now <- function(session = shiny::getDefaultReactiveDomain()) {
  r <- tryCatch(session$rootScope(), error = function(e) session)
  tryCatch(shiny::isolate(hub_active_opts(r)), error = function(e) NULL)
}

# ------------------------------------------------------------------------------------------- 3. prompt rules
HUB_REPUTABLE_HINT <- paste(
  "government and regulators, central banks, stock and derivatives exchanges, universities, peer-reviewed journals,",
  "standards bodies, statistical offices, established publishers and the original author's or organisation's own site")

# 1.4.44: LaTeX ticked = formulas are REQUIRED (owner, 24 Dec 2026). Every diagram has at least one: the rule by which it
# scores, ranks, weights, totals, compares or combines its items, or the standard formula of the method or the domain.
hub_formula_rules <- function() c(
  "FORMULAS (REQUIRED, the person ticked 'Include LaTeX expressions'; never leave this block out and never write NONE):",
  "Give 2 to 6 formulas in LaTeX. Use, in this order: (1) the rule this diagram itself uses to score, rank, weight, total, average, compare or combine its items (for example RPN = S \\times O \\times D, a weighted score \\sum_i w_i s_i, a share p_i = x_i / \\sum x, a difference, a growth rate);",
  "(2) the standard formulas of the method or framework shown; (3) the standard formulas of the subject (finance, statistics, operations, engineering...) that the items depend on.",
  "Each formula must be correct and standard, and its symbols must match the items of THIS diagram. Do not put numbers in a formula unless they are in the body.",
  "After the body (and after the sources block, if any) write exactly:",
  "|||FORMULAS|||",
  "F1 | What it calculates (a few words) | LaTeX without dollar signs, e.g. P = \\frac{H + L + C}{3} | One line: what each symbol means",
  "(one line per formula, fields separated by ' | ', at most 6 lines)")
HUB_EXPLAIN_KEYS <- c(WHAT = "What it shows", HOW = "How to read it", KEY = "Key takeaways", ACTION = "What to do with it", LIMIT = "Limits")
hub_explain_rules <- function() c(
  "EXPLANATION (required, never leave it out): after the body, on new lines, write exactly this block so the reader understands the diagram without other help:",
  "|||EXPLANATION|||",
  "WHAT | One or two sentences: what this diagram shows and why it matters for this topic",
  "HOW | One or two sentences: how to read it (axes, rows, colours, arrows, order)",
  "KEY | First key takeaway, naming the items or figures of THIS diagram",
  "KEY | Second key takeaway",
  "KEY | Third key takeaway",
  "ACTION | One sentence: what to do or decide with it",
  "LIMIT | One sentence: the main assumption, or which figures are illustrative and not measured",
  "(plain text, no markdown; write figures in it only if they are in the body or in a cited source)")
hub_rules_text <- function(latex = FALSE, sources = TRUE, kind = "diagram", explain = kind != "post", n_src = 1L) {
  n_src <- hub_nsrc_value(n_src)
  out <- c("", "", "=== CONTENT OPTIONS (apply on top of every rule above) ===",
           # 1.4.48 (owner, 25 Dec 2026): every length limit is a hard maximum
           "LENGTH LIMITS: every word, character, line or item limit given above (words per node, cell, item, description, label ...) is a HARD MAXIMUM, not a target. Count before you reply. Labels and texts drawn inside a diagram must fit their place: prefer short, plain wording. The app counts every value and sends anything longer back to you to shorten.",
           "The app cuts the extra blocks named below off the reply before it reads the body. They are REQUIRED even where a rule above says to return only the body, only JSON, or nothing else. The body itself keeps every format rule above.")
  if (isTRUE(sources)) {
    out <- c(out,
      "SOURCES: use the web search tool to find reputable pages that support the facts, figures, dates and claims in this content.",
      paste0("Prefer ", HUB_REPUTABLE_HINT, ". Never use forums, social media, wikis, Q&A sites, content farms or AI-written aggregators."),
      "Cite only pages you found with the search tool in this conversation. Do not write any URL in the body of the reply, except in a field whose name asks for one (such as [reference_url]); there too only a page the search returned.",
      "In the body, mark a supported item by ending it with (S1), (S2)... Keep every other format rule of the body unchanged.",
      "Never put a mark on a title, a column heading, an axis label, or a figure that is illustrative or was supplied by the person: no source supports those.",
      "Every cited page must be the exact page (not a home page or a search page), open without a login, and be a normal web page where possible (a PDF only when there is no web page).",
      "Do ALL searching first. Write the first line of the body only after the last search: anything written before a search is lost.",
      "Open or read the search result before citing it: the app opens every URL and looks for your quoted sentence, and refuses the source when the page or the sentence is not there.",
      sprintf("After the body, on new lines, write exactly this block with EXACTLY %d source%s%s:", n_src, if (n_src == 1) "" else "s",
              if (n_src >= 2) sprintf(" (from at least %d different sites)", min(n_src, 3L)) else ""),
      "|||SOURCES|||",
      "S1 | Author or organisation | Year | Title of the page or paper | URL | One sentence copied word for word from that page that supports the content | Which items it supports",
      "(one line per source, fields separated by ' | ', nothing after the last source line)")
  } else {
    out <- c(out, "SOURCES: do not write any URL or web address anywhere in the reply. If a reference is asked for, give author, year and title only.")
  }
  if (isTRUE(latex) && kind != "post") {
    out <- c(out,
      hub_formula_rules())
  } else if (kind != "post") {
    out <- c(out, "FORMULAS: write no LaTeX and no formulas block.")
  }
  if (isTRUE(explain) && kind != "post") out <- c(out, hub_explain_rules())
  if (kind == "post") out <- c(out, "Write plain text only: no markdown, no LaTeX.")
  paste(out, collapse = "\n")
}

# ------------------------------------------------------------------------------- reply blocks -> body + extras
hub_split_reply <- function(text) {
  text <- as.character(text %||% "")
  res <- list(body = text, sources = hub_empty_sources(), formulas = hub_empty_formulas(), explanation = hub_empty_explanation())
  if (!nzchar(text)) return(res)
  pos <- regexpr("\\|\\|\\|(SOURCES|FORMULAS|EXPLANATION)\\|\\|\\|", text, perl = TRUE)
  if (pos < 1) return(res)
  res$body <- sub("\\s+$", "", substr(text, 1, pos - 1))
  tail <- substr(text, pos, nchar(text))
  st <- gregexpr("\\|\\|\\|(SOURCES|FORMULAS|EXPLANATION)\\|\\|\\|", tail, perl = TRUE)[[1]]
  parts <- substring(tail, st, c(st[-1] - 1, nchar(tail)))
  for (p in parts) {
    if (startsWith(p, "|||SOURCES|||")) res$sources <- hub_parse_sources(sub("^\\|\\|\\|SOURCES\\|\\|\\|", "", p))
    if (startsWith(p, "|||EXPLANATION|||")) res$explanation <- hub_parse_explanation(sub("^\\|\\|\\|EXPLANATION\\|\\|\\|", "", p))
    if (startsWith(p, "|||FORMULAS|||")) res$formulas <- hub_parse_formulas(sub("^\\|\\|\\|FORMULAS\\|\\|\\|", "", p))
  }
  res
}
hub_empty_sources <- function() data.frame(id = character(0), author = character(0), year = character(0), title = character(0),
                                          url = character(0), quote = character(0), supports = character(0), stringsAsFactors = FALSE)
hub_empty_explanation <- function() data.frame(part = character(0), text = character(0), stringsAsFactors = FALSE)
hub_parse_explanation <- function(x) {
  out <- hub_empty_explanation()
  for (l in .hub_lines(x)) {
    m <- regmatches(l, regexec("^[-*#\\s]*\\**\\[?(WHAT|HOW|KEY|ACTION|LIMIT)\\s*[0-9]*\\]?\\**\\s*[|:]\\s*(.+)$", l, perl = TRUE))[[1]]
    if (length(m) == 3) { t <- trimws(gsub("\\*\\*|^\\||\\|$", "", m[3])); if (nzchar(t)) out[nrow(out) + 1, ] <- list(m[2], t) }
  }
  out
}
# complete enough to show: what it shows, how to read it and one takeaway
hub_explanation_ok <- function(e) is.data.frame(e) && all(c("WHAT", "HOW", "KEY") %in% e$part)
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
  r <- tryCatch(httr::GET(url, httr::timeout(timeout), httr::user_agent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36 AteraHub-source-check"),
                          httr::add_headers(Accept = "text/html,application/xhtml+xml,application/pdf;q=0.9,*/*;q=0.8", `Accept-Language` = "en-GB,en;q=0.9")), error = function(e) e)
  if (inherits(r, "error")) return(list(status = 0L, final_url = url, text = "", error = conditionMessage(r)))
  ct <- tolower(httr::headers(r)[["content-type"]] %||% "")
  txt <- if (grepl("pdf", ct)) "" else tryCatch(httr::content(r, as = "text", encoding = "UTF-8"), error = function(e) "")
  list(status = httr::status_code(r), final_url = r$url %||% url, text = txt %||% "", pdf = grepl("pdf", ct))
}
# 1.4.21: the checks run in the app's own thread, so they have a total time limit (HUB_VERIFY_BUDGET seconds, each page
# at most what is left of it) and a cap on links (HUB_VERIFY_MAX); links not reached are listed as not checked.
HUB_VERIFY_BUDGET <- 40
HUB_VERIFY_MAX <- 8
hub_verify_sources <- function(src, fetcher = hub_fetch, progress = NULL, budget = getOption("hub.verify_budget", HUB_VERIFY_BUDGET),
                               max_links = getOption("hub.verify_max", HUB_VERIFY_MAX), search_urls = NULL) {
  # search_urls (1.4.38): the pages Claude's live web search really returned for this reply (url, title). Many reputable
  # sites (journals, banks, exchanges) answer an automatic check with 401 / 403 / 429 although the page exists; such a page
  # counts only when it is on the trusted list AND the live search returned exactly that address. The check text says so.
  su <- if (is.data.frame(search_urls)) as.character(search_urls$url) else as.character(search_urls %||% character(0))
  .key <- function(u) sub("/+$", "", sub("[?#].*$", "", sub("^https?://(www\\.)?", "", tolower(u))))
  in_search <- function(u) length(su) > 0 && .key(u) %in% .key(su)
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
    if (isTRUE(f$status %in% c(401L, 403L, 405L, 429L, 503L)) && tier == "trusted" && in_search(u) && !sub("^https?://[^/]+", "", sub("[?#].*$", "", u)) %in% c("", "/")) {
      src$ok[i] <- TRUE; src$check[i] <- sprintf("verified by the live web search; the site blocks automatic checks (HTTP %s)", f$status); next }
    if (!isTRUE(f$status >= 200 && f$status < 400)) { src$check[i] <- sprintf("refused: the page did not open (HTTP %s)", f$status); next }
    if (hub_site(hub_host(f$final_url)) != hub_site(hub_host(u))) { src$check[i] <- "refused: the link redirects to another site"; next }
    path <- sub("^https?://[^/]+", "", f$final_url); path <- sub("[?#].*$", "", path)
    if (path %in% c("", "/", "/index.html", "/home")) { src$check[i] <- "refused: the link leads to a home page, not the cited page"; next }
    qf <- if (isTRUE(f$pdf)) NA else hub_quote_found(src$quote[i], f$text)
    if (identical(qf, FALSE)) {
      # the page opened, but its text is built by the browser or the quote was reworded: accept only when the page's own
      # text carries the cited title and the live search returned this address
      tw <- unique(strsplit(.hub_norm(src$title[i]), " ", fixed = TRUE)[[1]]); tw <- tw[nchar(tw) > 3]; pg <- .hub_norm(f$text)
      hit <- length(tw) >= 2 && mean(vapply(tw, function(w) grepl(w, pg, fixed = TRUE), TRUE)) >= 0.8
      if (hit && in_search(u)) { src$ok[i] <- TRUE; src$check[i] <- "verified: page opens and matches the title (exact sentence not found)"; next }
      src$check[i] <- "refused: the quoted sentence is not on the page"; next }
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
hub_extras_put <- function(body, sources, formulas, tab = "", opts = NULL, explanation = hub_empty_explanation()) {
  if (!nrow(sources) && !nrow(formulas) && !NROW(explanation) && !isTRUE(opts$sources) && !isTRUE(opts$latex)) return(invisible(NULL))
  all <- hub_extras_read()
  rec <- list(tab = tab, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S"), key = substr(.hub_norm(body), 1, 4000),
              sources = sources, formulas = formulas, explanation = explanation, opts = opts %||% list())
  all <- c(list(rec), all)[seq_len(min(500L, length(all) + 1L))]
  try(jsonlite::write_json(all, hub_extras_file(), auto_unbox = TRUE, dataframe = "rows", pretty = FALSE), silent = TRUE)
  invisible(rec)
}
.hub_df <- function(x, empty) { if (is.null(x) || !length(x)) return(empty)
  d <- tryCatch(do.call(rbind, lapply(x, function(r) as.data.frame(lapply(r, function(v) if (is.null(v)) NA else v), stringsAsFactors = FALSE))), error = function(e) empty)
  if (is.null(d) || !nrow(d)) empty else d }
# The newest record whose generated text holds the item's title. A field the newest one lacks (a later call without its
# own block) is taken from the next older record of the same title. "Title (v2)" finds the record of "Title".
hub_extras_find <- function(title) {
  t0 <- .hub_norm(title); if (nchar(t0) < 3) return(NULL)
  all <- hub_extras_read(); if (!length(all)) return(NULL)
  for (t in unique(c(t0, .hub_norm(sub("\\s*\\(v[0-9]+\\)\\s*$", "", title))))) {
    if (nchar(t) < 3) next
    hit <- Filter(function(r) grepl(t, r$key %||% "", fixed = TRUE), all); if (!length(hit)) next
    out <- list(sources = hub_empty_sources(), formulas = hub_empty_formulas(), explanation = hub_empty_explanation(), opts = hit[[1]]$opts %||% list(), at = hit[[1]]$at)
    want_src <- !identical(hit[[1]]$opts$sources, FALSE)
    for (r in hit) {
      if (!nrow(out$sources) && want_src) out$sources <- .hub_df(r$sources, hub_empty_sources())
      if (!nrow(out$formulas) && identical(r, hit[[1]])) out$formulas <- .hub_df(r$formulas, hub_empty_formulas())
      if (!nrow(out$explanation)) out$explanation <- .hub_df(r$explanation, hub_empty_explanation())
    }
    return(out)
  }
  NULL
}
# A repair rewrote the text: its extras must be found by the repaired text too.
hub_extras_rekey <- function(old_text, new_text) {
  ko <- substr(.hub_norm(old_text), 1, 4000); kn <- substr(.hub_norm(new_text), 1, 4000); if (identical(ko, kn)) return(invisible(FALSE))
  all <- hub_extras_read(); i <- which(vapply(all, function(r) identical(r$key, ko), TRUE))[1]; if (is.na(i)) return(invisible(FALSE))
  all[[i]]$key <- kn; try(jsonlite::write_json(all, hub_extras_file(), auto_unbox = TRUE, dataframe = "rows", pretty = FALSE), silent = TRUE); invisible(TRUE)
}
# the pages the live web search returned in one reply (blocks of the Messages API)
claude_reply_urls <- function(content) {
  u <- character(0); t <- character(0)
  for (b in content) if (identical(b$type, "web_search_tool_result") && is.list(b$content)) for (r in b$content) if (is.list(r) && !is.null(r$url)) { u <- c(u, as.character(r$url)); t <- c(t, as.character(r$title %||% "")) }
  data.frame(url = u, title = t, stringsAsFactors = FALSE)
}
hub_sources_ok <- function(src) if (is.data.frame(src) && nrow(src) && "ok" %in% names(src)) sum(isTRUE_vec(src$ok)) else 0L
# "(S1)", "(S1, S3)" marks in the body whose source was refused are taken out, so no mark points at nothing.
hub_clean_marks <- function(body, keep) {
  m <- gregexpr("\\s?\\((S[0-9]+(\\s*[,;&]\\s*S[0-9]+)*)\\)", body, perl = TRUE)
  regmatches(body, m) <- lapply(regmatches(body, m), function(v) vapply(v, function(z) {
    ids <- regmatches(z, gregexpr("S[0-9]+", z))[[1]]; k <- ids[ids %in% keep]
    if (length(k)) paste0(if (startsWith(z, " ")) " " else "", "(", paste(k, collapse = ", "), ")") else "" }, "", USE.NAMES = FALSE))
  body
}
# 1.4.43: no source mark on a title, a column heading or an axis label (a mark there reads as if the source backed the
# figures under it). The sources stay listed under the diagram.
hub_clean_heading_marks <- function(body) {
  l <- strsplit(paste(body, collapse = "\n"), "\n", fixed = TRUE)[[1]]
  if (!length(l)) return(body)
  strip <- function(x) gsub("\\s?\\((S[0-9]+(\\s*[,;&]\\s*S[0-9]+)*)\\)", "", x, perl = TRUE)
  start <- grep("^\\s*\\[component_type\\]\\s*:", l)
  if (length(start)) {
    end <- c(start[-1] - 1L, length(l))
    for (i in seq_along(start)) {
      b <- start[i]:end[i]
      type <- tolower(trimws(sub("^[^:]*:", "", l[start[i]])))
      head <- type %in% c("title", "axis", "column_header", "header") || (type == "table_cell" && any(grepl("^\\s*\\[grid_row\\]\\s*:\\s*1\\s*$", l[b])))
      if (head) { k <- b[grepl("^\\s*\\[(label_text|title|axis_label)\\]\\s*:", l[b])]; l[k] <- strip(l[k]) }
    }
  }
  sep <- grep("^\\s*\\|?\\s*:?-{3,}:?\\s*\\|", l)          # markdown tables: the line above |---| is the heading row
  for (k in sep[sep > 1]) l[k - 1L] <- strip(l[k - 1L])
  paste(l, collapse = "\n")
}
# An address in a [reference_url] style field stays only when the live search returned it and the check did not refuse it.
hub_clean_urls <- function(body, allowed = character(0), refused = character(0)) {
  key <- function(u) sub("/+$", "", sub("^https?://(www\\.)?", "", tolower(sub("[.,;]+$", "", u))))
  l <- strsplit(body, "\n", fixed = TRUE)[[1]]; i <- grep("^\\s*\\[?[A-Za-z_ ]*(url|link)\\]?\\s*:\\s*https?://", l, ignore.case = TRUE, perl = TRUE)
  for (k in i) { u <- regmatches(l[k], regexpr("https?://\\S+", l[k])); if (!key(u) %in% key(allowed) || key(u) %in% key(refused)) l[k] <- sub("https?://.*$", "N/A", l[k]) }
  paste(l, collapse = "\n")
}
# The follow-up question when no source passed the check or the explanation is missing (own web search, body untouched).
hub_extras_prompt <- function(body, need_src, need_exp, refused = NULL, first_id = 1L, type = "", title = "", n_src = 2L, need_fm = FALSE) paste0(
  "Below is the content of a finished diagram", if (nzchar(type)) paste0(" (", type, ")") else "", if (nzchar(title)) paste0(' titled "', title, '"') else "",
  ". Do not rewrite it. Return ONLY the block(s) asked for, nothing before or after them.\n\nDIAGRAM CONTENT:\n", substr(body, 1, 9000), "\n",
  if (need_src && !is.null(refused) && NROW(refused)) paste0("\nTHESE SOURCES ARE ALREADY USED OR WERE REFUSED BY THE CHECK, do not use them again:\n", paste(sprintf("- %s (%s)", refused$url, refused$check), collapse = "\n"), "\n") else "",
  if (need_src) sub('S1 \\| Author', paste0('S', first_id, ' | Author'), paste0(hub_rules_text(FALSE, TRUE, "diagram", need_exp, n_src),
    "\nNumber the sources from S", first_id, ". Search several times if needed; choose pages from regulators, statistical offices, universities, standards bodies or the original publisher that open without a login.")) else
  if (need_exp) paste(c("", hub_explain_rules()), collapse = "\n") else "",
  if (need_fm) paste(c("", "", hub_formula_rules()), collapse = "\n") else "")

# The whole step the Claude clients run on each generating call.
# more(prompt, search) -> reply text (attribute claude_search_urls): used up to twice when no source passed the check
# or the explanation is missing. Nothing is dropped silently: refused sources are kept with the reason.
HUB_SOURCE_RETRIES <- 0L   # 1.4.53 (owner 26 Dec 2026): ONE call per diagram - a missing source or explanation is reported, never asked for again
hub_process_reply <- function(text, opts, progress = NULL, fetcher = hub_fetch, more = NULL, search_urls = NULL) {
  options(hub.latex = isTRUE(opts$latex))   # charts drawn from this reply show their formulas only when LaTeX is ticked
  sp <- hub_split_reply(text)
  src <- sp$sources
  want0 <- hub_nsrc_value(opts$n_src); if (nrow(src) > want0) src <- src[seq_len(want0), , drop = FALSE]   # 1.4.53: never more than the slider's number, for the whole diagram
  if (nrow(src)) src <- hub_verify_sources(src, fetcher = fetcher, progress = progress, search_urls = search_urls)
  ex <- sp$explanation; fm <- sp$formulas; tries <- 0L
  repeat {
    want <- hub_nsrc_value(opts$n_src); short <- want - hub_sources_ok(src)   # 1.4.44: ask again until the chosen number pass
    need_src <- isTRUE(opts$sources) && short >= 1L; need_exp <- isTRUE(opts$explain) && !hub_explanation_ok(ex)
    need_fm <- isTRUE(opts$latex) && !isTRUE(opts$kind == "post") && !any(vapply(fm$latex, hub_latex_ok, TRUE))   # 1.4.44: formulas are required
    if (!is.function(more) || tries >= HUB_SOURCE_RETRIES || !(need_src || need_exp || need_fm) || !nzchar(trimws(sp$body))) break
    tries <- tries + 1L
    if (!is.null(progress)) progress(sprintf("%s - asking Claude again (%d of %d)...", paste(c(if (need_src) sprintf("%d of %d sources passed the check", want - short, want), if (need_exp) "The explanation is missing", if (need_fm) "No LaTeX formula came back"), collapse = "; "), tries, HUB_SOURCE_RETRIES))
    nid <- suppressWarnings(max(0L, as.integer(sub("^S", "", src$id)), na.rm = TRUE)) + 1L
    r <- tryCatch(more(hub_extras_prompt(sp$body, need_src, need_exp, if (nrow(src)) src, nid, n_src = max(1L, short), need_fm = need_fm), need_src), error = function(e) { cat("[hub sources] follow-up call failed:", conditionMessage(e), "\n"); NULL })
    if (is.null(r)) break
    s2 <- hub_split_reply(as.character(r))
    if (need_exp && nrow(s2$explanation)) ex <- s2$explanation
    if (need_fm && nrow(s2$formulas)) fm <- s2$formulas
    if (need_src && nrow(s2$sources)) {
      n2 <- s2$sources; n2$id <- paste0("S", seq(nid, length.out = nrow(n2)))
      n2 <- hub_verify_sources(n2, fetcher = fetcher, progress = progress, search_urls = attr(r, "claude_search_urls"))
      src <- if (nrow(src)) rbind(src, n2) else n2
    }
  }
  ok_ids <- if (nrow(src)) src$id[isTRUE_vec(src$ok)] else character(0)
  body <- if (isTRUE(opts$sources) || nrow(src)) hub_clean_marks(sp$body, ok_ids) else sp$body
  body <- hub_clean_heading_marks(body)
  if (isTRUE(opts$sources)) body <- hub_clean_urls(body, c(if (nrow(src)) src$url[isTRUE_vec(src$ok)], if (is.data.frame(search_urls)) search_urls$url), if (nrow(src)) src$url[!isTRUE_vec(src$ok)])
  if (nrow(ex)) ex$text <- hub_clean_marks(ex$text, ok_ids)
  if (nrow(fm)) fm <- fm[vapply(fm$latex, hub_latex_ok, TRUE), , drop = FALSE]
  hub_extras_put(body, src, fm, opts$tab %||% "", opts, ex)
  if (nrow(src)) cat(sprintf("[hub sources] %d of %d verified%s\n", hub_sources_ok(src), nrow(src), paste0("\n   ", src$id, " ", src$url, " - ", src$check, collapse = "")))
  list(body = body, sources = src, formulas = fm, explanation = ex, retries = tries)
}
# What the person is told right after generating (all tabs, both clients).
hub_extras_notice <- function(pr, opts) {
  if (!isTRUE(opts$explain) && !isTRUE(opts$sources) && !isTRUE(opts$latex)) return(invisible(NULL))
  n <- hub_sources_ok(pr$sources)
  if (isTRUE(opts$sources) && n < 1L)
    try(shiny::showNotification(paste0("No source passed the app's check after ", 1L + (pr$retries %||% 0L), " attempt(s). The diagram says so in its caption; press 'Find verified sources and explanation' under it to try again."), type = "warning", duration = 20), silent = TRUE)
  if (isTRUE(opts$latex) && !isTRUE(opts$kind == "post") && !NROW(pr$formulas))
    try(shiny::showNotification(paste0("Claude returned no usable LaTeX formula after ", 1L + (pr$retries %||% 0L), " attempt(s). Generate again, or press 'Find verified sources, formulas and explanation' under the diagram."), type = "warning", duration = 20), silent = TRUE)
  if (isTRUE(opts$explain) && !hub_explanation_ok(pr$explanation))
    try(shiny::showNotification("The explanation is incomplete. Press 'Find verified sources, formulas and explanation' under the diagram to write it.", type = "warning", duration = 20), silent = TRUE)
  invisible(NULL)
}

# --------------------------------------------------------------------------------------------------- 6. caption
HUB_ABOUT <- new.env(parent = emptyenv())   # about(type label or key) -> the app's own one-line description (R/hub_directory.R)
hub_explanation_html <- function(ex, about = "") {
  own <- is.data.frame(ex) && nrow(ex) > 0
  if (!own && !nzchar(about)) return("")
  row <- function(lab, txt) sprintf('<div style="margin:5px 0;"><span style="font-weight:700;color:#00695C;">%s.</span> %s</div>', hub_esc(lab), txt)
  g <- function(k) ex$text[ex$part == k]
  inner <- if (own) paste0(
    if (length(g("WHAT"))) row(HUB_EXPLAIN_KEYS[["WHAT"]], hub_esc(paste(g("WHAT"), collapse = " "))) else if (nzchar(about)) row(HUB_EXPLAIN_KEYS[["WHAT"]], hub_esc(about)) else "",
    if (length(g("HOW"))) row(HUB_EXPLAIN_KEYS[["HOW"]], hub_esc(paste(g("HOW"), collapse = " "))) else "",
    if (length(g("KEY"))) paste0('<div style="margin:5px 0;"><span style="font-weight:700;color:#00695C;">', HUB_EXPLAIN_KEYS[["KEY"]], '.</span><ul style="margin:3px 0 3px 20px;padding:0;">', paste0("<li>", hub_esc(g("KEY")), "</li>", collapse = ""), "</ul></div>") else "",
    if (length(g("ACTION"))) row(HUB_EXPLAIN_KEYS[["ACTION"]], hub_esc(paste(g("ACTION"), collapse = " "))) else "",
    if (length(g("LIMIT"))) row(HUB_EXPLAIN_KEYS[["LIMIT"]], hub_esc(paste(g("LIMIT"), collapse = " "))) else "") else
    row("About this type of diagram", hub_esc(about))
  paste0('<div class="hub-explain" style="margin-top:10px;padding:12px 16px;background:', HUB_PANEL, ';border:1px solid ', HUB_LINE, ';border-left:4px solid #008A82;border-radius:8px;font-size:13.5px;line-height:1.5;color:', HUB_INK, ';">',
         '<div style="font-weight:700;font-size:14.5px;margin-bottom:4px;">Explanation</div>', inner, "</div>")
}
# shown when sources were wanted and none passed: the reason per link, never silence
hub_no_source_html <- function(extras) {
  src <- extras$sources; asked <- isTRUE(as.logical(extras$opts$sources %||% FALSE))
  box <- function(b, t) paste0('<div class="hub-nosource" style="margin-top:8px;padding:8px 12px;border:1px solid #E6C35C;border-left:4px solid #E67E22;border-radius:8px;background:#FFF8E1;color:#5B3A00;font-size:12px;"><b>', b, "</b> ", t, "</div>")
  if (is.null(extras)) return(box("No source is stored with this diagram.", "Its figures have not been checked against any page."))   # 1.4.41: never silence
  if (!asked && !NROW(src)) return("")
  why <- if (NROW(src) && "check" %in% names(src)) paste0("<ul style=\"margin:3px 0 0 18px;padding:0;\">", paste0("<li>", hub_esc(hub_host(src$url)), ": ", hub_esc(src$check), "</li>", collapse = ""), "</ul>") else ""
  paste0('<div class="hub-nosource" style="margin-top:8px;padding:8px 12px;border:1px solid #E6C35C;border-left:4px solid #E67E22;border-radius:8px;background:#FFF8E1;color:#5B3A00;font-size:12px;">',
         "<b>No verified source yet.</b> Every link found was refused by the app\u2019s check, so none is shown as a source.", why, "</div>")
}
hub_caption_html <- function(type, title, extras = NULL, show_sources = TRUE, about = "") {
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
      sprintf('<div title="%s">[%s] %s</div>', hub_esc_attr(src_ok$check[i] %||% ""), hub_esc(src_ok$id[i]),
              sub(hub_esc(src_ok$url[i]), sprintf('<a href="%s" target="_blank" rel="noopener" style="color:#2E86C1;">%s</a>', hub_esc_attr(src_ok$url[i]), hub_esc(src_ok$url[i])), hub_esc(ref), fixed = TRUE))
    }, ""), collapse = ""), '<div style="font-size:11px;">Checked by the app on ', hub_esc(sub("^0", "", format(as.Date(substr(extras$at %||% as.character(Sys.Date()), 1, 10)), "%d %B %Y"))), '. ', paste(sprintf("%s: %s", hub_esc(src_ok$id), hub_esc(sub("^verified:? ?", "", as.character(src_ok$check %||% "verified")))), collapse = "; "), '.</div></div>') else if (show_sources) hub_no_source_html(extras) else ""
  paste0('<div class="hub-caption" style="', HUB_FONT_CSS, 'margin-top:12px;padding-top:8px;border-top:1px solid ', HUB_LINE, ';">',
         hub_explanation_html(extras$explanation, about), fm_html, src_html,
         '<div style="font-size:11px;color:', HUB_MUTED, ';margin-top:6px;"><b>', hub_esc(type), '</b> &middot; ', hub_esc(title), '</div></div>')
}
isTRUE_vec <- function(x) !is.na(x) & (x == TRUE | x == "TRUE" | x == "true")

# ------------------------------------------------------------------------------------- 7. names and folders
# 1.4.43: a saved HTML page carries its own icon font; the app's relative "../webfonts/..." address does not exist
# next to a saved file, so the icon before a heading showed as blank.
hub_inline_fa <- function(html) {
  html <- paste(html, collapse = "\n")
  if (!grepl('class="[^"]*\\bfa(-[a-z0-9-]+|s|r|b)?\\b', html)) return(html)
  dir <- system.file("fontawesome/webfonts", package = "fontawesome")
  fonts <- c("fa-solid-900", if (grepl('\\bfa-brands\\b|\\bfab\\b', html)) "fa-brands-400", if (grepl('\\bfa-regular\\b|\\bfar\\b', html)) "fa-regular-400")
  for (n in fonts) {
    f <- file.path(dir, paste0(n, ".woff2")); if (!nzchar(dir) || !file.exists(f)) next
    uri <- paste0('url("data:font/woff2;base64,', gsub("\n", "", openssl::base64_encode(readBin(f, "raw", file.size(f)))), '")')
    html <- gsub(sprintf('url\\(["\']?[^)"\']*%s\\.woff2[^)"\']*["\']?\\)', n), uri, html)
  }
  html
}

# 1.4.43: "Title: My chart" typed into the title box is the title "My chart".
hub_clean_title <- function(x) trimws(sub("^\\s*((diagram|chart)\\s+)?title\\s*[:\u2013-]\\s+", "", as.character(x %||% ""), ignore.case = TRUE))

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
  ty <- content_safe_name(type, 50); ti <- content_safe_name(hub_clean_title(title), 110)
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
# 1.4.38 safety net: nothing Claude wrote is lost. Any list item, sub text or subtitle that a renderer did not draw is shown
# in cards right under the drawing (Five Forces and McKinsey 7S, for example, draw only the name of each part).
hub_squash <- function(x) { x <- gsub("<[^>]+>", "", as.character(x)); for (z in list(c("&amp;", "&"), c("&lt;", "<"), c("&gt;", ">"), c("&quot;", '"'), c("&#39;", "'"))) x <- gsub(z[1], z[2], x, fixed = TRUE)
  tolower(gsub("[^[:alnum:]]", "", hub_strip_marks(x))) }
hub_complete_visual <- function(vis, df) {
  if (inherits(vis, "htmlwidget") || !is.data.frame(df) || !nrow(df) || !all(c("label_text", "sub_text", "items_packed", "component_type") %in% names(df))) return(vis)
  html <- paste(as.character(vis), collapse = "\n"); have <- hub_squash(html)
  real <- function(x) { x <- as.character(x); !is.na(x) & nzchar(trimws(x)) & !toupper(trimws(x)) %in% c("N/A", "NA", "NONE") }
  gone <- function(x) { q <- hub_squash(x); nchar(q) > 2 && !grepl(substr(q, 1, 24), have, fixed = TRUE) }
  sub_t <- ""; cards <- character(0); done <- character(0)
  nocards <- grepl('data-v4-nocards="1"', html, fixed = TRUE)   # 1.4.59: the items are the drawing's own data (readings, counts, ratings)
  for (i in seq_len(nrow(df))) {
    st <- if (real(df$sub_text[i]) && gone(df$sub_text[i])) as.character(df$sub_text[i]) else ""
    if (identical(as.character(df$component_type[i]), "title")) { if (nzchar(st)) sub_t <- st; next }
    if (nocards) next
    lab <- if (real(df$label_text[i])) as.character(df$label_text[i]) else ""
    raw <- if (real(df$items_packed[i])) trimws(unlist(strsplit(as.character(df$items_packed[i]), "\\|\\|\\|(SSITEM|DIAGITEM)\\|\\|\\|", perl = TRUE))) else character(0)
    raw <- raw[nzchar(raw)]; miss <- raw[vapply(raw, function(z) gone(hub_item_parse(z)$label), TRUE)]
    if (!length(miss) && !nzchar(st)) next
    kd <- paste(hub_squash(lab), hub_squash(st), hub_squash(paste(miss, collapse = " "))); if (kd %in% done) next; done <- c(done, kd)   # 1.4.41: the x and y rows of one point give one card
    it <- if (length(miss)) hub_items(paste(miss, collapse = "|||DIAGITEM|||"), group = lab) else character(0)
    cards <- c(cards, sprintf('<div style="flex:1 1 230px;min-width:210px;border:1px solid %s;border-top:4px solid %s;border-radius:10px;padding:10px 12px;background:#fff;"><div style="font-weight:700;color:%s;font-size:13.5px;margin-bottom:4px;">%s</div>%s%s</div>',
      HUB_LINE, HUB_PAL[length(cards) %% length(HUB_PAL) + 1], HUB_INK, hub_esc(if (nzchar(lab)) lab else "Detail"),
      if (nzchar(st)) sprintf('<div style="font-size:12.5px;color:%s;">%s</div>', HUB_MUTED, hub_esc(st)) else "",
      if (length(it)) paste0('<ul style="margin:4px 0 0 16px;padding:0;font-size:12.5px;color:', HUB_INK, ';">', paste0("<li>", hub_esc(it), "</li>", collapse = ""), "</ul>") else ""))
  }
  if (!nzchar(sub_t) && !length(cards)) return(vis)
  htmltools::HTML(paste0(if (nzchar(sub_t)) sprintf('<div class="hub-subtitle" style="font-size:14px;color:%s;margin:2px 0 6px;">%s</div>', HUB_MUTED, hub_esc(sub_t)) else "", html,
    if (length(cards)) paste0('<div class="hub-details" style="margin-top:10px;"><div style="font-weight:700;color:', HUB_INK, ';font-size:14px;margin-bottom:6px;">Main points of each part</div><div style="display:flex;flex-wrap:wrap;gap:10px;">', paste(cards, collapse = ""), "</div></div>") else ""))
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
  lab <- as.character(body$label_text); long <- which(nchar(lab) > 110 & !body$component_type %in% c("table_cell", "insight", "governing_thought", "evidence", "argument", "bullet_list_item", "leverage", "annotation"))   # sentences by design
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
  if (type == "scatter_plot") {   # 1.4.38: x and y pairs, at least 5 of them, each with its name
    ax <- tolower(as.character(dp$value_axis)); v <- suppressWarnings(as.numeric(dp$value_numeric)); k <- intersect(dp$sequence_order[ax %in% "x" & is.finite(v)], dp$sequence_order[ax %in% "y" & is.finite(v)])
    if (length(k) < 5) P <- c(P, sprintf("Only %d complete data point(s) (an x and a y value with the same sequence_order); at least 5 are needed. Search the web for the missing figures; use another reputable publisher or a clearly named proxy index when the first one has none.", length(k)))
    lb <- as.character(dp$label_text[ax %in% "x"]); if (length(k) >= 5 && mean(!is.na(lb) & nzchar(lb) & !toupper(lb) %in% c("N/A", "NA")) < 0.8) P <- c(P, "The x blocks need label_text: the name of each point.")
  }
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
    # missing data points need research, not reformatting: that repair keeps the web search (never invented figures)
    # 1.4.41: a reply with no readable content is not repaired but written again, WITH the web search, the sources and the
    # explanation. (Before, that second call had none of them: figures from memory, no link, no explanation, no warning.)
    empty <- any(grepl("^No component blocks|could not be read", p1)); needs_data <- empty || any(grepl("data point", p1, ignore.case = TRUE)); run <- if (needs_data) force else hub_quiet
    fix <- tryCatch(run(call_fn(if (empty) paste0(prompt, "\n\nWrite the complete reply in one piece AFTER your last web search, starting with the metadata lines. A previous attempt had no readable content.") else paste0(prompt, "\n\nYOUR PREVIOUS REPLY HAD THESE PROBLEMS:\n- ", paste(p1, collapse = "\n- "),
                                   "\n\nHere is that reply:\n", text, "\n\nReturn the complete corrected reply in the same format, from the metadata lines on."))), error = function(e) NULL)
    if (!is.null(fix) && nzchar(as.character(fix))) { p2 <- chk(fix); if (length(p2) <= length(p1)) { if (!needs_data) try(hub_extras_rekey(text, fix), silent = TRUE); text <- fix; p1 <- p2; repaired <- TRUE } }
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
  fix <- NULL   # 1.4.53: ONE call per diagram - no automatic repair call; the problems are shown and you decide
  if (FALSE) fix <- tryCatch(hub_quiet(call_fn(paste0(prompt, "\n\nYOUR PREVIOUS REPLY HAD THESE PROBLEMS:\n- ", paste(p1, collapse = "\n- "), "\n\nHere is that reply:\n", text,
                                 "\n\nReturn the complete corrected reply in the same format."))), error = function(e) NULL)
  out <- text
  if (!is.null(fix) && nzchar(as.character(fix))) { p2 <- hub_suite_check(suite, fix); if (length(p2) <= length(p1)) { try(hub_extras_rekey(text, fix), silent = TRUE); out <- fix; p1 <- p2 } }
  try(if (length(p1)) shiny::showNotification(htmltools::tagList(htmltools::tags$b("Quality check: "), paste(p1, collapse = " ")), type = "warning", duration = 15)
      , silent = TRUE)
  out
}


# ============================================================================================================
# 1.4.38: the footer every visual of the app gets: caption (explanation, formulas, verified sources, type and title) and
# the button that finds verified sources and writes the explanation for ANY visual, also one made long ago.
# ============================================================================================================
hub_about <- function(type) { f <- HUB_ABOUT$fn; if (is.function(f)) tryCatch(f(type), error = function(e) "") else "" }
hub_enrich_button <- function(extras) {
  full <- hub_sources_ok(extras$sources) > 0 && hub_explanation_ok(extras$explanation) && NROW(extras$formulas) > 0
  sprintf(paste0('<div class="hub-enrich" data-bos-skip="1" data-html2canvas-ignore="true" style="margin-top:10px;"><button type="button" class="btn btn-sm %s" onclick="hubEnrich(this)">',
                 '<i class="fa fa-magnifying-glass"></i> %s</button> <span class="hub-enrich-msg" style="font-size:12px;color:#4A5A63;">%s</span></div>'),
          if (full) "btn-default" else "btn-warning", if (full) "Look for sources, formulas and rewrite the explanation" else "Find verified sources, formulas and explanation",
          if (full) "" else "One Claude call with web search. The app checks every link, then saves the result with the diagram.")
}
hub_extras_for <- function(item_id = "", title = "", api = NULL) {
  a <- api %||% tryCatch(shiny::getDefaultReactiveDomain()$userData$bns$api, error = function(e) NULL)
  ex <- tryCatch(if (nzchar(item_id %||% "") && !is.null(a) && is.function(a$hub_extras_load)) a$hub_extras_load(item_id) else NULL, error = function(e) NULL)
  lo <- tryCatch(hub_extras_find(title), error = function(e) NULL)
  if (is.null(ex)) return(lo)
  if (!is.null(lo)) {   # an old BigQuery row without explanation: the local record of the same title fills it
    if (!NROW(ex$explanation)) ex$explanation <- lo$explanation
    if (hub_sources_ok(ex$sources) < 1L && hub_sources_ok(lo$sources) > 0L) ex$sources <- lo$sources
  }
  ex
}
# HTML of the footer. `key`: the item id in BigQuery ("" = the title is the key).
hub_visual_foot <- function(type, title, extras = NULL, key = "", suite = "", about = hub_about(type)) paste0(
  '<div class="hub-foot" data-foot-type="', hub_esc_attr(type), '" data-foot-title="', hub_esc_attr(title), '" data-foot-key="', hub_esc_attr(key), '" data-foot-suite="', hub_esc_attr(suite), '">',
  hub_caption_html(type, title, extras, about = about), hub_enrich_button(extras), "</div>")
# For drawings outside the standard wrapper (Strategy Canvases, funding diagrams)
hub_visual_foot_ui <- function(type, title, suite = "") {
  if (!nzchar(title %||% "")) return(NULL)
  ex <- hub_extras_for(title, title)
  htmltools::HTML(hub_visual_foot(type, title, ex, key = title, suite = suite))
}
# A stand-alone saved page with the caption (explanation, sources) before </body>, without the on-screen button
hub_page_with_foot <- function(html, type, title) {
  ex <- hub_extras_for(title, title); cap <- hub_caption_html(type, title, ex, about = hub_about(type))
  if (grepl("</body>", html, fixed = TRUE)) sub("</body>", paste0(gsub("\\", "\\\\", cap, fixed = TRUE), "</body>"), html, fixed = FALSE) else paste0(html, cap)
}
# Give the newest record of `body` a title it does not contain (canvases: area / project / focus), and store it in BigQuery.
hub_extras_tag <- function(body, title, suite = "", save = TRUE, session = shiny::getDefaultReactiveDomain()) {
  all <- hub_extras_read(); k <- substr(.hub_norm(body), 1, 4000)
  i <- which(vapply(all, function(r) nzchar(r$key %||% "") && startsWith(k, substr(r$key, 1, 400)), TRUE))[1]
  if (is.na(i) || !nzchar(title %||% "")) return(invisible(FALSE))
  all[[i]]$key <- paste(.hub_norm(title), all[[i]]$key)
  try(jsonlite::write_json(all, hub_extras_file(), auto_unbox = TRUE, dataframe = "rows", pretty = FALSE), silent = TRUE)
  if (save) hub_extras_persist(title, title, suite, session)
  invisible(TRUE)
}
hub_extras_persist <- function(item_id, title, suite, session = shiny::getDefaultReactiveDomain()) {
  a <- tryCatch((tryCatch(session$rootScope(), error = function(e) session))$userData$bns$api, error = function(e) NULL)
  if (is.null(a) || !isTRUE(a$bq_authenticated)) return(invisible(FALSE))
  ex <- hub_extras_find(title); if (is.null(ex)) return(invisible(FALSE))
  tryCatch(a$hub_extras_write(list(a$hub_extras_row(item_id, suite, title, ex))), error = function(e) cat("[hub extras]", conditionMessage(e), "\n")); invisible(TRUE)
}
# The button's work: what the visual says (its own text, sent by the browser) -> sources + explanation, checked and stored.
hub_enrich_run <- function(text, type, title, key, suite, api, progress = NULL, fetcher = hub_fetch, old = NULL) {
  body <- paste0(title, "\n", text)
  opts <- list(sources = TRUE, latex = TRUE, explain = TRUE, tab = "enrich", n_src = old$opts$n_src %||% 2L, anim = old$opts$anim %||% TRUE, anim_speed = old$opts$anim_speed %||% 1)
  more <- function(p, search) api$call_claude_base(p, NULL, progress, NULL, if (isTRUE(search)) list(claude_tool_search(8L)) else NULL, "")
  r <- more(hub_extras_prompt(body, TRUE, TRUE, type = type, title = title, n_src = opts$n_src, need_fm = TRUE), TRUE)   # 1.4.44: formulas too
  pr <- hub_process_reply(paste0(body, "\n", as.character(r)), opts, progress = progress, fetcher = fetcher, more = more, search_urls = attr(r, "claude_search_urls"))
  hub_extras_find(title)
}
claude_tool_search <- function(n) list(type = "web_search_20250305", name = "web_search", max_uses = as.integer(n))
# 1.4.86 (owner, 30 Dec 2026): "LaTeX formulas" ticked and the visual has none (a built-in design, or a reply that came
# back without them): ONE quick call for the formulas only - no web search, so it takes seconds, not minutes. The
# formulas join what is stored for the visual (its sources and explanation stay as they are).
hub_formulas_prompt <- function(body, type = "", title = "") paste0(
  "Here is a diagram", if (nzchar(type)) paste0(" of the type '", type, "'"), if (nzchar(title)) paste0(" titled '", title, "'"), ":\n\n", substr(body, 1, 9000), "\n\n",
  paste(hub_formula_rules(), collapse = "\n"), "\nWrite NOTHING else: no body, no sources, no explanation - only the |||FORMULAS||| block.")
hub_formulas_run <- function(text, type, title, call_fn) {
  body <- paste0(title, "\n", text)
  for (k in 1:2) {
    r <- as.character(call_fn(hub_formulas_prompt(body, type, title)))
    if (!grepl("|||FORMULAS|||", r, fixed = TRUE)) r <- paste0("|||FORMULAS|||\n", r)
    fm <- hub_split_reply(paste0("x\n", r))$formulas
    fm <- fm[vapply(fm$latex, hub_latex_ok, TRUE), , drop = FALSE]
    if (nrow(fm)) break
  }
  if (!nrow(fm)) return(NULL)
  old <- hub_extras_find(title)
  ex <- list(sources = old$sources %||% hub_empty_sources(), formulas = fm, explanation = old$explanation %||% hub_empty_explanation(),
             opts = c(old$opts %||% list(), list(latex = TRUE)))
  hub_extras_put(body, ex$sources, fm, tab = "formulas", opts = ex$opts, explanation = ex$explanation)
  hub_extras_find(title)
}
hub_enrich_wire <- function(input, session) {
  shiny::observeEvent(input$hub_formulas, {   # 1.4.86: formulas only (LaTeX ticked, the visual had none)
    m <- input$hub_formulas; api <- session$userData$bns$api
    done <- function(html = "", msg = "", cls = "err") session$sendCustomMessage("hub-enrich-done", list(nonce = m$nonce, html = html, msg = msg, cls = cls))
    if (is.null(api) || !isTRUE(api$claude_authenticated)) return(done(msg = "LaTeX formulas: Claude is not connected yet (API Settings)."))
    if (nchar(trimws(m$text %||% "")) < 20) return(done(msg = "The drawing has no text to work from."))
    key <- if (nzchar(m$key %||% "")) m$key else m$title
    res <- tryCatch(hub_formulas_run(substr(m$text, 1, 9000), m$type %||% "", m$title, function(p) api$call_claude_base(p, 4000, NULL, NULL, NULL, "")), error = function(e) e)
    if (inherits(res, "error")) return(done(msg = paste("LaTeX formulas not added:", conditionMessage(res))))
    if (is.null(res) || !NROW(res$formulas)) return(done(msg = "LaTeX formulas: Claude gave no usable formula; press the button to try again."))
    if (isTRUE(api$bq_authenticated)) try(api$hub_extras_write(list(api$hub_extras_row(key, m$suite %||% "", m$title, res))), silent = TRUE)
    cat(sprintf("[LaTeX] %d formula(s) added to '%s'\n", NROW(res$formulas), m$title))
    done(hub_visual_foot(m$type %||% "", m$title, res, key, m$suite %||% ""), sprintf("%d LaTeX formula(s) added.", NROW(res$formulas)), "ok")
  }, ignoreInit = TRUE)
  shiny::observeEvent(input$hub_enrich, {
    m <- input$hub_enrich; api <- session$userData$bns$api
    done <- function(html = "", msg = "", cls = "err") session$sendCustomMessage("hub-enrich-done", list(nonce = m$nonce, html = html, msg = msg, cls = cls))
    if (is.null(api) || !isTRUE(api$claude_authenticated)) return(done(msg = "Claude is not connected yet: API Settings."))
    if (nchar(trimws(m$text %||% "")) < 20) return(done(msg = "The drawing has no text to work from."))
    key <- if (nzchar(m$key %||% "")) m$key else m$title
    res <- tryCatch(shiny::withProgress(message = "Finding and checking sources...", value = 0.3, {
      old <- hub_extras_for(key, m$title, api)
      ex <- hub_enrich_run(substr(m$text, 1, 9000), m$type %||% "", m$title, key, m$suite %||% "", api, progress = function(x) shiny::setProgress(detail = x), old = old)
      if (!is.null(ex) && isTRUE(api$bq_authenticated)) api$hub_extras_write(list(api$hub_extras_row(key, m$suite %||% "", m$title, ex)))
      ex }), error = function(e) e)
    if (inherits(res, "error")) return(done(msg = paste("Not finished:", conditionMessage(res))))
    n <- hub_sources_ok(res$sources)
    done(hub_visual_foot(m$type %||% "", m$title, res, key, m$suite %||% ""), if (n) sprintf("%d verified source(s) added.", n) else "No source passed the check; the reasons are listed.", if (n) "ok" else "err")
  }, ignoreInit = TRUE)
}
# Studios (Infographic, Market Matrix): their pipeline makes many calls with its own evidence search. Those calls run without
# the general rules (no double search); the finished piece then gets ONE explanation and its own checked sources.
hub_studio_run <- function(type, fn, api, ...) {
  opts <- hub_opts_now(); args <- list(...)
  if ("n_src" %in% names(formals(fn)) && is.null(args$n_src)) args$n_src <- hub_nsrc_value(opts$n_src)   # 1.4.53: the slider, for the whole piece
  d <- hub_quiet(do.call(fn, c(list(api), args))); ti <- as.character(d$meta$title %||% "")
  if (FALSE) tryCatch({   # 1.4.53: no second call - the studio's own single call carries its sources
    more <- function(p, search) api$call_claude_base(p, NULL, NULL, NULL, if (isTRUE(search)) list(claude_tool_search(8L)) else NULL, "")
    sec <- d$sections %||% list(rows = d$rows, cols = d$cols)
    body <- paste0(ti, "\n", paste(utils::head(unlist(sec, use.names = FALSE), 400), collapse = " | "))
    hub_extras_notice(hub_process_reply(body, opts, more = more), opts)
  }, error = function(e) cat("[hub studio] sources and explanation not added:", conditionMessage(e), "\n"))
  d
}
# A diagram that another service wrote (ChatGPT tab): Claude finds the sources and writes the explanation for it.
hub_attach_extras <- function(code, title, type, suite = "", session = shiny::getDefaultReactiveDomain()) {
  root <- tryCatch(session$rootScope(), error = function(e) session); opts <- hub_opts_now(session); api <- tryCatch(root$userData$bns$api, error = function(e) NULL)
  if (is.null(opts) || is.null(api) || !isTRUE(api$claude_authenticated)) return(invisible(FALSE))
  more <- function(p, search) api$call_claude_base(p, NULL, NULL, NULL, if (isTRUE(search)) list(claude_tool_search(8L)) else NULL, "")
  txt <- paste(title, trimws(gsub("\\s+", " ", gsub("<[^>]+>", " ", code))), sep = "\n")
  pr <- hub_process_reply(txt, opts, more = more); hub_extras_notice(pr, opts); hub_extras_persist(title, title, suite, session); invisible(TRUE)
}

# ---- 1.4.48 (owner, 25 Dec 2026): Claude must respect every length limit - no text cut with "..." -------------------
# 1) The drawing helpers report each text they had to shorten (hub_cut_note). 2) After Claude replies, the app draws the
# reply once in memory; every shortened text goes back to Claude with the room it has, and the shorter wording replaces
# it in the reply (hub_fit_reply). 3) Tabs with a stated limit (words per node, cell, item ...) count the words of each
# field and ask the same way (hub_fit_words). Two rounds at most; what still does not fit is reported, never hidden.
.hub_cuts <- new.env()
hub_cut_note <- function(text, chars) {
  if (!isTRUE(.hub_cuts$on)) return(invisible())
  t <- trimws(gsub("\\s+", " ", as.character(text %||% ""))); if (!nzchar(t)) return(invisible())
  .hub_cuts$list[[t]] <- min(chars, .hub_cuts$list[[t]] %||% Inf); invisible()
}
hub_cuts_of <- function(expr) {
  .hub_cuts$on <- TRUE; .hub_cuts$list <- list(); on.exit({ .hub_cuts$on <- FALSE })
  tryCatch(force(expr), error = function(e) NULL)
  .hub_cuts$list
}
# items: named list text -> limit; unit "characters" or "words". ask(prompt) returns Claude's reply text.
hub_shorten_ask <- function(items, unit, ask) {
  if (!length(items)) return(list())
  lst <- paste(sprintf('%d. (max %d %s) "%s"', seq_along(items), as.integer(unlist(items)), unit, names(items)), collapse = "\n")
  pr <- paste0("Some texts you wrote are too long for the space they have in the diagram. Rewrite EACH one so it fits its limit, ",
               "keeping its meaning, facts, numbers and names. The limit is a hard maximum: count before you answer.\n\n", lst,
               "\n\nReturn ONLY a JSON array, no prose, no code fences: [{\"n\":1,\"text\":\"<shorter text>\"}, ...] with one entry per number.")
  r <- tryCatch(ask(pr), error = function(e) "")
  j <- sub("^[^\\[]*", "", sub("[^\\]]*$", "", gsub("```(json)?", "", r %||% ""), perl = TRUE), perl = TRUE)
  x <- tryCatch(jsonlite::fromJSON(j, simplifyVector = FALSE), error = function(e) NULL)
  out <- list(); for (e in x %||% list()) { k <- as.integer(e$n %||% NA); if (!is.na(k) && k >= 1 && k <= length(items) && nzchar(e$text %||% "")) out[[names(items)[k]]] <- trimws(e$text) }
  out
}
hub_replace_texts <- function(txt, repl) { a <- attributes(txt); for (o in names(repl)) txt <- gsub(o, repl[[o]], txt, fixed = TRUE); attributes(txt) <- a; txt }
# 1.4.49: the word / length checks keep the answer's own marks (claude_stop_reason, claude_continued...), so a complete
# answer is never shown as "still unfinished" after its texts were shortened
hub_keep_marks <- function(x, from) { a <- attributes(from); a <- a[setdiff(names(a), c("over", "cut", "names", "dim", "dimnames"))]; for (k in names(a)) attr(x, k) <- a[[k]]; x }
# txt: Claude's reply; render(txt) draws it in memory (any errors ignored); ask(prompt) -> reply text
hub_fit_reply <- function(txt, render, ask, rounds = 0, say = NULL) {   # 1.4.53: rounds 0 = report, no extra call
  for (r in seq_len(rounds)) {
    cuts <- hub_cuts_of(render(txt)); cuts <- cuts[vapply(names(cuts), function(k) grepl(k, txt, fixed = TRUE), TRUE)]
    if (!length(cuts)) return(hub_keep_marks(structure(as.character(txt), cut = character(0)), txt))
    if (is.function(say)) say(sprintf("%d text(s) longer than their place in the diagram: asking the Editing Tool to shorten them...", length(cuts)))
    rep <- hub_quiet(hub_shorten_ask(cuts, "characters", ask)); if (!length(rep)) break
    txt <- hub_replace_texts(txt, rep)
  }
  left <- names(hub_cuts_of(render(txt)))
  hub_keep_marks(structure(as.character(txt), cut = left[vapply(left, function(k) grepl(k, txt, fixed = TRUE), TRUE)]), txt)
}
# fields: named vector field marker -> word limit, e.g. c("[content]" = 40). A field line is "<marker>: <text>".
hub_fit_words <- function(txt, fields, ask, rounds = 0, say = NULL) {   # 1.4.53: rounds 0 = report, no extra call
  over <- function(t) { if (is.function(fields)) return(fields(t)); o <- list(); for (f in names(fields)) {
      lines <- regmatches(t, gregexpr(paste0("(?m)^\\s*", gsub("([][()])", "\\\\\\1", f), "\\s*:[ \\t]*(.+)$"), t, perl = TRUE))[[1]]
      for (l in lines) { v <- trimws(sub("^[^:]*:\\s*", "", l)); if (length(strsplit(v, "\\s+")[[1]]) > fields[[f]]) o[[v]] <- fields[[f]] } }
    o }
  for (r in seq_len(rounds)) {
    o <- over(txt); if (!length(o)) return(hub_keep_marks(structure(as.character(txt), over = character(0)), txt))
    if (is.function(say)) say(sprintf("%d item(s) over their word limit: asking the Editing Tool to shorten them...", length(o)))
    rep <- hub_quiet(hub_shorten_ask(o, "words", ask)); if (!length(rep)) break
    txt <- hub_replace_texts(txt, rep)
  }
  hub_keep_marks(structure(as.character(txt), over = names(over(txt))), txt)
}

# Field extractors for hub_fit_words (text -> named list: value -> word limit)
hub_words_kg <- function(we, wr) function(t) {
  o <- list(); for (b in strsplit(t, "\n\\s*\n")[[1]]) {
    lim <- if (grepl("\\[(predicate|source_entity_id|target_entity_id|relationship_id)\\]", b)) wr else we
    for (l in regmatches(b, gregexpr("(?m)^\\s*\\[description\\]\\s*:[ \\t]*(.+)$", b, perl = TRUE))[[1]]) {
      v <- trimws(sub("^[^:]*:\\s*", "", l)); if (length(strsplit(v, "\\s+")[[1]]) > lim) o[[v]] <- lim } }
  o }
hub_words_flex <- function(wc, col_sep, kv_sep) function(t) {
  o <- list(); for (l in regmatches(t, gregexpr("(?m)^\\s*\\[columns_data\\]\\s*:[ \\t]*(.+)$", t, perl = TRUE))[[1]]) {
    for (cell in strsplit(sub("^[^:]*:\\s*", "", l), col_sep, fixed = TRUE)[[1]]) {
      kv <- strsplit(cell, kv_sep, fixed = TRUE)[[1]]; v <- trimws(paste(kv[-1], collapse = kv_sep))
      if (nzchar(v) && length(strsplit(v, "\\s+")[[1]]) > wc) o[[v]] <- wc } }
  o }
hub_ask_fn <- function(api_manager, max_tokens = 4000) function(pr) { r <- api_manager$call_claude(prompt = pr, max_tokens = max_tokens); if (is.list(r)) as.character(r$text %||% "") else as.character(r) }
# what is still too long after two rounds: a warning, so nothing is hidden
hub_fit_warn <- function(x) {
  left <- c(attr(x, "over"), attr(x, "cut"))
  if (length(left)) try(shiny::showNotification(paste0(length(left), " text(s) are longer than allowed (Claude was told the limit; no second call is made) - shorten them in the text box, then Re-Parse: ",
                                                       paste(substr(left, 1, 60), collapse = " | ")), type = "warning", duration = 20), silent = TRUE)
  hub_keep_marks(as.character(x), x)
}
