# tests/hub/qc_all_diagrams.R - quality control of EVERY diagram in the app's directory (1.4.38).
# Run from the app folder:  Rscript tests/hub/qc_all_diagrams.R <output folder>
# No key, no BigQuery and no internet needed: Claude's reply is a stored sample, so what is checked is the app itself:
#   1 the instructions sent (request, type, explanation, sources, web search)   2 the reply is read without problems
#   3 sources checked, explanation kept   4 drawn in the real wrapper: every text of the data is in the drawing, the
#   explanation and a checked link are there   5 the page for the browser part (Play to the end, overflow): see qc_browser.py
args <- commandArgs(TRUE); OUT <- if (length(args)) args[1] else tempfile("qc_"); dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
Sys.setenv(ATERA_SAVE_ROOT = file.path(OUT, "save")); options(warn = 1, hub.verify_budget = 1e6)
suppressMessages(suppressWarnings(source("global.R"))); E <- BNS_ENV; FX <- "tests/hub/fixtures"
QUOTE <- "Diversification lowers the risk of a portfolio when returns are not perfectly correlated"
hub_fetch <- function(url, timeout = 10) if (grepl("bankofengland", url)) list(status = 200L, final_url = url, text = paste("What is risk in a portfolio", QUOTE), pdf = FALSE) else list(status = 404L, final_url = url, text = "", pdf = FALSE)
BLOCKS <- paste0("\n\n|||SOURCES|||\nS1 | Bank of England | 2024 | What is risk in a portfolio | https://www.bankofengland.co.uk/explainers/what-is-risk | ", QUOTE, " | all\nS2 | Nobody | 2024 | Dead page | https://www.example-content.com/dead | Some words that are nowhere to be found | item\n",
  "\n|||EXPLANATION|||\nWHAT | QCWHAT what this shows (S1)\nHOW | QCHOW how to read it (S2)\nKEY | QCKEY one\nKEY | QCKEY two\nKEY | QCKEY three\nACTION | QCACT do this\nLIMIT | QCLIM test values\n")
FORMS <- "\n|||FORMULAS|||\nF1 | QCFORM total of the items | T = \\sum_{i=1}^{n} x_i | x_i is the value of item i\n"   # 1.4.44
sess <- new.env(); sess$input <- list(); sess$userData <- new.env(); sess$rootScope <- function() sess
api <- E$APIManager$new(); api$hub_session <- sess; api$claude_authenticated <- TRUE; sess$userData$bns <- list(api = api)
seen <- new.env(); body_now <- ""
fake <- function(prompt, max_tokens = NULL, progress_callback = NULL, attachments = NULL, tools = NULL, messages = NULL, partial_ok = FALSE) {
  seen$calls[[length(seen$calls) + 1]] <- list(prompt = prompt, tools = tools)
  structure(paste0(body_now, if (grepl("|||SOURCES|||", prompt, fixed = TRUE)) BLOCKS else "", if (grepl("|||FORMULAS|||", prompt, fixed = TRUE)) FORMS else ""), claude_stop_reason = "end_turn", claude_search_urls = data.frame(url = character(0), title = character(0)))
}
unlockBinding("call_claude_raw", api); api$call_claude_raw <- fake
on_tab <- function(tab) sess$input <- c(list(sidebar_menu = tab), stats::setNames(list(TRUE, TRUE, "0.5x", TRUE, 2L), paste0(c("hubopt_src__", "hubopt_anim__", "hubopt_speed__", "hubopt_latex__", "hubopt_nsrc__"), tab)))
rd <- function(f) paste(readLines(f, encoding = "UTF-8", warn = FALSE), collapse = "\n")
squash <- function(x) { x <- gsub("<script[^>]*>.*?</script>|<style[^>]*>.*?</style>", "", x, perl = TRUE); x <- gsub("<[^>]+>", "", x)
  for (z in list(c("&amp;", "&"), c("&lt;", "<"), c("&gt;", ">"), c("&quot;", '"'), c("&#39;", "'"), c("&nbsp;", " "))) x <- gsub(z[1], z[2], x, fixed = TRUE); tolower(gsub("[^[:alnum:]]", "", x)) }
CSS <- paste0('<link rel="stylesheet" href="file://', normalizePath("www/bns/bns.css"), '">')
page <- function(id, html) writeLines(enc2utf8(c('<!DOCTYPE html><html><head><meta charset="utf-8">', CSS, '</head><body class="bns-scope" style="width:1180px;margin:10px;font-family:Segoe UI,Arial">', html,
  sprintf('<script src="file://%s"></script>', normalizePath("www/js/hub_anim.js")), '</body></html>')), file.path(OUT, paste0(gsub("[^A-Za-z0-9_]", "_", id), ".html")), useBytes = TRUE)
