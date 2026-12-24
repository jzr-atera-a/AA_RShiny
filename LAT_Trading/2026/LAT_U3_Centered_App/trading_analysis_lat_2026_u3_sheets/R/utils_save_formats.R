# R/utils_save_formats.R - the formats of the standard Save bar in the R app (guide sections 8, 17), the same as the phone
# app's lib/core/visual.dart + save_writers.dart. Everything is made from the content's DATA (a "vis doc"), never from a
# screenshot, so nothing is cropped: every row, every column, the whole chart.
#   vis doc = list(title, subtitle, blocks = list(
#               list(type = "text", text = "...", heading = FALSE),
#               list(type = "table", title = "...", df = data.frame(...), fill = c(NA, "#DCFCE7", ...)),
#               list(type = "image", title = "...", png = "<path to a PNG>")))
#   Visual formats: PDF (A4 / Letter / A3 / A5, portrait / landscape / auto, autoscale), HTML, PowerPoint, PNG, JPG, SVG,
#                   CSV, Excel.   Text formats: Word, PDF, Markdown, Text, HTML, CSV, Excel.
# Word and PowerPoint are written here as XML + zip (no officer needed); PowerPoint uses the same trimmed python-pptx
# template as the phone (R/save_templates). PDF / PNG / JPG / SVG share one layout: every column at its natural width
# (long cells wrapped at spaces, never inside a word), a table too wide for the page continues in column parts with the
# first column repeated, a long table continues on the next page / picture part with its header repeated.
vis_visual_formats <- c("PDF", "HTML", "PowerPoint", "PNG", "JPG", "SVG", "CSV", "Excel")
vis_text_formats <- c("Word", "PDF", "Markdown", "Text", "HTML", "CSV", "Excel")
vis_ext <- c(PDF = "pdf", HTML = "html", PowerPoint = "pptx", PNG = "png", JPG = "jpg", SVG = "svg", CSV = "csv", Excel = "xlsx", Word = "docx", Markdown = "md", Text = "txt")
vis_page_sizes <- list(A4 = c(8.27, 11.69), Letter = c(8.5, 11), A3 = c(11.69, 16.54), A5 = c(5.83, 8.27))

vis_doc <- function(title, blocks = list(), subtitle = "") list(title = title, subtitle = subtitle, blocks = blocks, made = Sys.time())
vis_table <- function(title, df, fill = NULL) { df <- as.data.frame(df, stringsAsFactors = FALSE, check.names = FALSE)
  df[] <- lapply(df, function(x) { x <- if (inherits(x, "POSIXt")) format(x, "%Y-%m-%d %H:%M") else as.character(x); x[is.na(x)] <- ""; x })
  list(type = "table", title = title, df = df, fill = if (is.null(fill)) rep(NA_character_, nrow(df)) else fill) }
vis_text <- function(text, heading = FALSE) list(type = "text", text = paste(text, collapse = "\n"), heading = heading)
vis_tables <- function(d) Filter(function(b) identical(b$type, "table"), d$blocks)
vis_stamp <- function(t = Sys.time()) format(t, "%Y-%m-%d %H:%M")
vis_file_base <- function(name, t = Sys.time()) { b <- gsub("^_+|_+$", "", gsub("[^A-Za-z0-9]+", "_", trimws(name))); paste0(if (nzchar(b)) b else "visual", "_", format(t, "%Y%m%d_%H%M%S")) }
.x <- function(s) { s <- gsub("&", "&amp;", as.character(s), fixed = TRUE); s <- gsub("<", "&lt;", s, fixed = TRUE); gsub(">", "&gt;", s, fixed = TRUE) }

# ---- CSV / HTML / Markdown / Text / Excel --------------------------------------------------------------------------------
vis_write_csv <- function(d, file) { t <- vis_tables(d); con <- file(file, "wb"); on.exit(close(con)); writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), con)
  q <- function(v) ifelse(grepl("[,\"\r\n]", v), paste0("\"", gsub("\"", "\"\"", v, fixed = TRUE), "\""), v)
  for (i in seq_along(t)) { lines <- c(if (length(t) > 1) c(if (i > 1) "", q(t[[i]]$title)), paste(q(names(t[[i]]$df)), collapse = ","), if (nrow(t[[i]]$df)) apply(t[[i]]$df, 1, function(r) paste(q(r), collapse = ",")))
    writeBin(charToRaw(enc2utf8(paste0(paste(lines, collapse = "\r\n"), "\r\n"))), con) }
  invisible(file) }
