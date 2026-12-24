# R/extract_engine.R - text extraction from course files (no Shiny code).
#
# File readers used by Importar material (R/material.R): one function per format, returning readable text.
#
# How each type is extracted. FREE AND OFFLINE: no API calls, no OCR, nothing leaves the computer.
# Only text and structure that is stored inside the files is read; visual content is located and labelled, not described.
#   PDF          text per page (pdftools), document title/author and bookmarks (table of contents); each page is rendered
#                small to detect charts, diagrams and pictures, which are flagged in the text; pages with no text layer
#                (scans) are flagged as such
#   Word .docx   headings, lists, tables (as pipe tables), equations (Office Math -> linear notation), footnotes,
#                and every picture with its alt text / title
#   PowerPoint   per slide: title, bullet levels, tables, chart data (series x categories), SmartArt items, diagram
#                connections between shapes (A -> B), grouped shapes, speaker notes, pictures with alt text and size
#   Excel .xlsx  every sheet as a table (capped), every formula with its cell and cached value, named ranges, chart data
#   .xls/.csv/.txt/.md/.html   values / plain text
#   Images       listed with format, size in pixels and file name (no OCR)
#   .doc/.ppt/.rtf/.odt/.odp   converted to PDF with LibreOffice when installed (local, free), otherwise listed
#   Google Docs/Sheets/Slides (.gdoc/.gsheet/.gslides in Google Drive for desktop) are pointers to online files: they are
#                listed with a note to download them as .docx/.xlsx/.pptx/.pdf, because their content is not on the computer
#   Anything else is listed (name, size) so nothing is silently lost.
#

