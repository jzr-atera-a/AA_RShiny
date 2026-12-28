# tests/test_hub_diagrams.R - diagrams saved in the Atera Hub's own tables (24 Dec 2026, 1.15.0). Run from the app folder.
suppressMessages(source("global.R")); fails <- 0L; n_ <- 0L; ck <- function(w, ok) { n_ <<- n_ + 1L; if (!isTRUE(ok)) { fails <<- fails + 1L; cat("  FAIL", w, "\n") } }
fx <- function(f) paste(readLines(file.path("tests/fixtures/hub", f), warn = FALSE), collapse = "\n")

# 1. the table layouts are the Hub's, column by column (from the Hub's own CREATE TABLE statements and required_cols)
ddl <- fx("hub_utils_api_ddl.R.txt"); req <- fx("hub_required_cols.R.txt")
hub_cols <- function(var) { m <- regmatches(ddl, regexpr(paste0(var, " <- sprintf\\(\"[^\"]*\""), ddl)); body <- sub(".*CREATE TABLE IF NOT EXISTS `%s` \\(", "", m); body <- sub("\\)\\s*\"$", "", body)
  p <- trimws(strsplit(gsub("DEFAULT CURRENT_TIMESTAMP\\(\\)", "", body), ",")[[1]]); p <- p[nzchar(p)]; stats::setNames(sub("^\\S+\\s+", "", p), sub("\\s.*$", "", p)) }
for (g in c(flex = "flex_create", mindmap = "mindmap_create", kg = "kg_create", sankey = "sankey_create", diagram = "diagram_create", sixsigma = "sixsigma_create")) {
  nm <- names(which(c(flex = "flex_create", mindmap = "mindmap_create", kg = "kg_create", sankey = "sankey_create", diagram = "diagram_create", sixsigma = "sixsigma_create") == g))
  h <- hub_cols(g); a <- hubd_cols(nm)
  ck(sprintf("%s: same columns and types as the Hub's %s (%d)", nm, HUBD_TABLES[[nm]], length(h)), identical(names(a), names(h)) && identical(unname(a), unname(h)))
  ck(sprintf("%s: the DDL creates the Hub's table name in the dataset", nm), grepl(sprintf("`atera-2.Wonderfulp_March.%s`", HUBD_TABLES[[nm]]), hubd_ddl(nm), fixed = TRUE) && grepl("created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()", hubd_ddl(nm), fixed = TRUE)) }
for (blk in strsplit(req, "bq_insert_")[[1]][-1]) { g <- sub("\\s*=.*$", "", sub("^([a-z]+).*", "\\1", blk)); if (!g %in% names(HUBD_TABLES)) next
  rc <- regmatches(blk, gregexpr("\"[a-z_]+\"", sub("\\).*$", "", sub(".*required_cols <- c\\(", "", gsub("\n", " ", blk)))))[[1]]; rc <- gsub("\"", "", rc); rc <- rc[!rc %in% c("claude")]
  ck(sprintf("%s: the Hub's upload columns are all in the prepared rows", g), all(rc %in% names(hubd_cols(g)))) }
ck("the flex table is not altered: no domain column", !"domain" %in% names(hubd_cols("flex")))
ck("default dataset is the Hub's", hubd_dataset() == "Wonderfulp_March")
op <- options(lat.hub_dataset = "Other_DS"); ck("the dataset can be changed in Setup", grepl("atera-2.Other_DS.strategy_diagrams", hubd_full("diagram"))); options(op)

# 2. building from the app's figures, parsed and drawn by the Hub's own code
mk <- data.frame(label = c("Brent", "Gold", "EUR/USD", "US 500"), code = c("BRENT", "GOLD", "EURUSD", "SP500"), adx = c(32, 25, 18, 41), move_atr = c(3.1, -1.2, 0.5, 4.4), range_pos = c(80, 40, 55, 95),
                 trend = c("Up", "Down", "Sideways", "Up"), atr_pct = c(1.8, 1.1, 0.5, 0.9), bias_conf = c(2, 1, NA, 3), bias_fit = c("agrees", "disagrees", NA, "agrees"), events = c(2, 1, 3, NA), stringsAsFactors = FALSE)