vis_html <- function(d) { b <- c('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>', .x(d$title), '</title><style>',
    'body{font-family:system-ui,-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:#0F172A;margin:24px;line-height:1.4}h1{color:#002C3C;font-size:22px;margin:0 0 4px}.sub{color:#475569;font-size:13px;margin-bottom:18px}',
    'h2{color:#008A82;font-size:16px;margin:22px 0 8px}.wrap{overflow-x:auto}table{border-collapse:collapse;font-size:12.5px;min-width:50%}th{background:#002C3C;color:#fff;text-align:left;position:sticky;top:0}',
    'th,td{border:1px solid #CBD5E1;padding:5px 8px;vertical-align:top}tr:nth-child(even) td{background:#F8FAFC}img{max-width:100%;height:auto}pre{background:#F1F5F9;padding:10px;white-space:pre-wrap}.n{color:#64748B;font-size:12px}',
    '@media print{.wrap{overflow:visible}th{position:static}tr{page-break-inside:avoid}}</style></head><body><h1>', .x(d$title), '</h1><div class="sub">', if (nzchar(d$subtitle %||% "")) paste0(.x(d$subtitle), " · "), 'Saved ', vis_stamp(d$made), '</div>')
  for (x in d$blocks) b <- c(b, switch(x$type,
    text = if (isTRUE(x$heading)) paste0("<h2>", .x(x$text), "</h2>") else paste0("<p>", gsub("\n", "<br>", .x(x$text), fixed = TRUE), "</p>"),
    table = c(if (nzchar(x$title)) paste0("<h2>", .x(x$title), "</h2>"), sprintf('<div class="n">%d row(s)</div><div class="wrap"><table><thead><tr>', nrow(x$df)), paste0("<th>", .x(names(x$df)), "</th>", collapse = ""), "</tr></thead><tbody>",
              if (nrow(x$df)) vapply(seq_len(nrow(x$df)), function(i) { f <- x$fill[i]; paste0("<tr>", paste0("<td", if (!is.na(f)) sprintf(' style="background:%s"', f) else "", ">", gsub("\n", "<br>", .x(unlist(x$df[i, ])), fixed = TRUE), "</td>", collapse = ""), "</tr>") }, ""),
              "</tbody></table></div>"),
    image = c(if (nzchar(x$title %||% "")) paste0("<h2>", .x(x$title), "</h2>"), sprintf('<img alt="%s" src="data:image/png;base64,%s">', .x(x$title %||% ""), jsonlite::base64_enc(readBin(x$png, "raw", file.info(x$png)$size))))))
  paste0(paste(c(b, "</body></html>"), collapse = ""), "") }
vis_markdown <- function(d) { cell <- function(s) gsub("\n", "<br>", gsub("|", "\\|", s, fixed = TRUE), fixed = TRUE); o <- c(paste("#", d$title), "")
  for (x in d$blocks) o <- c(o, switch(x$type, text = c(if (isTRUE(x$heading)) paste("##", x$text) else x$text, ""),
    table = c(if (nzchar(x$title)) c(paste("##", x$title), ""), paste0("| ", paste(cell(names(x$df)), collapse = " | "), " |"), paste0("| ", paste(rep("---", ncol(x$df)), collapse = " | "), " |"),
              if (nrow(x$df)) apply(x$df, 1, function(r) paste0("| ", paste(cell(r), collapse = " | "), " |")), ""),
    image = c(sprintf("_Figure: %s (picture saved in the PNG / PDF formats)_", x$title %||% "chart"), "")))
  paste(o, collapse = "\n") }
vis_text_file <- function(d) { o <- c(d$title, strrep("=", nchar(d$title)), "")
  for (x in d$blocks) o <- c(o, switch(x$type, text = c(x$text, ""), image = c(sprintf("[Figure: %s]", x$title %||% ""), ""),
    table = { df <- x$df; w <- pmin(60, pmax(nchar(names(df)), if (nrow(df)) vapply(df, function(v) max(nchar(gsub("\n", " ", v))), 0) else 0))
      ln <- function(r) trimws(paste(vapply(seq_along(r), function(j) { v <- gsub("\n", " ", r[j]); if (nchar(v) > w[j]) paste0(substr(v, 1, w[j] - 1), "…") else formatC(v, width = -w[j]) }, ""), collapse = "  "), "right")
      c(if (nzchar(x$title)) c(x$title, strrep("-", nchar(x$title))), ln(names(df)), paste(strrep("-", w), collapse = "  "), if (nrow(df)) apply(df, 1, ln), "") }))
  paste(o, collapse = "\n") }
