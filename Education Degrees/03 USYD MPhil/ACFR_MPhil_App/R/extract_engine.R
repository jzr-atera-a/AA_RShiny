# R/extract_engine.R - course-material extraction engine (no Shiny code; also run by tools/extract_worker.R).
#
# Reads every PDF, Word, PowerPoint, Excel, text and image file in the course folders of each term and writes
# ONE readable text file per term (data/extracted/USYD_MPhil_<Group>_content.txt), course by course.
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
# Resumable: the work is split into small units (a few pages, a few slides, one file). After every unit the record
# index (_index/units.csv, status.json, cache/) is updated, so a pause, crash or closed app resumes where it stopped.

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
  root = "", terms = list(Modules = "", Thesis = "", Publications = "", Other = ""),
  formats = ext_formats_default(), max_mb = 0, part_timeout_min = 10,
  ignore = "_old;Archive", output_dir = file.path(app_dir, "data", "extracted"),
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
proc_html <- function(f) tryCatch({ h <- xml2::read_html(f); xml2::xml_remove(xfind(h, "//script|//style")); ext_clean(xml2::xml_text(h)) },
  error = function(e) {                                   # fragments without a root element: strip the tags instead
    x <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    x <- gsub("(?is)<(script|style)[^>]*>.*?</\\1>", " ", x, perl = TRUE); ext_clean(gsub("<[^>]+>", " ", x)) })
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

# ---- scan: folders -> files -> units -------------------------------------------------------------------------------
# course_dict: data.frame(code, title, aliases) used to recognise folder names
ext_match_course <- function(folder, dict) {
  nf <- ext_norm(folder); tf <- strsplit(trimws(nf), " +")[[1]]; tf <- tf[nchar(tf) > 2 & !tf %in% c("and", "the", "for", "versus", "vs")]
  if (grepl("\\bmba ?[0-9]+", nf)) { code <- toupper(gsub(" ", "", regmatches(nf, regexpr("mba ?[0-9]+[a-z]?", nf)))); if (code %in% dict$code) return(code) }
  best <- ""; bs <- 0
  for (i in seq_len(nrow(dict))) {
    cand <- c(dict$title[i], strsplit(dict$aliases[i] %||% "", ";")[[1]])
    for (cd in cand[nzchar(cand)]) {
      tc <- strsplit(trimws(ext_norm(cd)), " +")[[1]]; tc <- tc[nchar(tc) > 2 & !tc %in% c("and", "the", "for", "versus", "vs")]
      if (!length(tc) || !length(tf)) next
      s <- length(intersect(tf, tc)) / length(union(tf, tc)); if (ext_norm(cd) == nf) s <- 1
      if (s > bs) { bs <- s; best <- dict$code[i] }
    }
  }
  if (bs >= 0.5) best else ""
}

# Which group a top-level folder of the main folder belongs to, from its name (Modules, Thesis, Publications, Other)
EXT_GROUP_WORDS <- list(Modules = c("module", "modules", "modulo", "course", "courses", "coursework", "unit", "units", "subject", "subjects", "lecture", "lectures", "class"),
                        Thesis = c("thesis", "tesis", "dissertation", "chapter", "chapters", "mphil"),
                        Publications = c("publication", "publications", "paper", "papers", "conference", "conferences", "journal", "article", "articles", "icra", "postdoc", "proceedings"))
ext_group_of <- function(name, groups) {
  w <- strsplit(trimws(ext_norm(name)), " +")[[1]]
  for (g in names(EXT_GROUP_WORDS)) if (g %in% groups && any(w %in% EXT_GROUP_WORDS[[g]])) return(g)
  for (g in groups) if (grepl(tolower(g), tolower(name), fixed = TRUE)) return(g)
  ""
}
ext_ignored <- function(x, ign) length(ign) > 0 && any(vapply(ign, function(g) grepl(tolower(g), tolower(x), fixed = TRUE), TRUE))

