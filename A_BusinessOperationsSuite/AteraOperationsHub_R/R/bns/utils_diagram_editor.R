# R/utils_diagram_editor.R
# ============================================================
# Tap-to-edit for rendered Strategic Analysis and Six Sigma diagrams.
#   * "Edit by tapping" on: a tap/click on any text of the drawn diagram (HTML grid, SVG or chart labels) opens the
#     component it belongs to (www/js/app_ux.js sends the tapped text; de_match() finds the row).
#   * In the editor: change the label, sub-text, items and value; delete or duplicate the component; or let the
#     Editing Tool suggest more items for it (they appear in the box to keep, change or delete before saving).
#   * Every change redraws at once; Undo / Redo walk through the changes; "Versions" jumps back to any of them.
#   * "Save as new version" uploads the edited rows under a new diagram id (<id>_v2, _v3 ...; source_diagram_id = the
#     original) so the original stays as it was.
#   * "Text version" shows the diagram as plain text (for screen readers and for copying).
# ============================================================

de_toolbar_ui <- function(ns) {
  tags$div(class = "de-toolbar", `data-de-prefix` = ns(""),
    tags$label(class = "de-switch", tags$input(type = "checkbox", id = ns("de_on"), class = "de-on"), " Edit by tapping"),
    actionButton(ns("de_undo"), "Undo", icon = icon("undo"), class = "btn-sm"),
    actionButton(ns("de_redo"), "Redo", icon = icon("redo"), class = "btn-sm"),
    tags$span(class = "de-versions", selectInput(ns("de_version"), NULL, choices = c("Versions" = ""), width = "220px")),
    actionButton(ns("de_save"), "Save as new version", icon = icon("save"), class = "btn-sm btn-success"),
    actionButton(ns("de_text"), "Text version", icon = icon("align-left"), class = "btn-sm"),
    tags$span(class = "de-hint", "Turn on 'Edit by tapping', then tap any text of the diagram."),
    uiOutput(ns("de_status"), inline = TRUE))
}

de_norm <- function(x) gsub("\\s+", " ", trimws(tolower(gsub("[^[:alnum:] ]", " ", as.character(x %||% "")))))

# the row a tapped text belongs to (NA when none): exact label, then label / sub-text / item containing it
de_match <- function(comp, text) {
  t <- de_norm(text); if (!nzchar(t) || !nrow(comp)) return(NA_integer_)
  lab <- de_norm(comp$label_text); sub <- de_norm(comp$sub_text)
  its <- lapply(comp$items_packed, function(p) de_norm(diagram_unpack_items(p %||% "")))
  k <- which(lab == t); if (length(k)) return(k[1])
  k <- which(sub == t | vapply(its, function(v) t %in% v, TRUE)); if (length(k)) return(k[1])
  if (nchar(t) < 3) return(NA_integer_)
  score <- vapply(seq_len(nrow(comp)), function(i) {
    cands <- c(lab[i], sub[i], its[[i]]); cands <- cands[nzchar(cands)]
    hit <- cands[vapply(cands, function(c) grepl(t, c, fixed = TRUE) || grepl(c, t, fixed = TRUE), TRUE)]
    if (!length(hit)) Inf else min(abs(nchar(hit) - nchar(t)))
  }, 0)
  if (all(is.infinite(score))) {   # wrapped SVG lines can lose their spaces: compare without spaces
    t0 <- gsub(" ", "", t); k <- which(gsub(" ", "", lab) == t0 | gsub(" ", "", sub) == t0)
    return(if (length(k)) k[1] else NA_integer_)
  }
  which.min(score)
}

de_expand_prompt <- function(comp, i) de_expand_prompt_text(lib_chr(comp$diagram_type[1]), lib_chr(comp$title[1]),
  substr(lib_chr(tryCatch(summarize_diagram_for_consulting(comp), error = function(e) "")), 1, 8000),
  paste0(lib_chr(comp$label_text[i]), if (has_real_value(comp$sub_text[i])) paste0(" - ", comp$sub_text[i]) else ""),
  { its <- diagram_unpack_items(comp$items_packed[i] %||% ""); if (length(its)) paste(paste("-", its), collapse = "\n") else "" })
# the prompt from its parts (exported to the phone app as a template)
de_expand_prompt_text <- function(type, title, summary, part, items_text) paste0(
  "This is a ", type, " diagram titled '", title, "'.\n\nTHE WHOLE DIAGRAM:\n",
  summary, "\n\n",
  "THE PART TO EXPAND: ", part, "\n",
  "ITS ITEMS NOW:\n", items_text, "\n\n",
  "Suggest 3 to 5 NEW items for this part: specific to this diagram's topic, not repeating the items above, each under 20 words. ",
  "Output only the items, one per line, no numbering, no bullets.\n")

