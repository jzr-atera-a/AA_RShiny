# R/utils_save_formats.R
# The files of the standard Save bars (same as the Android app's lib/core/export_writers.dart):
#   * from one picture of the WHOLE visual: a PDF on as many pages as it needs (page size A4 / Letter / A3 / A5,
#     landscape when the picture is wider than tall), and a PowerPoint deck (16:9, one or more slides). Each page or
#     slide shows its own band of the picture, cut where the picture has a blank line, so a row of text or a table row
#     is not split.
#   * from text and tables: Word (.docx), Markdown, plain text, Excel (.xlsx), CSV and an HTML table page. Markdown in
#     the text (headings, lists, **bold**, *italic*, `code`, tables) becomes real Word headings, lists, formatting and
#     tables, and its tables also become CSV rows and Excel sheets.
# Packages already used by the app: magick (pictures), zip (via openxlsx), openxlsx. The PowerPoint theme / master /
# layout XML are python-pptx's (MIT), in R/save_templates/.

SAVE_PDF_PAGES <- list(A4 = c(8.27, 11.69), Letter = c(8.5, 11), A3 = c(11.69, 16.54), A5 = c(5.83, 8.27))
SAVE_TEMPLATE_DIR <- "R/save_templates"

`%|s|%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && (is.na(a) || !nzchar(a)))) b else a

# 1.4.62: the pixels of a picture as rows x columns x 3. Some ImageMagick builds (seen on Windows, magick with
# ImageMagick 6.9.13) refuse image_data(x, "rgb") with "Unsupported raw format: rgb" for some pictures (grey or
# palette PNGs, 16-bit depth). Then the picture is turned into 8-bit sRGB first, and as a last resort read as RGBA and
# the alpha dropped. NULL when nothing works: the page cut then simply does not look for a gap (it never stops the save).
# 1.4.63: pixels WITHOUT magick's raw export, which some ImageMagick builds refuse ("Unsupported raw format: rgb" /
# "rgba"): the picture is written as a binary PPM (an ordinary file format) and read back in plain R.
save_ppm_array <- function(img) {
  b <- magick::image_write(magick::image_flatten(magick::image_background(img, "white")), format = "ppm", depth = 8)
  i <- 1L; tok <- character(0)
  while (length(tok) < 4) { while (b[i] %in% as.raw(c(9, 10, 13, 32))) i <- i + 1L
    if (b[i] == as.raw(35)) { while (b[i] != as.raw(10)) i <- i + 1L; next }
    j <- i; while (!(b[j] %in% as.raw(c(9, 10, 13, 32)))) j <- j + 1L; tok <- c(tok, rawToChar(b[i:(j - 1L)])); i <- j }
  stopifnot(tok[1] == "P6"); w <- as.integer(tok[2]); h <- as.integer(tok[3]); mx <- as.integer(tok[4]); i <- i + 1L
  px <- as.integer(b[i:(i + w * h * 3L - 1L)]); if (mx != 255L) px <- round(px * 255 / mx)
  aperm(array(px, c(3L, w, h)), c(3L, 2L, 1L))
}
# A picture for graphics::rasterImage(): magick's own as.raster() first, the PPM route when that is refused.
save_raster <- function(img) {
  r <- tryCatch(grDevices::as.raster(img), error = function(e) NULL); if (!is.null(r)) return(r)
  r <- tryCatch(grDevices::as.raster(magick::image_convert(img, colorspace = "sRGB", type = "TrueColor", depth = 8)), error = function(e) NULL); if (!is.null(r)) return(r)
  a <- save_ppm_array(img); d <- dim(a)
  structure(matrix(grDevices::rgb(a[, , 1], a[, , 2], a[, , 3], maxColorValue = 255), nrow = d[1], ncol = d[2]), class = "raster")
}
save_rgb_array <- function(img) {
  try1 <- function(f) tryCatch(f(), error = function(e) NULL)
  a <- try1(function() as.integer(magick::image_data(img, "rgb")))
  if (is.null(a)) a <- try1(function() as.integer(magick::image_data(magick::image_convert(img, colorspace = "sRGB", type = "TrueColor", depth = 8), "rgb")))
  if (is.null(a)) a <- try1(function() { b <- as.integer(magick::image_data(magick::image_background(magick::image_convert(img, colorspace = "sRGB", depth = 8), "white"), "rgba")); b[, , 1:3, drop = FALSE] })
  if (is.null(a)) a <- try1(function() save_ppm_array(img))
  if (is.null(a) || length(dim(a)) != 3) NULL else a
}

# ------------------------------------------------------------------ cutting a tall picture into pages

# Bands (rows, 0-based [start, end)) of at most `band` rows covering the whole picture. Each cut moves up (at most a
# fifth of a band) to a row that looks the same as the row above it (no text or drawing crosses it).
# 1.4.43: a cut goes BETWEEN blocks when it can: the lowest gap (a few rows of one colour across the whole width) in the
# lower 45% of the page, so a boxed block (Formulas, Explanation) is not cut in two. NA when there is none.
save_gap_cut <- function(img, w, from, to, need = 4L) {
  if (to - from < need + 2L) return(NA_integer_)
  reg <- magick::image_crop(img, sprintf("%dx%d+0+%d", w, to - from, from))
  a <- save_rgb_array(reg); if (is.null(a)) return(NA_integer_); d <- dim(a)          # rows x columns x 3
  flat <- rep(TRUE, d[1])
  for (k in 1:3) { m <- a[, , k, drop = FALSE]; dim(m) <- d[1:2]; flat <- flat & (apply(abs(m - m[, 1]), 1, max) <= 6) }
  run <- 0L
  for (r in seq(d[1], 1L)) { run <- if (flat[r]) run + 1L else 0L; if (run >= need) return(as.integer(from + r - 1L + need %/% 2L)) }
  NA_integer_
}
save_page_bands <- function(img, band, first = band) {   # 1.4.86: `first` = room left on the first page
  info <- magick::image_info(img); w <- info$width; h <- info$height
  band0 <- max(1L, as.integer(band)); out <- list(); y <- 0L
  while (y < h) {
    band <- if (!length(out) && y == 0L) max(1L, as.integer(first)) else band0
    end <- y + band
    if (end >= h) { out[[length(out) + 1]] <- c(y, h); break }
    gap <- save_gap_cut(img, w, max(y + 1L, end - (band * 45L) %/% 100L), end)
    if (!is.na(gap) && gap > y) { out[[length(out) + 1]] <- c(y, gap); y <- gap; next }
    lowest <- max(y + 1L, end - band %/% 5L)
    reg <- magick::image_crop(img, sprintf("%dx%d+0+%d", w, end - lowest + 2L, lowest - 1L))
    a <- save_rgb_array(reg)     # rows x columns x 3
    cut <- end; if (is.null(a)) { out[[length(out) + 1]] <- c(y, cut); y <- cut; next }
    for (r in seq(end, lowest)) {
      i <- r - lowest + 2L                                # row r in the region (row lowest-1 is index 1)
      if (i < 2 || i > dim(a)[1]) next
      if (max(abs(a[i, , ] - a[i - 1L, , ])) <= 14) { cut <- r; break }
    }
    out[[length(out) + 1]] <- c(y, cut)
    y <- cut
  }
  out
}

.save_layout <- function(w, h, pw, ph, margin, single_factor, reserve = 0) {
  cw <- pw - 2 * margin; ch <- ph - 2 * margin - reserve
  width_fit <- cw / w
  if (h * width_fit <= ch * single_factor) list(single = TRUE, scale = min(cw / w, ch / h), band = h)
  else list(single = FALSE, scale = width_fit, band = floor(ch / width_fit))
}

# The whole picture (PNG file) on PDF pages of `page`. Returns the number of pages.
# footer: list(file = PNG of the logo / name strip or NULL, pages = TRUE/FALSE, bg = page colour, fg = text colour)
# 1.4.80 (owner, 30 Dec 2026): text on a saved PDF must be readable - at least 8 pt. A drawing too wide for that on one
# page width is cut into side-by-side columns of pages ("Part 2 of 3"), each at full page width. measure: list(css_w,
# font_px) from the browser (bos_save.js). Unknown measure -> 1 column, as before.
SAVE_PDF_MIN_PT <- 8
save_pdf_cols <- function(measure, page = "A4", max_cols = 6) {
  cw <- tryCatch(as.numeric(measure$css_w), error = function(e) NA); fp <- tryCatch(as.numeric(measure$font_px), error = function(e) NA)
  if (!length(cw) || !length(fp) || is.na(cw) || is.na(fp) || cw <= 0 || fp <= 0) return(1L)
  sz <- SAVE_PDF_PAGES[[page]] %||% SAVE_PDF_PAGES$A4; page_pt <- (sz[1] - 2 * 28 / 72) * 72
  pt <- fp * page_pt / cw                         # printed size of the small text at one column
  as.integer(max(1, min(max_cols, ceiling(SAVE_PDF_MIN_PT / pt - 1e-9))))
}
save_paged_pdf <- function(png_file, out_file, page = "A4", title = "", footer = NULL, one_page = FALSE, cols = 1L) {
  img <- magick::image_read(png_file)
  info <- magick::image_info(img); w <- info$width; h <- info$height
  sz <- SAVE_PDF_PAGES[[page]] %||% SAVE_PDF_PAGES$A4
  landscape <- FALSE   # 1.4.56 (owner 26 Dec 2026): every saved PDF page is portrait (A4 by default), whatever the picture's shape
  pw <- if (landscape) sz[2] else sz[1]; ph <- if (landscape) sz[1] else sz[2]
  m <- 28 / 72
  fimg <- if (!is.null(footer$file)) magick::image_read(footer$file) else NULL
  cw <- pw - 2 * m
  fh <- if (!is.null(fimg)) { fi <- magick::image_info(fimg); max(cw * fi$height / fi$width, 14 / 72) } else if (isTRUE(footer$pages)) 14 / 72 else 0
  reserve <- if (fh > 0) fh + 6 / 72 else 0
  cols <- if (isTRUE(one_page)) 1L else max(1L, as.integer(cols %||% 1L))
  hdr <- if (cols > 1) 12 / 72 else 0             # room for "Part 2 of 3" at the top
  # the columns: equal widths with a small overlap so nothing is lost at a cut
  sw <- ceiling(w / cols); ov <- if (cols > 1) round(w * 0.015) else 0
  strips <- lapply(seq_len(cols), function(c) { x0 <- max(0, (c - 1) * sw - ov); x1 <- min(w, c * sw + ov); c(x0, x1) })
  # 1.4.44: always the full page width (owner, 25 Dec 2026): what does not fit goes on the next page, cut in a gap;
  # nothing is shrunk to squeeze onto one page. one_page: shrunk onto one page (canvases).
  pages <- list()
  for (c in seq_along(strips)) {
    sx <- strips[[c]]; simg <- if (cols > 1) magick::image_crop(img, sprintf("%dx%d+%d+0", sx[2] - sx[1], h, sx[1])) else img
    sw_c <- sx[2] - sx[1]
    lay <- .save_layout(sw_c, h, pw, ph, m, if (isTRUE(one_page)) Inf else 1, reserve + hdr)
    bands <- if (lay$single) list(c(0L, h)) else save_page_bands(simg, lay$band)
    for (b in bands) pages[[length(pages) + 1]] <- list(col = c, x = sx, b = b, scale = lay$scale)
    if (cols > 1) rm(simg)
  }
  grDevices::pdf(out_file, width = pw, height = ph, title = title %|s|% "Atera Operations Hub", onefile = TRUE, useDingbats = FALSE)
  on.exit(grDevices::dev.off(), add = TRUE)
  for (pi in seq_along(pages)) {
    P <- pages[[pi]]; b <- P$b; sx <- P$x
    graphics::par(mar = c(0, 0, 0, 0), oma = c(0, 0, 0, 0))
    graphics::plot.new()
    graphics::plot.window(xlim = c(0, pw), ylim = c(0, ph), xaxs = "i", yaxs = "i")
    crop <- magick::image_crop(img, sprintf("%dx%d+%d+%d", sx[2] - sx[1], b[2] - b[1], sx[1], b[1]))
    bw <- (sx[2] - sx[1]) * P$scale; bh <- (b[2] - b[1]) * P$scale
    x0 <- (pw - bw) / 2
    if (!is.null(footer$bg) && !toupper(footer$bg) %in% c("#FFFFFF", "WHITE")) graphics::rect(0, 0, pw, ph, col = footer$bg, border = NA)
    top <- ph - m - hdr   # 1.4.44: every page starts at the top of the page (owner, 25 Dec 2026); centred left to right by x0
    if (cols > 1) graphics::text(pw - m, ph - m * 0.55, sprintf("Part %d of %d, left to right", P$col, cols),
                                 adj = c(1, 1), cex = 0.7, col = footer$fg %||% "#555E6B")
    graphics::rasterImage(save_raster(crop), x0, top - bh, x0 + bw, top, interpolate = TRUE)
    if (!is.null(fimg)) graphics::rasterImage(save_raster(fimg), m, m * 0.6, m + cw, m * 0.6 + fh, interpolate = TRUE)
    if (isTRUE(footer$pages)) graphics::text(pw - m, m * 0.6 + 4 / 72, sprintf("Page %d of %d", (footer$offset %||% 0L) + pi, footer$total %||% length(pages)),
                                             adj = c(1, 0), cex = 0.75, col = footer$fg %||% "#555E6B")
    rm(crop); gc()   # 1.4.66: one page's picture in memory at a time
  }
  length(pages)
}

# ------------------------------------------------------------------ PowerPoint

.x <- function(s) { s <- gsub("&", "&amp;", s, fixed = TRUE); s <- gsub("<", "&lt;", s, fixed = TRUE); s <- gsub(">", "&gt;", s, fixed = TRUE)
  s <- gsub('"', "&quot;", s, fixed = TRUE); gsub("[\x01-\x08\x0B\x0C\x0E-\x1F]", "", s, perl = TRUE) }
.NS_A <- "http://schemas.openxmlformats.org/drawingml/2006/main"
.NS_R <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
.NS_P <- "http://schemas.openxmlformats.org/presentationml/2006/main"
.REL_NS <- "http://schemas.openxmlformats.org/package/2006/relationships"
.XML_HEAD <- '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'

.save_template <- function(name) paste(readLines(file.path(SAVE_TEMPLATE_DIR, name), encoding = "UTF-8", warn = FALSE), collapse = "\n")

.core_props <- function(title) {
  now <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  paste0(.XML_HEAD, '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" ',
         'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" ',
         'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:title>', .x(title), '</dc:title><dc:creator>Atera Operations Hub</dc:creator>',
         '<dcterms:created xsi:type="dcterms:W3CDTF">', now, '</dcterms:created><dcterms:modified xsi:type="dcterms:W3CDTF">', now,
         '</dcterms:modified></cp:coreProperties>')
}

# Writes `files` (named list: path inside the zip -> character or raw) as an Office zip (the first name first).
.save_office_zip <- function(files, out_file) {
  dir <- tempfile("office"); dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  for (n in names(files)) {
    p <- file.path(dir, n); dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE)
    v <- files[[n]]
    if (is.raw(v)) writeBin(v, p) else { con <- file(p, "wb"); writeBin(charToRaw(enc2utf8(v)), con); close(con) }
  }
  if (file.exists(out_file)) unlink(out_file)
  zip::zip(normalizePath(out_file, mustWork = FALSE), files = names(files), root = dir, mode = "mirror")
  invisible(out_file)
}

# The picture on 16:9 slides. Fits a slide at full width: one slide. Taller: full slide
# width, continued on the next slides (each slide crops its band of the same embedded picture). Returns the slides.
save_paged_pptx <- function(png_file, out_file, title = "", footer = NULL, one_page = FALSE) {
  img <- magick::image_read(png_file); info <- magick::image_info(img); w <- info$width; h <- info$height
  sw <- 12192000; sh <- 6858000; m <- 228600
  cw <- sw - 2 * m
  ff <- footer$file
  fh <- if (!is.null(ff)) { fi <- magick::image_info(magick::image_read(ff)); max(round(cw * fi$height / fi$width), 228600) } else if (isTRUE(footer$pages)) 228600 else 0
  ch <- sh - 2 * m - (if (fh > 0) fh + 45720 else 0)
  hex <- function(c) toupper(sub("^#", "", c %||% "FFFFFF"))
  bgx <- if (!is.null(footer$bg) && hex(footer$bg) != "FFFFFF") sprintf('<p:bg><p:bgPr><a:solidFill><a:srgbClr val="%s"/></a:solidFill><a:effectLst/></p:bgPr></p:bg>', hex(footer$bg)) else ""
  width_fit <- cw / w
  single <- isTRUE(one_page) || h * width_fit <= ch   # 1.4.44: full slide width always; the rest goes on the next slides
  scale <- if (single) min(cw / w, ch / h) else width_fit
  bands <- if (single) list(c(0L, h)) else save_page_bands(img, floor(ch / scale))
  files <- list()
  overrides <- character(0); pres_rels <- character(0); sld_ids <- character(0)
  n <- length(bands)
  for (i in seq_len(n)) {
    y0 <- bands[[i]][1]; y1 <- bands[[i]][2]
    cx <- round(w * scale); cy <- round((y1 - y0) * scale)
    x <- round((sw - cx) / 2); y <- m   # 1.4.45: every slide starts at the top (owner, 25 Dec 2026), centred left to right
    crop <- if (single) "" else sprintf('<a:srcRect t="%d" b="%d"/>', round(y0 / h * 100000), round((h - y1) / h * 100000))
    name <- if (n == 1) title else sprintf("%s (%d of %d)", title, i, n)
    fpic <- if (!is.null(ff)) paste0('<p:pic><p:nvPicPr><p:cNvPr id="3" name="Footer" descr="Footer"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/></p:cNvPicPr><p:nvPr/></p:nvPicPr>',
      '<p:blipFill><a:blip r:embed="rId3"/><a:stretch><a:fillRect/></a:stretch></p:blipFill>',
      '<p:spPr><a:xfrm><a:off x="', m, '" y="', sh - m - fh, '"/><a:ext cx="', cw, '" cy="', fh, '"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>') else ""
    fnum <- if (isTRUE(footer$pages)) paste0('<p:sp><p:nvSpPr><p:cNvPr id="4" name="Slide number"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>',
      '<p:spPr><a:xfrm><a:off x="', sw - m - 1828800, '" y="', sh - m - 228600, '"/><a:ext cx="1828800" cy="228600"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>',
      '<p:txBody><a:bodyPr wrap="none" lIns="0" tIns="0" rIns="0" bIns="0" anchor="b"/><a:lstStyle/><a:p><a:pPr algn="r"/><a:r><a:rPr lang="en-GB" sz="1000"><a:solidFill><a:srgbClr val="',
      hex(footer$fg %||% "#555E6B"), '"/></a:solidFill></a:rPr><a:t>', i, ' / ', n, '</a:t></a:r></a:p></p:txBody></p:sp>') else ""
    files[[sprintf("ppt/slides/slide%d.xml", i)]] <- paste0(.XML_HEAD, '<p:sld xmlns:a="', .NS_A, '" xmlns:r="', .NS_R, '" xmlns:p="', .NS_P, '"><p:cSld>', bgx, '<p:spTree>',
      '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>',
      '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>',
      '<p:pic><p:nvPicPr><p:cNvPr id="2" name="Picture 1" descr="', .x(name), '"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/></p:cNvPicPr><p:nvPr/></p:nvPicPr>',
      '<p:blipFill><a:blip r:embed="rId2"/>', crop, '<a:stretch><a:fillRect/></a:stretch></p:blipFill>',
      '<p:spPr><a:xfrm><a:off x="', x, '" y="', y, '"/><a:ext cx="', cx, '" cy="', cy, '"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>',
      fpic, fnum, '</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>')
    files[[sprintf("ppt/slides/_rels/slide%d.xml.rels", i)]] <- paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>',
      '<Relationship Id="rId2" Type="', .NS_R, '/image" Target="../media/image1.png"/>',
      if (!is.null(ff)) paste0('<Relationship Id="rId3" Type="', .NS_R, '/image" Target="../media/footer.png"/>') else "", '</Relationships>')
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
      '<p:sldSz cx="', sw, '" cy="', sh, '"/><p:notesSz cx="6858000" cy="9144000"/>', .save_template("defaultTextStyle.xml"), '</p:presentation>'),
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
    "ppt/theme/theme1.xml" = .save_template("theme1.xml"),
    "ppt/media/image1.png" = readBin(png_file, "raw", n = file.info(png_file)$size))
  if (!is.null(ff)) all[["ppt/media/footer.png"]] <- readBin(ff, "raw", n = file.info(ff)$size)
  .save_office_zip(c(all, files), out_file)
  n
}

# ------------------------------------------------------------------ text: a small Markdown reader

.md_cells <- function(line) {
  s <- trimws(line)
  if (startsWith(s, "|")) s <- substring(s, 2)
  if (endsWith(s, "|") && !endsWith(s, "\\|")) s <- substring(s, 1, nchar(s) - 1)
  s <- gsub("\\|", "\001", s, fixed = TRUE)
  trimws(gsub("\001", "|", strsplit(s, "|", fixed = TRUE)[[1]], fixed = TRUE))
}
.MD_SEP <- "^\\s*\\|?\\s*:?-{2,}:?\\s*(\\|\\s*:?-{2,}:?\\s*)*\\|?\\s*$"

# Splits Markdown-ish text into blocks: list(kind = h / p / li / code / hr / table, text, level, number, header, rows).
save_parse_text <- function(text) {
  text <- text %|s|% ""
  lines <- strsplit(gsub("\r\n?", "\n", text), "\n", fixed = TRUE)[[1]]
  out <- list(); para <- character(0)
  add <- function(b) out[[length(out) + 1]] <<- b
  flush <- function() { if (length(para)) add(list(kind = "p", text = trimws(paste(para, collapse = " ")))); para <<- character(0) }
  i <- 1L; n <- length(lines)
  while (i <= n) {
    raw <- lines[i]; line <- sub("\\s+$", "", raw); t <- trimws(line)
    if (startsWith(t, "```")) {
      flush(); code <- character(0); i <- i + 1L
      while (i <= n && !startsWith(trimws(lines[i]), "```")) { code <- c(code, lines[i]); i <- i + 1L }
      add(list(kind = "code", text = paste(code, collapse = "\n"))); i <- i + 1L; next
    }
    if (!nzchar(t)) { flush(); i <- i + 1L; next }
    if (grepl("|", t, fixed = TRUE) && i < n && grepl(.MD_SEP, lines[i + 1L]) && grepl("-", lines[i + 1L], fixed = TRUE)) {
      flush(); header <- .md_cells(t); rows <- list(); i <- i + 2L
      while (i <= n && grepl("|", trimws(lines[i]), fixed = TRUE) && nzchar(trimws(lines[i]))) {
        cc <- .md_cells(lines[i]); length(cc) <- length(header); cc[is.na(cc)] <- ""
        rows[[length(rows) + 1]] <- cc; i <- i + 1L
      }
      add(list(kind = "table", header = header, rows = rows)); next
    }
    h <- regmatches(t, regexec("^(#{1,6})\\s+(.*)$", t))[[1]]
    if (length(h)) { flush(); add(list(kind = "h", text = trimws(sub("\\s#+$", "", h[3])), level = min(3L, nchar(h[2])))); i <- i + 1L; next }
    if (grepl("^([-*_])(\\s*\\1){2,}$", t, perl = TRUE)) { flush(); add(list(kind = "hr")); i <- i + 1L; next }
    indent <- nchar(line) - nchar(sub("^\\s+", "", line))
    b <- regmatches(t, regexec("^[-*+\u2022]\\s+(.*)$", t))[[1]]
    if (length(b)) { flush(); add(list(kind = "li", text = b[2], level = min(2L, indent %/% 2L), number = "")); i <- i + 1L; next }
    nb <- regmatches(t, regexec("^(\\d{1,3}[.)])\\s+(.*)$", t))[[1]]
    if (length(nb)) { flush(); add(list(kind = "li", text = nb[3], level = min(2L, indent %/% 2L), number = nb[2])); i <- i + 1L; next }
    para <- c(para, t)
    if (grepl("  $", raw)) flush()
    i <- i + 1L
  }
  flush()
  out
}

