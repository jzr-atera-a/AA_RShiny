# modules/costs/server.R - every API and tool, what it costs in money and in the provider's own
# units, the free alternative, and a calculator for a whole film or short before you start.

costs_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    output$catalog <- renderDT({
      cc <- cost_catalog(st$prices)
      cc$`Free alternative` <- ifelse(grepl("^is free", cc$`Free alternative`), '<span class="tb-chip ok">free</span>',
                                      ifelse(grepl("^none", cc$`Free alternative`), '<span class="tb-chip mute">none</span>',
                                             paste0('<span class="tb-chip ok">', htmltools::htmlEscape(cc$`Free alternative`), '</span>')))
      tb_dt(cc, page = 25, dom = "t", escape = c(1, 2, 3, 4, 5, 7), ordering = FALSE)
    })

    observe(updateSelectInput(session, "nb_size", choices = image_sizes_for(input$nb_model),
                              selected = if (isTRUE(isolate(input$nb_size) %in% image_sizes_for(input$nb_model))) isolate(input$nb_size) else "1K"))

    plan <- reactive({
      p <- st$prices
      n <- input$shots; secs <- input$secs
      res <- quality_preset(input$engine, input$quality)
      lim <- switch(input$engine, kling = c(3, 15), wan = c(1, 10), omni = c(8, 8))
      s <- max(lim[1], min(lim[2], secs))
      renders <- n * (1 + input$rerolls / 100)
      words <- n * s * 2.5
      rows <- list(
        list("Shot plan", if (input$planner == "gemini") quote_gemini_text() else quote_claude(input$planner, 1500, 3500, p)),
        list("Character reference", quote_image("gemini", p, input$nb_model, input$nb_size, 1)),
        list(sprintf("Start frames (%d)", n), quote_image("gemini", p, input$nb_model, input$nb_size, n)),
        list(sprintf("Video renders (%.0f \u00D7 %d s, %s%s)", renders, s, input$engine, if (res == "auto") "" else paste0(" ", res)),
             { q <- quote_video(input$engine, s, p, res); q$usd <- q$usd * renders; q$credits <- q$credits * renders; q }),
        list("Voiceover", if (input$voice == "none") quote_free("No voiceover") else quote_tts(input$voice, strrep("x", round(words * 5.5)), p)),
        list("Captions (faster-whisper)", quote_free()),
        list("Assembly (ffmpeg)", quote_free()),
        list("Finishing", switch(input$finish, none = quote_free("None"), local = quote_free(),
                                 upscale = quote_upscale(1920, 1080, n * s, 24, 2, p)))
      )
      data.frame(Step = vapply(rows, `[[`, "", 1),
                 `USD (estimate)` = vapply(rows, function(r) round(r[[2]]$usd, 3), 0),
                 `Provider units` = vapply(rows, function(r) if (isTRUE(r[[2]]$free)) "free" else
                   sprintf("%s %s", format(round(r[[2]]$credits, 1), big.mark = ","), r[[2]]$unit), ""),
                 Note = vapply(rows, function(r) r[[2]]$note, ""),
                 check.names = FALSE, stringsAsFactors = FALSE)
    })

    output$total <- renderUI({
      d <- plan()
      tags$div(class = "tb-calc-total",
        tags$span(class = "v", fmt_usd(sum(d$`USD (estimate)`))),
        tags$span(class = "l", sprintf("for %d s of film \u00B7 %d of %d steps free", input$shots * input$secs, sum(d$`Provider units` == "free"), nrow(d))))
    })

    output$chart <- renderPlotly({
      d <- plan()
      d <- d[d$`USD (estimate)` > 0, , drop = FALSE]
      if (nrow(d) == 0) return(tb_empty_plot("Every step is free with these settings"))
      d$Step <- factor(d$Step, levels = rev(d$Step))
      plot_ly(d, x = ~`USD (estimate)`, y = ~Step, type = "bar", orientation = "h", marker = list(color = "#059669"),
              text = ~fmt_usd(`USD (estimate)`), textposition = "outside", cliponaxis = FALSE, hoverinfo = "x+y") |>
        tb_layout(xt = "USD", legend = FALSE) |>
        plotly::layout(xaxis = list(range = c(0, max(d$`USD (estimate)`) * 1.22)))
    })

    output$breakdown <- renderDT(tb_dt(plan(), dom = "t", ordering = FALSE))

    output$by_provider <- renderDT({
      l <- st$ledger
      if (nrow(l) == 0) return(tb_dt(data.frame(Provider = character(), Calls = integer(), `USD (estimate)` = numeric(), check.names = FALSE), dom = "t"))
      agg <- do.call(rbind, lapply(split(l, l$provider), function(d) data.frame(
        Provider = d$provider[1], Calls = nrow(d), `USD (estimate)` = round(sum(d$cost_usd), 3),
        `Provider units` = paste(unique(sprintf("%s %s", format(sum(d$credits), big.mark = ","), d$credit_unit[nzchar(d$credit_unit)])), collapse = "; "),
        check.names = FALSE, stringsAsFactors = FALSE)))
      tb_dt(agg, dom = "t")
    })
  })
}
