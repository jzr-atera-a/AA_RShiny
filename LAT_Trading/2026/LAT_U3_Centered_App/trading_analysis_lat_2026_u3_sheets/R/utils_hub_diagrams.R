# R/utils_hub_diagrams.R - 24 Dec 2026 (1.15.0): diagrams saved in the Atera Operations Hub's own BigQuery tables.
# Every diagram made here is written to the Hub's tables in its dataset (default atera-2.Wonderfulp_March) with the
# Hub's own columns, numbering (next id after the highest), append-only uploads and packing tokens, so it also opens in
# the Hub (Knowledge & Library, Strategy & Analysis). Category is "LAT Trading" by default; Domain is "News" in the
# News & Context tab and chosen by the user elsewhere. The Hub's flex table has no Domain column and is NOT altered:
# its Topic starts with the domain instead ("News - 24 Dec 2026").
# The Hub's own parsing and drawing code is kept, unchanged, in hub_lib/ (copied from Atera Hub 1.4.37) and is loaded
# only when a diagram is first generated or opened, so the app starts as fast as before.
# Pure R (no Shiny reactivity): tests/test_hub_diagrams.R.

`%||%` <- function(a, b) if (is.null(a)) b else a

HUBD_PROJECT <- "atera-2"
HUBD_CATEGORY <- "LAT Trading"
HUBD_SOURCE_VERSION <- "Atera Hub 1.4.37"
hubd_dataset <- function() { v <- getOption("lat.hub_dataset", Sys.getenv("LAT_HUB_DATASET", "")); if (is.null(v) || !nzchar(v)) "Wonderfulp_March" else v }

HUBD_TABLES <- c(flex = "flex_comparison_tables", diagram = "strategy_diagrams", sixsigma = "six_sigma_diagrams",
                 sankey = "sankey_graphs", mindmap = "mindmap_nodes", kg = "knowledge_graph")
HUBD_TABLE_LABELS <- c(flex = "Comparison Tables", diagram = "Strategic Analysis", sixsigma = "Six Sigma",
                       sankey = "Sankey Flows", mindmap = "Mind Maps", kg = "Knowledge Graphs")

# The Hub's CREATE TABLE column lists, word for word (Atera Hub R/bns/utils_api.R bq_ddl()); tests compare them.
HUBD_SCHEMA <- list(
  flex = "id INTEGER, created_at TIMESTAMP, source STRING, category STRING, topic STRING, table_title STRING, row_dimension_label STRING, column_dimension_label STRING, row_index STRING, columns_data STRING, notes STRING",
  mindmap = "id INTEGER, created_at TIMESTAMP, source STRING, change_type STRING, category STRING, domain STRING, topic STRING, map_id STRING, map_title STRING, node_id STRING, node_label STRING, node_content STRING, parent_node_id STRING, cross_links STRING, sort_order INTEGER",
  kg = "id INTEGER, created_at TIMESTAMP, source STRING, change_type STRING, row_kind STRING, category STRING, domain STRING, topic STRING, graph_id STRING, graph_title STRING, entity_id STRING, entity_label STRING, entity_type STRING, entity_description STRING, relationship_id STRING, source_entity_id STRING, predicate STRING, target_entity_id STRING, relationship_description STRING, sort_order INTEGER",
  sankey = "id INTEGER, created_at TIMESTAMP, sankey_id STRING, title STRING, category STRING, domain STRING, topic STRING, is_template BOOL, source_sankey_id STRING, num_columns INTEGER, num_initial_rows INTEGER, row_kind STRING, component_ref STRING, column_index INTEGER, sequence_order INTEGER, label_text STRING, sub_text STRING, items_packed STRING, source_ref STRING, target_ref STRING, value_numeric FLOAT64, unit_label STRING, color_hint STRING, created_by STRING",
  diagram = "id INTEGER, created_at TIMESTAMP, diagram_id STRING, diagram_name STRING, diagram_type STRING, diagram_group STRING, category STRING, domain STRING, topic STRING, title STRING, is_template BOOL, source_diagram_id STRING, component_type STRING, layout_role STRING, grid_row INTEGER, grid_col INTEGER, quadrant_position STRING, sequence_order INTEGER, z_index INTEGER, pos_x FLOAT64, pos_y FLOAT64, width FLOAT64, height FLOAT64, label_text STRING, sub_text STRING, items_packed STRING, value_numeric FLOAT64, value_axis STRING, series_name STRING, unit_label STRING, axis_type STRING, axis_min FLOAT64, axis_max FLOAT64, metric_name STRING, color_hint STRING, icon_name STRING, created_by STRING, node_id STRING, parent_id STRING, branch_label STRING, probability FLOAT64, cash_flow FLOAT64, expected_value FLOAT64, anim_spec STRING",
  sixsigma = "id INTEGER, created_at TIMESTAMP, diagram_id STRING, diagram_name STRING, diagram_type STRING, diagram_group STRING, category STRING, domain STRING, topic STRING, title STRING, is_template BOOL, source_diagram_id STRING, component_type STRING, layout_role STRING, grid_row INTEGER, grid_col INTEGER, quadrant_position STRING, sequence_order INTEGER, z_index INTEGER, pos_x FLOAT64, pos_y FLOAT64, width FLOAT64, height FLOAT64, label_text STRING, sub_text STRING, items_packed STRING, value_numeric FLOAT64, value_axis STRING, series_name STRING, unit_label STRING, axis_type STRING, axis_min FLOAT64, axis_max FLOAT64, metric_name STRING, severity INTEGER, occurrence INTEGER, detection INTEGER, component_ref STRING, parent_ref STRING, color_hint STRING, icon_name STRING, created_by STRING, anim_spec STRING")
hubd_cols <- function(group) { p <- trimws(strsplit(HUBD_SCHEMA[[group]], ",", fixed = TRUE)[[1]]); stats::setNames(sub("^\\S+\\s+", "", p), sub("\\s.*$", "", p)) }
hubd_full <- function(group, dataset = hubd_dataset()) sprintf("%s.%s.%s", HUBD_PROJECT, dataset, HUBD_TABLES[[group]])
hubd_ddl <- function(group, dataset = hubd_dataset()) { cl <- hubd_cols(group)
  sprintf("CREATE TABLE IF NOT EXISTS `%s` (%s)", hubd_full(group, dataset),
          paste(ifelse(names(cl) == "created_at", "created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()", paste(names(cl), cl)), collapse = ", ")) }

# rows ready for upload, as the Hub's prepare_rows(): ids from start_id, created_at now, missing columns added, columns in
# table order and every column of its real type (an all-empty column is uploaded as its own type, never BOOLEAN)
hubd_prepare <- function(group, df, start_id, now = Sys.time(), source = "claude") {
  cl <- hubd_cols(group); df <- as.data.frame(df, stringsAsFactors = FALSE)
  df$id <- seq(as.integer(start_id), length.out = nrow(df)); df$created_at <- as.POSIXct(now, tz = "UTC")
  if ("source" %in% names(cl) && is.null(df$source)) df$source <- source
  if ("sort_order" %in% names(cl) && is.null(df$sort_order)) df$sort_order <- 0L
  for (k in names(cl)) { v <- df[[k]]; n <- nrow(df)
    df[[k]] <- switch(cl[[k]],
      INTEGER = suppressWarnings(as.integer(if (is.null(v)) rep(NA, n) else v)),
      FLOAT64 = suppressWarnings(as.numeric(if (is.null(v)) rep(NA, n) else v)),
      BOOL = { x <- if (is.null(v)) rep(FALSE, n) else v; as.logical(ifelse(is.na(x), FALSE, x)) },
      TIMESTAMP = df[[k]],
      { x <- if (is.null(v)) rep(if (group %in% c("flex", "mindmap", "kg")) "" else NA_character_, n) else as.character(v); x }) }
  df[, names(cl), drop = FALSE] }