# The tables in a text (Markdown tables): list of list(header, rows).
save_text_tables <- function(text) Filter(Negate(is.null), lapply(save_parse_text(text), function(b) if (identical(b$kind, "table")) b))

# Inline Markdown without its marks.
save_plain_inline <- function(s) {
  s <- gsub("\\[([^\\]]+)\\]\\(([^)]+)\\)", "\\1 (\\2)", s, perl = TRUE)
  s <- gsub("\\*\\*(.+?)\\*\\*|__(.+?)__", "\\1\\2", s, perl = TRUE)
  s <- gsub("(?<![\\w*])\\*(?!\\s)(.+?)(?<!\\s)\\*(?![\\w*])|(?<![\\w_])_(?!\\s)(.+?)(?<!\\s)_(?![\\w_])", "\\1\\2", s, perl = TRUE)
  gsub("`([^`]+)`", "\\1", s, perl = TRUE)
}

# ------------------------------------------------------------------ plain text, Markdown, HTML table, CSV, Excel

.df_rows <- function(data) {
  if (is.null(data) || !is.data.frame(data) || !nrow(data) || !ncol(data)) return(NULL)
  m <- as.data.frame(lapply(data, function(v) { v <- as.character(v); v[is.na(v)] <- ""; v }), stringsAsFactors = FALSE, check.names = FALSE)
  list(header = names(data), rows = lapply(seq_len(nrow(m)), function(i) unname(unlist(m[i, , drop = TRUE]))))
}

