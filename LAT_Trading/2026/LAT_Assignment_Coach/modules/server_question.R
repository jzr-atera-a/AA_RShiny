# modules/server_question.R - everything inside one question tab: ideas and plan, live writing aids, checks, feedback in
# four modes with self-assessment, the viva, versions, the heatmap and the authorship log.

server_question <- function(q, input, output, session, S) { u <- UNITS[[q$unit]]; id <- q$id; ids_all <- c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id"))
  crit_txt <- setNames(lapply(c(q$criteria, GENERIC_CRITERIA), `[[`, "text"), ids_all); draft <- reactive(input[[paste0("txt_", id)]] %||% "")
  refs <- reactive(input[[paste0("txt_", u$id, "_refs")]] %||% ""); hist <- reactive(history_for(S$H(), id))
  last <- reactive({ h <- Filter(function(r) r$kind == "feedback", hist()); if (length(h)) h[[length(h)]]$feedback else NULL })
  ch <- reactive(all_checks(q, draft(), refs())) |> debounce(800)
  busy <- function(msg, expr) withProgress(message = msg, value = 0.4, tryCatch(expr, error = function(e) e))
  save_rec <- function(kind, extra = list(), bq = list()) { rec <- c(list(id = new_id(), kind = kind, qid = id, unit = u$id, at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), words = words_of(draft()), draft = draft()), extra); S$H(history_add(rec))
    b <- bq_append(c(list(row_id = rec$id, saved_at = format(Sys.time(), tz = "UTC", usetz = FALSE), unit = u$id, question = id, kind = kind, words = rec$words, draft = rec$draft), bq)); rec }
  err <- function(res) { if (inherits(res, "error")) { showNotification(conditionMessage(res), type = "error", duration = 10); TRUE } else FALSE }

  # ---- left column -----------------------------------------------------------------------------------------------------
  output[[paste0("crit_", id)]] <- renderUI(crit_view(q, last(), ch()$coverage))

  # ---- 1. ideas & plan ---------------------------------------------------------------------------------------------------
  cards <- reactive(S$IDE()[[id]] %||% list()); set_cards <- function(x) { all <- S$IDE(); all[[id]] <- x; S$IDE(all); IDEAS$save(all) }
  output[[paste0("csrc_ui_", id)]] <- renderUI({ s <- S$SRC()[[u$id]] %||% list(); selectInput(paste0("cs_", id), "Linked source", c("(none)" = "", setNames(vapply(s, `[[`, "", "id"), vapply(s, function(x) sprintf("%s (%s)", x$author, x$year), "")))) })
  observeEvent(input[[paste0("cadd_", id)]], { tx <- trimws(input[[paste0("cx_", id)]] %||% ""); if (!nzchar(tx)) { showNotification("Type the idea first.", type = "warning"); return() }
    set_cards(c(cards(), list(card_new(input[[paste0("ct_", id)]], tx, input[[paste0("cc_", id)]], input[[paste0("cs_", id)]] %||% "", input[[paste0("cb_", id)]])))); updateTextAreaInput(session, paste0("cx_", id), value = "") })
  observeEvent(input[[paste0("cact_", id)]], { a <- input[[paste0("cact_", id)]]; cs <- cards()
    if (a$do == "up") cs <- card_move(cs, a$card, -1) else if (a$do == "down") cs <- card_move(cs, a$card, 1) else if (a$do == "del") cs <- Filter(function(c) c$id != a$card, cs); set_cards(cs) })
  output[[paste0("igap_", id)]] <- renderUI({ g <- ideas_gap(q, cards()); if (!length(cards())) return(tags$p(class = "muted", "No cards yet.")); if (!length(g)) return(tags$p(class = "ok-line", "Every criterion has at least one idea card."))
    tags$div(class = "card warn-card", tags$b("Criteria with no idea yet: "), paste(g, collapse = ", "), tags$span(class = "muted", " - think about these before you write.")) })
  output[[paste0("cards_", id)]] <- renderUI({ cs <- cards(); if (!length(cs)) return(NULL); src <- S$SRC()[[u$id]] %||% list(); sn <- setNames(vapply(src, function(x) sprintf("%s (%s)", x$author, x$year), ""), vapply(src, `[[`, "", "id"))
    btn <- function(cid, do, ic) tags$button(type = "button", class = "btn btn-default btn-xs", onclick = sprintf("Shiny.setInputValue('cact_%s', {card:'%s', do:'%s', t:Date.now()}, {priority:'event'})", id, cid, do), icon(ic))
    tags$div(lapply(cs, function(c) tags$div(class = paste("idea", if (c$type == "section") "idea-sec"), style = sprintf("border-left-color:%s", CARD_COL[[c$type]]), tags$div(class = "row-between", tags$span(tags$span(class = "ctype", style = sprintf("background:%s", CARD_COL[[c$type]]), names(CARD_TYPES)[CARD_TYPES == c$type]), " ", if (length(c$criteria)) tags$span(class = "muted", paste(unlist(c$criteria), collapse = " "))),
      tags$span(btn(c$id, "up", "arrow-up"), btn(c$id, "down", "arrow-down"), btn(c$id, "del", "trash"))), tags$div(c$text), if (nzchar(c$source %||% "") && !is.na(sn[c$source])) tags$div(class = "muted small", "Source: ", sn[[c$source]])))) })
  output[[paste0("plan_", id)]] <- renderUI({ ps <- plan_sections(cards(), q$words); if (!length(ps)) return(tags$p(class = "muted", "Add Section cards to build your plan; give them word budgets or let the app split the rest evenly."))
    tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Section"), tags$th("Ideas"), tags$th("Criteria served"), tags$th("Word budget"))), tags$tbody(lapply(ps, function(s) tags$tr(tags$td(tags$b(s$title)), tags$td(length(s$cards)), tags$td(paste(unique(unlist(lapply(s$cards, function(c) unlist(c$criteria)))), collapse = " ")), tags$td(s$budget_used))))) })
  output[[paste0("dlplan_", id)]] <- downloadHandler(filename = function() sprintf("Plan_%s.docx", id), content = function(file) { d <- officer::read_docx(); d <- officer::body_add_par(d, paste(u$short, q$label, "- my plan"), style = "heading 1"); d <- officer::body_add_par(d, q$text, style = "Normal")
    for (s in plan_sections(cards(), q$words)) { d <- officer::body_add_par(d, sprintf("%s (about %s words)", s$title, s$budget_used), style = "heading 2"); for (c in s$cards) d <- officer::body_add_par(d, sprintf("[%s] %s", names(CARD_TYPES)[CARD_TYPES == c$type], c$text), style = "Normal") }; print(d, target = file) })

  # ---- 2. write ------------------------------------------------------------------------------------------------------------
  output[[paste0("wc_", id)]] <- renderUI({ w <- words_of(draft()); pct <- w / q$words; col <- if (pct < 0.8) "#b45309" else if (pct <= 1.1) "#15803d" else "#b91c1c"
    tags$span(class = "wc", style = sprintf("color:%s", col), sprintf("%d / %d words", w, q$words), tags$span(class = "wcbar", tags$span(style = sprintf("width:%d%%;background:%s", min(100, round(100 * pct)), col)))) })
  output[[paste0("saved_", id)]] <- renderUI(if (!is.null(S$saved_at[[id]])) tags$span(class = "muted", paste("Saved on this computer at", S$saved_at[[id]])))
  output[[paste0("live_", id)]] <- renderUI({ c0 <- ch(); f <- check_flags(c0); m <- c0$meter
    tags$div(class = "live", tags$span(class = "muted", "Live: "), if (nrow(m)) tags$span(sprintf("%d paragraph(s): %d analytical, %d mixed, %d descriptive. ", nrow(m), sum(m$label == "analytical"), sum(m$label == "mixed"), sum(m$label == "descriptive"))),
      if (length(f)) tags$span(class = "warn", paste("Look at:", paste(f, collapse = "; "))) else if (c0$words > 0) tags$span(class = "ok-line", "No flags from the automatic checks.")) })
  observeEvent(input[[paste0("ver_", id)]], { save_rec("version", list(ideas = cards())); showNotification("Version saved.", type = "message") })

  # ---- 3. checks ----------------------------------------------------------------------------------------------------------
  output[[paste0("checks_", id)]] <- renderUI({ c0 <- ch(); if (c0$words < 20) return(tags$div(class = "card", tags$p(class = "muted", "Write at least 20 words to see the checks."))); cov <- c0$coverage; m <- c0$meter; e <- c0$evidence; i <- c0$instr; r <- c0$read; rq <- c0$req
    ok <- function(b, t) tags$li(st_badge(if (b) "met" else "not_met", if (b) "OK" else "Check"), t)
    tagList(
      tags$div(class = "card", tags$h5("Elements this question requires"), if (nrow(rq)) tags$ul(class = "crit", lapply(seq_len(nrow(rq)), function(k) ok(rq$ok[k], sprintf("%s: %s%s", rq$element[k], if (rq$needed[k] > 0) sprintf("%d found, %d needed", rq$found[k], rq$needed[k]) else rq$detail[k], "")))) else tags$p(class = "muted", "No fixed elements for this question.")),
      tags$div(class = "card", tags$h5("Rough coverage of each criterion"), tags$p(class = "muted", "Share of each criterion's key words that appear in your draft. A low share can mean the point is missing, or that you use other words: check it."),
        tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Criterion"), tags$th("Key words found"), tags$th("Not found"))), tags$tbody(lapply(seq_len(nrow(cov)), function(k) tags$tr(tags$td(tags$b(cov$id[k])), tags$td(tags$div(class = "covbar", tags$div(style = sprintf("width:%d%%", round(100 * cov$share[k])))), sprintf("%d of %d", cov$found[k], cov$keywords[k])), tags$td(class = "muted", cov$missing[k])))))),
      tags$div(class = "card", tags$h5("Analysis meter, paragraph by paragraph"), tags$p(class = "muted", "Counts reasoning words (because, therefore, however, this suggests...) against describing words. Level 5 needs analysis and evaluation, not only description."),
        if (nrow(m)) tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Paragraph"), tags$th("Words"), tags$th("Reasoning"), tags$th("Describing"), tags$th("Reads as"))), tags$tbody(lapply(seq_len(nrow(m)), function(k) tags$tr(tags$td(m$paragraph[k]), tags$td(m$words[k]), tags$td(m$analytic[k]), tags$td(m$descriptive[k]), tags$td(st_badge(c(analytical = "met", mixed = "partly", descriptive = "not_met")[[m$label[k]]], m$label[k]))))))),
      tags$div(class = "card", tags$h5("Evidence and citations"), if (nrow(e$table)) tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Paragraph"), tags$th("Dates"), tags$th("Figures"), tags$th("Citations"), tags$th("Flag"))), tags$tbody(lapply(seq_len(nrow(e$table)), function(k) tags$tr(tags$td(e$table$paragraph[k]), tags$td(e$table$dates[k]), tags$td(e$table$figures[k]), tags$td(e$table$citations[k]), tags$td(class = "warn", e$table$flag[k]))))),
        tags$ul(class = "crit", ok(!length(e$not_in_refs), if (length(e$not_in_refs)) paste("Cited but not in your reference list:", paste(e$not_in_refs, collapse = ", ")) else sprintf("Every citation (%d) has a matching name in the reference list", length(e$citations))))),
      tags$div(class = "card", tags$h5("Answer-sheet instructions"), tags$ul(class = "crit", ok(!length(i$long_quotes), if (length(i$long_quotes)) sprintf("%d quotation(s) over 30 words", length(i$long_quotes)) else "No long quotations"), ok(i$quoted_share < 0.1, sprintf("Quoted words: %d%% of the answer", round(100 * i$quoted_share))),
        ok(!length(i$unlabelled), if (length(i$figures)) sprintf("%d figure(s) mentioned; %s", length(i$figures), if (length(i$unlabelled)) paste("no source line found for", paste(i$unlabelled, collapse = ", ")) else "each has a source line") else "No figures mentioned (charts help in most questions)"),
        ok(c0$words >= 0.8 * q$words && c0$words <= 1.1 * q$words, sprintf("Words: %d against about %d (the Word Count goes at the start of each task in the export)", c0$words, q$words)))),
      if (!is.null(r)) tags$div(class = "card", tags$h5("Readability"), tags$ul(class = "crit", ok(r$avg <= 25, sprintf("Average sentence: %s words", r$avg)), ok(!length(r$long), sprintf("%d sentence(s) over 35 words", length(r$long))), ok(!length(r$long_par), sprintf("%d paragraph(s) over 200 words", length(r$long_par))), ok(r$passive_share <= 30, sprintf("Passive voice in %d%% of sentences", r$passive_share)),
        ok(!length(r$repeated), if (length(r$repeated)) paste("Often repeated:", paste(sprintf("%s (%d)", names(r$repeated), r$repeated), collapse = ", ")) else "No heavy repetition")),
        if (length(r$long)) tags$details(tags$summary("Show the long sentences"), tags$ol(lapply(r$long, function(s) tags$li(class = "quote", s)))))) })

  # ---- 4. feedback, four modes ------------------------------------------------------------------------------------------
  output[[paste0("self_", id)]] <- renderUI(tags$div(class = "selfgrid", lapply(ids_all, function(cid) tags$div(class = "selfrow", tags$span(title = crit_txt[[cid]], tags$b(cid)), radioButtons(paste0("sa_", id, "_", cid), NULL, c("Met" = "met", "Partly" = "partly", "Not yet" = "not_met", "Skip" = ""), selected = "", inline = TRUE)))))
  self_now <- function() { s <- lapply(ids_all, function(cid) input[[paste0("sa_", id, "_", cid)]] %||% ""); names(s) <- ids_all; Filter(nzchar, s) }
  observeEvent(input[[paste0("fb_", id)]], { res <- busy("Claude is reading your draft against the criteria...", fb_run(q, u, draft(), refs(), S$key(), input$model)); if (err(res)) return()
    sf <- self_now(); save_rec("feedback", list(feedback = res, self = sf), list(readiness = res$readiness, criteria_met = res$counts$met, criteria_total = res$counts$total, feedback_json = as.character(jsonlite::toJSON(list(feedback = res, self = sf), auto_unbox = TRUE, null = "null")), model = res$model %||% ""))
    S$DRL(drills_from_history(S$H(), S$DRL())); DRILLS$save(S$DRL()); S$mode[[id]] <- NULL; showNotification("Feedback saved.", type = "message") })
  output[[paste0("fbout_", id)]] <- renderUI({ h <- Filter(function(r) r$kind == "feedback", hist()); if (!length(h)) return(NULL); l <- h[[length(h)]]; fb_view(l$feedback, "Latest criteria feedback", crit_txt, if (length(l$self)) l$self else NULL) })
  output[[paste0("calib_", id)]] <- renderUI({ h <- Filter(function(r) r$kind == "feedback" && length(r$self), hist()); if (!length(h)) return(NULL)
    a <- unlist(lapply(h, function(r) { st <- setNames(vapply(r$feedback$criteria, `[[`, "", "status"), vapply(r$feedback$criteria, `[[`, "", "id")); s <- unlist(r$self); s <- s[names(s) %in% names(st)]; s == st[names(s)] }))
    tags$span(class = "muted", sprintf("Your self-assessment matched the feedback on %d%% of criteria (%d rounds).", round(100 * mean(a)), length(h))) })
  observeEvent(input[[paste0("para_", id)]], { if (words_of(draft()) < 40) { showNotification("Write at least 40 words first.", type = "warning"); return() }
    res <- busy("Reviewing each paragraph...", { j <- mode_call(para_prompt(q, u, draft()), S$key(), input$model); j$paragraphs <- guard_fields(j$paragraphs %||% list(), draft()); j }); if (err(res)) return()
    save_rec("paragraphs", list(result = res), list(feedback_json = as.character(jsonlite::toJSON(res, auto_unbox = TRUE, null = "null")), model = input$model)); S$mode[[id]] <- list(kind = "paragraphs", res = res) })
  observeEvent(input[[paste0("devil_", id)]], { if (words_of(draft()) < 40) { showNotification("Write at least 40 words first.", type = "warning"); return() }
    res <- busy("Raising a marker's objections...", { j <- mode_call(devil_prompt(q, u, draft()), S$key(), input$model); j$objections <- guard_fields(j$objections %||% list(), draft()); j }); if (err(res)) return()
    save_rec("devil", list(result = res), list(feedback_json = as.character(jsonlite::toJSON(res, auto_unbox = TRUE, null = "null")), model = input$model)); S$mode[[id]] <- list(kind = "devil", res = res) })
  observeEvent(input[[paste0("second_", id)]], { m2 <- setdiff(unname(CLAUDE_MODELS), input$model)[1]
    res <- busy("Asking two models...", second_opinion(q, u, draft(), refs(), S$key(), c(input$model, m2))); if (err(res)) return()
    save_rec("second", list(result = list(table = res$table, agreement = res$agreement, models = names(res$runs))), list(feedback_json = as.character(jsonlite::toJSON(res$table, auto_unbox = TRUE)), model = paste(names(res$runs), collapse = " + "))); S$mode[[id]] <- list(kind = "second", res = res) })
  output[[paste0("modeout_", id)]] <- renderUI({ m <- S$mode[[id]]; if (is.null(m)) return(NULL); r <- m$res
    if (m$kind == "paragraphs") return(tags$div(class = "card fb-card", tags$h5("Paragraph by paragraph"), tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("P"), tags$th("Serves"), tags$th("Reads as"), tags$th("Weakest sentence"), tags$th("Why, and a question"))),
      tags$tbody(lapply(r$paragraphs, function(p) tags$tr(tags$td(p$n), tags$td(paste(unlist(p$serves), collapse = " ")), tags$td(p$kind %||% ""), tags$td(class = "quote", p$weakest %||% ""), tags$td(p$why %||% "", tags$div(tags$i(p$question %||% ""))))))),
      if (length(r$unserved)) tags$p(class = "warn", "No paragraph serves: ", paste(unlist(r$unserved), collapse = ", "))))
    if (m$kind == "devil") return(tags$div(class = "card fb-card", tags$h5("A sceptical marker would ask"), tags$ol(lapply(r$objections, function(o) tags$li(tags$span(class = "ctype", style = "background:#b45309", o$type %||% ""), " ", o$question %||% "", if (nzchar(o$where %||% "")) tags$div(class = "quote", paste0("\"", o$where, "\""))))), tags$p(class = "muted", "Answer each one in your draft or your plan, in your own words.")))
    if (m$kind == "second") { t <- r$table; return(tags$div(class = "card fb-card", tags$h5(sprintf("Second opinion: the two models agree on %d%% of criteria", round(100 * r$agreement))), tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Criterion"), tags$th(names(r$runs)[1]), tags$th(names(r$runs)[2]), tags$th(""))),
      tags$tbody(lapply(seq_len(nrow(t)), function(k) tags$tr(tags$td(tags$b(t$id[k])), tags$td(st_badge(t$a[k])), tags$td(st_badge(t$b[k])), tags$td(if (!t$agree[k]) tags$span(class = "warn", "they disagree: look closely") else ""))))), tags$p(class = "muted", "Where they disagree, the criterion is borderline: strengthen it until both say Met."))) } })

  # ---- 5. viva -------------------------------------------------------------------------------------------------------------
  viva_cur <- reactive({ v <- Filter(function(x) identical(x$qid, id), S$VIV()); if (length(v)) v[[length(v)]] else NULL })
  observeEvent(input[[paste0("vq_", id)]], { if (words_of(draft()) < 40) { showNotification("Write at least 40 words first.", type = "warning"); return() }
    res <- busy("Preparing the viva questions...", { j <- mode_call(viva_q_prompt(q, u, draft()), S$key(), input$model); guard_fields(j$questions %||% list(), draft()) }); if (err(res)) return()
    v <- S$VIV(); v[[length(v) + 1]] <- list(id = new_id("VV"), qid = id, at = format(Sys.time(), "%Y-%m-%d %H:%M"), questions = res); S$VIV(v); VIVA$save(v) })
  output[[paste0("viva_", id)]] <- renderUI({ v <- viva_cur(); if (is.null(v)) return(tags$p(class = "muted", "No viva yet."))
    tagList(tags$p(class = "muted", paste("Viva of", v$at)), lapply(seq_along(v$questions), function(k) { qq <- v$questions[[k]]; g <- if (!is.null(v$grade)) v$grade$answers[[k]] else NULL
      tags$div(class = "viva-q", tags$b(sprintf("Q%d. ", k)), qq$question, tags$span(class = "muted", paste0(" (", qq$concept %||% "", ")")), textAreaInput(paste0("va_", id, "_", k), NULL, value = v$answers[[k]] %||% "", width = "100%", height = "70px", placeholder = "Your answer from memory"),
        if (!is.null(g)) tags$div(st_badge(c(secure = "met", partial = "partly", insecure = "not_met")[[g$level %||% "insecure"]], g$level), " ", g$feedback, if (nzchar(g$revisit %||% "")) tags$span(class = "muted", paste(" Revisit:", g$revisit)))) }),
      actionButton(paste0("vg_", id), "Check my answers", icon = icon("check"), class = "btn-primary"), if (!is.null(v$grade)) tags$p(tags$b(sprintf("%d%% secure. ", round(100 * v$grade$secure_share))), v$grade$summary %||% "")) })
  observeEvent(input[[paste0("vg_", id)]], { v <- viva_cur(); if (is.null(v)) return(); ans <- lapply(seq_along(v$questions), function(k) input[[paste0("va_", id, "_", k)]] %||% "")
    if (sum(vapply(ans, words_of, 0)) < 15) { showNotification("Answer the questions first.", type = "warning"); return() }
    qa <- lapply(seq_along(v$questions), function(k) list(question = v$questions[[k]]$question, answer = ans[[k]])); all_ans <- paste(unlist(ans), collapse = "\n")
    res <- busy("Checking your understanding...", { j <- mode_call(viva_g_prompt(q, u, qa), S$key(), input$model); j$answers <- guard_fields(j$answers %||% list(), all_ans); j$summary <- guard_fields(list(list(summary = j$summary %||% "")), all_ans)[[1]]$summary
      j$secure_share <- mean(vapply(j$answers, function(a) identical(a$level, "secure"), TRUE)); j }); if (err(res)) return()
    vv <- S$VIV(); k <- which(vapply(vv, `[[`, "", "id") == v$id); vv[[k]]$answers <- ans; vv[[k]]$grade <- res; S$VIV(vv); VIVA$save(vv)
    save_rec("viva", list(result = list(qa = qa, grade = res)), list(feedback_json = as.character(jsonlite::toJSON(list(qa = qa, grade = res), auto_unbox = TRUE, null = "null")), model = input$model, readiness = sprintf("%d%% secure", round(100 * res$secure_share)))) })

  # ---- 6. versions, heatmap, authorship -------------------------------------------------------------------------------------
  vers <- reactive(Filter(function(r) r$kind %in% c("version", "feedback") && nzchar(r$draft %||% ""), hist()))
  output[[paste0("vsel_", id)]] <- renderUI({ v <- vers(); if (length(v) < 1) return(tags$p(class = "muted", "Save a version or ask for feedback to keep versions.")); ch0 <- setNames(c(vapply(v, `[[`, "", "id"), "now"), c(sprintf("%s (%s, %d words)", vapply(v, `[[`, "", "at"), vapply(v, `[[`, "", "kind"), vapply(v, function(r) as.integer(r$words), 0L)), "The draft now"))
    fluidRow(column(6, selectInput(paste0("va1_", id), "Earlier", ch0, selected = ch0[max(1, length(ch0) - 1)])), column(6, selectInput(paste0("va2_", id), "Later", ch0, selected = "now"))) })
  output[[paste0("vdiff_", id)]] <- renderUI({ a <- input[[paste0("va1_", id)]]; b <- input[[paste0("va2_", id)]]; req(a, b); get <- function(k) if (k == "now") list(draft = draft(), feedback = NULL) else Filter(function(r) r$id == k, vers())[[1]]
    A <- get(a); B <- get(b); d <- sentence_diff(A$draft, B$draft)
    mv <- NULL; fa <- A$feedback; fb <- B$feedback; if (!is.null(fa) && !is.null(fb)) { sa <- setNames(vapply(fa$criteria, `[[`, "", "status"), vapply(fa$criteria, `[[`, "", "id")); sb <- setNames(vapply(fb$criteria, `[[`, "", "status"), vapply(fb$criteria, `[[`, "", "id"))
      ch1 <- intersect(names(sa), names(sb)); mvd <- ch1[sa[ch1] != sb[ch1]]; mv <- tags$p(tags$b("Criteria moved: "), if (length(mvd)) paste(sprintf("%s %s to %s", mvd, STATUS_TXT[sa[mvd]], STATUS_TXT[sb[mvd]]), collapse = "; ") else "none") }
    tagList(tags$p(sprintf("%d sentence(s) added, %d removed, %d kept. Words %d to %d.", sum(d$kind == "added"), sum(d$kind == "removed"), sum(d$kind == "kept"), words_of(A$draft), words_of(B$draft))), mv,
      tags$div(class = "diff", lapply(seq_len(nrow(d)), function(k) tags$span(class = paste0("d-", d$kind[k]), d$text[k], " ")))) })
  output[[paste0("heat_", id)]] <- renderPlot({ h <- Filter(function(r) r$kind == "feedback", hist()); par(mar = c(4, 4, 2.5, 1))
    if (!length(h)) { plot.new(); text(0.5, 0.5, "No feedback rounds yet", col = "grey40"); return() }
    M <- sapply(h, function(r) { st <- setNames(vapply(r$feedback$criteria, `[[`, "", "status"), vapply(r$feedback$criteria, `[[`, "", "id")); vapply(ids_all, function(i) c(not_met = 1, partly = 2, met = 3)[[st[i] %||% "not_met"]], 0) }); M <- matrix(M, nrow = length(ids_all))
    image(seq_len(ncol(M)), seq_len(nrow(M)), t(M), col = c("#fca5a5", "#fcd34d", "#86efac"), zlim = c(1, 3), axes = FALSE, xlab = "Feedback round", ylab = ""); axis(1, seq_len(ncol(M))); axis(2, seq_len(nrow(M)), ids_all, las = 1, cex.axis = .85); box()
    legend("top", c("Not yet", "Partly", "Met"), fill = c("#fca5a5", "#fcd34d", "#86efac"), bty = "n", cex = .85, horiz = TRUE, inset = c(0, -0.13), xpd = TRUE) })
  output[[paste0("auth_", id)]] <- renderUI({ a <- S$AUT()[[id]] %||% list(); if (!length(a)) return(tags$p(class = "muted", "Nothing recorded yet: it records while you work in the answer box."))
    tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Day"), tags$th("Minutes in the box"), tags$th("Characters typed"), tags$th("Characters pasted"), tags$th("Pastes"))), tags$tbody(lapply(names(a), function(k) tags$tr(tags$td(k), tags$td(round(a[[k]]$focus_ms / 60000, 1)), tags$td(a[[k]]$typed), tags$td(a[[k]]$pasted), tags$td(a[[k]]$pastes))))) })
  output[[paste0("hist_", id)]] <- renderUI({ h <- rev(hist()); if (!length(h)) return(NULL)
    lab <- function(r) switch(r$kind, feedback = sprintf("%s, %d of %d met", READY_TXT[[r$feedback$readiness]], r$feedback$counts$met %||% 0, r$feedback$counts$total %||% 0), viva = sprintf("%d%% secure", round(100 * (r$result$grade$secure_share %||% 0))), second = sprintf("models agree on %d%%", round(100 * (r$result$agreement %||% 0))), "")
    tags$div(class = "card", tags$h5(sprintf("History (%d)", length(h))), tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("When"), tags$th("What"), tags$th("Words"), tags$th("Result"))), tags$tbody(lapply(h, function(r) tags$tr(tags$td(r$at), tags$td(r$kind), tags$td(r$words), tags$td(lab(r))))))) })
}

sentence_diff <- function(a, b) { sa <- sentences(a); sb <- sentences(b); out <- list()
  for (s in sb) out[[length(out) + 1]] <- data.frame(text = s, kind = if (s %in% sa) "kept" else "added", stringsAsFactors = FALSE)
  rem <- setdiff(sa, sb); if (length(rem)) out <- c(out, lapply(rem, function(s) data.frame(text = s, kind = "removed", stringsAsFactors = FALSE)))
  if (length(out)) do.call(rbind, out) else data.frame(text = character(0), kind = character(0)) }
