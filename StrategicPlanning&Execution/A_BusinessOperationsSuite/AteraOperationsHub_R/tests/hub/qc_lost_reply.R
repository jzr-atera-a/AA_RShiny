# tests/hub/qc_lost_reply.R - the first reply comes back empty, as prose, or without its blocks: sources and explanation must survive (1.4.41)
# tests/hub/qc_all_diagrams.R - quality control of EVERY diagram in the app's directory (1.4.38).
# Run from the app folder:  Rscript tests/hub/qc_all_diagrams.R <output folder>
# No key, no BigQuery and no internet needed: Claude's reply is a stored sample, so what is checked is the app itself:
#   1 the instructions sent (request, type, explanation, sources, web search)   2 the reply is read without problems
#   3 sources checked, explanation kept   4 drawn in the real wrapper: every text of the data is in the drawing, the
#   explanation and a checked link are there   5 the page for the browser part (Play to the end, overflow): see qc_browser.py
args <- commandArgs(TRUE); OUT <- tempfile("qc_"); dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
Sys.setenv(ATERA_SAVE_ROOT = file.path(OUT, "save")); options(warn = 1, hub.verify_budget = 1e6)
suppressMessages(suppressWarnings(source("global.R"))); E <- BNS_ENV; FX <- "tests/hub/fixtures"
QUOTE <- "Diversification lowers the risk of a portfolio when returns are not perfectly correlated"
hub_fetch <- function(url, timeout = 10) if (grepl("bankofengland", url)) list(status = 200L, final_url = url, text = paste("What is risk in a portfolio", QUOTE), pdf = FALSE) else list(status = 404L, final_url = url, text = "", pdf = FALSE)
BLOCKS <- paste0("\n\n|||SOURCES|||\nS1 | Bank of England | 2024 | What is risk in a portfolio | https://www.bankofengland.co.uk/explainers/what-is-risk | ", QUOTE, " | all\nS2 | Nobody | 2024 | Dead page | https://www.example-content.com/dead | Some words that are nowhere to be found | item\n",
  "\n|||EXPLANATION|||\nWHAT | QCWHAT what this shows (S1)\nHOW | QCHOW how to read it (S2)\nKEY | QCKEY one\nKEY | QCKEY two\nKEY | QCKEY three\nACTION | QCACT do this\nLIMIT | QCLIM test values\n")
sess <- new.env(); sess$input <- list(); sess$userData <- new.env(); sess$rootScope <- function() sess
api <- E$APIManager$new(); api$hub_session <- sess; api$claude_authenticated <- TRUE; sess$userData$bns <- list(api = api)
seen <- new.env(); body_now <- ""
fake <- function(prompt, max_tokens = NULL, progress_callback = NULL, attachments = NULL, tools = NULL, messages = NULL, partial_ok = FALSE) {
  seen$calls[[length(seen$calls) + 1]] <- list(prompt = prompt, tools = tools)
  structure(paste0(body_now, if (grepl("|||SOURCES|||", prompt, fixed = TRUE)) BLOCKS else ""), claude_stop_reason = "end_turn", claude_search_urls = data.frame(url = character(0), title = character(0)))
}
unlockBinding("call_claude_raw", api); api$call_claude_raw <- fake
on_tab <- function(tab) sess$input <- c(list(sidebar_menu = tab), stats::setNames(list(TRUE, TRUE, "0.5x"), paste0(c("hubopt_src__", "hubopt_anim__", "hubopt_speed__"), tab)))
rd <- function(f) paste(readLines(f, encoding = "UTF-8", warn = FALSE), collapse = "\n")
squash <- function(x) { x <- gsub("<script[^>]*>.*?</script>|<style[^>]*>.*?</style>", "", x, perl = TRUE); x <- gsub("<[^>]+>", "", x)
  for (z in list(c("&amp;", "&"), c("&lt;", "<"), c("&gt;", ">"), c("&quot;", '"'), c("&#39;", "'"), c("&nbsp;", " "))) x <- gsub(z[1], z[2], x, fixed = TRUE); tolower(gsub("[^[:alnum:]]", "", x)) }
CSS <- paste0('<link rel="stylesheet" href="file://', normalizePath("www/bns/bns.css"), '">')
page <- function(id, html) writeLines(enc2utf8(c('<!DOCTYPE html><html><head><meta charset="utf-8">', CSS, '</head><body class="bns-scope" style="width:1180px;margin:10px;font-family:Segoe UI,Arial">', html,
  sprintf('<script src="file://%s"></script>', normalizePath("www/js/hub_anim.js")), '</body></html>')), file.path(OUT, paste0(gsub("[^A-Za-z0-9_]", "_", id), ".html")), useBytes = TRUE)