vis_write_xlsx <- function(d, file) { t <- vis_tables(d); wb <- openxlsx::createWorkbook(); used <- character(0)
  sheet <- function(n) { n <- substr(trimws(gsub("[][\\\\/?*:]", " ", n)), 1, 28); if (!nzchar(n)) n <- "Table"; k <- n; i <- 2; while (tolower(k) %in% tolower(used)) { k <- paste(n, i); i <- i + 1 }; used <<- c(used, k); k }
  if (!length(t)) t <- list(vis_table(d$title, data.frame(Text = unlist(strsplit(paste(vapply(Filter(function(b) b$type == "text", d$blocks), `[[`, "", "text"), collapse = "\n"), "\n")))))
  for (x in t) { s <- sheet(if (nzchar(x$title)) x$title else d$title); df <- x$df
    df[] <- lapply(df, function(v) { n <- suppressWarnings(as.numeric(v)); if (length(v) && all(grepl("^-?[0-9]+(\\.[0-9]+)?$", v[nzchar(v)])) && any(nzchar(v))) n else v })
    openxlsx::addWorksheet(wb, s); openxlsx::writeData(wb, s, df, headerStyle = openxlsx::createStyle(textDecoration = "bold", fgFill = "#D9E2F3")); openxlsx::freezePane(wb, s, firstRow = TRUE)
    openxlsx::setColWidths(wb, s, seq_len(ncol(df)), widths = pmin(60, pmax(8, nchar(names(df)) + 2, if (nrow(df)) vapply(x$df, function(v) max(nchar(v)) + 2, 0) else 0))) }
  openxlsx::saveWorkbook(wb, file, overwrite = TRUE); invisible(file) }

# ---- Word (.docx) as XML + zip ------------------------------------------------------------------------------------------
vis_write_docx <- function(d, file) { tmp <- tempfile("docx"); dir.create(file.path(tmp, "_rels"), recursive = TRUE); dir.create(file.path(tmp, "word", "_rels"), recursive = TRUE); dir.create(file.path(tmp, "word", "media"))
  p <- function(t, bold = FALSE, size = 22, color = NULL, italic = FALSE) paste0("<w:p><w:r><w:rPr>", if (bold) "<w:b/>" else "", if (italic) "<w:i/>" else "", if (!is.null(color)) sprintf('<w:color w:val="%s"/>', color) else "",
    sprintf('<w:sz w:val="%d"/>', size), "</w:rPr>", paste(sprintf('<w:t xml:space="preserve">%s</w:t>', .x(strsplit(t, "\n", fixed = TRUE)[[1]])), collapse = "<w:br/>"), "</w:r></w:p>")
  cellx <- function(t, w, head = FALSE, fill = NA) paste0(sprintf('<w:tc><w:tcPr><w:tcW w:w="%d" w:type="dxa"/>', w), if (head) '<w:shd w:val="clear" w:color="auto" w:fill="D9E2F3"/>' else if (!is.na(fill)) sprintf('<w:shd w:val="clear" w:color="auto" w:fill="%s"/>', sub("#", "", fill)) else "", "</w:tcPr>", p(t, bold = head, size = 18), "</w:tc>")
  body <- c(p(d$title, bold = TRUE, size = 32, color = "002C3C"), if (nzchar(d$subtitle %||% "")) p(d$subtitle, italic = TRUE, size = 20, color = "475569")); rels <- character(0); n <- 0
  for (x in d$blocks) {
    if (x$type == "text") body <- c(body, if (isTRUE(x$heading)) p(x$text, bold = TRUE, size = 26, color = "008A82") else vapply(strsplit(x$text, "\n\\s*\n")[[1]], p, ""))
    if (x$type == "table") { df <- x$df; ln <- pmin(40, pmax(4, nchar(names(df)), if (nrow(df)) vapply(df, function(v) max(nchar(v)), 0) else 0)); w <- round(9600 * ln / sum(ln))
      body <- c(body, if (nzchar(x$title)) p(x$title, bold = TRUE, size = 24, color = "008A82"), '<w:tbl><w:tblPr><w:tblW w:w="9600" w:type="dxa"/><w:tblBorders><w:top w:val="single" w:sz="4" w:color="A6A6A6"/><w:left w:val="single" w:sz="4" w:color="A6A6A6"/><w:bottom w:val="single" w:sz="4" w:color="A6A6A6"/><w:right w:val="single" w:sz="4" w:color="A6A6A6"/><w:insideH w:val="single" w:sz="4" w:color="A6A6A6"/><w:insideV w:val="single" w:sz="4" w:color="A6A6A6"/></w:tblBorders></w:tblPr>',
        "<w:tblGrid>", paste0(sprintf('<w:gridCol w:w="%d"/>', w), collapse = ""), "</w:tblGrid>", '<w:tr><w:trPr><w:tblHeader/></w:trPr>', paste(mapply(cellx, names(df), w, MoreArgs = list(head = TRUE)), collapse = ""), "</w:tr>",
        if (nrow(df)) vapply(seq_len(nrow(df)), function(i) paste0("<w:tr>", paste(mapply(cellx, unlist(df[i, ]), w, MoreArgs = list(fill = x$fill[i])), collapse = ""), "</w:tr>"), ""), "</w:tbl>", "<w:p/>") }
    if (x$type == "image") { n <- n + 1; file.copy(x$png, file.path(tmp, "word", "media", sprintf("image%d.png", n))); dm <- dim(png::readPNG(x$png)); cx <- 5669280; cy <- round(cx * dm[1] / dm[2])
      rels <- c(rels, sprintf('<Relationship Id="rIdImg%d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/image%d.png"/>', n, n))
      body <- c(body, sprintf('<w:p><w:r><w:drawing><wp:inline><wp:extent cx="%d" cy="%d"/><wp:docPr id="%d" name="Figure %d"/><a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="%d" name="image%d.png"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="rIdImg%d"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="%d" cy="%d"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>', cx, cy, n, n, n, n, n, cx, cy),
        if (nzchar(x$title %||% "")) p(sprintf("Figure: %s (own work, drawn by the app from the data)", x$title), italic = TRUE, size = 18)) } }
  w <- function(f, s) writeLines(enc2utf8(s), file.path(tmp, f), useBytes = TRUE, sep = "")
  w("[Content_Types].xml", '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>')
  w("_rels/.rels", '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>')
  w("word/_rels/document.xml.rels", paste0('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">', paste(rels, collapse = ""), "</Relationships>"))
  w("word/document.xml", paste0('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"><w:body>',
    paste(body, collapse = ""), '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>'))
  unlink(file); zip::zipr(file, list.files(tmp, full.names = TRUE, all.files = TRUE, no.. = TRUE)); unlink(tmp, recursive = TRUE); invisible(file) }