.text_table <- function(header, rows) {
  cell <- function(r, k) gsub("\\s*\n\\s*", " ", save_plain_inline(if (k <= length(r)) r[k] else ""))
  all <- c(list(header), rows)
  widths <- vapply(seq_along(header), function(k) max(vapply(all, function(r) nchar(cell(r, k)), 0L)), 0L)
  line <- function(r) sub("\\s+$", "", paste(vapply(seq_along(header), function(k) formatC(cell(r, k), width = -widths[k]), ""), collapse = "  "))
  paste(c(line(header), paste(strrep("-", widths), collapse = "  "), vapply(rows, line, "")), collapse = "\n")
}

save_plain_text <- function(title, subtitle = "", text = "", data = NULL) {
  out <- c(title, strrep("=", min(80, max(3, nchar(title)))))
  if (nzchar(subtitle)) out <- c(out, subtitle)
  out <- c(out, "")
  bl <- save_parse_text(text)
  for (i in seq_along(bl)) {
    k <- bl[[i]]
    out <- switch(k$kind,
      h = { t <- save_plain_inline(k$text); c(out, t, strrep(if (k$level == 1) "=" else "-", min(80, max(3, nchar(t)))), "") },
      li = c(out, paste0(strrep("  ", k$level), if (nzchar(k$number)) k$number else "-", " ", save_plain_inline(k$text)),
             if (i == length(bl) || bl[[i + 1]]$kind != "li") ""),
      code = c(out, k$text, ""),
      hr = c(out, strrep("-", 40), ""),
      table = c(out, .text_table(k$header, k$rows), ""),
      c(out, save_plain_inline(k$text), ""))
  }
  d <- .df_rows(data)
  if (!is.null(d)) out <- c(out, .text_table(d$header, d$rows))
  paste0(sub("\\s+$", "", paste(out, collapse = "\n")), "\n")
}