# The folders to read, as (group, folder label, directory, recursive). Every file under every folder given is found:
#   * a group folder (Modules, Thesis, ...): each sub-folder is one item (read recursively); files lying directly in the
#     group folder are one more item;
#   * the main folder: each top-level sub-folder goes to the group its name suggests (a folder called "Thesis" or
#     "Publications"); a group folder found this way is split into its sub-folders as above; any other top-level
#     folder is one item of the group "Other" (or "Modules" when its name matches a module); files lying directly in
#     the main folder are one more item of "Other".
ext_targets <- function(settings, dict) {
  ign <- trimws(strsplit(settings$ignore %||% "", "[;,]")[[1]]); ign <- ign[nzchar(ign)]
  groups <- names(settings$terms); other <- if ("Other" %in% groups) "Other" else groups[length(groups)]
  out <- list(); add <- function(g, label, dir, rec) out[[length(out) + 1]] <<- list(group = g, label = label, dir = dir, recursive = rec)
  split_group <- function(g, p) {
    for (cdir in sort(list.dirs(p, recursive = FALSE))) if (!ext_ignored(basename(cdir), ign)) add(g, basename(cdir), cdir, TRUE)
    add(g, paste0("(files in ", basename(p), ")"), p, FALSE)
  }
  used <- character(0)
  for (g in groups) { p <- settings$terms[[g]] %||% ""; if (nzchar(p) && path_ok(p)) { split_group(g, p); used <- c(used, normalizePath(p, winslash = "/", mustWork = FALSE)) } }
  root <- settings$root %||% ""
  if (nzchar(root) && path_ok(root)) {
    for (d in sort(list.dirs(root, recursive = FALSE))) {
      nm <- basename(d); if (ext_ignored(nm, ign) || normalizePath(d, winslash = "/", mustWork = FALSE) %in% used) next
      g <- ext_group_of(nm, groups)
      if (nzchar(g) && !nzchar(settings$terms[[g]] %||% "")) split_group(g, d)
      else if (nzchar(g)) add(g, nm, d, TRUE)
      else add(if ("Modules" %in% groups && nzchar(ext_match_course(nm, dict))) "Modules" else other, nm, d, TRUE)
    }
    add(other, paste0("(files in ", basename(root), ")"), root, FALSE)
  }
  out
}