# ---- the shared layout for PDF / PNG / JPG / SVG -----------------------------------------------------------------------------
# items: list(h = height in inches, draw = function(y) ..., header = the table header item to repeat on a new page)
vis_layout <- function(d, width_in, cex = 0.72, fit = TRUE, min_cex = 0.55) { pad <- 0.45; cw <- width_in - 2 * pad; items <- list(); lh <- function(cx) 0.19 * cx / 0.72
  add <- function(h, draw, header = NULL) items[[length(items) + 1]] <<- list(h = h, draw = draw, header = header)
  txt <- function(s, x, y, cx, font = 1, col = "#0F172A") graphics::text(x, y, s, adj = c(0, 1), cex = cx, font = font, col = col)
  wrapw <- function(s, w_in, cx) { out <- character(0); for (para in strsplit(s, "\n", fixed = TRUE)[[1]]) { words <- strsplit(para, " ", fixed = TRUE)[[1]]; line <- ""
      for (wd in words) { cand <- if (nzchar(line)) paste(line, wd) else wd; if (nzchar(line) && graphics::strwidth(cand, units = "inches", cex = cx) > w_in) { out <- c(out, line); line <- wd } else line <- cand }
      out <- c(out, line) }; if (!length(out)) "" else out }
  tl <- wrapw(d$title, cw, cex * 1.6); add(length(tl) * lh(cex * 1.6) + 0.35, function(y) { for (k in seq_along(tl)) txt(tl[k], pad, y - (k - 1) * lh(cex * 1.6), cex * 1.6, 2, "#002C3C"); txt(paste0(if (nzchar(d$subtitle %||% "")) paste0(d$subtitle, " · "), "Saved ", vis_stamp(d$made)), pad, y - length(tl) * lh(cex * 1.6) - 0.05, cex * 0.85, 1, "#475569") })
  for (x in d$blocks) {
    if (x$type == "text") { cx <- if (isTRUE(x$heading)) cex * 1.25 else cex; l <- wrapw(x$text, cw, cx); add(length(l) * lh(cx) + 0.12, local({ l <- l; cx <- cx; hd <- isTRUE(x$heading); function(y) for (k in seq_along(l)) txt(l[k], pad, y - (k - 1) * lh(cx), cx, if (hd) 2 else 1, if (hd) "#008A82" else "#0F172A") })) }
    if (x$type == "image") { im <- png::readPNG(x$png); w <- min(cw, dim(im)[2] / 150); h <- w * dim(im)[1] / dim(im)[2]
      if (nzchar(x$title %||% "")) add(lh(cex * 1.25) + 0.08, local({ t <- x$title; function(y) txt(t, pad, y, cex * 1.25, 2, "#008A82") }))
      add(h + 0.15, local({ im <- im; w <- w; h <- h; function(y) graphics::rasterImage(im, pad, y - h, pad + w, y) })) }
    if (x$type == "table") { df <- x$df; cx <- cex
      natural <- function(cx) vapply(seq_along(df), function(j) { v <- c(names(df)[j], df[[j]]); v60 <- substr(gsub("\n", " ", v), 1, 60); words <- unlist(strsplit(v, "[ \n]"))
        max(graphics::strwidth(v60, units = "inches", cex = cx), if (length(words)) graphics::strwidth(words, units = "inches", cex = cx) else 0) + 0.12 }, 0)
      if (fit) { nat <- sum(natural(cex)); if (nat > cw) cx <- max(min_cex, cex * cw / nat) }
      wj <- pmin(natural(cx), cw)
      # column parts: greedy, balanced, column 1 repeated when it is narrow (as on the phone)
      key <- length(wj) > 1 && wj[1] <= cw / 3
      greedy <- function(lim) { bands <- list(); cur <- 1L; used <- wj[1]; if (length(wj) > 1) for (j in 2:length(wj)) { if (used + wj[j] > lim && length(cur) > (if (key && length(bands)) 1 else 0)) { bands[[length(bands) + 1]] <- cur; cur <- if (key) c(1L, j) else j; used <- (if (key) wj[1] else 0) + wj[j] } else { cur <- c(cur, j); used <- used + wj[j] } }
        c(bands, list(cur)) }
      bands <- if (sum(wj) <= cw) list(seq_along(wj)) else { best <- greedy(cw); out <- best; for (f in seq(0.95, 0.4, by = -0.05)) { b <- greedy(cw * f); if (length(b) > length(best)) break; out <- b }; out }
      for (bi in seq_along(bands)) { cols <- bands[[bi]]; ww <- wj[cols] * cw / sum(wj[cols])
        label <- if (length(bands) == 1) x$title else sprintf("%s (columns %d-%d of %d)", x$title, min(cols[cols > 1 | bi == 1]), max(cols), ncol(df))
        if (nzchar(label)) add(lh(cex * 1.2) + 0.06, local({ t <- label; function(y) txt(t, pad, y, cex * 1.2, 2, "#008A82") }))
        if (bi == 1) add(lh(cex * 0.85) + 0.04, local({ t <- sprintf("%d row(s), %d column(s)%s", nrow(df), ncol(df), if (length(bands) > 1) sprintf("; too wide for one page: the columns continue in %d parts", length(bands)) else ""); function(y) txt(t, pad, y, cex * 0.85, 1, "#64748B") }))
        rowitem <- function(vals, head, fill, ww) { force(vals); force(head); force(fill); force(ww); cells <- lapply(seq_along(vals), function(k) wrapw(vals[k], ww[k] - 0.1, cx)); h <- max(lengths(cells)) * lh(cx) + 0.08
          list(h = h, draw = function(y) { xx <- pad; for (k in seq_along(cells)) { bg <- if (head) "#D9E2F3" else if (!is.na(fill)) fill else NA
            graphics::rect(xx, y - h, xx + ww[k], y, col = bg, border = "#A6A6A6", lwd = 0.6); for (m in seq_along(cells[[k]])) txt(cells[[k]][m], xx + 0.05, y - 0.04 - (m - 1) * lh(cx), cx, if (head) 2 else 1); xx <- xx + ww[k] } }) }
        hd <- rowitem(names(df)[cols], TRUE, NA, ww); add(hd$h, hd$draw)
        if (nrow(df)) for (i in seq_len(nrow(df))) { r <- rowitem(unlist(df[i, cols]), FALSE, x$fill[i], ww); add(r$h, r$draw, header = hd) }
        add(0.15, function(y) NULL) } } }
  items }

