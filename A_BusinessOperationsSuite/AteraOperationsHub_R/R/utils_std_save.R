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
# 21 Dec 2026: G:\\My Drive\\AteraHub on the Windows PC when that drive is there (ATERA_SAVE_ROOT overrides), R/hub_content.R
std_default_folder <- function() { e <- Sys.getenv("ATERA_SAVE_ROOT", ""); if (nzchar(e)) return(e)
  if (.Platform$OS.type == "windows" && dir.exists("G:/My Drive")) "G:/My Drive/AteraHub" else file.path(path.expand("~"), "AteraHub", "Saved") }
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

std_pdf_select <- function(id, class = "", label = TRUE) tags$span(class = "bos-std-pagewrap", if (label) "PDF page: ",
  tags$select(id = id, class = paste("form-control input-sm bos-std-page", class), style = "display:inline-block;width:auto;height:28px;padding:2px 6px",
              lapply(names(SAVE_PDF_PAGES), function(p) tags$option(value = p, selected = if (p == "A4") "selected", p))))

# ------------------------------------------------------------------ the files

# spec: title, subtitle, html (ready page), plot (plotly), data (data.frame), text (Markdown / plain), source = c(ext, text),
#       vector_svg, bg, folders (the item's own folders), text_only (TRUE = text / table bar)
# Returns list(files = list(list(format, ext, bytes)), notes = character()).
# brand: list(logo, name, pages, bg, fg, footer = raw PNG of the logo / name strip) - the footer of every saved page.
# 1.4.66: the pictures are now taken at higher resolution. If this computer's picture memory (ImageMagick's pixel
# cache) cannot hold one, the files are made again from a smaller copy instead of failing, and the notes say so.
std_build_files <- function(spec, formats, png = NULL, page = "A4", brand = NULL) {
  tries <- 0L; w0 <- NA; t0 <- Sys.time()
  repeat {
    r <- tryCatch(.std_build_files_once(spec, formats, png, page, brand), error = function(e) e)
    if (!inherits(r, "error") || is.null(png) || tries >= 4L ||
        !grepl("cache resources exhausted|memory allocation|too large|exceeds|width or height|cannot allocate", conditionMessage(r), ignore.case = TRUE)) break
    tries <- tries + 1L; gc()
    im <- magick::image_read(png); i <- magick::image_info(im); if (is.na(w0)) w0 <- i$width
    im <- magick::image_resize(im, paste0(max(600L, round(i$width * 0.75)), "x"))
    png <- magick::image_write(im, format = "png"); rm(im); gc()
  }
  if (inherits(r, "error")) stop(r)
  if (tries) {
    w1 <- magick::image_info(magick::image_read(png))$width
    r$notes <- c(r$notes, sprintf("The picture was made %d px wide instead of %d px: this computer's picture memory could not hold the full size.", w1, w0))
  }
  # 1.4.68 (as phone 1.4.71): the save message and the log say how big the saved picture is
  if (!is.null(r$pic_size) && any(tolower(formats) %in% c("png", "jpg", "jpeg", "tiff", "tif", "gif")))
    r$notes <- c(r$notes, sprintf("Picture (PNG, JPG, TIFF, GIF): %d x %d pixels.", as.integer(r$pic_size[1]), as.integer(r$pic_size[2])),
                 if (!is.null(r$gif_size) && "gif" %in% tolower(formats)) sprintf("GIF kept to 24 million pixels (256 colours): %d x %d pixels.", as.integer(r$gif_size[1]), as.integer(r$gif_size[2])))
  cat(sprintf("[Save] files made in %.1f s%s\n", as.numeric(difftime(Sys.time(), t0, units = "secs")), if (length(r$notes)) paste0(" - ", paste(r$notes, collapse = " ")) else ""))
  r
}

# 1.4.85 (owner, 30 Dec 2026): a drawing is never cut in half or into side-by-side parts in a PDF. Page 1: the drawing
# with the title and text above it, whole, shrunk to fit the page. Next pages: what follows the drawing (tables,
# explanation, formulas, sources), laid out by the browser at a readable A4 width and continued page by page in gaps.
std_prep_png <- function(raw, bg, file) {
  img <- magick::image_flatten(magick::image_background(magick::image_read(raw), bg %|g|% "white"))
  img <- tryCatch({ t <- magick::image_trim(img, fuzz = 6); ti <- magick::image_info(t)
    if (ti$width > 50 && ti$height > 50) magick::image_border(t, bg %|g|% "white", paste0(max(24, round(ti$width * 0.015)), "x", max(24, round(ti$width * 0.015)))) else img },
    error = function(e) img)
  magick::image_write(img, file, format = "png"); rm(img); gc(); file
}
std_pdf_drawing_first <- function(spec, out, tmp, page, title, footer, png_raw = NULL) {
  # 1.4.86: page 1 = the drawing cut from the main picture (no extra capture), shrunk only if it does not fit; the rest
  # follows right under it after a small gap (no empty half page), then continues on the next pages, cut in gaps.
  top_raw <- spec$pdf_top
  if (is.null(top_raw) && !is.null(png_raw) && length(spec$pdf_split)) {
    im <- magick::image_read(png_raw); ii <- magick::image_info(im)
    y <- min(ii$height, max(50L, round(as.numeric(spec$pdf_split) * ii$height) + round(ii$height * 0.004)))
    top_raw <- magick::image_write(magick::image_crop(im, sprintf("%dx%d+0+0", ii$width, y)), format = "png"); rm(im); gc()
  }
  top <- magick::image_read(std_prep_png(top_raw, spec$bg, file.path(tmp, "part_top.png")))
  rest <- if (length(spec$pdf_rest)) magick::image_read(std_prep_png(spec$pdf_rest, spec$bg, file.path(tmp, "part_rest.png"))) else NULL
  sz <- SAVE_PDF_PAGES[[page]] %||% SAVE_PDF_PAGES$A4; pw <- sz[1]; ph <- sz[2]; m <- 28 / 72; cw <- pw - 2 * m
  fimg <- if (!is.null(footer$file)) magick::image_read(footer$file) else NULL
  fh <- if (!is.null(fimg)) { fi <- magick::image_info(fimg); max(cw * fi$height / fi$width, 14 / 72) } else if (isTRUE(footer$pages)) 14 / 72 else 0
  ch <- ph - 2 * m - (if (fh > 0) fh + 6 / 72 else 0); gap <- 10 / 72
  ti <- magick::image_info(top); ts <- min(cw / ti$width, ch / ti$height); th <- ti$height * ts
  bands <- list(); rs <- 1
  if (!is.null(rest)) {
    ri <- magick::image_info(rest); rs <- cw / ri$width
    left <- ch - th - gap; first <- if (left * 72 >= 60) floor(left / rs) else 0L   # under ~60 pt left: start on page 2
    bands <- if (first > 0) save_page_bands(rest, floor(ch / rs), first) else save_page_bands(rest, floor(ch / rs))
    on1 <- first > 0
  } else on1 <- FALSE
  total <- 1L + length(bands) - if (on1) 1L else 0L
  grDevices::pdf(out, width = pw, height = ph, title = title %|s|% "Atera Operations Hub", onefile = TRUE, useDingbats = FALSE)
  on.exit(grDevices::dev.off(), add = TRUE)
  newpage <- function(k) {
    graphics::par(mar = c(0, 0, 0, 0), oma = c(0, 0, 0, 0)); graphics::plot.new()
    graphics::plot.window(xlim = c(0, pw), ylim = c(0, ph), xaxs = "i", yaxs = "i")
    if (!is.null(footer$bg) && !toupper(footer$bg) %in% c("#FFFFFF", "WHITE")) graphics::rect(0, 0, pw, ph, col = footer$bg, border = NA)
    if (!is.null(fimg)) graphics::rasterImage(save_raster(fimg), m, m * 0.6, m + cw, m * 0.6 + fh, interpolate = TRUE)
    if (isTRUE(footer$pages)) graphics::text(pw - m, m * 0.6 + 4 / 72, sprintf("Page %d of %d", k, total), adj = c(1, 0), cex = 0.75, col = footer$fg %||% "#555E6B")
  }
  put <- function(img, scale, top_y) {
    ii <- magick::image_info(img); bw <- ii$width * scale; bh <- ii$height * scale; x0 <- (pw - bw) / 2
    graphics::rasterImage(save_raster(img), x0, top_y - bh, x0 + bw, top_y, interpolate = TRUE); bh
  }
  newpage(1L); used <- put(top, ts, ph - m)
  k <- 1L
  for (bi in seq_along(bands)) {
    b <- bands[[bi]]; crop <- magick::image_crop(rest, sprintf("%dx%d+0+%d", magick::image_info(rest)$width, b[2] - b[1], b[1]))
    if (bi == 1L && on1) put(crop, rs, ph - m - used - gap) else { k <- k + 1L; newpage(k); put(crop, rs, ph - m) }
    rm(crop); gc()
  }
  total
}

