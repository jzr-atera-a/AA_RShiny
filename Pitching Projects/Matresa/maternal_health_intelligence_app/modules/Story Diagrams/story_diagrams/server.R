# modules/Story Diagrams/story_diagrams/server.R

story_diagrams_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$layers_panel <- renderUI({
      rows <- list(
        c("1. Truth", "The components and connections. Validated before anything animates.",
          "A connection to an unknown component is dropped and noted."),
        c("2. Story", "Scenes referencing those ids and links only, written as data.",
          "No scene may choose a position, a duration or a number."),
        c("3. Motion", "A fixed engine turning each move into the same animation.",
          "Same story, same frames: no random positions, no random timing.")
      )
      tagList(lapply(rows, function(r)
        div(class = "mint-card", style = "margin-bottom:9px;",
          tags$h5(style = "color:#22403E; margin-top:0;", r[1]),
          p(style = "font-size:12.5px; margin-bottom:5px;", r[2]),
          p(style = "font-size:11.5px; color:#2E6F66; margin-bottom:0;",
            icon("lock"), " ", r[3]))))
    })

    output$moves_table <- renderUI({
      df <- data.frame(
        Move = STORY_MOVES$move,
        Sees = c("Blocks drop in in data order, then links draw themselves",
                 "Three packets travel the hops; uninvolved blocks dim",
                 "Everything else dims; the named blocks stay full strength",
                 "Red outline, shake, packets queue beside the block",
                 "Copies slide out with a count badge; the queue drains",
                 "The camera zooms in; inner parts appear one by one",
                 "The block flips and its technology line changes",
                 "Full view; every link carries one packet in build order"),
        Needs = STORY_MOVES$needs,
        stringsAsFactors = FALSE)
      simple_table(df, headers = c("Move", "What the viewer sees", "Data it needs"),
                   widths = c("14%", "48%", "38%"))
    })

    output$rules_panel <- renderUI({
      rules <- list(
        c("Packets only travel real links", paste(
          "A hop with no link is re-routed along the shortest existing path, at most four",
          "hops, or dropped. Either way the notes say which. Reverse travel is only allowed",
          "on two-way links, and is shown as a reply.")),
        c("One constant speed", paste(
          "About", STORY_SPEED, "px per second at 1x. A longer link takes longer. A hop is",
          "never sped up to look good, because the length of a hop is information.")),
        c("Colour is link type, everywhere", paste(
          "A dot takes the colour of the link it is on, so a request that becomes an event",
          "changes colour at the block. The legend lists only the types that appear.")),
        c("Build order is data order", paste(
          "Sources first, then breadth-first along links, ignoring feedback links so a loop",
          "cannot push a block to the end. A link is drawn only once both ends are visible.")),
        c("Fan-out is real fan-out", paste(
          "A packet reaching a block with several outgoing hops splits along all of them. A",
          "block already visited in the scene does not emit again, which stops loops.")),
        c("Arrival is visible", "The receiving block pulses once, 300 ms, so you can see the packet land."),
        c("One move at a time", paste(
          "Each move finishes before the next starts, then the scene holds for 900 ms plus",
          "55 ms per caption word so the caption can be read. Within a move, packets and",
          "blocks are deliberately staggered.")),
        c("Problem and fix are paired", paste(
          "scale must follow an overload on the same block; swap needs the new technology;",
          "drill needs two to five inner parts. Anything missing falls back to a spotlight,",
          "with a note.")),
        c("No invented numbers", paste(
          "Captions describe an improvement in words. Any figure a viewer sees is one the app",
          "computed from the design, which is the owner rule applied to animation."))
      )
      tagList(lapply(seq_along(rules), function(i)
        div(style = paste0("background:rgba(34,64,62,0.04); border-left:3px solid #EE7159;",
                           " border-radius:6px; padding:9px 12px; margin-bottom:7px;"),
          tags$strong(style = "color:#22403E; font-size:12.5px;",
                      paste0(i, ". ", rules[[i]][1])),
          tags$div(style = "font-size:11.5px; color:#55736E; margin-top:3px; line-height:1.45;",
                   rules[[i]][2]))))
    })

    output$validation_panel <- renderUI({
      df <- data.frame(
        Check = c("Unknown move", "Unknown component id", "Hop with no link",
                  "Too many scenes", "Caption too long", "scale without an overload",
                  "drill with fewer than two parts", "swap without a technology",
                  "scale copies out of range", "No scenes at all",
                  "Missing build or result"),
        Does = c("Becomes a spotlight", "Dropped from the scene",
                 "Re-routed within four hops, or dropped",
                 paste("Cut to", STORY_MAX_SCENES), 
                 paste("Cut to", STORY_MAX_CAPTION_WORDS, "words"),
                 "Becomes a spotlight", "Becomes a spotlight", "Becomes a spotlight",
                 "Clamped to 2 to 4", "A default story is built from the design",
                 "One is inserted"),
        Noted = rep("have", 11),
        stringsAsFactors = FALSE)
      simple_table(df, headers = c("If the storyboard says", "The planner",
                                   "Told the viewer"),
                   status_col = "Noted", widths = c("34%", "46%", "20%"))
    })
  })
}
