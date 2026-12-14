# R/utils_std_save.R
# The standard Save bars (same as the Android app's lib/ui/diagram_export.dart):
#   * every visual: HTML, PDF (A4 / Letter / A3 / A5, as many pages as it needs), PowerPoint, PNG, JPG, GIF, TIFF, SVG,
#     plus CSV / Excel of the data behind it and Source where there is some. The picture is always of the WHOLE visual
#     (www/js/bos_save.js), never only the part on the screen.
#   * text, lists and tables: Text, Markdown, Word, and for tables CSV, Excel and an HTML table.
#   * three ways out: Save to folder (the folder chosen once on this computer, "Change folder" on any bar; files go in
#     <Group>/<Section>/<the item's own folders, e.g. Genre/Topic/Book, or the tab>), Save to Google Drive, Download (zip).
# Pieces:
#   std_save_folder() / std_set_save_folder()   the folder (<home>/AteraHub/save_folder.txt)
#   std_build_files(spec, formats, png, page)  the files, from R/utils_save_formats.R
#   std_deliver(...)                           folder / Drive / zip
#   text_save_ui() / text_save_server()        the bar for text, lists and tables (a module)
#   std_bar_ui()                               the Knowledge pages' bar (plain HTML; browser side in www/js/bos_save.js)
#   std_save_head() / std_save_body() / std_save_wire()   page head, hidden pieces and the session wiring (global.R)

STD_VISUAL_FORMATS <- c(html = "HTML", pdf = "PDF", pptx = "PowerPoint", png = "PNG", jpg = "JPG", gif = "GIF", tiff = "TIFF", svg = "SVG",
                        csv = "CSV data", xlsx = "Excel", source = "Source")
STD_TEXT_FORMATS <- c(docx = "Word", md = "Markdown", txt = "Text", csv = "CSV", xlsx = "Excel", html = "HTML table")
STD_PICTURE_FORMATS <- c("pdf", "pptx", "png", "jpg", "gif", "tiff", "svg")

# ------------------------------------------------------------------ the folder on this computer

std_folder_file <- function() file.path(path.expand("~"), "AteraHub", "save_folder.txt")
# Default (like the Android app's <work folder>/Diagrams): <Documents>/AteraHub/Saved. Used at once, without asking;
# change it once in API Settings > Keys Folder > Save folder, or with "Change folder" on any Save bar.
std_default_folder <- function() file.path(path.expand("~"), "AteraHub", "Saved")
std_save_folder <- function(or_default = TRUE) {
  f <- std_folder_file()
  d <- if (file.exists(f)) trimws(readLines(f, n = 1, warn = FALSE)) else ""
  if (length(d) && nzchar(d)) d else if (or_default) std_default_folder() else ""
}
std_set_save_folder <- function(path) {
  dir.create(dirname(std_folder_file()), recursive = TRUE, showWarnings = FALSE)
  writeLines(path, std_folder_file())
}

std_folder_line <- function() tags$div(class = "bos-std-folder",
  icon("folder-open"), " Folder: ", tags$span(class = "bos-save-folder", std_save_folder(TRUE)),
  tags$span(style = "color:#8a94a6", " / Group / Section / item folders"),
  tags$a(href = "#", onclick = "bosChooseFolder(); return false;", style = "margin-left:8px", "Change folder"))

std_pdf_select <- function(id, class = "") tags$span(class = "bos-std-pagewrap", "PDF page: ",
  tags$select(id = id, class = paste("form-control input-sm bos-std-page", class), style = "display:inline-block;width:auto;height:28px;padding:2px 6px",
              lapply(names(SAVE_PDF_PAGES), function(p) tags$option(value = p, selected = if (p == "A4") "selected", p))))

# ------------------------------------------------------------------ the files