.md_cell <- function(s) gsub("\\s*\n\\s*", " ", gsub("|", "\\|", s, fixed = TRUE))
save_markdown <- function(title, subtitle = "", text = "", data = NULL) {
  out <- paste0("# ", title, "\n\n")
  if (nzchar(subtitle)) out <- paste0(out, "_", subtitle, "_\n\n")
  if (nzchar(trimws(text))) out <- paste0(out, trimws(text), "\n\n")
  d <- .df_rows(data)
  if (!is.null(d)) out <- paste0(out, "| ", paste(.md_cell(d$header), collapse = " | "), " |\n| ", paste(rep("---", length(d$header)), collapse = " | "), " |\n",
                                 paste(vapply(d$rows, function(r) paste0("| ", paste(.md_cell(r), collapse = " | "), " |"), ""), collapse = "\n"), "\n")
  paste0(sub("\\s+$", "", out), "\n")
}

.h <- function(s) htmltools::htmlEscape(s)
save_table_html <- function(title, subtitle = "", text = "", data = NULL, created = format(Sys.time(), "%Y-%m-%d %H:%M:%S")) {
  tbl <- function(header, rows) paste0('<table><thead><tr>', paste0('<th>', .h(save_plain_inline(header)), '</th>', collapse = ""), '</tr></thead><tbody>',
    paste(vapply(rows, function(r) paste0('<tr>', paste0('<td>', .h(save_plain_inline(c(r, rep("", max(0, length(header) - length(r))))[seq_along(header)])), '</td>', collapse = ""), '</tr>'), ""), collapse = ""),
    '</tbody></table>')
  b <- c('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
         '<title>', .h(title), '</title><style>body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:24px;color:#1d2433;background:#fff}',
         'h1{font-size:22px;margin:0 0 4px;color:#002C3C}.sub{color:#5b6475;margin:0 0 16px}table{border-collapse:collapse;margin:12px 0;font-size:13px}',
         'th,td{border:1px solid #cfdcdf;padding:5px 9px;text-align:left;vertical-align:top}th{background:#008A82;color:#fff}tr:nth-child(even) td{background:#f4f9f9}',
         'pre{background:#f6f8fa;padding:10px;border-radius:6px;overflow:auto}footer{margin-top:20px;color:#8a93a5;font-size:12px}</style></head><body>',
         '<h1>', .h(title), '</h1>', if (nzchar(subtitle)) c('<p class="sub">', .h(subtitle), '</p>'))
  in_list <- FALSE
  for (k in save_parse_text(text)) {
    if (k$kind != "li" && in_list) { b <- c(b, "</ul>"); in_list <- FALSE }
    b <- c(b, switch(k$kind,
      h = sprintf("<h%d>%s</h%d>", k$level + 1, .h(save_plain_inline(k$text)), k$level + 1),
      li = c(if (!in_list) "<ul>", sprintf('<li style="margin-left:%dpx">%s%s</li>', k$level * 18, if (nzchar(k$number)) paste0(.h(k$number), " ") else "", .h(save_plain_inline(k$text)))),
      code = paste0("<pre>", .h(k$text), "</pre>"), hr = "<hr>", table = tbl(k$header, k$rows),
      paste0("<p>", .h(save_plain_inline(k$text)), "</p>")))
    if (k$kind == "li") in_list <- TRUE
  }
  if (in_list) b <- c(b, "</ul>")
  d <- .df_rows(data); if (!is.null(d)) b <- c(b, tbl(d$header, d$rows))
  paste0(paste(c(b, '</body></html>'), collapse = ""))   # no "Atera Operations Hub - <date>" line (owner, 14 Dec 2026)
}

