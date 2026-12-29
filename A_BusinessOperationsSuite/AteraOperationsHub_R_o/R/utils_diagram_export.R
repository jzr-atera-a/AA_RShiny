# R/utils_diagram_export.R
# "Save diagram" bar for every tab that shows a diagram (now the standard Save bar of R/utils_std_save.R): tick formats,
# then "Save to folder", "Save to Google Drive" or "Download (zip)". The picture is taken in the browser (www/js/bos_diagram.js) and turned into the other
# formats here with magick. Drive placement: <app folder>/<Group>/<Section>/<Tab>/<YYYY>/<YYYY-MM>/... (R/utils_gdrive.R)
#
# Use in a module:
#   UI:     diagram_save_ui(ns("save_chart"), formats = c("html", "pdf", "png", "jpg", "gif", "tiff", "svg", "csv"))
#   server: diagram_save_server("save_chart", tab_id = "analytics", target = session$ns("wordPlot"), kind = "plotly",
#                               spec = function() list(title = "Word Count", plot = p, data = df))
# spec() returns: title, subtitle, plot (a plotly object: its HTML is the interactive chart), html (a ready page),
# data (data.frame: CSV + table in the image page), source = c(ext, text), vector_svg (real SVG text), bg (colour behind
# an HTML capture), ready (FALSE = nothing to save yet, with `why`).

DIAGRAM_FORMATS <- c(html = "HTML", pdf = "PDF", png = "PNG", jpg = "JPG", gif = "GIF", tiff = "TIFF", svg = "SVG", csv = "CSV data", source = "Source")
DIAGRAM_IMAGE_FORMATS <- c("pdf", "png", "jpg", "gif", "tiff", "svg")

