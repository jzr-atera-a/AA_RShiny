# modules/server_task.R - one whole task: keeps its answer boxes in step with the question tabs, sends the whole task
# to Claude, shows the feedback, saves versions (text + feedback) to the unit's .txt file, loads earlier versions and
# compares any two.

server_task <- function(tk, u, input, output, session, S) { tid <- tk$id; ids <- vapply(tk$parts, `[[`, "", "id"); rid <- paste0(u$id, "_refs")
  texts_now <- function() lapply(setNames(ids, ids), function(i) input[[paste0("ttxt_", i)]] %||% input[[paste0("txt_", i)]] %||% "")
  refs_now <- function() input[[paste0("txt_", rid)]] %||% ""
  vers <- reactive({ S$txt_tick(); task_versions(u, tid) })
  shown <- reactiveVal(NULL)   # list(res, origin)

  # ---- keep both copies of each answer box in step (each push goes only to the box that is not on screen) ----
  for (i in ids) local({ qid <- i
    tq <- debounce(reactive(input[[paste0("ttxt_", qid)]]), 600); qq <- debounce(reactive(input[[paste0("txt_", qid)]]), 600)
    observeEvent(input[[paste0("ttxt_", qid)]], { v <- input[[paste0("ttxt_", qid)]]; if (!identical(v, S$pushed$t[[qid]])) S$last_src[[qid]] <- "t" }, ignoreInit = TRUE)
    observeEvent(tq(), { v <- tq() %||% ""; if (identical(v, S$pushed$t[[qid]])) return(); if (!identical(v, input[[paste0("txt_", qid)]] %||% "")) { S$pushed$q[[qid]] <- v; updateTextAreaInput(session, paste0("txt_", qid), value = v) } }, ignoreInit = TRUE)
    observeEvent(qq(), { v <- qq() %||% ""; if (identical(v, S$pushed$q[[qid]])) return(); if (!identical(v, input[[paste0("ttxt_", qid)]] %||% "")) { S$pushed$t[[qid]] <- v; updateTextAreaInput(session, paste0("ttxt_", qid), value = v) } }, ignoreInit = TRUE)
    output[[paste0("twc_", qid)]] <- renderUI({ q <- find_question(qid); w <- words_of(input[[paste0("ttxt_", qid)]] %||% ""); r <- w / q$words
      tags$span(class = paste("wc", if (r > 1.1) "over" else if (r >= 0.9) "ok" else ""), sprintf("%d / %d words", w, q$words)) }) })
  set_both <- function(qid, v) { S$pushed$t[[qid]] <- v; S$pushed$q[[qid]] <- v; updateTextAreaInput(session, paste0("ttxt_", qid), value = v); updateTextAreaInput(session, paste0("txt_", qid), value = v) }

  # ---- state: loaded version, unsaved changes, unsaved feedback ----
  base <- reactive({ v <- vers(); lv <- S$loaded[[tid]]; if (!is.null(lv)) { m <- Filter(function(x) identical(x$version, lv), v); if (length(m)) return(m[[1]]) }; if (length(v)) v[[length(v)]] else NULL })
  changed <- reactive({ b <- base(); tx <- texts_now(); if (is.null(b)) any(vapply(tx, function(x) nzchar(trimws(x)), TRUE)) else !same_texts(tx, b$parts, ids) })
  output[[paste0("tstate_", tid)]] <- renderUI({ b <- base(); p <- S$tpending[[tid]]
    tags$div(class = "tstate", if (!is.null(S$loaded[[tid]])) tags$span(class = "spill info", icon("folder-open"), sprintf(" Working on v%d", S$loaded[[tid]])) else if (!is.null(b)) tags$span(class = "spill info", sprintf("Latest saved: v%d", b$version)) else tags$span(class = "spill", "No version saved yet"),
      if (changed()) tags$span(class = "spill warn", icon("pen"), " Unsaved changes") else if (!is.null(b)) tags$span(class = "spill ok", icon("check"), " Saved"),
      if (!is.null(p)) tags$span(class = "spill warn", icon("comment-dots"), " Feedback not saved yet")) })
  output[[paste0("twords_", tid)]] <- renderUI({ tx <- texts_now(); tw <- sum(vapply(tx, words_of, 0))
    tags$div(class = "twords", lapply(tk$parts, function(q) { w <- words_of(tx[[q$id]]); pc <- min(100, round(100 * w / q$words))
      tags$div(class = "twbar", tags$span(class = "small", sprintf("%s: %d / %d", q$label, w, q$words)), tags$div(class = "sbar dark", tags$div(style = sprintf("width:%d%%;%s", pc, if (w > 1.1 * q$words) "background:#b45309" else "")))) }),
      tags$div(class = "twbar total", tags$span(class = "small", tags$b(sprintf("Task: %d / %d words", tw, tk$words))), tags$div(class = "sbar dark", tags$div(style = sprintf("width:%d%%", min(100, round(100 * tw / tk$words))))))) })

  # ---- send the whole task ----
  observeEvent(input[[paste0("tsend_", tid)]], { tx <- texts_now(); for (i in ids) if (!identical(tx[[i]], input[[paste0("txt_", i)]] %||% "")) set_both(i, tx[[i]])
    res <- withProgress(message = sprintf("Claude is reading %s (%d part(s)) against the criteria...", tk$task, length(ids)), value = 0.3, tryCatch(task_run(tk, u, tx, refs_now(), S$key(), input$model), error = function(e) e))
    if (inherits(res, "error")) { showNotification(conditionMessage(res), type = "error", duration = 15); return() }
    S$tpending[[tid]] <- res; shown(list(res = res, origin = sprintf("New feedback, %s. Not saved yet: press Save version + feedback.", substr(res$at, 12, 16))))
    for (p in res$parts) { q <- find_question(p$qid); rec <- list(id = new_id(), kind = "feedback", mode = "task", qid = p$qid, unit = u$id, at = res$at, words = p$words, draft = tx[[p$qid]], feedback = p); S$H(history_add(rec)) }
    S$H(history_add(list(id = new_id(), kind = "task_feedback", qid = tid, unit = u$id, at = res$at, words = res$words, feedback = res[setdiff(names(res), "texts")])))
    bq_append(list(row_id = new_id(), saved_at = format(Sys.time(), tz = "UTC", usetz = FALSE), unit = u$id, question = tid, kind = "task_feedback", words = res$words, readiness = res$readiness, criteria_met = res$counts$met, criteria_total = res$counts$total,
      draft = paste(vapply(ids, function(i) paste0("[", i, "]\n", tx[[i]]), ""), collapse = "\n\n"), feedback_json = as.character(jsonlite::toJSON(res[setdiff(names(res), "texts")], auto_unbox = TRUE, null = "null")), model = res$model %||% ""))
    S$usage_tick(S$usage_tick() + 1)
    showNotification(sprintf("Feedback ready: %d of %d criteria met. %s%s", res$counts$met, res$counts$total, fmt_cost(as.numeric(res$cost %||% NA)), if (isTRUE(res$retries > 0)) sprintf(" (Claude was busy: %d retry)", res$retries) else ""), type = "message", duration = 8) })

  # ---- save version (+ feedback) ----
  do_save <- function(note = input[[paste0("tnote_", tid)]] %||% "", quiet = FALSE) { tx <- texts_now(); p <- S$tpending[[tid]]; based <- S$loaded[[tid]] %||% NA; saved <- character(0)
    if (!is.null(p) && !same_texts(tx, p$texts, ids)) {   # the text changed after the feedback: keep the exact pair, then the new text
      v1 <- txt_append(u, make_version(u, tk, p$texts, refs_now(), p, based, paste(c("Text that received this feedback", if (nzchar(note)) note), collapse = ": "))); saved <- c(saved, sprintf("v%d (with feedback)", v1$version))
      v2 <- txt_append(u, make_version(u, tk, tx, refs_now(), NULL, v1$version, note)); saved <- c(saved, sprintf("v%d (your newer text)", v2$version)); last <- v2
    } else { last <- txt_append(u, make_version(u, tk, tx, refs_now(), p, based, note)); saved <- sprintf("v%d%s", last$version, if (!is.null(p)) " with its feedback" else " (no feedback yet)") }
    bq_append(list(row_id = new_id(), saved_at = format(Sys.time(), tz = "UTC", usetz = FALSE), unit = u$id, question = tid, kind = "task_version", words = last$words, readiness = if (is.null(p)) NA else p$readiness,
      criteria_met = if (is.null(p)) NA else p$counts$met, criteria_total = if (is.null(p)) NA else p$counts$total, draft = paste(vapply(ids, function(i) paste0("[", i, "]\n", tx[[i]]), ""), collapse = "\n\n"),
      feedback_json = as.character(jsonlite::toJSON(list(version = last$version, note = note, feedback = if (is.null(p)) NULL else p[setdiff(names(p), "texts")]), auto_unbox = TRUE, null = "null")), model = p$model %||% ""))
    S$tpending[[tid]] <- NULL; S$loaded[[tid]] <- last$version; S$txt_tick(S$txt_tick() + 1); if (!quiet) { updateTextInput(session, paste0("tnote_", tid), value = ""); showNotification(paste("Saved to", basename(unit_txt_file(u)), ":", paste(saved, collapse = " and ")), type = "message", duration = 8) }
    if (!is.null(shown()) && !is.null(p)) shown(list(res = p, origin = sprintf("Feedback saved with v%d.", if (length(saved) == 2) last$version - 1L else last$version))); last }
  observeEvent(input[[paste0("tsave_", tid)]], { if (!changed() && is.null(S$tpending[[tid]])) { showNotification("Nothing new to save: this text is already saved and has no new feedback.", type = "warning"); return() }; do_save() })
  S$savers[[tid]] <- function() if (!is.null(isolate(S$tpending[[tid]]))) isolate(do_save("Saved automatically when the app closed", quiet = TRUE))

  # ---- versions list, load ----
  output[[paste0("tfile_", tid)]] <- renderUI({ S$txt_tick(); tags$code(unit_txt_file(u)) })
  output[[paste0("tdl_", tid)]] <- downloadHandler(filename = function() basename(unit_txt_file(u)), content = function(file) { f <- unit_txt_file(u); if (file.exists(f)) file.copy(f, file, overwrite = TRUE) else writeLines(txt_header(u), file) })
  output[[paste0("tvers_", tid)]] <- renderUI({ v <- vers(); if (!length(v)) return(tags$p(class = "muted", "No versions saved yet. They will be listed here, newest first."))
    btn <- function(n, do, lab, ic, cls = "btn-default") tags$button(type = "button", class = paste("btn btn-xs", cls), onclick = sprintf("Shiny.setInputValue('tact_%s', {v:%d, do:'%s', t:Date.now()}, {priority:'event'})", tid, n, do), icon(ic), lab)
    tags$table(class = "fb-table vtable", tags$thead(tags$tr(tags$th("Version"), tags$th("Saved"), tags$th("Words"), tags$th("Feedback"), tags$th("Criteria met"), tags$th("Cost"), tags$th("Note"), tags$th(""))),
      tags$tbody(lapply(rev(v), function(x) tags$tr(class = if (identical(S$loaded[[tid]], x$version)) "vcur" else NULL, tags$td(tags$b(sprintf("v%d", x$version)), if (!is.na(x$based_on)) tags$div(class = "muted small", sprintf("from v%d", x$based_on))), tags$td(x$saved), tags$td(x$words),
        tags$td(if (!is.null(x$feedback)) { r <- fix_ready(x$feedback$readiness); tags$span(class = "ready small-ready", style = sprintf("background:%s", READY_COL[[r]]), READY_TXT[[r]]) } else tags$span(class = "muted", "none")), tags$td(x$criteria), tags$td(class = "small", x$cost_txt), tags$td(class = "small", x$note),
        tags$td(class = "nowrap", btn(x$version, "load", " Load", "folder-open", "btn-primary"), " ", if (!is.null(x$feedback)) btn(x$version, "show", " Feedback", "eye")))))) })
  load_version <- function(n, refs_too = FALSE) { x <- Filter(function(v) identical(v$version, n), vers()); if (!length(x)) return(); x <- x[[1]]
    for (i in ids) set_both(i, x$parts[[i]] %||% ""); if (refs_too) updateTextAreaInput(session, paste0("txt_", rid), value = x$refs)
    S$loaded[[tid]] <- n; S$tpending[[tid]] <- NULL; shown(if (!is.null(x$feedback)) list(res = x$feedback, origin = sprintf("Feedback saved with v%d (%s). Improve the text, then send it again.", n, x$saved)) else NULL)
    showNotification(sprintf("Loaded v%d into the answer boxes. Edit it, then send it again for new feedback.", n), type = "message", duration = 6) }
  observeEvent(input[[paste0("tact_", tid)]], { a <- input[[paste0("tact_", tid)]]; n <- as.integer(a$v)
    if (a$do == "show") { x <- Filter(function(v) identical(v$version, n), vers()); if (length(x)) shown(list(res = x[[1]]$feedback, origin = sprintf("Feedback saved with v%d (%s). Your answer boxes were not changed.", n, x[[1]]$saved))); return() }
    if (changed() || !is.null(S$tpending[[tid]])) showModal(modalDialog(title = sprintf("Load v%d?", n), tags$p("Your current text", if (!is.null(S$tpending[[tid]])) " and its new feedback", " are not saved as a version yet."),
        checkboxInput(paste0("tlref_", tid), "Also restore the references saved with that version", FALSE),
        footer = tagList(actionButton(paste0("tlsave_", tid), "Save mine first, then load", class = "btn-success"), actionButton(paste0("tlgo_", tid), "Load without saving", class = "btn-warning"), modalButton("Cancel")), easyClose = TRUE))
    else showModal(modalDialog(title = sprintf("Load v%d?", n), tags$p("The answer boxes of this task will show that version."), checkboxInput(paste0("tlref_", tid), "Also restore the references saved with that version", FALSE),
        footer = tagList(actionButton(paste0("tlgo_", tid), "Load", class = "btn-primary"), modalButton("Cancel")), easyClose = TRUE))
    S$load_want[[tid]] <- n })
  observeEvent(input[[paste0("tlsave_", tid)]], { removeModal(); do_save(); load_version(S$load_want[[tid]], isTRUE(input[[paste0("tlref_", tid)]])) })
  observeEvent(input[[paste0("tlgo_", tid)]], { removeModal(); load_version(S$load_want[[tid]], isTRUE(input[[paste0("tlref_", tid)]])) })

  output[[paste0("tfb_", tid)]] <- renderUI({ s <- shown(); if (is.null(s)) { p <- S$tpending[[tid]]; if (!is.null(p)) s <- list(res = p, origin = "New feedback, not saved yet.") else {
      l <- Filter(function(v) !is.null(v$feedback), vers()); if (length(l)) s <- list(res = l[[length(l)]]$feedback, origin = sprintf("Latest saved feedback: v%d (%s).", l[[length(l)]]$version, l[[length(l)]]$saved)) } }
    task_fb_view(s$res, tk, s$origin) })

  # ---- compare two versions ----
  output[[paste0("tcmpsel_", tid)]] <- renderUI({ v <- vers(); if (length(v) < 2) return(tags$p(class = "muted", "Save at least two versions to compare them."))
    ch <- setNames(vapply(v, function(x) x$version, 0L), vapply(v, function(x) sprintf("v%d  (%s, %d words%s)", x$version, x$saved, x$words, if (!is.null(x$feedback)) paste(",", x$criteria, "met") else ""), ""))
    fluidRow(column(5, selectInput(paste0("tca_", tid), "Older", rev(ch), selected = ch[[length(ch) - 1]], selectize = FALSE)), column(5, selectInput(paste0("tcb_", tid), "Newer", rev(ch), selected = ch[[length(ch)]], selectize = FALSE)), column(2, tags$br(), actionButton(paste0("tcgo_", tid), "Compare", icon = icon("code-compare")))) })
  cmp <- eventReactive(input[[paste0("tcgo_", tid)]], { v <- vers(); g <- function(n) { x <- Filter(function(z) identical(z$version, as.integer(n)), v); if (length(x)) x[[1]] else NULL }; list(a = g(input[[paste0("tca_", tid)]]), b = g(input[[paste0("tcb_", tid)]])) })
  output[[paste0("tcmp_", tid)]] <- renderUI({ c0 <- cmp(); a <- c0$a; b <- c0$b; if (is.null(a) || is.null(b)) return(NULL)
    st <- function(x, qid, cid) { if (is.null(x$feedback)) return("none"); p <- Filter(function(p) identical(p$qid, qid), x$feedback$parts %||% list()); if (!length(p)) return("none"); c <- Filter(function(c) identical(c$id, cid), p[[1]]$criteria); if (length(c)) c[[1]]$status else "none" }
    tagList(tags$p(class = "muted", sprintf("v%d (%d words) to v%d (%d words): %+d words.", a$version, a$words, b$version, b$words, b$words - a$words)),
      lapply(tk$parts, function(q) { d <- sentence_diff(a$parts[[q$id]] %||% "", b$parts[[q$id]] %||% ""); cids <- c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id"))
        moved <- if (is.null(a$feedback) || is.null(b$feedback)) list() else Filter(Negate(is.null), lapply(cids, function(cid) { s1 <- st(a, q$id, cid); s2 <- st(b, q$id, cid); if (s1 != s2) tags$li(tags$b(cid), " ", st_badge(s1), icon("arrow-right"), " ", st_badge(s2)) }))
        tags$details(open = NA, class = "cmp-part", tags$summary(tags$b(q$label), sprintf("  %d added, %d removed sentence(s)", sum(d$kind == "added"), sum(d$kind == "removed"))),
          if (length(moved)) tags$div(tags$h6("Criteria that moved"), tags$ul(class = "crit plain", moved)) else tags$p(class = "muted small", if (is.null(a$feedback) || is.null(b$feedback)) "Both versions need feedback to compare the criteria." else "No criterion changed status."),
          tags$div(class = "diff", lapply(seq_len(nrow(d)), function(k) tags$span(class = paste0("d-", d$kind[k]), d$text[k], " ")))) })) })
}