.csv_cell <- function(x) ifelse(grepl('[",\n\r]', x), paste0('"', gsub('"', '""', x, fixed = TRUE), '"'), x)
.rows_csv <- function(header, rows) paste0(paste(c(paste(.csv_cell(header), collapse = ","),
  vapply(rows, function(r) paste(.csv_cell(c(r, rep("", max(0, length(header) - length(r))))[seq_along(header)]), collapse = ","), "")), collapse = "\n"), "\n")

# CSV of the table; without one, the text's own tables (one after the other, a blank line between). NULL = no table.
save_tables_csv <- function(text = "", data = NULL) {
  d <- .df_rows(data); if (!is.null(d)) return(.rows_csv(d$header, d$rows))
  t <- save_text_tables(text); if (!length(t)) return(NULL)
  paste(vapply(t, function(x) .rows_csv(save_plain_inline(x$header), lapply(x$rows, save_plain_inline)), ""), collapse = "\n")
}

# Excel workbook of the table; without one, one sheet per table in the text. FALSE = no table.
save_tables_xlsx <- function(out_file, title, text = "", data = NULL) {
  sheet <- function(i) { n <- trimws(gsub("[][*?/\\\\:]", " ", title)); n <- substr(if (nzchar(n)) n else "Table", 1, 26); if (i == 1) n else paste(n, i) }
  tabs <- list(); d <- .df_rows(data)
  if (!is.null(d)) tabs <- list(d) else tabs <- lapply(save_text_tables(text), function(x) list(header = save_plain_inline(x$header), rows = lapply(x$rows, save_plain_inline)))
  if (!length(tabs)) return(FALSE)
  wb <- openxlsx::createWorkbook(); head_style <- openxlsx::createStyle(textDecoration = "bold", fgFill = "#008A82", fontColour = "#FFFFFF")
  for (i in seq_along(tabs)) {
    x <- tabs[[i]]; nm <- sheet(i); openxlsx::addWorksheet(wb, nm)
    df <- as.data.frame(do.call(rbind, lapply(x$rows, function(r) c(r, rep("", max(0, length(x$header) - length(r))))[seq_along(x$header)])), stringsAsFactors = FALSE)
    if (!nrow(df)) df <- as.data.frame(matrix(character(0), 0, length(x$header)))
    names(df) <- make.unique(x$header)
    df[] <- lapply(df, function(v) { num <- suppressWarnings(as.numeric(v)); if (all(!is.na(num) | !nzchar(v)) && any(nzchar(v)) && !any(grepl("^0\\d", v))) num else v })
    openxlsx::writeData(wb, nm, df, headerStyle = head_style)
    openxlsx::setColWidths(wb, nm, cols = seq_along(x$header), widths = "auto")
  }
  openxlsx::saveWorkbook(wb, out_file, overwrite = TRUE)
  TRUE
}