# js + css for the bar; added once to the page head (global.R)
diagram_export_head <- function() tagList(
  tags$script(src = hub_v("js/bos_diagram.js")),
  tags$style(HTML("
    .bos-diagram-save { margin-top: 10px; padding: 10px 12px; border: 1px solid #b2dfdb; border-left: 4px solid #008A82; border-radius: 8px; background: #f8fafa; }
    .bos-diagram-save .bos-ds-title { font-weight: 600; margin-bottom: 4px; display: block; color: #002C3C; }
    .bos-diagram-save .bos-ds-link { margin-top: 4px; }
    .bos-gd-example pre { white-space: pre-wrap; word-break: break-all; }
    .bos-diagram-save .checkbox-inline { margin-right: 10px; }
    .bos-diagram-save .btn { margin: 4px 6px 4px 0; }
    .bos-diagram-save .bos-ds-status { margin-top: 6px; white-space: pre-wrap; font-size: 12.5px; }
    .bos-ds-ok { color: #00796b; } .bos-ds-err { color: #c0392b; } .bos-ds-busy { color: #b9770e; }
  ")))

# The standard Save bar (R/utils_std_save.R): every picture format, PowerPoint, PDF page size, the data as CSV / Excel,
# and Save to folder / Google Drive / Download (zip). `formats` only says whether the tab has data ("csv") and source code.
# palette_target: the id of a visual the palette bar may re-colour (the canvases); NULL = footer only
diagram_save_ui <- function(id, formats = c("html", DIAGRAM_IMAGE_FORMATS), title = "Save diagram", palette_target = NULL, grid = FALSE) {
  ns <- NS(id)
  offered <- c("html", STD_PICTURE_FORMATS, if ("csv" %in% formats) c("csv", "xlsx"), if ("source" %in% formats) "source")
  defaults <- tryCatch(gd_load_settings()$default_formats, error = function(e) c("html", "pdf", "png")) %|g|% c("html", "pdf", "png")
  selected <- intersect(c(defaults, "csv", "source"), offered)
  if (isTRUE(grid)) return(tagList(   # 1.4.48 standard layout: the same controls and ids, labels in one column (as std_bar_ui)
    if (is.null(palette_target)) std_look_ui(ns("look"), palette = FALSE, grid = TRUE) else std_look_ui(palette_target, palette = TRUE, grid = TRUE),
    tags$div(class = "bos-diagram-save hub-sub",
      tags$div(class = "hub-sub-hd", role = "button", tabindex = "0", `aria-expanded` = "true",
        tags$i(class = "fa fa-chevron-down hub-chev", `aria-hidden` = "true"), icon("save"), tags$span(" ", title)),
      tags$div(class = "hub-sub-bd hub-kv",
        std_kv("Formats", checkboxGroupInput(ns("formats"), NULL, choices = setNames(offered, STD_VISUAL_FORMATS[offered]), selected = selected, inline = TRUE)),
        std_kv("PDF page", selectInput(ns("page"), NULL, choices = names(SAVE_PDF_PAGES), selected = "A4", width = "110px")),
        std_kv("Folder", std_folder_line()),
        std_kv("", actionButton(ns("to_folder"), "Save to folder", icon = icon("floppy-disk"), class = "btn-success"),
          actionButton(ns("to_drive"), "Save to Google Drive", icon = icon("google-drive"), class = "btn-primary"),
          actionButton(ns("to_zip"), "Download (zip)", icon = icon("download"), class = "btn-info")),
        tags$div(style = "display:none", downloadButton(ns("dl"), "download")),
        tags$div(style = "grid-column:1 / -1", uiOutput(ns("status")))))))
  tagList(if (is.null(palette_target)) std_look_ui(ns("look"), palette = FALSE) else std_look_ui(palette_target, palette = TRUE), tags$div(class = "bos-diagram-save",
    tags$span(class = "bos-ds-title", icon("save"), " ", title),
    checkboxGroupInput(ns("formats"), NULL, choices = setNames(offered, STD_VISUAL_FORMATS[offered]), selected = selected, inline = TRUE),
    selectInput(ns("page"), "PDF page size", choices = names(SAVE_PDF_PAGES), selected = "A4", width = "140px"),
    std_folder_line(),
    actionButton(ns("to_folder"), "Save to folder", icon = icon("floppy-disk"), class = "btn-success"),
    actionButton(ns("to_drive"), "Save to Google Drive", icon = icon("google-drive"), class = "btn-primary"),
    actionButton(ns("to_zip"), "Download (zip)", icon = icon("download"), class = "btn-info"),
    tags$div(style = "display:none", downloadButton(ns("dl"), "download")),
    uiOutput(ns("status"))))
}

# Group / Section / Tab names of a module, from the registry (they become the folder names).
# 1.4.46/1.4.47: the Technical Designs groups shown inside one tab keep the folders they had as their own tabs
# (Technical Designs / Architectures & Patterns / ML / GenAI ...), so files keep going where they went before.
DIAGRAM_WRAPPED_TABS <- list(
  techdesign_ml = c("techdesign_arch", "ML / GenAI"), techdesign_data = c("techdesign_arch", "Data Processing"),
  techdesign_patterns = c("techdesign_arch", "Software Patterns"),
  techdesign_soc_influence = c("techdesign_social", "Influencing"), techdesign_soc_romantic = c("techdesign_social", "Romantic"),
  techdesign_soc_business = c("techdesign_social", "Business"), techdesign_soc_investors = c("techdesign_social", "Investors"),
  techdesign_soc_collab = c("techdesign_social", "Collaborators"),
  # 1.4.49: the tabs shown inside Mind Maps & Knowledge Graphs save to Knowledge & Library / Mind Maps & Knowledge Graphs (were "Other")
  generate_mindmap = c("maps_generate", "Mind Map"), message_hierarchy = c("maps_generate", "Message Hierarchy"),
  generate_kg = c("maps_generate", "Knowledge Graph"), edit_mindmap = c("maps_edit", "Mind Map"), edit_kg = c("maps_edit", "Knowledge Graph"),
  visualize_mindmap = c("maps_view", "Mind Map"), visualize_kg_d3 = c("maps_view", "Knowledge Graph"),
  visualize_kg_cytoscape = c("maps_view", "Knowledge Graph"))
diagram_placement <- function(tab_id, diagram, at = Sys.time(), path = character(0), type = NULL) {
  reg <- if (exists("loader")) loader$registry else NULL
  group <- "Other"; section <- ""; tab <- tab_id
  w <- DIAGRAM_WRAPPED_TABS[[tab_id]]
  if (!is.null(reg) && !is.null(w)) for (g in reg$groups) if (w[1] %in% unlist(g$modules)) {
    group <- g$label; section <- g$label; tab <- w[2]
    for (sc in g$sections) if (w[1] %in% unlist(sc$modules)) section <- sc$label
    return(gd_placement(group, section, tab, tab_id, diagram, at, path, type))
  }
  if (!is.null(reg)) for (g in reg$groups) if (tab_id %in% unlist(g$modules)) {
    group <- g$label; section <- g$label
    tab <- reg$modules[[tab_id]]$label %|g|% tab_id
    for (sc in g$sections) if (tab_id %in% unlist(sc$modules)) {
      section <- sc$label
      tab <- sc$tab_labels[[tab_id]] %|g|% tab
    }
  }
  gd_placement(group, section, tab, tab_id, diagram, at, path, type)
}

# Drive client for this browser session (rebuilt when the settings file changes).
gd_session_client <- function(session) {
  s <- gd_load_settings()
  sa <- tryCatch(cred_local()$json_path, error = function(e) NA)
  key <- paste(unlist(s[c("auth_mode", "client_id", "refresh_token", "key_file", "impersonate", "root_folder", "app_folder", "by_date", "by_format")]), sa, collapse = "|")
  ud <- session$userData
  if (is.null(ud$gdrive) || !identical(ud$gdrive_key, key)) {
    ud$gdrive <- GDrive$new(s, sa_path = sa)
    ud$gdrive_key <- key
  } else ud$gdrive$settings <- s
  ud$gdrive
}

# list of uploads made in this session (shown in API Settings > Google Drive)
gd_session_uploads <- function(session) {
  if (is.null(session$userData$gdrive_uploads)) session$userData$gdrive_uploads <- reactiveVal(data.frame(
    time = character(0), tab = character(0), file = character(0), folder = character(0), link = character(0), stringsAsFactors = FALSE))
  session$userData$gdrive_uploads
}

# ------------------------------------------------------------------ formats

diagram_png_raw <- function(data_url) openssl::base64_decode(sub("^data:image/png;base64,", "", data_url))

plotly_page_html <- function(p, title) {
  b <- plotly::plotly_build(p)$x
  fig <- list(data = b$data, layout = b$layout, config = list(responsive = TRUE, displaylogo = FALSE))
  json <- tryCatch(getFromNamespace("to_JSON", "plotly")(fig),
                   error = function(e) jsonlite::toJSON(fig, auto_unbox = TRUE, force = TRUE, null = "null", na = "null", digits = NA))
  paste0('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
         '<title>', htmltools::htmlEscape(title), '</title><script src="https://cdn.plot.ly/plotly-2.35.2.min.js"></script>',
         '<style>body{font-family:system-ui,Segoe UI,Roboto,sans-serif;margin:20px}#p{width:100%;height:80vh}</style></head><body>',
         '<h2>', htmltools::htmlEscape(title), '</h2><div id="p"></div><script>var fig=', json,
         ';Plotly.newPlot("p",fig.data,fig.layout||{},fig.config||{});</script></body></html>')
}

diagram_image_page <- function(title, subtitle, png, data = NULL) {
  tbl <- ""
  if (is.data.frame(data) && nrow(data)) {
    esc <- htmltools::htmlEscape
    tbl <- paste0("<table><thead><tr>", paste0("<th>", esc(names(data)), "</th>", collapse = ""), "</tr></thead><tbody>",
                  paste0(apply(data, 1, function(r) paste0("<tr>", paste0("<td>", esc(ifelse(is.na(r), "", as.character(r))), "</td>", collapse = ""), "</tr>")), collapse = ""),
                  "</tbody></table>")
  }
  paste0('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>',
         htmltools::htmlEscape(title), '</title><style>body{font-family:system-ui,Segoe UI,Roboto,sans-serif;margin:24px;color:#1d2433}',
         'img{max-width:100%;height:auto;border:1px solid #dde2ea;border-radius:8px}table{border-collapse:collapse;margin-top:20px;font-size:13px}',
         'th,td{border:1px solid #dde2ea;padding:5px 9px;text-align:left;vertical-align:top}th{background:#f2f4f8}footer{margin-top:20px;color:#8a93a5;font-size:12px}</style></head><body>',
         '<h1>', htmltools::htmlEscape(title), '</h1>', if (nzchar(subtitle %|g|% "")) paste0('<p>', htmltools::htmlEscape(subtitle), '</p>') else "",
         # the saved picture page has the same left-right slider as every saved page (owner, 20 Dec 2026), plus a size control
         '<div class="bos-ctl" style="position:sticky;top:0;z-index:50;display:flex;gap:18px;align-items:center;margin:0 0 12px;padding:10px 14px;background:#f2f8f8;border:1px solid #d7e5e5;border-radius:10px;font:13px system-ui,Segoe UI,Roboto,sans-serif;color:#002C3C">',
         '<label style="display:flex;gap:8px;align-items:center;font-weight:600">Size <input id="bosZ" type="range" min="50" max="300" step="10" value="100" style="width:200px;accent-color:#008A82"><output id="bosZv">fit</output></label>',
         '<label style="display:flex;gap:8px;align-items:center;font-weight:600">Scroll left - right <input id="bosSx" type="range" min="0" max="100" value="0" style="width:230px;accent-color:#008A82"></label></div>',
         '<style>@media print{.bos-ctl{display:none}#bosScroll{overflow:visible}}</style>',
         '<div id="bosScroll" style="overflow-x:auto;max-width:100%"><img id="bosImg" alt="', htmltools::htmlEscape(title), '" src="data:image/png;base64,', openssl::base64_encode(png), '"></div>', tbl,
         '<script>(function(){var z=document.getElementById("bosZ"),zv=document.getElementById("bosZv"),sx=document.getElementById("bosSx"),b=document.getElementById("bosScroll"),im=document.getElementById("bosImg");',
         'function sync(){var m=Math.max(0,b.scrollWidth-b.clientWidth);sx.max=m;sx.disabled=m<1;b.scrollLeft=+sx.value;}',
         'function size(){if(+z.value===100){im.style.maxWidth="100%";im.style.width="";zv.textContent="fit";}else{im.style.maxWidth="none";im.style.width=(b.clientWidth*z.value/100)+"px";zv.textContent=z.value+"%";}setTimeout(sync,0);}',
         'z.addEventListener("input",size);sx.addEventListener("input",function(){b.scrollLeft=+sx.value;});b.addEventListener("scroll",function(){sx.value=b.scrollLeft;});window.addEventListener("resize",size);im.addEventListener("load",size);size();})();</script>',
         '</body></html>')   # no "Atera Operations Hub - <date>" line (owner, 14 Dec 2026): only the chosen footer
}

diagram_pdf <- function(img) {
  # 1.4.56 (owner 26 Dec 2026): portrait A4, full page width, from the top, continued on the next page - like every other save
  out <- tryCatch({ pf <- tempfile(fileext = ".png"); of <- tempfile(fileext = ".pdf"); magick::image_write(img, pf, format = "png")
    save_paged_pdf(pf, of, "A4"); r <- readBin(of, "raw", file.size(of)); unlink(c(pf, of)); r }, error = function(e) NULL)
  if (!is.null(out)) return(out)
  info <- magick::image_info(img)
  landscape <- info$width > info$height
  pw <- if (landscape) 1754 else 1240; ph <- if (landscape) 1240 else 1754   # A4 at 150 dpi
  m <- 60
  fit <- magick::image_resize(img, sprintf("%dx%d", pw - 2 * m, ph - 2 * m))
  page <- magick::image_composite(magick::image_blank(pw, ph, "white"), fit, gravity = "center")
  out <- tryCatch(magick::image_write(page, format = "pdf", density = "150x150", compression = "Zip"), error = function(e) NULL)   # lossless, ~10x smaller
  if (is.null(out)) {   # fall back to R's own pdf device
    f <- tempfile(fileext = ".pdf")
    grDevices::pdf(f, width = pw / 150, height = ph / 150); graphics::par(mar = c(0, 0, 0, 0))
    graphics::plot.new(); graphics::rasterImage(save_raster(page), 0, 0, 1, 1); grDevices::dev.off()
    out <- readBin(f, "raw", file.size(f)); unlink(f)
  }
  out
}

# Builds list(list(format, ext, bytes), ...) for the chosen formats.
diagram_build_files <- function(spec, formats, png = NULL) {
  out <- list()
  img <- NULL
  if (!is.null(png)) img <- magick::image_flatten(magick::image_background(magick::image_read(png), spec$bg %|g|% "white"))
  enc <- function(x) charToRaw(enc2utf8(x))
  for (f in intersect(names(DIAGRAM_FORMATS), formats)) {
    bytes <- switch(f,
      html = enc(hub_inline_fa(if (!is.null(spec$html)) spec$html
                 else if (!is.null(spec$plot)) plotly_page_html(spec$plot, spec$title)
                 else diagram_image_page(spec$title, spec$subtitle, png, spec$data))),
      pdf = diagram_pdf(img),
      png = png,
      jpg = magick::image_write(img, format = "jpeg", quality = 92),
      gif = magick::image_write(img, format = "gif"),
      tiff = magick::image_write(img, format = "tiff", compression = "LZW"),
      svg = enc(if (!is.null(spec$vector_svg)) spec$vector_svg else {
        i <- magick::image_info(img)
        sprintf('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d"><image width="%d" height="%d" xlink:href="data:image/png;base64,%s"/></svg>',
                i$width, i$height, i$width, i$height, i$width, i$height, openssl::base64_encode(png))
      }),
      csv = enc(paste0(paste(utils::capture.output(utils::write.csv(spec$data, row.names = FALSE)), collapse = "\n"), "\n")),
      source = enc(spec$source[2]))
    ext <- if (f == "source") spec$source[1] else f
    out[[length(out) + 1]] <- list(format = if (f == "source") spec$source[1] else f, ext = ext, bytes = bytes)
  }
  out
}

# Which formats this diagram can give right now.
diagram_available <- function(spec) {
  has_pixels <- !isFALSE(spec$pixels)
  c(if (has_pixels) c("html", DIAGRAM_IMAGE_FORMATS) else if (!is.null(spec$html) || !is.null(spec$plot)) "html",
    if (is.data.frame(spec$data) && nrow(spec$data)) "csv",
    if (length(spec$source) == 2) "source")
}

# ------------------------------------------------------------------ server

# also: optional function(files) run after a successful "Save to Google Drive"; returns a note line (or NULL).
#       Funding Programmes uses it to put the same files in CollaborationPlanning's Country/Category/Topic folders.
# spec() may also give `folders` (the item's own folders, e.g. the canvas title) and `text`.
diagram_save_server <- function(id, tab_id, target, kind = c("plotly", "html"), spec, also = NULL) {
  kind <- match.arg(kind)
  moduleServer(id, function(input, output, session) {
    pending <- reactiveVal(NULL)   # list(action, nonce, formats, spec)
    zip_file <- reactiveVal(NULL)
    status <- function(cls, txt, link = "", open = "") {
      if (nzchar(open %||% "")) session$sendCustomMessage("bos-open-persist", list(target = target, open = open, text = txt))   # 1.4.52
      output$status <- renderUI(tagList(tags$div(class = paste("bos-ds-status", cls), txt), HTML(open %||% ""),
      if (nzchar(link %||% "")) tags$div(class = "bos-ds-link", tags$a(href = link, target = "_blank", icon("external-link-alt"), " Open in Drive")))) }

    # formats / done: used by "Save, draw & export" (R/utils_upload_gate.R) - fixed formats, and done(ok, text) at the end
    start <- function(action, formats = NULL, done = NULL) {
      fail <- function(txt) { status("bos-ds-err", txt); if (is.function(done)) done(FALSE, txt); invisible() }
      sp <- tryCatch(spec(), error = function(e) list(ready = FALSE, why = conditionMessage(e)))
      if (isFALSE(sp$ready)) return(fail(sp$why %|g|% "Nothing to save yet."))
      fm <- intersect(formats %||% input$formats %|g|% character(0), std_available(sp))
      if (!length(fm)) return(fail("Choose at least one format."))
      need_png <- any(fm %in% STD_PICTURE_FORMATS) || ("html" %in% fm && is.null(sp$html) && is.null(sp$plot))
      job <- list(action = action, nonce = paste0(as.numeric(Sys.time()), sample.int(1e6, 1)), formats = fm, spec = sp, page = input$page %|g|% "A4", done = done)
      if (need_png) {
        pending(job)
        status("bos-ds-busy", "Taking the picture of the whole diagram...")
        session$sendCustomMessage("bos-capture", list(target = target, kind = kind, input = session$ns("captured"), nonce = job$nonce, bg = sp$bg %|g|% "#ffffff", paletted = isTRUE(sp$paletted)))
      } else finish(job, NULL)
    }

    finish <- function(job, png, brand = NULL) {
      b <- tryCatch(std_build_files(job$spec, job$formats, png, job$page, brand = brand), error = function(e) e)
      if (inherits(b, "error")) { txt <- paste("The files could not be made:", conditionMessage(b)); status("bos-ds-err", txt); if (is.function(job$done)) job$done(FALSE, txt); return() }
      where <- diagram_placement(tab_id, job$spec$title, path = job$spec$folders %||% character(0))
      r <- tryCatch(std_deliver(session, b$files, where, job$action, drive_kind = "hub", also = also),
                    error = function(e) list(ok = FALSE, text = paste("Saving failed:", conditionMessage(e))))
      if (isTRUE(r$choose)) session$sendCustomMessage("bos-choose-folder", list())
      if (!is.null(r$zip)) { zip_file(r$zip); session$sendCustomMessage("bos-download", list(id = session$ns("dl"))) }
      status(if (isTRUE(r$ok)) "bos-ds-ok" else "bos-ds-err", paste(c(r$text, b$notes), collapse = "\n"), r$link, r$open)
      if (is.function(job$done)) job$done(isTRUE(r$ok), structure(paste(c(r$text, b$notes), collapse = "\n"), open = r$open))
    }

    observeEvent(input$to_folder, start("folder"))
    observeEvent(input$to_drive, start("drive"))
    observeEvent(input$to_zip, start("zip"))
    observeEvent(input$captured, {
      job <- pending(); m <- input$captured
      if (is.null(job) || !identical(m$nonce, job$nonce)) return()
      pending(NULL)
      if (!is.null(m$error)) { txt <- paste("The picture could not be taken:", m$error); status("bos-ds-err", txt); if (is.function(job$done)) job$done(FALSE, txt); return() }
      status("bos-ds-busy", if (job$action == "drive") "Uploading to Google Drive..." else "Preparing the files...")
      br <- m$brand %||% list()
      brand <- if (length(br)) list(logo = isTRUE(br$logo), name = isTRUE(br$name), pages = !identical(br$pages, FALSE), bg = "#FFFFFF", fg = "#555E6B",
                                     nameText = br$nameText %|g|% "Jose-F. Zubizarreta",
                                     footer = if (nzchar(m$footer %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", m$footer)) else NULL) else NULL
      finish(job, diagram_png_raw(m$png), brand)
    })
    output$dl <- downloadHandler(
      filename = function() basename(zip_file() %|g|% "diagram.zip"),
      content = function(file) file.copy(zip_file(), file, overwrite = TRUE),
      contentType = "application/zip")
    outputOptions(output, "dl", suspendWhenHidden = FALSE)   # the link sits in a hidden div
    # "Save, draw & export": save the current diagram as HTML, PDF and SVG into the save folder, then done(ok, text)
    invisible(list(auto_save = function(done) start("folder", AUTO_PIPE_FORMATS, done)))
  })
}

# ------------------------------------------------------------------ generated diagrams (Diagram Generator, Claude Diagrams)

# Mermaid preview: white panel, labels as plain SVG text (so the picture can be taken), rendered once mermaid.js is there.
# 1.4.38: the library is loaded here once (a script tag inside a redrawn panel did not always start it), a failed drawing
# says why instead of leaving raw code, and the finished picture gets the Play bar.
DIAGRAM_MERMAID_ANIM <- "function hubMmAnim(e){ if (!e.querySelector('svg')) return; e.setAttribute('data-anim-type','generic_svg'); var n=0; (function w(){ if (window.HubAnim) HubAnim.scan(e.parentNode); else if (n++ < 50) setTimeout(w,100); })(); }"
diagram_mermaid_ui <- function(code) tags$div(
  style = "border: 2px solid #00A39A; padding: 20px; background: white; border-radius: 8px;",
  tags$div(class = "mermaid", code),
  tags$script(HTML(paste0(DIAGRAM_MERMAID_ANIM, "
    (function(){
      function say(t){ document.querySelectorAll('.mermaid:not([data-hub-done])').forEach(function(e){ if (e.querySelector('svg')) return; var p=document.createElement('p'); p.style.cssText='color:#B23B00;font-weight:700'; p.textContent=t; e.parentNode.insertBefore(p,e); }); }
      function draw(){ mermaid.initialize({startOnLoad:false, securityLevel:'strict', flowchart:{htmlLabels:false}});
        mermaid.run({querySelector: '.mermaid:not([data-processed])'}).then(function(){ document.querySelectorAll('.mermaid:not([data-hub-done])').forEach(function(e){ e.setAttribute('data-hub-done','1'); hubMmAnim(e); }); })
          .catch(function(x){ say('This Mermaid code could not be drawn: ' + String((x && (x.message || x.str)) || x).slice(0,200)); }); }
      if (window.mermaid) return draw();
      var s=document.createElement('script'); s.src='https://cdn.jsdelivr.net/npm/mermaid@10.9.1/dist/mermaid.min.js'; s.onload=draw; s.onerror=function(){ say('The Mermaid drawing library could not be loaded (no internet?).'); }; document.head.appendChild(s);
    })();"))))

# A stand-alone page for generated code (the .html file saved to Drive).
diagram_code_page <- function(code, type, title) {
  if (type == "html") return(code)
  head <- paste0('<!doctype html><html lang="en"><head><meta charset="utf-8"><title>', htmltools::htmlEscape(title),
                 '</title><style>body{font-family:system-ui,Segoe UI,Roboto,sans-serif;margin:24px;background:#fff}</style>')
  if (type == "mermaid")
    return(paste0(head, '<script src="https://cdn.jsdelivr.net/npm/mermaid@10.9.1/dist/mermaid.min.js"></script></head><body><h2>', htmltools::htmlEscape(title),
                  '</h2><pre class="mermaid" style="font-family:Arial,Helvetica,sans-serif;background:none;border:0">', htmltools::htmlEscape(code), '</pre><script>', DIAGRAM_MERMAID_ANIM, ' mermaid.initialize({startOnLoad:false}); mermaid.run().then(function(){ document.querySelectorAll(".mermaid").forEach(hubMmAnim); });</script></body></html>'))
  paste0(head, '</head><body><h2>', htmltools::htmlEscape(title), '</h2>', if (exists("hub_safe_svg")) hub_safe_svg(code) else code, '</body></html>')
}

# spec() for a generated diagram: code + its type ("svg", "html", "mermaid")
diagram_code_spec <- function(code, type, kind_label, instructions, who) {
  if (is.null(code) || !nzchar(code)) return(list(ready = FALSE, why = "Generate a diagram first."))
  words <- paste(head(strsplit(trimws(instructions %|g|% ""), "\\s+")[[1]], 6), collapse = " ")
  title <- paste0(kind_label %|g|% "Diagram", if (nzchar(words)) paste0(" - ", words) else "")
  list(title = title, subtitle = sprintf("Generated by %s as %s", who, type), html = diagram_code_page(code, type, title),
       vector_svg = if (type == "svg" && grepl("<svg", code, fixed = TRUE)) regmatches(code, regexpr("(?s)<svg.*</svg>", code, perl = TRUE)) else NULL,
       source = if (type == "mermaid") c("mmd", code) else NULL, bg = "#ffffff")
}

# HTML fragment -> plain text (canvas boxes in the CSV / table)
diagram_plain <- function(x) {
  x <- gsub("(?i)<br\\s*/?>|</p>|</li>|<hr\\s*/?>", "\n", x %|g|% "", perl = TRUE)
  x <- gsub("<[^>]+>", "", x)
  x <- gsub("&nbsp;", " ", gsub("&amp;", "&", gsub("&lt;", "<", gsub("&gt;", ">", gsub("&quot;", "\"", gsub("&#39;", "'", x))))))
  trimws(gsub("\n{2,}", "\n", gsub("[ \t]+", " ", x)))
}

# ---- Funding & Projects diagrams: Category > Domain > Topic, kept in the Knowledge BigQuery table (20 Dec 2026) ----
# Claude Diagrams and Diagram Generator file each diagram like every other visual tab: the user picks (or adds) a
# Category, Domain and Topic, saves it to technical_designs (design_group "pa_diagram"), finds it again through the same
# four drop-downs, and the Save bar files it in Drive under <Group>/<Section>/<Category>/<Domain>/<Topic>.
PA_DIAGRAM_GROUP <- "pa_diagram"

# 1.4.47: the same controls in the standard layout: file = Category / Domain / Topic (Setup box), saved = the list
pa_store_parts <- function(ns) {
  E <- BNS_ENV
  list(file = E$cdt_new_ui(ns, "pa"),
       save_btn = actionButton(ns("pa_save"), "Save to BigQuery", icon = icon("database"), class = "btn-success btn-lg"),
       saved = tagList(E$cdt_pick_ui(ns, "pas", "Diagram", wide = TRUE),
         hub_btns(actionButton(ns("pa_show"), "Show Diagram", icon = icon("eye"), class = "btn-primary"),
                  actionButton(ns("pa_delete"), "Delete", icon = icon("trash"), class = "btn-danger"),
                  actionButton(ns("pa_refresh"), "Refresh List", icon = icon("sync"), class = "btn-default")),
         uiOutput(ns("pa_status"))))
}
pa_store_ui <- function(ns) {
  E <- BNS_ENV
  box(title = "File and keep this diagram", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE,
      p(style = "color:#7f8c8d;font-size:12px;", "Category > Domain > Topic: used for the saved list below, the BigQuery row and the Drive folder."),
      E$cdt_new_ui(ns, "pa"),
      actionButton(ns("pa_save"), "Save to BigQuery", icon = icon("database"), class = "btn-success"),
      tags$hr(),
      tags$h5(style = "font-weight:700;color:#002C3C;", "Saved diagrams"),
      E$cdt_pick_ui(ns, "pas", "Diagram"),
      fluidRow(
        column(4, actionButton(ns("pa_show"), "Show Diagram", icon = icon("eye"), class = "btn-primary", style = "width:100%;")),
        column(4, actionButton(ns("pa_delete"), "Delete", icon = icon("trash"), class = "btn-danger", style = "width:100%;")),
        column(4, actionButton(ns("pa_refresh"), "Refresh List", icon = icon("sync"), class = "btn-default", style = "width:100%;"))),
      uiOutput(ns("pa_status")))
}

# values: reactiveValues with diagram_code / diagram_type; kind_label(), instructions(): current inputs;
# show(code, type, row): draws a loaded diagram. Returns list(folders = reactive Category/Domain/Topic for the Save bar).
pa_store_server <- function(input, output, session, values, kind_label, instructions, who, show, auto_save = NULL) {
  E <- BNS_ENV
  who_now <- function() if (is.function(who)) isolate(who()) else who   # 1.4.47: the Diagram Generator can use ChatGPT or Claude
  api <- function() session$userData$bns$api
  tick <- reactiveVal(0)
  msg <- function(ok, txt) output$pa_status <- renderUI(create_status_ui(ok, paste0(" ", txt)))
  ready <- function() { a <- api(); !is.null(a) && isTRUE(a$bq_authenticated) && !is.null(a$bq_full_table_techdesign) }
  open <- function() { a <- api(); tryCatch(a$bq_open_group("techdesign"), error = function(e) NULL); a }
  saved <- reactive({
    tick(); input$pa_refresh
    a <- api(); if (!is.null(a$state_trigger_techdesign)) a$state_trigger_techdesign()
    if (!ready()) return(data.frame())
    tryCatch(open()$bq_get_techdesign_list(PA_DIAGRAM_GROUP), error = function(e) data.frame())
  })
  rows <- reactive({
    lst <- saved(); if (!is.data.frame(lst) || !nrow(lst)) return(NULL); t <- E$td_cdt_of(lst)
    data.frame(category = t$category, domain = t$domain, topic = t$topic, id = lst$design_id,
               label = sprintf("%s  [%s]", lst$title, format(lst$created_at, "%Y-%m-%d %H:%M")), stringsAsFactors = FALSE)
  })
  cdt <- E$cdt_new_server(input, session, rows, "pa")
  pick <- E$cdt_pick_server(input, session, rows, "pas")

  save_now <- function() {
    code <- values$diagram_code
    if (is.null(code) || !nzchar(code)) return(msg(FALSE, "Generate a diagram first."))
    miss <- c(Category = cdt$category(), Domain = cdt$domain(), Topic = cdt$topic()); miss <- names(miss)[!nzchar(miss)]
    if (length(miss)) return(msg(FALSE, paste0("Choose the ", paste(miss, collapse = ", "), " first.")))
    if (!ready()) return(msg(FALSE, "Connect the Knowledge BigQuery first (API Settings > BigQuery)."))
    sp <- diagram_code_spec(code, values$diagram_type, kind_label(), instructions(), who_now())
    did <- E$generate_new_design_id(PA_DIAGRAM_GROUP)
    row <- data.frame(design_id = did, design_group = PA_DIAGRAM_GROUP, design_type = values$diagram_type %||% "svg",
                      category = cdt$category(), domain = cdt$domain(), genre = cdt$domain(), topic = cdt$topic(),
                      name = sp$title, variant = kind_label() %||% "", title = sp$title, summary = substr(instructions() %||% "", 1, 2000),
                      when_to_use = sp$subtitle, when_not_to_use = "", complexity_level = "", tags = paste("funding-diagram", who_now(), sep = ","),
                      diagram_kind = values$diagram_type %||% "svg", components_json = "[]", connections_json = "[]", flow_steps_json = "[]",
                      tradeoffs_json = "[]", references_json = "[]", extras_json = code, schema_version = 1L,
                      change_type = "create", created_by = "user", stringsAsFactors = FALSE)
    r <- tryCatch({ open()$bq_insert_techdesign(row); TRUE }, error = function(e) e)
    if (inherits(r, "error")) return(msg(FALSE, paste("Save failed:", conditionMessage(r))))
    tick(tick() + 1); attr(pick, "select")(did)
    msg(TRUE, sprintf("Saved '%s' under %s > %s > %s (design_id %s).", sp$title, cdt$category(), cdt$domain(), cdt$topic(), did))
  }
  observeEvent(input$pa_save, save_now())
  # "Save, draw & export" (R/utils_upload_gate.R): the diagram is already drawn above; the Save bar saves HTML, PDF, SVG
  if (is.function(auto_save)) auto_pipe_wire(input, session, "pa_save", save_now, list(show = function(cap) invisible(), save = auto_save))
  fetch <- function() {
    sid <- pick() %||% ""
    if (!nzchar(sid)) { msg(FALSE, "Choose a saved diagram first."); return(NULL) }
    row <- tryCatch(open()$bq_get_techdesign(sid), error = function(e) data.frame())
    if (!nrow(row)) { msg(FALSE, "Could not load that diagram."); return(NULL) }
    row
  }
  observeEvent(input$pa_show, {
    row <- fetch(); if (is.null(row)) return()
    code <- as.character(row$extras_json[1]); type <- as.character(row$diagram_kind[1] %||% row$design_type[1])
    values$diagram_code <- code; values$diagram_type <- type
    cdt$set(as.character(row$category[1]), as.character(row$domain[1] %||% row$genre[1]), as.character(row$topic[1]))
    show(code, type, row)
    msg(TRUE, sprintf("Showing '%s'.", row$title[1]))
  })
  observeEvent(input$pa_delete, {
    if (!nzchar(pick() %||% "")) return(msg(FALSE, "Choose a saved diagram first."))
    showModal(modalDialog(title = "Delete this diagram?", "It will be hidden from the lists (a 'delete' version is added; nothing is removed from BigQuery).",
                          footer = tagList(modalButton("Cancel"), actionButton(session$ns("pa_confirm_delete"), "Delete", class = "btn-danger"))))
  })
  observeEvent(input$pa_confirm_delete, {
    removeModal(); row <- fetch(); if (is.null(row)) return()
    row$change_type <- "delete"; row$id <- NULL; row$created_at <- NULL
    r <- tryCatch({ open()$bq_insert_techdesign(row); TRUE }, error = function(e) e)
    if (inherits(r, "error")) msg(FALSE, paste("Delete failed:", conditionMessage(r))) else { tick(tick() + 1); msg(TRUE, "Diagram deleted.") }
  })
  list(folders = reactive({ f <- c(cdt$category(), cdt$domain(), cdt$topic()); if (all(nzchar(f))) f else character(0) }))
}

# The on-screen preview of a generated (or saved) Funding diagram
pa_preview_ui <- function(code, type) {
  # 1.4.21 security: model-written SVG is cleaned (hub_safe_svg: also for rows saved before); model-written HTML runs
  # in a sandbox - its scripts work (charts), but it cannot touch the app, its inputs or its cookies
  if (identical(type, "svg")) tags$div(`data-anim-type` = "generic_svg", style = "border: 2px solid #00A39A; padding: 20px; background: white; border-radius: 8px; overflow:auto;",
                                       HTML(if (exists("hub_safe_svg")) hub_safe_svg(code) else htmltools::htmlEscape(code)))
  else if (identical(type, "html")) tags$iframe(srcdoc = code, sandbox = "allow-scripts allow-popups", width = "100%", height = "600px", style = "border: 2px solid #00A39A; border-radius: 8px;")
  else diagram_mermaid_ui(code)
}