sc <- hubd_market_scores(mk, list(BRENT = 55)); ck("scores: win rate only where there is a record", is.na(sc$win_rate[2]) && sc$win_rate[1] == 55)
ck("scores: room to run follows the trend", sc$room[1] == 20 && sc$room[2] == 40 && sc$room[3] == 45)
set.seed(3); n <- 16; tr <- data.frame(trade_id = paste0("t", 1:n), status = c(rep("CLOSED", n - 1), "OPEN"), epic = sample(c("OIL_BRENT", "GOLD"), n, TRUE), market_name = NA, pnl_account_booked = c(round(rnorm(n - 2, 4, 30), 2), 0, NA),
                 risk_account = c(rep(25, n - 3), NA, 25, 25), setup_tech = sample(c("Breakout", "Pullback", ""), n, TRUE), deviation_type = sample(c("Moved stop", "Early exit", ""), n, TRUE),
                 entry_ts = format(as.POSIXct("2026-12-01 09:00", tz = "UTC") + (1:n) * 86400), stringsAsFactors = FALSE)
cl <- hubd_closed(tr); ck("closed trades only, in time order, with R and result", nrow(cl) == n - 1 && !is.unsorted(cl$entry_ts) && cl$result[n - 1] == "Break-even" && is.na(cl$r[n - 2]))
ck("no set-up recorded is named", any(cl$setup == "No set-up recorded") && all(nzchar(cl$cause)))
cases <- list(spider = hubd_spider_text(sc), wdm = hubd_wdm_text(sc), dtree = hubd_dtree_text(cl, "GOLD", 25), pareto = hubd_pareto_text(cl, "cause"), control = hubd_control_text(cl),
              rules = hubd_rules_text(list(rules = c("Only London hours", ""), risk = 0.25, cap = 1, min_rrr = 1.5, adx_t = 25, adx_r = 20)), sankey = hubd_sankey_trades(cl),
              hf_sankey = hubd_sankey_portfolios(data.frame(portfolio = c("AI", "AI", "Defence"), holding = c("NVIDIA", "Microsoft", "Lockheed"), weight = c(60, 40, 100))))
for (k in names(cases)) { i <- hubd_info(k); r <- tryCatch(hubd_rows(k, cases[[k]], domain = "Performance"), error = function(e) { cat("   ", k, conditionMessage(e), "\n"); NULL })
  ck(sprintf("%s: the Hub's parser reads it", k), !is.null(r) && nrow(r) > 1)
  if (is.null(r)) next
  ck(sprintf("%s: Category LAT Trading and the chosen Domain on every row", k), all(r$category == "LAT Trading") && all(r$domain == "Performance"))
  if (i$group %in% c("diagram", "sixsigma")) ck(sprintf("%s: the Hub's type", k), all(r$diagram_type == i$hub_type) && all(r$diagram_group == i$hub_group))
  v <- tryCatch(hubd_render(i$group, r), error = function(e) e); h <- if (inherits(v, "error")) "" else as.character(htmltools::renderTags(v)$html)
  bad_ <- regmatches(h, regexpr(".{0,80}(status-error|Could not draw|Unknown diagram).{0,80}", h)); if (length(bad_)) cat("   ", k, ":", bad_, "\n")
  ck(sprintf("%s: drawn without an error", k), !inherits(v, "error") && nchar(h) > 50 && !length(bad_))
  p <- hubd_prepare(i$group, r, 41); ck(sprintf("%s: rows prepared in the Hub's column order, ids from 41", k), identical(names(p), names(hubd_cols(i$group))) && p$id[1] == 41 && !is.unsorted(p$id))
  ty <- hubd_cols(i$group); ok <- all(vapply(names(ty), function(cn) switch(ty[[cn]], INTEGER = is.integer(p[[cn]]), FLOAT64 = is.double(p[[cn]]), BOOL = is.logical(p[[cn]]), TIMESTAMP = inherits(p[[cn]], "POSIXct"), is.character(p[[cn]])), TRUE))
  ck(sprintf("%s: every column has its BigQuery type (no all-empty BOOLEAN)", k), ok) }