# ------------------------------------------------------------------ Word

.NS_W <- "http://schemas.openxmlformats.org/wordprocessingml/2006/main"

.w_runs <- function(s, mono = FALSE) {
  out <- character(0)
  run <- function(t, b = FALSE, i = FALSE, code = FALSE) {
    if (!nzchar(t)) return()
    props <- paste0("", if (b) "<w:b/>", if (i) "<w:i/>", if (code || mono) '<w:rFonts w:ascii="Consolas" w:hAnsi="Consolas" w:cs="Consolas"/>')
    parts <- strsplit(t, "\n", fixed = TRUE)[[1]]; if (!length(parts)) parts <- ""
    for (k in seq_along(parts)) out <<- c(out, paste0('<w:r>', if (nzchar(props)) paste0('<w:rPr>', props, '</w:rPr>'), if (k > 1) '<w:br/>',
                                                     '<w:t xml:space="preserve">', .x(parts[k]), '</w:t></w:r>'))
  }
  if (mono) { run(s); return(paste(out, collapse = "")) }
  re <- "\\*\\*(.+?)\\*\\*|__(.+?)__|`([^`]+)`|(?<![\\w*])\\*(?!\\s)(.+?)(?<!\\s)\\*(?![\\w*])|(?<![\\w_])_(?!\\s)(.+?)(?<!\\s)_(?![\\w_])"
  m <- gregexpr(re, s, perl = TRUE)[[1]]
  at <- 1L
  if (m[1] != -1) {
    starts <- as.integer(m); lens <- attr(m, "match.length")
    cs <- attr(m, "capture.start"); cl <- attr(m, "capture.length")
    for (j in seq_along(starts)) {
      run(save_plain_inline(substr(s, at, starts[j] - 1L)))
      grp <- which(cl[j, ] > 0)[1]
      val <- substr(s, cs[j, grp], cs[j, grp] + cl[j, grp] - 1L)
      if (grp %in% c(1, 2)) run(val, b = TRUE) else if (grp == 3) run(val, code = TRUE) else run(val, i = TRUE)
      at <- starts[j] + lens[j]
    }
  }
  run(save_plain_inline(substr(s, at, nchar(s))))
  paste(out, collapse = "")
}