ext_scan <- function(settings, dict) {
  ign <- trimws(strsplit(settings$ignore %||% "", "[;,]")[[1]]); ign <- ign[nzchar(ign)]
  files <- list(); units <- list(); fid <- 0; skipped <- list()
  fmts <- unlist(settings$formats %||% ext_formats_default()); max_b <- (suppressWarnings(as.numeric(settings$max_mb)) %||% 0) * 1e6
  terms <- settings$terms
  targets <- ext_targets(settings, dict)
  for (tg in targets) {
    t <- tg$group; cname <- tg$label; cdir <- tg$dir
    {
      code <- ext_match_course(cname, dict)
      ff <- list.files(cdir, recursive = tg$recursive, full.names = TRUE, all.files = FALSE, include.dirs = FALSE)
      ff <- ff[!dir.exists(ff)]
      rel0 <- substring(ff, nchar(cdir) + 2)
      keep <- !grepl("(^|/)(~\\$|\\.)", rel0) & !grepl("desktop[.]ini$|thumbs[.]db$", ff, ignore.case = TRUE)
      keep <- keep & !vapply(rel0, function(x) ext_ignored(x, ign), TRUE)
      ff <- ff[keep]
      ff <- ff[order(tolower(ff))]
      grp <- vapply(tools::file_ext(ff), ext_format_of, "")                                 # formats not ticked are skipped
      for (g in unique(grp[!grp %in% fmts])) skipped[[g]] <- (skipped[[g]] %||% 0) + sum(grp == g)
      ff <- ff[grp %in% fmts]
      if (isTRUE(max_b > 0) && length(ff)) { big <- file.size(ff) > max_b; big[is.na(big)] <- FALSE
        if (any(big)) skipped[["too large"]] <- (skipped[["too large"]] %||% 0) + sum(big); ff <- ff[!big] }
      for (f in ff) {
        fid <- fid + 1; ext <- tolower(tools::file_ext(f)); kind <- ext_kind(ext); fi <- file.info(f)
        n <- NA_integer_; plan <- list()
        if (kind == "pdf") { n <- tryCatch(pdftools::pdf_info(f)$pages, error = function(e) NA_integer_)
          step <- settings$pages_per_unit
          if (!is.na(n) && n > 0) for (a in seq(1, n, by = step)) { b <- min(n, a + step - 1)
            plan[[length(plan) + 1]] <- list(a = a, b = b, est = (b - a + 1) * EXT_COST[["page"]]) }
          else plan[[1]] <- list(a = 1, b = 1e5, est = 5) }
        else if (kind == "pptx") { n <- length(grep("^ppt/slides/slide[0-9]+[.]xml$", zip_list(f))); step <- settings$slides_per_unit
          for (a in seq(1, max(n, 1), by = step)) plan[[length(plan) + 1]] <- list(a = a, b = min(max(n, 1), a + step - 1), est = (min(max(n, 1), a + step - 1) - a + 1) * EXT_COST[["slide"]]) }
        else if (kind == "docx") plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["file"]])
        else if (kind %in% c("xlsx", "xls")) plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["sheet"]] * 3)
        else if (kind == "image") plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["image"]])
        else if (kind == "convert") plan[[1]] <- list(a = 1, b = 1, est = 20)
        else plan[[1]] <- list(a = 1, b = 1, est = 0.2)
        files[[fid]] <- data.frame(file_id = sprintf("F%05d", fid), term = t, course_folder = cname, code = code, path = f,
                                   rel = substring(f, nchar(cdir) + 2), ext = ext, kind = kind, size = fi$size,
                                   mtime = format(fi$mtime, "%Y-%m-%d %H:%M"), n = n, stringsAsFactors = FALSE)
        for (k in seq_along(plan)) units[[length(units) + 1]] <- data.frame(unit_id = sprintf("F%05d_%03d", fid, k), file_id = sprintf("F%05d", fid),
          seq = k, a = plan[[k]]$a, b = plan[[k]]$b, est = round(plan[[k]]$est, 2), status = "pending", secs = NA_real_,
          finished = "", error = "", stringsAsFactors = FALSE)
      }
    }
  }
  list(files = if (length(files)) do.call(rbind, files) else NULL, units = if (length(units)) do.call(rbind, units) else NULL, terms = terms,
       skipped = unlist(skipped), folders = vapply(targets, function(tg) tg$dir, ""))
}

# keep finished work for files that did not change since the last scan
ext_merge <- function(old, new) {
  if (is.null(old$files) || is.null(new$files)) return(new)
  key_old <- paste(old$files$path, old$files$size, old$files$mtime); key_new <- paste(new$files$path, new$files$size, new$files$mtime)
  next_id <- max(as.integer(sub("^F", "", old$files$file_id)), 0) + 1
  ids_new <- new$files$file_id; units_out <- list()
  for (i in seq_len(nrow(new$files))) {
    nf <- ids_new[i]; nu <- new$units[new$units$file_id == nf, , drop = FALSE]; j <- match(key_new[i], key_old)
    ou <- if (!is.na(j)) old$units[old$units$file_id == old$files$file_id[j], , drop = FALSE] else NULL
    if (!is.null(ou) && nrow(ou) == nrow(nu) && all(ou$a == nu$a)) {
      new$files$file_id[i] <- old$files$file_id[j]                      # unchanged file: keep its finished work, refresh estimates
      nu[, c("unit_id", "file_id", "status", "secs", "finished", "error")] <- ou[, c("unit_id", "file_id", "status", "secs", "finished", "error")]
    } else {
      id <- sprintf("F%05d", next_id); next_id <- next_id + 1
      new$files$file_id[i] <- id; nu$file_id <- id; nu$unit_id <- sprintf("%s_%03d", id, nu$seq)
    }
    units_out[[i]] <- nu
  }
  new$units <- do.call(rbind, units_out)
  new
}

