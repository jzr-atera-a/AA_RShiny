# Parse & Preview before every BigQuery upload (same rules as the phone app, lib/bns/features/shared/upload_gate.dart).
#
# The tab's own upload code is not changed: bq_gate_observe() runs it once with options(bos.bq_dry_run = <env>). The
# bigrquery traces (R/utils_gcp.R) then collect the rows of the first table upload (exactly as they would be stored:
# ids, created_at, every column) or the first data-changing statement, and stop the upload code right there, so
# nothing reaches BigQuery. Messages the code would show are collected too. A dialog shows the rows and every
# problem: errors block the upload, warnings need "Upload anyway". Upload runs the same code for real, and only if
# the text has not changed since the preview.

`%|ug|%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

# The same helpers as the Knowledge Suite's (R/bns/utils_claude_stream.R), for the hub's own Claude clients.
# ---- answers without a length limit ------------------------------------------------------------------------------
# Every generation asks for this many output tokens (streamed: only what Claude writes is used); a cut-off answer is
# continued automatically this many times and the parts are joined (call_claude in utils_api.R).
CLAUDE_ANSWER_TOKENS <- 64000L
CLAUDE_AUTO_CONTINUE <- 0L   # 1.4.53: no automatic continuation - "Continue generation" is a button you press

# TRUE when the answer is still unfinished (stopped by the length limit or a dropped connection).
claude_incomplete <- function(x) {
  sr <- attr(x, "claude_stop_reason") %|ug|% "unknown"
  !(sr %in% c("end_turn", "stop_sequence", "refusal", "tool_use"))
}

claude_continue_prompt <- function(partial) {
  tail <- if (nchar(partial) > 400) substr(partial, nchar(partial) - 399, nchar(partial)) else partial
  paste0("Your previous answer was cut off before it was finished. Continue it exactly from the point where it stopped - the very ",
         "next character - in the same format. Do not repeat anything already written, do not restart, and add no introduction or comment. ",
         "The answer so far ends with:\n<<<\n", tail, "\n>>>")
}

# Joins a continuation to the text before it, dropping a repeated overlap (Claude sometimes re-writes the last line).
claude_join_continuation <- function(before, more) {
  if (!nzchar(more)) return(before)
  max_k <- min(600L, nchar(before), nchar(more))
  if (max_k >= 12L) for (k in max_k:12L) {
    if (substr(before, nchar(before) - k + 1L, nchar(before)) == substr(more, 1L, k)) return(paste0(before, substr(more, k + 1L, nchar(more))))
  }
  nl <- regexpr("\n[^\n]*$", before)
  last_line <- if (nl > 0) substr(before, nl + 1L, nchar(before)) else before
  m2 <- sub("^\\s+", "", more)
  if (nchar(trimws(last_line)) >= 8L && startsWith(m2, trimws(last_line))) return(paste0(if (nl > 0) substr(before, 1L, nl) else "", m2))
  paste0(before, more)
}

# The red line shown under a generation that is still cut off (NULL when complete).
claude_incomplete_note <- function(x) {
  if (!claude_incomplete(x)) return(NULL)
  sprintf("The answer is still unfinished (%d characters, stopped by: %s) after %d automatic continuation(s). Press 'Continue generation', or regenerate. Upload to BigQuery is blocked while the text is incomplete.",
          nchar(x), attr(x, "claude_stop_reason") %|ug|% "unknown", as.integer(attr(x, "claude_continued") %|ug|% 0L))
}


bq_dry_active <- function() getOption("bos.bq_dry_run")

bq_dry_stop <- function() stop(structure(class = c("bos_preview_done", "condition"), list(message = "Parse & Preview: rows collected, nothing stored", call = NULL)))

bq_dry_intercept_upload <- function(x, values) {
  cap <- getOption("bos.bq_capture")   # "Save, draw & export": remember what is being stored (R/utils_auto_pipe below)
  if (!is.null(cap) && is.null(bq_dry_active()))
    cap$inserts[[length(cap$inserts) + 1L]] <- list(table = tryCatch(paste0(x$dataset, ".", x$table), error = function(e) "table"), rows = as.data.frame(values, stringsAsFactors = FALSE))
  d <- bq_dry_active(); if (is.null(d)) return(invisible())
  d$inserts[[length(d$inserts) + 1L]] <- list(table = tryCatch(paste0(x$dataset, ".", x$table), error = function(e) "table"), rows = as.data.frame(values, stringsAsFactors = FALSE))
  bq_dry_stop()
}

bq_dry_intercept_sql <- function(query) {
  d <- bq_dry_active(); if (is.null(d) || !is.character(query)) return(invisible())
  if (grepl("(?i)^\\s*(INSERT|UPDATE|DELETE|MERGE|TRUNCATE|DROP)\\b", query, perl = TRUE)) {   # CREATE / ALTER (table set-up) may run
    d$statements <- c(d$statements, query)
    bq_dry_stop()
  }
}

# While a preview runs, the messages the upload code shows are collected (and not shown).
showNotification <- function(ui, ..., type = c("default", "message", "warning", "error")) {
  d <- bq_dry_active()
  if (!is.null(d)) {
    d$notes[[length(d$notes) + 1L]] <- list(type = match.arg(type), text = paste(as.character(ui), collapse = " "))
    return(invisible(NULL))
  }
  cap <- getOption("bos.bq_capture")
  if (!is.null(cap)) cap$notes[[length(cap$notes) + 1L]] <- list(type = match.arg(type), text = paste(as.character(ui), collapse = " "))
  shiny::showNotification(ui, ..., type = match.arg(type))
}

# ---- which Knowledge format a text is in (wrong-importer check) -------------------------------------------------
KNOWLEDGE_SUITE_TAGS <- list(
  books = c("chapter", "section", "main_details", "formula_explanation", "reference_url"),
  flex = c("row_index", "columns_data"),
  sankey = c("row_kind", "source_ref", "target_ref", "component_ref", "value_numeric"),
  mindmap = c("node_id", "parent_id", "node_label", "cross_links"),
  kg = c("entity_id", "relationship_id", "predicate"),
  diagram = c("component_type", "layout_role", "grid_row", "grid_col"))
KNOWLEDGE_SUITE_NAMES <- c(books = "a Book Summary", flex = "a Comparison Table (Flex Table)", sankey = "a Sankey Graph", mindmap = "a Mind Map",
                           kg = "a Knowledge Graph", diagram = "a Strategic Analysis / Six Sigma diagram", sixsigma = "a Strategic Analysis / Six Sigma diagram",
                           techdesign = "a Technical Design")
KNOWLEDGE_BULK_TABS <- c(books = "Book Summary > Bulk Import", flex = "Comparison Tables > Bulk Import", sankey = "Sankey Graph > Bulk Import",
                         diagram = "Strategic Analysis > Bulk Import", techdesign = "Technical Designs > Bulk Import")

detect_knowledge_suite <- function(text) {
  lines <- strsplit(text %|ug|% "", "\n", fixed = TRUE)[[1]]
  tags <- tolower(sub("^\\s*\\[([A-Za-z_]+)\\]\\s*:.*$", "\\1", grep("^\\s*\\[[A-Za-z_]+\\]\\s*:", lines, value = TRUE, perl = TRUE)))
  score <- vapply(KNOWLEDGE_SUITE_TAGS, function(t) sum(tags %in% t), numeric(1))
  design <- sum(grepl("^@[A-Za-z_]+\\s*$", trimws(lines)))
  if (design >= 2) score["techdesign"] <- design
  score <- sort(score[score > 0], decreasing = TRUE)
  if (!length(score) || score[1] < 2 || (length(score) > 1 && score[2] == score[1])) return(NULL)
  names(score)[1]
}

same_knowledge_format <- function(a, b) identical(a, b) || all(c(a, b) %in% c("diagram", "sixsigma"))

# ---- the gate ---------------------------------------------------------------------------------------------------
# Replaces observeEvent(input[[id]], { ... upload ... }):
#   bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$text, handler = function() { ... })
# source:   the text the rows come from (a change after the preview asks for a new preview)
# suite:    the Knowledge format this box expects (wrong-importer check)
# cut_text: function() returning the text of an Editing Tool answer that is still unfinished (NULL when complete)
bq_gate_observe <- function(input, output, session, id, handler, source = NULL, suite = NULL, cut_text = NULL, label = "Upload to BigQuery", auto = NULL) {
  ns <- session$ns
  g <- reactiveValues(sig = NULL, errors = character(0), warnings = character(0), dry = NULL)
  g$auto <- FALSE
  if (is.null(auto) && !is.null(suite) && suite %in% names(AUTO_VIS_TABS)) auto <- list(group = suite, tab = AUTO_VIS_TABS[[suite]])
  if (!is.null(auto)) auto_pipe_button(session, id)
  sig_now <- function() tryCatch(paste(as.character(if (is.null(source)) "" else source()), collapse = "\n"), error = function(e) "")

  run_preview <- function() {
    src <- sig_now()
    errors <- character(0); warnings <- character(0); infos <- character(0)
    if (!is.null(source) && !nzchar(trimws(src))) errors <- c(errors, "There is no text to parse yet.")
    found <- if (nzchar(trimws(src))) detect_knowledge_suite(src) else NULL
    if (!is.null(suite) && !is.null(found) && !same_knowledge_format(found, suite)) {
      errors <- c(errors, sprintf("This text is written as %s, not as %s - it belongs in another tab%s.", KNOWLEDGE_SUITE_NAMES[[found]], KNOWLEDGE_SUITE_NAMES[[suite]],
                                  if (!is.na(KNOWLEDGE_BULK_TABS[found])) paste0(": paste it into ", KNOWLEDGE_BULK_TABS[[found]]) else ""))
    }
    ct <- if (is.null(cut_text)) NULL else tryCatch(cut_text(), error = function(e) NULL)
    if (!is.null(ct) && nzchar(ct)) {
      if (identical(ct, src)) errors <- c(errors, "The Editing Tool's answer is cut off - press 'Continue generation' to finish it, or regenerate.")
      else warnings <- c(warnings, "The Editing Tool's answer was cut off; the text was edited since. Check that its end is complete.")
    }
    d <- new.env(); d$inserts <- list(); d$statements <- character(0); d$notes <- list()
    if (!length(errors)) {
      op <- options(bos.bq_dry_run = d)
      res <- tryCatch({ handler(); "done" }, bos_preview_done = function(c) "captured", error = function(e) e)
      options(op)
      if (inherits(res, "error")) errors <- c(errors, conditionMessage(res))
      # the upload code may have set its status to "Uploading..." before it was stopped: say what happened instead
      if (identical(res, "captured")) try(output$status <- renderUI(tags$div(class = "status-info", tags$i(class = "fa fa-info-circle"),
                                                                        " Preview shown - nothing has been stored yet.")), silent = TRUE)
    }
    for (n in d$notes) {
      txt <- gsub("<[^>]+>", "", n$text)
      if (identical(n$type, "error")) errors <- c(errors, txt)
      else if (identical(n$type, "warning")) { if (grepl("TRUNCATED|cut off|incomplete", txt, ignore.case = TRUE)) errors <- c(errors, txt) else warnings <- c(warnings, txt) }
    }
    if (!length(errors) && !length(d$inserts) && !length(d$statements)) errors <- c(errors, "Nothing would be stored - the text gave no rows. Check its format and the message above.")
    # 1.4.21: quality checks of the content (scores, counts, links...), also for pasted replies - a note, not a block
    quality <- if (!length(errors) && length(d$inserts) && exists("hub_preview_checks"))
      tryCatch(hub_preview_checks(suite, d$inserts, src), error = function(e) character(0)) else character(0)
    g$sig <- src; g$errors <- unique(errors); g$warnings <- unique(warnings); g$dry <- d; g$quality <- quality
    if (isTRUE(g$auto) && !length(g$errors) && !length(g$warnings)) {
      if (length(quality)) shiny::showNotification(paste0("Quality check (saved anyway): ", paste(head(quality, 3), collapse = " | "),
                                                         if (length(quality) > 3) sprintf(" ... and %d more", length(quality) - 3) else ""), type = "warning", duration = 15)
      g$dry <- NULL; return(auto_pipe_run(session, handler, auto, label))
    }
    if (isTRUE(g$auto) && length(g$errors))
      auto_pipe_fail(session, 1, paste0("The text is not ready to store: ", paste(head(g$errors, 3), collapse = " "), " Fix it, then press 'Save, draw & export' again."))
    show_dialog()
  }

  show_dialog <- function() {
    d <- g$dry
    tbls <- lapply(seq_along(d$inserts), function(k) {
      it <- d$inserts[[k]]
      output[[paste0(id, "_gate_tbl_", k)]] <- DT::renderDT(DT::datatable(it$rows, rownames = FALSE, options = list(scrollX = TRUE, pageLength = 10, dom = "tip")))
      tagList(tags$h5(sprintf("%s - %d row(s), %d column(s), exactly as they will be stored", it$table, NROW(it$rows), NCOL(it$rows))),
              DT::DTOutput(ns(paste0(id, "_gate_tbl_", k))))
    })
    ok <- !length(g$errors)
    showModal(modalDialog(title = "Parse & Preview - nothing has been stored yet", size = "l", easyClose = TRUE,
      if (length(g$errors)) tags$div(class = "status-error", style = "padding:8px;margin-bottom:8px", tags$b(sprintf("Not ready to upload - %d error(s):", length(g$errors))),
                                     tags$ul(lapply(g$errors, tags$li))),
      if (length(g$quality)) tags$div(class = "status-info", style = "padding:8px;margin-bottom:8px",
                                      tags$b(sprintf("Quality check: %d point(s) to improve - they do not block the upload:", length(g$quality))),
                                      tags$ul(lapply(head(g$quality, 12), tags$li))),
      if (length(g$warnings)) tags$div(class = "status-warning", style = "padding:8px;margin-bottom:8px", tags$b(sprintf("%d warning(s) - upload is allowed after you check them:", length(g$warnings))),
                                       tags$ul(lapply(g$warnings, tags$li))),
      if (ok && length(g$warnings)) checkboxInput(ns(paste0(id, "_gate_ack")), "I checked the warnings - upload anyway", FALSE),
      tbls,
      if (length(d$statements)) tagList(tags$h5("Changes to existing rows"), lapply(d$statements, function(q) tags$pre(style = "white-space:pre-wrap;font-size:11.5px", q))),
      footer = tagList(modalButton("Close"),
                       if (ok) actionButton(ns(paste0(id, "_gate_confirm")), if (length(g$warnings)) paste(label, "anyway") else label, icon = icon("cloud-upload-alt"), class = "btn-success"))))
  }

  observeEvent(input[[id]], { g$auto <- FALSE; run_preview() }, ignoreInit = TRUE)
  if (!is.null(auto)) observeEvent(input[[paste0(id, "_auto")]], { g$auto <- TRUE; run_preview() }, ignoreInit = TRUE)

  observeEvent(input[[paste0(id, "_gate_confirm")]], {
    if (is.null(g$dry) || !identical(g$sig, sig_now())) { removeModal(); shiny::showNotification("The text changed after the preview - press the button again to preview it.", type = "warning"); return() }
    if (length(g$errors)) return()
    if (length(g$warnings) && !isTRUE(input[[paste0(id, "_gate_ack")]])) { shiny::showNotification("Tick 'upload anyway' after checking the warnings.", type = "warning"); return() }
    removeModal()
    g$dry <- NULL
    if (isTRUE(g$auto)) auto_pipe_run(session, handler, auto, label) else handler()
  }, ignoreInit = TRUE)
  invisible(g)
}

# ---- the Editing Tool answer behind a text box: "Continue generation" -------------------------------------------
# Call right after a generation is shown. When the answer is still unfinished after the automatic continuations,
# a dialog offers "Continue generation" (the text so far is sent back and the rest is joined to it); the Parse &
# Preview gate blocks the upload while the box holds exactly that unfinished text.
gen_track_set <- function(session, api, result, prompt, shown, get_text, set_text, attachments = NULL) {
  ud <- session$userData
  if (is.null(ud$gen_track)) ud$gen_track <- new.env()
  key <- session$ns("gen")
  tr <- ud$gen_track[[key]]
  if (is.null(tr)) { tr <- new.env(); assign(key, tr, envir = ud$gen_track) }
  tr$prompt <- prompt; tr$attachments <- attachments; tr$get <- get_text; tr$set <- set_text; tr$api <- api
  tr$cut <- if (claude_incomplete(result)) as.character(shown) else NULL
  if (!isTRUE(tr$wired)) {
    tr$wired <- TRUE
    observeEvent(session$input$gen_continue, gen_continue(session, tr), ignoreInit = TRUE)
  }
  if (!is.null(tr$cut)) gen_cut_modal(session, claude_incomplete_note(result))
  invisible(tr)
}

gen_cut_text <- function(session) {
  ud <- session$userData
  if (is.null(ud$gen_track)) return(NULL)
  tr <- ud$gen_track[[session$ns("gen")]]
  if (is.null(tr)) NULL else tr$cut
}

gen_cut_modal <- function(session, note) {
  showModal(modalDialog(title = "The answer is still unfinished", easyClose = TRUE,
    tags$div(class = "status-error", style = "padding:8px", note),
    tags$p("Upload to BigQuery is blocked while the text is incomplete. 'Continue generation' sends the text so far back to the Editing Tool and joins the rest to it."),
    footer = tagList(modalButton("Close"), actionButton(session$ns("gen_continue"), "Continue generation", icon = icon("forward"), class = "btn-warning"))),
    session = session)
}

gen_continue <- function(session, tr) {
  removeModal(session)
  cur <- tryCatch(as.character(tr$get()), error = function(e) "")
  if (!nzchar(cur)) return(shiny::showNotification("There is no text to continue.", type = "warning"))
  id <- shiny::showNotification("Asking the Editing Tool to continue...", duration = NULL, type = "message")
  r <- tryCatch(tr$api$call_claude(tr$prompt, attachments = tr$attachments, partial = cur), error = function(e) e)
  shiny::removeNotification(id)
  if (inherits(r, "error")) return(shiny::showNotification(paste("Continue failed:", conditionMessage(r)), type = "error", duration = 12))
  tr$set(as.character(r))
  tr$cut <- if (claude_incomplete(r)) as.character(r) else NULL
  if (!is.null(tr$cut)) gen_cut_modal(session, claude_incomplete_note(r))
  else shiny::showNotification(sprintf("The answer is complete now (%d characters). Press the upload button to preview it.", nchar(r)), type = "message", duration = 8)
}


# =====================================================================================================================
# "Save, draw & export" (20 Dec 2026): one button next to each Save / Upload to BigQuery button of the four main
# groups. It (1) stores the content in its BigQuery table exactly as the normal button does (same Parse & Preview
# checks; the dialog only appears when there are warnings or errors), (2) draws the saved item in its visualisation
# (the suite's Visualise tab, or the tab's own drawing), and (3) saves the drawing as HTML, PDF and PNG with the
# standard Save bar into the save folder (Group / Section / Category / Domain / Topic). If any step stops, a message
# that stays on screen says which step and what to do by hand from there.
# =====================================================================================================================
AUTO_PIPE_FORMATS <- c("html", "pdf", "png")
AUTO_VIS_TABS <- c(diagram = "diagram_visualizations", sixsigma = "sixsigma_visualizations", sankey = "sankey_visualizations",
                   mindmap = "visualize_mindmap", kg = "visualize_kg_d3", flex = "table_viewer", books = "visualizations")
AUTO_VIS_NAMES <- c(diagram = "Strategic Analysis > Visualise", sixsigma = "Six Sigma > Visualise", sankey = "Sankey Graph > Visualise",
                    mindmap = "Mind Maps & Knowledge Graphs > View (mind map tree view)", kg = "Mind Maps & Knowledge Graphs > View (D3 network graph)", flex = "Comparison Tables > View Table",
                    books = "Book Summary > Visualisations")

# The button is added in the browser right after the tab's own button (www/js/bos_save.js), so no tab layout changes.
auto_pipe_button <- function(session, id) {
  session$sendCustomMessage("bos-auto-register", list(btn = session$ns(id), input = session$ns(paste0(id, "_auto"))))
}

auto_pipe_say <- function(session, txt, type = "message", stay = FALSE, open = "") {   # open: the "Open the folder" button
  # 1.4.50 (owner 26 Dec 2026): one message only (the corner one); it closes when "Open the folder" is clicked
  btn <- if (nzchar(open %||% "")) tags$div(onclick = "var n=this.closest('.shiny-notification'); setTimeout(function(){ if (n) n.remove(); }, 80);", HTML(open)) else NULL
  # 1.4.52: the completion message goes after 5 seconds (the button stays in the visual's box); a stop message stays
  shiny::showNotification(tagList(tags$div(style = "white-space:pre-wrap", txt), btn), type = type,
                          duration = if (isTRUE(stay) && identical(type, "error")) NULL else if (isTRUE(stay)) 5 else 12, session = session)
  invisible(TRUE)
}

auto_pipe_fail <- function(session, step, why, manual = NULL) {
  steps <- c("1 of 3 - save to BigQuery", "2 of 3 - draw the visualisation", "3 of 3 - save the HTML, PDF and PNG files")
  next_steps <- switch(as.character(step),
    "1" = "Do it by hand: press the tab's own Save / Upload to BigQuery button, then open the item in its Visualise tab and use the Save bar (tick HTML, PDF, PNG > Save to folder).",
    "2" = "The content IS saved in BigQuery. Do the rest by hand: open the item in its Visualise tab, then use the Save bar under it (tick HTML, PDF, PNG > Save to folder).",
    "3" = "The content is saved and drawn. Do the last step by hand: in the Save bar under the drawing tick HTML, PDF and PNG, then press Save to folder (or Save to Google Drive).")
  auto_pipe_say(session, paste0("Save, draw & export stopped at step ", steps[step], ".\n", why, "\n", manual %||% next_steps), type = "error", stay = TRUE)
  cat(sprintf("[AutoPipe] stopped at step %d: %s\n", step, why))
  invisible(FALSE)
}

# Step 1 (store) runs the tab's own upload code with the uploads recorded; then steps 2 and 3.
auto_pipe_run <- function(session, handler, auto, label = "Save") {
  cap <- new.env(); cap$inserts <- list(); cap$notes <- list()
  op <- options(bos.bq_capture = cap)
  res <- tryCatch({ handler(); "done" }, error = function(e) e)
  options(op)
  errs <- vapply(Filter(function(n) identical(n$type, "error"), cap$notes), function(n) gsub("<[^>]+>", "", n$text), "")
  if (inherits(res, "error")) return(auto_pipe_fail(session, 1, conditionMessage(res)))
  if (length(errs)) return(auto_pipe_fail(session, 1, paste(errs, collapse = " ")))
  if (!length(cap$inserts)) return(auto_pipe_fail(session, 1, "Nothing was stored (the save did not reach BigQuery - check the message on the tab)."))
  n <- sum(vapply(cap$inserts, function(i) NROW(i$rows), 0))
  auto_pipe_say(session, sprintf("Step 1 of 3 done: %d row(s) saved to BigQuery. Drawing it now...", n))
  cap$rows <- cap$inserts[[1]]$rows
  auto_pipe_draw(session, auto, cap)
}

# Step 2: draw it. auto$show(cap) draws in the same tab (its own drawing, target auto$target);
# otherwise the suite's Visualise tab is opened and the drawing function it registered (auto_show_register) is used.
auto_pipe_draw <- function(session, auto, cap) {
  if (is.function(auto$show)) {
    r <- tryCatch({ auto$show(cap); TRUE }, error = function(e) e)
    if (inherits(r, "error")) return(auto_pipe_fail(session, 2, conditionMessage(r)))
    if (is.function(auto$save)) return(auto_pipe_server_save(session, auto$save))
    return(auto_pipe_export(session, if (is.function(auto$target)) auto$target() else auto$target))
  }
  root <- session$rootScope(); ud <- root$userData
  tryCatch(BNS_ENV$td_nav(root, auto$tab), error = function(e) cat("[AutoPipe] could not open", auto$tab, ":", conditionMessage(e), "\n"))
  tries <- 0L
  obs <- observe({
    tries <<- tries + 1L
    h <- if (!is.null(ud$auto_show)) ud$auto_show[[auto$group]] else NULL
    if (is.null(h)) {
      if (tries > 40L) { obs$destroy(); return(auto_pipe_fail(session, 2, sprintf("The %s tab did not open in time.", AUTO_VIS_NAMES[[auto$group]] %||% auto$tab))) }
      invalidateLater(500); return()
    }
    obs$destroy()
    r <- tryCatch({ isolate(h$show(cap)); TRUE }, error = function(e) e)
    if (inherits(r, "error")) return(auto_pipe_fail(session, 2, conditionMessage(r)))
    if (is.function(h$save)) auto_pipe_server_save(session, h$save) else auto_pipe_export(session, h$target)
  })
  invisible(TRUE)
}

# Step 3: the browser waits until the drawing has appeared, then saves it with the standard Save bar (HTML, PDF, PNG).
auto_pipe_export <- function(session, target) {
  if (is.null(target) || !nzchar(target)) return(auto_pipe_fail(session, 3, "The drawing has no Save bar."))
  session$sendCustomMessage("bos-auto-save", list(id = paste0("auto_", as.integer(Sys.time()), "_", sample(1000:9999, 1)),
                                                   bar = paste0(target, "_stdbar"), target = target, formats = as.list(AUTO_PIPE_FORMATS), dest = "folder"))
  auto_pipe_say(session, "Step 2 of 3 done: drawn. Saving HTML, PDF and PNG...")
  invisible(TRUE)
}

# Step 3 for tabs whose Save bar works on the server (diagram_save_server: Strategy Canvases, Funding diagrams).
# The drawing must have reached the browser before its picture is taken, so wait a moment first.
auto_pipe_server_save <- function(session, save) {
  auto_pipe_say(session, "Step 2 of 3 done: drawn. Saving HTML, PDF and PNG...")
  later_run <- function() {
    r <- tryCatch(save(function(ok, txt) {
      if (isTRUE(ok)) auto_pipe_say(session, paste0("Save, draw & export finished: saved to BigQuery, drawn, and saved as HTML, PDF, PNG.\n", txt), stay = FALSE)   # 1.4.64: "Open the folder" is in the "Files saved" line above the drawing
      else auto_pipe_fail(session, 3, txt)
    }), error = function(e) e)
    if (inherits(r, "error")) auto_pipe_fail(session, 3, conditionMessage(r))
  }
  t0 <- Sys.time()
  obs <- observe({ if (as.numeric(difftime(Sys.time(), t0, units = "secs")) < 2.5) { invalidateLater(500); return() }; obs$destroy(); isolate(later_run()) })
  invisible(TRUE)
}

# A Visualise tab says how to draw saved rows: show(cap) draws cap$rows / cap$inserts into its export target
# (or, with save = function(done), saves through its own server-side Save bar).
auto_show_register <- function(session, group, show, save = NULL) {
  root <- session$rootScope()
  if (is.null(root$userData$auto_show)) root$userData$auto_show <- list()
  root$userData$auto_show[[group]] <- list(show = show, target = session$ns("export_target"), save = save)
  invisible()
}

# For tabs without the Parse & Preview gate: the button next to button `id`, running handler() as step 1.
auto_pipe_wire <- function(input, session, id, handler, auto) {
  auto_pipe_button(session, id)
  observeEvent(input[[paste0(id, "_auto")]], auto_pipe_run(session, handler, auto), ignoreInit = TRUE)
}