.w_table <- function(header, rows) {
  bd <- paste0('<w:', c("top", "left", "bottom", "right", "insideH", "insideV"), ' w:val="single" w:sz="4" w:space="0" w:color="9FB8BC"/>', collapse = "")
  n <- max(1, length(header)); cw <- floor(9638 / n)
  row <- function(cells, head) {
    cells <- c(cells, rep("", max(0, n - length(cells))))[seq_len(n)]
    paste0('<w:tr>', if (head) '<w:trPr><w:tblHeader/></w:trPr>', paste(vapply(cells, function(v) {
      r <- if (head) gsub('<w:rPr><w:b/></w:rPr>', '<w:rPr><w:b/><w:color w:val="FFFFFF"/></w:rPr>', .w_runs(paste0("**", gsub("**", "", v, fixed = TRUE), "**")), fixed = TRUE) else .w_runs(v)
      paste0('<w:tc><w:tcPr><w:tcW w:w="', cw, '" w:type="dxa"/>', if (head) '<w:shd w:val="clear" w:color="auto" w:fill="008A82"/>', '</w:tcPr>',
             '<w:p><w:pPr><w:spacing w:before="20" w:after="20"/></w:pPr>', r, '</w:p></w:tc>') }, ""), collapse = ""), '</w:tr>')
  }
  paste0('<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>', bd, '</w:tblBorders><w:tblLayout w:type="autofit"/>',
         '<w:tblCellMar><w:left w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>',
         paste(rep(sprintf('<w:gridCol w:w="%d"/>', cw), n), collapse = ""), '</w:tblGrid>', row(header, TRUE),
         paste(vapply(rows, row, "", head = FALSE), collapse = ""), '</w:tbl><w:p/>')
}