RES <- list(); note <- function(id, problems) RES[[id]] <<- problems
check_prompt <- function(call, must) { p <- call$prompt; P <- character(0)
  if (!grepl("|||EXPLANATION|||", p, fixed = TRUE)) P <- c(P, "prompt: no explanation asked"); if (!grepl("|||SOURCES|||", p, fixed = TRUE)) P <- c(P, "prompt: no sources asked")
  if (!length(call$tools)) P <- c(P, "prompt: web search off")
  if (!grepl("FORMULAS (REQUIRED", p, fixed = TRUE)) P <- c(P, "prompt: formulas not required"); if (!grepl("EXACTLY 2 sources", p, fixed = TRUE)) P <- c(P, "prompt: number of URLs not sent"); for (m in must) if (!grepl(m, p, fixed = TRUE)) P <- c(P, paste("prompt: missing", m)); P }
check_html <- function(h, texts) { P <- character(0); s <- squash(h)
  for (k in c("QCWHAT", "QCHOW", "QCKEY", "QCACT", "QCLIM", "QCFORM")) if (!grepl(k, h, fixed = TRUE)) P <- c(P, paste("caption: missing", k))
  if (!grepl("\\sum_{i=1}", h, fixed = TRUE)) P <- c(P, "caption: LaTeX formula missing")
  if (!grepl('href="https://www.bankofengland.co.uk/explainers/what-is-risk"', h, fixed = TRUE)) P <- c(P, "caption: verified link missing")
  if (grepl("example-content.com/dead", h, fixed = TRUE)) P <- c(P, "caption: refused link shown"); if (grepl("(S2)", h, fixed = TRUE)) P <- c(P, "mark of a refused source left")
  miss <- texts[vapply(texts, function(t) { q <- squash(t); nchar(q) > 2 && !grepl(substr(q, 1, 16), s, fixed = TRUE) }, TRUE)]
  if (length(miss)) P <- c(P, sprintf("drawing: %d of %d texts missing: %s", length(miss), length(texts), paste(substr(head(miss, 4), 1, 40), collapse = " / ")))
  if (grepl(">\\s*(NA|NULL|NaN|character\\(0\\))\\s*<", h)) P <- c(P, "drawing: NA / NULL shown"); P }
texts_of <- function(df) { v <- c(df$label_text, df$sub_text, unlist(strsplit(as.character(df$items_packed[!is.na(df$items_packed)]), "|||", fixed = TRUE)))
  v <- trimws(gsub("\\{\\{[^}]*\\}\\}", "", v)); v <- v[!is.na(v) & nzchar(v) & !toupper(v) %in% c("N/A", "NA", "SSITEM", "DIAGITEM", "NONE")]; unique(v) }
run1 <- function(id, expr) { P <- tryCatch(expr, error = function(e) paste("ERROR", conditionMessage(e))); note(id, P); cat(if (length(P)) "FAIL" else "ok  ", id, if (length(P)) paste("-", paste(P, collapse = "; ")), "\n") }
quiet <- function(x) { utils::capture.output(r <- force(x)); r }
render <- function(html, title, meta, ns_id) shiny::withReactiveDomain(sess, as.character(E$export_capture_wrapper(shiny::NS(ns_id), html, title, meta = meta)))

d <- hub_directory(); cat("Directory:", nrow(d), "diagrams\n")
for (i in which(d$suite %in% c("Strategic Analysis", "Six Sigma"))) run1(d$id[i], quiet({
  t <- d$key[i]; ss <- d$suite[i] == "Six Sigma"; tab <- d$module[i]; on_tab(tab); seen$calls <- list()
  g <- names(Filter(function(x) t %in% x, if (ss) E$SIXSIGMA_TYPES_BY_GROUP else E$DIAGRAM_TYPES_BY_GROUP))[1]
  body_now <<- if (t == "decision_questions_wheel") E$qw_template_text(category = "Finance", domain = "LAT U1", topic = "T1", title = "QC wheel") else rd(file.path(FX, paste0(t, ".txt")))
  pr <- if (ss) E$generate_sixsigma_prompt(t, g, "Finance", "LAT U1", "T1", "", "QCREQUEST") else E$generate_diagram_prompt(t, g, "Finance", "LAT U1", "T1", "", "QCREQUEST", rules_count = if (t == "venn_diagram") 3 else if (t == "spider_chart") 8 else 6)
  txt <- api$call_claude(pr); P <- check_prompt(seen$calls[[1]], c("QCREQUEST", "Finance", "LAT U1"))
  parse <- function(x) if (ss) E$parse_sixsigma_text(x, "qc") else E$parse_diagram_text(x, "qc")
  df <- parse(txt); if (!nrow(df)) P <- c(P, "parse: no rows")
  v <- hub_validate_components(df, t); if (length(v)) P <- c(P, paste("reply check:", v))
  df$anim_spec <- E$hub_anim_spec(t, TRUE, 0.5)
  h <- render(if (ss) E$render_sixsigma(df, t) else E$render_diagram(df, t), df$title[1], df, if (ss) "sixsigma_visualizations" else "diagram_visualizations")
  page(d$id[i], h); if (!grepl('data-anim-speed="0.5"', h, fixed = TRUE)) P <- c(P, "saved speed not applied")
  c(P, check_html(h, texts_of(df))) }))
