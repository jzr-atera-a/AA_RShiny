# R/utils_story_ui.R
# ==============================================================================
# The player as a Shiny fragment: stage, caption band, controls, scene list,
# notes and legend.
#
# THE ANIMATION IS OPTIONAL, ALWAYS
# ---------------------------------
# Every diagram renders as a correct static picture and stays that way until
# the viewer clicks it. Nothing autoplays. That is both the accessibility
# position the guide asks for (never autoplay; honour prefers-reduced-motion)
# and the right default for a page someone opened to read rather than watch.
#
# Speed is a four-step slider: 0.25x, 0.5x, 1x, 2x. It is a slider rather than
# a dropdown because people change it while watching, and a slider can be
# dragged without losing the picture behind a menu.
#
# The notes are not optional. story_plan() repairs a storyboard rather than
# failing on it, and the viewer is entitled to know what it changed and why.
# ==============================================================================

STORY_SPEEDS <- c(0.25, 0.5, 1, 2)

story_player_ui <- function(design, height = 420, compact = FALSE,
                            show_record = TRUE) {
  plan <- story_plan(design)
  laid <- story_layout(design, "h")
  root <- paste0("st_", design$id)
  svg_id <- paste0(root, "_svg")

  ids <- list(
    frame = paste0(root, "_frame_wrap"),
    stage = paste0(root, "_stage"),
    ftitle = paste0(root, "_ftitle"), fcap = paste0(root, "_fcap"),
    fdet = paste0(root, "_fdet"), fnum = paste0(root, "_fnum"),
    caption = paste0(root, "_cap"), detail = paste0(root, "_det"),
    counter = paste0(root, "_cnt"), list = paste0(root, "_list"),
    play = paste0(root, "_play"), restart = paste0(root, "_restart"),
    speed = paste0(root, "_speed"), speedout = paste0(root, "_speedout"),
    record = paste0(root, "_rec"), frame = paste0(root, "_frame"),
    status = paste0(root, "_status")
  )

  type_cols <- setNames(as.list(story_link_colour(plan$types)), plan$types)

  cfg <- list(
    rootId = root, svgId = svg_id, stageId = ids$stage,
    frameWrapId = ids$frame, fTitleId = ids$ftitle, fCapId = ids$fcap,
    fDetId = ids$fdet, fNumId = ids$fnum,
    captionId = ids$caption, detailId = ids$detail, counterId = ids$counter,
    listId = ids$list, playId = ids$play, restartId = ids$restart,
    speedId = ids$speed, speedOutId = ids$speedout, recordId = ids$record,
    frameSelId = paste0(root, "_framesel"), statusId = ids$status,
    speeds = STORY_SPEEDS,
    typeColours = type_cols,
    # The recorder paints the bands itself, so it needs the same colours the
    # CSS uses or the exported video would not match the preview.
    frameColours = list(stage = "#FDFAF4", band = "#224B4D", bandSub = "#B0D4CC",
                        detail = "#F0A860", foot = "#FDFAF4"),
    # Two rendered layouts. "h" runs left to right for the app view and the
    # 16:9 frame; "v" runs top to bottom for the 4:5 frame. Without the second
    # one, choosing LinkedIn only letterboxes a wide diagram into a portrait
    # canvas and nothing visibly changes.
    templates = list(
      h = story_svg(design, paste0(svg_id, "_h"), "h"),
      v = story_svg(design, paste0(svg_id, "_v"), "v")),
    dims = list(
      h = list(w = laid$width, h = laid$height),
      v = {vv <- story_layout(design, "v"); list(w = vv$width, h = vv$height)}),
    plan = list(title = plan$title, subtitle = plan$subtitle,
                build_order = plan$build_order, types = plan$types,
                scenes = lapply(plan$scenes, function(s) list(
                  order = s$order, move = s$move, caption = s$caption,
                  detail = s$detail, packet = s$packet,
                  components = as.list(s$components),
                  hops = lapply(s$hops, function(h) list(
                    from = h$from, to = h$to, rev = h$rev, link = h$link)),
                  hold = s$hold)))
  )

  est <- story_duration_ms(plan, laid)

  tagList(
    div(class = "st-wrap",

      div(class = "st-head",
        div(class = "st-title", plan$title),
        div(class = "st-sub", plan$subtitle),
        div(class = "st-meta",
            sprintf("%d scenes \u00B7 about %s at 1\u00D7 \u00B7 use the controls below",
                    length(plan$scenes), .story_fmt_dur(est)))
      ),

      # Caption band above the stage. Nothing long goes inside the SVG: the
      # recorder draws captions into their own band, so prose in the diagram
      # would be drawn twice and fit neither.
      div(class = "st-capbar",
        div(class = "st-cnt", id = ids$counter, paste0("\u2013 / ", length(plan$scenes))),
        div(class = "st-cap", id = ids$caption, "Static view. Press Play to run the story."),
        div(class = "st-det", id = ids$detail, style = "display:none;", "")
      ),

      # The stage shows the static diagram. Playback is driven only by the
      # controls below it: nothing is painted over the picture, so the diagram
      # is never obscured and there is no overlay to fade.
      #
      # In App view the frame wrapper is transparent and only the stage shows.
      # Choosing Wide or LinkedIn turns it into the real thing: a band for the
      # title, the diagram, a caption band and a footer, at that exact aspect
      # ratio. What you see is what gets recorded.
      div(class = "st-frame", id = ids$frame,
        div(class = "st-ftitle",
          div(class = "st-ftitle-main", plan$title),
          div(class = "st-ftitle-sub", plan$subtitle)),
        div(class = "st-stage-wrap",
          div(class = "st-stage", id = ids$stage,
              style = paste0("min-height:", height, "px;"),
              HTML(story_svg(design, paste0(svg_id, "_h"), "h"))),),
        div(class = "st-fcap",
          div(class = "st-fnum", id = ids$fnum, ""),
          div(class = "st-fcaption", id = ids$fcap, ""),
          div(class = "st-fdet", id = ids$fdet, "")),
        div(class = "st-ffoot",
          div(class = "st-ffoot-leg",
            lapply(plan$types, function(tp)
              tags$span(class = "st-leg",
                tags$i(style = paste0("background:", story_link_colour(tp), ";")),
                tp))),
          div(class = "st-ffoot-url", "atera-analytics.co.uk"))
      ),

      story_legend(design),

      div(class = "st-controls",
        tags$button(id = ids$play, type = "button", class = "st-btn st-btn-main",
                    "Play"),
        tags$button(id = ids$restart, type = "button", class = "st-btn", "Restart"),
        div(class = "st-speed",
          tags$label(`for` = ids$speed, class = "st-ctl-label", "Speed"),
          tags$input(id = ids$speed, class = "st-range", type = "range",
                     min = "0", max = as.character(length(STORY_SPEEDS) - 1L),
                     step = "1", value = "2",
                     `aria-label` = "Playback speed"),
          tags$output(id = ids$speedout, class = "st-speedout", "1\u00D7")),
        tags$label(class = "st-ctl-label", "Frame",
          tags$select(id = paste0(root, "_framesel"), class = "st-select",
            tags$option(value = "app", "App view"),
            tags$option(value = "wide", "Wide 16:9"),
            tags$option(value = "li", "LinkedIn 4:5"))),
        if (!compact && show_record)
          tags$button(id = ids$record, type = "button",
                      class = "st-btn st-btn-rec", "Record video"),
        div(class = "st-status", id = ids$status, "")
      ),

      div(class = "st-scenes", id = ids$list),

      if (length(plan$notes))
        div(class = "st-notes",
          div(class = "st-notes-title",
              icon("circle-info"), " What the app changed in this story"),
          tags$ul(lapply(plan$notes, function(n) tags$li(n))))
      else
        div(class = "st-notes st-notes-clean",
          icon("check"), " The storyboard played exactly as written: nothing was repaired."),

      tags$script(HTML(sprintf(
        "(function(){function go(){if(!window.MatresaStory){return setTimeout(go,60);}
           window.MatresaStory.init(%s);}
         if(document.readyState!=='loading')go();else document.addEventListener('DOMContentLoaded',go);})();",
        jsonlite::toJSON(cfg, auto_unbox = TRUE, null = "null"))))
    )
  )
}

.story_fmt_dur <- function(ms) {
  s <- round(ms / 1000)
  if (s < 60) return(paste0(s, " s"))
  sprintf("%d m %02d s", s %/% 60, s %% 60)
}

# Loads the engine once per session. Called from global.R's dashboardBody head.
story_head_tags <- function() {
  tags$head(tags$script(src = "js/story_player.js"))
}