ck("spider: exactly 8 axes as the Hub asks", length(gregexpr("[component_type]: axis", cases$spider, fixed = TRUE)[[1]]) == 8)
ck("decision tree: chances add up to 1", { r <- hubd_rows("dtree", cases$dtree); p <- r$probability[r$parent_id %in% "c1"]; abs(sum(p) - 1) < 1e-6 })
ck("decision tree refuses with too few trades", inherits(tryCatch(hubd_dtree_text(cl[1:3, ]), error = function(e) e), "error"))
ck("Pareto refuses with fewer than two losses", inherits(tryCatch(hubd_pareto_text(cl[cl$result == "Win", ]), error = function(e) e), "error"))
ck("Pareto groups by market too", grepl("OIL_BRENT", hubd_pareto_text(cl, "market")))
ck("rules: your own rules first, empty ones left out", { r <- hubd_rows("rules", cases$rules); x <- r[r$component_type == "table_cell", ]; x$label_text[1] == "Only London hours" && nrow(x) == 5 })
ck("Sankey: Win and Loss coloured", grepl("[label_text]: Win\n[sub_text]: Result\n[items_packed]: N/A\n[color_hint]: accent_green", cases$sankey, fixed = TRUE))
ck("text never carries the Hub's item separator inside a value", !grepl("DIAGITEM", hubd_clean("a|||DIAGITEM|||b")))

# 3. replies of the Claude API in the Hub's format (fixtures), read by the Hub's parsers
for (k in c(swot = "swot", fishbone = "fishbone", fmea = "fmea", five_whys = "five_whys", pdca = "pdca", mindmap = "mindmap", kg = "kg")) { i <- hubd_info(names(which(c(swot = "swot", fishbone = "fishbone", fmea = "fmea", five_whys = "five_whys", pdca = "pdca", mindmap = "mindmap", kg = "kg") == k)))
  r <- tryCatch(hubd_rows(i$key, fx(paste0(k, ".txt")), domain = "News"), error = function(e) { cat("   ", k, conditionMessage(e), "\n"); NULL })
  ck(sprintf("%s reply: read into the Hub's rows", k), !is.null(r) && nrow(r) >= 3 && all(r$domain == "News"))
  if (!is.null(r)) { h <- as.character(htmltools::renderTags(hubd_render(i$group, r))$html); bad_ <- regmatches(h, regexpr(".{0,80}(status-error|Could not draw).{0,80}", h)); if (length(bad_)) cat("   ", k, ":", bad_, "\n"); ck(sprintf("%s reply: drawn", k), nchar(h) > 50 && !length(bad_))
    ck(sprintf("%s reply: prepared for upload", k), identical(names(hubd_prepare(i$group, r, 1)), names(hubd_cols(i$group)))) } }
kg <- hubd_rows("kg", fx("kg.txt")); ck("graph: entity and relationship rows, one graph id", sum(kg$row_kind == "entity") == 3 && sum(kg$row_kind == "relationship") == 2 && length(unique(kg$graph_id)) == 1)
for (k in c("pestel", "swot", "fishbone", "five_whys", "fmea", "pdca", "mindmap", "kg")) { p <- tryCatch(hubd_prompt(k, "News", "T", "T", "FACTS HERE"), error = function(e) "")
  ck(sprintf("%s: the Hub's own prompt, with LAT Trading and the facts", k), nzchar(p) && grepl("LAT Trading", p) && grepl("FACTS HERE", p)) }
ck("data diagrams have no Claude prompt", inherits(tryCatch(hubd_prompt("pareto", "x", "t", "t", "r"), error = function(e) e), "error"))

# 4. saving: next id after the highest, table checked once, append-only upload of the prepared rows
mem <- new.env(); mem$up <- list(); mem$sql <- character(0)
fake <- list(dataset = "Wonderfulp_March", run = function(sql) { mem$sql <- c(mem$sql, sql); invisible(NULL) },
             query = function(sql) { mem$sql <- c(mem$sql, sql); if (grepl("MAX\\(id\\)", sql)) data.frame(max_id = 120L) else if (grepl("DISTINCT domain", sql)) data.frame(domain = c("Trade Review", NA, "")) else data.frame() },
             upload = function(g, df) { mem$up[[length(mem$up) + 1]] <- list(g = g, df = df); invisible(TRUE) })