# Technical Designs: every catalogue entry's prompt; drawn with its own sample design, or the group's when it has none
seeds <- names(quiet(E$td_seed_texts())); soc <- stats::setNames(E$SOC_SPECS, vapply(E$SOC_SPECS, function(s) s$id, ""))
for (i in grep("^td:", d$id)) run1(d$id[i], quiet({
  p <- strsplit(d$id[i], ":")[[1]]; on_tab(d$module[i]); seen$calls <- list()
  body_now <<- if (p[2] == "social") E$social_build_text(soc[[p[3]]], "I") else { s <- if (p[3] %in% seeds) p[3] else grep(sub("s$", "", substr(p[2], 1, 4)), seeds, value = TRUE)[1]; if (is.na(s)) s <- seeds[1]; E$td_seed_texts()[[s]] }
  pr <- if (p[2] == "social") paste("Tailor this design. QCREQUEST", d$label[i]) else E$generate_techdesign_prompt(p[2], p[3], d$label[i], E$TD_CATALOG[[p[2]]][[p[3]]]$guidance %||% "", context = "QCREQUEST")
  txt <- api$call_claude(pr); P <- check_prompt(seen$calls[[1]], "QCREQUEST")
  z <- E$parse_techdesign_text(txt); h <- render(E$render_techdesign(z), z$meta$title, z, d$module[i]); page(d$id[i], h)
  if (!grepl("td-play", h) || !grepl("tds-play", h)) P <- c(P, "no player")
  c(P, check_html(h, z$components$name %||% character(0))) }))
# Infographic blocks: each of the block types alone, in the three page styles (the example designs hold every type)
local({ got <- list(); for (f in E$ig_seed_files()) { sd <- E$parse_infographic_text(rd(f)); for (z in sd$sections) if (is.null(got[[z$type]])) got[[z$type]] <- list(d = sd, z = z) }
  words <- function(z) { v <- unlist(c(z$heading, lapply(z$items, function(x) c(x$label, x$text, x$title)))); v[!is.na(v) & nzchar(v)] }
  for (i in which(d$suite == "Infographic blocks")) run1(d$id[i], quiet({ t <- d$key[i]; g <- got[[t]]; P <- character(0); on_tab("techdesign_infographic")
    if (is.null(g)) "no sample" else { for (ly in c("stacked", "flow", "dashboard")) { x <- g$d; x$sections <- list(g$z); x$meta$layout <- ly; x$meta$title <- paste("QC", t); x$meta$slides <- 1L; x$meta$panels <- 2L
        
        h <- render(E$render_infographic(x), x$meta$title, x, "techdesign_infographic"); page(paste0(d$id[i], "_", ly), h); s <- squash(h)
        w <- words(g$z); w <- w[vapply(w, function(q) { q <- squash(q); nchar(q) > 2 && !grepl(substr(q, 1, 14), s, fixed = TRUE) }, TRUE)]
        if (length(w)) P <- c(P, sprintf("%s: missing %s", ly, paste(substr(head(w, 3), 1, 40), collapse = " / "))) }; P } })) })
# Funding: the instructions of each kind in both formats
for (i in which(d$suite == "Funding diagrams")) run1(d$id[i], quiet({ P <- character(0); on_tab("claude_diagrams")
  for (fm in c("svg", "mermaid")) { p <- paste0(hub_fund_prompt(d$key[i], fm, "QCREQUEST", data.frame(), ""), hub_rules_text(TRUE, TRUE))
    for (m in c("QCREQUEST", HUB_FUND_KIND[[d$key[i]]], "|||SOURCES|||", "|||EXPLANATION|||", "|||FORMULAS|||")) if (!grepl(m, p, fixed = TRUE)) P <- c(P, paste(fm, "prompt: missing", m)) }; P }))
qc <- data.frame(id = names(RES), result = vapply(RES, function(p) if (length(p)) paste("Problem:", paste(p, collapse = "; ")) else "ok", ""), row.names = NULL)
jsonlite::write_json(qc, file.path(OUT, "qc_r.json")); cat(sprintf("\n%d checked, %d with problems\n", nrow(qc), sum(qc$result != "ok")))
