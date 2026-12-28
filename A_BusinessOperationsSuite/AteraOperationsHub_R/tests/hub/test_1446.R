# 1.4.46: drawings hold all their text; Play bar written into saved pages; Technical Designs in one tab per section,
# Sonnet 5.5 default, Title box.
Sys.setenv(HUB_ROOT = getwd()); library(testthat); suppressMessages(library(shiny))
source("tests/hub/load_bns.R"); e <- BNS_ENV

test_that("feedback loop: the drawing is tall enough for the text under the bottom node", {
  df <- e$parse_diagram_text(paste(readLines("tests/hub/fixtures/feedback_loop.txt", warn = FALSE), collapse = "\n"), "qc")
  # the owner's case (25 Dec 2026): a long text on the node at the bottom of the ring (4 nodes: the 3rd is at the bottom)
  nodes <- which(df$component_type == "loop_node"); if (length(nodes) > 4) df <- df[-nodes[-(1:4)], , drop = FALSE]; nodes <- which(df$component_type == "loop_node")
  expect_equal(length(nodes), 4L)
  df$label_text[nodes[3]] <- "Forced selling when the margin calls arrive"
  df$sub_text[nodes[3]] <- "Leveraged holders sell positions to raise cash whatever the price, pushing it lower still"
  h <- as.character(e$render_diagram(df, "feedback_loop"))
  vb <- as.numeric(strsplit(sub('.*?viewBox="([^"]+)".*', "\\1", h), " ")[[1]])
  ys <- as.numeric(sub('.*y="([-0-9.]+)".*', "\\1", regmatches(h, gregexpr('<text x="[-0-9.]+" y="[-0-9.]+"', h))[[1]]))
  expect_true(length(ys) > 5)
  expect_lte(max(ys), vb[2] + vb[4] - 4)   # every text line ends inside the drawing
})

test_that("saved pages: the Play + Speed bar is plain HTML that the page script wires", {
  a <- paste(readLines("www/js/hub_anim.js", warn = FALSE), collapse = "\n"); b <- paste(readLines("www/js/bos_save.js", warn = FALSE), collapse = "\n")
  expect_match(a, "function staticBar(lab)", fixed = TRUE); expect_match(a, "<noscript>", fixed = TRUE)
  expect_match(a, "return {css: CSS, staticBar: staticBar", fixed = TRUE); expect_match(a, 'classList.contains("ha-static")', fixed = TRUE)
  expect_match(b, "window.HubAnim.staticBar(lab ? lab.textContent", fixed = TRUE)
  expect_match(b, 'copy.querySelectorAll("svg.td-svg")', fixed = TRUE)
  expect_match(b, "'<style id=\"ha-css\">' + window.HubAnim.css", fixed = TRUE)
  expect_match(a, "function fitText(svg)", fixed = TRUE)
})

test_that("Technical Designs: one tab per section with a Design Group drop-down; links still open the right group", {
  reg <- yaml::read_yaml("modules/_module_registry.yml")
  td <- Filter(function(g) identical(g$id, "technical_designs"), reg$groups)[[1]]
  sec <- setNames(td$sections, vapply(td$sections, `[[`, "", "id"))
  expect_equal(unlist(sec$sec_td_arch$modules), c("techdesign_guide", "techdesign_recommender", "techdesign_arch", "techdesign_about"))
  expect_equal(unlist(sec$sec_td_social$modules), c("techdesign_soc_guide", "techdesign_soc_handbook", "techdesign_social"))
  expect_equal(names(e$TD_ARCH_KINDS), c("Machine Learning / GenAI Architectures", "Data Processing Architectures", "Software Design Patterns"))
  expect_equal(unname(e$TD_SOCIAL_KINDS), c("techdesign_soc_influence", "techdesign_soc_romantic", "techdesign_soc_business", "techdesign_soc_investors", "techdesign_soc_collab"))
  for (m in c(unname(e$TD_ARCH_KINDS), unname(e$TD_SOCIAL_KINDS))) expect_true(isTRUE(reg$modules[[m]]$enabled), info = m)   # the tested tabs still exist
  src <- paste(readLines("R/utils_nav.R", warn = FALSE), collapse = "\n")
  for (m in unname(e$TD_ARCH_KINDS)) expect_match(src, sprintf('%s = "techdesign_arch"', m), fixed = TRUE)
  for (m in unname(e$TD_SOCIAL_KINDS)) expect_match(src, sprintf('%s = "techdesign_social"', m), fixed = TRUE)
  expect_true(all(c(unname(e$TD_ARCH_KINDS), unname(e$TD_SOCIAL_KINDS)) %in% HUB_GENERATOR_TABS))   # each keeps its Content options
})