withr_home <- tempfile(); dir.create(withr_home); old <- Sys.getenv("HOME"); Sys.setenv(HOME = withr_home)
r <- hubd_rows("pareto", cases$pareto, domain = "Trade Review"); s <- hubd_save("sixsigma", r, fake)
ck("save: CREATE TABLE IF NOT EXISTS first, then the highest id", grepl("^CREATE TABLE IF NOT EXISTS `atera-2.Wonderfulp_March.six_sigma_diagrams`", mem$sql[1]) && grepl("MAX\\(id\\)", mem$sql[2]))
ck("save: ids continue after the highest (121...)", s$first_id == 121 && s$last_id == 120 + nrow(r) && mem$up[[1]]$g == "sixsigma" && identical(mem$up[[1]]$df$id, 121:(120L + nrow(r))))
n_sql <- length(mem$sql); invisible(hubd_save("sixsigma", r, fake)); ck("the table check runs once per computer", length(mem$sql) == n_sql + 1 && !any(grepl("CREATE TABLE", mem$sql[-(1:n_sql)])))
ck("domains used before: read, blanks dropped", identical(hubd_domains("diagram", bq = fake), "Trade Review") && length(hubd_domains("flex", bq = fake)) == 0)
bad <- fake; bad$query <- function(sql) stop("Access Denied: Table atera-2:Wonderfulp_March")
ck("a failed id read stops the save (no duplicate ids)", inherits(tryCatch(hubd_save("diagram", hubd_rows("rules", cases$rules), bad), error = function(e) e), "error"))
nf <- fake; nf$query <- function(sql) stop("Not found: Table atera-2:Wonderfulp_March.strategy_diagrams"); ck("a missing table starts at id 1", hubd_next_id("diagram", nf) == 1L)
Sys.setenv(HOME = old)
ck("the drawing code is loaded once", identical(hubd_env(), hubd_env()))
ck("each tab offers its own diagrams", all(c("spider", "wdm", "pestel", "swot", "mindmap", "kg") %in% hubd_for_tab("news")$key) && all(c("pareto", "control", "sankey") %in% hubd_for_tab("stats")$key) &&
   all(c("fishbone", "five_whys", "fmea", "pdca") %in% hubd_for_tab("review")$key) && "dtree" %in% hubd_for_tab("analyse")$key && "hf_sankey" %in% hubd_for_tab("hedge")$key && "rules" %in% hubd_for_tab("setup")$key)
# 5. 1.16.0: the Hub 1.4.44 content options (animation, LaTeX) and the explanation
e <- hubd_env()
ck("rules: formulas required with LaTeX ticked, none without, explanation always, no URLs", grepl("FORMULAS (REQUIRED", hubd_rules(TRUE), fixed = TRUE) && grepl("write no LaTeX", hubd_rules(FALSE)) &&
   grepl("|||EXPLANATION|||", hubd_rules(FALSE), fixed = TRUE) && grepl("do not write any URL", hubd_rules(TRUE)))
rep_ <- paste0(fx("fmea.txt"), "\n|||EXPLANATION|||\nWHAT | Process risks.\nKEY | No stop is the worst.\nLIMIT | Scores are estimates.\n|||FORMULAS|||\nF1 | Risk priority | RPN = S \\times O \\times D | S, O, D 1-10\nF2 | Broken | \\frac{a | bad\n")
sp <- hubd_split(rep_)
ck("reply split: the body reads as before, explanation and valid formulas kept, broken LaTeX dropped", nrow(hubd_rows("fmea", sp$body)) >= 3 && nrow(sp$explanation) == 3 && nrow(sp$formulas) == 1 && sp$formulas$latex == "RPN = S \\times O \\times D")
for (k in names(cases)) { r <- hubd_rows(k, cases[[k]]); x <- hubd_data_explain(k, r)
  ck(sprintf("%s: explanation from its own figures (what, how, key, limit)", k), all(c("WHAT", "KEY", "LIMIT") %in% x$part) && all(nzchar(x$text[x$part != "KEY" | TRUE][1:2]))) }
