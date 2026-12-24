# Animated story diagrams: the design checks, the story plan rules (guide section 5) and round trips (section 8).

test_that("every diagram is a valid design and its story passes with no changes", {
  ids <- story_ids()
  expect_gte(length(ids), 10)
  for (id in ids) {
    d <- story_load(id)
    expect_equal(story_check(d), character(), info = id)
    p <- story_plan(d)
    expect_equal(length(p$notes), 0, info = paste(id, paste(unlist(p$notes), collapse = "; ")))
    mv <- vapply(p$scenes, `[[`, "", "move")
    expect_equal(mv[1], "build", info = id); expect_equal(mv[length(mv)], "result", info = id)
    expect_gte(length(mv), 5); expect_lte(length(mv), STORY_MAX_SCENES)
    for (s in p$scenes) {
      expect_lte(.words(s$caption), 12, label = paste(id, s$n, s$caption))
      for (h in s$hops) {   # packets only on links that exist, in their real direction (or a reply on a two-way link)
        L <- d$connections[h$link + 1, ]
        if (isTRUE(h$rev)) { expect_true(L$from == h$to && L$to == h$from && L$type %in% STORY_TWO_WAY, info = id) }
        else expect_true(L$from == h$from && L$to == h$to, info = id)
      }
    }
    svg <- story_svg(d, "t")
    expect_equal(lengths(regmatches(svg, gregexpr('data-node="', svg))), nrow(d$components), info = id)
    expect_equal(lengths(regmatches(svg, gregexpr('data-link="', svg))), nrow(d$connections), info = id)
  }
})

test_that("round trip: text -> design -> text keeps every block, link and scene", {
  for (id in story_ids()) {
    d <- story_load(id)
    d2 <- story_parse(story_to_text(d))
    expect_identical(d2$components, d$components, info = id)
    expect_identical(d2$connections, d$connections, info = id)
    expect_equal(length(d2$scenes), length(d$scenes), info = id)
    expect_identical(story_to_text(d2), story_to_text(d), info = id)
  }
})

broken <- function() story_parse(c(
  "@diagram", "id: t", "title: Test",
  "@component", "id: A", "name: Source", "tech: one, two", "kind: sensor", "col: 0", "row: 0",
  "@component", "id: B", "name: Middle", "tech: only one", "kind: hub", "col: 1", "row: 0",
  "@component", "id: C", "name: End", "tech: x", "kind: client", "col: 2", "row: 0",
  "@component", "id: D", "name: Side", "tech: N/A", "kind: store", "col: 2", "row: 1",
  "@connection", "from: A", "to: B", "type: data", "label: a",
  "@connection", "from: B", "to: C", "type: event", "label: b",
  "@connection", "from: B", "to: D", "type: creates", "label: c",
  "@connection", "from: C", "to: A", "type: feedback", "label: back",
  "@scene", "order: 1", "move: flow", "caption: starts with a flow, not a build", "components: N/A", "flow: A>C", "packet: x", "detail: N/A",
  "@scene", "order: 2", "move: dance", "caption: unknown move", "components: B", "flow: N/A", "packet: N/A", "detail: N/A",
  "@scene", "order: 3", "move: flow", "caption: unknown id and a reply", "components: Z", "flow: B>A", "packet: N/A", "detail: N/A",
  "@scene", "order: 4", "move: flow", "caption: no link at all", "components: N/A", "flow: D>C", "packet: N/A", "detail: N/A",
  "@scene", "order: 5", "move: drill", "caption: drill with no parts", "components: B", "flow: N/A", "packet: N/A", "detail: N/A",
  "@scene", "order: 6", "move: scale", "caption: scale with no overload first", "components: B", "flow: N/A", "packet: N/A", "detail: 3",
  "@scene", "order: 7", "move: overload", "caption: overload", "components: N/A", "flow: A>B", "packet: q", "detail: N/A",
  "@scene", "order: 8", "move: scale", "caption: scale clamped", "components: B", "flow: N/A", "packet: N/A", "detail: 9",
  "@scene", "order: 9", "move: swap", "caption: swap with no new technology", "components: C", "flow: N/A", "packet: N/A", "detail: N/A",
  "@scene", "order: 10", "move: spotlight", "caption: one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen", "components: A", "flow: N/A", "packet: N/A", "detail: N/A"))