if (!exists("%||%")) `%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.atomic(a) && is.na(a))) b else a

EXT_TYPES <- list(
  pdf = "pdf", docx = c("docx", "docm"), pptx = c("pptx", "pptm"), xlsx = c("xlsx", "xlsm"), xls = "xls",
  text = c("txt", "md", "csv", "tsv", "json", "r", "py", "sql", "tex", "log"), html = c("html", "htm"),
  image = c("png", "jpg", "jpeg", "gif", "bmp", "tif", "tiff", "webp"),
  convert = c("doc", "ppt", "rtf", "odt", "odp", "ods", "pps", "ppsx", "key", "pages"),
  gnative = c("gdoc", "gsheet", "gslides", "gdraw", "gform", "gmap", "gsite", "gjam", "gscript"))
# File formats the user can tick in Admin (settings$formats). Unticked formats are not read at all (not even listed).
EXT_FORMATS <- list(
  pdf        = list(label = "PDF (.pdf)", ext = "pdf", default = TRUE),
  word       = list(label = "Word (.docx .doc .rtf .odt .pages)", ext = c("docx", "docm", "doc", "rtf", "odt", "pages"), default = TRUE),
  powerpoint = list(label = "PowerPoint (.pptx .ppt .pps .odp .key)", ext = c("pptx", "pptm", "ppt", "pps", "ppsx", "odp", "key"), default = TRUE),
  excel      = list(label = "Excel (.xlsx .xls .ods): models and data sheets", ext = c("xlsx", "xlsm", "xls", "ods"), default = FALSE),
  notes      = list(label = "Text notes (.txt .md)", ext = c("txt", "md"), default = TRUE),
  data       = list(label = "Data and code (.csv .tsv .json .r .py .sql .tex .log)", ext = c("csv", "tsv", "json", "r", "py", "sql", "tex", "log"), default = FALSE),
  web        = list(label = "Web pages (.html .htm)", ext = c("html", "htm"), default = FALSE),
  images     = list(label = "Images (.png .jpg ...): name and size only", ext = c("png", "jpg", "jpeg", "gif", "bmp", "tif", "tiff", "webp"), default = FALSE),
  google     = list(label = "Google Docs/Sheets/Slides links (.gdoc ...): listed with a download note", ext = c("gdoc", "gsheet", "gslides", "gdraw", "gform", "gmap", "gsite", "gjam", "gscript"), default = TRUE),
  other      = list(label = "Any other file: name and size only", ext = character(0), default = FALSE))
ext_format_of <- function(ext) { ext <- tolower(ext); for (g in names(EXT_FORMATS)) if (ext %in% EXT_FORMATS[[g]]$ext) return(g); "other" }
ext_formats_default <- function() names(EXT_FORMATS)[vapply(EXT_FORMATS, function(x) isTRUE(x$default), TRUE)]
# estimated seconds per unit of work (refined at run time from the observed speed)
EXT_COST <- c(page = 0.12, slide = 0.3, file = 1, sheet = 1.5, image = 0.3)

ext_settings_default <- function(app_dir = getwd()) list(
  root = "", terms = list(Michaelmas = "", Lent = "", Easter = "", Summer = ""),
  formats = ext_formats_default(), max_mb = 0, part_timeout_min = 10,
  ignore = "Works and Essays", output_dir = file.path(app_dir, "data", "extracted"),
  visual_notes = TRUE, pages_per_unit = 20, slides_per_unit = 10,
  max_rows = 250, max_cols = 30, max_formulas = 3000, soffice = "")

ext_index_dir <- function(settings) file.path(settings$output_dir, "_index")

# Does a folder exist and can it be read? dir.exists() can return FALSE on virtual drives (Google Drive for desktop,
# some network shares) that are perfectly readable, so a listing is tried as a second test.
path_ok <- function(p) {
  p <- as.character(p %||% ""); if (!nzchar(p) || is.na(p)) return(FALSE)
  if (isTRUE(dir.exists(p))) return(TRUE)
  ok <- tryCatch(length(list.files(p, all.files = TRUE, no.. = TRUE)) > 0 || length(list.dirs(p, recursive = FALSE)) > 0, error = function(e) FALSE, warning = function(w) FALSE)
  isTRUE(ok)
}

# ---- small helpers ---------------------------------------------------------------------------------------------
ext_now <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%S")
ext_rule <- function(ch = "-", n = 100) paste(rep(ch, n), collapse = "")
ext_norm <- function(x) { x <- tolower(x); x <- gsub("&", " and ", x, fixed = TRUE); gsub("[^a-z0-9]+", " ", x) }
ext_size <- function(b) if (is.na(b)) "" else if (b > 1e6) sprintf("%.1f MB", b / 1e6) else sprintf("%.0f KB", b / 1e3)
ext_kind <- function(ext) { ext <- tolower(ext); for (k in names(EXT_TYPES)) if (ext %in% EXT_TYPES[[k]]) return(k); "other" }
ext_clean <- function(s) { s <- gsub("\r", "", s); s <- gsub("[ \t]+\n", "\n", s); s <- gsub("\n{4,}", "\n\n\n", s); trimws(s) }
ext_soffice <- function(settings) {
  if (nzchar(settings$soffice %||% "") && file.exists(settings$soffice)) return(settings$soffice)
  for (c0 in c("soffice", "libreoffice", "C:/Program Files/LibreOffice/program/soffice.exe", "/Applications/LibreOffice.app/Contents/MacOS/soffice")) {
    p <- Sys.which(c0); if (nzchar(p)) return(unname(p)); if (file.exists(c0)) return(c0)
  }
  ""
}
pipe_table <- function(rows) {
  rows <- Filter(function(r) any(nzchar(trimws(r))), rows)
  if (!length(rows)) return("")
  n <- max(lengths(rows)); rows <- lapply(rows, function(r) { r <- gsub("\\|", "/", gsub("\\s+", " ", trimws(r))); c(r, rep("", n - length(r))) })
  out <- c(paste("|", paste(rows[[1]], collapse = " | "), "|"), paste("|", paste(rep("---", n), collapse = " | "), "|"),
           vapply(rows[-1], function(r) paste("|", paste(r, collapse = " | "), "|"), ""))
  paste(out, collapse = "\n")
}
zip_list <- function(f) tryCatch(utils::unzip(f, list = TRUE)$Name, error = function(e) character(0))
zip_xml <- function(f, member, tmp) {
  if (!member %in% zip_list(f)) return(NULL)
  utils::unzip(f, files = member, exdir = tmp, junkpaths = FALSE)
  xml2::read_xml(file.path(tmp, member))
}
xchildren <- function(n, name) Filter(function(k) xml2::xml_name(k) == name, xml2::xml_children(n))
# ns = character() matters: without it xml2 collects the namespaces of the WHOLE document on every query, which made one
# lookup per cell take as long as reading the whole sheet (a 480,000-cell sheet never finished). All queries here use
# local-name(), so no namespace map is needed.
xfind <- function(n, xp) xml2::xml_find_all(n, xp, ns = character())
REL_NS <- "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
rel_id <- function(nodes) vapply(nodes, function(n) { a <- xml2::xml_find_all(n, sprintf("@*[local-name()='id' and namespace-uri()='%s']", REL_NS), ns = character())
  if (length(a)) xml2::xml_text(a[[1]]) else NA_character_ }, "")
lname <- function(names) paste0("local-name()='", names, "'", collapse = " or ")
rels_map <- function(f, rels_member, tmp) {
  x <- zip_xml(f, rels_member, tmp); if (is.null(x)) return(character(0))
  r <- xfind(x, ".//*[local-name()='Relationship']")
  base <- dirname(dirname(rels_member))
  tg <- xml2::xml_attr(r, "Target")
  full <- ifelse(grepl("^/", tg), sub("^/", "", tg), file.path(base, tg))
  full <- vapply(full, function(p) { parts <- strsplit(p, "/")[[1]]; out <- character(0)
    for (s in parts) if (s == "..") out <- head(out, -1) else if (s != ".") out <- c(out, s); paste(out, collapse = "/") }, "")
  stats::setNames(full, xml2::xml_attr(r, "Id"))
}

# How visual is a rendered PDF page? (cheap: renders at 20 dpi)
pdf_visual_score <- function(f, i) {
  b <- tryCatch(pdftools::pdf_render_page(f, page = i, dpi = 20), error = function(e) NULL)
  if (is.null(b)) return(c(ink = 0, colour = 0))
  a <- array(as.integer(b), dim = dim(b)); r <- a[1, , ]; g <- a[2, , ]; bl <- a[3, , ]
  mx <- pmax(r, g, bl); mn <- pmin(r, g, bl); gray <- (r + g + bl) / 3
  c(ink = mean(gray < 200), colour = mean((mx - mn) > 45 & mx > 60))
}
is_visual_page <- function(chars, sc, landscape) (sc[["colour"]] > 0.03) || (chars < 350 && sc[["ink"]] > 0.02) || (sc[["ink"]] > 0.22) || (landscape && sc[["ink"]] > 0.05)

# A located-but-not-described visual element (no OCR or AI: the reader knows where to look in the original)
visual_note <- function(where, what) paste0("[Visual content - ", where, ": ", what, ". See the original file for the visual itself.]")
pdf_visual_kind <- function(chars, sc) {
  if (chars < 60) return("no text layer (scanned or image-only page); its text cannot be read without OCR")
  k <- c(if (sc[["colour"]] > 0.03) "coloured chart, diagram or picture", if (sc[["ink"]] > 0.22) "dense graphics or full-page image")
  if (!length(k)) k <- "chart, diagram or picture"
  paste(k, collapse = "; ")
}

# ---- PDF ---------------------------------------------------------------------------------------------------------
proc_pdf <- function(f, a, b, ctx, settings, stop_fn = function() FALSE) {
  txt <- pdftools::pdf_text(f); info <- tryCatch(pdftools::pdf_pagesize(f), error = function(e) NULL)
  out <- character(0)
  if (a == 1) {                                     # document properties and bookmarks: free structure
    meta <- tryCatch(pdftools::pdf_info(f)$keys, error = function(e) list())
    m <- unlist(meta[intersect(c("Title", "Author", "Subject", "Keywords"), names(meta))]); m <- m[nzchar(trimws(m))]
    if (length(m)) out <- c(out, paste0("[Document properties] ", paste(names(m), m, sep = ": ", collapse = " | ")))
    toc <- tryCatch(pdftools::pdf_toc(f), error = function(e) NULL)
    flat <- character(0); walk <- function(n, d) { for (k in n$children) { if (nzchar(k$title %||% "")) flat <<- c(flat, paste0(strrep("  ", d), "- ", k$title)); walk(k, d + 1) } }
    if (!is.null(toc)) walk(toc, 0)
    if (length(flat)) out <- c(out, "[Bookmarks / table of contents]", head(flat, 300))
  }
  for (i in seq(a, min(b, length(txt)))) {
    if (stop_fn()) stop("paused")
    t <- ext_clean(txt[i]); land <- !is.null(info) && info$width[i] > info$height[i]
    block <- paste0("[Page ", i, "]\n", if (nzchar(t)) t else "(no text on this page)")
    if (isTRUE(settings$visual_notes)) {
      sc <- pdf_visual_score(f, i)
      if (nchar(t) < 60 || is_visual_page(nchar(t), sc, land)) block <- paste(block, visual_note(paste("page", i), pdf_visual_kind(nchar(t), sc)), sep = "\n")
    }
    out <- c(out, block)
  }
  paste(out, collapse = "\n\n")
}

# ---- Word ----------------------------------------------------------------------------------------------------------
omml <- function(n) {
  nm <- xml2::xml_name(n); kids <- xml2::xml_children(n)
  ch <- function(name) { k <- xchildren(n, name); if (length(k)) omml(k[[1]]) else "" }
  sub_all <- function() paste(vapply(kids, omml, ""), collapse = "")
  switch(nm,
    t = xml2::xml_text(n), r = paste(vapply(xchildren(n, "t"), xml2::xml_text, ""), collapse = ""),
    f = paste0("(", ch("num"), ")/(", ch("den"), ")"),
    sSup = paste0(ch("e"), "^(", ch("sup"), ")"), sSub = paste0(ch("e"), "_(", ch("sub"), ")"),
    sSubSup = paste0(ch("e"), "_(", ch("sub"), ")^(", ch("sup"), ")"),
    rad = { d <- ch("deg"); if (nzchar(d)) paste0("root[", d, "](", ch("e"), ")") else paste0("sqrt(", ch("e"), ")") },
    nary = { pr <- xchildren(n, "naryPr"); sym <- intToUtf8(0x222B)
      if (length(pr)) { cc <- xchildren(pr[[1]], "chr"); if (length(cc)) sym <- xml2::xml_attr(cc[[1]], "val") %||% sym }
      nmap <- stats::setNames(c("sum", "prod", "integral"), intToUtf8(c(0x2211, 0x220F, 0x222B), multiple = TRUE)); s <- if (sym %in% names(nmap)) nmap[[sym]] else sym
      lo <- ch("sub"); hi <- ch("sup")
      paste0(s, if (nzchar(lo)) paste0("_{", lo, "}"), if (nzchar(hi)) paste0("^{", hi, "}"), " ", ch("e")) },
    d = { pr <- xchildren(n, "dPr"); beg <- "("; end <- ")"
      if (length(pr)) { bb <- xchildren(pr[[1]], "begChr"); ee <- xchildren(pr[[1]], "endChr")
        if (length(bb)) beg <- xml2::xml_attr(bb[[1]], "val") %||% ""; if (length(ee)) end <- xml2::xml_attr(ee[[1]], "val") %||% "" }
      paste0(beg, paste(vapply(xchildren(n, "e"), omml, ""), collapse = ", "), end) },
    func = paste0(ch("fName"), "(", ch("e"), ")"), limLow = paste0(ch("e"), "_{", ch("lim"), "}"), limUpp = paste0(ch("e"), "^{", ch("lim"), "}"),
    m = paste0("[", paste(vapply(xchildren(n, "mr"), function(r) paste(vapply(xchildren(r, "e"), omml, ""), collapse = ", "), ""), collapse = "; "), "]"),
    naryPr = "", dPr = "", fPr = "", radPr = "", sSupPr = "", sSubPr = "", ctrlPr = "", rPr = "", funcPr = "", mPr = "",
    sub_all())
}
docx_para <- function(p) {
  parts <- character(0)
  for (k in xfind(p, ".//*[local-name()='t' or local-name()='tab' or local-name()='br' or local-name()='oMath']")) {
    nm <- xml2::xml_name(k)
    if (nm == "oMath") { if (!length(xfind(k, "ancestor::*[local-name()='oMath']"))) parts <- c(parts, paste0(" [Equation: ", omml(k), "] ")) }
    else if (length(xfind(k, "ancestor::*[local-name()='oMath']"))) next
    else parts <- c(parts, switch(nm, t = xml2::xml_text(k), tab = "\t", br = "\n"))
  }
  paste(parts, collapse = "")
}
proc_docx <- function(f, ctx, settings) {
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  doc <- zip_xml(f, "word/document.xml", tmp); if (is.null(doc)) stop("not a valid .docx")
  rels <- rels_map(f, "word/_rels/document.xml.rels", tmp)
  body <- xfind(doc, "//*[local-name()='body']")[[1]]
  out <- character(0); n_img <- 0
  for (el in xml2::xml_children(body)) {
    nm <- xml2::xml_name(el)
    if (nm == "p") {
      t <- docx_para(el); sty <- xml2::xml_attr(xfind(el, "./*[local-name()='pPr']/*[local-name()='pStyle']"), "val")
      lvl <- xml2::xml_attr(xfind(el, "./*[local-name()='pPr']/*[local-name()='numPr']/*[local-name()='ilvl']"), "val")
      if (nzchar(trimws(t))) {
        if (length(sty) && grepl("^(Heading|Title|Titre|berschrift|Titolo|Ttulo|T.tulo)", sty[1], ignore.case = TRUE)) { h <- suppressWarnings(as.integer(gsub("\\D", "", sty[1]))); t <- paste(strrep("#", if (is.na(h)) 1 else min(h, 4)), t) }
        else if (length(lvl)) t <- paste0(strrep("  ", as.integer(lvl[1])), "- ", t)
        out <- c(out, t)
      }
      for (dr in xfind(el, ".//*[local-name()='drawing' or local-name()='pict']")) {
        n_img <- n_img + 1
        pr <- xfind(dr, ".//*[local-name()='docPr' or local-name()='cNvPr']")
        alt <- if (length(pr)) c(xml2::xml_attr(pr[[1]], "descr"), xml2::xml_attr(pr[[1]], "title"), xml2::xml_attr(pr[[1]], "name")) else character(0)
        alt <- alt[!is.na(alt) & nzchar(trimws(alt))]
        ext <- xfind(dr, ".//*[local-name()='extent']"); sz <- ""
        if (length(ext)) { cx <- as.numeric(xml2::xml_attr(ext[[1]], "cx")); cy <- as.numeric(xml2::xml_attr(ext[[1]], "cy"))
          if (!is.na(cx) && !is.na(cy)) sz <- sprintf("%.1f x %.1f cm", cx / 360000, cy / 360000) }
        kind <- if (length(xfind(dr, ".//*[local-name()='chart']"))) "chart" else if (length(xfind(dr, ".//*[local-name()='wsp' or local-name()='wgp']"))) "drawn shapes" else "picture"
        out <- c(out, visual_note(paste("figure", n_img), paste0(kind, if (length(alt)) paste0(" - ", alt[1]), if (nzchar(sz)) paste0(" (", sz, ")"))))
        sh <- xml2::xml_text(xfind(dr, ".//*[local-name()='txbx']//*[local-name()='t']")); sh <- sh[nzchar(trimws(sh))]
        if (length(sh)) out <- c(out, paste0("[Text inside the figure: ", paste(sh, collapse = " | "), "]"))
      }
    } else if (nm == "tbl") {
      rows <- lapply(xfind(el, "./*[local-name()='tr']"), function(tr) vapply(xfind(tr, "./*[local-name()='tc']"), docx_para, ""))
      out <- c(out, "[Table]", pipe_table(rows))
    }
  }
  for (ch in grep("^word/charts/chart[0-9]+[.]xml$", zip_list(f), value = TRUE)) out <- c(out, chart_text(f, ch, tmp))
  fn <- zip_xml(f, "word/footnotes.xml", tmp)
  if (!is.null(fn)) { ft <- vapply(xfind(fn, "//*[local-name()='footnote']"), docx_para, ""); ft <- ft[nzchar(trimws(ft))]
    if (length(ft)) out <- c(out, "[Footnotes]", paste0("- ", ft)) }
  paste(out, collapse = "\n")
}

# ---- PowerPoint -------------------------------------------------------------------------------------------------------
pptx_slides <- function(f, tmp) {
  pres <- zip_xml(f, "ppt/presentation.xml", tmp); rels <- rels_map(f, "ppt/_rels/presentation.xml.rels", tmp)
  if (is.null(pres)) return(sort(grep("^ppt/slides/slide[0-9]+[.]xml$", zip_list(f), value = TRUE)))
  ids <- rel_id(xfind(pres, "//*[local-name()='sldId']"))
  unname(rels[ids])
}
chart_text <- function(f, member, tmp) {
  x <- zip_xml(f, member, tmp); if (is.null(x)) return("")
  types <- unique(xml2::xml_name(xfind(x, "//*[local-name()='plotArea']/*[contains(local-name(),'Chart')]")))
  title <- paste(xml2::xml_text(xfind(x, "//*[local-name()='title']//*[local-name()='t']")), collapse = " ")
  ser <- xfind(x, "//*[local-name()='ser']")
  pts <- function(node) { p <- xfind(node, ".//*[local-name()='pt']"); v <- xml2::xml_text(xfind(p, "./*[local-name()='v']")); v }
  rows <- list(); cats <- NULL
  for (s in ser) {
    nm <- paste(xml2::xml_text(xfind(s, "./*[local-name()='tx']//*[local-name()='v']")), collapse = " ")
    ct <- xfind(s, "./*[local-name()='cat' or local-name()='xVal']"); vv <- xfind(s, "./*[local-name()='val' or local-name()='yVal']")
    if (length(ct) && is.null(cats)) cats <- pts(ct[[1]])
    rows[[length(rows) + 1]] <- c(if (nzchar(nm)) nm else paste("Series", length(rows) + 1), if (length(vv)) pts(vv[[1]]) else character(0))
  }
  tab <- if (length(rows)) pipe_table(c(list(c("Series", cats %||% paste0("v", seq_len(max(lengths(rows)) - 1)))), rows)) else ""
  paste0("[Chart: ", paste(sub("Chart$", "", types), collapse = "/"), if (nzchar(title)) paste0(" - ", title), "]\n", tab)
}
pptx_shape_text <- function(sp) {
  paras <- xfind(sp, ".//*[local-name()='txBody']/*[local-name()='p']")
  lines <- vapply(paras, function(p) {
    t <- paste(xml2::xml_text(xfind(p, ".//*[local-name()='t']")), collapse = "")
    l <- xml2::xml_attr(xfind(p, "./*[local-name()='pPr']"), "lvl"); l <- suppressWarnings(as.integer(l[1])); if (is.na(l)) l <- 0
    if (nzchar(trimws(t))) paste0(strrep("  ", l), "- ", t) else ""
  }, "")
  lines[nzchar(lines)]
}
shape_label <- function(el) {
  t <- paste(xml2::xml_text(xfind(el, ".//*[local-name()='txBody']//*[local-name()='t']")), collapse = " ")
  if (!nzchar(trimws(t))) t <- xml2::xml_attr(xfind(el, ".//*[local-name()='cNvPr']")[1], "name") %||% ""
  t <- trimws(gsub("\\s+", " ", t)); if (nchar(t) > 60) paste0(substr(t, 1, 57), "...") else t
}
emu_cm <- function(el) { e <- xfind(el, ".//*[local-name()='xfrm']/*[local-name()='ext']"); if (!length(e)) return("")
  cx <- as.numeric(xml2::xml_attr(e[[1]], "cx")); cy <- as.numeric(xml2::xml_attr(e[[1]], "cy")); if (is.na(cx) || is.na(cy)) "" else sprintf("%.1f x %.1f cm", cx / 360000, cy / 360000) }
proc_pptx <- function(f, a, b, ctx, settings, stop_fn = function() FALSE) {
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  slides <- pptx_slides(f, tmp); out <- character(0)
  for (i in seq(a, min(b, length(slides)))) {
    if (stop_fn()) stop("paused")
    m <- slides[i]; x <- zip_xml(f, m, tmp); if (is.null(x)) next
    rels <- rels_map(f, file.path(dirname(m), "_rels", paste0(basename(m), ".rels")), tmp)
    lines <- character(0); visuals <- character(0)
    # every shape's id -> label, so connectors can be written as A -> B
    ids <- list(); for (sp in xfind(x, "//*[local-name()='spTree']//*[local-name()='sp' or local-name()='pic' or local-name()='graphicFrame' or local-name()='grpSp']")) {
      cid <- xml2::xml_attr(xfind(sp, "./*[contains(local-name(),'NvPr') or contains(local-name(),'nvSpPr') or local-name()='nvPicPr' or local-name()='nvGraphicFramePr' or local-name()='nvGrpSpPr']/*[local-name()='cNvPr']")[1], "id")
      if (!is.na(cid %||% NA)) ids[[cid]] <- shape_label(sp) }
    for (el in xfind(x, paste0("//*[local-name()='spTree']//*[", lname(c("sp", "graphicFrame", "pic")), "]"))) {
      nm <- xml2::xml_name(el)
      if (nm == "sp") {
        ph <- xml2::xml_attr(xfind(el, ".//*[local-name()='ph']"), "type")
        tl <- pptx_shape_text(el); if (!length(tl)) next
        if (length(ph) && ph[1] %in% c("title", "ctrTitle")) lines <- c(lines, paste("Title:", paste(sub("^- ", "", tl), collapse = " ")))
        else if (length(ph) && ph[1] %in% c("sldNum", "dt", "ftr")) next
        else lines <- c(lines, tl)
      } else if (nm == "graphicFrame") {
        tb <- xfind(el, ".//*[local-name()='tbl']")
        if (length(tb)) { rows <- lapply(xfind(tb[[1]], "./*[local-name()='tr']"), function(tr) vapply(xfind(tr, "./*[local-name()='tc']"),
                            function(tc) paste(xml2::xml_text(xfind(tc, ".//*[local-name()='t']")), collapse = " "), ""))
                          lines <- c(lines, "[Table]", pipe_table(rows)) }
        cid <- xml2::xml_attr(xfind(el, ".//*[local-name()='chart']"), "id")
        for (r in cid) if (!is.na(rels[r])) lines <- c(lines, chart_text(f, rels[r], tmp))
        dm <- xml2::xml_attr(xfind(el, ".//*[local-name()='relIds']"), "dm")
        for (r in dm) if (!is.na(rels[r])) { d <- zip_xml(f, rels[r], tmp)
          if (!is.null(d)) { tt <- xml2::xml_text(xfind(d, "//*[local-name()='pt']//*[local-name()='t']")); tt <- tt[nzchar(trimws(tt))]
            lines <- c(lines, paste0("[Diagram (SmartArt) items: ", paste(tt, collapse = " | "), "]")) } }
      } else if (nm == "pic") {
        pr <- xfind(el, ".//*[local-name()='cNvPr']")[1]
        alt <- c(xml2::xml_attr(pr, "descr"), xml2::xml_attr(pr, "title"), xml2::xml_attr(pr, "name")); alt <- alt[!is.na(alt) & nzchar(trimws(alt))]
        sz <- emu_cm(el)
        visuals <- c(visuals, paste0("picture", if (length(alt)) paste0(" - ", alt[1]), if (nzchar(sz)) paste0(" (", sz, ")")))
      }
    }
    # diagrams drawn with shapes and connector arrows: write the structure as A -> B
    cx <- xfind(x, "//*[local-name()='spTree']//*[local-name()='cxnSp']")
    if (length(cx)) {
      con <- vapply(cx, function(c0) {
        st <- xml2::xml_attr(xfind(c0, ".//*[local-name()='stCxn']"), "id"); en <- xml2::xml_attr(xfind(c0, ".//*[local-name()='endCxn']"), "id")
        a1 <- if (length(st) && !is.na(st[1])) ids[[st[1]]] %||% "?" else "?"; b1 <- if (length(en) && !is.na(en[1])) ids[[en[1]]] %||% "?" else "?"
        if (a1 == "?" && b1 == "?") "" else paste(a1, "->", b1) }, "")
      con <- unique(con[nzchar(con)])
      if (length(con)) lines <- c(lines, "[Diagram connections]", paste0("- ", con))
      else visuals <- c(visuals, paste(length(cx), "connector lines or arrows"))
    }
    nt <- grep("notesSlide", rels, value = TRUE)
    if (length(nt)) { nx <- zip_xml(f, nt[1], tmp)
      if (!is.null(nx)) { ntx <- unlist(lapply(xfind(nx, "//*[local-name()='sp'][not(.//*[local-name()='ph'][@type='sldNum' or @type='sldImg'])]"), pptx_shape_text))
        if (length(ntx)) lines <- c(lines, "[Speaker notes]", ntx) } }
    block <- paste0("[Slide ", i, "]\n", if (length(lines)) paste(lines, collapse = "\n") else "(no text on this slide)")
    if (isTRUE(settings$visual_notes) && length(visuals)) block <- paste(block, visual_note(paste("slide", i), paste(visuals, collapse = "; ")), sep = "\n")
    out <- c(out, block)
  }
  paste(out, collapse = "\n\n")
}

# ---- Excel ------------------------------------------------------------------------------------------------------------
col_nums <- function(ref) {                       # vectorised: "AB12" -> 28
  l <- gsub("[^A-Z]", "", toupper(ref)); out <- integer(length(l))
  for (i in seq_len(max(nchar(l), 0))) { ch <- substr(l, i, i); ok <- nchar(l) >= i; out[ok] <- out[ok] * 26L + match(ch[ok], LETTERS) }
  out[!nzchar(l)] <- NA_integer_; out }
col_num <- function(ref) { l <- strsplit(gsub("[0-9]", "", ref), "")[[1]]; sum((match(l, LETTERS)) * 26^(rev(seq_along(l)) - 1)) }
proc_xlsx <- function(f, ctx, settings) {
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  wb <- zip_xml(f, "xl/workbook.xml", tmp); if (is.null(wb)) stop("not a valid .xlsx")
  rels <- rels_map(f, "xl/_rels/workbook.xml.rels", tmp)
  ss <- zip_xml(f, "xl/sharedStrings.xml", tmp)
  shared <- if (is.null(ss)) character(0) else xml2::xml_text(xfind(ss, "//*[local-name()='si']"))      # one call, not one query per string
  sh <- xfind(wb, "//*[local-name()='sheet']")
  out <- character(0)
  dn <- xfind(wb, "//*[local-name()='definedName']")
  if (length(dn)) out <- c(out, "[Named ranges]", paste0("- ", xml2::xml_attr(dn, "name"), " = ", xml2::xml_text(dn)))
  nform <- 0
  for (s in sh) {
    nm <- xml2::xml_attr(s, "name"); rid <- rel_id(list(s)); m <- rels[rid]; if (is.na(m)) next
    x <- zip_xml(f, m, tmp); if (is.null(x)) next
    # Only the first max_rows rows are read cell by cell (one XPath query picks them), so a 500,000-cell data sheet
    # takes seconds instead of hours. Totals for the whole sheet come from single counting queries.
    n_cells <- xml2::xml_find_num(x, "count(//*[local-name()='sheetData']//*[local-name()='c'])", ns = character())
    n_rows_all <- xml2::xml_find_num(x, "count(//*[local-name()='sheetData']/*[local-name()='row'])", ns = character())
    dimref <- xml2::xml_attr(xml2::xml_find_first(x, "//*[local-name()='dimension']", ns = character()), "ref")
    if (!is.null(ctx$step)) ctx$step(sprintf("sheet '%s': %s cells in %s rows%s", nm, format(n_cells, big.mark = ","), format(n_rows_all, big.mark = ","),
                                             if (n_rows_all > settings$max_rows) paste0(", reading the first ", settings$max_rows, " rows") else ""))
    cells <- xfind(x, sprintf("//*[local-name()='sheetData']/*[local-name()='row'][position() <= %d]/*[local-name()='c']", as.integer(settings$max_rows)))
    if (!length(cells)) { out <- c(out, paste0("[Sheet: ", nm, "] (empty)")); next }
    ref <- xml2::xml_attr(cells, "r")
    cc <- col_nums(ref); keep <- !is.na(cc) & cc <= settings$max_cols; cells <- cells[keep]; ref <- ref[keep]; cc <- cc[keep]
    if (!length(cells)) { out <- c(out, paste0("[Sheet: ", nm, "] (no cells in the first ", settings$max_cols, " columns)")); next }
    typ <- xml2::xml_attr(cells, "t")
    val <- vapply(cells, function(c0) { v <- xfind(c0, "./*[local-name()='v']"); if (length(v)) xml2::xml_text(v[[1]]) else paste(xml2::xml_text(xfind(c0, ".//*[local-name()='t']")), collapse = "") }, "")
    sidx <- which(typ %in% "s" & nzchar(val)); val[sidx] <- shared[as.integer(val[sidx]) + 1]
    rr <- as.integer(gsub("[A-Z]", "", ref))
    nr <- min(max(rr), settings$max_rows); ncol <- min(max(cc), settings$max_cols)
    grid <- matrix("", nr, ncol); k <- !is.na(rr) & rr <= nr & cc <= ncol
    num <- suppressWarnings(as.numeric(val)); shown <- ifelse(!is.na(num) & !(typ %in% c("s", "str", "inlineStr")), format(signif(num, 8), trim = TRUE, scientific = FALSE), val)
    grid[cbind(rr[k], cc[k])] <- shown[k]
    keep_r <- which(apply(grid, 1, function(r) any(nzchar(r)))); keep_c <- which(apply(grid, 2, function(r) any(nzchar(r))))
    out <- c(out, paste0("[Sheet: ", nm, "] used range ", dimref %||% "?", " (", format(n_cells, big.mark = ","), " cells, ", format(n_rows_all, big.mark = ","), " rows",
                         if (n_rows_all > settings$max_rows) paste0("; table below shows the first ", settings$max_rows, " rows"), ")"))
    if (length(keep_r) && length(keep_c)) {
      g <- grid[keep_r, keep_c, drop = FALSE]
      hdr <- c("row", vapply(keep_c, function(i) { s <- ""; while (i > 0) { r <- (i - 1) %% 26; s <- paste0(LETTERS[r + 1], s); i <- (i - 1) %/% 26 }; s }, ""))
      out <- c(out, pipe_table(c(list(hdr), lapply(seq_len(nrow(g)), function(i) c(keep_r[i], g[i, ])))))
    }
    # formulas anywhere in the sheet (up to max_formulas in total), found with one query
    fnodes <- xfind(x, "//*[local-name()='sheetData']//*[local-name()='c'][*[local-name()='f' and normalize-space(.) != '']]")
    fnodes <- fnodes[seq_len(min(length(fnodes), max(0, settings$max_formulas - nform)))]
    fm <- vapply(fnodes, function(c0) xml2::xml_text(xfind(c0, "./*[local-name()='f']")[[1]]), "")
    fv <- vapply(fnodes, function(c0) { v <- xfind(c0, "./*[local-name()='v']"); if (length(v)) xml2::xml_text(v[[1]]) else "" }, "")
    fref <- xml2::xml_attr(fnodes, "r"); ftyp <- xml2::xml_attr(fnodes, "t"); fv[ftyp %in% "s" & nzchar(fv)] <- shared[as.integer(fv[ftyp %in% "s" & nzchar(fv)]) + 1]
    if (length(fnodes)) {
      nform <- nform + length(fnodes)
      out <- c(out, paste0("[Formulas in ", nm, "]"), paste0("- ", fref, ": =", fm, "  -> ", ifelse(nzchar(fv), fv, "(value not stored)")))
    }
  }
  for (ch in grep("^xl/charts/chart[0-9]+[.]xml$", zip_list(f), value = TRUE)) out <- c(out, chart_text(f, ch, tmp))
  paste(out, collapse = "\n")
}
proc_xls <- function(f, settings) {
  sh <- readxl::excel_sheets(f); out <- character(0)
  for (s in sh) { d <- suppressMessages(readxl::read_excel(f, sheet = s, col_names = FALSE, n_max = settings$max_rows))
    d <- as.data.frame(d)[, seq_len(min(ncol(d), settings$max_cols)), drop = FALSE]; d[is.na(d)] <- ""
    out <- c(out, paste0("[Sheet: ", s, "] (values only; formulas are not stored readably in .xls)"),
             pipe_table(lapply(seq_len(nrow(d)), function(i) as.character(unlist(d[i, ]))))) }
  paste(out, collapse = "\n")
}

# ---- other types ----------------------------------------------------------------------------------------------------------
proc_text <- function(f) { x <- readLines(f, warn = FALSE, encoding = "UTF-8", n = 20000); paste(x, collapse = "\n") }
proc_html <- function(f) { h <- xml2::read_html(f); xml2::xml_remove(xfind(h, "//script|//style")); ext_clean(xml2::xml_text(h)) }
# Google Docs / Sheets / Slides in Google Drive for desktop are small pointer files: the content stays online.
proc_gnative <- function(f, ext) {
  kind <- c(gdoc = "Google Docs document", gsheet = "Google Sheets spreadsheet", gslides = "Google Slides presentation",
            gdraw = "Google Drawing", gform = "Google Form")[[ext]] %||% "Google Drive file"
  url <- tryCatch({ j <- jsonlite::fromJSON(f); j$url %||% j$doc_id %||% "" }, error = function(e) "")
  paste0("[", kind, ": its content stays in Google Drive and is not stored on this computer, so it cannot be read offline. ",
         "To include it, open it and use File > Download (", c(gdoc = ".docx or .pdf", gsheet = ".xlsx", gslides = ".pptx or .pdf")[[ext]] %||% ".pdf",
         ") into the same course folder, then scan again.", if (nzchar(url)) paste0(" Link: ", url), "]")
}
proc_image <- function(f, ctx, settings) {
  inf <- if (requireNamespace("magick", quietly = TRUE)) tryCatch(magick::image_info(magick::image_read(f))[1, ], error = function(e) NULL) else NULL
  what <- paste0(toupper(tools::file_ext(f)), " image", if (!is.null(inf)) paste0(", ", inf$width, " x ", inf$height, " px"), ", ", ext_size(file.size(f)))
  base <- tools::file_path_sans_ext(basename(f)); hint <- trimws(gsub("[_-]+", " ", base))
  paste0(visual_note("image", what), "\n[File name as a hint to its content: ", hint, "]")
}
ext_office_pdf <- function(f, ctx, settings) {
  so <- ext_soffice(settings); if (!nzchar(so)) return(NULL)
  dest <- file.path(ctx$index_dir, "tmp"); dir.create(dest, showWarnings = FALSE, recursive = TRUE)
  target <- file.path(dest, paste0(ctx$file_id, ".pdf")); if (file.exists(target)) return(target)
  work <- tempfile(); dir.create(work); on.exit(unlink(work, recursive = TRUE), add = TRUE)
  # LibreOffice must not inherit R's library path (it breaks soffice.bin on Linux)
  env <- Sys.getenv(); env <- env[setdiff(names(env), "LD_LIBRARY_PATH")]
  if (requireNamespace("processx", quietly = TRUE)) {
    try(processx::run(so, c("--headless", "--convert-to", "pdf", "--outdir", work, f), error_on_status = FALSE, timeout = 300, env = env), silent = TRUE)
  } else suppressWarnings(try(system2(so, c("--headless", "--convert-to", "pdf", "--outdir", shQuote(work), shQuote(f)), stdout = FALSE, stderr = FALSE), silent = TRUE))
  got <- list.files(work, pattern = "[.]pdf$", full.names = TRUE)
  if (!length(got)) return(NULL); file.copy(got[1], target, overwrite = TRUE); target
}

