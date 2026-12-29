# modules/mod_image.R - images with Nano Banana (Gemini) or OpenAI.
# Nano Banana options are all optional: model (2 / Pro / Lite / legacy), size (512 to 4K),
# up to 14 reference images, and conversational editing of the current image with a version
# history you can step back through.

image_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {
    ref_paths <- reactiveVal(character())

    observe({
      ch <- if (identical(input$provider, "openai")) st$models$openai_image else st$models$gemini_image
      updateSelectInput(session, "model", choices = ch)
    })
    observeEvent(input$model, {
      sz <- image_sizes_for(input$model)
      updateSelectInput(session, "size", choices = sz, selected = if (isTRUE(isolate(input$size) %in% sz)) isolate(input$size) else sz[min(2, length(sz))])
    })

    observeEvent(input$refs, {
      f <- input$refs
      dest <- vapply(seq_len(nrow(f)), function(i) {
        d <- new_output_path("reference", tolower(tools::file_ext(f$name[i])))
        file.copy(f$datapath[i], d, overwrite = TRUE); d
      }, "")
      ref_paths(dest)
    })

    all_refs <- reactive({
      if (!identical(input$provider, "gemini")) return(character())
      r <- ref_paths()
      if (isTRUE(input$use_char) && nzchar(st$character_ref) && file.exists(st$character_ref)) r <- c(st$character_ref, r)
      r
    })

    output$refs_info <- renderUI({
      n <- length(all_refs()); mx <- max_refs_for(input$model %||% "")
      if (n == 0) return(NULL)
      tagList(tags$div(class = "tb-ref-strip", lapply(all_refs(), function(p) tags$img(src = out_url(p)))),
              tags$div(class = "tb-note-line", sprintf("%d reference image(s)%s. This model takes up to %d.", n,
                       if (n > mx) sprintf("; only the first %d will be sent", mx) else "", mx)))
    })

    observeEvent(input$from_claude, {
      if (nzchar(st$handoff)) updateTextAreaInput(session, "prompt", value = st$handoff)
      else showNotification("Nothing from Claude yet.", type = "warning")
    })

    current_quote <- reactive(quote_image(input$provider, st$prices, input$model %||% "", input$size %||% "1K"))
    output$cost_est <- renderUI(tb_cost(current_quote()))

    observeEvent(input$generate, {
      prompt <- trimws(input$prompt %||% "")
      if (!nzchar(prompt)) return(showNotification("Please enter a prompt.", type = "error"))
      provider <- input$provider
      editing <- identical(input$mode, "edit")
      if (editing && (!nzchar(st$last_image) || !file.exists(st$last_image)))
        return(showNotification("There is no current image to edit yet.", type = "warning"))
      if (editing && provider != "gemini") return(showNotification("Editing uses Nano Banana. Switch the provider to Gemini.", type = "warning"))
      refs <- utils::head(all_refs(), max_refs_for(input$model))
      spec <- list(provider = provider, model = input$model,
                   prompt = if (editing) prompt else style_prompt(prompt, input$style),
                   aspect = input$aspect, quality = input$quality %||% "medium", size = input$size %||% "1K",
                   references = refs, edit_path = if (editing) st$last_image else NULL,
                   prefix = if (editing) "nb_edit" else paste0(provider, "_image"))
      q <- current_quote()
      request_paid(st, q, sprintf("%s with %s", if (editing) "Edit image" else "New image", input$model), function() {
        tryCatch({
          job_submit(st, "image", sprintf("%s (%s %s)", if (editing) "Edit" else "Image", input$model, input$size %||% ""),
                     spec = spec, provider = provider, model = input$model, quote = q,
                     target = list(type = "image_tab"), keys_needed = provider)
          showNotification("Queued. It appears here when ready (usually under a minute).", type = "message")
        }, error = function(e) showNotification(conditionMessage(e), type = "error", duration = 10))
      })
    })

    output$preview <- renderUI({
      u <- out_url(st$last_image)
      if (is.null(u)) return(tb_empty("image", "No image yet", "Write a prompt and press Generate. Every result becomes a version you can return to or edit.", tall = TRUE))
      tb_media(u, "image", caption = tagList(tags$span(sprintf("Version %d of %d", max(1, match(st$last_image, st$image_versions, nomatch = 1)), max(1, length(st$image_versions)))),
                                              tags$code(basename(st$last_image))))
    })

    output$meta <- renderUI({
      p <- st$last_image
      if (!nzchar(p)) return(NULL)
      if (!nzchar(st$last_image_info %||% "")) return(NULL)
      tb_callout(htmltools::htmlEscape(st$last_image_info), "info", title = "Revised prompt:")
    })

    output$versions <- renderUI({
      v <- st$image_versions
      v <- v[file.exists(v)]
      if (length(v) == 0) return(tb_empty("clone", "No versions yet", "Each new image and each edit is kept here."))
      tags$div(class = "tb-thumbs", lapply(seq_along(v), function(i) {
        tags$div(class = paste("tb-thumb", if (identical(v[i], st$last_image)) "on"), title = basename(v[i]),
                 onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", session$ns("pick_ver"), basename(v[i])),
                 tags$img(src = out_url(v[i])),
                 tags$span(class = "tb-thumb-b", if (grepl("^nb_edit", basename(v[i]))) "EDIT" else "NEW"),
                 tags$span(class = "tb-thumb-l", sprintf("v%d", i)))
      }))
    })
    observeEvent(input$pick_ver, {
      v <- st$image_versions
      hit <- v[basename(v) == input$pick_ver]
      if (length(hit)) st$last_image <- hit[1]
    })

    observeEvent(input$to_video, {
      if (!nzchar(st$last_image)) return(showNotification("Generate an image first.", type = "warning"))
      st$start_frame <- st$last_image
      showNotification("Set as the Video tab's start frame.", type = "message")
    })
    observeEvent(input$to_char, {
      if (!nzchar(st$last_image)) return(showNotification("Generate an image first.", type = "warning"))
      st$character_ref <- st$last_image
      showNotification("Set as the Storyboard character reference.", type = "message")
    })

    output$download <- downloadHandler(
      filename = function() { p <- isolate(st$last_image); if (nzchar(p)) basename(p) else "image.png" },
      content = function(file) { p <- isolate(st$last_image); if (!nzchar(p)) stop("Nothing yet"); file.copy(p, file) }
    )
  })
}