# BigQuery backend (injectable: tests pass an in-memory one). query(sql) -> data.frame; upload(group, df).
hubd_bq <- function(project = HUBD_PROJECT, dataset = hubd_dataset()) list(
  dataset = dataset,
  query = function(sql) bigrquery::bq_table_download(bigrquery::bq_project_query(project, sql), quiet = TRUE),
  run = function(sql) invisible(bigrquery::bq_project_query(project, sql)),
  upload = function(group, df) bigrquery::bq_table_upload(bigrquery::bq_table(project, dataset, HUBD_TABLES[[group]]), df,
                                                           create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND"))
# the table exists check runs once per computer and dataset (like the calendar table)
hubd_marker <- function(group, dataset) file.path(path.expand("~"), sprintf(".lat_u3_bq_ready_hub_%s_%s", gsub("[^A-Za-z0-9_]", "_", dataset), group))
hubd_ensure <- function(group, bq = hubd_bq(), marker = TRUE) {
  m <- hubd_marker(group, bq$dataset); if (marker && file.exists(m)) return(invisible(FALSE))
  bq$run(hubd_ddl(group, bq$dataset)); if (marker) try(writeLines(format(Sys.time()), m), silent = TRUE); invisible(TRUE) }
hubd_next_id <- function(group, bq = hubd_bq()) {
  n <- tryCatch(as.integer(bq$query(sprintf("SELECT COALESCE(MAX(id), 0) AS max_id FROM `%s`", hubd_full(group, bq$dataset)))$max_id[1]) + 1L,
                error = function(e) { msg <- conditionMessage(e); if (grepl("not found|no such table|does not exist", msg, ignore.case = TRUE)) return(1L)
                  stop("Could not read the last row id of ", HUBD_TABLES[[group]], ", so nothing was saved (", msg, "). Please try again.", call. = FALSE) })
  if (length(n) != 1 || is.na(n)) 1L else n }
# save: ensure the table, number the rows, upload; returns list(table, n, first_id, last_id)
hubd_save <- function(group, df, bq = hubd_bq(), now = Sys.time(), source = "claude") {
  if (is.null(df) || !NROW(df)) stop("Nothing to save.", call. = FALSE)
  hubd_ensure(group, bq); id0 <- hubd_next_id(group, bq); rows <- hubd_prepare(group, df, id0, now, source)
  cat(sprintf("[Hub BigQuery] %d row(s) -> %s (ids %d-%d)\n", nrow(rows), hubd_full(group, bq$dataset), min(rows$id), max(rows$id)))
  bq$upload(group, rows); list(table = hubd_full(group, bq$dataset), n = nrow(rows), first_id = min(rows$id), last_id = max(rows$id), rows = rows) }
# the Domains already used under a Category in a table (the flex table has no Domain: empty)
hubd_domains <- function(group, category = HUBD_CATEGORY, bq = hubd_bq()) { if (group == "flex") return(character(0))
  d <- tryCatch(bq$query(sprintf("SELECT DISTINCT domain FROM `%s` WHERE category = '%s' AND domain IS NOT NULL ORDER BY domain", hubd_full(group, bq$dataset), gsub("'", "\\\\'", category)))$domain, error = function(e) character(0))
  sort(unique(as.character(d[!is.na(d) & nzchar(d)]))) }
hubd_categories <- function(group, bq = hubd_bq()) unique(c(HUBD_CATEGORY, tryCatch(as.character(bq$query(sprintf("SELECT DISTINCT category FROM `%s` WHERE category IS NOT NULL", hubd_full(group, bq$dataset)))$category), error = function(e) character(0))))
hubd_q <- function(x) gsub("'", "\\\\'", as.character(x))
hubd_id_col <- c(diagram = "diagram_id", sixsigma = "diagram_id", sankey = "sankey_id", mindmap = "map_id", kg = "graph_id", flex = "topic")
hubd_title_col <- c(diagram = "title", sixsigma = "title", sankey = "title", mindmap = "map_title", kg = "graph_title", flex = "table_title")
# saved LAT Trading diagrams of a table (newest first): id, title, domain, type, saved
hubd_list_saved <- function(group, category = HUBD_CATEGORY, type = NULL, bq = hubd_bq(), limit = 50) {
  idc <- hubd_id_col[[group]]; tc <- hubd_title_col[[group]]
  ty <- if (!is.null(type) && group %in% c("diagram", "sixsigma")) sprintf(" AND diagram_type = '%s'", hubd_q(type)) else ""
  dm <- if (group == "flex") "'' AS domain" else "ANY_VALUE(domain) AS domain"
  tryCatch(bq$query(sprintf("SELECT %s AS item_id, ANY_VALUE(%s) AS title, %s, MAX(created_at) AS saved FROM `%s` WHERE category = '%s'%s GROUP BY item_id ORDER BY saved DESC LIMIT %d",
                            idc, tc, dm, hubd_full(group, bq$dataset), hubd_q(category), ty, as.integer(limit))), error = function(e) NULL) }
hubd_read <- function(group, item_id, bq = hubd_bq()) bq$query(sprintf("SELECT * FROM `%s` WHERE %s = '%s' ORDER BY id", hubd_full(group, bq$dataset), hubd_id_col[[group]], hubd_q(item_id)))

# ---- the Hub's parsing and drawing code (hub_lib/), loaded once into its own environment ----------------------------
.hubd <- new.env(parent = emptyenv())
HUBD_LIB <- normalizePath("hub_lib", mustWork = FALSE)   # the app folder when global.R runs
hubd_lib_dir <- function() { for (d in c(HUBD_LIB, "hub_lib")) if (dir.exists(d)) return(d); "hub_lib" }
hubd_env <- function() {
  if (!is.null(.hubd$env)) return(.hubd$env)
  t0 <- Sys.time(); imp <- new.env(parent = globalenv())   # the Hub's code calls shiny / htmltools functions unprefixed
  for (p in c("htmltools", "shiny")) { x <- getNamespaceExports(p); x <- x[!grepl("^\\.", x)]; v <- mget(x, envir = asNamespace(p), inherits = TRUE, ifnotfound = list(NULL)); v <- v[!vapply(v, is.null, TRUE)]; list2env(v, envir = imp) }
  e <- new.env(parent = imp)
  for (f in c("utils_math_safe.R", "utils_common.R", "hub_content.R", "hub_charts.R", "utils_render_v2.R", "utils_render_v3.R", "utils_decision_tree.R"))
    sys.source(file.path(hubd_lib_dir(), f), envir = e, keep.source = FALSE)
  e$ai_strip_tags <- e$ai_strip_tags %||% function(text) text
  .hubd$env <- e; cat(sprintf("[Hub diagrams] drawing code loaded in %.2f s\n", as.numeric(difftime(Sys.time(), t0, units = "secs")))); e }
hubd_call <- function(fn, ...) { e <- hubd_env(); f <- get(fn, envir = e); utils::capture.output(r <- f(...), type = "output"); r }

# ---- what the app offers: diagram, Hub table, Hub type and group, built from data or by the Claude API, tabs ----------
HUBD_CATALOG <- data.frame(stringsAsFactors = FALSE, rbind(
  c("news_flex",  "News & Context comparison tables (Markets, Asset classes, Themes)", "flex",     "",                         "",                        "claude", "news"),
  c("spider",     "Spider / radar: compare markets for today",                   "diagram",  "spider_chart",             "competitive_positioning", "data",   "news,analyse,hedge"),
  c("wdm",        "Weighted Decision Matrix: which market today",                "diagram",  "weighted_decision_matrix", "decision_making_process", "data",   "news,analyse,hedge"),
  c("pestel",     "PESTEL: the macro backdrop of your markets",                  "diagram",  "pestel",                   "situational_analysis",    "claude", "news"),
  c("swot",       "SWOT: one market (news and your record)",                     "diagram",  "swot",                     "situational_analysis",    "claude", "news,analyse"),
  c("mindmap",    "Mind map: what drives your markets",                          "mindmap",  "",                         "",                        "claude", "news"),
  c("kg",         "Knowledge graph: drivers linked to markets",                  "kg",       "",                         "",                        "claude", "news"),
  c("dtree",      "Decision Tree (expected value): trade or stand aside",        "diagram",  "decision_tree",            "decision_making_process", "data",   "analyse"),
  c("pareto",     "Pareto: where the losses come from",                          "sixsigma", "pareto",                   "analyse",                 "data",   "review,stats"),
  c("fishbone",   "Fishbone: causes of losing trades",                           "sixsigma", "fishbone",                 "analyse",                 "claude", "review"),
  c("five_whys",  "Five Whys: one losing trade",                                 "sixsigma", "five_whys",                "analyse",                 "claude", "review"),
  c("fmea",       "FMEA: what can go wrong in your process",                     "sixsigma", "fmea_table",               "analyse",                 "claude", "review,setup"),
  c("control",    "Control chart: R per trade (discipline drift)",               "sixsigma", "control_chart",            "control",                 "data",   "stats"),
  c("sankey",     "Sankey: trades flowing market > set-up > result",             "sankey",   "",                         "",                        "data",   "stats"),
  c("hf_sankey",  "Sankey: portfolio allocations (Hedge Fund)",                  "sankey",   "",                         "",                        "data",   "hedge"),
  c("rules",      "Rules table: your trading plan",                              "diagram",  "rules_table",              "rules_guidelines",        "data",   "setup"),
  c("pdca",       "PDCA cycle: your weekly review loop",                         "diagram",  "pdca_cycle",               "decision_making_process", "claude", "review,setup"),
  c("qr_spider",  "Spider / radar: the strategies tested on this page",          "diagram",  "spider_chart",             "competitive_positioning", "data",   "quant"),   # 1.20.0: Quant Research
  c("qr_wdm",     "Weighted Decision Matrix: which strategy holds up best",      "diagram",  "weighted_decision_matrix", "decision_making_process", "data",   "quant"),
  c("qr_mindmap", "Mind map: what this research found",                          "mindmap",  "",                         "",                        "claude", "quant")))
names(HUBD_CATALOG) <- c("key", "label", "group", "hub_type", "hub_group", "made_by", "tabs")
HUBD_TABS <- c(news = "A2. News & Context", analyse = "B. Analyse & Place", review = "C. Review", stats = "E. Statistics & Backtest", setup = "Setup", hedge = "Hedge Fund", quant = "Quant Research")
HUBD_DOMAIN_SUGGEST <- c(news = "News", analyse = "Trade Decisions", review = "Trade Review", stats = "Performance", setup = "Trading Plan", hedge = "Portfolio", quant = "Quant Research")
hubd_for_tab <- function(tab) { k <- vapply(strsplit(HUBD_CATALOG$tabs, ","), function(x) tab %in% x, TRUE); x <- HUBD_CATALOG[k & HUBD_CATALOG$key != "news_flex", , drop = FALSE]; x }
hubd_info <- function(key) { r <- HUBD_CATALOG[HUBD_CATALOG$key == key, , drop = FALSE]; if (!nrow(r)) stop("Unknown diagram: ", key); as.list(r[1, ]) }

# ---- Hub text format writers (the same bracket-tag text the Hub's Claude prompts ask for) ----------------------------
hubd_clean <- function(x) { x <- gsub("[\r\n]+", " ", as.character(x %||% "")); x <- gsub("\\|\\|\\|[A-Z]+\\|\\|\\|", ", ", x); x[is.na(x)] <- ""; trimws(x) }
hubd_block <- function(...) { a <- list(...); a <- a[!vapply(a, is.null, TRUE)]
  paste(sprintf("[%s]: %s", names(a), vapply(a, function(v) { v <- hubd_clean(v[1]); if (!nzchar(v)) "N/A" else v }, "")), collapse = "\n") }
hubd_meta <- function(...) paste(sprintf("[%s]", vapply(list(...), function(v) hubd_clean(v), "")), collapse = "\n")
hubd_text <- function(meta, blocks) paste0(meta, "\n\n", paste(blocks, collapse = "\n\n"), "\n")
hubd_num <- function(x, d = 2) { x <- suppressWarnings(as.numeric(x)); ifelse(is.finite(x), format(round(x, d), nsmall = 0, scientific = FALSE, trim = TRUE), "N/A") }
hubd_sep <- function(group) if (group == "sixsigma") "|||SSITEM|||" else "|||DIAGITEM|||"

# scores of markets for today, from the News & Context markets table (numbers computed by the app)
hubd_market_scores <- function(mk, win = NULL) {
  if (is.null(mk) || !NROW(mk)) return(NULL); g <- function(k) suppressWarnings(as.numeric(mk[[k]] %||% rep(NA, nrow(mk))))
  conf <- g("bias_conf"); agree <- ifelse(is.na(mk$bias_fit %||% NA), NA, ifelse(mk$bias_fit %in% "agrees", 1, ifelse(mk$bias_fit %in% "neutral", 0.5, 0)))
  pos <- g("range_pos"); tr <- as.character(mk$trend %||% rep("", nrow(mk))); room <- ifelse(tr == "Up", 100 - pos, ifelse(tr == "Down", pos, 50 - abs(pos - 50)))
  wr <- if (!is.null(win)) vapply(mk$code, function(cd) { v <- win[[cd]]; if (is.null(v)) NA_real_ else v }, 0) else rep(NA_real_, nrow(mk))
  data.frame(market = mk$label, code = mk$code, adx = g("adx"), move_atr = abs(g("move_atr")), room = room, atr_pct = g("atr_pct"), bias_conf = ifelse(is.na(conf), 0, conf),
             agree = ifelse(is.na(agree), 0.5, agree), events = ifelse(is.na(g("events")), 0, g("events")), win_rate = wr, stringsAsFactors = FALSE) }

hubd_spider_text <- function(sc, domain = "News", topic = "Markets today", title = NULL) {
  sc <- utils::head(sc[order(-sc$adx), , drop = FALSE], 4); if (nrow(sc) < 2) stop("At least two markets with prices are needed for the spider chart.", call. = FALSE)
  ax <- list(list("a1", "Trend (ADX)", "Trend", 0, 60, "higher", 3, "adx"), list("a2", "Move in ATRs", "Trend", 0, 8, "higher", 2, "move_atr"),
             list("a3", "Room to run", "Trend", 0, 100, "higher", 2, "room"), list("a4", "Daily range %", "Risk", 0, 5, "lower", 2, "atr_pct"),
             list("a5", "Bias confidence", "News", 0, 3, "higher", 2, "bias_conf"), list("a6", "Bias agrees", "News", 0, 1, "higher", 3, "agree"),
             list("a7", "Events next 5 days", "Risk", 0, 6, "lower", 2, "events"), list("a8", "Your win rate", "Record", 0, 100, "higher", 1, "win_rate"))
  b <- c(hubd_block(component_type = "title", layout_role = "title", label_text = title %||% paste("Markets compared for today,", format(Sys.Date(), "%d %b %Y")),
                    sub_text = "Which market has the cleanest trend and the least news risk today? (all values computed by the app)"))
  for (a in ax) b <- c(b, hubd_block(component_type = "axis", layout_role = "axis", node_id = a[[1]], label_text = a[[2]], branch_label = a[[3]], axis_min = a[[4]], axis_max = a[[5]], axis_type = a[[6]], value_numeric = a[[7]]))
  for (i in seq_len(nrow(sc))) b <- c(b, hubd_block(component_type = "series", layout_role = if (i == 1) "subject" else "rival", sequence_order = i, label_text = sc$market[i], sub_text = paste("Market", sc$code[i])))
  for (a in ax) for (i in seq_len(nrow(sc))) { v <- sc[[a[[8]]]][i]; if (!is.finite(v)) v <- if (a[[8]] == "win_rate") 50 else 0
    b <- c(b, hubd_block(component_type = "score", layout_role = "score", parent_id = a[[1]], series_name = sc$market[i], value_numeric = round(min(max(v, a[[4]]), a[[5]]), 2),
                         sub_text = if (a[[8]] == "win_rate" && !is.finite(sc[[a[[8]]]][i])) "no closed trades yet: 50 used" else "computed by the app")) }
  best <- sc$market[1]
  b <- c(b, hubd_block(component_type = "insight", layout_role = "note", label_text = paste(best, "has the strongest daily trend (ADX) of the markets compared."), sub_text = "Ranked by ADX; check the news risk axes before trading."))
  hubd_text(hubd_meta("spider_chart", "competitive_positioning", HUBD_CATEGORY, domain, topic, title %||% "Markets compared for today"), b) }

hubd_score10 <- function(x, lo, hi, reverse = FALSE) { s <- 1 + 9 * (pmin(pmax(x, lo), hi) - lo) / (hi - lo); s[!is.finite(s)] <- 5; round(if (reverse) 11 - s else s) }
HUBD_WDM_CRITERIA <- list(list("Trend strength", 25, "adx", 10, 45, FALSE), list("Bias agrees with trend", 20, "agree", 0, 1, FALSE), list("Room to run", 15, "room", 0, 100, FALSE),
                          list("Low event risk", 15, "events", 0, 5, TRUE), list("Your win rate here", 15, "win_rate", 20, 70, FALSE), list("Calm daily range", 10, "atr_pct", 0.3, 3, TRUE))
hubd_wdm_text <- function(sc, domain = "News", topic = "Markets today", title = NULL, criteria = HUBD_WDM_CRITERIA, cell_note = "scored by the app from today's figures") {
  sc <- utils::head(sc[order(-sc$adx), , drop = FALSE], 6); if (nrow(sc) < 2) stop("At least two markets with prices are needed for the decision matrix.", call. = FALSE)
  b <- hubd_block(component_type = "title", layout_role = "title", label_text = title %||% "Which market to trade today")
  b <- c(b, hubd_block(component_type = "table_cell", layout_role = "grid_cell", grid_row = 1, grid_col = 1, label_text = "Criterion (weight)", items_packed = "N/A"))
  for (j in seq_len(nrow(sc))) b <- c(b, hubd_block(component_type = "table_cell", layout_role = "grid_cell", grid_row = 1, grid_col = j + 1, label_text = sc$market[j], items_packed = "N/A"))
  for (i in seq_along(criteria)) { cr <- criteria[[i]]
    b <- c(b, hubd_block(component_type = "table_cell", layout_role = "grid_cell", grid_row = i + 1, grid_col = 1, label_text = sprintf("%s (%d%%)", cr[[1]], cr[[2]]), items_packed = "N/A"))
    s <- hubd_score10(sc[[cr[[3]]]], cr[[4]], cr[[5]], cr[[6]])
    for (j in seq_len(nrow(sc))) b <- c(b, hubd_block(component_type = "table_cell", layout_role = "grid_cell", grid_row = i + 1, grid_col = j + 1, label_text = s[j], items_packed = cell_note)) }
  hubd_text(hubd_meta("weighted_decision_matrix", "decision_making_process", HUBD_CATEGORY, domain, topic, title %||% "Which market to trade today"), b) }

# closed trades (Capital.com and IG, shaped like cc_trades) -> R, result, market, set-up, session
hubd_closed <- function(tr) {
  if (is.null(tr) || !NROW(tr)) return(NULL); t <- tr[(tr$status %||% "") %in% "CLOSED", , drop = FALSE]; if (!nrow(t)) return(NULL)
  num <- function(k) suppressWarnings(as.numeric(t[[k]] %||% rep(NA, nrow(t))))
  pnl <- num("pnl_account_booked"); pnl[!is.finite(pnl)] <- num("pnl_account_est")[!is.finite(pnl)]; risk <- num("risk_account")
  r <- ifelse(is.finite(risk) & risk > 0, pnl / risk, NA_real_)
  ts <- suppressWarnings(as.POSIXct(t$entry_ts %||% t$placed_ts %||% NA, tz = "UTC")); h <- as.integer(format(ts, "%H", tz = "Europe/London"))
  ses <- ifelse(is.na(h), "Unknown", ifelse(h < 8, "Asia (before 08:00)", ifelse(h < 13, "London morning", ifelse(h < 17, "London / New York", "US afternoon / evening"))))
  set <- trimws(as.character(t$setup_tech %||% t$strategy %||% rep("", nrow(t)))); set2 <- trimws(as.character(t$strategy %||% rep("", nrow(t)))); set[!nzchar(set) | is.na(set)] <- set2[!nzchar(set) | is.na(set)]
  set[is.na(set) | !nzchar(set)] <- "No set-up recorded"; set <- substr(set, 1, 40)
  mk <- as.character(t$market_name %||% t$epic); mk[is.na(mk) | !nzchar(mk)] <- as.character(t$epic)[is.na(mk) | !nzchar(mk)]
  cause <- trimws(as.character(t$deviation_type %||% rep("", nrow(t)))); ex <- trimws(as.character(t$exit_reason %||% t$exit_code %||% rep("", nrow(t))))
  cause[is.na(cause) | !nzchar(cause)] <- ex[is.na(cause) | !nzchar(cause)]; cause[is.na(cause) | !nzchar(cause)] <- "No reason recorded"; cause <- substr(cause, 1, 50)
  d <- data.frame(trade_id = t$trade_id, market = mk, epic = as.character(t$epic), setup = set, session = ses, pnl = pnl, risk = risk, r = r, cause = cause,
                  plan_followed = as.character(t$plan_followed %||% NA), lessons = as.character(t$lessons %||% NA), deviation_note = as.character(t$deviation_note %||% NA),
                  exit_reason = ex, direction = as.character(t$direction %||% NA), entry_ts = ts, stringsAsFactors = FALSE)
  d$result <- ifelse(!is.finite(d$pnl), "Unknown", ifelse(d$pnl > 0, "Win", ifelse(d$pnl < 0, "Loss", "Break-even")))
  d[order(d$entry_ts), , drop = FALSE] }
hubd_win_rates <- function(cl, min_n = 3) { if (is.null(cl) || !nrow(cl)) return(list()); out <- list()
  for (e in unique(cl$epic)) { x <- cl[cl$epic == e & cl$result %in% c("Win", "Loss", "Break-even"), , drop = FALSE]; if (nrow(x) >= min_n) out[[toupper(e)]] <- 100 * mean(x$result == "Win") }
  out }

hubd_pareto_text <- function(cl, by = c("cause", "market", "setup", "session"), domain = "Trade Review", topic = "Losing trades", title = NULL) {
  by <- match.arg(by); if (is.null(cl)) stop("No closed trades yet.", call. = FALSE); l <- cl[cl$result == "Loss" & is.finite(cl$pnl), , drop = FALSE]
  if (nrow(l) < 2) stop("At least two losing trades are needed for a Pareto chart.", call. = FALSE)
  a <- stats::aggregate(list(v = abs(l$pnl)), list(k = l[[by]]), sum); a <- a[order(-a$v), , drop = FALSE]
  if (nrow(a) > 8) a <- rbind(a[1:7, ], data.frame(k = "Other", v = sum(a$v[8:nrow(a)])))
  lab <- c(cause = "reason", market = "market", setup = "set-up", session = "session")[[by]]
  b <- hubd_block(component_type = "title", layout_role = "title", label_text = title %||% sprintf("Where the losses come from, by %s (%d losing trades)", lab, nrow(l)))
  for (i in seq_len(nrow(a))) b <- c(b, hubd_block(component_type = "data_point", layout_role = "node", sequence_order = i, label_text = a$k[i], value_numeric = round(a$v[i], 2), unit_label = "account currency lost", metric_name = "Total loss"))
  hubd_text(hubd_meta("pareto", "analyse", HUBD_CATEGORY, domain, topic, title %||% sprintf("Losses by %s", lab)), b) }

hubd_control_text <- function(cl, n = 20, domain = "Performance", topic = "R per trade", title = NULL) {
  x <- if (is.null(cl)) NULL else cl[is.finite(cl$r), , drop = FALSE]; if (is.null(x) || nrow(x) < 5) stop("At least five closed trades with their risk recorded are needed for the control chart.", call. = FALSE)
  x <- utils::tail(x, n); b <- hubd_block(component_type = "title", layout_role = "title", label_text = title %||% sprintf("R per trade, last %d closed trades", nrow(x)))
  for (i in seq_len(nrow(x))) b <- c(b, hubd_block(component_type = "data_point", layout_role = "node", sequence_order = i, label_text = sprintf("%s %s", format(x$entry_ts[i], "%d %b"), x$market[i]),
                                                   value_numeric = round(x$r[i], 2), metric_name = "R multiple per trade", unit_label = "R"))
  hubd_text(hubd_meta("control_chart", "control", HUBD_CATEGORY, domain, topic, title %||% "R per trade"), b) }

# decision tree for one market: take the set-up (win / loss / scratch from your record) or stand aside
hubd_dtree_text <- function(cl, market = NULL, risk_amount = NA, domain = "Trade Decisions", topic = NULL, title = NULL, min_n = 5) {
  if (is.null(cl)) stop("No closed trades yet: the chances come from your record.", call. = FALSE)
  x <- cl[cl$result %in% c("Win", "Loss", "Break-even") & is.finite(cl$pnl), , drop = FALSE]; scope <- "all your closed trades"
  if (!is.null(market) && nzchar(market)) { y <- x[toupper(x$epic) == toupper(market) | x$market == market, , drop = FALSE]; if (nrow(y) >= min_n) { x <- y; scope <- paste("your closed trades on", market) } }
  if (nrow(x) < min_n) stop(sprintf("At least %d closed trades are needed (you have %d).", min_n, nrow(x)), call. = FALSE)
  w <- x[x$result == "Win", ]; l <- x[x$result == "Loss", ]; s <- x[x$result == "Break-even", ]; n <- nrow(x)
  pw <- nrow(w) / n; pl <- nrow(l) / n; ps <- 1 - pw - pl
  aw <- if (nrow(w)) mean(w$pnl) else 0; al <- if (nrow(l)) mean(l$pnl) else 0
  if (is.finite(risk_amount) && risk_amount > 0) { rw <- mean(w$r, na.rm = TRUE); rl <- mean(l$r, na.rm = TRUE); if (is.finite(rw)) aw <- rw * risk_amount; if (is.finite(rl)) al <- rl * risk_amount }
  nm <- market %||% "today's market"; if (!nzchar(nm)) nm <- "today's market"
  ttl <- title %||% sprintf("Trade %s today or stand aside? (chances from %s, %d trades)", nm, scope, n)
  b <- c(hubd_block(component_type = "title", layout_role = "title", label_text = ttl, metric_name = "maximise"),
         hubd_block(component_type = "decision_node", layout_role = "node", node_id = "d1", parent_id = "N/A", branch_label = "N/A", probability = "N/A", cash_flow = "N/A", value_numeric = "N/A", label_text = paste("Trade", nm, "today?")),
         hubd_block(component_type = "chance_node", layout_role = "node", node_id = "c1", parent_id = "d1", branch_label = "Take the set-up", probability = "N/A", cash_flow = 0, value_numeric = "N/A", label_text = "How the trade ends"),
         hubd_block(component_type = "end_node", layout_role = "node", node_id = "e1", parent_id = "c1", branch_label = sprintf("Win (%d of %d)", nrow(w), n), probability = round(pw, 4), cash_flow = 0, value_numeric = round(aw, 2), label_text = "Average win"),
         hubd_block(component_type = "end_node", layout_role = "node", node_id = "e2", parent_id = "c1", branch_label = sprintf("Loss (%d of %d)", nrow(l), n), probability = round(if (ps > 0) pl else 1 - round(pw, 4), 4), cash_flow = 0, value_numeric = round(al, 2), label_text = "Average loss"))
  if (ps > 0) b <- c(b, hubd_block(component_type = "end_node", layout_role = "node", node_id = "e3", parent_id = "c1", branch_label = sprintf("Break-even (%d of %d)", nrow(s), n),
                                   probability = round(1 - round(pw, 4) - round(pl, 4), 4), cash_flow = 0, value_numeric = 0, label_text = "Scratch"))
  b <- c(b, hubd_block(component_type = "end_node", layout_role = "node", node_id = "e4", parent_id = "d1", branch_label = "Stand aside", probability = "N/A", cash_flow = 0, value_numeric = 0, label_text = "No trade"))
  hubd_text(hubd_meta("decision_tree", "decision_making_process", HUBD_CATEGORY, domain, topic %||% paste("Trade or stand aside:", nm), ttl), b) }

# the trading plan as a rules table: your own five rules first, then the numbers set in Setup
hubd_rules_text <- function(plan, domain = "Trading Plan", topic = "My trading plan", title = NULL) {
  r <- trimws(as.character(plan$rules %||% character(0))); r <- r[!is.na(r) & nzchar(r)]
  num <- function(k) { v <- suppressWarnings(as.numeric(plan[[k]])); if (length(v) && is.finite(v[1])) v[1] else NA }
  rows <- lapply(r, function(x) list(x, "Your own rule (Setup, Rule of Five).", "Checked on every ticket in B."))
  if (is.finite(num("risk"))) rows <- c(rows, list(list(sprintf("Risk at most %s%% of the account per trade", num("risk")), "Plan setting: the size is worked out from the stop so one loss stays small.", "Ticket size from your risk")))
  if (is.finite(num("cap"))) rows <- c(rows, list(list(sprintf("Keep total open risk under %s%%", num("cap")), "Plan setting: several open trades cannot add up to a large loss.", "A new deal over the cap is refused")))
  if (is.finite(num("min_rrr"))) rows <- c(rows, list(list(sprintf("Only take trades with R:R of %s or more", num("min_rrr")), "Plan setting: wins must pay for the losses.", "Orders below it are refused")))
  if (is.finite(num("adx_t"))) rows <- c(rows, list(list(sprintf("Trade trends when ADX is %s or more; ranges at %s or less", num("adx_t"), num("adx_r")), "Plan setting: the set-up must match the market regime.", "Regime on the Morning Sheet")))
  if (!length(rows)) stop("No plan rules yet: type your rules and settings in Setup first.", call. = FALSE)
  rows <- utils::head(rows, 12); b <- hubd_block(component_type = "title", layout_role = "title", label_text = title %||% "My trading plan rules")
  for (i in seq_along(rows)) b <- c(b, hubd_block(component_type = "table_cell", layout_role = "grid_cell", sequence_order = i, label_text = rows[[i]][[1]], sub_text = paste(rows[[i]][[2]], "Source: my trading plan (Setup)."), items_packed = rows[[i]][[3]]))
  hubd_text(hubd_meta("rules_table", "rules_guidelines", HUBD_CATEGORY, domain, topic, title %||% "My trading plan rules"), b) }

# Sankey from columns of labels (counts of trades or weights): list of character vectors, one per column, same length
hubd_sankey_text <- function(cols, values = NULL, unit = "trades", domain = "Performance", topic = "Trade flow", title = "Trades: market > set-up > result", col_names = NULL) {
  k <- length(cols); n <- length(cols[[1]]); if (n < 2 || k < 2) stop("Not enough trades for a Sankey diagram.", call. = FALSE)
  v <- values %||% rep(1, n); refs <- list(); b <- character(0); colours <- c("accent_blue", "accent_teal", "accent_green", "accent_orange", "accent_purple")
  for (j in seq_len(k)) { u <- unique(cols[[j]]); refs[[j]] <- stats::setNames(sprintf("c%dn%d", j, seq_along(u)), u)
    for (i in seq_along(u)) b <- c(b, hubd_block(row_kind = "node", component_ref = refs[[j]][[i]], column_index = j, sequence_order = i, label_text = u[i],
                                                sub_text = if (!is.null(col_names)) col_names[j] else "N/A", items_packed = "N/A",
                                                color_hint = if (u[i] %in% c("Win", "Loss", "Break-even")) c(Win = "accent_green", Loss = "accent_orange", `Break-even` = "neutral_dark")[[u[i]]] else colours[(j - 1) %% 5 + 1]))
    if (j > 1) { a <- stats::aggregate(list(v = v), list(s = cols[[j - 1]], t = cols[[j]]), sum)
      for (i in seq_len(nrow(a))) if (a$v[i] > 0) b <- c(b, hubd_block(row_kind = "link", source_ref = refs[[j - 1]][[a$s[i]]], target_ref = refs[[j]][[a$t[i]]], value_numeric = round(a$v[i], 4), unit_label = unit)) } }
  hubd_text(hubd_meta(k, n, HUBD_CATEGORY, domain, topic, title), b) }
hubd_sankey_trades <- function(cl, domain = "Performance") { if (is.null(cl)) stop("No closed trades yet.", call. = FALSE); x <- cl[cl$result != "Unknown", , drop = FALSE]
  if (nrow(x) < 3) stop("At least three closed trades are needed for the Sankey diagram.", call. = FALSE)
  hubd_sankey_text(list(x$market, x$setup, x$result), unit = "trades", domain = domain, topic = "Trade flow", title = sprintf("%d closed trades: market > set-up > result", nrow(x)), col_names = c("Market", "Set-up", "Result")) }
# portfolios -> holdings, by weight (%)
hubd_sankey_portfolios <- function(pf, domain = "Portfolio") { if (is.null(pf) || !nrow(pf)) stop("No portfolios to draw.", call. = FALSE)
  hubd_sankey_text(list(as.character(pf$portfolio), as.character(pf$holding)), values = as.numeric(pf$weight), unit = "% weight", domain = domain, topic = "Portfolio allocations",
                   title = "Hedge Fund portfolios: weight of each holding", col_names = c("Portfolio", "Holding")) }

# ---- the Claude API: the Hub's own prompt (so the reply is in the Hub's format) with the app's facts as the request ----
hubd_prompt <- function(key, domain, topic, title_hint, request) { i <- hubd_info(key); e <- hubd_env()
  if (i$made_by != "claude") stop("This diagram is built from the app's data, not by the Claude API.", call. = FALSE)
  switch(i$group,
    diagram = e$generate_diagram_prompt(i$hub_type, i$hub_group, HUBD_CATEGORY, domain, topic, title_hint, request),
    sixsigma = e$generate_sixsigma_prompt(i$hub_type, i$hub_group, HUBD_CATEGORY, domain, topic, title_hint, request),
    mindmap = e$generate_mindmap_prompt(HUBD_CATEGORY, domain, topic, title_hint, request, max_nodes = 16, max_depth = 3, max_root_children = 6),
    kg = e$generate_kg_prompt(HUBD_CATEGORY, domain, topic, title_hint, request, max_entities = 16, max_relationships = 22),
    stop("This diagram is built from the app's data, not by the Claude API.")) }
HUBD_FACTS_RULE <- "Use ONLY the facts given below (they come from the trader's app and its web research summary). Do not invent prices, dates, events or figures. Keep every item specific to these markets and this trader."

# text -> rows of the Hub's table (the Hub's own parsers), ready for hubd_save()
hubd_rows <- function(key, text, domain = NULL, topic = NULL, created_by = "lat_trading_app") { i <- hubd_info(key); e <- hubd_env()
  rows <- switch(i$group,
    diagram = { id <- e$generate_new_diagram_id(topic %||% i$key); hubd_call("parse_diagram_text", text, id, created_by = created_by) },
    sixsigma = { id <- e$generate_new_sixsigma_id(topic %||% i$key); hubd_call("parse_sixsigma_text", text, id, created_by = created_by) },
    sankey = { id <- e$generate_new_sankey_id(topic %||% i$key); hubd_call("parse_sankey_text", text, id, created_by = created_by) },
    mindmap = { p <- hubd_call("parse_mindmap_creation_text", text); d <- p$nodes; d$change_type <- "create"; d$category <- p$category; d$domain <- p$domain; d$topic <- p$topic
      d$map_id <- e$generate_new_map_id(p$topic); d$map_title <- p$map_title; d },
    kg = { p <- hubd_call("parse_kg_creation_text", text); gid <- e$generate_new_graph_id(p$topic); en <- p$entities; re <- p$relationships
      a <- data.frame(change_type = "create", row_kind = "entity", category = p$category, domain = p$domain, topic = p$topic, graph_id = gid, graph_title = p$graph_title,
                      entity_id = en$entity_id, entity_label = en$entity_label, entity_type = en$entity_type, entity_description = en$entity_description,
                      relationship_id = "", source_entity_id = "", predicate = "", target_entity_id = "", relationship_description = "", sort_order = en$sort_order, stringsAsFactors = FALSE)
      r <- if (NROW(re)) data.frame(change_type = "create", row_kind = "relationship", category = p$category, domain = p$domain, topic = p$topic, graph_id = gid, graph_title = p$graph_title,
                      entity_id = "", entity_label = "", entity_type = "", entity_description = "", relationship_id = re$relationship_id, source_entity_id = re$source_entity_id,
                      predicate = re$predicate, target_entity_id = re$target_entity_id, relationship_description = re$relationship_description, sort_order = re$sort_order, stringsAsFactors = FALSE) else NULL
      rbind(a, r) },
    stop("Unknown table"))
  if (!is.null(domain) && "domain" %in% names(rows)) rows$domain <- domain
  if (!is.null(rows$category)) rows$category[is.na(rows$category) | !nzchar(rows$category)] <- HUBD_CATEGORY
  rows }

# ---- drawing ----------------------------------------------------------------------------------------------------------
# strategy / six sigma: the Hub's renderer; sankey: plotly; mind map: a tree; knowledge graph: a network (plotly)
hubd_render <- function(group, rows) {
  if (is.null(rows) || !NROW(rows)) return(htmltools::tags$div("Nothing to draw."))
  type <- as.character(rows$diagram_type[1] %||% "")
  v <- switch(group,
    diagram = tryCatch(hubd_call("render_diagram", rows, type), error = function(e) htmltools::tags$div(class = "status-error", "Could not draw: ", conditionMessage(e))),
    sixsigma = tryCatch(hubd_call("render_sixsigma", rows, type), error = function(e) htmltools::tags$div(class = "status-error", "Could not draw: ", conditionMessage(e))),
    sankey = hubd_sankey_plot(rows), mindmap = hubd_tree_plot(rows), kg = hubd_graph_plot(rows),
    htmltools::tags$div("No drawing for this table."))
  htmltools::tags$div(class = "hubd", v) }

hubd_sankey_plot <- function(rows) {
  n <- rows[rows$row_kind == "node", , drop = FALSE]; l <- rows[rows$row_kind == "link", , drop = FALSE]; n <- n[order(n$column_index, n$sequence_order), , drop = FALSE]
  idx <- stats::setNames(seq_len(nrow(n)) - 1L, n$component_ref); pal <- c(accent_blue = "#2563EB", accent_teal = "#008A82", accent_green = "#16A34A", accent_orange = "#EA580C", accent_purple = "#7C3AED", neutral_dark = "#334155")
  col <- unname(pal[as.character(n$color_hint)]); col[is.na(col)] <- "#008A82"; k <- max(n$column_index, na.rm = TRUE)
  x <- (n$column_index - 1) / max(1, k - 1) * 0.98 + 0.01
  p <- plotly::plot_ly(type = "sankey", arrangement = "snap", height = max(420, 34 * max(table(n$column_index))), node = list(label = n$label_text, color = col, x = x, pad = 14, thickness = 18, line = list(color = "#ffffff", width = 0.5)),
                       link = list(source = unname(idx[l$source_ref]), target = unname(idx[l$target_ref]), value = l$value_numeric, color = "rgba(0,138,130,0.25)",
                                   hovertemplate = paste0("%{source.label} \u2192 %{target.label}: %{value} ", l$unit_label[1] %||% "", "<extra></extra>")))
  plotly::layout(p, title = list(text = rows$title[1], font = list(size = 15, color = "#002C3C")), font = list(size = 12, color = "#002C3C"), margin = list(l = 10, r = 10, t = 50, b = 10)) }

hubd_tree_plot <- function(rows) {
  d <- rows; d$parent_node_id[is.na(d$parent_node_id)] <- ""; root <- d$node_id[!nzchar(d$parent_node_id) | !d$parent_node_id %in% d$node_id]
  item <- function(id, depth) { r <- d[d$node_id == id, , drop = FALSE][1, ]; kids <- d$node_id[d$parent_node_id == id]
    htmltools::tags$li(htmltools::tags$div(class = paste0("hubd-mm-node hubd-mm-d", min(depth, 3)), htmltools::tags$b(r$node_label), if (nzchar(r$node_content %||% "")) htmltools::tags$div(class = "hubd-mm-txt", r$node_content)),
                       if (length(kids)) htmltools::tags$ul(lapply(kids, item, depth = depth + 1))) }
  htmltools::tags$div(class = "hubd-mm", htmltools::tags$h4(rows$map_title[1]), htmltools::tags$ul(lapply(root, item, depth = 0))) }

hubd_graph_plot <- function(rows) {
  en <- rows[rows$row_kind == "entity", , drop = FALSE]; re <- rows[rows$row_kind == "relationship", , drop = FALSE]; m <- nrow(en); if (!m) return(htmltools::tags$div("No entities."))
  ty <- unique(en$entity_type); ang <- 2 * pi * (seq_len(m) - 1) / m; ord <- order(match(en$entity_type, ty)); x <- y <- numeric(m); x[ord] <- cos(ang); y[ord] <- sin(ang)
  pos <- stats::setNames(seq_len(m), en$entity_id); pal <- c("#008A82", "#2563EB", "#EA580C", "#7C3AED", "#16A34A", "#B45309", "#DB2777", "#334155")
  p <- plotly::plot_ly(height = 560)
  for (i in seq_len(nrow(re))) { a <- pos[[re$source_entity_id[i]]] %||% NA; b <- pos[[re$target_entity_id[i]]] %||% NA; if (is.na(a) || is.na(b)) next
    p <- plotly::add_annotations(p, x = x[b] * 0.93 + x[a] * 0.07, y = y[b] * 0.93 + y[a] * 0.07, ax = x[a], ay = y[a], xref = "x", yref = "y", axref = "x", ayref = "y", text = "", showarrow = TRUE, arrowhead = 2, arrowsize = 1, arrowcolor = "#94A3B8")
    p <- plotly::add_text(p, x = (x[a] + x[b]) / 2, y = (y[a] + y[b]) / 2, text = re$predicate[i], textfont = list(size = 10, color = "#475569"), hovertext = re$relationship_description[i], hoverinfo = "text", showlegend = FALSE) }
  for (k in seq_along(ty)) { s <- which(en$entity_type == ty[k])
    p <- plotly::add_markers(p, x = x[s], y = y[s], marker = list(size = 22, color = pal[(k - 1) %% 8 + 1], line = list(color = "#fff", width = 2)), name = ty[k], text = en$entity_description[s], hoverinfo = "text")
    p <- plotly::add_text(p, x = x[s], y = y[s] - 0.13, text = en$entity_label[s], textfont = list(size = 12, color = "#002C3C"), showlegend = FALSE, hoverinfo = "none") }
  ax <- list(visible = FALSE, range = c(-1.35, 1.35))
  plotly::layout(p, title = list(text = rows$graph_title[1], font = list(size = 15, color = "#002C3C")), xaxis = ax, yaxis = c(ax, list(scaleanchor = "x")),
                 legend = list(orientation = "h", y = -0.05), margin = list(l = 10, r = 10, t = 50, b = 30)) }

# ---- 25 Dec 2026 (1.16.0): the Hub 1.4.44 content options - "Include animation" and "Include LaTeX expressions" -------
# Both are off unless the user ticks them. Animation: the Hub's anim_spec JSON is saved on every row (strategy and Six
# Sigma tables), the Hub's renderer marks the diagram and the Hub's engine (www/js/hub_anim.js, loaded on demand) adds an
# Animate button with speeds 0.25x-2x; nothing moves until it is pressed. LaTeX: the formulas of the diagram, typeset by
# MathJax (loaded on demand) in the Hub's caption under the diagram. The explanation block (what it shows, how to read it,
# key takeaways, what to do, limits) comes with every diagram, as in the Hub.
HUBD_ANIM_GROUPS <- c("diagram", "sixsigma")   # Sankey, mind map and graph are drawn by this app (plotly / HTML): no Animate
HUBD_SPEEDS <- c("0.25x" = 0.25, "0.5x" = 0.5, "1x" = 1, "2x" = 2)
hubd_fm <- function(...) { x <- list(...); data.frame(id = paste0("F", seq_along(x)), label = vapply(x, `[`, "", 1), latex = vapply(x, `[`, "", 2), meaning = vapply(x, `[`, "", 3), stringsAsFactors = FALSE) }
# the formulas each data-built diagram really uses (the app's own rules), shown only when LaTeX is ticked
HUBD_FORMULAS <- list(
  spider = hubd_fm(c("Trend strength", "ADX_{14} = \\frac{1}{14}\\sum_{t} DX_t,\\; DX = 100\\,\\frac{|DI^{+} - DI^{-}|}{DI^{+} + DI^{-}}", "DI: directional indicators over 14 days"),
                   c("Move in ATRs", "m = \\frac{C_t - C_{t-10}}{ATR_{10}}", "C: daily close; ATR: average true range of 10 days"),
                   c("Room to run", "r = 100 - 100\\,\\frac{C_t - L_{10}}{H_{10} - L_{10}}", "H, L: 2-week high and low (up-trend; mirrored for a down-trend)")),
  wdm = hubd_fm(c("Weighted score of a market", "S_j = \\sum_{i} w_i\\, s_{ij},\\quad \\sum_i w_i = 1", "w: criterion weight; s: score 1-10 of market j"),
                c("Score from a figure", "s = 1 + 9\\,\\frac{x - x_{min}}{x_{max} - x_{min}}", "reversed (11 - s) where lower is better")),
  dtree = hubd_fm(c("Expected value of taking the set-up", "EV = p_W\\,\\bar{W} + p_L\\,\\bar{L} + p_B \\cdot 0", "p: share of your trades that won, lost, broke even; W, L: average win, loss"),
                  c("Average R as payoff", "\\bar{W} = \\bar{R}_W \\times \\text{risk}", "R: P/L divided by the money risked")),
  pareto = hubd_fm(c("Cumulative share", "c_k = 100\\,\\frac{\\sum_{i=1}^{k} v_{(i)}}{\\sum_{i} v_i}", "v: loss of a cause, sorted largest first; the vital few reach 80%")),
  control = hubd_fm(c("R multiple of a trade", "R = \\frac{P/L}{\\text{money risked}}", "risk = distance to the stop times size"),
                    c("Control limits (individuals chart)", "UCL, LCL = \\bar{R} \\pm 3\\,\\frac{\\overline{MR}}{1.128}", "MR: moving range between consecutive trades, as the Hub draws it")),
  sankey = hubd_fm(c("Flow conservation", "\\sum_{in} f = \\sum_{out} f", "every trade leaves each column once")),
  hf_sankey = hubd_fm(c("Portfolio weight", "w_i = \\frac{V_i}{\\sum_j V_j}", "V: value allocated to holding i")),
  rules = hubd_fm(c("Position size", "\\text{size} = \\frac{\\text{account} \\times \\text{risk}\\%}{|\\text{entry} - \\text{stop}|}", "one loss stays at the plan's risk"),
                  c("Reward to risk", "R{:}R = \\frac{|\\text{target} - \\text{entry}|}{|\\text{entry} - \\text{stop}|}", "taken only at or above the plan's minimum"),
                  c("Open risk", "\\sum_{k} \\text{risk}_k \\le \\text{cap}", "all open trades together")))
hubd_rules <- function(latex = FALSE) hubd_env()$hub_rules_text(latex = isTRUE(latex), sources = FALSE, kind = "diagram", explain = TRUE)
# a reply -> body for the parser, formulas (only the ones MathJax can typeset) and explanation
hubd_split <- function(text) { e <- hubd_env(); sp <- e$hub_split_reply(text); fm <- sp$formulas
  if (NROW(fm)) fm <- fm[vapply(fm$latex, function(t) isTRUE(tryCatch(e$hub_latex_ok(t), error = function(x) FALSE)), TRUE), , drop = FALSE]
  list(body = sp$body, formulas = fm, explanation = sp$explanation) }
hubd_ex <- function(...) { x <- c(...); data.frame(part = names(x), text = unname(x), stringsAsFactors = FALSE) }
# the explanation of a data-built diagram, from its own figures
# ---- 1.20.0: Quant Research diagrams, built from the page's result table (qr_eval_table columns) --------------------------
hubd_qr_prep <- function(q) { e <- q$table; if (is.null(e) || !NROW(e)) stop(if (!is.null(q$facts)) "This page has no strategy table: use the mind map." else "Run the test on this page first: the diagram uses its result table.", call. = FALSE)
  e <- e[order(-e$sharpe), , drop = FALSE]; e$evidence <- 1 - pmin(1, pmax(0, e$p_value)); e }
hubd_qr_spider_text <- function(q, domain = "Quant Research", topic = "Strategies", title = NULL) { e <- utils::head(hubd_qr_prep(q), 4); if (nrow(e) < 2) stop("At least two strategies are needed for the spider chart.", call. = FALSE)
  ax <- list(list("a1", "Sharpe", "Return", -1, 2, "higher", 3, "sharpe"), list("a2", "P(true Sharpe > 0)", "Evidence", 0, 1, "higher", 3, "p_sharpe_pos"), list("a3", "1 - p-value", "Evidence", 0, 1, "higher", 2, "evidence"),
             list("a4", "Deepest fall %", "Risk", 0, 60, "lower", 2, "max_dd_pct"), list("a5", "Volatility %", "Risk", 0, 40, "lower", 1, "ann_vol_pct"), list("a6", "Hit rate %", "Return", 30, 70, "higher", 1, "hit_pct"))
  b <- c(hubd_block(component_type = "title", layout_role = "title", label_text = title %||% paste(q$page, "- strategies compared"), sub_text = "All values from the page's test (costs included); the best Sharpe first"))
  for (a in ax) b <- c(b, hubd_block(component_type = "axis", layout_role = "axis", node_id = a[[1]], label_text = a[[2]], branch_label = a[[3]], axis_min = a[[4]], axis_max = a[[5]], axis_type = a[[6]], value_numeric = a[[7]]))
  for (i in seq_len(nrow(e))) b <- c(b, hubd_block(component_type = "series", layout_role = if (i == 1) "subject" else "rival", sequence_order = i, label_text = e$strategy[i], sub_text = e$verdict[i]))
  for (a in ax) for (i in seq_len(nrow(e))) { v <- e[[a[[8]]]][i]; if (!is.finite(v)) v <- a[[4]]
    b <- c(b, hubd_block(component_type = "score", layout_role = "score", parent_id = a[[1]], series_name = e$strategy[i], value_numeric = round(min(max(v, a[[4]]), a[[5]]), 3), sub_text = "computed by the app")) }
  b <- c(b, hubd_block(component_type = "insight", layout_role = "note", label_text = sprintf("%s has the best Sharpe (%.2f); verdict: %s.", e$strategy[1], e$sharpe[1], e$verdict[1]), sub_text = "A pass needs p < 0.05 and a Sharpe above the no-skill bar."))
  hubd_text(hubd_meta("spider_chart", "competitive_positioning", HUBD_CATEGORY, domain, topic, title %||% paste(q$page, "- strategies compared")), b) }
HUBD_QR_CRITERIA <- list(list("Sharpe after costs", 30, "sharpe", -0.5, 1.5, FALSE), list("P(true Sharpe > 0)", 25, "p_sharpe_pos", 0.5, 1, FALSE), list("Shallow deepest fall", 20, "max_dd_pct", 5, 50, TRUE),
                         list("Statistical evidence (1 - p)", 15, "evidence", 0.5, 1, FALSE), list("Hit rate", 10, "hit_pct", 40, 65, FALSE))
hubd_qr_wdm_text <- function(q, domain = "Quant Research", topic = "Strategies", title = NULL) { e <- utils::head(hubd_qr_prep(q), 6); if (nrow(e) < 2) stop("At least two strategies are needed for the decision matrix.", call. = FALSE)
  sc <- data.frame(market = e$strategy, adx = e$sharpe); for (cr in HUBD_QR_CRITERIA) sc[[cr[[3]]]] <- e[[cr[[3]]]]
  hubd_wdm_text(sc, domain, topic, title %||% paste(q$page, "- which strategy holds up best"), HUBD_QR_CRITERIA, "scored by the app from the page's test") }
hubd_qr_facts <- function(q) { if (is.null(q)) stop("Run the page first: the diagram uses its results.", call. = FALSE); if (!is.null(q$facts)) return(paste0("PAGE: ", q$page, "\nRESULTS:\n", q$facts)); e <- hubd_qr_prep(q); paste0("PAGE: ", q$page, if (nzchar(q$note %||% "")) paste0("\nWHAT WAS TESTED: ", q$note) else "", "\nRESULTS (after costs, walk-forward where the page says so):\n",
  paste(sprintf("- %s: Sharpe %.2f, p-value %.3f, P(true Sharpe > 0) %.0f%%, deepest fall %.1f%%, hit rate %.0f%%, no-skill bar %.2f, verdict %s", e$strategy, e$sharpe, e$p_value, 100 * e$p_sharpe_pos, e$max_dd_pct, e$hit_pct, e$sr_bar, e$verdict), collapse = "\n"),
  "\nVERDICT LINE: ", qr_verdict_text(q$table)) }

hubd_data_explain <- function(key, rows) {
  r <- as.data.frame(rows, stringsAsFactors = FALSE); g <- function(t) r[as.character(r$component_type %||% "") == t, , drop = FALSE]
  limit <- "Built from the figures in the app at the time it was made; it describes what happened, not what will happen. Not financial advice."
  if (key %in% c("qr_spider", "qr_wdm")) { st <- as.character(r$label_text[as.character(r$component_type %||% "") %in% c("series", "table_cell")]); return(hubd_ex(
    WHAT = if (key == "qr_spider") "The strategies tested on the Quant Research page compared on return (Sharpe, hit rate), evidence (P(true Sharpe > 0), 1 - p-value) and risk (deepest fall, volatility)." else "The strategies tested on the page scored 1-10 on five criteria with weights: Sharpe after costs 30%, P(true Sharpe > 0) 25%, shallow deepest fall 20%, statistical evidence 15%, hit rate 10%.",
    HOW = if (key == "qr_spider") "Further out is better on every axis (risk axes are reversed). A shape that is large on return but small on evidence is a result that may be luck." else "Read down a column for one strategy; the weighted total decides the ranking. Scores come from the page's own test.",
    KEY = "A pass on the page needs both a p-value below 0.05 and a Sharpe above the no-skill bar for the number of settings tried.",
    KEY = "Differences in Sharpe under about 0.3 are within the noise of a few years of data.",
    ACTION = "Check the best strategy on other markets and periods (and on the page's Method check) before trusting it.", LIMIT = limit)) }
  switch(key,
    spider = { s <- g("score"); m <- if (nrow(s)) stats::aggregate(list(v = as.numeric(s$value_numeric)), list(k = s$series_name), mean) else NULL
      hubd_ex(WHAT = "Up to four markets compared on eight figures that matter for today's trade: trend, room to run, daily range, the weekly bias and the news risk, and your own win rate.",
              HOW = "Each axis runs from its minimum at the centre to its maximum at the edge; on the axes marked 'lower is better' a smaller shape is better.",
              KEY = if (!is.null(m)) sprintf("%s has the strongest daily trend of the markets compared.", r$label_text[r$component_type == "series"][1]) else "No scores.",
              KEY = if (!is.null(m)) sprintf("Average plotted value: %s.", paste(sprintf("%s %.1f", m$k, m$v), collapse = ", ")) else "",
              ACTION = "Trade the market whose shape is wide on the trend axes and small on the risk axes, and only with a set-up from your plan.", LIMIT = limit) },
    wdm = { c <- g("table_cell"); c$grid_row <- as.integer(c$grid_row); c$grid_col <- as.integer(c$grid_col)
      hd <- c[c$grid_row == 1 & c$grid_col > 1, ]; cr <- c[c$grid_row > 1 & c$grid_col == 1, ]; w <- as.numeric(sub(".*\\(([0-9.]+)%\\).*", "\\1", cr$label_text)) / 100
      tot <- vapply(hd$grid_col, function(j) sum(w * as.numeric(c$label_text[match(paste(cr$grid_row, j), paste(c$grid_row, c$grid_col))]), na.rm = TRUE), 0); o <- order(-tot)
      hubd_ex(WHAT = "Today's markets scored 1-10 on six weighted criteria taken from the app's figures and your record.", HOW = "Read across a row for one criterion; the weighted total of each market column decides the ranking.",
              KEY = sprintf("Highest weighted score: %s (%.1f of 10).", hd$label_text[o[1]], tot[o[1]]), KEY = if (length(o) > 1) sprintf("Second: %s (%.1f).", hd$label_text[o[2]], tot[o[2]]) else "",
              ACTION = "Look first for a planned set-up on the top market; change the weights if your plan ranks the criteria differently.", LIMIT = limit) },
    dtree = { e <- r[r$component_type == "end_node" & r$parent_id %in% "c1", ]; ev <- sum(as.numeric(e$probability) * as.numeric(e$value_numeric), na.rm = TRUE)
      hubd_ex(WHAT = "Taking today's set-up against standing aside, with the chances and payoffs of your own closed trades.", HOW = "The square is your decision, the circle the outcome; multiply each chance by its payoff and add them up for the expected value.",
              KEY = sprintf("Expected value of taking the set-up: %s per trade, against 0 for standing aside.", format(round(ev, 2), nsmall = 2)),
              KEY = sprintf("Chance of a win in your record: %s%%.", round(100 * as.numeric(e$probability[grepl("^Win", e$branch_label)][1]), 0)),
              ACTION = if (ev > 0) "Positive expected value: take the set-up only if it meets every rule of your plan." else "Negative or zero expected value: stand aside or fix the losses first (Pareto, fishbone).", LIMIT = limit) },
    pareto = { d <- g("data_point"); v <- as.numeric(d$value_numeric); o <- order(-v); cum <- cumsum(v[o]) / sum(v) * 100; k <- which(cum >= 80)[1]
      hubd_ex(WHAT = "Your losing trades grouped by cause, largest loss first, with the running share of the total.", HOW = "The bars are the money lost per group; the line is the cumulative share; the groups left of 80% are the vital few.",
              KEY = sprintf("%s alone caused %.0f%% of the losses.", d$label_text[o[1]], 100 * v[o[1]] / sum(v)), KEY = sprintf("%d of %d groups make up 80%% of the losses.", k, length(v)),
              ACTION = "Write one rule against the largest group and check next week whether its bar shrinks.", LIMIT = limit) },
    control = { d <- g("data_point"); d <- d[order(as.integer(d$sequence_order)), , drop = FALSE]; v <- as.numeric(d$value_numeric); m <- mean(v); s <- mean(abs(diff(v))) / 1.128; out <- sum(v > m + 3 * s | v < m - 3 * s)
      hubd_ex(WHAT = "The R multiple of each of your recent closed trades in order, with the centre line and control limits.", HOW = "Points inside the limits are normal variation; a point outside, or a long run on one side, means your process changed.",
              KEY = sprintf("Average R %.2f; limits %.2f to %.2f.", m, m - 3 * s, m + 3 * s), KEY = sprintf("%d point%s outside the limits.", out, if (out == 1) "" else "s"),
              ACTION = "Review any trade outside the limits first: a moved stop or an oversized position usually shows up here.", LIMIT = limit) },
    sankey = , hf_sankey = { l <- r[r$row_kind == "link", ]; n <- r[r$row_kind == "node", ]; b <- which.max(as.numeric(l$value_numeric))
      hubd_ex(WHAT = if (key == "sankey") "Your closed trades flowing from market to set-up to result." else "Each Hedge Fund portfolio split into its holdings by weight.",
              HOW = "The width of each band is its share; follow a band from left to right.",
              KEY = if (length(b)) sprintf("Largest flow: %s to %s (%s %s).", n$label_text[match(l$source_ref[b], n$component_ref)], n$label_text[match(l$target_ref[b], n$component_ref)], l$value_numeric[b], l$unit_label[b]) else "",
              ACTION = if (key == "sankey") "Compare the Win and Loss bands of each set-up: keep the set-ups that feed Win." else "Check no single holding carries more weight than you intend.", LIMIT = limit) },
    rules = { c <- g("table_cell"); hubd_ex(WHAT = "Your trading plan as a table of rules, each with its reason and how the app checks it.", HOW = "Read each row: the rule, why it exists, and where it is enforced.",
              KEY = sprintf("%d rules in force.", nrow(c)), ACTION = "Read the table before the first trade of the day; change a rule only in the weekly review.", LIMIT = "The rules are yours; the app only checks them.") },
    hubd_ex(WHAT = "A diagram built from the app's figures.", LIMIT = limit)) }
hubd_anim_spec <- function(key, on = FALSE, speed = 1) { i <- hubd_info(key); if (!i$group %in% HUBD_ANIM_GROUPS) return(NA_character_)
  hubd_env()$hub_anim_spec(i$hub_type, on = isTRUE(on), speed = speed) }
# the Hub's caption under the diagram: explanation, formulas (LaTeX), type and title
hubd_caption <- function(key, title, formulas = NULL, explanation = NULL) { e <- hubd_env(); i <- hubd_info(key)
  x <- list(formulas = if (NROW(formulas)) formulas else e$hub_empty_formulas(), explanation = if (NROW(explanation)) explanation else e$hub_empty_explanation(),
            sources = e$hub_empty_sources(), opts = list(sources = FALSE))
  htmltools::HTML(e$hub_caption_html(sub(":.*$", "", i$label), title %||% "", x, show_sources = FALSE)) }
# kept with the diagram: a cc_events row HUB_DIAGRAM_EXTRAS (formulas, explanation, animation) found again by table + id
hubd_extras_row <- function(group, item_id, key, title, formulas, explanation, anim, speed, id) data.frame(event_id = id, trade_id = NA_character_, event_type = "HUB_DIAGRAM_EXTRAS",
  note = substr(sprintf("%s %s: %s", HUBD_TABLES[[group]], item_id, title), 1, 500),
  response_json = as.character(jsonlite::toJSON(list(table = HUBD_TABLES[[group]], group = group, item_id = item_id, key = key, title = title, formulas = formulas, explanation = explanation,
                                                     anim = isTRUE(anim), speed = speed), auto_unbox = TRUE, dataframe = "rows", null = "null", na = "null")), stringsAsFactors = FALSE)
hubd_extras_find <- function(ev, group, item_id) {
  if (is.null(ev) || !NROW(ev) || is.null(ev$event_type)) return(NULL); x <- ev[ev$event_type %in% "HUB_DIAGRAM_EXTRAS" & grepl(item_id, ev$note %||% "", fixed = TRUE), , drop = FALSE]
  for (j in rev(seq_len(nrow(x)))) { r <- tryCatch(jsonlite::fromJSON(x$response_json[j], simplifyVector = TRUE), error = function(e) NULL)
    if (!is.null(r) && identical(r$item_id, item_id) && identical(r$group, group)) { for (k in c("formulas", "explanation")) r[[k]] <- if (is.null(r[[k]]) || !length(r[[k]])) NULL else as.data.frame(r[[k]], stringsAsFactors = FALSE); return(r) } }
  NULL }
# when the Atera Hub runs on this computer, its own extras store gets the formulas and explanation too, so the Hub shows
# them under the same diagram (the Hub finds them by the diagram's title). Never creates the Hub's folder.
hubd_hub_extras_put <- function(body, formulas, explanation, latex = FALSE, anim = FALSE, speed = 1) { e <- hubd_env()
  root <- tryCatch(e$content_root(), error = function(x) ""); if (!nzchar(root) || !dir.exists(root)) return(invisible(FALSE))
  tryCatch({ e$hub_extras_put(body, e$hub_empty_sources(), if (NROW(formulas)) formulas else e$hub_empty_formulas(), tab = "lat_trading",
                              opts = list(latex = isTRUE(latex), sources = FALSE, anim = isTRUE(anim), anim_speed = speed), explanation = if (NROW(explanation)) explanation else e$hub_empty_explanation()); TRUE },
           error = function(x) FALSE) }
