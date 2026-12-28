# 1.4.59: diagrams rated Q3 or below redrawn (R/bns/utils_render_v4.R, utils_render_v4s.R, techdesign layout and worked
# example, infographic region map and timeline order). Old saved rows must still draw.
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); e <- BNS_ENV
ok <- function(c, m) cat(if (isTRUE(c)) "ok  " else "FAIL", m, "\n")
ss <- names(e$SIXSIGMA_TYPE_LABELS)
parse1 <- function(f, id) { txt <- paste(readLines(f, warn = FALSE), collapse = "\n"); p <- if (id %in% ss) e$parse_sixsigma_text(txt, "fx") else e$parse_diagram_text(txt, "fx"); if (is.data.frame(p)) p else (p$components %||% p[[2]]) }
for (f in list.files("tests/hub/fixtures_v4", "\\.txt$", full.names = TRUE)) { id <- sub("\\.txt$", "", basename(f)); comps <- parse1(f, id)
  v <- tryCatch(e$rv4_render(e$hub_clean_stored(comps), id), error = function(x) NULL); ok(!is.null(v) && nchar(as.character(v)) > 500, paste("new format drawn by the 1.4.59 renderer:", id)) }
for (id in e$RV4_TYPES) { f <- file.path("tests/hub/fixtures", paste0(id, ".txt")); if (!file.exists(f)) next; comps <- parse1(f, id)
  v <- tryCatch(if (id %in% ss) e$render_sixsigma(comps, id) else e$render_diagram(comps, id), error = function(x) x)
  ok(!inherits(v, "error") && !grepl("status-error", as.character(v)), paste("older saved rows still draw:", id)) }
for (id in e$RV4_TYPES) { p <- e$rv4_any_prompt(id, "|||X|||"); ok(is.character(p) && nchar(p) > 300, paste("Claude instructions for", id)) }
p <- e$generate_diagram_prompt("bcg_matrix", "competitive_positioning", "c", "d", "t", "", "x"); ok(grepl("business_unit", p) && !grepl("region_quadrant", p), "BCG prompt asks for the bubble data, not quadrant boxes")
p <- e$generate_sixsigma_prompt("house_of_quality", "measure", "c", "d", "t", "", "x"); ok(grepl("correlation", p) && grepl("technical_requirement", p), "House of Quality prompt asks for the roof and the HOWs")
ok(e$ig_date_key("Oct 2007") < e$ig_date_key("Mar 2009") && e$ig_date_key("Q2 2026") < e$ig_date_key("Q3 2026") && is.na(e$ig_date_key("soon")), "timeline dates sort in time order")
ok(exists("IG_REGION_PATHS", envir = e) && length(e$IG_REGION_PATHS) == 7, "world region outlines for the region map")
for (f in list.files("tests/hub/fixtures_td", "\\.txt$", full.names = TRUE)) { d <- e$parse_techdesign_text(paste(readLines(f), collapse = "\n")); d2 <- e$techdesign_from_row(e$techdesign_to_row(d, "x", "n"))
  ok(nrow(d2$traces) >= 3 && nzchar(d2$meta$example_kind) && grepl("Worked example", as.character(e$render_techdesign(d2))), paste("algorithm worked example saved and drawn:", basename(f))) }
ok(grepl("example_kind", e$TD_CATALOG$algorithms$two_pointers$guidance), "algorithm instructions ask for the worked example")
d <- e$td_seed_parsed("strategy_pattern"); h <- as.character(e$render_techdesign(d)); ok(regexpr("CLIENT", h) < regexpr("ABSTRACTIONS", h) && regexpr("ABSTRACTIONS", h) < regexpr("CONCRETE", h), "class diagrams in UML order: client, abstractions, concrete classes")
src <- paste(readLines("modules/Knowledge Suite/Knowledge Graph/visualize_kg_d3.R"), collapse = "\n"); ok(grepl("__RADIAL__", src) && grepl("radial tree", src), "mind map as a network keeps its radial tree shape")
q <- vapply(c(names(e$DIAGRAM_TYPE_LABELS), names(e$SIXSIGMA_TYPE_LABELS)), hub_q_num, 1L); ok(all(q >= 4), sprintf("every Strategy and Six Sigma type rated Q4 or Q5 (lowest Q%d)", min(q)))
