# modules/server_unit.R - per unit: sources log, references check, marking grid, deadline, submission check, exports
# (Word, PDF, notes) and the AI-use statement.

server_unit <- function(u, input, output, session, S) { rid <- paste0(u$id, "_refs")
  answers <- reactive(paste(vapply(u$questions, function(q) input[[paste0("txt_", q$id)]] %||% "", ""), collapse = "\n\n")); refs <- reactive(input[[paste0("txt_", rid)]] %||% "")
  latest <- function(qid) { h <- Filter(function(r) r$kind == "feedback", history_for(S$H(), qid)); if (length(h)) h[[length(h)]]$feedback else NULL }
  srcs <- reactive(S$SRC()[[u$id]] %||% list()); set_srcs <- function(x) { a <- S$SRC(); a[[u$id]] <- x; S$SRC(a); SOURCES$save(a) }

  output[[paste0("due_", u$id)]] <- renderUI({ d <- suppressWarnings(as.Date(S$PRF()$deadlines[[u$id]] %||% "")); if (is.na(d)) return(NULL); n <- as.integer(d - Sys.Date())
    tags$p(tags$span(class = "pill pill-due", if (n >= 0) sprintf("Deadline %s: %d day(s) left", format(d, "%d %b %Y"), n) else sprintf("Deadline %s has passed", format(d, "%d %b %Y")))) })

  # sources
  observeEvent(input[[paste0("sadd_", u$id)]], { s <- list(id = new_id("S"), author = trimws(input[[paste0("sa_", u$id)]] %||% ""), year = trimws(input[[paste0("sy_", u$id)]] %||% ""), title = trimws(input[[paste0("st_", u$id)]] %||% ""),
      publisher = trimws(input[[paste0("sp_", u$id)]] %||% ""), url = trimws(input[[paste0("su_", u$id)]] %||% ""), accessed = trimws(input[[paste0("sd_", u$id)]] %||% ""), supports = trimws(input[[paste0("ss_", u$id)]] %||% ""))
    if (!nzchar(s$author) || !nzchar(s$title)) { showNotification("Author and title are needed.", type = "warning"); return() }
    set_srcs(c(srcs(), list(s))); for (f in c("sa_", "sy_", "st_", "sp_", "su_", "sd_")) updateTextInput(session, paste0(f, u$id), value = ""); updateTextAreaInput(session, paste0("ss_", u$id), value = "") })
  observeEvent(input[[paste0("sdel_", u$id)]], { set_srcs(Filter(function(s) s$id != input[[paste0("sdel_", u$id)]]$s, srcs())) })
  output[[paste0("slist_", u$id)]] <- renderUI({ s <- srcs(); if (!length(s)) return(tags$p(class = "muted", "No sources yet. Add each source when you read it, with a note of what it supports.")); a <- answers()
    tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Reference (Harvard)"), tags$th("Supports"), tags$th("Cited?"), tags$th(""))), tags$tbody(lapply(s, function(x) { cited <- source_cited(x, a)
      tags$tr(tags$td(harvard(x)), tags$td(class = "muted", x$supports %||% ""), tags$td(st_badge(if (cited) "met" else "not_met", if (cited) "cited" else "not cited yet")), tags$td(tags$button(type = "button", class = "btn btn-default btn-xs", onclick = sprintf("Shiny.setInputValue('sdel_%s', {s:'%s', t:Date.now()}, {priority:'event'})", u$id, x$id), icon("trash")))) }))) })
  observeEvent(input[[paste0("s2r_", u$id)]], { s <- srcs(); if (!length(s)) return(); lines <- sort(vapply(s, harvard, "")); cur <- refs(); have <- trimws(strsplit(cur, "\n")[[1]])
    new <- setdiff(lines, have); updateTextAreaInput(session, paste0("txt_", rid), value = paste(c(if (nzchar(trimws(cur))) cur, new), collapse = "\n")); showNotification(sprintf("%d reference(s) added.", length(new)), type = "message") })

  # references
  output[[paste0("cites_", u$id)]] <- renderUI({ ci <- unique(ref_citations(answers())); tags$div(class = "card", tags$h5(sprintf("Citations found in your answers (%d)", length(ci))), if (length(ci)) tags$ul(lapply(ci, tags$li)) else tags$p(class = "muted", "None found yet: in-text citations look like (Author, 2024)."), tags$p(class = "muted", "Found by a simple search for (Author, year); check the list yourself.")) })
  refres <- reactiveVal(NULL)
  observeEvent(input[[paste0("fb_", rid)]], { if (words_of(refs()) < 5) { showNotification("Add your references first.", type = "warning"); return() }
    res <- withProgress(message = "Checking the references...", value = 0.4, tryCatch({ r <- getOption("lat_coach.call", claude_call)(REF_SYSTEM, ref_prompt(u, refs(), answers()), S$key(), input$model); j <- fb_guard(fb_parse(r$text), paste(refs(), answers())); j$counts <- fb_counts(j, vapply(REF_CRITERIA, `[[`, "", "id")); j$words <- words_of(refs()); j }, error = function(e) e))
    if (inherits(res, "error")) { showNotification(conditionMessage(res), type = "error", duration = 10); return() }
    refres(res); S$H(history_add(list(id = new_id(), kind = "feedback", qid = rid, unit = u$id, at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), words = res$words, draft = refs(), feedback = res)))
    bq_append(list(row_id = new_id(), saved_at = format(Sys.time(), tz = "UTC", usetz = FALSE), unit = u$id, question = rid, kind = "references", words = res$words, readiness = res$readiness, criteria_met = res$counts$met, criteria_total = res$counts$total, draft = refs(), feedback_json = as.character(jsonlite::toJSON(res, auto_unbox = TRUE, null = "null")), model = input$model)) })
  output[[paste0("fbout_", rid)]] <- renderUI({ j <- refres() %||% latest(rid); fb_view(j, "Feedback on the references", setNames(lapply(REF_CRITERIA, `[[`, "text"), vapply(REF_CRITERIA, `[[`, "", "id"))) })

  # marking grid
  grid <- reactive(do.call(rbind, lapply(u$questions, function(q) { l <- latest(q$id); h <- Filter(function(r) r$kind == "feedback", history_for(S$H(), q$id))
    data.frame(Question = q$label, Marks = q$marks, Words = sprintf("%d / %d", words_of(input[[paste0("txt_", q$id)]] %||% ""), q$words), Ideas = length(S$IDE()[[q$id]] %||% list()), Rounds = length(h),
      Criteria = if (is.null(l)) "-" else sprintf("%d of %d met", l$counts$met, l$counts$total), Status = if (is.null(l)) "Not checked" else READY_TXT[[l$readiness]], stringsAsFactors = FALSE) })))
  output[[paste0("grid_", u$id)]] <- renderUI({ g <- grid(); tw <- sum(vapply(u$questions, function(q) words_of(input[[paste0("txt_", q$id)]] %||% ""), 0))
    tagList(tags$table(class = "fb-table", tags$thead(tags$tr(lapply(names(g), tags$th))), tags$tbody(lapply(seq_len(nrow(g)), function(i) tags$tr(lapply(g[i, ], function(x) tags$td(x)))))),
      tags$p(class = if (tw >= u$words[1] && tw <= u$words[2]) "ok-line" else "muted", sprintf("Total so far: %d words (the unit asks for %d-%d, excluding references).", tw, u$words[1], u$words[2]))) })

  # submission check
  output[[paste0("check_", u$id)]] <- renderUI({ g <- grid(); tw <- sum(vapply(u$questions, function(q) words_of(input[[paste0("txt_", q$id)]] %||% ""), 0)); a <- answers(); r <- refs()
    chs <- lapply(u$questions, function(q) all_checks(q, input[[paste0("txt_", q$id)]] %||% "", r)); longq <- sum(vapply(chs, function(x) length(x$instr$long_quotes), 0)); unl <- sum(vapply(chs, function(x) length(x$instr$unlabelled), 0))
    notin <- unique(unlist(lapply(chs, function(x) x$evidence$not_in_refs))); acc <- sum(vapply(u$questions, function(q) length((latest(q$id) %||% list())$accuracy %||% list()), 0))
    unused <- Filter(function(s) !source_cited(s, a), srcs()); tasks <- unique(vapply(u$questions, `[[`, "", "task"))
    tw_task <- vapply(tasks, function(t) { qs <- Filter(function(q) q$task == t, u$questions); w <- sum(vapply(qs, function(q) words_of(input[[paste0("txt_", q$id)]] %||% ""), 0)); tg <- qs[[1]]$task_words; w >= 0.9 * tg && w <= 1.1 * tg }, TRUE)
    item <- function(b, t, sub = NULL) tags$li(st_badge(if (isTRUE(b)) "met" else "not_met", if (isTRUE(b)) "Pass" else "To do"), t, if (!is.null(sub)) tags$div(class = "muted small", sub))
    man <- function(k, t) tags$li(checkboxInput(paste0("man_", u$id, "_", k), t, value = isTRUE(S$PRF()$manual[[paste0(u$id, "_", k)]])))
    tagList(tags$h6("The answer sheet's instructions"), tags$ul(class = "crit",
        item(nzchar(input$p_name %||% "") && grepl("^D100", input$p_lat %||% ""), "1. Name and LAT Student ID (D100xxxx) at the top (Settings)"),
        item(TRUE, "2. Answers numbered to match the questions (the export does this)"), item(words_of(r) > 5 && !length(notin), "3. References section citing every source", if (length(notin)) paste("Cited but not listed:", paste(notin, collapse = ", "))),
        item(longq == 0, "4. No long quotations", if (longq) sprintf("%d over 30 words", longq)), item(unl == 0, "5. Every diagram labelled (third-party source or own work)", if (unl) sprintf("%d figure(s) with no source line found", unl)), item(TRUE, "6. Word Count at the start of each task (the export does this)")),
      tags$h6("Words"), tags$ul(class = "crit", item(tw >= u$words[1] && tw <= u$words[2], sprintf("Total %d words, within %d-%d", tw, u$words[1], u$words[2])), lapply(seq_along(tasks), function(i) item(tw_task[[i]], sprintf("%s within 10%% of its word guidance", tasks[i])))),
      tags$h6("Quality"), tags$ul(class = "crit", item(all(g$Status == READY_TXT[["ready"]]), "Every question's latest feedback is Ready", paste(sprintf("%s: %s", g$Question, g$Status), collapse = "; ")), item(acc == 0, "No open 'check in a source' flags in the latest feedback", if (acc) sprintf("%d open", acc)), item(!length(unused), "Every source in your log is cited", if (length(unused)) paste(vapply(unused, function(s) s$author, ""), collapse = ", "))),
      tags$h6("Learner statement (confirm yourself)"), tags$ul(class = "crit plain", lapply(seq_along(LAT_LEARNER_STATEMENT), function(k) man(k, LAT_LEARNER_STATEMENT[k])))) })
  for (k in seq_along(LAT_LEARNER_STATEMENT)) local({ kk <- k; observeEvent(input[[paste0("man_", u$id, "_", kk)]], { p <- S$PRF(); p$manual[[paste0(u$id, "_", kk)]] <- isTRUE(input[[paste0("man_", u$id, "_", kk)]]); S$PRF(p); PREFS$save(p) }, ignoreInit = TRUE) })

  # exports and statement
  doc <- function() { d <- reactiveValuesToList(S$D); for (q in u$questions) d[[q$id]] <- input[[paste0("txt_", q$id)]] %||% ""; d[[rid]] <- refs(); d }
  prof <- function() list(name = input$p_name, lat_id = input$p_lat, abe = input$p_abe, date = input$p_date)
  output[[paste0("dl_", u$id)]] <- downloadHandler(filename = function() sprintf("%s_answers_%s.docx", gsub("[^A-Za-z0-9]+", "_", u$short), format(Sys.Date(), "%Y-%m-%d")), content = function(file) export_docx(u, doc(), prof(), file))
  output[[paste0("dlpdf_", u$id)]] <- downloadHandler(filename = function() sprintf("%s_answers_%s.pdf", gsub("[^A-Za-z0-9]+", "_", u$short), format(Sys.Date(), "%Y-%m-%d")), content = function(file) { r <- export_pdf(u, doc(), prof(), file); if (!isTRUE(r)) { showNotification(r, type = "error", duration = 10); writeLines(r, file) } })
  output[[paste0("dlnotes_", u$id)]] <- downloadHandler(filename = function() sprintf("%s_notes_%s.docx", gsub("[^A-Za-z0-9]+", "_", u$short), format(Sys.Date(), "%Y-%m-%d")), content = function(file) export_notes(u, S$IDE(), srcs(), file))
  output[[paste0("stmt_", u$id)]] <- renderUI(textAreaInput(paste0("stmt_txt_", u$id), NULL, ai_statement(u, S$H(), S$AUT()), width = "100%", height = "170px"))
}
