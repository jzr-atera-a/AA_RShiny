# R/utils_table_rich.R - tables saved as REAL tables, with the look they have on the screen (15 Dec 2026)
#
# A table (e.g. Knowledge & Library > Comparison Tables > Table Viewer) used to go into the PDF and PowerPoint as a
# picture shrunk onto one page: a wide table filled a third of the page with ~5 pt text that could not be selected.
# Now the browser sends every table cell by cell (www/js/bos_save.js bosTablesOf: text, fill, text colour, bold,
# header) and these writers rebuild it:
#   * PDF: vector text (selectable, searchable) at a readable size (10 pt, down to 7 pt for very wide tables), column
#     widths from the content, text wrapped in its cell, the screen's colours (palette included), the header rows
#     repeated on every page, rows never cut; landscape for wide tables; a table too wide even at 7 pt continues on
#     the next pages with its first column repeated. Title, caption, footer (logo / name) and "Page i of n".
#   * PowerPoint: native PowerPoint tables (editable), the same colours, as many 16:9 slides as needed, header
#     repeated, footer picture and slide numbers.
#   * Excel: one sheet per table with the same fills, text colours, bold, wrapped text, column widths and a frozen
#     header.
#   * CSV: the cells as text.
# Pictures (PNG, JPG ...) and HTML are unchanged (they already show the table as on the screen).

# Taken from the Atera Operations Hub (R app 1.4.18) on 20 Dec 2026; here the save bar's tables come from data frames
# (rt_from_df in R/utils_hub_extras.R) rather than from the browser.
if (!exists("SAVE_PDF_PAGES")) SAVE_PDF_PAGES <- list(A4 = c(8.27, 11.69), Letter = c(8.5, 11), A3 = c(11.69, 16.54), A5 = c(5.83, 8.27))
if (!exists(".csv_cell")) .csv_cell <- function(x) ifelse(grepl('[",\n\r]', x), paste0('"', gsub('"', '""', x, fixed = TRUE), '"'), x)