test_that("Technical Designs start on Sonnet 5.5", {
  expect_equal(HUB_STRONG_MODEL, "claude-sonnet-5-5")
  expect_equal(hub_default_model_for_tab("techdesign_ml"), "claude-sonnet-5-5")
  expect_equal(hub_default_model_for_tab("generate_diagram"), "")
})

test_that("Title box: cleaned, written into the design, used for the saved files and the table row", {
  expect_equal(e$td_title_clean("Title: **Seed round with Fund X** [1]"), "Seed round with Fund X")
  expect_equal(e$td_title_clean("## Order Events CDC"), "Order Events CDC")
  expect_equal(e$td_title_clean(NULL), ""); expect_equal(e$td_title_clean(""), "")
  base <- paste(readLines("tests/hub/fixtures_td_rag.txt", warn = FALSE), collapse = "\n")
  d <- e$parse_techdesign_text(e$td_force_header(base, "data_processing", "cdc_pipeline", title = "Title: Orders CDC to BigQuery"))
  expect_equal(d$meta$title, "Orders CDC to BigQuery")
  row <- e$techdesign_to_row(d, "x1", "Event-Driven / CDC")
  expect_equal(row$title, "Orders CDC to BigQuery")
  d0 <- e$parse_techdesign_text(e$td_force_header(base, "data_processing", "cdc_pipeline", title = ""))
  expect_false(identical(d0$meta$title, "Orders CDC to BigQuery"))   # empty box: the Editing Tool's title stays
  h <- shiny::withReactiveDomain(shiny::MockShinySession$new(), as.character(e$export_capture_wrapper(shiny::NS("techdesign_data"), e$render_techdesign(d), d$meta$title, meta = d)))
  expect_match(h, 'data-export-title="Orders CDC to BigQuery"', fixed = TRUE)
})

test_that("1.4.47 standard layout: Technical Designs tabs build their six boxes with the same input ids", {
  for (f in c("R/hub_layout.R")) sys.source(f, envir = globalenv())
  `%|g|%` <<- function(a, b) if (is.null(a) || !length(a) || (length(a) == 1 && is.na(a))) b else a
  for (f in c("R/utils_save_formats.R", "R/utils_std_save.R")) sys.source(f, envir = globalenv())
  h <- as.character(e$techdesign_module_ui("techdesign_algorithm", "algorithms"))
  h <- gsub("(?s)<script[^>]*>.*?</script>", "", h, perl = TRUE)   # the cost script names the selects too
  for (b in c("box_setup", "box_generate", "box_data", "box_visual", "box_saved", "box_more")) expect_match(h, paste0('id="techdesign_algorithm-', b, '"'), fixed = TRUE)
  expect_match(h, 'class="hub-box hub-closed" id="techdesign_algorithm-box_more"', fixed = TRUE)   # More starts folded
  for (i in c("design_type", "title_hint", "context", "constraints", "reference", "detail", "generate", "preview", "save", "gen_text", "load_view",
              "load_edit", "delete", "refresh", "browse_refresh", "to_bulk", "question", "recommend", "act_mindmap", "act_story", "saved_item"))
    expect_match(h, sprintf('id="techdesign_algorithm-%s"', i), fixed = TRUE, info = i)
  for (i in c("hubopt_model__techdesign_algorithm", "hubopt_effort__techdesign_algorithm", "hubopt_nsrc__techdesign_algorithm",
              "hubopt_latex__techdesign_algorithm", "hubopt_src__techdesign_algorithm", "hubopt_anim__techdesign_algorithm", "hubopt_speed__techdesign_algorithm"))
    expect_equal(lengths(regmatches(h, gregexpr(sprintf('id="%s"', i), h, fixed = TRUE))), 1L, info = i)    # each option once
  w <- as.character(e$td_wrap_ui("techdesign_arch", e$TD_ARCH_KINDS))
  expect_equal(lengths(regmatches(w, gregexpr('id="techdesign_arch-box_setup"', w, fixed = TRUE))), 1L)   # one Setup box for the merged tab
  for (m in unname(e$TD_ARCH_KINDS)) { expect_match(w, sprintf('id="hubopt_model__%s"', m), fixed = TRUE); expect_false(grepl(sprintf('id="%s-box_setup"', m), w, fixed = TRUE)) }
  s <- as.character(e$td_wrap_ui("techdesign_social", e$TD_SOCIAL_KINDS))
  for (i in c("algo", "title_hint", "context", "tailor", "reset", "save", "status", "diagram")) expect_match(s, sprintf('id="techdesign_soc_investors-%s"', i), fixed = TRUE, info = i)
  expect_true(all(c("techdesign_arch", "techdesign_social", "techdesign_algorithm") %in% HUB_STD_TABS))
})

