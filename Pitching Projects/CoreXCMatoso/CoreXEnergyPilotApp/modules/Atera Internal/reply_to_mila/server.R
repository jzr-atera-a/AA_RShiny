# modules/CoreX Questions/reply_to_mila/server.R

reply_to_mila_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$count <- renderUI({
      w <- length(strsplit(trimws(input$draft %||% ""), "\\s+")[[1]])
      tags$small(style = "color:#a8b6d8;", paste0(w, " words"))
    })

    output$download <- downloadHandler(
      filename = function() paste0("Reply_to_Mila_CoreX_questions_", format(Sys.Date(), "%Y%m%d"), ".txt"),
      content = function(file) writeLines(input$draft, file, useBytes = TRUE))

    observeEvent(input$copy, {
      session$sendCustomMessage(ns("clip"), input$draft)
      showNotification("Draft copied to clipboard", type = "message")
    })

    observeEvent(input$reset, updateTextAreaInput(session, "draft", value = MILA_REPLY))

    output$flags <- DT::renderDT({
      d <- FLAGS; names(d) <- c("Q", "Do not commit to", "Why"); dt_dark(d, page = 11)
    })

    observeEvent(input$refine, {
      if (!isTRUE(api_manager$claude_authenticated)) {
        output$refine_status <- renderUI(div(class = "status-error",
          icon("times-circle"), " Claude API not connected. Save and test credentials under API Configuration first."))
        return()
      }
      output$refine_status <- renderUI(div(class = "status-info", icon("spinner", class = "fa-spin"), " Refining..."))
      prompt <- paste0(
        "You are editing an email from Jos\u00e9 Zubizarreta (Director, Atera Analytics, the analytics partner) to Mila at Vidina Solutions, ",
        "answering four questions from the client CoreX about an energy-optimisation pilot at a ferronickel plant. ",
        "Keep every factual figure and every 'Do not commit' line. Do not add new commitments. Return only the email text.\n\n",
        "Instruction: ", input$instruction, "\n\nEmail:\n", input$draft)
      res <- tryCatch(api_manager$call_claude(prompt, max_tokens = 3000), error = function(e) e)
      if (inherits(res, "error")) {
        output$refine_status <- renderUI(div(class = "status-error", icon("times-circle"), " ", conditionMessage(res)))
      } else {
        updateTextAreaInput(session, "refined", value = res$text)
        output$refine_status <- renderUI(div(class = "status-success", icon("check-circle"), " Done \u2013 review before using."))
      }
    })

    observeEvent(input$use_refined, {
      req(nchar(input$refined) > 0)
      updateTextAreaInput(session, "draft", value = input$refined)
    })
  })
}
