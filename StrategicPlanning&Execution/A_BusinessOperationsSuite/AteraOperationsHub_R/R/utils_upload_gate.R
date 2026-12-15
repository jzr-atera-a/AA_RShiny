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
CLAUDE_AUTO_CONTINUE <- 3L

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
bq_gate_observe <- function(input, output, session, id, handler, source = NULL, suite = NULL, cut_text = NULL, label = "Upload to BigQuery") {
  ns <- session$ns
  g <- reactiveValues(sig = NULL, errors = character(0), warnings = character(0), dry = NULL)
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
    g$sig <- src; g$errors <- unique(errors); g$warnings <- unique(warnings); g$dry <- d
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
      if (length(g$warnings)) tags$div(class = "status-warning", style = "padding:8px;margin-bottom:8px", tags$b(sprintf("%d warning(s) - upload is allowed after you check them:", length(g$warnings))),
                                       tags$ul(lapply(g$warnings, tags$li))),
      if (ok && length(g$warnings)) checkboxInput(ns(paste0(id, "_gate_ack")), "I checked the warnings - upload anyway", FALSE),
      tbls,
      if (length(d$statements)) tagList(tags$h5("Changes to existing rows"), lapply(d$statements, function(q) tags$pre(style = "white-space:pre-wrap;font-size:11.5px", q))),
      footer = tagList(modalButton("Close"),
                       if (ok) actionButton(ns(paste0(id, "_gate_confirm")), if (length(g$warnings)) paste(label, "anyway") else label, icon = icon("cloud-upload-alt"), class = "btn-success"))))
  }

  observeEvent(input[[id]], run_preview(), ignoreInit = TRUE)

  observeEvent(input[[paste0(id, "_gate_confirm")]], {
    if (is.null(g$dry) || !identical(g$sig, sig_now())) { removeModal(); shiny::showNotification("The text changed after the preview - press the button again to preview it.", type = "warning"); return() }
    if (length(g$errors)) return()
    if (length(g$warnings) && !isTRUE(input[[paste0(id, "_gate_ack")]])) { shiny::showNotification("Tick 'upload anyway' after checking the warnings.", type = "warning"); return() }
    removeModal()
    g$dry <- NULL
    handler()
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