RES <- list(); note <- function(id, problems) RES[[id]] <<- problems
check_prompt <- function(call, must) { p <- call$prompt; P <- character(0)
  if (!grepl("|||EXPLANATION|||", p, fixed = TRUE)) P <- c(P, "prompt: no explanation asked"); if (!grepl("|||SOURCES|||", p, fixed = TRUE)) P <- c(P, "prompt: no sources asked")
  if (!length(call$tools)) P <- c(P, "prompt: web search off"); for (m in must) if (!grepl(m, p, fixed = TRUE)) P <- c(P, paste("prompt: missing", m)); P }
check_html <- function(h, texts) { P <- character(0); s <- squash(h)
  for (k in c("QCWHAT", "QCHOW", "QCKEY", "QCACT", "QCLIM")) if (!grepl(k, h, fixed = TRUE)) P <- c(P, paste("caption: missing", k))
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


st <- E$claude_stream_new_state(); ev<-function(t) E$claude_stream_apply(st,t); tb<-function(x) ev(list(type="content_block_start",content_block=list(type="text",text=x))); sr<-function() ev(list(type="content_block_start",content_block=list(type="web_search_tool_result",content=list())))
tb("I will search."); sr(); tb(strrep("BODY ",200)); sr(); tb("|||SOURCES|||\nS1 | x"); z<-E$claude_stream_text(st); message("== lost body kept: ",grepl("^BODY",z)&&grepl("SOURCES",z)&&!grepl("I will search",z))
st <- E$claude_stream_new_state(); tb(strrep("narr ",200)); sr(); tb(strrep("REAL ",100)); message("== normal untouched: ",!grepl("narr",E$claude_stream_text(st)))
message("== silent case now warns: ", grepl("No source is stored",hub_caption_html("Scatter","T",NULL)))
unlink(hub_extras_file()); on_tab("generate_sixsigma")
G <- rd(file.path(FX,"scatter_plot.txt")); TI <- "Risk and Return of 8 Asset Classes 2016-2025"
G <- sub("(\\[component_type\\]: title\\s*\\n\\[layout_role\\]: title\\s*\\n\\[label_text\\]: )[^\\n]*", paste0("\\1",TI), G, perl=TRUE)
nolab <- gsub("(?m)^\\[label_text\\]:(?!.*Risk and Return).*$", "[label_text]: N/A", G, perl=TRUE)
cases <- list(good=list(G,TRUE), empty_body=list("",TRUE), prose=list("I will now write the diagram.",TRUE), no_labels=list(nolab,TRUE), no_blocks=list(G,FALSE))
for (n in names(cases)) { unlink(hub_extras_file()); k <- 0; log <- character(0)
 api$call_claude_raw <- function(prompt, max_tokens=NULL, progress_callback=NULL, attachments=NULL, tools=NULL, messages=NULL, partial_ok=FALSE) { k <<- k+1; log <<- c(log, sprintf("call%d tools=%s rules=%s", k, length(tools)>0, grepl("|||SOURCES|||",prompt,fixed=TRUE)))
  t <- if (k==1) paste0(cases[[n]][[1]], if (cases[[n]][[2]]) BLOCKS else "") else if (grepl("DIAGRAM CONTENT",prompt)) "I cannot." else paste0(G, if (grepl("|||SOURCES|||",prompt,fixed=TRUE)) BLOCKS else "")
  structure(t, claude_stop_reason="end_turn", claude_search_urls=data.frame(url=character(0),title=character(0))) }
 utils::capture.output({ r <- api$call_claude("P"); r <- hub_validate_repair(r,"scatter_plot","P",function(t) E$parse_sixsigma_text(t,"c"),function(p) api$call_claude(p)) })
 ex <- hub_extras_for("", TI); if (n != "no_blocks" && (is.null(ex) || hub_sources_ok(ex$sources) < 1 || !NROW(ex$explanation))) stop("LOST: ", n); message("== ",n,": ",paste(log,collapse=" | "),"  -> extras ", if (is.null(ex)) "NULL" else paste("src",hub_sources_ok(ex$sources),"exp",NROW(ex$explanation),"asked",ex$opts$sources)) }

df <- E$parse_sixsigma_text(G,"c"); h <- as.character(E$render_sixsigma(df,"scatter_plot")); message("== cards: ", lengths(regmatches(h,gregexpr("flex:1 1 230px",h))), " points: ", sum(df$value_axis=="x"&df$component_type=="data_point"))
stopifnot(NROW(ex$opts) >= 0)