.std_build_files_once <- function(spec, formats, png = NULL, page = "A4", brand = NULL) {
  out <- list(); notes <- character(0); png_in <- png   # 1.4.86: the picture as captured (the PDF cuts its drawing from it)
  tmp <- tempfile("std"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  png_file <- NULL; img <- NULL
  if (!is.null(png)) {
    img <- magick::image_flatten(magick::image_background(magick::image_read(png), spec$bg %|g|% brand$bg %|g|% "white")); gc()   # 1.4.66: free each step's copy at once
    # 1.4.56: empty margins around the content are cut off (then an even border added), so the content is centred and
    # fills the width of the saved PNG / PDF page - no empty right half
    img <- tryCatch({ t <- magick::image_trim(img, fuzz = 6); ti <- magick::image_info(t)
      if (ti$width > 50 && ti$height > 50) magick::image_border(t, spec$bg %|g|% brand$bg %|g|% "white", paste0(max(24, round(ti$width * 0.015)), "x", max(24, round(ti$width * 0.015)))) else img },
      error = function(e) img); gc()
    png_file <- file.path(tmp, "pic.png"); magick::image_write(img, png_file, format = "png")
  }
  footer_file <- NULL
  if (length(brand$footer) && !is.null(img)) {
    footer_file <- file.path(tmp, "footer.png"); writeBin(brand$footer, footer_file)
  }
  pdf_footer <- if (!is.null(brand)) list(file = footer_file, pages = !identical(brand$pages, FALSE), bg = brand$bg, fg = brand$fg) else NULL
  if (!is.null(img)) {
    pic <- if (!is.null(footer_file)) magick::image_append(c(img, magick::image_scale(magick::image_read(footer_file), as.character(magick::image_info(img)$width))), stack = TRUE) else img
    pic_file <- file.path(tmp, "picf.png"); magick::image_write(pic, pic_file, format = "png")
    png <- readBin(pic_file, "raw", file.size(pic_file))
    img_info <- magick::image_info(img); pic_info <- magick::image_info(pic); rm(img, pic); gc()   # 1.4.66: read back only for the formats that need it
    img <- NULL; pic <- NULL
  } else pic <- NULL
  getpic <- function() { if (is.null(pic)) pic <<- magick::image_read(pic_file); pic }
  enc <- function(x) charToRaw(enc2utf8(x))
  rd <- function(f) readBin(f, "raw", file.size(f))
  title <- spec$title %|g|% "Visualisation"; sub <- spec$subtitle %|g|% ""; text <- spec$text %|g|% ""; data <- spec$data
  order <- unique(c(names(STD_VISUAL_FORMATS), names(STD_TEXT_FORMATS)))
  for (f in intersect(order, formats)) {
    bytes <- switch(f,
      html = enc(hub_inline_fa(std_brand_html(std_add_page_controls(if (isTRUE(spec$text_only)) save_table_html(title, sub, text, data)
                 else if (!is.null(spec$html) && nzchar(spec$html)) spec$html
                 else if (!is.null(spec$plot)) plotly_page_html(spec$plot, title)
                 else diagram_image_page(title, sub, png, data)), brand))),
      pdf = if (length(spec$tables) && !isTRUE(spec$graphics)) {   # tables: rebuilt as real tables (R/utils_table_rich.R), not a shrunk picture
              o <- file.path(tmp, "o.pdf"); n <- rt_pdf(spec$tables, o, page, title, footer = pdf_footer)
              if (length(spec$caption)) {   # 1.4.44: explanation, formulas and sources after the table (they were left out)
                cf <- file.path(tmp, "cap.png"); writeBin(spec$caption, cf); oc <- file.path(tmp, "cap.pdf")
                ok <- tryCatch({   # page numbers run on across both parts: "Page 3 of 3", not "Page 1 of 1"
                  n2 <- save_paged_pdf(cf, oc, page, title, footer = c(pdf_footer, list(top = TRUE)))
                  if (isTRUE(pdf_footer$pages)) {
                    n <- rt_pdf(spec$tables, o, page, title, footer = c(pdf_footer, list(total = n + n2)))
                    save_paged_pdf(cf, oc, page, title, footer = c(pdf_footer, list(top = TRUE, offset = n, total = n + n2)))
                  }
                  o2 <- file.path(tmp, "o2.pdf"); qpdf::pdf_combine(c(o, oc), o2); n <- n + n2; file.copy(o2, o, overwrite = TRUE) }, error = function(e) FALSE)
                if (!isTRUE(ok)) notes <- c(notes, "PDF: the explanation, formulas and sources could not be added after the table.")
              }
              notes <- c(notes, sprintf("PDF: %s, %d page%s - the table as text in its own colours (header repeated on every page).", page, n, if (n == 1) "" else "s")); rd(o)
            } else if (length(spec$pdf_top) || (length(spec$pdf_split) && !is.null(png_in))) {   # 1.4.85/86: the drawing whole on page 1, the rest right after it
              o <- file.path(tmp, "o.pdf"); n <- std_pdf_drawing_first(spec, o, tmp, page, title, pdf_footer, png_raw = png_in)
              notes <- c(notes, sprintf("PDF: %s, %d page%s - the drawing whole on page 1, the rest after it at a readable size.", page, n, if (n == 1) "" else "s")); rd(o)
            } else { o <- file.path(tmp, "o.pdf"); n <- save_paged_pdf(png_file, o, page, title, footer = pdf_footer, one_page = isTRUE(spec$one_page))   # 1.4.85: never side-by-side parts
              notes <- c(notes, sprintf("PDF: %s, %d page%s (%d x %d px picture of the whole content).", page, n, if (n == 1) "" else "s",
                                        img_info$width, img_info$height)); rd(o) },
      pptx = if (length(spec$tables) && !isTRUE(spec$graphics) && !isTRUE(spec$has_caption)) {   # with a caption: the whole visual, so nothing is left out (1.4.44)
                o <- file.path(tmp, "o.pptx"); rt_pptx(spec$tables, o, title, footer = pdf_footer); rd(o) } else { o <- file.path(tmp, "o.pptx"); save_paged_pptx(png_file, o, title, footer = pdf_footer, one_page = isTRUE(spec$one_page)); rd(o) },
      png = png,
      jpg = magick::image_write(getpic(), format = "jpeg", quality = 92),
      gif = { g <- getpic(); gi <- magick::image_info(g)   # 1.4.67: a GIF has 256 colours; it is kept to 24 million pixels
              if (gi$width * gi$height > 24e6) { g <- magick::image_resize(g, paste0(round(gi$width * sqrt(24e6 / (gi$width * gi$height))), "x")); gi2 <- magick::image_info(g); gif_size <- c(gi2$width, gi2$height) }   # 1.4.68: said in the notes
              magick::image_write(g, format = "gif") },
      tiff = magick::image_write(getpic(), format = "tiff", compression = "LZW"),
      svg = enc(if (!is.null(spec$vector_svg)) spec$vector_svg else {
        i <- magick::image_info(getpic())
        sprintf('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d"><image width="%d" height="%d" xlink:href="data:image/png;base64,%s"/></svg>',
                i$width, i$height, i$width, i$height, i$width, i$height, openssl::base64_encode(png))
      }),
      csv = if (length(spec$tables)) enc(rt_csv(spec$tables)) else { x <- save_tables_csv(text, data); if (is.null(x)) { notes <- c(notes, "CSV: there is no table in this content."); NULL } else enc(x) },
      xlsx = if (length(spec$tables)) { o <- file.path(tmp, "o.xlsx"); rt_xlsx(spec$tables, o, title); rd(o) } else { o <- file.path(tmp, "o.xlsx"); if (save_tables_xlsx(o, title, text, data)) { rt_xlsx_tidy(o); rd(o) } else { notes <- c(notes, "Excel: there is no table in this content."); NULL } },
      docx = { o <- file.path(tmp, "o.docx"); save_docx(o, title, sub, text, data); rd(o) },
      md = enc(save_markdown(title, sub, text, data)),
      txt = enc(save_plain_text(title, sub, text, data)),
      source = enc(spec$source[2]))
    if (is.null(bytes)) next
    ext <- if (f == "source") spec$source[1] else f
    out[[length(out) + 1]] <- list(format = ext, ext = ext, bytes = bytes)
  }
  list(files = out, notes = notes, pic_size = if (exists("pic_info", inherits = FALSE)) c(pic_info$width, pic_info$height) else NULL,
       gif_size = if (exists("gif_size", inherits = FALSE)) gif_size else NULL)
}

# The footer (logo / name in its script font) at the end of a saved HTML page.
std_brand_logo_file <- function() {
  k <- tryCatch(file.path(cred_dir(), "logo_atera.png"), error = function(e) "")
  if (nzchar(k) && file.exists(k)) k else "www/brand_logo_atera.png"
}
# Every saved HTML page gets the left-right slider; pages with tables or grids also get a Column width control
# (owner, 20 Dec 2026). Pages made by bosSnapshot already carry them (www/js/bos_save.js); any other saved page
# (picture pages, tables saved as text, charts, Funding and Project Application pages) gets them here, added by a
# small script that runs when the file is opened, so the file stays self-contained and still prints without them.
STD_PAGE_CONTROLS <- paste0(
  '<script data-bos-controls="1">(function(){function go(){if(document.querySelector(".bos-ctl"))return;var B=document.body;',
  'var st=document.createElement("style");st.textContent=".bos-ctl{position:sticky;top:0;z-index:50;display:flex;flex-wrap:wrap;gap:18px;align-items:center;margin:0 0 12px;padding:10px 14px;background:#f2f8f8;border:1px solid #d7e5e5;border-radius:10px;font:13px system-ui,Segoe UI,Roboto,sans-serif;color:#002C3C}.bos-ctl label{display:flex;gap:8px;align-items:center;font-weight:600}.bos-ctl input[type=range]{width:230px;accent-color:#008A82}#bosScroll{overflow-x:auto;max-width:100%}.bos-cwon table td,.bos-cwon table th{min-width:var(--bos-cw)}@media print{.bos-ctl{display:none}#bosScroll{overflow:visible}}";document.head.appendChild(st);',
  'var box=document.createElement("div");box.id="bosScroll";var keep=[].slice.call(B.childNodes).filter(function(n){return !(n.tagName==="SCRIPT"||n.tagName==="FOOTER");});',
  'keep.forEach(function(n){box.appendChild(n);});B.insertBefore(box,B.firstChild);',
  'var cols=!!box.querySelector("table,.diagram-grid,[data-bos-grid]");var bar=document.createElement("div");bar.className="bos-ctl";',
  'bar.innerHTML=(cols?\'<label>Column width <input id="bosCw" type="range" min="5" max="400" step="5" value="30"><output id="bosCwV">30ch</output></label>\':"")+',
  '\'<label>Scroll left - right <input id="bosSx" type="range" min="0" max="100" value="0"></label><span id="bosHint" style="color:#5b7577"></span>\';B.insertBefore(bar,box);',
  'var sx=document.getElementById("bosSx"),cw=document.getElementById("bosCw"),hint=document.getElementById("bosHint");',
  'function can(e){var o=getComputedStyle(e).overflowX;return (o==="auto"||o==="scroll")&&e.scrollWidth-e.clientWidth>1;}',
  'function sc(){var c=[].slice.call(box.querySelectorAll(".flex-table-scroll,.dt-scroll,.ss-scroll"));c.push(box);for(var i=0;i<c.length;i++)if(can(c[i]))return c[i];return box;}',
  'var s=box;function sync(){s=sc();var m=Math.max(0,s.scrollWidth-s.clientWidth);sx.max=m;sx.disabled=m<1;s.scrollLeft=+sx.value;hint.textContent=m<1?"everything fits the width":"drag to see the rest";}',
  'var grids=[].slice.call(box.querySelectorAll(".diagram-grid,[data-bos-grid]")).map(function(g){return {g:g,n:Math.max(1,getComputedStyle(g).gridTemplateColumns.split(" ").filter(Boolean).length)};});',
  'if(cw)cw.addEventListener("input",function(){var w=cw.value+"ch";document.documentElement.style.setProperty("--bos-cw",w);document.documentElement.style.setProperty("--flex-col-width",w);B.classList.add("bos-cwon");',
  'grids.forEach(function(x){x.g.style.gridTemplateColumns="repeat("+x.n+",minmax("+w+",1fr))";});document.getElementById("bosCwV").textContent=w;setTimeout(sync,0);});',
  'sx.addEventListener("input",function(){s.scrollLeft=+sx.value;});document.addEventListener("scroll",function(e){if(e.target===s)sx.value=s.scrollLeft;},true);',
  'window.addEventListener("resize",sync);window.addEventListener("load",sync);sync();}',
  'if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",go);else go();})();</script>')
# A Project Application diagram (SVG, a whole HTML page, or Mermaid code) as a page that opens in any browser.
pa_diagram_page <- function(code, title = "Diagram") {
  code <- paste(code, collapse = "\n")
  if (grepl("<html", code, ignore.case = TRUE)) return(std_add_page_controls(code))
  body <- if (grepl("^\\s*<svg", code, ignore.case = TRUE)) (if (exists("hub_safe_svg")) hub_safe_svg(code) else code) else   # 1.4.21: cleaned SVG
    paste0('<pre class="mermaid" style="font-family:Arial,Helvetica,sans-serif;background:none;border:0">', htmltools::htmlEscape(code), '</pre><script src="https://cdn.jsdelivr.net/npm/mermaid@10/dist/mermaid.min.js"></script>',
           '<script>mermaid.initialize({startOnLoad:true,theme:"base",themeVariables:{primaryColor:"#E6F4F3",primaryBorderColor:"#008A82",lineColor:"#002C3C"}});</script>')
  std_add_page_controls(paste0('<!DOCTYPE html><html><head><meta charset="utf-8"><title>', htmltools::htmlEscape(title),
    '</title><style>body{font-family:system-ui,Segoe UI,Roboto,sans-serif;margin:20px;color:#1d2433}</style></head><body>', body, '</body></html>'))
}
std_add_page_controls <- function(html) {
  if (!nzchar(html %|g|% "") || grepl('class="bos-ctl"', html, fixed = TRUE) || grepl("data-bos-controls", html, fixed = TRUE)) return(html)
  i <- regexpr("</body>", html, fixed = TRUE)
  if (i > 0) paste0(substr(html, 1, i - 1), STD_PAGE_CONTROLS, substr(html, i, nchar(html))) else paste0(html, STD_PAGE_CONTROLS)
}

std_brand_html <- function(html, brand) {
  if (is.null(brand) || (!isTRUE(brand$logo) && !isTRUE(brand$name)) || !nzchar(html %|g|% "")) return(html)
  b64 <- function(f) if (file.exists(f)) openssl::base64_encode(readBin(f, "raw", file.size(f))) else ""
  f <- paste0('<footer class="xbrand" style="display:flex;align-items:center;gap:18px;margin:28px 12px 8px;padding-top:10px;border-top:1px solid rgba(0,0,0,.15);color:',
              brand$fg %|g|% "#555E6B", '">',
              if (isTRUE(brand$logo)) paste0('<img alt="Atera Analytics" style="height:56px;width:auto" src="data:image/png;base64,', b64(std_brand_logo_file()), '">') else "",
              if (isTRUE(brand$name)) paste0('<style>@font-face{font-family:"DancingScriptX";src:url(data:font/ttf;base64,', b64("www/fonts/DancingScript.ttf"),
                                             ') format("truetype");}</style><span style="font-family:DancingScriptX,cursive;font-style:italic;font-weight:600;font-size:26px">',
                                             htmltools::htmlEscape(brand$nameText %|g|% "Jose-F. Zubizarreta"), '</span>') else "", '</footer>')
  i <- regexpr("</body>", html, fixed = TRUE)
  if (i > 0) paste0(substr(html, 1, i - 1), f, substr(html, i, nchar(html))) else paste0(html, f)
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

# Windows refuses a path longer than 260 characters (it then says "No such file or directory" although the folders
# exist). STD_PATH_MAX keeps every saved path under that: first the file name is shortened, then the deepest folder names.
STD_PATH_MAX <- 250L
std_fit_name <- function(dir, name, max = STD_PATH_MAX) {
  room <- max - nchar(dir) - 1L
  if (nchar(name) <= room) return(name)
  ext <- sub(".*(\\.[^.]+)$", "\\1", name); stem <- substr(name, 1, nchar(name) - nchar(ext))
  stamp <- regmatches(stem, regexpr("_[0-9]{8}_[0-9]{6}$", stem)); if (!length(stamp)) stamp <- ""
  keep <- max(8L, room - nchar(ext) - nchar(stamp))
  paste0(content_safe_name(substr(stem, 1, nchar(stem) - nchar(stamp)), keep), stamp, ext)   # cut at a word, never mid-word
}
std_fit_dir <- function(root, folders, max = STD_PATH_MAX, room = 70L) {
  dir <- do.call(file.path, as.list(c(root, folders)))
  i <- length(folders)
  while (nchar(dir) > max - room && i >= 1) {            # shorten the deepest folder names first (title, then topic ...)
    over <- nchar(dir) - (max - room)
    folders[i] <- sub("[ ._-]+$", "", substr(folders[i], 1, max(12L, nchar(folders[i]) - over)))
    dir <- do.call(file.path, as.list(c(root, folders))); i <- i - 1L
  }
  dir
}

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
    fold <- gd_local_folders(where)
    dir <- std_fit_dir(root, fold)                          # Windows refuses paths over 260 characters: keep room for the file name
    ok <- dir.create(dir, recursive = TRUE, showWarnings = FALSE) || dir.exists(dir)
    if (!ok) return(list(ok = FALSE, text = paste("The folder could not be made:", dir)))
    # a file of the same name: overwritten (the Look bar's tick box, on by default) or saved as "name (1).ext"
    over <- !identical(session$input$bos_overwrite, FALSE)
    paths <- tryCatch(vapply(files, function(f) {
      p <- file.path(dir, std_fit_name(dir, gd_file_name(where, f$ext)))
      if (!over && file.exists(p)) p <- file.path(dir, gd_free_name(basename(p), function(n) file.exists(file.path(dir, n))))
      writeBin(f$bytes, p); p
    }, ""), error = function(e) e)
    if (inherits(paths, "error")) return(list(ok = FALSE, text = paste0("The file could not be written in\n", dir, "\n", conditionMessage(paths))))
    # 1.4.38: success is said only for files that are really on the disk with content
    bad <- paths[!file.exists(paths) | is.na(file.size(paths)) | file.size(paths) < 1]
    if (length(bad)) return(list(ok = FALSE, text = paste0("Not saved: ", paste(basename(bad), collapse = ", "), "\nThe file is not in ", dir, " after writing it. Check that the drive is connected and that the folder allows new files.")))
    for (p in paths) cat(sprintf("[Save] %s (%d bytes)\n", p, file.size(p)))
    return(list(ok = TRUE, open = std_open_button(session, paths), text = sprintf("✓ Saved and checked %d file(s) in\n%s\n%s", length(paths), dir, paste0("• ", basename(paths), " (", ceiling(file.size(paths) / 1024), " KB)", collapse = "\n"))))
  }
  if (dest == "zip") {
    dir <- tempfile("std_"); dir.create(dir)
    sub <- do.call(file.path, as.list(c(dir, gd_local_folders(where))))
    dir.create(sub, recursive = TRUE, showWarnings = FALSE)
    for (f in files) writeBin(f$bytes, file.path(sub, gd_file_name(where, f$ext)))
    z <- file.path(tempdir(), content_file_name(where$type %||% "", where$diagram, "zip"))
    zip::zipr(z, list.files(dir, full.names = TRUE), recurse = TRUE)
    return(list(ok = TRUE, zip = z, text = sprintf("✓ %d file(s) ready - the download starts now.", length(files))))
  }
  # Google Drive
  if (drive_kind == "bns") {
    E <- BNS_ENV
    if (!isTRUE(tryCatch(E$gd_configured(), error = function(e) FALSE)))
      return(list(ok = FALSE, text = "Google Drive is not set up yet: API Settings > Drive - Knowledge Saves."))
    res <- lapply(files, function(f) {
      m <- bns_meta %||% list(); m$file_name <- paste0("x.", f$ext); m$type <- m$type %||% where$type
      m$folders <- m$folders %||% gd_local_folders(where)
      tryCatch(E$gd_save_export(f$bytes, m, saved_by = E$.gd$account %||% ""), error = function(e) e)
    })
    bad <- Filter(function(r) inherits(r, "error"), res)
    if (length(bad)) return(list(ok = FALSE, text = paste("Not saved to Google Drive:", conditionMessage(bad[[1]]))))
    return(list(ok = TRUE, text = sprintf("✓ Saved %d file(s) to Google Drive:\n%s", length(res), paste0("• ", vapply(res, function(r) r$path %||% "", ""), collapse = "\n")),
                link = res[[1]]$link %||% "", open = std_open_drive_button(res[[1]]$folder)))
  }
  if (!gd_configured(gd_load_settings(), tryCatch(cred_local()$json_path, error = function(e) NA)))
    return(list(ok = FALSE, text = "Google Drive is not set up yet: open API Settings > Google Drive, sign in and choose the folder."))
  res <- tryCatch({
    g <- gd_session_client(session)
    up <- lapply(files, function(f) g$save(where, f$ext, f$bytes, overwrite = !identical(session$input$bos_overwrite, FALSE)))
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
  list(ok = TRUE, link = first$link %||% "", open = std_open_drive_button(first$folder), text = sprintf("✓ Uploaded %d file(s) to Google Drive\nFolder: %s\n%s%s", length(res$up), first$path,
                                                            paste0("• ", vapply(res$up, `[[`, "", "name"), collapse = "\n"), res$note))
}

# 1.4.45: the recorded animation (data URL from the browser) as one file to save. MP4 is kept as it is; WebM (browsers that
# cannot make MP4) is turned into MP4 (H.264, high quality) when the av package can, else kept as WebM and said so.
std_video_file <- function(data_url, ext = "webm") {
  raw <- openssl::base64_decode(sub("^data:[^,]*,", "", data_url))
  if (!length(raw)) stop("the recording is empty")
  if (identical(ext, "mp4")) return(list(files = list(list(ext = "mp4", bytes = raw)), notes = character(0)))
  src <- tempfile(fileext = ".webm"); out <- tempfile(fileext = ".mp4"); writeBin(raw, src)
  ok <- tryCatch({
    if (!requireNamespace("av", quietly = TRUE)) stop("no av")
    # the browser's WebM carries millisecond time stamps; its frames are 30 per second (www/js/hub_anim.js)
    av::av_encode_video(src, out, framerate = 30, codec = "libx264", verbose = FALSE)
    file.exists(out) && file.size(out) > 0 }, error = function(e) FALSE)
  if (isTRUE(ok)) return(list(files = list(list(ext = "mp4", bytes = readBin(out, "raw", file.size(out)))), notes = character(0)))
  list(files = list(list(ext = "webm", bytes = raw)), notes = "Saved as WebM: this computer could not turn it into MP4 (install or update the R package 'av').")
}

# ------------------------------------------------------------------ "Open the folder" (1.4.40)
# Shown only after a save to the folder was checked on disk. The browser sends back a number, never a path: the paths stay
# here, in the session, so a page can only ask for files that this session has just saved.
std_open_button <- function(session, paths) {
  if (is.null(session) || !length(paths)) return("")
  ud <- session$userData; ud$std_saved <- c(ud$std_saved, list(unname(paths)))
  as.character(tags$div(class = "bos-open-saved", tags$button(type = "button", class = "btn btn-primary btn-sm",
    onclick = sprintf("Shiny.setInputValue('bos_open_saved',{id:%d,nonce:Date.now()},{priority:'event'})", length(ud$std_saved)),
    title = "Opens the folder on this computer with the saved file selected", icon("folder-open"), " Open the folder")))
}
# 1.4.45: files uploaded to Google Drive - "Open the folder" opens that Drive folder in the browser (all its files listed)
std_open_drive_button <- function(folder_id) {
  if (is.null(folder_id) || !nzchar(folder_id %||% "")) return("")
  as.character(tags$div(class = "bos-open-saved", tags$a(class = "btn btn-primary btn-sm", target = "_blank", rel = "noopener",
    href = paste0("https://drive.google.com/drive/folders/", folder_id), title = "Opens this Google Drive folder in the browser, with all the saved files",
    icon("folder-open"), " Open the folder")))
}
# The command for this system: Windows File Explorer (file selected), Finder (file selected), or the folder on Linux.
std_open_command <- function(file, dir, os = .Platform$OS.type, sys = Sys.info()[["sysname"]]) {
  if (os == "windows") { w <- function(p) gsub("/", "\\", p, fixed = TRUE)
    return(list(cmd = "explorer", args = if (length(file)) paste0("/select,\"", w(file), "\"") else paste0("\"", w(dir), "\""))) }
  if (identical(sys, "Darwin")) return(list(cmd = "open", args = if (length(file)) c("-R", shQuote(file)) else shQuote(dir)))
  list(cmd = "xdg-open", args = shQuote(dir))
}
std_open_saved <- function(paths, run = NULL) {
  dir <- dirname(paths[1]); here <- paths[file.exists(paths)]
  if (!length(here) && !dir.exists(dir)) return(paste("The folder is no longer there:", dir))
  win <- .Platform$OS.type == "windows"
  full <- function(p) normalizePath(p, winslash = "/", mustWork = FALSE)
  k <- std_open_command(if (length(here)) full(here[1]) else character(0), full(dir))
  # Explorer answers with an error code even when it worked, so its answer is not used
  # 1.4.52 (owner 26 Dec 2026: the button did not open the folder): on Windows the folder is opened by the Windows shell
  # (the same as double-clicking it), which handles '&', spaces and the Google Drive letter; Explorer is the fallback
  r <- tryCatch({ if (is.function(run)) run(k$cmd, k$args)
    else if (win) { e <- tryCatch({ shell.exec(full(dir)); "" }, error = function(e) conditionMessage(e)); if (nzchar(e)) system2(k$cmd, k$args, wait = FALSE, invisible = FALSE) }
    else { if (!nzchar(Sys.which(k$cmd))) stop("this computer has no file explorer command (", k$cmd, ")"); system2(k$cmd, k$args, wait = FALSE, stdout = FALSE, stderr = FALSE) }
    "" }, error = function(e) conditionMessage(e))
  if (nzchar(r) && win) r <- tryCatch({ system2("explorer", paste0("\"", gsub("/", "\\", full(dir), fixed = TRUE), "\""), wait = FALSE, invisible = FALSE); "" }, error = function(e) conditionMessage(e))
  if (nzchar(r)) return(paste0("The folder could not be opened: ", r, "\nThe files are in ", dir))
  cat("[Save] opened the folder", dir, "\n")
  if (length(here) < length(paths)) paste("Opened, but these files are no longer there:", paste(basename(setdiff(paths, here)), collapse = ", ")) else ""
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
    status <- function(cls, txt, link = "", open = "") output$status <- renderUI(tagList(tags$div(class = paste("bos-ds-status", cls), txt), HTML(open %||% ""),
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
      where <- diagram_placement(tab_id, sp$title %|g|% "text", path = sp$folders %||% character(0), type = sp$type)
      r <- tryCatch(std_deliver(session, b$files, where, dest, drive_kind = drive,
                       bns_meta = if (drive == "bns") list(group = where$group, tab = where$tab, title = sp$title %|g|% "text") else NULL),
                    error = function(e) list(ok = FALSE, text = paste("Saving failed:", conditionMessage(e))))
      if (isTRUE(r$choose)) session$sendCustomMessage("bos-choose-folder", list())
      if (!is.null(r$zip)) { zip_file(r$zip); session$sendCustomMessage("bos-download", list(id = session$ns("dl"))) }
      status(if (isTRUE(r$ok)) "bos-ds-ok" else "bos-ds-err", paste(c(r$text, b$notes), collapse = "\n"), r$link %||% "", r$open)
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

# The look bar above a Save bar: colour palette (shown on the visual at once, www/js/palette.js) and the footer of
# every saved page (Atera Analytics logo, the name, page numbers) with a preview.
STD_PALETTES <- c(atera = "Atera teal (current)", okabe = "Okabe-Ito (colour-blind safe)", tolbright = "Paul Tol Bright",
                  tolmuted = "Paul Tol Muted (report, serif)", dark2 = "ColorBrewer Dark2", set2 = "ColorBrewer Set2 (soft)",
                  carbon = "IBM Carbon (dark)", tableau = "Tableau 10")
STD_NAME_TEXTS <- c("Jose-F. Zubizarreta", "Joseph F. Zubizarreta")   # the footer name: first is the default

std_look_ui <- function(target_id, palette = TRUE, grid = FALSE) {
  look <- paste0(target_id, "_look")
  ch <- sprintf("bosLookChange('%s','%s')", look, target_id)
  if (isTRUE(grid)) return(std_look_grid(target_id, look, ch, palette))
  tags$div(id = look, class = "bos-look-bar",
    tags$span(class = "bos-ds-title", icon("palette"), " Look of the visual and of the saved files"),
    if (palette) tags$div(style = "margin:4px 0",
      tags$label("Colour palette (shown on the visual at once): ", style = "font-weight:normal"),
      tags$select(class = "form-control input-sm bos-look-palette", style = "display:inline-block;width:auto;height:30px", onchange = ch,
                  lapply(names(STD_PALETTES), function(k) tags$option(value = k, STD_PALETTES[[k]]))),
      tags$div(class = "bos-look-source", style = "font-size:12px;color:#5b6475")),
    tags$div("Footer of every page: ",
      tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "logo", onchange = ch), "Atera Analytics logo"),
      tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "name", onchange = ch), "Name"),
      tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "pages", onchange = ch), "Page numbers")),
    # which way the name is written (15 Dec 2026): "Jose-F. Zubizarreta" (default) or "Joseph F. Zubizarreta"
    tags$div(style = "padding-left:20px", "Name shown: ",
      lapply(STD_NAME_TEXTS, function(nm) tags$label(class = "radio-inline",
        tags$input(type = "radio", name = paste0(look, "_nm"), class = "bos-look-nametext", value = nm, checked = if (nm == STD_NAME_TEXTS[1]) NA, onchange = ch),
        tags$span(style = "font-family:DancingScriptX,cursive;font-style:italic;font-size:17px", nm)))),
    tags$div(tags$label(class = "checkbox-inline", style = "padding-left:20px",
      tags$input(type = "checkbox", class = "bos-look-overwrite", checked = NA, onchange = ch), "Overwrite a file of the same name"),
      tags$span(style = "font-size:12px;color:#5b6475", " (off: the new file is saved as \"name (1)\"; folders are never doubled)")),
    tags$div("Quality of saved pictures: ",
      tags$label(class = "radio-inline", tags$input(type = "radio", name = paste0(look, "_q"), class = "bos-look-quality", value = "standard", checked = NA, onchange = ch), "Standard (quick)"),
      tags$label(class = "radio-inline", tags$input(type = "radio", name = paste0(look, "_q"), class = "bos-look-quality", value = "high", onchange = ch), "High (large prints, slower)")),
    tags$div(class = "bos-look-preview", style = "display:none;align-items:center;margin-top:6px;padding:6px 10px;border-top:1px solid rgba(0,0,0,.2)"),
    tags$script(HTML(sprintf("setTimeout(function(){ if (window.bosLookRestore) bosLookRestore('%s','%s'); }, 0);", look, target_id))))
}