# spec: title, subtitle, html (ready page), plot (plotly), data (data.frame), text (Markdown / plain), source = c(ext, text),
#       vector_svg, bg, folders (the item's own folders), text_only (TRUE = text / table bar)
# Returns list(files = list(list(format, ext, bytes)), notes = character()).
std_build_files <- function(spec, formats, png = NULL, page = "A4") {
  out <- list(); notes <- character(0)
  tmp <- tempfile("std"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  png_file <- NULL; img <- NULL
  if (!is.null(png)) {
    img <- magick::image_flatten(magick::image_background(magick::image_read(png), spec$bg %|g|% "white"))
    png_file <- file.path(tmp, "pic.png"); magick::image_write(img, png_file, format = "png")
    png <- readBin(png_file, "raw", file.size(png_file))
  }
  enc <- function(x) charToRaw(enc2utf8(x))
  rd <- function(f) readBin(f, "raw", file.size(f))
  title <- spec$title %|g|% "Visualisation"; sub <- spec$subtitle %|g|% ""; text <- spec$text %|g|% ""; data <- spec$data
  order <- unique(c(names(STD_VISUAL_FORMATS), names(STD_TEXT_FORMATS)))
  for (f in intersect(order, formats)) {
    bytes <- switch(f,
      html = enc(if (isTRUE(spec$text_only)) save_table_html(title, sub, text, data)
                 else if (!is.null(spec$html) && nzchar(spec$html)) spec$html
                 else if (!is.null(spec$plot)) plotly_page_html(spec$plot, title)
                 else diagram_image_page(title, sub, png, data)),
      pdf = { o <- file.path(tmp, "o.pdf"); n <- save_paged_pdf(png_file, o, page, title)
              notes <- c(notes, sprintf("PDF: %s, %d page%s (%d x %d px picture of the whole content).", page, n, if (n == 1) "" else "s",
                                        magick::image_info(img)$width, magick::image_info(img)$height)); rd(o) },
      pptx = { o <- file.path(tmp, "o.pptx"); save_paged_pptx(png_file, o, title); rd(o) },
      png = png,
      jpg = magick::image_write(img, format = "jpeg", quality = 92),
      gif = magick::image_write(img, format = "gif"),
      tiff = magick::image_write(img, format = "tiff", compression = "LZW"),
      svg = enc(if (!is.null(spec$vector_svg)) spec$vector_svg else {
        i <- magick::image_info(img)
        sprintf('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d"><image width="%d" height="%d" xlink:href="data:image/png;base64,%s"/></svg>',
                i$width, i$height, i$width, i$height, i$width, i$height, openssl::base64_encode(png))
      }),
      csv = { x <- save_tables_csv(text, data); if (is.null(x)) { notes <- c(notes, "CSV: there is no table in this content."); NULL } else enc(x) },
      xlsx = { o <- file.path(tmp, "o.xlsx"); if (save_tables_xlsx(o, title, text, data)) rd(o) else { notes <- c(notes, "Excel: there is no table in this content."); NULL } },
      docx = { o <- file.path(tmp, "o.docx"); save_docx(o, title, sub, text, data); rd(o) },
      md = enc(save_markdown(title, sub, text, data)),
      txt = enc(save_plain_text(title, sub, text, data)),
      source = enc(spec$source[2]))
    if (is.null(bytes)) next
    ext <- if (f == "source") spec$source[1] else f
    out[[length(out) + 1]] <- list(format = ext, ext = ext, bytes = bytes)
  }
  list(files = out, notes = notes)
}

# Formats a spec can give.
std_available <- function(spec) {
  has_table <- is.data.frame(spec$data) && nrow(spec$data) > 0
  if (isTRUE(spec$text_only))
    return(c("docx", "md", "txt", if (has_table || length(save_text_tables(spec$text %|g|% ""))) c("csv", "xlsx"), if (has_table) "html"))
  c(if (!isFALSE(spec$pixels)) c("html", STD_PICTURE_FORMATS) else if (!is.null(spec$html) || !is.null(spec$plot)) "html",
    if (has_table) c("csv", "xlsx"), if (length(spec$source) == 2) "source")
}

# ------------------------------------------------------------------ out: folder / Google Drive / zip

# dest: "folder", "drive", "zip". drive_kind: "hub" (API Settings > Google Drive) or "bns" (Drive - Knowledge Saves).
# Returns list(ok, text, link, zip) - zip: the path of the zip to download.
std_deliver <- function(session, files, where, dest, drive_kind = "hub", bns_meta = NULL, also = NULL) {
  if (!length(files)) return(list(ok = FALSE, text = "Nothing to save in the chosen formats."))
  if (dest == "folder") {
    root <- std_save_folder(FALSE)
    if (!nzchar(root)) {                                   # first save: use the default folder and remember it
      root <- std_default_folder(); std_set_save_folder(root)
      try(session$sendCustomMessage("bos-save-folder", list(path = root)), silent = TRUE)
    }
    dir <- do.call(file.path, as.list(c(root, gd_local_folders(where))))
    ok <- dir.create(dir, recursive = TRUE, showWarnings = FALSE) || dir.exists(dir)
    if (!ok) return(list(ok = FALSE, text = paste("The folder could not be made:", dir)))
    paths <- vapply(files, function(f) { p <- file.path(dir, gd_file_name(where, f$ext)); writeBin(f$bytes, p); p }, "")
    for (p in paths) cat(sprintf("[Save] %s (%d bytes)\n", p, file.size(p)))
    return(list(ok = TRUE, text = sprintf("✓ Saved %d file(s) in\n%s\n%s", length(paths), dir, paste0("• ", basename(paths), collapse = "\n"))))
  }
  if (dest == "zip") {
    dir <- tempfile("std_"); dir.create(dir)
    sub <- do.call(file.path, as.list(c(dir, gd_local_folders(where))))
    dir.create(sub, recursive = TRUE, showWarnings = FALSE)
    for (f in files) writeBin(f$bytes, file.path(sub, gd_file_name(where, f$ext)))
    z <- file.path(tempdir(), paste0(gd_slug(where$tab_id, 32), "_", gd_slug(where$diagram), "_", format(where$at, "%Y%m%d_%H%M%S"), ".zip"))
    zip::zipr(z, list.files(dir, full.names = TRUE), recurse = TRUE)
    return(list(ok = TRUE, zip = z, text = sprintf("✓ %d file(s) ready - the download starts now.", length(files))))
  }
  # Google Drive
  if (drive_kind == "bns") {
    E <- BNS_ENV
    if (!isTRUE(tryCatch(E$gd_configured(), error = function(e) FALSE)))
      return(list(ok = FALSE, text = "Google Drive is not set up yet: API Settings > Drive - Knowledge Saves."))
    res <- lapply(files, function(f) {
      m <- bns_meta %||% list(); m$file_name <- paste0(gd_slug(where$diagram), ".", f$ext)
      tryCatch(E$gd_save_export(f$bytes, m, saved_by = E$.gd$account %||% ""), error = function(e) e)
    })
    bad <- Filter(function(r) inherits(r, "error"), res)
    if (length(bad)) return(list(ok = FALSE, text = paste("Not saved to Google Drive:", conditionMessage(bad[[1]]))))
    return(list(ok = TRUE, text = sprintf("✓ Saved %d file(s) to Google Drive:\n%s", length(res), paste0("• ", vapply(res, function(r) r$path %||% "", ""), collapse = "\n")),
                link = res[[1]]$link %||% ""))
  }
  if (!gd_configured(gd_load_settings(), tryCatch(cred_local()$json_path, error = function(e) NA)))
    return(list(ok = FALSE, text = "Google Drive is not set up yet: open API Settings > Google Drive, sign in and choose the folder."))
  res <- tryCatch({
    g <- gd_session_client(session)
    up <- lapply(files, function(f) g$save(where, f$ext, f$bytes))
    note <- ""
    if (isTRUE(g$settings$manifest)) note <- tryCatch({
      g$append_manifest(Map(function(f, u) gd_manifest_row(where, f$format, u, g$settings$device_note), files, up)); paste0("\n", GD_MANIFEST, " updated.")
    }, error = function(e) paste0("\n⚠ Files uploaded, but ", GD_MANIFEST, " was not updated: ", conditionMessage(e)))
    if (is.function(also)) note <- paste0(note, tryCatch({ x <- also(files); if (length(x)) paste0("\n", x) else "" },
                                                        error = function(e) paste0("\n⚠ ", conditionMessage(e))))
    list(up = up, note = note)
  }, error = function(e) e)
  if (inherits(res, "error")) return(list(ok = FALSE, text = paste("Not uploaded:", conditionMessage(res))))
  ul <- gd_session_uploads(session)
  ul(rbind(ul(), data.frame(time = format(Sys.time(), "%H:%M:%S"), tab = where$tab, file = vapply(res$up, `[[`, "", "name"),
                              folder = vapply(res$up, `[[`, "", "path"), link = vapply(res$up, `[[`, "", "link"), stringsAsFactors = FALSE)))
  first <- res$up[[1]]
  list(ok = TRUE, link = first$link %||% "", text = sprintf("✓ Uploaded %d file(s) to Google Drive\nFolder: %s\n%s%s", length(res$up), first$path,
                                                            paste0("• ", vapply(res$up, `[[`, "", "name"), collapse = "\n"), res$note))
}

# ------------------------------------------------------------------ the bar for text, lists and tables (module)

text_save_ui <- function(id, title = "Save") {
  ns <- NS(id)
  tags$div(class = "bos-diagram-save",
    tags$span(class = "bos-ds-title", icon("file-lines"), " ", title),
    checkboxGroupInput(ns("formats"), NULL, choices = setNames(names(STD_TEXT_FORMATS), STD_TEXT_FORMATS), selected = c("docx"), inline = TRUE),
    std_folder_line(),
    actionButton(ns("to_folder"), "Save to folder", icon = icon("floppy-disk"), class = "btn-success"),
    actionButton(ns("to_drive"), "Save to Google Drive", icon = icon("google-drive"), class = "btn-primary"),
    actionButton(ns("to_zip"), "Download (zip)", icon = icon("download"), class = "btn-info"),
    tags$div(style = "display:none", downloadButton(ns("dl"), "download")),
    uiOutput(ns("status")))
}

# spec(): list(title, subtitle, text, data, folders) - read when the user saves. drive: "hub" or "bns".
text_save_server <- function(id, tab_id, spec, drive = "hub") {
  moduleServer(id, function(input, output, session) {
    zip_file <- reactiveVal(NULL)
    status <- function(cls, txt, link = "") output$status <- renderUI(tagList(tags$div(class = paste("bos-ds-status", cls), txt),
      if (nzchar(link)) tags$div(class = "bos-ds-link", tags$a(href = link, target = "_blank", icon("external-link-alt"), " Open in Drive"))))
    run <- function(dest) {
      sp <- tryCatch(spec(), error = function(e) list(ready = FALSE, why = conditionMessage(e)))
      if (isFALSE(sp$ready) || (!nzchar(trimws(sp$text %|g|% "")) && !(is.data.frame(sp$data) && nrow(sp$data))))
        return(status("bos-ds-err", sp$why %|g|% "Nothing to save yet."))
      sp$text_only <- TRUE
      fm <- intersect(input$formats %|g|% character(0), std_available(sp))
      if (!length(fm)) return(status("bos-ds-err", "Choose at least one format (CSV / Excel / HTML table need a table)."))
      b <- tryCatch(std_build_files(sp, fm), error = function(e) e)
      if (inherits(b, "error")) return(status("bos-ds-err", paste("The files could not be made:", conditionMessage(b))))
      where <- diagram_placement(tab_id, sp$title %|g|% "text", path = sp$folders %||% character(0))
      r <- std_deliver(session, b$files, where, dest, drive_kind = drive,
                       bns_meta = if (drive == "bns") list(group = where$group, tab = where$tab, title = sp$title %|g|% "text") else NULL)
      if (isTRUE(r$choose)) session$sendCustomMessage("bos-choose-folder", list())
      if (!is.null(r$zip)) { zip_file(r$zip); session$sendCustomMessage("bos-download", list(id = session$ns("dl"))) }
      status(if (isTRUE(r$ok)) "bos-ds-ok" else "bos-ds-err", paste(c(r$text, b$notes), collapse = "\n"), r$link %||% "")
    }
    observeEvent(input$to_folder, run("folder"))
    observeEvent(input$to_drive, run("drive"))
    observeEvent(input$to_zip, run("zip"))
    output$dl <- downloadHandler(filename = function() basename(zip_file() %|g|% "saved.zip"),
                                 content = function(file) file.copy(zip_file(), file, overwrite = TRUE), contentType = "application/zip")
    outputOptions(output, "dl", suspendWhenHidden = FALSE)
  })
}

# ------------------------------------------------------------------ the Knowledge pages' bar (browser side: bos_save.js)

std_bar_ui <- function(target_id, title = "Save visualisation") {
  bar <- paste0(target_id, "_stdbar")
  fm <- c("html", STD_PICTURE_FORMATS)
  defaults <- tryCatch(intersect(gd_load_settings()$default_formats, fm), error = function(e) character(0)) %|g|% c("html", "pdf", "png")
  tags$div(id = bar, class = "bos-diagram-save bos-std-bar",
    tags$span(class = "bos-ds-title", icon("save"), " ", title),
    tags$div(lapply(fm, function(f) tags$label(class = "checkbox-inline",
      tags$input(type = "checkbox", class = "bos-std-fmt", value = f, checked = if (f %in% defaults) "checked"), STD_VISUAL_FORMATS[[f]]))),
    std_pdf_select(paste0(bar, "_page")),
    std_folder_line(),
    tags$button(type = "button", class = "btn btn-success", onclick = sprintf("bosStdSave('%s','%s','folder')", bar, target_id), icon("floppy-disk"), " Save to folder"),
    tags$button(type = "button", class = "btn btn-primary", onclick = sprintf("bosStdSave('%s','%s','drive')", bar, target_id), icon("google-drive"), " Save to Google Drive"),
    tags$button(type = "button", class = "btn btn-info", onclick = sprintf("bosStdSave('%s','%s','zip')", bar, target_id), icon("download"), " Download (zip)"),
    tags$div(class = "bos-std-status"),
    tags$script(HTML(sprintf("setTimeout(function(){ if (window.bosStdRestore) bosStdRestore('%s'); }, 0);", bar))))
}

# ------------------------------------------------------------------ page pieces + session wiring

std_save_head <- function() tagList(
  tags$script(src = "js/bos_save.js"),
  tags$style(HTML("
    .bos-std-folder { font-size: 12.5px; color: #5b6475; margin: 4px 0 6px; }
    .bos-std-pagewrap { font-size: 12.5px; margin-right: 10px; }
    .bos-std-status { margin-top: 6px; white-space: pre-wrap; font-size: 12.5px; }
    .bos-std-bar .checkbox-inline { margin: 0 10px 4px 0; padding-left: 18px; }
  ")))

std_save_body <- function() tags$div(style = "position:absolute; left:-10000px; width:1px; height:1px; overflow:hidden;",
  shinyFiles::shinyDirButton("bos_save_dir", "Choose the save folder", "Folder for saved files (Group / Section / item folders go inside it)"),
  downloadButton("bos_std_dl", "download"))

std_save_wire <- function(input, output, session) {
  roots <- c("Home (AteraHub)" = file.path(path.expand("~"), "AteraHub"), get_volume_roots())
  roots <- roots[vapply(roots, function(r) { dir.create(r, recursive = TRUE, showWarnings = FALSE); dir.exists(r) }, TRUE)]
  shinyFiles::shinyDirChoose(input, "bos_save_dir", roots = roots, session = session)
  observeEvent(input$bos_save_dir, {
    p <- tryCatch(shinyFiles::parseDirPath(roots, input$bos_save_dir), error = function(e) character(0))
    if (length(p) && nzchar(p)) {
      std_set_save_folder(as.character(p))
      session$sendCustomMessage("bos-save-folder", list(path = as.character(p)))
      showNotification(paste("Files will be saved in", p), type = "message")
    }
  })
  std_zip <- reactiveVal(NULL)
  output$bos_std_dl <- downloadHandler(filename = function() basename(std_zip() %|g|% "saved.zip"),
                                       content = function(file) file.copy(std_zip(), file, overwrite = TRUE), contentType = "application/zip")
  outputOptions(output, "bos_std_dl", suspendWhenHidden = FALSE)
  # the Knowledge pages' bars (bosStdSave in www/js/bos_save.js)
  observeEvent(input$bos_std_job, {
    j <- input$bos_std_job
    say <- function(cls, txt) session$sendCustomMessage("bos-std-status", list(bar = j$bar, cls = cls, text = txt))
    png <- if (nzchar(j$png %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$png)) else NULL
    folders <- strsplit(j$path %||% "", "|", fixed = TRUE)[[1]]
    spec <- list(title = j$title %|g|% "Visualisation", html = j$html %||% "", text = j$md %||% "", bg = "#ffffff")
    b <- tryCatch(std_build_files(spec, unlist(j$formats), png, j$page %|g|% "A4"), error = function(e) e)
    if (inherits(b, "error")) return(say("bos-ds-err", paste("The files could not be made:", conditionMessage(b))))
    where <- diagram_placement(j$module %|g|% "knowledge", spec$title, path = folders[nzchar(trimws(folders))])
    meta <- j$meta %||% list(); meta$title <- spec$title
    if (!nzchar(meta$group %||% "")) meta$group <- where$group
    if (!nzchar(meta$tab %||% "")) meta$tab <- where$tab
    r <- std_deliver(session, b$files, where, j$dest, drive_kind = "bns", bns_meta = meta)
    if (isTRUE(r$choose)) session$sendCustomMessage("bos-choose-folder", list())
    if (!is.null(r$zip)) { std_zip(r$zip); session$sendCustomMessage("bos-download", list(id = "bos_std_dl")) }
    say(if (isTRUE(r$ok)) "bos-ds-ok" else "bos-ds-err", paste(c(r$text, b$notes), collapse = "\n"))
  })
}

# The item's own folders from the metadata lines at the top of a generated text ("Genre: ...", "Category: ...",
# "Domain: ...", "Topic: ...", then "Book: ..." / "Title: ..."), e.g. Book Summaries -> Genre / Topic / Book.
save_text_folders <- function(text) {
  lines <- head(strsplit(text %|g|% "", "\n", fixed = TRUE)[[1]], 40)
  get <- function(keys) {
    for (k in keys) {
      m <- regmatches(lines, regexpr(sprintf("(?i)^\\s*[*#_ ]*%s\\s*[*_]*\\s*[:=]\\s*(.+)$", k), lines, perl = TRUE))
      if (length(m)) { v <- trimws(gsub("[*_]+", "", sub("^[^:=]*[:=]", "", m[1]))); if (nzchar(v)) return(v) }
    }
    ""
  }
  x <- c(get(c("genre", "category")), get("domain"), get("topic"), get(c("book_name", "book", "title", "table_title", "map_title", "graph_title", "diagram_title")))
  x <- x[nzchar(x)]
  if (length(x) < 2) character(0) else unname(x)
}