.vis_open_measure <- function() { grDevices::pdf(NULL, width = 8.27, height = 11.69); graphics::par(mar = c(0, 0, 0, 0)) }
# PDF: pages of the chosen size; a page that starts inside a table repeats its header
vis_write_pdf <- function(d, file, size = "A4", orient = "auto", fit = TRUE) { wh <- vis_page_sizes[[size]] %||% vis_page_sizes$A4
  .vis_open_measure(); wide <- any(vapply(vis_tables(d), function(x) sum(vapply(c(list(names(x$df)), as.list(x$df)), function(v) max(graphics::strwidth(substr(as.character(v), 1, 60), units = "inches", cex = 0.55)), 0)) + 0.9 > wh[1], TRUE)); grDevices::dev.off()
  if (orient == "landscape" || (orient == "auto" && wide)) wh <- rev(wh)
  if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf(file, width = wh[1], height = wh[2], onefile = TRUE) else grDevices::pdf(file, width = wh[1], height = wh[2])
  on.exit(grDevices::dev.off()); graphics::par(mar = c(0, 0, 0, 0)); items <- vis_layout(d, wh[1], fit = fit); top <- wh[2] - 0.45; bottom <- 0.45; page <- 0
  newpage <- function() { graphics::plot.new(); graphics::plot.window(c(0, wh[1]), c(0, wh[2]), xaxs = "i", yaxs = "i"); page <<- page + 1
    graphics::text(wh[1] / 2, 0.22, sprintf("%s · page %d", d$title, page), cex = 0.55, col = "#64748B"); top }
  y <- newpage(); for (it in items) { if (y - it$h < bottom && y < top - 0.01) { y <- newpage(); if (!is.null(it$header)) { it$header$draw(y); y <- y - it$header$h } }; it$draw(y); y <- y - it$h }
  invisible(file) }