std_bar_ui <- function(target_id, title = "Save visualisation", grid = FALSE) {
  tagList(std_look_ui(target_id, grid = grid), std_bar_ui0(target_id, title, grid = grid))
}

# 1.4.47 standard layout: the same controls (same classes, so www/js/bos_save.js reads them as before), with the
# labels in one column on the left and the choices on the right.
std_kv <- function(label, ...) tagList(tags$span(class = "hub-kv-k", label), tags$div(class = "hub-kv-v", ...))
std_look_grid <- function(target_id, look, ch, palette = TRUE) {
  tags$div(id = look, class = "bos-look-bar hub-sub",
    tags$div(class = "hub-sub-hd", role = "button", tabindex = "0", `aria-expanded` = "true",
      tags$i(class = "fa fa-chevron-down hub-chev", `aria-hidden` = "true"), icon("palette"), tags$span(" Look of the visual and of the saved files")),
    tags$div(class = "hub-sub-bd hub-kv",
      if (palette) std_kv("Colour palette",
        tags$select(class = "form-control input-sm bos-look-palette", style = "display:inline-block;width:auto;height:30px", onchange = ch,
                    lapply(names(STD_PALETTES), function(k) tags$option(value = k, STD_PALETTES[[k]]))),
        tags$span(class = "bos-look-source hub-note", style = "margin-left:10px")),
      std_kv("Footer of every page",
        tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "logo", onchange = ch), "Atera Analytics logo"),
        tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "name", onchange = ch), "Name"),
        tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-flag", value = "pages", onchange = ch), "Page numbers")),
      std_kv("Name shown",
        lapply(STD_NAME_TEXTS, function(nm) tags$label(class = "radio-inline",
          tags$input(type = "radio", name = paste0(look, "_nm"), class = "bos-look-nametext", value = nm, checked = if (nm == STD_NAME_TEXTS[1]) NA, onchange = ch),
          tags$span(style = "font-family:DancingScriptX,cursive;font-style:italic;font-size:17px", nm)))),
      std_kv("Same file name",
        tags$label(class = "checkbox-inline", tags$input(type = "checkbox", class = "bos-look-overwrite", checked = NA, onchange = ch), "Overwrite"),
        tags$span(class = "hub-note", style = "margin-left:6px", "Off: the new file is saved as \"name (1)\"; folders are never doubled")),
      std_kv("Picture quality",
        tags$label(class = "radio-inline", tags$input(type = "radio", name = paste0(look, "_q"), class = "bos-look-quality", value = "standard", checked = NA, onchange = ch), "Standard (quick)"),
        tags$label(class = "radio-inline", tags$input(type = "radio", name = paste0(look, "_q"), class = "bos-look-quality", value = "high", onchange = ch), "High (large prints, slower)")),
      tags$div(class = "bos-look-preview", style = "grid-column:1 / -1;display:none;align-items:center;margin-top:6px;padding:6px 10px;border-top:1px solid rgba(0,0,0,.2)")),
    tags$script(HTML(sprintf("setTimeout(function(){ if (window.bosLookRestore) bosLookRestore('%s','%s'); }, 0);", look, target_id))))
}

