# modules/claude/server.R - chat with Claude, plus hand-offs of its replies to the Image and Video tabs

SYSTEM_PRESETS <- list(
  img = "You write prompts for AI image generators. Reply with one vivid, concrete prompt of 40-80 words covering subject, setting, lighting, lens and style. No preamble.",
  vid = "You plan short AI video shots. Reply as a numbered shot list. For each shot give the duration in seconds, the camera move, the action, the lighting and a one-to-two sentence video prompt.",
  scene = "You are a screenwriter for short action films. Write tight, visual scenes with minimal dialogue and clear beats."
)

claude_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {
    history <- reactiveVal(list())   # list of list(role, content)

    observe(updateSelectInput(session, "model", choices = st$models$claude,
                              selected = isolate(input$model)))

    observeEvent(input$preset, {
      p <- SYSTEM_PRESETS[[input$preset]]
      if (!is.null(p)) updateTextAreaInput(session, "system", value = p)
    }, ignoreInit = TRUE)

    observeEvent(input$clear, history(list()))

    observeEvent(input$send, {
      msg <- trimws(input$user_msg %||% "")
      if (!nzchar(msg)) return()
      key <- st$keys$anthropic
      if (!nzchar(key)) {
        showNotification("Add your Anthropic key in the Settings tab first.", type = "error")
        return()
      }

      msgs <- c(history(), list(list(role = "user", content = msg)))
      # Worst case for the guard: the whole history as input, max_tokens as output
      sent_chars <- sum(vapply(msgs, function(m) nchar(m$content), numeric(1))) + nchar(input$system)
      est <- est_claude_cost(ceiling(sent_chars / 4), input$max_tokens, st$prices, input$model)

      res <- withProgress(message = "Asking Claude...", value = 0.5, {
        run_paid_call(st, "anthropic", input$model, "text", 1, est, function() {
          r <- claude_chat(key, input$model, msgs, input$system, input$max_tokens, input$temperature)
          actual <- est_claude_cost(r$input_tokens, r$output_tokens, st$prices, input$model)
          list(value = r, cost = actual, credits = r$input_tokens + r$output_tokens)
        })
      })

      if (res$ok) {
        history(c(msgs, list(list(role = "assistant", content = res$value$text))))
        updateTextAreaInput(session, "user_msg", value = "")
      } else {
        showNotification(res$msg, type = "error", duration = 10)
      }
    })

    output$transcript <- renderUI({
      h <- history()
      if (length(h) == 0) return(tb_empty("comments", "Start a conversation",
        "Pick a quick role, for example <b>Image prompt writer</b>, then send a message. Hand any reply to the Image or Video page."))
      tagList(lapply(h, function(m) {
        tags$div(class = paste("tb-msg", m$role),
          tags$div(class = "tb-avatar", if (m$role == "user") icon("user") else icon("asterisk")),
          tags$div(class = "tb-bubble", m$content))
      }))
    })

    output$cost_line <- renderUI({
      last <- st$ledger[st$ledger$provider == "anthropic", , drop = FALSE]
      q <- quote_claude(input$model %||% "claude-haiku-5-5", 500, input$max_tokens %||% 1024, st$prices)
      tagList(tb_cost(q, prefix = "Next message, at most"),
        if (nrow(last) > 0) tags$div(class = "tb-note-line", sprintf("This session: %d Claude call(s), %s tokens, about %s.",
                                     nrow(last), fmt_n(sum(last$credits %||% 0)), fmt_usd(sum(last$cost_usd), 4))))
    })

    last_assistant <- function() {
      h <- history()
      for (m in rev(h)) if (m$role == "assistant") return(m$content)
      NULL
    }

    observeEvent(input$to_image, {
      txt <- last_assistant()
      if (is.null(txt)) return(showNotification("Claude has not replied yet.", type = "warning"))
      st$handoff <- txt
      showNotification("Sent to the Image tab. Open it and press 'Load prompt from Claude'.", type = "message")
    })

    observeEvent(input$to_video, {
      txt <- last_assistant()
      if (is.null(txt)) return(showNotification("Claude has not replied yet.", type = "warning"))
      st$handoff <- txt
      showNotification("Sent to the Video tab. Open it and press 'Load prompt from Claude'.", type = "message")
    })
  })
}