# PNG / JPG / SVG: one picture at full width; parts under 12 000 px (and about 40 million pixels) with the header repeated
vis_write_picture <- function(d, file, fmt = "PNG", dpi = 150) { .vis_open_measure(); items0 <- vis_layout(d, 8.27, fit = FALSE)
  # the width the widest table needs, from 8.27 to 40 inches
  need <- max(8.27, vapply(vis_tables(d), function(x) 0.9 + sum(vapply(c(list(names(x$df)), as.list(x$df)), function(v) min(5.6, max(graphics::strwidth(substr(as.character(v), 1, 60), units = "inches", cex = 0.72)) + 0.12), 0)), 0))
  W <- min(40, need); items <- vis_layout(d, W, fit = FALSE); grDevices::dev.off(); rm(items0)
  maxH <- min(12000, 40e6 / (W * dpi)) / dpi; parts <- list(list()); h <- 0.45
  for (it in items) { if (h + it$h + 0.45 > maxH && length(parts[[length(parts)]])) { parts[[length(parts) + 1]] <- list(); h <- 0.45; if (!is.null(it$header)) { parts[[length(parts)]][[1]] <- it$header; h <- h + it$header$h } }
    parts[[length(parts)]][[length(parts[[length(parts)]]) + 1]] <- it; h <- h + it$h }
  files <- character(0); ext <- vis_ext[[fmt]]
  for (k in seq_along(parts)) { H <- sum(vapply(parts[[k]], `[[`, 0, "h")) + 0.9; f <- if (length(parts) > 1) sub(paste0("\\.", ext, "$"), sprintf("_part%dof%d.%s", k, length(parts), ext), file) else file
    switch(fmt, PNG = grDevices::png(f, width = W, height = H, units = "in", res = dpi, type = if (isTRUE(capabilities("cairo"))) "cairo" else getOption("bitmapType")),
                JPG = grDevices::jpeg(f, width = W, height = H, units = "in", res = dpi, quality = 92, type = if (isTRUE(capabilities("cairo"))) "cairo" else getOption("bitmapType")),
                SVG = grDevices::svg(f, width = W, height = H))
    graphics::par(mar = c(0, 0, 0, 0), bg = "white"); graphics::plot.new(); graphics::plot.window(c(0, W), c(0, H), xaxs = "i", yaxs = "i"); y <- H - 0.45
    for (it in parts[[k]]) { it$draw(y); y <- y - it$h }; grDevices::dev.off(); files <- c(files, f) }
  files }

# ---- PowerPoint: the whole picture, one 16:9 slide per band (the phone's visPptx) ------------------------------------------
vis_pptx_bands <- function(w, h, slideW = 12192000, slideH = 6858000, titleH = 640080) { band <- floor((slideH - titleH - 182880) / (slideW - 2 * 182880) * w)
  if (band <= 0 || h <= band * 1.3) return(list(c(0, h))); lapply(seq(0, h - 1, by = band), function(t) c(t, min(h, t + band))) }