`%|t|%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && (is.na(a) || !nzchar(a)))) b else a

# ------------------------------------------------------------------ the tables sent by the browser

# JSON text -> list of tables: list(caption, line, rows = list of rows, each a list of cells
# list(t, bg, fg, b, h, al)), every row padded to the same number of columns. NULL when there is none.
rt_parse <- function(json) {
  if (is.null(json) || !nzchar(json)) return(NULL)
  x <- tryCatch(jsonlite::fromJSON(json, simplifyVector = FALSE), error = function(e) NULL)
  if (!length(x)) return(NULL)
  cell <- function(c) list(t = as.character(c$t %|t|% ""), bg = toupper(c$bg %|t|% "#FFFFFF"), fg = toupper(c$fg %|t|% "#1F2937"),
                           b = isTRUE(c$b), h = isTRUE(c$h), al = c$al %|t|% "l")
  out <- lapply(x, function(tb) {
    rows <- lapply(tb$rows, function(r) lapply(r, cell))
    n <- max(vapply(rows, length, 1L))
    rows <- lapply(rows, function(r) { if (length(r) < n) r <- c(r, replicate(n - length(r), cell(list()), simplify = FALSE)); r })
    nh <- 0L; for (r in rows) { if (all(vapply(r, function(c) c$h, TRUE))) nh <- nh + 1L else break }
    if (nh == 0L) nh <- 1L
    if (nh >= length(rows)) nh <- 1L
    list(caption = as.character(tb$caption %|t|% ""), line = toupper(tb$line %|t|% "#FFFFFF"), rows = rows, ncol = n, nhead = nh)
  })
  Filter(function(t) length(t$rows) >= 2, out)
}

# ------------------------------------------------------------------ measuring and laying out (needs an open device)

.rt_width <- function(s, fs, bold = FALSE) {
  if (!length(s)) return(numeric(0))
  vapply(s, function(x) graphics::strwidth(x, units = "inches", cex = fs / graphics::par("ps"), font = if (bold) 2 else 1), 1)
}

# Wraps one cell's text into lines no wider than `w` inches.
# Last sensible place to split a long unbreakable run (a URL, a path). Returns 0 when there is none.
.rt_url_break <- function(piece) {
  m <- gregexpr("[/?&=_.-]", piece)[[1]]
  if (length(m) == 1L && m[1] == -1L) return(0L)
  as.integer(max(m))   # break AFTER the separator, so the next line starts a new segment
}

.rt_wrap <- function(text, w, fs, bold) {
  out <- character(0)
  for (para in strsplit(text, "\n", fixed = TRUE)[[1]] %|t|% "") {
    words <- strsplit(para, "\\s+")[[1]]; words <- words[nzchar(words)]
    if (!length(words)) { out <- c(out, ""); next }
    cur <- ""
    for (wd in words) {
      try <- if (nzchar(cur)) paste(cur, wd) else wd
      if (!nzchar(cur) || .rt_width(try, fs, bold) <= w) cur <- try else { out <- c(out, cur); cur <- wd }
      while (.rt_width(cur, fs, bold) > w && nchar(cur) > 1) {   # one word wider than the column: break it
        k <- nchar(cur); while (k > 1 && .rt_width(substr(cur, 1, k), fs, bold) > w) k <- k - 1L
        # Prefer a break just after a URL separator, so a link splits at ".../research/" rather than mid-word.
        # Only if it is not too far back, or a long address would be spread over far more lines than it needs.
        kk <- .rt_url_break(substr(cur, 1, k))
        if (kk > 0 && kk >= k * 0.55) k <- kk
        out <- c(out, substr(cur, 1, k)); cur <- substr(cur, k + 1, nchar(cur))
      }
    }
    out <- c(out, cur)
  }
  if (!length(out)) "" else out
}

# Column groups (a table too wide for the page is continued with its first column repeated), column widths, font
# size, wrapped lines and row heights, for a page `avail_w` inches wide.
rt_layout <- function(tb, avail_w, fs_try = c(10, 9.5, 9, 8.5, 8, 7.5, 7), padx = 0.07, pady = 0.05, max_col = 5) {
  n <- tb$ncol
  natural <- function(fs) {
    minw <- prefw <- numeric(n)
    for (j in seq_len(n)) {
      cells <- lapply(tb$rows, `[[`, j)
      words <- unlist(lapply(cells, function(c) { w <- strsplit(c$t, "\\s+")[[1]]; if (length(w)) w else "" }))
      bold <- any(vapply(cells, function(c) c$b, TRUE))
      wl <- .rt_width(unique(words), fs, bold)
      minw[j] <- min(max(c(wl, 0.25)), max_col) + 2 * padx
      lens <- vapply(cells, function(c) max(.rt_width(strsplit(c$t, "\n", fixed = TRUE)[[1]] %|t|% "", fs, c$b)), 1)
      prefw[j] <- min(max(lens, 0.25) + 2 * padx, max_col)
      prefw[j] <- max(prefw[j], minw[j])
    }
    list(min = minw, pref = prefw)
  }
  fit <- function(cols, nat) {
    mn <- nat$min[cols]; pf <- nat$pref[cols]
    if (sum(pf) <= avail_w) pf * avail_w / sum(pf)                      # room to spare: stretch to the page width
    else mn + (pf - mn) * (avail_w - sum(mn)) / max(sum(pf) - sum(mn), 1e-6)
  }
  for (fs in fs_try) {
    nat <- natural(fs)
    if (sum(nat$min) <= avail_w) { groups <- list(seq_len(n)); break }
    groups <- NULL
  }
  if (is.null(groups)) {   # even at the smallest size: split the columns, first column on every part
    fs <- min(fs_try); nat <- natural(fs); groups <- list(); cur <- 1L
    for (j in seq_len(n)[-1]) {
      if (sum(nat$min[c(cur, j)]) > avail_w && length(cur) > 1) { groups[[length(groups) + 1]] <- cur; cur <- c(1L, j) } else cur <- c(cur, j)
    }
    groups[[length(groups) + 1]] <- cur
  }
  lh <- fs * 1.22 / 72
  parts <- lapply(groups, function(cols) {
    w <- fit(cols, nat)
    lines <- lapply(tb$rows, function(r) lapply(seq_along(cols), function(k) { c <- r[[cols[k]]]; .rt_wrap(c$t, w[k] - 2 * padx, fs, c$b) }))
    heights <- vapply(lines, function(r) max(vapply(r, length, 1L)) * lh + 2 * pady, 1)
    list(cols = cols, widths = w, lines = lines, heights = heights)
  })
  list(fs = fs, lh = lh, padx = padx, pady = pady, parts = parts)
}

# Pages of rows: each page holds the header rows + as many body rows as fit in `avail_h` inches (at least one).
.rt_pages <- function(heights, nhead, avail_h) {
  hh <- sum(heights[seq_len(nhead)]); body <- seq_along(heights)[-seq_len(nhead)]
  pages <- list(); cur <- integer(0); used <- hh
  for (i in body) {
    if (length(cur) && used + heights[i] > avail_h) { pages[[length(pages) + 1]] <- cur; cur <- integer(0); used <- hh }
    cur <- c(cur, i); used <- used + heights[i]
  }
  if (length(cur)) pages[[length(pages) + 1]] <- cur
  pages
}

.rt_dev <- function(file, w, h, title) {
  if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf(file, width = w, height = h, onefile = TRUE, family = "sans")
  else grDevices::pdf(file, width = w, height = h, onefile = TRUE, title = title, useDingbats = FALSE)
}

# ------------------------------------------------------------------ PDF

# Writes the tables as a vector PDF. footer = list(file, pages, bg, fg) as for save_paged_pdf. Returns the page count.
rt_pdf <- function(tables, out_file, page = "A4", title = "", footer = NULL) {
  sz <- SAVE_PDF_PAGES[[page]] %||% SAVE_PDF_PAGES$A4
  wide <- max(vapply(tables, function(t) as.numeric(t$ncol), 1)) > 4
  pw <- if (wide) sz[2] else sz[1]; ph <- if (wide) sz[1] else sz[2]
  m <- 0.45; cw <- pw - 2 * m
  fimg <- if (!is.null(footer$file) && file.exists(footer$file)) magick::image_read(footer$file) else NULL
  fh <- if (!is.null(fimg)) { fi <- magick::image_info(fimg); min(max(cw * fi$height / fi$width, 0.2), 0.55) } else if (isTRUE(footer$pages)) 0.2 else 0
  fw <- if (!is.null(fimg)) fh * fi$width / fi$height else 0   # the footer keeps its shape; at most 0.55 in high, so more rows fit
  bottom <- m * 0.6 + fh + (if (fh > 0) 0.12 else 0)
  bg <- footer$bg %|t|% "#FFFFFF"; fg <- footer$fg %|t|% "#1F2937"
  .rt_dev(out_file, pw, ph, title)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mar = c(0, 0, 0, 0), oma = c(0, 0, 0, 0), ps = 10)
  # plan every page first (for "Page i of n")
  graphics::plot.new()
  plan <- list()
  for (ti in seq_along(tables)) {
    tb <- tables[[ti]]
    lay <- rt_layout(tb, cw)
    head_h <- if (ti == 1 && nzchar(title)) 0.42 else 0.1
    cap_h <- if (nzchar(tb$caption)) 0.3 else 0
    for (pi in seq_along(lay$parts)) {
      pt <- lay$parts[[pi]]
      avail <- ph - m - bottom - 0.42 - cap_h
      for (rows in .rt_pages(pt$heights, tb$nhead, avail)) plan[[length(plan) + 1]] <- list(tb = tb, lay = lay, part = pt, pi = pi, np = length(lay$parts), rows = rows, ti = ti)
    }
  }
  n <- length(plan)
  for (k in seq_len(n)) {
    p <- plan[[k]]; tb <- p$tb; lay <- p$lay; pt <- p$part
    if (k > 1) graphics::plot.new()
    graphics::plot.window(xlim = c(0, pw), ylim = c(0, ph), xaxs = "i", yaxs = "i")
    if (!toupper(bg) %in% c("#FFFFFF", "WHITE")) graphics::rect(0, 0, pw, ph, col = bg, border = NA)
    y <- ph - m
    # title (every page, so a printed page says what it is) + caption with the "n columns" badge
    if (nzchar(title)) {
      graphics::text(m, y - 0.08, title, adj = c(0, 1), font = 2, cex = 13 / 10, col = "#002C3C")
      if (p$np > 1) graphics::text(pw - m, y - 0.1, sprintf("columns part %d of %d", p$pi, p$np), adj = c(1, 1), cex = 0.8, col = fg)
      y <- y - 0.42
    }
    if (nzchar(tb$caption)) {
      graphics::text(m, y - 0.06, tb$caption, adj = c(0, 1), cex = 0.95, col = "#334155")
      y <- y - 0.3
    }
    xs <- m + c(0, cumsum(pt$widths))
    draw_row <- function(i, y) {
      h <- pt$heights[i]; r <- tb$rows[[i]]
      for (k2 in seq_along(pt$cols)) {
        c <- r[[pt$cols[k2]]]
        graphics::rect(xs[k2], y - h, xs[k2 + 1], y, col = c$bg, border = tb$line %|t|% "#FFFFFF", lwd = 0.6)
        ln <- pt$lines[[i]][[k2]]
        for (q in seq_along(ln)) {
          yy <- y - lay$pady - (q - 0.5) * lay$lh
          if (c$al == "c") graphics::text((xs[k2] + xs[k2 + 1]) / 2, yy, ln[q], adj = c(0.5, 0.5), font = if (c$b) 2 else 1, cex = lay$fs / 10, col = c$fg)
          else if (c$al == "r") graphics::text(xs[k2 + 1] - lay$padx, yy, ln[q], adj = c(1, 0.5), font = if (c$b) 2 else 1, cex = lay$fs / 10, col = c$fg)
          else graphics::text(xs[k2] + lay$padx, yy, ln[q], adj = c(0, 0.5), font = if (c$b) 2 else 1, cex = lay$fs / 10, col = c$fg)
        }
      }
      y - h
    }
    ytop <- y
    for (i in seq_len(tb$nhead)) y <- draw_row(i, y)
    for (i in p$rows) y <- draw_row(i, y)
    graphics::rect(xs[1], y, xs[length(xs)], ytop, border = "#9FB8BC", lwd = 0.8)
    if (!is.null(fimg)) graphics::rasterImage(as.raster(fimg), m, m * 0.6, m + fw, m * 0.6 + fh, interpolate = TRUE)
    if (isTRUE(footer$pages)) graphics::text(pw - m, m * 0.6 + 0.06, sprintf("Page %d of %d", k, n), adj = c(1, 0), cex = 0.75, col = fg)
  }
  n
}

# ------------------------------------------------------------------ PowerPoint (native tables)

.rt_hex <- function(c) toupper(sub("^#", "", c %|t|% "FFFFFF"))

rt_pptx <- function(tables, out_file, title = "", footer = NULL) {
  sw <- 12192000; sh <- 6858000; emu <- 914400; m <- 0.35
  cw <- 13.333 - 2 * m
  ff <- if (!is.null(footer$file) && file.exists(footer$file)) footer$file else NULL
  fh <- if (!is.null(ff)) { fi <- magick::image_info(magick::image_read(ff)); max(cw * fi$height / fi$width, 0.25) } else if (isTRUE(footer$pages)) 0.25 else 0
  avail <- 7.5 - 2 * m - 0.55 - (if (fh > 0) fh + 0.15 else 0)
  # measure with a throw-away PDF device (same fonts as the slides' sans)
  tmp <- tempfile(fileext = ".pdf"); grDevices::pdf(tmp, width = 13.333, height = 7.5); on.exit({ grDevices::dev.off(); unlink(tmp) }, add = TRUE)
  graphics::par(ps = 10); graphics::plot.new()
  slides <- list()
  for (tb in tables) {
    lay <- rt_layout(tb, cw, fs_try = c(12, 11, 10, 9, 8) * 0.9)   # slides use Calibri, ~10% narrower than R's Helvetica
    for (pi in seq_along(lay$parts)) {
      pt <- lay$parts[[pi]]
      for (rows in .rt_pages(pt$heights * 1.08, tb$nhead, avail - (if (nzchar(tb$caption)) 0.3 else 0)))
        slides[[length(slides) + 1]] <- list(tb = tb, lay = lay, pt = pt, rows = c(seq_len(tb$nhead), rows), pi = pi, np = length(lay$parts))
    }
  }
  n <- length(slides)
  hex <- .rt_hex
  bgx <- if (!is.null(footer$bg) && hex(footer$bg) != "FFFFFF") sprintf('<p:bg><p:bgPr><a:solidFill><a:srgbClr val="%s"/></a:solidFill><a:effectLst/></p:bgPr></p:bg>', hex(footer$bg)) else ""
  bodies <- lapply(seq_len(n), function(i) {
    s <- slides[[i]]; tb <- s$tb; pt <- s$pt; lay <- s$lay
    ln <- function(side, col) sprintf('<a:%s w="6350"><a:solidFill><a:srgbClr val="%s"/></a:solidFill></a:%s>', side, col, side)
    border <- hex(tb$line %|t|% "#FFFFFF")
    trs <- vapply(s$rows, function(ri) {
      r <- tb$rows[[ri]]; h <- round(pt$heights[ri] * 1.08 * emu)
      tcs <- vapply(seq_along(pt$cols), function(k) {
        c <- r[[pt$cols[k]]]
        paras <- strsplit(c$t, "\n", fixed = TRUE)[[1]] %|t|% ""
        ps <- paste(vapply(paras, function(t) sprintf('<a:p><a:pPr algn="%s"/><a:r><a:rPr lang="en-GB" sz="%d"%s dirty="0"><a:solidFill><a:srgbClr val="%s"/></a:solidFill></a:rPr><a:t>%s</a:t></a:r></a:p>',
          switch(c$al, c = "ctr", r = "r", "l"), round(lay$fs / 0.9 * 100), if (c$b) ' b="1"' else "", hex(c$fg), .x(t)), ""), collapse = "")
        paste0('<a:tc><a:txBody><a:bodyPr/><a:lstStyle/>', ps, '</a:txBody><a:tcPr marL="64008" marR="64008" marT="45720" marB="45720">',
               ln("lnL", border), ln("lnR", border), ln("lnT", border), ln("lnB", border),
               '<a:solidFill><a:srgbClr val="', hex(c$bg), '"/></a:solidFill></a:tcPr></a:tc>')
      }, "")
      paste0('<a:tr h="', h, '">', paste(tcs, collapse = ""), '</a:tr>')
    }, "")
    tw <- round(pt$widths * emu); th <- sum(round(pt$heights[s$rows] * 1.08 * emu))
    top <- m + 0.55 + (if (nzchar(tb$caption)) 0.3 else 0)
    tbl <- paste0('<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id="2" name="Table"/><p:cNvGraphicFramePr><a:graphicFrameLocks noGrp="1"/></p:cNvGraphicFramePr><p:nvPr/></p:nvGraphicFramePr>',
      '<p:xfrm><a:off x="', round(m * emu), '" y="', round(top * emu), '"/><a:ext cx="', sum(tw), '" cy="', th, '"/></p:xfrm>',
      '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/table"><a:tbl><a:tblPr firstRow="1"/><a:tblGrid>',
      paste(sprintf('<a:gridCol w="%d"/>', tw), collapse = ""), '</a:tblGrid>', paste(trs, collapse = ""), '</a:tbl></a:graphicData></a:graphic></p:graphicFrame>')
    tbox <- function(id, x, y, w, h, text, sz, bold, col) paste0('<p:sp><p:nvSpPr><p:cNvPr id="', id, '" name="Text ', id, '"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>',
      '<p:spPr><a:xfrm><a:off x="', round(x * emu), '" y="', round(y * emu), '"/><a:ext cx="', round(w * emu), '" cy="', round(h * emu), '"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>',
      '<p:txBody><a:bodyPr wrap="square" lIns="0" tIns="0" rIns="0" bIns="0" anchor="t"/><a:lstStyle/><a:p><a:r><a:rPr lang="en-GB" sz="', sz, '"', if (bold) ' b="1"' else "",
      '><a:solidFill><a:srgbClr val="', col, '"/></a:solidFill></a:rPr><a:t>', .x(text), '</a:t></a:r></a:p></p:txBody></p:sp>')
    head <- tbox(3, m, m, cw, 0.45, paste0(title %|t|% "Table", if (s$np > 1) sprintf("  (columns part %d of %d)", s$pi, s$np) else ""), 2000, TRUE, "002C3C")
    cap <- if (nzchar(tb$caption)) tbox(4, m, m + 0.5, cw, 0.3, tb$caption, 1200, FALSE, "334155") else ""
    fpic <- if (!is.null(ff)) paste0('<p:pic><p:nvPicPr><p:cNvPr id="5" name="Footer" descr="Footer"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/></p:cNvPicPr><p:nvPr/></p:nvPicPr>',
      '<p:blipFill><a:blip r:embed="rId3"/><a:stretch><a:fillRect/></a:stretch></p:blipFill>',
      '<p:spPr><a:xfrm><a:off x="', round(m * emu), '" y="', round((7.5 - m - fh) * emu), '"/><a:ext cx="', round(cw * emu), '" cy="', round(fh * emu), '"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>') else ""
    fnum <- if (isTRUE(footer$pages)) tbox(6, 13.333 - m - 2, 7.5 - m - 0.25, 2, 0.25, sprintf("%d / %d", i, n), 1000, FALSE, hex(footer$fg %|t|% "#555E6B")) else ""
    paste0(.XML_HEAD, '<p:sld xmlns:a="', .NS_A, '" xmlns:r="', .NS_R, '" xmlns:p="', .NS_P, '"><p:cSld>', bgx, '<p:spTree>',
      '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>',
      '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>',
      head, cap, tbl, fpic, fnum, '</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>')
  })
  .rt_pptx_package(bodies, out_file, title, footer_png = ff)
  n
}

# The PowerPoint package around ready-made slide XMLs (same parts as save_paged_pptx).
.rt_pptx_package <- function(bodies, out_file, title, footer_png = NULL) {
  n <- length(bodies); files <- list(); overrides <- pres_rels <- sld_ids <- character(0)
  for (i in seq_len(n)) {
    files[[sprintf("ppt/slides/slide%d.xml", i)]] <- bodies[[i]]
    files[[sprintf("ppt/slides/_rels/slide%d.xml.rels", i)]] <- paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>',
      if (!is.null(footer_png)) paste0('<Relationship Id="rId3" Type="', .NS_R, '/image" Target="../media/footer.png"/>') else "", '</Relationships>')
    overrides <- c(overrides, sprintf('<Override PartName="/ppt/slides/slide%d.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>', i))
    pres_rels <- c(pres_rels, sprintf('<Relationship Id="rId%d" Type="%s/slide" Target="slides/slide%d.xml"/>', i + 1, .NS_R, i))
    sld_ids <- c(sld_ids, sprintf('<p:sldId id="%d" r:id="rId%d"/>', 255 + i, i + 1))
  }
  all <- list(
    "[Content_Types].xml" = paste0(.XML_HEAD, '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
      '<Default Extension="png" ContentType="image/png"/><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
      '<Default Extension="xml" ContentType="application/xml"/>',
      '<Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>',
      '<Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>',
      '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>',
      '<Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>',
      '<Override PartName="/ppt/presProps.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presProps+xml"/>',
      '<Override PartName="/ppt/viewProps.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.viewProps+xml"/>',
      '<Override PartName="/ppt/tableStyles.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.tableStyles+xml"/>',
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>',
      paste(overrides, collapse = ""), '</Types>'),
    "_rels/.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/officeDocument" Target="ppt/presentation.xml"/>',
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/></Relationships>'),
    "docProps/core.xml" = .core_props(title),
    "ppt/presentation.xml" = paste0(.XML_HEAD, '<p:presentation xmlns:a="', .NS_A, '" xmlns:r="', .NS_R, '" xmlns:p="', .NS_P, '" saveSubsetFonts="1">',
      '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst><p:sldIdLst>', paste(sld_ids, collapse = ""), '</p:sldIdLst>',
      '<p:sldSz cx="12192000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>', .save_template("defaultTextStyle.xml"), '</p:presentation>'),
    "ppt/_rels/presentation.xml.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/slideMaster" Target="slideMasters/slideMaster1.xml"/>', paste(pres_rels, collapse = ""),
      sprintf('<Relationship Id="rId%d" Type="%s/presProps" Target="presProps.xml"/>', n + 2, .NS_R),
      sprintf('<Relationship Id="rId%d" Type="%s/viewProps" Target="viewProps.xml"/>', n + 3, .NS_R),
      sprintf('<Relationship Id="rId%d" Type="%s/theme" Target="theme/theme1.xml"/>', n + 4, .NS_R),
      sprintf('<Relationship Id="rId%d" Type="%s/tableStyles" Target="tableStyles.xml"/>', n + 5, .NS_R), '</Relationships>'),
    "ppt/presProps.xml" = paste0(.XML_HEAD, '<p:presentationPr xmlns:a="', .NS_A, '" xmlns:r="', .NS_R, '" xmlns:p="', .NS_P, '"/>'),
    "ppt/viewProps.xml" = paste0(.XML_HEAD, '<p:viewPr xmlns:a="', .NS_A, '" xmlns:r="', .NS_R, '" xmlns:p="', .NS_P, '"><p:normalViewPr><p:restoredLeft sz="15620"/><p:restoredTop sz="94660"/></p:normalViewPr>',
      '<p:gridSpacing cx="76200" cy="76200"/></p:viewPr>'),
    "ppt/tableStyles.xml" = paste0(.XML_HEAD, '<a:tblStyleLst xmlns:a="', .NS_A, '" def="{5C22544A-7EE6-4342-B048-85BDC9FD1C3A}"/>'),
    "ppt/slideMasters/slideMaster1.xml" = .save_template("slideMaster1.xml"),
    "ppt/slideMasters/_rels/slideMaster1.xml.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>',
      '<Relationship Id="rId2" Type="', .NS_R, '/theme" Target="../theme/theme1.xml"/></Relationships>'),
    "ppt/slideLayouts/slideLayout1.xml" = .save_template("slideLayout1.xml"),
    "ppt/slideLayouts/_rels/slideLayout1.xml.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/slideMaster" Target="../slideMasters/slideMaster1.xml"/></Relationships>'),
    "ppt/theme/theme1.xml" = .save_template("theme1.xml"))
  if (!is.null(footer_png)) all[["ppt/media/footer.png"]] <- readBin(footer_png, "raw", n = file.info(footer_png)$size)
  .save_office_zip(c(all, files), out_file)
}

# ------------------------------------------------------------------ Excel and CSV

rt_xlsx <- function(tables, out_file, title = "") {
  wb <- openxlsx::createWorkbook()
  base <- substr(trimws(gsub("[][*?/\\\\:]", " ", title %|t|% "Table")) %|t|% "Table", 1, 26)
  for (ti in seq_along(tables)) {
    tb <- tables[[ti]]; nm <- if (ti == 1) base else paste(base, ti)
    openxlsx::addWorksheet(wb, nm, gridLines = FALSE)
    m <- do.call(rbind, lapply(tb$rows, function(r) vapply(r, function(c) c$t, "")))
    openxlsx::writeData(wb, nm, as.data.frame(m, stringsAsFactors = FALSE), colNames = FALSE)
    # one style per distinct look (fill, text colour, bold), applied to all its cells at once
    key <- character(0); rr <- integer(0); cc <- integer(0)
    for (i in seq_along(tb$rows)) for (j in seq_len(tb$ncol)) { c <- tb$rows[[i]][[j]]; key <- c(key, paste(c$bg, c$fg, c$b, c$al)); rr <- c(rr, i); cc <- c(cc, j) }
    for (k in unique(key)) {
      p <- strsplit(k, " ", fixed = TRUE)[[1]]
      st <- openxlsx::createStyle(fgFill = p[1], fontColour = p[2], textDecoration = if (p[3] == "TRUE") "bold" else NULL, wrapText = TRUE, valign = "top",
                                  halign = switch(p[4], c = "center", r = "right", "left"), border = "TopBottomLeftRight", borderColour = tb$line %|t|% "#DCE7E6")
      w <- key == k
      openxlsx::addStyle(wb, nm, st, rows = rr[w], cols = cc[w], gridExpand = FALSE, stack = FALSE)
    }
    lens <- apply(m, 2, function(v) max(nchar(unlist(strsplit(v, "\n", fixed = TRUE)) %|t|% "")))
    openxlsx::setColWidths(wb, nm, cols = seq_len(tb$ncol), widths = pmin(pmax(lens * 1.1 + 2, 10), 48))
    openxlsx::freezePane(wb, nm, firstActiveRow = tb$nhead + 1, firstActiveCol = 2)
  }
  openxlsx::saveWorkbook(wb, out_file, overwrite = TRUE)
  rt_xlsx_tidy(out_file)
  TRUE
}

# openxlsx can list drawing parts it never writes (xl/drawings/...), and Excel then offers to "repair" the file.
# Drops every relationship that points at a part missing from the package. Safe to run on any .xlsx.
rt_xlsx_tidy <- function(file) {
  tryCatch({
    d <- tempfile("xl"); dir.create(d); on.exit(unlink(d, recursive = TRUE), add = TRUE)
    utils::unzip(file, exdir = d)
    have <- list.files(d, recursive = TRUE, all.files = TRUE)
    changed <- FALSE
    for (r in grep("_rels/[^/]*\\.rels$", have, value = TRUE)) {
      x <- paste(readLines(file.path(d, r), warn = FALSE, encoding = "UTF-8"), collapse = "")
      base <- dirname(dirname(r))
      rels <- regmatches(x, gregexpr("<Relationship [^>]*/>", x))[[1]]
      for (rl in rels) {
        if (grepl('TargetMode="External"', rl, fixed = TRUE)) next
        tg <- sub('.*Target="([^"]*)".*', "\\1", rl)
        path <- if (startsWith(tg, "/")) sub("^/", "", tg) else file.path(if (base == ".") "" else base, tg)
        parts <- strsplit(path, "/", fixed = TRUE)[[1]]; parts <- parts[nzchar(parts) & parts != "."]
        st <- character(0); for (q in parts) { if (q == "..") st <- head(st, -1) else st <- c(st, q) }
        if (!paste(st, collapse = "/") %in% have) { x <- sub(rl, "", x, fixed = TRUE); changed <- TRUE }
      }
      if (changed) writeLines(x, file.path(d, r), useBytes = TRUE)
    }
    # a sheet that still points at a removed drawing must not keep <drawing>/<legacyDrawing> tags
    if (changed) for (sh in grep("^xl/worksheets/sheet[0-9]+\\.xml$", have, value = TRUE)) {
      rf <- file.path(d, dirname(sh), "_rels", paste0(basename(sh), ".rels"))
      ids <- if (file.exists(rf)) regmatches(rl <- paste(readLines(rf, warn = FALSE), collapse = ""), gregexpr('Id="[^"]*"', rl))[[1]] else character(0)
      x <- paste(readLines(file.path(d, sh), warn = FALSE, encoding = "UTF-8"), collapse = "")
      for (tag in c("drawing", "legacyDrawing")) {
        m <- regmatches(x, gregexpr(paste0("<", tag, ' r:id="[^"]*"/>'), x))[[1]]
        for (t in m) { id <- sub('.*r:id="([^"]*)".*', 'Id="\\1"', t); if (!id %in% ids) x <- sub(t, "", x, fixed = TRUE) }
      }
      writeLines(x, file.path(d, sh), useBytes = TRUE)
    }
    if (changed) {
      unlink(file); old <- setwd(d); on.exit(setwd(old), add = TRUE)
      zip::zip(file, files = have, mode = "mirror")
    }
    invisible(changed)
  }, error = function(e) invisible(FALSE))
}

rt_csv <- function(tables) {
  paste(vapply(tables, function(tb) paste(vapply(tb$rows, function(r) paste(.csv_cell(vapply(r, function(c) c$t, "")), collapse = ","), ""), collapse = "\r\n"), ""),
        collapse = "\r\n\r\n")
}