# A Word document: title, subtitle, the text (headings, lists, tables, code, bold / italic) and the table.
save_docx <- function(out_file, title, subtitle = "", text = "", data = NULL) {
  body <- c(paste0('<w:p><w:pPr><w:pStyle w:val="Title"/></w:pPr>', .w_runs(title), '</w:p>'),
            if (nzchar(subtitle)) paste0('<w:p><w:pPr><w:pStyle w:val="Subtitle"/></w:pPr>', .w_runs(subtitle), '</w:p>'))
  blocks <- save_parse_text(text)
  for (k in blocks) body <- c(body, switch(k$kind,
    h = paste0('<w:p><w:pPr><w:pStyle w:val="Heading', k$level, '"/></w:pPr>', .w_runs(k$text), '</w:p>'),
    li = paste0('<w:p><w:pPr><w:spacing w:after="40"/><w:ind w:left="', 360 * (k$level + 1), '" w:hanging="300"/></w:pPr>',
                '<w:r><w:t xml:space="preserve">', .x(if (nzchar(k$number)) k$number else if (k$level == 0) "\u2022" else "\u25e6"), '\t</w:t></w:r>', .w_runs(k$text), '</w:p>'),
    code = paste0('<w:p><w:pPr><w:shd w:val="clear" w:color="auto" w:fill="F2F4F6"/></w:pPr>', .w_runs(k$text, mono = TRUE), '</w:p>'),
    hr = '<w:p><w:pPr><w:pBdr><w:bottom w:val="single" w:sz="6" w:space="1" w:color="9FB8BC"/></w:pBdr></w:pPr></w:p>',
    table = .w_table(k$header, k$rows),
    paste0('<w:p>', .w_runs(k$text), '</w:p>')))
  d <- .df_rows(data); if (!is.null(d)) body <- c(body, .w_table(d$header, d$rows))
  wide <- (!is.null(d) && length(d$header) > 6) || any(vapply(blocks, function(k) identical(k$kind, "table") && length(k$header) > 6, TRUE))
  pg <- '<w:pgSz w:w="11906" w:h="16838"/>'   # 1.4.56: portrait A4, always
  body <- c(body, paste0('<w:sectPr>', pg, '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="567" w:footer="567" w:gutter="0"/></w:sectPr>'))
  style <- function(id, name, rpr, ppr = "") paste0('<w:style w:type="paragraph" w:styleId="', id, '"><w:name w:val="', name, '"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>',
                                                    '<w:pPr>', ppr, '</w:pPr><w:rPr>', rpr, '</w:rPr></w:style>')
  styles <- paste0(.XML_HEAD, '<w:styles xmlns:w="', .NS_W, '"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/>',
    '<w:sz w:val="22"/><w:szCs w:val="22"/><w:lang w:val="en-GB"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="264" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>',
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>',
    style("Title", "Title", '<w:b/><w:color w:val="002C3C"/><w:sz w:val="40"/>', '<w:spacing w:after="80"/>'),
    style("Subtitle", "Subtitle", '<w:color w:val="5B6475"/><w:sz w:val="22"/>', '<w:spacing w:after="240"/>'),
    style("Heading1", "heading 1", '<w:b/><w:color w:val="002C3C"/><w:sz w:val="32"/>', '<w:keepNext/><w:spacing w:before="320" w:after="120"/><w:outlineLvl w:val="0"/>'),
    style("Heading2", "heading 2", '<w:b/><w:color w:val="008A82"/><w:sz w:val="28"/>', '<w:keepNext/><w:spacing w:before="240" w:after="100"/><w:outlineLvl w:val="1"/>'),
    style("Heading3", "heading 3", '<w:b/><w:color w:val="00A39A"/><w:sz w:val="24"/>', '<w:keepNext/><w:spacing w:before="200" w:after="80"/><w:outlineLvl w:val="2"/>'),
    '</w:styles>')
  files <- list(
    "[Content_Types].xml" = paste0(.XML_HEAD, '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">',
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>',
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>',
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>',
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/></Types>'),
    "_rels/.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '">',
      '<Relationship Id="rId1" Type="', .NS_R, '/officeDocument" Target="word/document.xml"/>',
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/></Relationships>'),
    "docProps/core.xml" = .core_props(title),
    "word/document.xml" = paste0(.XML_HEAD, '<w:document xmlns:w="', .NS_W, '" xmlns:r="', .NS_R, '"><w:body>', paste(body, collapse = ""), '</w:body></w:document>'),
    "word/_rels/document.xml.rels" = paste0(.XML_HEAD, '<Relationships xmlns="', .REL_NS, '"><Relationship Id="rId1" Type="', .NS_R, '/styles" Target="styles.xml"/></Relationships>'),
    "word/styles.xml" = styles)
  .save_office_zip(files, out_file)
}