vis_write_pptx <- function(title, png_file, file) { tp <- function(n) paste(readLines(file.path("R", "save_templates", paste0(n, ".xml")), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  dm <- dim(png::readPNG(png_file)); w <- dm[2]; h <- dm[1]; bands <- vis_pptx_bands(w, h); sw <- 12192000; sh <- 6858000; th <- 640080; mx <- 182880; ct <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  tmp <- tempfile("pptx"); for (dd in c("_rels", "docProps", "ppt/_rels", "ppt/slideMasters/_rels", "ppt/slideLayouts/_rels", "ppt/theme", "ppt/slides/_rels", "ppt/media")) dir.create(file.path(tmp, dd), recursive = TRUE)
  wr <- function(f, s) writeLines(enc2utf8(s), file.path(tmp, f), useBytes = TRUE, sep = ""); n <- length(bands)
  wr("[Content_Types].xml", paste0('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/>',
    '<Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/><Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>',
    '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/><Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>',
    '<Override PartName="/ppt/presProps.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presProps+xml"/><Override PartName="/ppt/viewProps.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.viewProps+xml"/><Override PartName="/ppt/tableStyles.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.tableStyles+xml"/>',
    '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>',
    paste0(sprintf('<Override PartName="/ppt/slides/slide%d.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>', seq_len(n)), collapse = ""), "</Types>"))
  wr("_rels/.rels", sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="%s/officeDocument" Target="ppt/presentation.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/><Relationship Id="rId3" Type="%s/extended-properties" Target="docProps/app.xml"/></Relationships>', ct, ct))
  wr("docProps/core.xml", sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>%s</dc:title><dc:creator>LAT U3 Desk</dc:creator></cp:coreProperties>', .x(title)))
  wr("docProps/app.xml", sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Application>LAT U3 Desk</Application><Slides>%d</Slides></Properties>', n))
  wr("ppt/presentation.xml", paste0(sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="%s" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" saveSubsetFonts="1"><p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst><p:sldIdLst>', ct),
    paste0(sprintf('<p:sldId id="%d" r:id="rId%d"/>', 255 + seq_len(n), seq_len(n) + 4), collapse = ""), sprintf('</p:sldIdLst><p:sldSz cx="%d" cy="%d"/><p:notesSz cx="6858000" cy="9144000"/></p:presentation>', sw, sh)))
  wr("ppt/_rels/presentation.xml.rels", paste0(sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="%s/slideMaster" Target="slideMasters/slideMaster1.xml"/><Relationship Id="rId2" Type="%s/presProps" Target="presProps.xml"/><Relationship Id="rId3" Type="%s/viewProps" Target="viewProps.xml"/><Relationship Id="rId4" Type="%s/theme" Target="theme/theme1.xml"/>', ct, ct, ct, ct),
    paste0(sprintf('<Relationship Id="rId%d" Type="%s/slide" Target="slides/slide%d.xml"/>', seq_len(n) + 4, ct, seq_len(n)), collapse = ""), sprintf('<Relationship Id="rId%d" Type="%s/tableStyles" Target="tableStyles.xml"/></Relationships>', n + 5, ct)))
  wr("ppt/slideMasters/slideMaster1.xml", tp("master")); wr("ppt/slideMasters/_rels/slideMaster1.xml.rels", tp("masterRels")); wr("ppt/slideLayouts/slideLayout1.xml", tp("layout")); wr("ppt/slideLayouts/_rels/slideLayout1.xml.rels", tp("layoutRels"))
  wr("ppt/theme/theme1.xml", tp("theme")); wr("ppt/presProps.xml", tp("presProps")); wr("ppt/viewProps.xml", tp("viewProps")); wr("ppt/tableStyles.xml", tp("tableStyles")); file.copy(png_file, file.path(tmp, "ppt", "media", "image1.png"))
  for (i in seq_len(n)) { t <- bands[[i]][1]; b <- bands[[i]][2]; cx <- sw - 2 * mx; cy <- round((b - t) / w * cx); maxCy <- sh - th - 91440 - mx; if (cy > maxCy) { cx <- round(cx * maxCy / cy); cy <- maxCy }; ox <- (sw - cx) %/% 2
    label <- if (n == 1) title else sprintf("%s (%d of %d)", title, i, n)
    wr(sprintf("ppt/slides/slide%d.xml", i), sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="%s" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/><p:sp><p:nvSpPr><p:cNvPr id="2" name="Title"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr><p:spPr><a:xfrm><a:off x="%d" y="91440"/><a:ext cx="%d" cy="%d"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr><p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:rPr lang="en-GB" sz="2000" b="1"><a:solidFill><a:srgbClr val="002C3C"/></a:solidFill></a:rPr><a:t>%s</a:t></a:r></a:p></p:txBody></p:sp><p:pic><p:nvPicPr><p:cNvPr id="3" name="Picture"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/></p:cNvPicPr><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed="rId2"/><a:srcRect t="%d" b="%d"/><a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr><a:xfrm><a:off x="%d" y="%d"/><a:ext cx="%d" cy="%d"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>',
      ct, mx, sw - 2 * mx, th, .x(label), round(100000 * t / h), round(100000 * (h - b) / h), ox, th + 91440, cx, cy))
    wr(sprintf("ppt/slides/_rels/slide%d.xml.rels", i), sprintf('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="%s/slideLayout" Target="../slideLayouts/slideLayout1.xml"/><Relationship Id="rId2" Type="%s/image" Target="../media/image1.png"/></Relationships>', ct, ct)) }
  unlink(file); zip::zipr(file, list.files(tmp, full.names = TRUE, all.files = TRUE, no.. = TRUE)); unlink(tmp, recursive = TRUE); invisible(file) }

# ---- every chosen format into one folder -----------------------------------------------------------------------------------
vis_save_formats <- function(d, formats, dir, name, pdf = list(size = "A4", orient = "auto", fit = TRUE), t = Sys.time()) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE); base <- file.path(dir, vis_file_base(name, t)); out <- character(0); pic <- NULL
  picture <- function() { if (is.null(pic)) pic <<- vis_write_picture(d, paste0(base, ".png"), "PNG"); pic }
  # one table (the save bar on every table): PDF and Excel are written as real tables (R/utils_table_rich.R, from the Atera Hub)
  rich <- if (length(vis_tables(d)) == 1 && exists("rt_from_df")) { tb <- vis_tables(d)[[1]]
    notes <- vapply(Filter(function(b) identical(b$type, "text"), d$blocks), function(b) b$text, "")
    rt_from_df(tb$df %||% tb$data, paste(notes, collapse = " ")) } else NULL
  rich_pdf <- function(file) tryCatch({ rt_pdf(list(rich), file, pdf$size %||% "A4", d$title); file },
    error = function(e) { cat("[Save] table PDF:", conditionMessage(e), "- using the page layout\n"); vis_write_pdf(d, file, pdf$size %||% "A4", pdf$orient %||% "auto", isTRUE(pdf$fit %||% TRUE)) })
  rich_xlsx <- function(file) tryCatch({ rt_xlsx(list(rich), file, d$title); file },
    error = function(e) { cat("[Save] table Excel:", conditionMessage(e), "- using the plain sheet\n"); vis_write_xlsx(d, file) })
  for (f in formats) { file <- paste0(base, ".", vis_ext[[f]])
    out <- c(out, switch(f,
      PDF = if (!is.null(rich)) rich_pdf(file) else vis_write_pdf(d, file, pdf$size %||% "A4", pdf$orient %||% "auto", isTRUE(pdf$fit %||% TRUE)), HTML = { writeLines(enc2utf8(vis_html(d)), file, useBytes = TRUE); file },
      CSV = if (length(vis_tables(d))) vis_write_csv(d, file), Excel = if (!is.null(rich)) rich_xlsx(file) else vis_write_xlsx(d, file), Word = vis_write_docx(d, file),
      Markdown = { writeLines(enc2utf8(vis_markdown(d)), file, useBytes = TRUE); file }, Text = { writeLines(enc2utf8(vis_text_file(d)), file, useBytes = TRUE); file },
      PNG = picture(), JPG = vis_write_picture(d, file, "JPG"), SVG = vis_write_picture(d, file, "SVG"),
      PowerPoint = { p <- picture(); vapply(seq_along(p), function(k) vis_write_pptx(d$title, p[k], if (length(p) > 1) sub("\\.pptx$", sprintf("_part%dof%d.pptx", k, length(p)), file) else file), "") })) }
  if ("PowerPoint" %in% formats && !("PNG" %in% formats)) { unlink(pic); out <- setdiff(out, pic) }
  out <- unique(out[!is.na(out) & nzchar(out)]); ok <- file.exists(out) & file.size(out) > 0
  if (!all(ok)) stop("not written: ", paste(basename(out[!ok]), collapse = ", ")); out }