de_text_version <- function(comp) {
  s <- tryCatch(summarize_diagram_for_consulting(comp), error = function(e) NULL)
  if (!is.null(s) && nzchar(s)) return(s)
  paste(vapply(seq_len(nrow(comp)), function(i) paste0(lib_chr(comp$label_text[i]), if (has_real_value(comp$sub_text[i])) paste0(": ", comp$sub_text[i]) else "",
        if (has_real_value(comp$items_packed[i])) paste0("\n  - ", paste(diagram_unpack_items(comp$items_packed[i]), collapse = "\n  - ")) else ""), ""), collapse = "\n")
}

# Wire the editor into a visualisation module.
#   suite: "diagram" or "sixsigma"; render: function(components) -> tag (drawn into output$diagram_output by `draw`)
#   draw:  function(components) that re-renders the diagram (the module's own code)
de_server <- function(input, output, session, api, suite, draw) {
  hist <- reactiveVal(list()); pos <- reactiveVal(0L); cur_i <- reactiveVal(NA_integer_)
  base_id <- reactiveVal("")
  cur <- function() { h <- hist(); p <- pos(); if (p < 1 || p > length(h)) NULL else h[[p]]$rows }

  refresh_versions <- function() {
    h <- hist(); if (!length(h)) return()
    ch <- setNames(as.character(seq_along(h)), vapply(seq_along(h), function(k) sprintf("%d. %s", k, h[[k]]$label), ""))
    updateSelectInput(session, "de_version", choices = c("Versions" = "", ch), selected = "")
    output$de_status <- renderUI(tags$span(class = "de-state", sprintf("change %d of %d", pos() - 1L, length(h) - 1L)))
  }
  push <- function(rows, label) {
    h <- hist(); p <- pos(); h <- if (p < length(h)) h[seq_len(p)] else h
    h[[length(h) + 1]] <- list(rows = rows, label = label); hist(h); pos(length(h)); draw(rows); refresh_versions()
  }

  # the module calls this after it rendered a freshly loaded diagram
  start <- function(components) isolate({
    hist(list(list(rows = components, label = "Original"))); pos(1L); base_id(lib_chr(components$diagram_id[1])); refresh_versions()
  })

  observeEvent(input$de_undo, { if (pos() > 1) { pos(pos() - 1L); draw(cur()); refresh_versions() } })
  observeEvent(input$de_redo, { if (pos() < length(hist())) { pos(pos() + 1L); draw(cur()); refresh_versions() } })
  observeEvent(input$de_version, { k <- suppressWarnings(as.integer(input$de_version)); if (!is.na(k) && k >= 1 && k <= length(hist())) { pos(k); draw(cur()); refresh_versions() } }, ignoreInit = TRUE)

  edit_modal <- function(i, items_text = NULL) {
    comp <- cur(); r <- comp[i, , drop = FALSE]
    its <- items_text %||% paste(diagram_unpack_items(r$items_packed %||% ""), collapse = "\n")
    showModal(modalDialog(title = sprintf("Edit: %s", substr(lib_chr(r$label_text, lib_chr(r$component_type)), 1, 60)), size = "m", easyClose = TRUE,
      textInput(session$ns("de_label"), "Label", lib_chr(r$label_text), width = "100%"),
      textAreaInput(session$ns("de_sub"), "Sub-text", lib_chr(r$sub_text), rows = 2, width = "100%"),
      textAreaInput(session$ns("de_items"), "Items (one per line)", its, rows = 6, width = "100%"),
      if (!is.na(suppressWarnings(as.numeric(r$value_numeric)))) numericInput(session$ns("de_value"), "Value", as.numeric(r$value_numeric)),
      tags$p(style = "color:#7f8c8d;font-size:12px", sprintf("Part type: %s", lib_chr(r$component_type))),
      footer = tagList(
        actionButton(session$ns("de_expand"), "Suggest more items (Editing Tool)", icon = icon("magic")),
        actionButton(session$ns("de_dup"), "Duplicate", icon = icon("copy")),
        actionButton(session$ns("de_del"), "Delete", icon = icon("trash"), class = "btn-danger"),
        modalButton("Cancel"),
        actionButton(session$ns("de_apply"), "Apply", icon = icon("check"), class = "btn-primary"))))
  }

  observeEvent(input$de_click, {
    comp <- cur(); if (is.null(comp)) return()
    i <- de_match(comp, input$de_click$text)
    if (is.na(i)) { showNotification(sprintf("No editable part found for '%s'.", substr(input$de_click$text, 1, 40)), type = "warning", duration = 4); return() }
    cur_i(i); edit_modal(i)
  })

  observeEvent(input$de_apply, {
    i <- cur_i(); comp <- cur(); if (is.na(i) || is.null(comp)) return()
    comp$label_text[i] <- input$de_label; comp$sub_text[i] <- input$de_sub
    its <- trimws(strsplit(input$de_items %||% "", "\n", fixed = TRUE)[[1]]); its <- sub("^NEW:\\s*", "", its); its <- its[nzchar(its)]
    comp$items_packed[i] <- if (length(its)) paste(its, collapse = DIAG_ITEM_SEP) else NA_character_
    if (!is.null(input$de_value) && !is.na(input$de_value)) comp$value_numeric[i] <- input$de_value
    removeModal(); push(comp, sprintf("edited '%s'", substr(lib_chr(input$de_label), 1, 30)))
  })
  observeEvent(input$de_del, {
    i <- cur_i(); comp <- cur(); if (is.na(i) || is.null(comp)) return()
    lab <- lib_chr(comp$label_text[i]); removeModal(); push(comp[-i, , drop = FALSE], sprintf("deleted '%s'", substr(lab, 1, 30)))
  })
  observeEvent(input$de_dup, {
    i <- cur_i(); comp <- cur(); if (is.na(i) || is.null(comp)) return()
    r <- comp[i, , drop = FALSE]; r$label_text <- paste(lib_chr(r$label_text), "(copy)")
    so <- suppressWarnings(as.numeric(comp$sequence_order)); r$sequence_order <- if (all(is.na(so))) NA else max(so, na.rm = TRUE) + 1
    removeModal(); push(rbind(comp, r), sprintf("duplicated '%s'", substr(lib_chr(comp$label_text[i]), 1, 30)))
  })
  observeEvent(input$de_expand, {
    i <- cur_i(); comp <- cur(); if (is.na(i) || is.null(comp)) return()
    if (!isTRUE(api$claude_authenticated)) { showNotification("Connect the Editing Tool first (API Configuration > Claude).", type = "warning"); return() }
    keep <- list(label = input$de_label, sub = input$de_sub, items = input$de_items)
    withProgress(message = "The Editing Tool is suggesting items ...", value = 0.4, {
      txt <- tryCatch(api$call_claude(de_expand_prompt(comp, i), max_tokens = 800), error = function(e) { showNotification(app_err_text(e), type = "error"); NULL })
    })
    if (is.null(txt)) return()
    new <- trimws(sub("^[-*0-9.)\\s]+", "", strsplit(txt, "\n", fixed = TRUE)[[1]], perl = TRUE)); new <- new[nzchar(new)]
    edit_modal(i, items_text = paste(c(trimws(keep$items), paste("NEW:", new)), collapse = "\n"))
    updateTextInput(session, "de_label", value = keep$label); updateTextAreaInput(session, "de_sub", value = keep$sub)
    showNotification(sprintf("%d suggestions added, marked NEW: keep, change or delete them, then Apply.", length(new)), type = "message", duration = 6)
  })

  observeEvent(input$de_save, {
    comp <- cur(); if (is.null(comp)) { showNotification("Render a diagram first.", type = "warning"); return() }
    if (pos() <= 1) { showNotification("Nothing changed yet.", type = "warning"); return() }
    if (!isTRUE(api$bq_authenticated)) { showNotification("Connect BigQuery to save versions.", type = "warning"); return() }
    b <- sub("_v[0-9]+$", "", base_id())
    tax <- tryCatch(if (suite == "diagram") api$bq_get_diagram_taxonomy() else api$bq_get_sixsigma_taxonomy(), error = function(e) NULL)
    have <- if (is.data.frame(tax) && "diagram_id" %in% names(tax)) tax$diagram_id else character()
    k <- 2L; while (paste0(b, "_v", k) %in% have) k <- k + 1L
    nid <- paste0(b, "_v", k)
    rows <- comp; rows$diagram_id <- nid; rows$source_diagram_id <- b; rows$created_by <- "edited_in_app"
    rows$title <- ifelse(is.na(rows$title), rows$title, sub("( \\(v[0-9]+\\))?$", sprintf(" (v%d)", k), rows$title))
    rows$id <- NULL; rows$created_at <- NULL
    ok <- tryCatch({ if (suite == "diagram") api$bq_insert_diagram(rows) else api$bq_insert_sixsigma(rows); TRUE },
                   error = function(e) { showNotification(paste("Save failed:", app_err_text(e)), type = "error"); FALSE })
    if (ok) {
      if (suite == "diagram") api$diagram_taxonomy_cache <- NULL else api$sixsigma_taxonomy_cache <- NULL
      showNotification(sprintf("Saved as %s. The original is unchanged.", nid), type = "message", duration = 8)
    }
  })

  observeEvent(input$de_text, {
    comp <- cur(); if (is.null(comp)) return()
    showModal(modalDialog(title = "Text version", size = "l", easyClose = TRUE,
      tags$pre(class = "de-textver", role = "document", style = "white-space:pre-wrap;max-height:60vh;overflow:auto", de_text_version(comp)),
      footer = tagList(tags$button(class = "btn btn-default app-read-aloud", `data-target` = ".de-textver", icon("volume-up"), " Read aloud"), modalButton("Close"))))
  })

  list(start = start)
}
