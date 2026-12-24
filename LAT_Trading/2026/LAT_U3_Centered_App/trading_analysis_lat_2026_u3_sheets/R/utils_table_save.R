# R/utils_table_save.R - the save bar on EVERY table of the app, as on the phone (KTable / TextSaveBar): each table output gets the
# formats to tick (CSV, Excel, PDF, HTML, Word, Markdown, Text; remembered in prefs.json) and one Save button that downloads
# every row and column (not only the rows shown), one file per format, or a zip when several are ticked.
# The modules use save_DTOutput / save_renderDT / save_dataTableOutput / save_renderDataTable / save_tableOutput /
# save_renderTable in place of the DT / shiny functions of the same names (same arguments); the render side records the data
# shown and registers the download for that output, so no module needs its own download code.
tsv_formats <- c("CSV", "Excel", "PDF", "HTML", "Word", "Markdown", "Text")

# the data frame behind what a render function returned (a DT widget keeps it in x$data)
tsv_data <- function(v) { if (is.null(v)) return(NULL)
  if (inherits(v, "datatables") || inherits(v, "htmlwidget")) v <- v$x$data %||% NULL
  if (is.matrix(v)) v <- as.data.frame(v, stringsAsFactors = FALSE)
  if (!is.data.frame(v)) return(NULL)
  v <- as.data.frame(v, stringsAsFactors = FALSE, check.names = FALSE)
  for (k in names(v)) { x <- v[[k]]; if (is.factor(x)) x <- as.character(x); if (inherits(x, "POSIXt")) v[[k]] <- format(x, "%Y-%m-%d %H:%M:%S") else if (inherits(x, "Date")) v[[k]] <- format(x, "%Y-%m-%d")
    else if (is.character(x)) v[[k]] <- gsub("<[^>]+>", "", x) else v[[k]] <- x }   # HTML in cells (badges, links) saved as its text
  v }
# a title from the output id: "ns-cc_trades_tbl" -> "cc trades tbl"
tsv_title <- function(id) { b <- sub("^.*-", "", id); b <- gsub("_+", " ", sub("(_?(tbl|table|dt|out))$", "", b)); b <- trimws(b); if (!nzchar(b)) "Table" else paste0(toupper(substring(b, 1, 1)), substring(b, 2)) }
# the files for one table in the chosen formats (one file, or a zip of all of them)
tsv_write <- function(df, title, formats, file, tab = "") {
  formats <- intersect(formats %||% "CSV", tsv_formats); if (!length(formats)) formats <- "CSV"
  d <- vis_doc(title, list(vis_text(sprintf("%s%d rows, %d columns. Saved %s.", if (nzchar(tab)) paste0(tab, ". ") else "", nrow(df), ncol(df), vis_stamp())), vis_table(title, df)))
  tmp <- tempfile("tsv"); fs <- vis_save_formats(d, formats, tmp, title)
  if (length(fs) == 1) { file.copy(fs, file, overwrite = TRUE); return(invisible(file)) }
  zip::zipr(file, fs); invisible(file) }
tsv_filename <- function(title, formats) { formats <- intersect(formats %||% "CSV", tsv_formats); if (!length(formats)) formats <- "CSV"
  paste0(vis_file_base(title), if (length(formats) == 1) paste0(".", vis_ext[[formats]]) else ".zip") }

# ---- UI: the table, then its save bar ------------------------------------------------------------------------------------
tsv_bar_ui <- function(outputId) {
  sel <- tryCatch(app_prefs()$save_formats, error = function(e) c("CSV", "Excel", "PDF", "HTML"))
  shiny::tags$div(class = "tsv-bar", style = "display:flex; flex-wrap:wrap; align-items:center; gap:6px; margin:4px 0 10px 0; font-size:12px;",
    shiny::tags$span(style = "color:#008A82; font-weight:700;", shiny::icon("floppy-disk"), " Save this table:"),
    shiny::tags$div(style = "min-width:260px; flex:1;", shiny::selectizeInput(paste0(outputId, "__fmt"), NULL, choices = tsv_formats, selected = intersect(sel, tsv_formats), multiple = TRUE, width = "100%",
      options = list(plugins = list("remove_button")))),
    shiny::downloadButton(paste0(outputId, "__save"), "Save", class = "btn-sm", style = "background:#008A82; color:#fff; border:none;")) }
tsv_wrap <- function(widget, outputId) shiny::tagList(widget, tsv_bar_ui(outputId))
save_DTOutput <- function(outputId, ...) tsv_wrap(DT::DTOutput(outputId, ...), outputId)
save_dataTableOutput <- function(outputId, ...) tsv_wrap(DT::dataTableOutput(outputId, ...), outputId)
save_tableOutput <- function(outputId, ...) tsv_wrap(shiny::tableOutput(outputId, ...), outputId)

# ---- server: record the data shown and register the Save download for this output (once per output) ----------------------
tsv_register <- function(v) {
  sess <- shiny::getDefaultReactiveDomain(); if (is.null(sess)) return(invisible(v))
  info <- tryCatch(shiny::getCurrentOutputInfo(), error = function(e) NULL); id <- info$name; if (is.null(id) || !nzchar(id)) return(invisible(v))
  root <- sess$rootScope(); if (is.null(root$userData$tsv)) root$userData$tsv <- new.env(parent = emptyenv())
  assign(id, tsv_data(v), envir = root$userData$tsv)
  reg <- paste0(".reg_", id)
  if (!exists(reg, envir = root$userData$tsv, inherits = FALSE)) { assign(reg, TRUE, envir = root$userData$tsv); title <- tsv_title(id)
    fmts <- function() shiny::isolate(root$input[[paste0(id, "__fmt")]]) %||% "CSV"
    root$output[[paste0(id, "__save")]] <- shiny::downloadHandler(filename = function() tsv_filename(title, fmts()),
      content = function(file) { df <- get0(id, envir = root$userData$tsv, inherits = FALSE)
        if (is.null(df)) df <- data.frame(Message = "This table is empty.", stringsAsFactors = FALSE)
        tab <- tryCatch(shiny::isolate(root$input$sidebar_menu) %||% "", error = function(e) "")
        tryCatch(app_prefs_set(save_formats = as.list(fmts())), error = function(e) NULL)
        tsv_write(df, title, fmts(), file, tab); cat(sprintf("[Save] table '%s': %d rows saved as %s\n", title, nrow(df), paste(fmts(), collapse = ", "))) }) }
  invisible(v) }
# render wrappers: evaluate the module's expression as before, record it, return it unchanged
.tsv_render <- function(render, expr, env, ...) { f <- eval(call("function", as.pairlist(alist()), expr), env)
  render({ v <- f(); tsv_register(v); v }, ...) }
save_renderDT <- function(expr, ..., env = parent.frame(), quoted = FALSE) { if (!quoted) expr <- substitute(expr); .tsv_render(DT::renderDT, expr, env, ...) }
save_renderDataTable <- function(expr, ..., env = parent.frame(), quoted = FALSE) { if (!quoted) expr <- substitute(expr); .tsv_render(DT::renderDataTable, expr, env, ...) }
save_renderTable <- function(expr, ..., env = parent.frame(), quoted = FALSE) { if (!quoted) expr <- substitute(expr); .tsv_render(shiny::renderTable, expr, env, ...) }