ck("every data diagram has its formulas", all(names(cases) %in% names(HUBD_FORMULAS)) && all(vapply(HUBD_FORMULAS, function(f) all(vapply(f$latex, e$hub_latex_ok, TRUE)), TRUE)))
ck("decision tree explanation: EV from the chances", grepl("Expected value of taking the set-up", paste(hubd_data_explain("dtree", hubd_rows("dtree", cases$dtree))$text, collapse = " ")))
r <- hubd_rows("pareto", cases$pareto); r$anim_spec <- hubd_anim_spec("pareto", TRUE, 0.5); sj <- jsonlite::fromJSON(r$anim_spec[1])
ck("animation: the Hub's anim_spec on every row (on, speed, type)", length(unique(r$anim_spec)) == 1 && isTRUE(sj$on) && sj$speed == 0.5 && sj$type == "pareto")
h <- as.character(htmltools::renderTags(hubd_render("sixsigma", r))$html); ck("animation: the Hub's renderer marks the diagram with its speed", grepl('data-anim-speed="0.5"', h, fixed = TRUE))
r$anim_spec <- hubd_anim_spec("pareto", FALSE); h <- as.character(htmltools::renderTags(hubd_render("sixsigma", r))$html); ck("no animation chosen: marked off (no Play in the Hub)", grepl('data-anim-off="1"', h, fixed = TRUE))
ck("animation not offered for the app-drawn Sankey, mind map and graph", is.na(hubd_anim_spec("sankey", TRUE)) && is.na(hubd_anim_spec("kg", TRUE)))
ck("anim_spec is a Hub column (strategy, Six Sigma)", "anim_spec" %in% names(hubd_cols("diagram")) && "anim_spec" %in% names(hubd_cols("sixsigma")) && "anim_spec" %in% names(hubd_prepare("sixsigma", r, 1)))
cap <- as.character(hubd_caption("control", "R per trade", HUBD_FORMULAS$control, hubd_data_explain("control", hubd_rows("control", cases$control))))
ck("caption: the Hub's explanation and LaTeX formulas, type and title", grepl("hub-caption", cap) && grepl("hub-explain", cap) && grepl("hub-tex", cap) && grepl("\\(UCL", cap, fixed = TRUE) && grepl("R per trade", cap))
ck("caption without LaTeX: no formulas block", !grepl("hub-formulas", as.character(hubd_caption("control", "x", NULL, NULL))))
ev <- hubd_extras_row("sixsigma", "DGM-1", "pareto", "Losses", HUBD_FORMULAS$pareto, hubd_ex(WHAT = "w"), TRUE, 2, "EV9"); ev$saved_at <- Sys.time()
x <- hubd_extras_find(ev, "sixsigma", "DGM-1"); ck("formulas and explanation kept in cc_events and found again by table and id", !is.null(x) && x$key == "pareto" && nrow(x$formulas) == 1 && isTRUE(x$anim) && x$speed == 2 && is.null(hubd_extras_find(ev, "diagram", "DGM-1")))
hh <- tempfile(); dir.create(hh); old <- Sys.getenv("HOME"); Sys.setenv(HOME = hh, ATERA_SAVE_ROOT = "")
ck("no Hub on this computer: its folder is not created", !hubd_hub_extras_put("Losses body", NULL, NULL) && !dir.exists(file.path(hh, "AteraHub")))
dir.create(file.path(hh, "AteraHub", "Saved"), recursive = TRUE); ok <- hubd_hub_extras_put("Losses by reason body", HUBD_FORMULAS$pareto, hubd_ex(WHAT = "w"), TRUE)
f <- e$hub_extras_find("Losses by reason"); ck("Hub on this computer: its own store gets them, and the Hub finds them by title", ok && !is.null(f) && nrow(f$formulas) == 1)
Sys.setenv(HOME = old)
cat(sprintf("%d passed, %d failed\n", n_ - fails, fails)); if (fails) quit(status = 1)