std_bar_ui0 <- function(target_id, title = "Save visualisation", grid = FALSE) {
  bar <- paste0(target_id, "_stdbar")
  fm <- c("html", STD_PICTURE_FORMATS, "csv", "xlsx")   # CSV data / Excel: the visual's tables (as on the phone)
  defaults <- tryCatch(intersect(gd_load_settings()$default_formats, fm), error = function(e) character(0)) %|g|% c("html", "pdf", "png")
  if (isTRUE(grid)) return(tags$div(id = bar, class = "bos-diagram-save bos-std-bar hub-sub",
    tags$div(class = "hub-sub-hd", role = "button", tabindex = "0", `aria-expanded` = "true",
      tags$i(class = "fa fa-chevron-down hub-chev", `aria-hidden` = "true"), icon("save"), tags$span(" ", title)),
    tags$div(class = "hub-sub-bd hub-kv",
      std_kv("Formats", lapply(fm, function(f) tags$label(class = paste("checkbox-inline", if (f %in% c("csv", "xlsx")) "bos-std-tablefmt"),
        style = if (f %in% c("csv", "xlsx")) "display:none",
        tags$input(type = "checkbox", class = "bos-std-fmt", value = f, checked = if (f %in% defaults) "checked"), STD_VISUAL_FORMATS[[f]]))),
      std_kv("PDF page", std_pdf_select(paste0(bar, "_page"), label = FALSE)),
      std_kv("Folder", std_folder_line()),
      std_kv("",
        tags$button(type = "button", class = "btn btn-success", onclick = sprintf("bosStdSave('%s','%s','folder')", bar, target_id), icon("floppy-disk"), " Save to folder"),
        tags$button(type = "button", class = "btn btn-primary", onclick = sprintf("bosStdSave('%s','%s','drive')", bar, target_id), icon("google-drive"), " Save to Google Drive"),
        tags$button(type = "button", class = "btn btn-info", onclick = sprintf("bosStdSave('%s','%s','zip')", bar, target_id), icon("download"), " Download (zip)")),
      tags$div(class = "bos-std-status", style = "grid-column:1 / -1")),
    tags$script(HTML(sprintf("setTimeout(function(){ if (window.bosStdRestore) bosStdRestore('%s'); }, 0);", bar)))))
  tags$div(id = bar, class = "bos-diagram-save bos-std-bar",
    tags$span(class = "bos-ds-title", icon("save"), " ", title),
    tags$div(lapply(fm, function(f) tags$label(class = paste("checkbox-inline", if (f %in% c("csv", "xlsx")) "bos-std-tablefmt"),
      style = if (f %in% c("csv", "xlsx")) "display:none",   # shown only while the visual holds a table (www/js/bos_save.js)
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
  tags$script(src = hub_v("js/hub_calls.js")),   # 1.4.54: API call count + Stop next to every Generate button
  tags$script(src = hub_v("js/palette.js")),
  tags$script(src = hub_v("js/bos_save.js")),
  tags$script(src = hub_v("js/bos_kg_live.js")),
  tags$script(src = hub_v("js/bos_visualbox.js")),   # three-finger page scroll and the narrow-box button
  tags$style(HTML("
    .bos-std-folder { font-size: 12.5px; color: #5b6475; margin: 4px 0 6px; }
    .bos-std-pagewrap { font-size: 12.5px; margin-right: 10px; }
    .bos-open-saved { margin: 8px 0 2px; white-space: normal; } .bos-open-saved .btn { color: #fff !important; background: #008A82; border-color: #008A82; }
    .bos-std-status { margin-top: 6px; white-space: pre-wrap; font-size: 12.5px; }
    .bos-std-bar .checkbox-inline, .bos-look-bar .checkbox-inline { margin: 0 10px 4px 0; padding-left: 18px; }
    .bos-look-bar { margin-top: 8px; padding: 8px 10px; border: 1px solid #d9e2e6; border-radius: 6px; background: #F4FAF9; color: #002C3C; }
    /* 1.4.23: solid light box, dark text - on a teal page the see-through box was unreadable */
    .bos-look-bar label, .bos-look-bar span, .bos-look-bar .bos-ds-title { color: #002C3C; }
    .bos-look-bar small, .bos-look-bar .help-block, .bos-look-bar .text-muted { color: #4A5A63 !important; }
  ")))

std_save_body <- function() tags$div(style = "position:absolute; left:-10000px; width:1px; height:1px; overflow:hidden;",
  shinyFiles::shinyDirButton("bos_save_dir", "Choose the save folder", "Folder for saved files (Group / Section / item folders go inside it)"),
  downloadButton("bos_std_dl", "download"))

# 1.4.61: an advanced architecture is saved as a real vector SVG (sharp at any size, text stays text), not a picture in an SVG file
std_arch_svg <- function(html) { m <- regmatches(html, regexpr('(?s)<svg[^>]*data-arch="[a-z_]+".*?</svg>(?=\\s*</div>)', html, perl = TRUE)); if (length(m) && nzchar(m)) { m <- sub("max-width:100%;?", "", m); if (!grepl("xmlns=", substr(m, 1, 300), fixed = TRUE)) m <- sub("<svg", '<svg xmlns="http://www.w3.org/2000/svg"', m, fixed = TRUE); m <- gsub("&nbsp;", "&#160;", m, fixed = TRUE); m } else NULL }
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
  # 1.4.55: the footer choice (logo / name / page numbers / name style / palette) is kept by the app, not only by the browser
  look_file <- file.path("_hub_data", "look_settings.json")
  observeEvent(input$bos_look_saved, { try({ dir.create("_hub_data", showWarnings = FALSE); writeLines(as.character(input$bos_look_saved), look_file) }, silent = TRUE) })
  session$onFlushed(function() { if (file.exists(look_file)) try(session$sendCustomMessage("bos-look-load", list(look = paste(readLines(look_file, warn = FALSE), collapse = ""))), silent = TRUE) }, once = TRUE)
  std_zip <- reactiveVal(NULL)
  output$bos_std_dl <- downloadHandler(filename = function() basename(std_zip() %|g|% "saved.zip"),
                                       content = function(file) file.copy(std_zip(), file, overwrite = TRUE), contentType = "application/zip")
  outputOptions(output, "bos_std_dl", suspendWhenHidden = FALSE)
  # the Knowledge pages' bars (bosStdSave in www/js/bos_save.js)
  # "Save, draw & export": a step that stopped in the browser (drawing never appeared, picture failed)
  observeEvent(input$bos_auto_fail, {
    f <- input$bos_auto_fail
    if (exists("auto_pipe_fail", mode = "function")) auto_pipe_fail(session, as.integer(f$step %||% 3), f$msg %||% "The browser could not finish this step.")
  })
  observeEvent(input$bos_std_job, {
    j <- input$bos_std_job
    auto <- nzchar(j$auto %||% "")
    say <- function(cls, txt, open = "") {
      session$sendCustomMessage("bos-std-status", list(bar = j$bar, cls = cls, text = txt, open = open %||% ""))
      if (auto) {   # the last step of "Save, draw & export": say how it ended
        if (identical(cls, "bos-ds-err")) auto_pipe_fail(session, 3, txt)
        else auto_pipe_say(session, paste0("Save, draw & export finished: saved to BigQuery, drawn, and saved as ", paste(toupper(unlist(j$formats)), collapse = ", "), ".
", txt), stay = TRUE, open = open)
      }
    }
    png <- if (nzchar(j$png %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$png)) else NULL
    folders <- strsplit(j$path %||% "", "|", fixed = TRUE)[[1]]
    br <- j$brand %||% list()
    brand <- list(logo = isTRUE(br$logo), name = isTRUE(br$name), pages = !identical(br$pages, FALSE), bg = br$bg %|g|% "#FFFFFF", fg = br$fg %|g|% "#555E6B",
                  nameText = br$nameText %|g|% "Jose-F. Zubizarreta",
                  footer = if (nzchar(j$footer %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$footer)) else NULL)
    spec <- list(title = j$title %|g|% "Visualisation", html = j$html %||% "", text = j$md %||% "", bg = brand$bg,
                 tables = tryCatch(rt_parse(j$tables %||% ""), error = function(e) NULL),   # tables cell by cell (rich PDF / PowerPoint / Excel)
                 graphics = isTRUE(j$graphics),
                 caption = if (nzchar(j$caption %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$caption)) else NULL,
                 vector_svg = std_arch_svg(j$html %||% ""),   # 1.4.61
                 measure = j$measure,   # 1.4.80: css width and small-text size of the captured picture (readable PDF)
                 pdf_top = if (nzchar(j$pdf_top %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$pdf_top)) else NULL,   # 1.4.85
                 pdf_split = suppressWarnings(as.numeric(j$pdf_split %||% NA))[!is.na(suppressWarnings(as.numeric(j$pdf_split %||% NA)))],   # 1.4.86: where the drawing ends (share of the picture's height)
                 pdf_rest = if (nzchar(j$pdf_rest %||% "")) openssl::base64_decode(sub("^data:image/png;base64,", "", j$pdf_rest)) else NULL,
                 has_caption = isTRUE(j$has_caption))   # 1.4.44: the explanation / formulas / sources under a table   # a diagram besides the tables: PDF / PowerPoint keep the whole content as shown
    b <- if (nzchar(j$video %||% "")) tryCatch(std_video_file(j$video, j$video_ext %||% "webm"), error = function(e) e)   # 1.4.45: a recorded animation
         else tryCatch(std_build_files(spec, unlist(j$formats), png, j$page %|g|% "A4", brand = brand), error = function(e) e)
    if (inherits(b, "error")) return(say("bos-ds-err", paste("The files could not be made:", conditionMessage(b))))
    where <- diagram_placement(j$module %|g|% "knowledge", spec$title, path = folders[nzchar(trimws(folders))],
                               type = if (nzchar(j$type %||% "")) j$type else NULL)
    meta <- j$meta %||% list(); meta$title <- spec$title
    meta$type <- where$type; meta$section <- where$section; meta$folders <- gd_local_folders(where)
    if (!nzchar(meta$group %||% "")) meta$group <- where$group
    if (!nzchar(meta$tab %||% "")) meta$tab <- where$tab
    r <- tryCatch(std_deliver(session, b$files, where, j$dest, drive_kind = "bns", bns_meta = meta), error = function(e) list(ok = FALSE, text = paste("Saving failed:", conditionMessage(e))))
    if (isTRUE(r$choose)) session$sendCustomMessage("bos-choose-folder", list())
    if (!is.null(r$zip)) { std_zip(r$zip); session$sendCustomMessage("bos-download", list(id = "bos_std_dl")) }
    say(if (isTRUE(r$ok)) "bos-ds-ok" else "bos-ds-err", paste(c(r$text, b$notes), collapse = "\n"), r$open)
    if (nzchar(j$video_key %||% "")) session$sendCustomMessage("bos-video-done", list(key = j$video_key, ok = isTRUE(r$ok),
      text = if (isTRUE(r$ok)) paste0("Video saved: ", basename(session$userData$std_saved[[length(session$userData$std_saved)]][1] %||% ""), " - in the same folder as the HTML, PDF and PNG.") else paste(c(r$text, b$notes), collapse = " "),
      open = r$open %||% ""))
  })
  observeEvent(input$bos_open_saved, {   # "Open the folder" under a finished save, and in the "finished" message
    cat(sprintf("[Save] 'Open the folder' pressed (save %s)\n", input$bos_open_saved$id %||% "?"))
    p <- tryCatch(session$userData$std_saved[[as.integer(input$bos_open_saved$id)]], error = function(e) NULL)
    if (is.null(p)) return(showNotification("Save the files again first, then open the folder.", type = "warning"))
    msg <- std_open_saved(p)
    if (nzchar(msg)) showNotification(tags$div(style = "white-space:pre-wrap", msg), type = "warning", duration = 12)
    h <- tryCatch(isolate(session$clientData$url_hostname), error = function(e) "") %||% ""
    if (nzchar(h) && !h %in% c("127.0.0.1", "localhost", "::1", "[::1]")) showNotification("The folder opens on the computer that runs the app, not on this device.", type = "message")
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
  if (length(x) >= 2) return(unname(x))
  m <- save_text_bracket_meta(text)   # Hub: the bracket-tag replies carry their metadata by position
  if (is.null(m)) character(0) else unname(c(m$category, m$domain, m$topic, m$title)[nzchar(c(m$category, m$domain, m$topic, m$title))])
}
# Leading "[value]" lines of a bracket-tag reply, read by the order each suite uses.
save_text_bracket_meta <- function(text) {
  L <- trimws(head(strsplit(text %|g|% "", "\n", fixed = TRUE)[[1]], 30)); L <- L[nzchar(L)]
  v <- character(0); for (l in L) { if (grepl("^\\[[^]]+\\]$", l) && !grepl("^\\[[a-z_]+\\]:", l)) v <- c(v, gsub("^\\[|\\]$", "", l)) else break }
  if (length(v) < 3) return(NULL)
  B <- if (exists("BNS_ENV")) BNS_ENV else globalenv(); types <- c(names(get0("DIAGRAM_TYPE_LABELS", B) %||% c()), names(get0("SIXSIGMA_TYPE_LABELS", B) %||% c()))
  lab <- function(t) (get0("DIAGRAM_TYPE_LABELS", B) %||% c())[t] %||% NA
  pick <- function(...) { i <- c(...); out <- v[i]; out[is.na(out)] <- ""; out }
  if (v[1] %in% types) { r <- pick(3, 4, 5, 6); tl <- c(get0("DIAGRAM_TYPE_LABELS", B), get0("SIXSIGMA_TYPE_LABELS", B))[[v[1]]]
    return(list(category = r[1], domain = r[2], topic = r[3], title = r[4], type = sub("\\s*\\(.*\\)\\s*$", "", tl %||% ""))) }
  if (grepl("^[0-9]+$", v[1]) && grepl("^[0-9]+$", v[2] %||% "")) { r <- pick(3, 4, 5, 6); return(list(category = r[1], domain = r[2], topic = r[3], title = r[4], type = "Sankey Flow")) }
  r <- pick(1, 2, 3, 4); list(category = r[1], domain = r[2], topic = r[3], title = r[4], type = "")
}
# Spec for a text save from a Generate tab: folders from the reply, file named "<Type> - <Title>".
save_text_spec <- function(text, default_title, type = NULL) {
  m <- tryCatch(save_text_bracket_meta(text), error = function(e) NULL)
  title <- if (!is.null(m) && nzchar(m$title)) m$title else default_title
  list(title = title, text = text, folders = save_text_folders(text), type = type %||% (if (!is.null(m) && nzchar(m$type)) m$type else NULL))
}