# ---- record index ------------------------------------------------------------------------------------------------------------
ext_save_plan <- function(dir, plan, settings, course_map) {
  dir.create(file.path(dir, "cache"), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(plan$files, file.path(dir, "files.csv"), row.names = FALSE)
  utils::write.csv(plan$units, file.path(dir, "units.csv"), row.names = FALSE)
  utils::write.csv(course_map, file.path(dir, "course_map.csv"), row.names = FALSE)
  s <- settings; s$terms <- plan$terms %||% s$terms
  jsonlite::write_json(s, file.path(dir, "settings.json"), auto_unbox = TRUE, pretty = TRUE)
}
ext_load <- function(dir) {
  if (!file.exists(file.path(dir, "units.csv"))) return(NULL)
  rd <- function(n) utils::read.csv(file.path(dir, n), stringsAsFactors = FALSE, colClasses = "character")
  u <- rd("units.csv"); for (k in c("seq", "a", "b", "est", "secs")) u[[k]] <- suppressWarnings(as.numeric(u[[k]]))
  u$error[is.na(u$error)] <- ""; u$finished[is.na(u$finished)] <- ""
  fl <- rd("files.csv"); fl$size <- as.numeric(fl$size); fl$n <- suppressWarnings(as.numeric(fl$n))
  cm <- if (file.exists(file.path(dir, "course_map.csv"))) rd("course_map.csv") else NULL
  st <- jsonlite::read_json(file.path(dir, "settings.json"), simplifyVector = TRUE)
  list(files = fl, units = u, course_map = cm, settings = st)
}
ext_write_status <- function(dir, ...) {
  f <- file.path(dir, "status.json"); s <- if (file.exists(f)) tryCatch(jsonlite::read_json(f), error = function(e) list()) else list()
  s <- utils::modifyList(s, list(...)); s$heartbeat <- ext_now()
  tf <- paste0(f, ".tmp"); jsonlite::write_json(s, tf, auto_unbox = TRUE, pretty = TRUE); file.rename(tf, f)
}
ext_read_status <- function(dir) { f <- file.path(dir, "status.json"); if (file.exists(f)) tryCatch(jsonlite::read_json(f), error = function(e) list()) else list() }
ext_log <- function(dir, ...) cat(ext_now(), " ", ..., "\n", sep = "", file = file.path(dir, "log.txt"), append = TRUE)
# Is the background run really alive? Checked on the process itself (ps package), not on how recent the last heartbeat
# is: a long step no longer looks dead, and a crashed run no longer looks alive.
ext_proc_info <- function(pid) {
  pid <- suppressWarnings(as.integer(pid %||% NA)); if (is.na(pid) || !requireNamespace("ps", quietly = TRUE)) return(NULL)
  tryCatch({
    h <- ps::ps_handle(pid); if (!ps::ps_is_running(h)) return(list(alive = FALSE))
    ct <- ps::ps_cpu_times(h); mem <- ps::ps_memory_info(h)
    kids <- tryCatch(vapply(ps::ps_children(h, recursive = TRUE), function(k) tryCatch(ps::ps_name(k), error = function(e) ""), ""), error = function(e) character(0))
    list(alive = TRUE, pid = pid, name = ps::ps_name(h), cpu = sum(ct[c("user", "system")], na.rm = TRUE), mem_mb = round(mem[["rss"]] / 1e6),
         created = ps::ps_create_time(h), children = kids[nzchar(kids)])
  }, error = function(e) list(alive = FALSE))
}
ext_alive <- function(st, secs = 300) {
  if (!identical(st$state, "running")) return(FALSE)
  pi <- ext_proc_info(st$pid)
  if (!is.null(pi)) return(isTRUE(pi$alive))
  !is.null(st$heartbeat) && difftime(Sys.time(), as.POSIXct(st$heartbeat), units = "secs") < secs   # no ps package: old rule
}
# mark parts as failed (used when a step is stopped for taking too long, or skipped by the user)
ext_fail_units <- function(dir, unit_ids, msg) {
  f <- file.path(dir, "units.csv"); if (!file.exists(f) || !length(unit_ids)) return(invisible(0))
  u <- utils::read.csv(f, stringsAsFactors = FALSE, colClasses = "character"); k <- u$unit_id %in% unit_ids & u$status == "pending"
  u$status[k] <- "failed"; u$error[k] <- msg; u$finished[k] <- ext_now()
  tf <- paste0(f, ".tmp"); utils::write.csv(u, tf, row.names = FALSE); file.rename(tf, f); invisible(sum(k))
}

course_label <- function(cm, term, folder) {
  r <- cm[cm$term == term & cm$course_folder == folder, , drop = FALSE]
  if (!nrow(r)) return(folder)
  if (nzchar(r$code[1] %||% "")) paste(r$code[1], r$title[1] %||% folder) else folder
}
included <- function(cm, term, folder) { r <- cm[cm$term == term & cm$course_folder == folder, , drop = FALSE]; !nrow(r) || !identical(toupper(r$include[1]), "NO") }

# ---- run ----------------------------------------------------------------------------------------------------------------------
# Read the whole file once before processing it, in 8 MB chunks, and log how long that takes. On Google Drive (streaming)
# this is when the file is downloaded, so the log separates "waiting for the file" from "extracting text".
ext_fetch_file <- function(dir, f) {
  t0 <- Sys.time(); last <- t0; got <- 0; size <- suppressWarnings(as.numeric(f$size)); ok <- TRUE
  ext_log(dir, "  - reading the file from disk (", ext_size(size), ")")
  ext_write_status(dir, current_sub = "reading the file from disk (if this takes long: Google Drive may be downloading it, or the file is locked)", sub_started = ext_now())
  con <- tryCatch(file(f$path, "rb"), error = function(e) { ext_log(dir, "  cannot open file: ", conditionMessage(e)); NULL })
  if (is.null(con)) return(invisible(FALSE))
  repeat {
    b <- tryCatch(readBin(con, "raw", 8e6), error = function(e) { ext_log(dir, "  read error: ", conditionMessage(e)); ok <<- FALSE; raw(0) })
    if (!length(b)) break
    got <- got + length(b)
    if (difftime(Sys.time(), last, units = "secs") > 10) { last <- Sys.time()
      ext_log(dir, sprintf("  still reading the file: %s of %s after %.0f s (Google Drive may be downloading it)", ext_size(got), ext_size(size), as.numeric(difftime(last, t0, units = "secs"))))
      ext_write_status(dir, current_sub = paste0("reading the file from disk: ", ext_size(got), " of ", ext_size(size))) }
  }
  close(con)
  secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  if (secs > 2) ext_log(dir, sprintf("  file read from disk in %.1f s (%s)%s", secs, ext_size(got), if (secs > 10) " - slow: probably downloaded from Google Drive" else ""))
  invisible(ok)
}
ext_process_unit <- function(u, f, st, dir, stop_fn) {
  ctx <- list(course = course_label(st$course_map, f$term, f$course_folder), file = f$rel, file_id = f$file_id, index_dir = dir,
              heartbeat = function(where) ext_write_status(dir, current = paste0(f$rel, " (", where, ")")),
              step = function(msg) { ext_log(dir, "  - ", msg); ext_write_status(dir, current_sub = msg, sub_started = ext_now()) })
  s <- st$settings
  ctx$step(switch(f$kind, pdf = sprintf("reading text of pages %s-%s", u$a, min(u$b, f$n %||% u$b)), pptx = sprintf("reading slides %s-%s", u$a, u$b),
                  docx = "reading the Word document (text, tables, figures)", xlsx = "opening the workbook", xls = "reading the old Excel file",
                  convert = "converting with LibreOffice first (can take a minute)", image = "reading image size", gnative = "Google link: noting it",
                  "reading the file"))
  switch(f$kind,
    pdf = proc_pdf(f$path, u$a, u$b, ctx, s, stop_fn),
    pptx = proc_pptx(f$path, u$a, u$b, ctx, s, stop_fn),
    docx = proc_docx(f$path, ctx, s),
    xlsx = proc_xlsx(f$path, ctx, s), xls = proc_xls(f$path, s),
    text = proc_text(f$path), html = proc_html(f$path),
    image = proc_image(f$path, ctx, s),
    convert = { p <- ext_office_pdf(f$path, ctx, s); if (is.null(p)) "[Legacy format: install LibreOffice to extract it, or save it as .docx/.pptx/.pdf]"
                else proc_pdf(p, 1, pdftools::pdf_info(p)$pages, ctx, s, stop_fn) },
    gnative = proc_gnative(f$path, f$ext),
    paste0("[Not extracted: ", toupper(f$ext), " file, ", ext_size(f$size), "]"))
}

ext_run <- function(dir, max_units = Inf) {
  st <- ext_load(dir); if (is.null(st)) stop("No scan found. Scan the folders first.")
  pause_flag <- file.path(dir, "pause.flag"); unlink(pause_flag)
  stop_fn <- function() file.exists(pause_flag)
  ext_write_status(dir, state = "running", pid = Sys.getpid(), started = ext_now(), message = "")
  ext_log(dir, "run started (pid ", Sys.getpid(), ")")
  done_n <- 0
  inc <- vapply(seq_len(nrow(st$files)), function(i) included(st$course_map, st$files$term[i], st$files$course_folder[i]), TRUE)
  todo_files <- st$files$file_id[inc]
  repeat {
    if (stop_fn()) { ext_write_status(dir, state = "paused", current = ""); ext_log(dir, "paused by user"); ext_assemble(dir); return(invisible("paused")) }
    i <- which(st$units$status == "pending" & st$units$file_id %in% todo_files)[1]
    if (is.na(i) || done_n >= max_units) break
    u <- st$units[i, ]; f <- st$files[st$files$file_id == u$file_id, ]
    ext_write_status(dir, current = paste0(f$rel, " [", f$kind, " ", u$a, "-", u$b, "]"), current_course = course_label(st$course_map, f$term, f$course_folder), current_term = f$term)
    n_done <- sum(st$units$status != "pending" & st$units$file_id %in% todo_files); n_all <- sum(st$units$file_id %in% todo_files)
    n_parts <- sum(st$units$file_id == u$file_id)
    ext_write_status(dir, step_started = ext_now(), step_file_size = f$size, current_unit = u$unit_id, current_file_id = f$file_id, current_sub = "", sub_started = ext_now())
    ext_log(dir, sprintf("START [%d/%d] %s / %s / %s | %s %s | part %s of %s (%s %s-%s)", n_done + 1, n_all, f$term, course_label(st$course_map, f$term, f$course_folder),
                         f$rel, toupper(f$kind), ext_size(suppressWarnings(as.numeric(f$size))), u$seq, n_parts,
                         switch(f$kind, pdf = "pages", pptx = "slides", xlsx = , xls = "sheets", "items"), u$a, u$b))
    t0 <- Sys.time()
    if (identical(as.integer(u$seq), 1L) && !f$kind %in% c("gnative")) ext_fetch_file(dir, f)
    res <- tryCatch(list(ok = TRUE, txt = ext_process_unit(u, f, st, dir, stop_fn)), error = function(e) list(ok = FALSE, err = conditionMessage(e)))
    secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (res$ok) ext_log(dir, sprintf("DONE  [%d/%d] in %.1f s, %s characters of text", n_done + 1, n_all, secs, format(nchar(paste(res$txt, collapse = "\n")), big.mark = ",")))
    if (!res$ok && identical(res$err, "paused")) next
    if (res$ok) {
      cdir <- file.path(dir, "cache", u$file_id); dir.create(cdir, showWarnings = FALSE, recursive = TRUE)
      writeLines(enc2utf8(res$txt), file.path(cdir, sprintf("%03d.txt", u$seq)), useBytes = TRUE)
      st$units$status[i] <- "done"; st$units$error[i] <- ""
    } else { st$units$status[i] <- "failed"; st$units$error[i] <- substr(gsub("[\r\n]+", " ", res$err), 1, 300); ext_log(dir, "FAILED ", f$rel, ": ", res$err) }
    st$units$secs[i] <- round(secs, 2); st$units$finished[i] <- ext_now(); done_n <- done_n + 1
    tf <- file.path(dir, "units.csv.tmp"); utils::write.csv(st$units, tf, row.names = FALSE); file.rename(tf, file.path(dir, "units.csv"))
    # when a course is complete, rebuild its term file so the output is always readable
    same <- st$files$file_id[st$files$term == f$term & st$files$course_folder == f$course_folder]
    if (!any(st$units$status[st$units$file_id %in% same] == "pending")) { ext_assemble(dir, terms = f$term); ext_log(dir, "course complete: ", f$term, " / ", f$course_folder) }
  }
  left <- sum(st$units$status == "pending" & st$units$file_id %in% todo_files)
  ext_assemble(dir)
  ext_write_status(dir, state = if (left == 0) "finished" else "paused", current = "", finished = ext_now())
  ext_log(dir, if (left == 0) "run finished" else "run stopped")
  invisible(if (left == 0) "finished" else "stopped")
}

# ---- assemble the term files -----------------------------------------------------------------------------------------------------
ext_assemble <- function(dir, terms = NULL) {
  st <- ext_load(dir); if (is.null(st)) return(invisible(NULL))
  outdir <- dirname(dir); fl <- st$files; u <- st$units; cm <- st$course_map
  terms <- terms %||% unique(fl$term); written <- character(0)
  for (t in terms) {
    ft <- fl[fl$term == t, , drop = FALSE]; if (!nrow(ft)) next
    folders <- unique(ft$course_folder); folders <- folders[vapply(folders, function(cf) included(cm, t, cf), TRUE)]
    labs <- vapply(folders, function(cf) course_label(cm, t, cf), "")
    ord <- order(ifelse(grepl("^MOD", labs), 0, 1), labs); folders <- folders[ord]; labs <- labs[ord]
    path <- file.path(outdir, paste0("USYD_MPhil_", t, "_content.txt")); con <- file(paste0(path, ".tmp"), open = "w", encoding = "UTF-8")
    w <- function(...) writeLines(paste0(...), con)
    uu <- u[u$file_id %in% ft$file_id, ]; pct <- if (nrow(uu)) round(100 * sum(uu$est[uu$status == "done"]) / max(sum(uu$est), 1e-9)) else 0
    w(ext_rule("#")); w("# USYD MPhil - BAYESIAN LEARNING APPLIED IN ROBOTICS - ", toupper(t), " - CONTENT")
    src <- st$settings$terms[[t]] %||% ""; if (!nzchar(src)) src <- paste0(st$settings$root %||% "", " (all sub-folders)")
    w("# Extracted from: ", src); w("# Generated: ", ext_now(), "   Progress: ", pct, "% of this group's material")
    w("# Method: text and structure stored in the files only (no OCR, no AI, no internet). Visual content is located and",
      " labelled [Visual content - ...]; scanned pages are flagged.")
    w(ext_rule("#")); w(""); w("CONTENTS")
    for (k in seq_along(folders)) { nf <- sum(ft$course_folder == folders[k]); w(sprintf("  %2d. %s  (%d files)", k, labs[k], nf)) }
    w("")
    for (k in seq_along(folders)) {
      fc <- ft[ft$course_folder == folders[k], , drop = FALSE]
      w(""); w(ext_rule("=")); w("FOLDER ", k, ": ", labs[k], "   [folder: ", folders[k], "]")
      w("Files: ", nrow(fc), "   Pages/slides: ", sum(fc$n, na.rm = TRUE)); w(ext_rule("="))
      for (j in seq_len(nrow(fc))) {
        f <- fc[j, ]; fu <- u[u$file_id == f$file_id, , drop = FALSE]; fu <- fu[order(fu$seq), ]
        w(""); w(ext_rule("-")); w("FILE ", k, ".", j, ": ", f$rel)
        w("Type: ", toupper(f$ext), "   ", if (!is.na(f$n)) paste0(f$n, if (f$kind == "pptx") " slides   " else " pages   "), ext_size(f$size), "   modified ", f$mtime)
        w(ext_rule("-"))
        for (r in seq_len(nrow(fu))) {
          cf <- file.path(dir, "cache", f$file_id, sprintf("%03d.txt", fu$seq[r]))
          if (fu$status[r] == "done" && file.exists(cf)) w(paste(readLines(cf, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
          else if (fu$status[r] == "failed") w("[Extraction failed for part ", fu$a[r], "-", fu$b[r], ": ", fu$error[r], "]")
          else w("[Not yet extracted: part ", fu$a[r], "-", fu$b[r], "]")
        }
      }
    }
    w(""); w(ext_rule("#")); w("# END OF ", toupper(t)); close(con)
    file.rename(paste0(path, ".tmp"), path); written <- c(written, path)
  }
  invisible(written)
}

# ---- status for the UI -------------------------------------------------------------------------------------------------------
ext_progress <- function(dir) {
  st <- ext_load(dir); if (is.null(st)) return(NULL)
  fl <- st$files; u <- st$units; cm <- st$course_map
  inc <- vapply(seq_len(nrow(fl)), function(i) included(cm, fl$term[i], fl$course_folder[i]), TRUE)
  u <- u[u$file_id %in% fl$file_id[inc], , drop = FALSE]
  u$term <- fl$term[match(u$file_id, fl$file_id)]; u$folder <- fl$course_folder[match(u$file_id, fl$file_id)]
  dn <- u$status %in% c("done", "failed")
  obs <- u[u$status == "done" & !is.na(u$secs), ]
  ratio <- if (nrow(obs) >= 3 && sum(obs$est) > 0) sum(obs$secs) / sum(obs$est) else 1
  remaining <- sum(u$est[!dn]) * ratio
  per <- do.call(rbind, lapply(split(u, paste(u$term, u$folder, sep = "\r")), function(d) data.frame(
    term = d$term[1], folder = d$folder[1], label = course_label(cm, d$term[1], d$folder[1]),
    files = length(unique(d$file_id)), files_done = sum(tapply(d$status %in% c("done", "failed"), d$file_id, all)),
    pct = round(100 * sum(d$est[d$status %in% c("done", "failed")]) / max(sum(d$est), 1e-9), 1),
    failed = sum(d$status == "failed"), eta = sum(d$est[!d$status %in% c("done", "failed")]) * ratio, stringsAsFactors = FALSE)))
  tord <- c("Modules", "Thesis", "Publications", "Other"); per <- per[order(match(per$term, tord), per$label), ]
  list(pct = round(100 * sum(u$est[dn]) / max(sum(u$est), 1e-9), 1), units = nrow(u), units_done = sum(dn), failed = sum(u$status == "failed"),
       files = sum(inc), files_done = sum(tapply(u$status %in% c("done", "failed"), u$file_id, all)),
       eta = remaining, elapsed = sum(u$secs, na.rm = TRUE), per = per, failed_units = u[u$status == "failed", c("unit_id", "folder", "file_id", "a", "b", "error")],
       files_df = fl, settings = st$settings)
}
ext_fmt_secs <- function(s) { s <- round(s); if (is.na(s)) return("-"); if (s < 60) paste0(s, " s") else if (s < 3600) sprintf("%d min %02d s", s %/% 60, s %% 60) else sprintf("%d h %02d min", s %/% 3600, (s %% 3600) %/% 60) }