test_that("a story with mistakes is repaired, and every repair is noted", {
  d <- broken()
  expect_equal(story_check(d), character())
  p <- story_plan(d)
  notes <- paste(unlist(p$notes), collapse = "\n")
  mv <- vapply(p$scenes, `[[`, "", "move")
  expect_equal(mv[1], "build"); expect_match(notes, "did not start with build")
  expect_equal(mv[length(mv)], "result"); expect_match(notes, "did not end with result")
  s <- p$scenes
  # A>C has no link: re-routed along A>B>C
  expect_equal(vapply(s[[2]]$hops, `[[`, "", "to"), c("B", "C")); expect_match(notes, "re-routed along 2 existing links")
  expect_equal(s[[3]]$move, "spotlight"); expect_match(notes, "unknown move 'dance'")
  expect_match(notes, "unknown ids dropped: Z")
  expect_true(isTRUE(s[[4]]$hops[[1]]$rev)); expect_match(notes, "reply on the two-way link")       # B>A along A-B (data)
  expect_equal(s[[5]]$move, "spotlight"); expect_match(notes, "no link from D to C")
  expect_equal(s[[6]]$move, "spotlight"); expect_match(notes, "drill needs 2-5 inner parts")
  expect_equal(s[[7]]$move, "spotlight"); expect_match(notes, "scale must follow an overload")
  expect_equal(s[[8]]$move, "overload"); expect_equal(s[[8]]$target, "B")
  expect_equal(s[[9]]$move, "scale"); expect_equal(s[[9]]$copies, 4L); expect_match(notes, "9 copies clamped")
  expect_equal(s[[10]]$move, "spotlight"); expect_match(notes, "swap needs the block and the new technology")
  expect_equal(.words(s[[11]]$caption), 16)
  expect_equal(s[[11]]$hold_ms, 900 + 55 * 16)
  # build order: sources first, breadth-first, feedback ignored; links drawn once both ends are there
  expect_equal(unlist(p$build_order), c("A", "B", "C", "D"))
  bo <- unlist(p$build_order); lo <- unlist(p$link_order) + 1
  last_end <- pmax(match(d$connections$from[lo], bo), match(d$connections$to[lo], bo))
  expect_true(!is.unsorted(last_end))
})

test_that("design problems are reported; no scenes gives the default story", {
  d <- broken(); d$connections$to[1] <- "Q"; d$components$col[4] <- 2; d$components$row[4] <- 0
  ch <- story_check(d)
  expect_true(any(grepl("unknown components: Q", ch))); expect_true(any(grepl("same place", ch)))
  d <- broken(); d$scenes <- list(); d$steps <- list(list(order = 1, title = "Data in", components = "A,B"), list(order = 2, title = "Alone", components = "D"))
  p <- story_plan(d)
  expect_equal(vapply(p$scenes, `[[`, "", "move"), c("build", "flow", "spotlight", "result"))
  expect_match(paste(unlist(p$notes), collapse = " "), "default story")
  # too many scenes: cut to the limit, result kept
  d <- broken(); d$scenes <- c(list(list(order = 1, move = "build", caption = "", components = "", flow = "", packet = "", detail = "")),
                               lapply(2:20, function(i) list(order = i, move = "spotlight", caption = "x", components = "A", flow = "", packet = "", detail = "")))
  p <- story_plan(d)
  expect_equal(length(p$scenes), STORY_MAX_SCENES); expect_equal(p$scenes[[STORY_MAX_SCENES]]$move, "result")
})

test_that("every tab named in STORY_FOR_MODULE exists and its diagram exists", {
  reg <- yaml::read_yaml(file.path(root, "modules/_module_registry.yml"))
  for (m in names(STORY_FOR_MODULE)) {
    expect_true(m %in% names(reg$modules), info = m)
    expect_true(STORY_FOR_MODULE[[m]] %in% story_ids(), info = m)
  }
  library(shiny); source(file.path(root, "R", "utils_ui.R"))
  ui <- htmltools::renderTags(story_box("alerts", "alert"))$html
  expect_match(ui, 'class="ag-story-plan"'); expect_match(ui, "Animate"); expect_match(ui, 'data-diagram="alert"')
})
