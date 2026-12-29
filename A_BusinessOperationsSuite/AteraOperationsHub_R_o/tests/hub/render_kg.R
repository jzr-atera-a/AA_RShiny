dir.create("tests/hub/gallery", recursive = TRUE, showWarnings = FALSE)   # 1.4.21: the folder is not in the zip
# Renders the two knowledge-graph views headless with a sample graph (D3 and Cytoscape from /tmp/d3t npm install).
source("tests/hub/load_bns.R"); e <- BNS_ENV
ents <- data.frame(entity_id = paste0("e", 1:12), entity_label = c("Loss aversion", "Disposition effect", "Overconfidence", "Herding", "Anchoring", "Confirmation bias",
  "Moving the stop-loss", "Overtrading", "Chasing trends", "Larger losses than planned", "Account drawdown", "Prospect theory"),
  entity_type = c(rep("Bias", 6), rep("Behaviour", 3), rep("Effect", 2), "Theory"), entity_description = "", stringsAsFactors = FALSE)
rel <- data.frame(relationship_id = 1:13, source_entity_id = c("e12","e12","e1","e1","e2","e3","e4","e5","e6","e7","e8","e9","e6"),
  target_entity_id = c("e1","e2","e7","e2","e10","e8","e9","e7","e2","e10","e11","e11","e8"),
  predicate = c("explains","explains","causes","drives","causes","causes","causes","reinforces","sustains","leads to","leads to","leads to","justifies"), relationship_description = "", stringsAsFactors = FALSE)
js_of <- function(f) { s <- paste(readLines(f), collapse = "\n"); regmatches(s, regexpr("(?s)\\(function\\(\\) \\{.*?\\n\\}\\)\\(\\);", s, perl = TRUE)) }
g <- e$build_d3_graph_data(ents, rel); js <- js_of("modules/Knowledge Suite/Knowledge Graph/visualize_kg_d3.R")
js <- gsub("__NODES_JSON__", jsonlite::toJSON(g$nodes, auto_unbox = TRUE), js, fixed = TRUE); js <- gsub("__LINKS_JSON__", jsonlite::toJSON(g$links, auto_unbox = TRUE), js, fixed = TRUE)
js <- gsub("__CONTAINER_ID__", "kg", js, fixed = TRUE); js <- gsub("__SHINY_INPUT_ID__", "x", js, fixed = TRUE); js <- gsub("__SHOW_LABELS__", "true", js, fixed = TRUE)
writeLines(c('<html><body style="margin:10px"><div id="kg" style="width:1100px;height:620px"></div><script src="/tmp/d3t/node_modules/d3/dist/d3.min.js"></script><script src="../../../www/js/bos_kg_live.js"></script><script>', js, '</script></body></html>'), "tests/hub/gallery/kg_d3.html")
el <- e$build_cytoscape_elements(ents, rel); js <- js_of("modules/Knowledge Suite/Knowledge Graph/visualize_kg_cytoscape.R")
js <- gsub("__ELEMENTS_JSON__", jsonlite::toJSON(el, auto_unbox = TRUE), js, fixed = TRUE); js <- gsub("__CONTAINER_ID__", "cy", js, fixed = TRUE); js <- gsub("__SHINY_INPUT_ID__", "x", js, fixed = TRUE); js <- gsub("__SHOW_LABELS__", "true", js, fixed = TRUE)
writeLines(c('<html><body style="margin:10px"><div id="cy" style="width:1100px;height:620px"></div><script src="/tmp/d3t/node_modules/cytoscape/dist/cytoscape.min.js"></script><script src="../../../www/js/bos_kg_live.js"></script><script>', js, '</script></body></html>'), "tests/hub/gallery/kg_cy.html")