test_that("1.4.47: every tab that makes visual content is in the standard layout, with its inputs", {
  src <- function(f) paste(readLines(f, warn = FALSE), collapse = "\n")
  files <- c("modules/Knowledge Suite/Strategic Analysis/generate_diagram.R", "modules/Knowledge Suite/Six Sigma Analysis/generate_sixsigma.R",
             "modules/Strategy Canvases/canvas_generate.R", "modules/Knowledge Suite/Strategic Analysis/business_consulting.R",
             "modules/Knowledge Suite/Sankey Graph/generate_sankey.R", "modules/Knowledge Suite/Mind Map/generate_mindmap.R",
             "modules/Knowledge Suite/Mind Map/message_hierarchy.R", "modules/Knowledge Suite/Knowledge Graph/generate_kg.R",
             "modules/Knowledge Suite/Book Summary/generate_summary.R", "modules/Knowledge Suite/Flex Table/generate_table.R",
             "modules/Knowledge Suite/Technical Designs/techdesign_editor.R", "modules/Knowledge Suite/Technical Designs/techdesign_matrix.R",
             "modules/Knowledge Suite/Technical Designs/techdesign_infographic.R", "modules/Project Application/diagram_generator.R",
             "modules/Project Application/claude_diagrams.R", "modules/Home/app_diagram_recommender.R")
  for (f in files) { s <- src(f); expect_match(s, "hub_std(", fixed = TRUE, info = f); expect_match(s, 'hub_box(ns("box_generate")', fixed = TRUE, info = f)
    expect_false(grepl("hub_anim_row(ns)", s, fixed = TRUE), info = f) }   # the animation strip replaces the old row
  # the buttons and ids the servers use are still there
  for (x in list(c(files[1], c("generate", "copy_to_bulk", "parse_and_upload", "reparse", "diagram_text_edit", "user_request", "title_hint", "qw_template", "rules_count", "venn_sets", "spider_axes")),
                 c(files[5], c("generate", "repair_links", "sankey_text_edit", "num_columns", "num_initial_rows")),
                 c(files[14], c("ai_provider", "diagram_type_select", "diagram_output_format", "diagram_instructions", "generate_diagram_btn", "download_diagram_svg")),
                 c(files[16], c("task", "audience", "n", "groups", "go", "gen_all", "cards"))))
    for (i in x[-1]) expect_match(src(x[1]), sprintf('ns("%s")', i), fixed = TRUE, info = paste(x[1], i))
  for (i in c("pa_save", "pa_show", "pa_delete", "pa_refresh")) expect_match(src("R/utils_diagram_export.R"), sprintf('ns("%s")', i), fixed = TRUE, info = i)   # shared store box
  expect_true(all(c("generate_diagram", "maps_generate", "diagram_generator", "app_diagram_recommender") %in% HUB_STD_TABS))
  expect_equal(HUB_OPT_OWNER$generate_kg, "maps_generate")
  expect_equal(names(e$HUB_SAVED_SUITES), c("diagram", "sixsigma", "sankey", "mindmap", "kg", "flex", "books"))
})

test_that("1.4.53: texts a drawing would cut and words over the limit are counted and reported - no second call", {
  txt <- paste(readLines("tests/hub/fixtures/issue_tree.txt", warn = FALSE), collapse = "\n")
  render <- function(t) e$render_diagram(e$parse_diagram_text(t, "q"), "issue_tree")
  cuts <- hub_cuts_of(render(txt)); expect_gt(length(cuts), 0)
  asked <- 0
  ask <- function(pr) { asked <<- asked + 1; n <- length(gregexpr('\\n[0-9]+\\. \\(max', pr)[[1]])
    jsonlite::toJSON(lapply(seq_len(n), function(i) list(n = i, text = "Short label")), auto_unbox = TRUE) }
  out <- hub_fit_reply(txt, render, ask)
  expect_equal(asked, 0); expect_gt(length(attr(out, "cut")), 0)
  mm <- "[node_id]: N1\n[label]: Body clock\n[content]: one two three four five six seven\n\n[node_id]: N2\n[content]: fine"
  r <- hub_fit_words(mm, c("[content]" = 5), function(pr) stop("must not be called"))
  expect_identical(as.character(r), mm); expect_length(attr(r, "over"), 1)
  expect_match(paste(hub_rules_text(), collapse = "\n"), "HARD MAXIMUM", fixed = TRUE)
})
