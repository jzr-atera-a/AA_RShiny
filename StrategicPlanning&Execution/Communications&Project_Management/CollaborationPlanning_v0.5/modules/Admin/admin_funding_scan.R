# ---- module ----------------------------------------------
# id:           admin_funding_scan
# name:         Funding scan (Claude)
# icon:         satellite-dish
# description:  Claude searches the live web for grants, programmes and other schemes, with descriptions and key dates, and puts them in the calendar
# packages:     shiny, DT
# -----------------------------------------------------------

admin_funding_scan_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Claude searches the web now (not from memory) for funding and support schemes and returns each one with a description, ",
         "every key date it finds (opening, briefings, expression of interest, deadline, interview, decision) and the page it came from. ",
         "Chosen schemes go into 1 Discover and their dates into the Calendar, where you can appoint people. Always confirm dates on the funder's page."),
    card("What to look for",
      layout_columns(col_widths = c(4, 3, 3, 2),
        selectizeInput(ns("cats"), "Kinds of scheme", multiple = TRUE, selected = c("grants", "competitions"),
          choices = c("grants", "competitions", "accelerator programmes", "incubator programmes", "loans and investment schemes",
                      "R&D tax and innovation vouchers", "procurement and SBRI challenges", "awards and prizes", "export and trade support")),
        textInput(ns("country"), "Country", "United Kingdom"),
        textInput(ns("region"), "City or region", "All"),
        numericInput(ns("n"), "How many (1-10)", 6, min = 1, max = 10)),
      layout_columns(col_widths = c(8, 2, 2),
        textInput(ns("focus"), "Focus", width = "100%", placeholder = "e.g. AI for energy networks, autonomous vehicles, SME feasibility"),
        numericInput(ns("months"), "Months ahead", 6, min = 1, max = 24),
        selectInput(ns("model"), "Model", CLAUDE_MODELS)),
      checkboxInput(ns("use_profile"), "Use the company profile from General settings", TRUE),
      div(class = "btn-row",
        actionButton(ns("go"), "Search with Claude", class = "btn-brand", icon = icon("magnifying-glass")),
        actionButton(ns("recheck"), "Re-check dates of saved programmes", class = "btn-ghost", icon = icon("rotate")))),
    uiOutput(ns("results")),
    card("Earlier scans", DTOutput(ns("log"))))
}

admin_funding_scan_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    found <- reactiveVal(NULL); last_query <- reactiveVal("")
    observe(updateSelectInput(session, "model", selected = ctx$settings()$claude_model))
    observe(updateNumericInput(session, "months", value = num0(ctx$settings()$scan_months)))

    run <- function(prompt, label) {
      res <- tryCatch(withProgress(message = label, claude_call(prompt, max_tokens = 6000, web_search = TRUE, model = input$model, max_searches = 10)),
                      error = function(e) { showNotification(safe_error_text(e), type = "error", duration = 10); NULL })
      req(res)
      out <- parse_scan_text(res$text)
      if (!nrow(out$programmes)) { showNotification("Nothing came back in the expected format. Try a broader search.", type = "warning"); return(NULL) }
      out$links <- res$links; last_query(prompt); found(out)
    }
    observeEvent(input$go, {
      req(ctx$admin_ok(), length(input$cats))
      prof <- if (isTRUE(input$use_profile)) ctx$settings()$company_profile else ""
      run(scan_prompt(input$cats, input$country, input$region, input$focus, max(1, num0(input$months)), max(1, min(10, num0(input$n))), prof),
          "Claude is searching the web...")
    })
    observeEvent(input$recheck, {
      req(ctx$admin_ok())
      p <- claude_safe(ctx$data$programmes()); p <- p[opp_type_of(p) == "programme" & !p$stage %in% c("Learn"), , drop = FALSE]
      p <- head(p[order(p$closes_date == "", p$closes_date), , drop = FALSE], 8)
      if (!nrow(p)) return(showNotification("No saved programmes to re-check.", type = "warning"))
      prompt <- paste0("For each funding programme below, open its page (search the web if the link is missing) and report its current ",
        "description and every key date from today (", today_chr(), ") onwards. Never use memory. Reply in exactly this format, one field per line:\n",
        programme_format_help, "\n", SCAN_EXTRA_HELP, "\n\nProgrammes:\n",
        paste0("- ", p$programme_name, " (", p$funder, ") ", p$source_url, collapse = "\n"))
      run(prompt, "Claude is re-checking saved programmes...")
    })

    output$results <- renderUI({
      f <- found(); req(f)
      p <- f$programmes; d <- f$dates
      have <- programme_key(ctx$data$all_programmes())
      card(sprintf("%d scheme(s) found", nrow(p)),
        lapply(seq_len(nrow(p)), function(i) {
          r <- p[i, ]; dd <- d[d$row == r$row, , drop = FALSE]
          known <- programme_key(data.frame(funder = r$funder %||% "", programme_name = r$programme_name)) %in% have
          src <- unique(c(r$source_url %||% "", trimws(strsplit(r$verified_urls %||% "", "[, ]+")[[1]]))); src <- src[grepl("^https?://", src)]
          div(class = "gate-item",
            checkboxInput(ns(paste0("pick_", i)), tagList(tags$b(r$programme_name), if (known) span(class = "pill pill-off", "already saved: dates only")), TRUE),
            div(class = "small muted", paste(c(r$funder %||% "", r$amount_of_money %||% "", r$category %||% ""), collapse = " - ")),
            if (nzchar(r$description %||% "")) p(class = "small", r$description),
            if (nrow(dd)) tags$ul(class = "small", lapply(seq_len(nrow(dd)), function(j)
              tags$li(span(class = "ev-dot", style = paste0("background:", EVENT_KIND_COLOURS[dd$kind[j]] %||% "#999")),
                      tags$b(dd$date[j]), if (nzchar(dd$time[j])) paste0(" ", dd$time[j]), " - ", dd$title[j])))
            else note("warn", "No exact dates found: only the scheme will be saved."),
            if (length(src)) p(lapply(src, function(u) tags$a(href = u, target = "_blank", rel = "noopener", class = "link-chip", u)))
            else note("warn", "No source link: saved as unverified."))
        }),
        div(class = "btn-row", actionButton(ns("save"), "Save selected to Discover and the Calendar", class = "btn-brand"),
            actionButton(ns("discard"), "Discard", class = "btn-ghost")))
    })
    observeEvent(input$discard, found(NULL))
    observeEvent(input$save, {
      req(ctx$admin_ok()); f <- found(); req(f)
      keep <- vapply(seq_len(nrow(f$programmes)), function(i) isTRUE(input[[paste0("pick_", i)]]), TRUE)
      req(any(keep))
      r <- save_scan(f$programmes[keep, , drop = FALSE], f$dates, ctx$user(), last_query(), input$model)
      ctx$bump(); found(NULL)
      showNotification(sprintf("Saved %d new scheme(s) (%d already there) and %d date(s) to the Calendar.", r$programmes, r$skipped %||% 0, r$events),
                       type = "message", duration = 8)
    })
    output$log <- renderDT({
      req(ctx$admin_ok()); l <- ctx$read("scan_log"); l <- l[order(l$run_at, decreasing = TRUE), , drop = FALSE]
      datatable(data.frame(When = l$run_at, By = l$run_by, Model = l$model, Found = l$found, `New schemes` = l$saved_programmes,
                           `New dates` = l$saved_events, check.names = FALSE), rownames = FALSE, options = list(pageLength = 5, dom = "tp"))
    })
  })
}
