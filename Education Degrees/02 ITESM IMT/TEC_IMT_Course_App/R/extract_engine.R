# R/extract_engine.R - course-material extraction engine (no Shiny code; also run by tools/extract_worker.R).
#
# Same engine as the JBS MBA app. Reads every PDF, Word, PowerPoint, Excel, text and image file in the course folders of
# each SEMESTER and writes ONE readable text file per semester (data/extracted/TEC_IMT_<Semestre>_contenido.txt),
# course by course. Nothing is written into the app's course tabs: the text files are the output.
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

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.atomic(a) && is.na(a))) b else a

EXT_TYPES <- list(
  pdf = "pdf", docx = c("docx", "docm"), pptx = c("pptx", "pptm"), xlsx = c("xlsx", "xlsm"), xls = "xls",
  text = c("txt", "md", "csv", "tsv", "json", "r", "py", "sql", "tex", "log"), html = c("html", "htm"),
  image = c("png", "jpg", "jpeg", "gif", "bmp", "tif", "tiff", "webp", "svg"),
  convert = c("doc", "ppt", "rtf", "odt", "odp", "ods", "pps", "ppsx", "key", "pages"),
  gnative = c("gdoc", "gsheet", "gslides", "gdraw", "gform", "gmap", "gsite", "gjam", "gscript"))
# File formats the user can tick in Admin (settings$formats). Unticked formats are not read at all (not even listed).
EXT_FORMATS <- list(
  pdf        = list(label = "PDF (.pdf)", ext = "pdf", default = TRUE),
  word       = list(label = "Word (.docx .doc .rtf .odt .pages)", ext = c("docx", "docm", "doc", "rtf", "odt", "pages"), default = TRUE),
  powerpoint = list(label = "PowerPoint (.pptx .ppt .pps .odp .key)", ext = c("pptx", "pptm", "ppt", "pps", "ppsx", "odp", "key"), default = TRUE),
  excel      = list(label = "Excel (.xlsx .xls .ods): models and data sheets", ext = c("xlsx", "xlsm", "xls", "ods"), default = TRUE),
  notes      = list(label = "Text notes (.txt .md)", ext = c("txt", "md"), default = TRUE),
  data       = list(label = "Data and code (.csv .tsv .json .r .py .sql .tex .log)", ext = c("csv", "tsv", "json", "r", "py", "sql", "tex", "log"), default = TRUE),
  web        = list(label = "Web pages (.html .htm)", ext = c("html", "htm"), default = TRUE),
  images     = list(label = "Images (.png .jpg .svg ...): size and the text stored in the file", ext = c("png", "jpg", "jpeg", "gif", "bmp", "tif", "tiff", "webp", "svg"), default = TRUE),
  google     = list(label = "Google Docs/Sheets/Slides links (.gdoc ...): listed with a download note", ext = c("gdoc", "gsheet", "gslides", "gdraw", "gform", "gmap", "gsite", "gjam", "gscript"), default = TRUE),
  other      = list(label = "Any other file: read as text, or the readable text inside it", ext = character(0), default = TRUE))
ext_format_of <- function(ext) { ext <- tolower(ext); for (g in names(EXT_FORMATS)) if (ext %in% EXT_FORMATS[[g]]$ext) return(g); "other" }
ext_formats_default <- function() names(EXT_FORMATS)[vapply(EXT_FORMATS, function(x) isTRUE(x$default), TRUE)]
# estimated seconds per unit of work (refined at run time from the observed speed)
EXT_COST <- c(page = 0.12, slide = 0.3, file = 1, sheet = 1.5, image = 0.3)

# Semesters of plan IMT04 (the "terms" of the MBA app): one source folder and one text file each.
EXT_TERMS <- c("Remedial", paste("Semestre", 1:9))
EXT_TERM_IDS <- c("rem", paste0("s", 1:9))
ext_term_file <- function(t) paste0("TEC_IMT_", gsub(" ", "_", t), "_contenido.txt")
# Is a folder name the folder of semester t? ("Semestre 3", "3er semestre", "3o Semestre", "Sem 03", "S3", "3")
ext_term_dir_match <- function(name, t) {
  n <- ext_norm(name)
  if (t == "Remedial") return(grepl("remedial|propedeutic", n))
  k <- sub("Semestre ", "", t)
  ord <- c("primer|primero", "segundo", "tercer|tercero", "cuarto", "quinto", "sexto", "septimo|setimo", "octavo", "noveno")[as.integer(k)]
  if (grepl(paste0("(^| )(", ord, ")( |$)"), n) && grepl("semestre|sem( |$)", n)) return(TRUE)
  grepl(paste0("^ *(s|sem|semestre)? *0?", k, " *(er|ero|do|o|to|vo|no|mo)? *(semestre|sem)? *$"), n) ||
    grepl(paste0("(semestre|sem) *0?", k, "( |$)"), n) || grepl(paste0("(^| )0?", k, " *(er|ero|do|o|to|vo|no|mo)? +semestre"), n)
}
# Version of the readers: work done by older readers is not reused (a new scan re-reads every file once)
EXT_ENGINE_VERSION <- "2026-12-full-text"
ext_settings_default <- function(app_dir = getwd()) list(engine = EXT_ENGINE_VERSION,
  root = "", terms = stats::setNames(as.list(rep("", length(EXT_TERMS))), EXT_TERMS),
  formats = ext_formats_default(), max_mb = 0, part_timeout_min = 10,
  ignore = "", output_dir = file.path(app_dir, "data", "extracted"),
  visual_notes = TRUE, pages_per_unit = 20, slides_per_unit = 10,
  max_rows = 1000000, max_cols = 16384, max_formulas = 1000000, soffice = "")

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
ext_norm <- function(x) {
  x <- as.character(x); u <- !is.na(x) & Encoding(x) == "unknown" & validUTF8(x); Encoding(x)[u] <- "UTF-8"
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00e0\u00e8\u00ec\u00f2\u00f9\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1", "aeiouunaeiouAEIOUUN", x)
  x <- tolower(x); x <- gsub("&", " y ", x, fixed = TRUE); gsub("[^a-z0-9]+", " ", x) }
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
zip_list <- function(f) tryCatch(ext_safe_name(utils::unzip(f, list = TRUE)$Name), error = function(e) character(0))   # names made valid UTF-8 (old zips)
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
  if (chars == 0) return("no text layer (scanned or image-only page); its text cannot be read without OCR")
  if (chars < 60 && sc[["ink"]] > 0.05) return("mostly graphics with little text (chart, diagram, picture or scan)")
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
      if ((nchar(t) < 60 && (nchar(t) == 0 || sc[["ink"]] > 0.05)) || is_visual_page(nchar(t), sc, land)) block <- paste(block, visual_note(paste("page", i), pdf_visual_kind(nchar(t), sc)), sep = "\n")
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
    val <- xml2::xml_text(xml2::xml_find_first(cells, "./*[local-name()='v']", ns = character()))
    noval <- which(is.na(val)); if (length(noval)) val[noval] <- vapply(cells[noval], function(c0) paste(xml2::xml_text(xfind(c0, ".//*[local-name()='t']")), collapse = ""), "")
    sidx <- which(typ %in% "s" & nzchar(val)); val[sidx] <- shared[as.integer(val[sidx]) + 1]
    rr <- as.integer(gsub("[A-Z]", "", ref))
    num <- suppressWarnings(as.numeric(val)); shown <- ifelse(!is.na(num) & !(typ %in% c("s", "str", "inlineStr")), format(signif(num, 10), trim = TRUE, scientific = FALSE), val)
    shown[is.na(shown)] <- ""; k <- !is.na(rr) & nzchar(shown)
    ur <- sort(unique(rr[k])); ucol <- sort(unique(cc[k]))
    grid <- matrix("", length(ur), length(ucol)); if (any(k)) grid[cbind(match(rr[k], ur), match(cc[k], ucol))] <- shown[k]
    keep_r <- ur; keep_c <- ucol
    out <- c(out, paste0("[Sheet: ", nm, "] used range ", dimref %||% "?", " (", format(n_cells, big.mark = ","), " cells, ", format(n_rows_all, big.mark = ","), " rows",
                         if (n_rows_all > settings$max_rows) paste0("; table below shows the first ", settings$max_rows, " rows"), ")"))
    if (length(keep_r) && length(keep_c)) {
      g <- grid
      hdr <- c("row", vapply(keep_c, function(i) { s <- ""; while (i > 0) { r <- (i - 1) %% 26; s <- paste0(LETTERS[r + 1], s); i <- (i - 1) %/% 26 }; s }, ""))
      out <- c(out, pipe_table(c(list(hdr), lapply(seq_len(nrow(g)), function(i) c(keep_r[i], g[i, ])))))
    }
    # formulas anywhere in the sheet (up to max_formulas in total), found with one query
    fnodes <- xfind(x, "//*[local-name()='sheetData']//*[local-name()='c'][*[local-name()='f' and normalize-space(.) != '']]")
    fnodes <- fnodes[seq_len(min(length(fnodes), max(0, settings$max_formulas - nform)))]
    fm <- xml2::xml_text(xml2::xml_find_first(fnodes, "./*[local-name()='f']", ns = character()))
    fv <- xml2::xml_text(xml2::xml_find_first(fnodes, "./*[local-name()='v']", ns = character())); fv[is.na(fv)] <- ""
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
proc_text <- function(f) proc_text_full(f)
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

# ---- scan: folders -> files -> units -------------------------------------------------------------------------------
# course_dict: data.frame(code, title, aliases) used to recognise folder names
EXT_STOP <- c("and", "the", "for", "versus", "vs", "de", "del", "la", "las", "el", "los", "en", "para", "con", "por", "y", "una", "uno", "sus")
ext_tokens <- function(x) { t <- strsplit(trimws(ext_norm(x)), " +")[[1]]; t[(nchar(t) > 2 | t %in% c("i", "ii", "iv", "v", "vi")) & !t %in% EXT_STOP] }
ext_match_course <- function(folder, dict) {
  nf <- ext_norm(folder); tf <- ext_tokens(folder)
  cand_codes <- toupper(gsub(" ", "", regmatches(nf, gregexpr("[a-z]{1,3} ?[0-9]{3,5}[a-z]?", nf))[[1]]))   # clave in the folder name
  hit <- cand_codes[cand_codes %in% dict$code]; if (length(hit)) return(hit[1])
  best <- ""; bs <- 0
  for (i in seq_len(nrow(dict))) {
    cand <- c(dict$title[i], strsplit(dict$aliases[i] %||% "", ";")[[1]])
    for (cd in cand[nzchar(cand)]) {
      tc <- ext_tokens(cd)
      if (!length(tc) || !length(tf)) next
      s <- length(intersect(tf, tc)) / length(union(tf, tc)); if (trimws(ext_norm(cd)) == trimws(nf)) s <- 1
      if (s > bs) { bs <- s; best <- dict$code[i] }
    }
  }
  if (bs >= 0.5) best else ""
}

# File names whose bytes are not valid UTF-8 (old zips, CDs, Windows-1252/850 names): readable copy for matching and
# display; the original name is kept to open the file.
ext_safe_name <- function(x) { x <- as.character(x); bad <- !is.na(x) & !validUTF8(x)
  if (any(bad)) { y <- iconv(x[bad], "CP850", "UTF-8", sub = "?"); y[is.na(y)] <- iconv(x[bad][is.na(y)], "latin1", "UTF-8", sub = "?"); x[bad] <- y }
  x }
ext_one_int <- function(v) { v <- suppressWarnings(as.integer(unlist(v))); if (length(v) >= 1 && !is.na(v[1]) && v[1] > 0) v[1] else NA_integer_ }
ext_scan <- function(settings, dict) {
  ign <- trimws(strsplit(settings$ignore %||% "", "[;,]")[[1]]); ign <- ign[nzchar(ign)]
  files <- list(); units <- list(); fid <- 0; skipped <- list()
  fmts <- unlist(settings$formats %||% ext_formats_default()); max_b <- (suppressWarnings(as.numeric(settings$max_mb)) %||% 0) * 1e6
  terms <- settings$terms
  if (nzchar(settings$root %||% "") && path_ok(settings$root)) for (t in names(terms)) if (!nzchar(terms[[t]] %||% "")) {
    hit <- list.dirs(settings$root, recursive = FALSE); hit <- hit[vapply(basename(hit), ext_term_dir_match, TRUE, t = t)]
    if (length(hit)) terms[[t]] <- hit[1]
  }
  for (t in names(terms)) {
    p <- terms[[t]]; if (!nzchar(p %||% "") || !path_ok(p)) next
    for (cdir in sort(list.dirs(p, recursive = FALSE))) {
      cname <- ext_safe_name(basename(cdir)); if (any(vapply(ign, function(g) grepl(g, cname, ignore.case = TRUE, fixed = FALSE), TRUE))) next
      code <- ext_match_course(cname, dict)
      ff <- list.files(cdir, recursive = TRUE, full.names = TRUE, all.files = FALSE); fs <- ext_safe_name(ff)
      k <- !grepl("(^|/)(~\\$|\\.)", fs) & !grepl("desktop[.]ini$|thumbs[.]db$", fs, ignore.case = TRUE); ff <- ff[k]; fs <- fs[k]
      k <- !vapply(fs, function(x) any(vapply(ign, function(g) grepl(g, x, ignore.case = TRUE), TRUE)), TRUE); ff <- ff[k]; fs <- fs[k]
      o <- order(tolower(fs)); ff <- ff[o]; fs <- fs[o]
      grp <- vapply(tolower(tools::file_ext(fs)), ext_format_of, "")                                 # formats not ticked are skipped
      for (g in unique(grp[!grp %in% fmts])) skipped[[g]] <- (skipped[[g]] %||% 0) + sum(grp == g)
      ff <- ff[grp %in% fmts]; fs <- fs[grp %in% fmts]
      if (isTRUE(max_b > 0) && length(ff)) { big <- file.size(ff) > max_b; big[is.na(big)] <- FALSE
        if (any(big)) skipped[["too large"]] <- (skipped[["too large"]] %||% 0) + sum(big); ff <- ff[!big]; fs <- fs[!big] }
      for (fi_k in seq_along(ff)) { f <- ff[fi_k]; f_safe <- fs[fi_k]
        fid <- fid + 1; ext <- tolower(tools::file_ext(f_safe)); fi <- suppressWarnings(file.info(f))
        if (fid %% 250 == 0) cat("[TEC extract] scan: ", fid, " files examined (", t, " / ", cname, ")\n", sep = "")
        n <- NA_integer_; plan <- list(); kind <- ext_kind(ext)
        examined <- tryCatch({
        kind <- tryCatch(ext_kind_of(f, ext), error = function(e) ext_kind(ext)); if (length(kind) != 1 || is.na(kind)) kind <- ext_kind(ext)
        if (kind == "pdf") { n <- ext_one_int(tryCatch(pdftools::pdf_info(f)$pages, error = function(e) NA_integer_))
          if (is.na(n)) { fx <- tryCatch(ext_pdf_fix(f), error = function(e) NULL); if (!is.null(fx)) n <- ext_one_int(tryCatch(pdftools::pdf_info(fx)$pages, error = function(e) NA_integer_)) }
          step <- settings$pages_per_unit
          if (!is.na(n) && n > 0) for (a in seq(1, n, by = step)) { b <- min(n, a + step - 1)
            plan[[length(plan) + 1]] <- list(a = a, b = b, est = (b - a + 1) * EXT_COST[["page"]]) }
          else plan[[1]] <- list(a = 1, b = 1e5, est = 5) }
        else if (kind == "pptx") { n <- length(grep("^ppt/slides/slide[0-9]+[.]xml$", zip_list(f))); step <- settings$slides_per_unit
          for (a in seq(1, max(n, 1), by = step)) plan[[length(plan) + 1]] <- list(a = a, b = min(max(n, 1), a + step - 1), est = (min(max(n, 1), a + step - 1) - a + 1) * EXT_COST[["slide"]]) }
        else if (kind == "docx") plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["file"]])
        else if (kind %in% c("xlsx", "xls")) plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["sheet"]] * 3)
        else if (kind == "image") plan[[1]] <- list(a = 1, b = 1, est = EXT_COST[["image"]])
        else if (kind %in% c("ole", "rtf", "odf", "iwork", "zip", "binary")) plan[[1]] <- list(a = 1, b = 1, est = 5)
        else plan[[1]] <- list(a = 1, b = 1, est = 0.2)
        TRUE }, error = function(e) { cat("[TEC extract] scan: could not examine ", f_safe, " (", conditionMessage(e), "): it will be read as one block\n", sep = ""); FALSE })
        if (!isTRUE(examined) || !length(plan)) { n <- NA_integer_; plan <- list(list(a = 1, b = if (identical(kind, "pdf") || identical(kind, "pptx")) 1e5 else 1, est = 5)) }
        if (length(fi$size) != 1 || is.na(fi$size)) fi$size <- 0
        files[[fid]] <- data.frame(file_id = sprintf("F%05d", fid), term = t, course_folder = cname, code = code, path = f,
                                   rel = substring(f_safe, nchar(ext_safe_name(cdir)) + 2), ext = ext, kind = kind, size = fi$size,
                                   mtime = format(fi$mtime, "%Y-%m-%d %H:%M"), n = n, stringsAsFactors = FALSE)
        for (k in seq_along(plan)) units[[length(units) + 1]] <- data.frame(unit_id = sprintf("F%05d_%03d", fid, k), file_id = sprintf("F%05d", fid),
          seq = k, a = plan[[k]]$a, b = plan[[k]]$b, est = round(plan[[k]]$est, 2), status = "pending", secs = NA_real_,
          finished = "", error = "", stringsAsFactors = FALSE)
      }
    }
  }
  list(files = if (length(files)) do.call(rbind, files) else NULL, units = if (length(units)) do.call(rbind, units) else NULL, terms = terms,
       skipped = unlist(skipped))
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
# Windows can lock a file for a moment while the other process reads it ("Permission denied"): every replace and
# every read of the index is retried instead of failing.
ext_replace <- function(tf, f) {
  for (k in 1:40) { if (isTRUE(suppressWarnings(file.rename(tf, f)))) return(invisible(TRUE)); Sys.sleep(0.05 * k) }
  ok <- isTRUE(suppressWarnings(file.copy(tf, f, overwrite = TRUE))); unlink(tf); if (!ok) warning("could not update ", basename(f)); invisible(ok)
}
ext_retry <- function(expr_fn, tries = 20) { for (k in seq_len(tries)) { r <- tryCatch(list(ok = TRUE, v = expr_fn()), error = function(e) list(ok = FALSE, e = e)); if (r$ok) return(r$v); Sys.sleep(0.05 * k) }; stop(r$e) }
# Any text that goes to a file, the log or the status: valid UTF-8 (names and text in old encodings are converted)
ext_utf8 <- function(x) { x <- as.character(x); if (!length(x)) return(x); u <- !is.na(x) & Encoding(x) == "unknown" & validUTF8(x); Encoding(x)[u] <- "UTF-8"
  bad <- !is.na(x) & !validUTF8(x); if (any(bad)) x[bad] <- ext_safe_name(x[bad]); x }
ext_load <- function(dir) {
  if (!file.exists(file.path(dir, "units.csv"))) return(NULL)
  rd <- function(n) ext_retry(function() utils::read.csv(file.path(dir, n), stringsAsFactors = FALSE, colClasses = "character"))
  u <- rd("units.csv"); for (k in c("seq", "a", "b", "est", "secs")) u[[k]] <- suppressWarnings(as.numeric(u[[k]]))
  u$error[is.na(u$error)] <- ""; u$finished[is.na(u$finished)] <- ""
  fl <- rd("files.csv"); fl$size <- as.numeric(fl$size); fl$n <- suppressWarnings(as.numeric(fl$n))
  cm <- if (file.exists(file.path(dir, "course_map.csv"))) rd("course_map.csv") else NULL
  st <- ext_retry(function() jsonlite::read_json(file.path(dir, "settings.json"), simplifyVector = TRUE))
  list(files = fl, units = u, course_map = cm, settings = st)
}
ext_write_status <- function(dir, ...) {
  f <- file.path(dir, "status.json"); s <- if (file.exists(f)) tryCatch(ext_retry(function() jsonlite::read_json(f), 5), error = function(e) list()) else list()
  new <- lapply(list(...), function(v) if (is.character(v)) ext_utf8(v) else v)
  s <- utils::modifyList(s, new); s$heartbeat <- ext_now()
  tf <- paste0(f, ".", Sys.getpid(), ".tmp"); tryCatch({ jsonlite::write_json(s, tf, auto_unbox = TRUE, pretty = TRUE); ext_replace(tf, f) }, error = function(e) unlink(tf))
  invisible(s)
}
ext_read_status <- function(dir) { f <- file.path(dir, "status.json"); if (file.exists(f)) tryCatch(ext_retry(function() jsonlite::read_json(f), 5), error = function(e) list()) else list() }
ext_log <- function(dir, ...) { line <- ext_utf8(paste0(ext_now(), " ", paste0(..., collapse = ""), "\n"))
  for (k in 1:10) if (isTRUE(tryCatch({ cat(line, sep = "", file = file.path(dir, "log.txt"), append = TRUE); TRUE }, error = function(e) FALSE))) break else Sys.sleep(0.05 * k) }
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
  u <- ext_retry(function() utils::read.csv(f, stringsAsFactors = FALSE, colClasses = "character")); k <- u$unit_id %in% unit_ids & u$status == "pending"
  u$status[k] <- "failed"; u$error[k] <- msg; u$finished[k] <- ext_now()
  tf <- paste0(f, ".tmp"); utils::write.csv(u, tf, row.names = FALSE); ext_replace(tf, f); invisible(sum(k))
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
                  convert = "converting with LibreOffice first (can take a minute)", ole = "old Office file: LibreOffice if installed, otherwise its stored text",
                  rtf = "reading the RTF document", odf = "reading the OpenDocument file", iwork = "reading the Apple iWork file", zip = "reading every file inside the archive",
                  binary = "reading the text inside the file", text = "reading the whole text file", html = "reading the web page",
                  image = "reading image size and the text stored in it", gnative = "Google link: noting it",
                  "reading the file"))
  res <- tryCatch(switch(f$kind,
    pdf = proc_pdf_full(f$path, u$a, u$b, ctx, s, stop_fn),
    pptx = proc_pptx_full(f$path, u$a, u$b, ctx, s, stop_fn),
    docx = proc_docx_full(f$path, ctx, s),
    ext_read_any(f$path, ctx, s, kind = if (f$kind %in% c("convert", "other")) NULL else f$kind)),
    error = function(e) {
      if (identical(conditionMessage(e), "paused")) stop(e)
      if (u$a > 1) stop(e)
      ctx$step(paste0("the reader failed (", conditionMessage(e), "): reading the text stored in the file instead"))
      t <- ext_bin_strings_file(f$path, 5)
      if (!length(t)) stop(e)
      paste(c(paste0("[The ", toupper(f$ext), " reader failed (", conditionMessage(e), "); readable text found in the file follows]"), t), collapse = "\n")
    })
  res
}

# batch = TRUE: a few steps at a time inside the app (no separate process); quiet start/stop, files rebuilt per course
ext_run <- function(dir, max_units = Inf, batch = FALSE, max_secs = Inf) {
  run_t0 <- Sys.time()
  st <- ext_load(dir); if (is.null(st)) stop("No scan found. Scan the folders first.")
  pause_flag <- file.path(dir, "pause.flag"); if (!batch) unlink(pause_flag)
  stop_fn <- function() file.exists(pause_flag)
  ext_write_status(dir, state = "running", pid = Sys.getpid(), message = "", mode = if (batch) "in-app" else "background")
  if (!batch) { ext_write_status(dir, started = ext_now()); ext_log(dir, "run started (pid ", Sys.getpid(), ", R ", as.character(getRversion()), ")") }
  done_n <- 0
  inc <- vapply(seq_len(nrow(st$files)), function(i) included(st$course_map, st$files$term[i], st$files$course_folder[i]), TRUE)
  todo_files <- st$files$file_id[inc]
  ipf <- file.path(dir, "inprogress.txt")
  if (file.exists(ipf)) {
    uid <- trimws(readLines(ipf, warn = FALSE)[1]); unlink(ipf); cf <- file.path(dir, "crashes.csv")
    cr <- if (file.exists(cf)) tryCatch(utils::read.csv(cf, colClasses = "character"), error = function(e) data.frame(unit_id = character(0), n = character(0))) else data.frame(unit_id = character(0), n = character(0))
    n <- as.integer(cr$n[cr$unit_id == uid][1] %||% "0") + 1L; cr <- rbind(cr[cr$unit_id != uid, , drop = FALSE], data.frame(unit_id = uid, n = as.character(n)))
    utils::write.csv(cr, cf, row.names = FALSE); k <- which(st$units$unit_id == uid)
    if (length(k)) { fr <- st$files$rel[st$files$file_id == st$units$file_id[k[1]]][1]
      if (n >= 2) { st$units$status[k] <- "failed"; st$units$error[k] <- "this file stopped the extraction process twice: skipped"
        ext_log(dir, "SKIPPED ", fr, ": it stopped the extraction process twice")
        tf <- file.path(dir, "units.csv.tmp"); utils::write.csv(st$units, tf, row.names = FALSE); ext_replace(tf, file.path(dir, "units.csv")) }
      else ext_log(dir, "the previous run stopped while reading ", fr, ": trying it once more") }
  }
  repeat {
    if (stop_fn()) { ext_write_status(dir, state = "paused", current = ""); ext_log(dir, "paused by user"); ext_assemble(dir); return(invisible("paused")) }
    i <- which(st$units$status == "pending" & st$units$file_id %in% todo_files)[1]
    if (is.na(i) || done_n >= max_units || (done_n > 0 && as.numeric(difftime(Sys.time(), run_t0, units = "secs")) > max_secs)) break
    u <- st$units[i, ]; f <- st$files[st$files$file_id == u$file_id, ]
    ext_write_status(dir, current = paste0(f$rel, " [", f$kind, " ", u$a, "-", u$b, "]"), current_course = course_label(st$course_map, f$term, f$course_folder), current_term = f$term)
    n_done <- sum(st$units$status != "pending" & st$units$file_id %in% todo_files); n_all <- sum(st$units$file_id %in% todo_files)
    n_parts <- sum(st$units$file_id == u$file_id)
    ext_write_status(dir, step_started = ext_now(), step_file_size = f$size, current_unit = u$unit_id, current_file_id = f$file_id, current_sub = "", sub_started = ext_now())
    ext_log(dir, sprintf("START [%d/%d] %s / %s / %s | %s %s | part %s of %s (%s %s-%s)", n_done + 1, n_all, f$term, course_label(st$course_map, f$term, f$course_folder),
                         f$rel, toupper(f$kind), ext_size(suppressWarnings(as.numeric(f$size))), u$seq, n_parts,
                         switch(f$kind, pdf = "pages", pptx = "slides", xlsx = , xls = "sheets", "items"), u$a, u$b))
    t0 <- Sys.time(); writeLines(u$unit_id, file.path(dir, "inprogress.txt"))      # crash marker (removed when the step ends)
    if (identical(as.integer(u$seq), 1L) && !f$kind %in% c("gnative")) ext_fetch_file(dir, f)
    lim <- if (batch) 60 * (suppressWarnings(as.numeric(st$settings$part_timeout_min)) %||% 10) else Inf   # in the app: the step time limit applies here
    res <- tryCatch({ if (is.finite(lim)) setTimeLimit(elapsed = lim, transient = TRUE); r <- ext_process_unit(u, f, st, dir, stop_fn); setTimeLimit(elapsed = Inf); list(ok = TRUE, txt = r) },
                    error = function(e) { setTimeLimit(elapsed = Inf); m <- conditionMessage(e)
                      if (grepl("elapsed time limit", m)) m <- sprintf("took longer than the %s step limit: skipped", ext_fmt_secs(lim))
                      list(ok = FALSE, err = m) })
    secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (res$ok) ext_log(dir, sprintf("DONE  [%d/%d] in %.1f s, %s characters of text", n_done + 1, n_all, secs, format(nchar(paste(res$txt, collapse = "\n")), big.mark = ",")))
    if (!res$ok && identical(res$err, "paused")) next
    if (res$ok) {
      saved <- tryCatch({ cdir <- file.path(dir, "cache", u$file_id); dir.create(cdir, showWarnings = FALSE, recursive = TRUE)
        writeLines(ext_utf8(paste(res$txt, collapse = "\n")), file.path(cdir, sprintf("%03d.txt", u$seq)), useBytes = TRUE); TRUE },
        error = function(e) { res$ok <<- FALSE; res$err <<- paste("could not save the text:", conditionMessage(e)); FALSE })
    }
    if (res$ok) { st$units$status[i] <- "done"; st$units$error[i] <- "" }
    else { st$units$status[i] <- "failed"; st$units$error[i] <- substr(gsub("[\r\n]+", " ", ext_utf8(res$err)), 1, 300); ext_log(dir, "FAILED ", f$rel, ": ", res$err) }
    unlink(file.path(dir, "inprogress.txt"))
    st$units$secs[i] <- round(secs, 2); st$units$finished[i] <- ext_now(); done_n <- done_n + 1
    tf <- file.path(dir, "units.csv.tmp"); utils::write.csv(st$units, tf, row.names = FALSE); ext_replace(tf, file.path(dir, "units.csv"))
    # when a course is complete, rebuild its term file so the output is always readable
    same <- st$files$file_id[st$files$term == f$term & st$files$course_folder == f$course_folder]
    if (!any(st$units$status[st$units$file_id %in% same] == "pending")) { ext_assemble(dir, terms = f$term); ext_log(dir, "course complete: ", f$term, " / ", f$course_folder) }
  }
  left <- sum(st$units$status == "pending" & st$units$file_id %in% todo_files)
  if (!batch || left == 0) ext_assemble(dir)
  ext_write_status(dir, state = if (left == 0) "finished" else if (batch) "running" else "paused", current = if (batch && left > 0) (ext_read_status(dir)$current %||% "") else "", finished = ext_now())
  if (!batch || left == 0) ext_log(dir, if (left == 0) "run finished" else "run stopped")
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
    ord <- order(ifelse(grepl("^[A-Z]{1,3}[0-9]{3,5}", labs), 0, 1), labs); folders <- folders[ord]; labs <- labs[ord]
    path <- file.path(outdir, ext_term_file(t)); con <- file(paste0(path, ".tmp"), open = "w", encoding = "UTF-8")
    w <- function(...) writeLines(paste0(...), con)
    uu <- u[u$file_id %in% ft$file_id, ]; pct <- if (nrow(uu)) round(100 * sum(uu$est[uu$status == "done"]) / max(sum(uu$est), 1e-9)) else 0
    w(ext_rule("#")); w("# TEC IMT04 Ingenier\u00eda en Mecatr\u00f3nica - ", toupper(t), " - CONTENIDO DE LAS MATERIAS")
    w("# Extra\u00eddo de: ", st$settings$terms[[t]] %||% ""); w("# Generado: ", ext_now(), "   Avance: ", pct, "% del material del semestre")
    w("# M\u00e9todo: solo el texto y la estructura guardados en los archivos (sin OCR, sin IA, sin internet). El contenido visual se",
      " localiza y se marca [Visual content - ...]; las p\u00e1ginas escaneadas se se\u00f1alan.")
    w(ext_rule("#")); w(""); w("CONTENIDO")
    for (k in seq_along(folders)) { nf <- sum(ft$course_folder == folders[k]); w(sprintf("  %2d. %s  (%d archivos)", k, labs[k], nf)) }
    w("")
    for (k in seq_along(folders)) {
      fc <- ft[ft$course_folder == folders[k], , drop = FALSE]
      w(""); w(ext_rule("=")); w("MATERIA ", k, ": ", labs[k], "   [carpeta: ", folders[k], "]")
      w("Archivos: ", nrow(fc), "   P\u00e1ginas/diapositivas: ", sum(fc$n, na.rm = TRUE)); w(ext_rule("="))
      for (j in seq_len(nrow(fc))) {
        f <- fc[j, ]; fu <- u[u$file_id == f$file_id, , drop = FALSE]; fu <- fu[order(fu$seq), ]
        w(""); w(ext_rule("-")); w("ARCHIVO ", k, ".", j, ": ", f$rel)
        w("Tipo: ", toupper(f$ext), "   ", if (!is.na(f$n)) paste0(f$n, if (f$kind == "pptx") " diapositivas   " else " p\u00e1ginas   "), ext_size(f$size), "   modificado ", f$mtime)
        w(ext_rule("-"))
        for (r in seq_len(nrow(fu))) {
          cf <- file.path(dir, "cache", f$file_id, sprintf("%03d.txt", fu$seq[r]))
          if (fu$status[r] == "done" && file.exists(cf)) w(paste(readLines(cf, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
          else if (fu$status[r] == "failed") w("[Fall\u00f3 la extracci\u00f3n de la parte ", fu$a[r], "-", fu$b[r], ": ", fu$error[r], "]")
          else w("[A\u00fan no extra\u00eddo: parte ", fu$a[r], "-", fu$b[r], "]")
        }
      }
    }
    w(""); w(ext_rule("#")); w("# FIN DE ", toupper(t)); close(con)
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
  per <- per[order(match(per$term, EXT_TERMS), per$label), ]
  list(pct = round(100 * sum(u$est[dn]) / max(sum(u$est), 1e-9), 1), units = nrow(u), units_done = sum(dn), failed = sum(u$status == "failed"),
       files = sum(inc), files_done = sum(tapply(u$status %in% c("done", "failed"), u$file_id, all)),
       eta = remaining, elapsed = sum(u$secs, na.rm = TRUE), per = per, failed_units = u[u$status == "failed", c("unit_id", "folder", "file_id", "a", "b", "error")],
       files_df = fl, settings = st$settings)
}
ext_fmt_secs <- function(s) { s <- round(s); if (is.na(s)) return("-"); if (s < 60) paste0(s, " s") else if (s < 3600) sprintf("%d min %02d s", s %/% 60, s %% 60) else sprintf("%d h %02d min", s %/% 3600, (s %% 3600) %/% 60) }

# =====================================================================================================================
# FULL-TEXT READERS (TEC IMT app). Every format offered in Extraer material is read completely, offline and free
# (no OCR, no AI, no internet). Each file is first identified by its CONTENT (not only its extension), then read by the
# best reader, with fallbacks when a file is damaged or a helper program is missing:
#   PDF          poppler (pdftools) -> repaired copy (qpdf) -> text recovered directly from the PDF content streams
#   .docx/.docm  body, tables, content controls, text boxes, headers, footers, footnotes, endnotes, comments, charts
#   .pptx/.pptm/.ppsx  every shape, table, chart, SmartArt, connector, speaker notes, plus any other text on the slide
#   .xlsx/.xlsm  every sheet, every used cell, every formula, named ranges, charts (no row or column cap by default)
#   .xls         every sheet (readxl); fallback: text read from the binary file
#   .doc/.ppt/.pps  LibreOffice when installed; otherwise the text stored in the binary file is read directly
#   .rtf         RTF reader (pure R): text, tables, Unicode, accents
#   .odt/.odp/.ods  OpenDocument reader (pure R): headings, paragraphs, lists, tables, slides, sheets, notes
#   .pages/.key  Apple iWork: XML (2009 format), compressed archive text (2013+ format, decoded in R) and the preview PDF
#   .txt/.md/data/code  whole file, encoding detected (UTF-8, UTF-16, Windows-1252)
#   .html/.htm   title, description, visible text, image alt text
#   Images       format, size and every text stored in the file (PNG text chunks, EXIF, XMP, IPTC, JPEG comments);
#                the picture itself has no readable text without OCR
#   Archives (.zip) every file inside is read with the same readers
#   Any other file: read as text if it is text; otherwise its readable text runs are extracted
# =====================================================================================================================

ext_read_head <- function(f, n = 8192) { con <- file(f, "rb"); on.exit(close(con)); readBin(con, "raw", n) }
ext_read_all <- function(f) { n <- file.size(f); if (is.na(n) || n == 0) return(raw(0)); con <- file(f, "rb"); on.exit(close(con)); readBin(con, "raw", n) }
# What the file really is, from its first bytes
ext_sniff <- function(f) {
  h <- tryCatch(ext_read_head(f), error = function(e) raw(0)); if (!length(h)) return("empty")
  if (length(grepRaw("%PDF-", h, fixed = TRUE))) return("pdf")
  if (length(h) >= 4 && identical(h[1:4], as.raw(c(0x50, 0x4b, 0x03, 0x04)))) return("zip")
  if (length(h) >= 8 && identical(h[1:8], as.raw(c(0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1)))) return("ole")
  if (length(grepRaw("{\\rtf", h[1:min(16, length(h))], fixed = TRUE))) return("rtf")
  if (length(h) >= 2 && (identical(h[1:2], as.raw(c(0xff, 0xfe))) || identical(h[1:2], as.raw(c(0xfe, 0xff))))) return("text")
  if (length(h) >= 3 && identical(h[1:3], as.raw(c(0xff, 0xd8, 0xff)))) return("image")
  if (length(h) >= 8 && identical(h[1:8], as.raw(c(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a)))) return("image")
  if (length(h) >= 4 && (identical(h[1:4], charToRaw("GIF8")) || identical(h[1:4], as.raw(c(0x49, 0x49, 0x2a, 0x00))) || identical(h[1:4], as.raw(c(0x4d, 0x4d, 0x00, 0x2a))))) return("image")
  if (!any(h == as.raw(0))) {
    s <- rawToChar(h[seq_len(min(length(h), 2048))][h[seq_len(min(length(h), 2048))] != as.raw(0)]); Encoding(s) <- "bytes"
    if (grepl("<html|<!doctype html|<body|<head>", s, ignore.case = TRUE, useBytes = TRUE)) return("html")
    return("text")
  }
  "binary"
}
# kind of OOXML / OpenDocument / iWork / plain zip
ext_zip_kind <- function(f) {
  m <- zip_list(f)
  if ("word/document.xml" %in% m) return("docx")
  if ("ppt/presentation.xml" %in% m) return("pptx")
  if ("xl/workbook.xml" %in% m) return("xlsx")
  if ("content.xml" %in% m) return("odf")
  if (any(m %in% c("index.xml", "index.apxl")) || any(grepl("^Index/.*[.]iwa$|^QuickLook/|^preview[.]pdf$", m))) return("iwork")
  if (length(m)) "zip" else "binary"
}
# kind used by the extraction: extension first, corrected by the content when they disagree
ext_kind_of <- function(f, ext) {
  ext <- tolower(ext); by_ext <- ext_kind(ext)
  if (by_ext == "gnative") return("gnative")
  sn <- ext_sniff(f)
  if (sn == "empty") return("empty")
  if (sn == "pdf") return("pdf")
  if (sn == "zip") return(ext_zip_kind(f))
  if (sn == "ole") return(if (ext == "xls") "xls" else "ole")
  if (sn == "rtf") return("rtf")
  if (sn == "image") return("image")
  if (sn == "html") return("html")
  if (sn == "text") return(if (ext %in% c("svg")) "image" else if (by_ext == "html") "html" else "text")
  if (by_ext == "image") return("image")
  "binary"
}

# ---- text helpers --------------------------------------------------------------------------------------------------
ext_decode_bytes <- function(b) {
  if (!length(b)) return("")
  if (length(b) >= 2 && identical(b[1:2], as.raw(c(0xff, 0xfe)))) return(iconv(list(b[-(1:2)]), "UTF-16LE", "UTF-8", sub = " ")[[1]] %||% "")
  if (length(b) >= 2 && identical(b[1:2], as.raw(c(0xfe, 0xff)))) return(iconv(list(b[-(1:2)]), "UTF-16BE", "UTF-8", sub = " ")[[1]] %||% "")
  if (length(b) >= 3 && identical(b[1:3], as.raw(c(0xef, 0xbb, 0xbf)))) b <- b[-(1:3)]
  b <- b[b != as.raw(0)]; s <- rawToChar(b)
  if (validUTF8(s)) { Encoding(s) <- "UTF-8"; return(s) }
  iconv(s, "CP1252", "UTF-8", sub = " ")
}
proc_text_full <- function(f) ext_clean(ext_decode_bytes(ext_read_all(f)))
# Readable text runs inside any binary file (8-bit Windows-1252 and UTF-16LE), in file order
ext_bin_strings <- function(b, min_len = 5, max_lines = 200000) {
  if (!length(b)) return(character(0))
  v <- as.integer(b); isl <- (v >= 65L & v <= 90L) | (v >= 97L & v <= 122L); csl <- c(0L, cumsum(isl))
  ok8 <- (v >= 32L & v <= 126L) | v %in% c(9L, 10L, 13L) | (v >= 192L & v <= 255L)
  pick <- function(ok, step, off) {                       # runs of acceptable characters, pre-filtered on the raw bytes
    r <- rle(ok); ends <- cumsum(r$lengths); starts <- ends - r$lengths + 1
    k <- which(r$values & r$lengths >= min_len); if (!length(k)) return(NULL)
    s0 <- off + step * (starts[k] - 1) + 1; e0 <- off + step * ends[k] - (step - 1)
    nlet <- csl[e0 + 1] - csl[s0]; keep <- nlet >= 0.55 * r$lengths[k] & nlet >= 4
    if (!any(keep)) return(NULL); list(s = s0[keep], e = e0[keep] + (step - 1)) }
  res <- list()
  p8 <- pick(ok8, 1L, 0L)
  if (!is.null(p8)) res[[1]] <- data.frame(pos = p8$s, txt = vapply(seq_along(p8$s), function(j) iconv(rawToChar(b[p8$s[j]:p8$e[j]]), "CP1252", "UTF-8", sub = " "), ""), stringsAsFactors = FALSE)
  for (off in 0:1) { n <- (length(v) - off) %/% 2; if (n < min_len) next
    lo <- v[off + 2 * seq_len(n) - 1]; hi <- v[off + 2 * seq_len(n)]
    ok <- hi == 0L & ((lo >= 32L & lo <= 126L) | lo %in% c(9L, 10L, 13L) | lo >= 192L)
    p16 <- pick(ok, 2L, off)
    if (!is.null(p16)) res[[length(res) + 1]] <- data.frame(pos = p16$s, txt = vapply(seq_along(p16$s), function(j) iconv(list(b[p16$s[j]:p16$e[j]]), "UTF-16LE", "UTF-8", sub = " ")[[1]] %||% "", ""), stringsAsFactors = FALSE) }
  if (!length(res)) return(character(0))
  d <- do.call(rbind, res); d <- d[order(d$pos), , drop = FALSE]
  t <- trimws(gsub("[\r\n\t]+", " ", d$txt))
  keep <- ext_looks_like_text(t, min_len)
  t <- t[keep]; t <- t[!duplicated(t) | nchar(t) > 40]
  head(t, max_lines)
}
OLE_NOISE <- "^(Root Entry|WordDocument|SummaryInformation|DocumentSummaryInformation|CompObj|ObjectPool|1Table|0Table|Data|PowerPoint Document|Current User|Pictures|Workbook|Book|Normal|Default Paragraph Font|Table Normal|No List|Times New Roman|Arial|Calibri|Cambria|Symbol|Courier New|Wingdings|Microsoft Office Word|Microsoft Word.*|Microsoft PowerPoint.*|Microsoft Excel.*|MSWordDoc|Word[.]Document[.][0-9]+|PowerPoint[.]Show[.][0-9]+|Office Theme|_PID_.*|Title|Subject|Author|Keywords|Comments|Template|Last Saved By|Revision Number|Total Editing Time|Last Printed|Create Time/Date|Last Saved Time/Date|Number of Pages|Number of Words|Number of Characters|Thumbnail|Name of Creating Application|Security)$"
# Old binary Office files (.doc .ppt .pps .xls) without LibreOffice: read the text they store
proc_ole_strings <- function(f) {
  t <- ext_bin_strings_file(f, min_len = 4); t <- t[!grepl(OLE_NOISE, t)]
  if (!length(t)) stop("no readable text stored in this binary file")
  paste(c("[Text read directly from the binary Office file (install LibreOffice for page layout and tables)]", t), collapse = "\n")
}

# ---- PDF: repair, then recover text from the content streams when the reader still fails --------------------------------
ext_pdf_ok <- function(f) isTRUE(tryCatch({ n <- pdftools::pdf_info(f)$pages; is.numeric(n) && n > 0 }, error = function(e) FALSE))
ext_pdf_fix <- function(f, workdir = tempdir()) {
  b <- tryCatch(ext_read_head(f, 4096), error = function(e) raw(0)); off <- grepRaw("%PDF-", b, fixed = TRUE)
  src <- f
  if (length(off) && off[1] > 1) {                                  # junk before the PDF header: cut it
    all <- ext_read_all(f); src <- file.path(workdir, paste0("trim_", basename(tempfile()), ".pdf")); writeBin(all[off[1]:length(all)], src)
    if (ext_pdf_ok(src)) return(src)
  } else if (ext_pdf_ok(f)) return(f)
  out <- file.path(workdir, paste0("repaired_", basename(tempfile()), ".pdf"))
  if (requireNamespace("qpdf", quietly = TRUE)) { r <- tryCatch(suppressWarnings(qpdf::pdf_compress(src, output = out, linearize = FALSE)), error = function(e) NULL)
    if (!is.null(r) && file.exists(out) && ext_pdf_ok(out)) return(out) }
  q <- Sys.which("qpdf"); if (nzchar(q)) { suppressWarnings(try(system2(q, c(shQuote(src), shQuote(out)), stdout = FALSE, stderr = FALSE), silent = TRUE))
    if (file.exists(out) && ext_pdf_ok(out)) return(out) }
  NULL
}
ext_pdf_unescape <- function(s) {
  s <- gsub("\\\\([0-7]{1,3})", "\\\\u{\\1}", s)          # placeholder for octal, decoded below
  m <- gregexpr("\\\\u\\{[0-7]{1,3}\\}", s)[[1]]
  if (m[1] > 0) { codes <- regmatches(s, list(m))[[1]]; repl <- vapply(codes, function(cd) { n <- strtoi(gsub("[^0-7]", "", cd), 8L); if (n >= 32) iconv(rawToChar(as.raw(n)), "CP1252", "UTF-8", sub = " ") else " " }, "")
    regmatches(s, list(m)) <- list(repl) }
  s <- gsub("\\\\n|\\\\r", "\n", s); s <- gsub("\\\\t", " ", s); s <- gsub("\\\\([()\\\\])", "\\1", s); gsub("\\\\\n", "", s)
}
# The PDF reader used for every PDF part: fixes the file once (cached per file), falls back to stream recovery
proc_pdf_full <- function(f, a, b, ctx, settings, stop_fn = function() FALSE) {
  cache <- file.path(ctx$index_dir %||% tempdir(), "tmp"); dir.create(cache, showWarnings = FALSE, recursive = TRUE)
  memo <- file.path(cache, paste0(ctx$file_id %||% basename(tempfile()), "_pdfpath.txt"))
  good <- if (file.exists(memo)) readLines(memo, warn = FALSE)[1] else NA_character_
  if (is.na(good) || !(identical(good, "NONE") || file.exists(good))) {
    if (!is.null(ctx$step)) ctx$step("checking the PDF (repairing it if needed)")
    fx <- ext_pdf_fix(f, cache); good <- if (is.null(fx)) "NONE" else fx; writeLines(good, memo)
  }
  if (identical(good, "NONE")) {
    if (a > 1) return("")
    if (!is.null(ctx$step)) ctx$step("the PDF reader cannot open this file: recovering the text from its content streams")
    t <- ext_pdf_raw_text(f)
    if (!nzchar(t)) { sn <- ext_sniff(f)
      if (sn %in% c("text", "html")) return(paste0("[This file has a .pdf name but is ", if (sn == "html") "a web page" else "plain text", "]\n", if (sn == "html") proc_html_full(f) else proc_text_full(f)))
      return("[Damaged PDF: the file is incomplete or corrupted and its text streams could not be decoded. Download or copy it again from the original source.]") }
    return(paste0("[Damaged PDF: text recovered directly from its content streams]\n", t))
  }
  note <- if (!identical(normalizePath(good, mustWork = FALSE), normalizePath(f, mustWork = FALSE)) && a == 1) "[The PDF was damaged or had extra bytes; it was repaired before reading]\n" else ""
  res <- proc_pdf(good, a, b, ctx, settings, stop_fn)
  # all pages empty although the file has text operators: recover them
  if (a == 1 && !nzchar(gsub("\\[Page [0-9]+\\]|\\(no text on this page\\)|\\[Visual content[^]]*\\]|\\[Document properties\\][^\n]*|\\s", "", res))) {
    rt <- ext_pdf_raw_text(good); if (nzchar(rt)) res <- paste0(res, "\n\n[Text recovered from the PDF content streams]\n", rt)
  }
  paste0(note, res)
}

# ---- Word: everything in the package that holds text --------------------------------------------------------------
docx_all_paras <- function(x) { p <- xfind(x, "//*[local-name()='p']"); t <- vapply(p, docx_para, ""); t[nzchar(trimws(t))] }
proc_docx_full <- function(f, ctx, settings) {
  main <- tryCatch(proc_docx(f, ctx, settings), error = function(e) "")
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  out <- main; have <- unique(trimws(strsplit(main, "\n")[[1]]))
  doc <- zip_xml(f, "word/document.xml", tmp)
  if (!is.null(doc)) {                                   # anything the structured pass missed: content controls, nested items
    allp <- docx_all_paras(doc); clean <- function(s) trimws(sub("^(#+ |\\s*- )", "", s))
    miss <- allp[!clean(allp) %in% vapply(have, clean, "") & !vapply(allp, function(p) any(grepl(trimws(p), main, fixed = TRUE)), TRUE)]
    if (length(miss)) out <- paste(c(out, "[More text in the document (content controls, text boxes, nested tables)]", miss), collapse = "\n")
  }
  m <- zip_list(f); add <- function(label, members) for (mm in members) { x <- zip_xml(f, mm, tmp); if (is.null(x)) next
    t <- docx_all_paras(x); if (length(t)) out <<- paste(c(out, paste0("[", label, ": ", basename(mm), "]"), unique(t)), collapse = "\n") }
  add("Header", grep("^word/header[0-9]*[.]xml$", m, value = TRUE)); add("Footer", grep("^word/footer[0-9]*[.]xml$", m, value = TRUE))
  add("Endnotes", intersect("word/endnotes.xml", m)); add("Comments", intersect("word/comments.xml", m))
  if (!nzchar(trimws(out))) {                             # badly formed package: every w:t in every XML part
    t <- unlist(lapply(grep("^word/.*[.]xml$", m, value = TRUE), function(mm) { x <- zip_xml(f, mm, tmp); if (is.null(x)) character(0) else xml2::xml_text(xfind(x, "//*[local-name()='t']")) }))
    out <- paste(t[nzchar(trimws(t))], collapse = " ")
  }
  out
}
# ---- PowerPoint: the structured reader plus any text it did not place ------------------------------------------------
proc_pptx_full <- function(f, a, b, ctx, settings, stop_fn = function() FALSE) {
  main <- tryCatch(proc_pptx(f, a, b, ctx, settings, stop_fn), error = function(e) if (identical(conditionMessage(e), "paused")) stop(e) else "")
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  slides <- pptx_slides(f, tmp); extra <- character(0)
  for (i in seq(a, min(b, length(slides)))) {
    x <- zip_xml(f, slides[i], tmp); if (is.null(x)) next
    t <- unique(trimws(xml2::xml_text(xfind(x, "//*[local-name()='t']")))); t <- t[nzchar(t)]
    miss <- t[!vapply(t, function(s) grepl(s, main, fixed = TRUE), TRUE)]
    if (length(miss)) extra <- c(extra, paste0("[Slide ", i, ": more text (grouped shapes, placeholders, WordArt)] ", paste(miss, collapse = " | ")))
  }
  if (!nzchar(main) && !length(extra)) stop("no text could be read from this presentation")
  paste(c(main, extra), collapse = "\n")
}
# ---- OpenDocument (.odt .odp .ods) ----------------------------------------------------------------------------------
proc_odf <- function(f, ctx, settings) {
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  x <- zip_xml(f, "content.xml", tmp); if (is.null(x)) stop("not a valid OpenDocument file")
  out <- character(0)
  meta <- zip_xml(f, "meta.xml", tmp)
  if (!is.null(meta)) { tl <- xml2::xml_text(xfind(meta, "//*[local-name()='title' or local-name()='subject' or local-name()='description']")); tl <- tl[nzchar(trimws(tl))]
    if (length(tl)) out <- c(out, paste0("[Document properties] ", paste(tl, collapse = " | "))) }
  ptxt <- function(n) trimws(gsub("[ \t]+", " ", paste(xml2::xml_text(n), collapse = " ")))
  cell_rows <- function(tb, max_rows = settings$max_rows %||% 1e6) {
    rows <- xfind(tb, ".//*[local-name()='table-row']"); res <- list()
    for (r in head(rows, max_rows)) { cs <- xfind(r, "./*[local-name()='table-cell' or local-name()='covered-table-cell']")
      v <- unlist(lapply(cs, function(c0) { rep_n <- suppressWarnings(as.integer(xml2::xml_attr(c0, "number-columns-repeated"))); t <- ptxt(xfind(c0, ".//*[local-name()='p']"))
        if (is.na(rep_n)) t else if (nzchar(t)) rep(t, min(rep_n, 50)) else "" }))
      while (length(v) && !nzchar(v[length(v)])) v <- v[-length(v)]
      if (length(v)) res[[length(res) + 1]] <- v }
    res }
  body <- xfind(x, "//*[local-name()='body']/*")
  for (bd in body) {
    nm <- xml2::xml_name(bd)
    if (nm == "spreadsheet") {
      for (tb in xfind(bd, "./*[local-name()='table']")) { rows <- cell_rows(tb); out <- c(out, paste0("[Sheet: ", xml2::xml_attr(tb, "name"), "]"), if (length(rows)) pipe_table(rows) else "(empty)") }
    } else if (nm == "presentation") {
      pages <- xfind(bd, "./*[local-name()='page']")
      for (k in seq_along(pages)) { pg <- pages[[k]]
        t <- vapply(xfind(pg, ".//*[(local-name()='p' or local-name()='h') and not(ancestor::*[local-name()='notes'])]"), ptxt, ""); t <- t[nzchar(t)]
        nt <- vapply(xfind(pg, ".//*[local-name()='notes']//*[local-name()='p']"), ptxt, ""); nt <- nt[nzchar(nt)]
        out <- c(out, paste0("[Slide ", k, "]"), if (length(t)) t else "(no text on this slide)", if (length(nt)) c("[Speaker notes]", nt)) }
    } else {
      nodes <- xfind(bd, ".//*[((local-name()='h' or local-name()='p') and not(ancestor::*[local-name()='table-cell'])) or local-name()='table']")
      for (n in nodes) { k <- xml2::xml_name(n)
        if (k == "table") { rows <- cell_rows(n); if (length(rows)) out <- c(out, "[Table]", pipe_table(rows)) }
        else { t <- ptxt(n); if (nzchar(t)) out <- c(out, if (k == "h") paste("#", t) else t) } }
    }
  }
  st <- zip_xml(f, "styles.xml", tmp)                     # headers and footers live in styles.xml
  if (!is.null(st)) { hf <- vapply(xfind(st, "//*[local-name()='header' or local-name()='footer']//*[local-name()='p']"), ptxt, ""); hf <- unique(hf[nzchar(hf)])
    if (length(hf)) out <- c(out, "[Headers and footers]", hf) }
  if (!length(out)) stop("no text in this OpenDocument file")
  paste(out, collapse = "\n")
}
# ---- RTF (pure R) ---------------------------------------------------------------------------------------------------
proc_rtf <- function(f) {
  s <- rawToChar(ext_read_all(f)[ext_read_all(f) != as.raw(0)]); Encoding(s) <- "bytes"
  tok <- regmatches(s, gregexpr("\\\\[a-zA-Z]+-?[0-9]* ?|\\\\'[0-9a-fA-F]{2}|\\\\[^a-zA-Z]|[{}]|[^\\\\{}\r\n]+|[\r\n]+", s, useBytes = TRUE))[[1]]
  skip_dest <- c("fonttbl", "colortbl", "stylesheet", "info", "pict", "object", "listtable", "listoverridetable", "rsidtbl", "generator",
                 "themedata", "colorschememapping", "latentstyles", "datastore", "xmlnstbl", "mmathPr", "fldinst", "filetbl", "revtbl", "pgdsctbl", "bkmkstart", "bkmkend", "objdata", "blipuid")
  out <- character(length(tok)); n_out <- 0; stack <- logical(0); skip <- FALSE; uc <- 1L; drop_next <- 0L; star <- FALSE; first <- FALSE
  put <- function(x) { if (skip) return(); if (drop_next > 0) { drop_next <<- drop_next - 1L; return() }; n_out <<- n_out + 1; out[n_out] <<- x }
  for (t in tok) {
    if (t == "{") { stack <- c(stack, skip); first <- TRUE; star <- FALSE; next }
    if (t == "}") { skip <- if (length(stack)) stack[length(stack)] else FALSE; stack <- stack[-length(stack)]; first <- FALSE; next }
    if (startsWith(t, "\\")) {
      if (t == "\\*") { star <- TRUE; next }
      if (startsWith(t, "\\'")) { ch <- iconv(rawToChar(as.raw(strtoi(substr(t, 3, 4), 16L))), "CP1252", "UTF-8", sub = " "); put(ch); first <- FALSE; next }
      w <- sub("^\\\\([a-zA-Z]+)(-?[0-9]*) ?$", "\\1", t); num <- suppressWarnings(as.integer(sub("^\\\\[a-zA-Z]+(-?[0-9]*) ?$", "\\1", t)))
      if ((first && (star || w %in% skip_dest))) { skip <- TRUE; first <- FALSE; next }
      first <- FALSE
      if (w %in% c("par", "line", "sect", "page")) put("\n") else if (w == "tab") put("\t") else if (w == "cell") put(" | ") else if (w == "row") put("\n")
      else if (w == "uc" && !is.na(num)) uc <- num
      else if (w == "u" && !is.na(num)) { cp <- if (num < 0) num + 65536L else num; put(intToUtf8(cp)); drop_next <- uc }
      else if (t %in% c("\\~")) put(" ") else if (t %in% c("\\{", "\\}", "\\\\")) put(substr(t, 2, 2)) else if (t == "\\-") NULL
      next
    }
    first <- FALSE
    if (grepl("^[\r\n]+$", t)) next
    if (drop_next > 0) { k <- min(drop_next, nchar(t)); t <- substr(t, k + 1, nchar(t)); drop_next <- drop_next - k; if (!nzchar(t)) next }
    put(t)
  }
  res <- paste(out[seq_len(n_out)], collapse = ""); res <- iconv(res, "UTF-8", "UTF-8", sub = " ")
  res <- ext_clean(gsub("\n[ \t]+", "\n", res)); if (!nzchar(res)) stop("no text in this RTF file"); res
}
# ---- Apple iWork (.pages .key): XML, compressed IWA archives (snappy, decoded here) and the preview PDF ------------------
ext_snappy <- function(b) {
  v <- as.integer(b); i <- 1L; n <- 0; shift <- 0
  repeat { c0 <- v[i]; i <- i + 1L; n <- n + bitwAnd(c0, 127L) * 2^shift; shift <- shift + 7; if (c0 < 128L) break }
  out <- raw(n); o <- 0L; L <- length(v)
  while (i <= L && o < n) {
    tag <- v[i]; i <- i + 1L; typ <- bitwAnd(tag, 3L)
    if (typ == 0L) { len <- bitwShiftR(tag, 2L)
      if (len >= 60L) { nb <- len - 59L; len <- sum(v[i:(i + nb - 1L)] * 256^(0:(nb - 1L))); i <- i + nb }
      len <- len + 1L; out[(o + 1L):(o + len)] <- b[i:(i + len - 1L)]; i <- i + len; o <- o + len }
    else { if (typ == 1L) { len <- bitwAnd(bitwShiftR(tag, 2L), 7L) + 4L; off <- bitwShiftL(bitwShiftR(tag, 5L), 8L) + v[i]; i <- i + 1L }
      else if (typ == 2L) { len <- bitwShiftR(tag, 2L) + 1L; off <- v[i] + 256L * v[i + 1L]; i <- i + 2L }
      else { len <- bitwShiftR(tag, 2L) + 1L; off <- sum(v[i:(i + 3L)] * 256^(0:3)); i <- i + 4L }
      for (k in seq_len(len)) { out[o + 1L] <- out[o + 1L - off]; o <- o + 1L } }
  }
  out
}
ext_iwa_text <- function(b) {                              # IWA: chunks of [0x00][3-byte length][snappy data]
  i <- 1L; parts <- list()
  while (i + 3L <= length(b)) { if (b[i] != as.raw(0)) break
    len <- as.integer(b[i + 1L]) + 256L * as.integer(b[i + 2L]) + 65536L * as.integer(b[i + 3L]); seg <- b[(i + 4L):min(length(b), i + 3L + len)]
    parts[[length(parts) + 1]] <- tryCatch(ext_snappy(seg), error = function(e) raw(0)); i <- i + 4L + len }
  d <- do.call(c, parts); if (!length(d)) return(character(0))
  s <- rawToChar(d[d != as.raw(0)]); Encoding(s) <- "UTF-8"; s <- iconv(s, "UTF-8", "UTF-8", sub = "\001")
  runs <- strsplit(s, "[\001-\010\016-\037\177]+")[[1]]; runs <- trimws(runs)
  runs[nchar(runs) >= 4 & grepl("[[:alpha:]]{3}", runs) & !grepl("^[A-Za-z0-9_.]+$", runs) | (nchar(runs) >= 12 & grepl(" ", runs))]
}
proc_iwork <- function(f, ctx, settings) {
  tmp <- tempfile(); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  m <- zip_list(f); out <- character(0)
  for (xm in intersect(c("index.xml", "index.apxl"), m)) { x <- zip_xml(f, xm, tmp)
    if (!is.null(x)) { t <- xml2::xml_text(xfind(x, "//*[local-name()='p' or local-name()='li' or local-name()='text-body']")); t <- unique(trimws(t[nzchar(trimws(t))])); out <- c(out, t) } }
  if (!length(out)) for (iw in grep("[.]iwa$", m, value = TRUE)) { utils::unzip(f, files = iw, exdir = tmp); out <- c(out, ext_iwa_text(ext_read_all(file.path(tmp, iw)))) }
  out <- unique(out)
  pv <- grep("^(QuickLook/Preview|preview)[.]pdf$", m, value = TRUE)
  if (length(pv)) { utils::unzip(f, files = pv[1], exdir = tmp); p <- file.path(tmp, pv[1]); pt <- tryCatch(paste(ext_clean(pdftools::pdf_text(p)), collapse = "\n\n"), error = function(e) "")
    if (nzchar(pt)) out <- c(out, "[Preview PDF stored inside the file]", pt) }
  if (!length(out)) stop("no readable text in this iWork file")
  paste(c("[Apple iWork document]", out), collapse = "\n")
}
# ---- web pages ------------------------------------------------------------------------------------------------------------
proc_html_full <- function(f) {
  h <- tryCatch(xml2::read_html(f), error = function(e) NULL)
  if (is.null(h)) { s <- ext_decode_bytes(ext_read_all(f)); s <- gsub("(?s)<script.*?</script>|<style.*?</style>", " ", s, perl = TRUE); return(ext_clean(gsub("<[^>]+>", " ", s))) }
  ttl <- xml2::xml_text(xfind(h, "//title")); desc <- xml2::xml_attr(xfind(h, "//meta[@name='description']"), "content")
  alt <- xml2::xml_attr(xfind(h, "//img[@alt]"), "alt"); alt <- alt[nzchar(trimws(alt))]
  xml2::xml_remove(xfind(h, "//script|//style|//noscript"))
  for (br in xfind(h, "//br|//p|//div|//li|//tr|//h1|//h2|//h3|//h4|//h5|//h6")) xml2::xml_add_sibling(br, "span", "\n", .where = "after")
  bn <- xml2::xml_find_first(h, "//body"); body <- ext_clean(gsub("[ \t]+", " ", xml2::xml_text(if (inherits(bn, "xml_missing")) h else bn)))
  paste(c(if (length(ttl)) paste("[Title]", ttl[1]), if (length(desc) && nzchar(desc[1] %||% "")) paste("[Description]", desc[1]), body,
          if (length(alt)) c("[Image descriptions]", paste0("- ", unique(alt)))), collapse = "\n")
}
# ---- images: size and every text stored in the file (no OCR) ----------------------------------------------------------------
ext_image_text <- function(b) {
  out <- character(0)
  if (length(b) > 8 && identical(b[1:8], as.raw(c(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a)))) {         # PNG chunks
    i <- 9L; while (i + 8L <= length(b)) { len <- sum(as.integer(b[i:(i + 3L)]) * 256^(3:0)); typ <- rawToChar(b[(i + 4L):(i + 7L)])
      dat <- if (len > 0) b[(i + 8L):min(length(b), i + 7L + len)] else raw(0)
      if (typ %in% c("tEXt", "zTXt", "iTXt") && length(dat)) { z <- which(dat == as.raw(0))[1]; key <- rawToChar(dat[seq_len(z - 1L)]); val <- dat[-seq_len(z)]
        if (typ == "zTXt") val <- tryCatch(memDecompress(val[-1], "gzip"), error = function(e) raw(0))
        if (typ == "iTXt") { comp <- val[1]; nz <- which(val == as.raw(0)); val <- val[-seq_len(nz[min(3, length(nz))])]; if (comp == as.raw(1)) val <- tryCatch(memDecompress(val, "gzip"), error = function(e) raw(0)) }
        out <- c(out, paste0(key, ": ", ext_decode_bytes(val))) }
      if (typ == "IEND") break; i <- i + 12L + len }
  }
  if (length(b) > 3 && identical(b[1:3], as.raw(c(0xff, 0xd8, 0xff)))) {                                         # JPEG segments
    i <- 3L; while (i + 3L <= length(b) && b[i] == as.raw(0xff)) { mk <- as.integer(b[i + 1L]); if (mk %in% c(0xd9, 0xda)) break
      len <- as.integer(b[i + 2L]) * 256L + as.integer(b[i + 3L]); seg <- b[(i + 4L):min(length(b), i + 1L + len)]
      if (mk == 0xfe) out <- c(out, paste("Comment:", ext_decode_bytes(seg)))
      if (mk %in% c(0xe1, 0xed)) { t <- ext_bin_strings(seg, 4); t <- t[!grepl("^(Exif|MM|II|http://ns[.]adobe[.]com.*|Photoshop 3[.]0|8BIM.*|xmp[.]did.*|uuid:.*|adobe:docid.*)$", t)]
        if (length(t)) out <- c(out, t) }
      i <- i + 2L + len }
  }
  s <- tryCatch(rawToChar(b[b != as.raw(0)]), error = function(e) ""); Encoding(s) <- "bytes"                 # XMP in any image
  x <- regmatches(s, regexpr("<x:xmpmeta[\\s\\S]*?</x:xmpmeta>", s, perl = TRUE, useBytes = TRUE)); if (length(x)) { Encoding(x) <- "UTF-8"; x <- iconv(x, "UTF-8", "UTF-8", sub = " ") }
  if (length(x)) { d <- tryCatch(xml2::read_xml(x), error = function(e) NULL)
    if (!is.null(d)) { t <- xml2::xml_text(xfind(d, "//*[local-name()='title' or local-name()='description' or local-name()='subject' or local-name()='rights' or local-name()='creator' or local-name()='Headline' or local-name()='Caption-Abstract']//*[local-name()='li']"))
      t <- unique(trimws(t[nzchar(trimws(t))])); if (length(t)) out <- c(out, paste("XMP:", t)) } }
  unique(out[nzchar(trimws(out))])
}
ext_image_dims <- function(b) {
  if (length(b) > 24 && identical(b[1:4], as.raw(c(0x89, 0x50, 0x4e, 0x47)))) return(c(sum(as.integer(b[17:20]) * 256^(3:0)), sum(as.integer(b[21:24]) * 256^(3:0))))
  if (length(b) > 10 && identical(b[1:3], charToRaw("GIF"))) return(c(as.integer(b[7]) + 256 * as.integer(b[8]), as.integer(b[9]) + 256 * as.integer(b[10])))
  if (length(b) > 4 && identical(b[1:3], as.raw(c(0xff, 0xd8, 0xff)))) { i <- 3L
    while (i + 8L <= length(b) && b[i] == as.raw(0xff)) { mk <- as.integer(b[i + 1L]); len <- as.integer(b[i + 2L]) * 256L + as.integer(b[i + 3L])
      if (mk %in% c(0xc0:0xc3, 0xc5:0xc7, 0xc9:0xcb, 0xcd:0xcf)) return(c(as.integer(b[i + 7L]) * 256 + as.integer(b[i + 8L]), as.integer(b[i + 5L]) * 256 + as.integer(b[i + 6L])))
      i <- i + 2L + len } }
  NULL
}
proc_image_full <- function(f, ctx, settings) {
  ext <- tolower(tools::file_ext(ext_safe_name(f)))
  if (ext == "svg") { x <- tryCatch(xml2::read_xml(f), error = function(e) NULL)
    t <- if (is.null(x)) character(0) else xml2::xml_text(xfind(x, "//*[local-name()='text' or local-name()='title' or local-name()='desc' or local-name()='tspan']"))
    t <- unique(trimws(t[nzchar(trimws(t))])); return(paste(c(visual_note("image", paste("SVG drawing,", ext_size(file.size(f)))), if (length(t)) c("[Text in the drawing]", t)), collapse = "\n")) }
  b <- ext_read_all(f); d <- ext_image_dims(b)
  what <- paste0(toupper(ext), " image", if (!is.null(d)) paste0(", ", d[1], " x ", d[2], " px"), ", ", ext_size(length(b)))
  t <- ext_image_text(b); base <- trimws(gsub("[_-]+", " ", tools::file_path_sans_ext(basename(ext_safe_name(f)))))
  paste(c(visual_note("image", what), paste0("[File name: ", base, "]"), if (length(t)) c("[Text stored in the image file]", t) else "[No text stored in the image file; the picture itself needs OCR to be read]"), collapse = "\n")
}
# ---- archives: every member read with the same readers ------------------------------------------------------------------
proc_zip <- function(f, ctx, settings, depth = 0) {
  tmp <- tempfile("zip_"); dir.create(tmp); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  ok <- tryCatch({ suppressWarnings(utils::unzip(f, exdir = tmp, junkpaths = FALSE)); TRUE }, error = function(e) FALSE)
  ff <- list.files(tmp, recursive = TRUE, full.names = TRUE, all.files = TRUE); fs <- ext_safe_name(ff)
  keep <- !grepl("(^|/)(__MACOSX|[.]DS_Store)", fs, useBytes = TRUE); ff <- ff[keep]; fs <- fs[keep]
  if (!length(ff)) { m <- ext_safe_name(tryCatch(zip_list(f), error = function(e) character(0)))
    return(paste(c(paste0("[Archive: its files could not be unpacked", if (!ok) " (damaged or password-protected)" else "", "]"), if (length(m)) paste0("- ", m)), collapse = "\n")) }
  out <- paste0("[Archive with ", length(ff), " files]")
  for (k in seq_along(ff)) { rel <- substring(fs[k], nchar(ext_safe_name(tmp)) + 2)
    t <- tryCatch(ext_read_any(ff[k], ctx, settings, depth + 1), error = function(e) paste0("[not read: ", conditionMessage(e), "]"))
    out <- c(out, paste0("--- inside the archive: ", rel, " ---"), ext_utf8(t)) }
  paste(out, collapse = "\n")
}
# ---- one entry point for a whole file of any kind ----------------------------------------------------------------------------
ext_libreoffice_text <- function(f, ctx, settings) {
  p <- ext_office_pdf(f, ctx, settings); if (is.null(p)) return(NULL)
  paste(vapply(seq_along(pdftools::pdf_text(p)), function(i) paste0("[Page ", i, "]\n", ext_clean(pdftools::pdf_text(p)[i])), ""), collapse = "\n\n")
}
ext_read_any <- function(f, ctx, settings, depth = 0, kind = NULL) {
  ext <- tolower(tools::file_ext(ext_safe_name(f))); kind <- kind %||% ext_kind_of(f, ext)
  ctx$file_id <- paste0(ctx$file_id %||% "x", "_", depth, "_", substr(gsub("[^A-Za-z0-9]", "", basename(ext_safe_name(f))), 1, 30))
  switch(kind,
    empty = "[Empty file]",
    pdf = proc_pdf_full(f, 1, 1e6, ctx, settings),
    docx = proc_docx_full(f, ctx, settings),
    pptx = proc_pptx_full(f, 1, 1e6, ctx, settings),
    xlsx = proc_xlsx(f, ctx, settings),
    xls = tryCatch(proc_xls(f, settings), error = function(e) proc_ole_full(f, ctx, settings)),
    odf = proc_odf(f, ctx, settings),
    rtf = tryCatch(proc_rtf(f), error = function(e) ext_libreoffice_text(f, ctx, settings) %||% stop(e)),
    iwork = proc_iwork(f, ctx, settings),
    ole = proc_ole_full(f, ctx, settings),
    text = proc_text_full(f),
    html = proc_html_full(f),
    image = proc_image_full(f, ctx, settings),
    gnative = proc_gnative(f, ext),
    zip = if (depth < 2) proc_zip(f, ctx, settings, depth) else "[Archive inside an archive: not opened further]",
    { if (ext %in% EXT_MEDIA) return(proc_media(f))
      t <- ext_bin_strings_file(f, 6); if (length(t)) paste(c(paste0("[", toupper(ext), " file: readable text found inside it]"), t), collapse = "\n") else paste0("[", toupper(ext), " file, ", ext_size(file.size(f)), ": no readable text inside]") })
}

# ---- Old binary Office files read natively (pure R, no LibreOffice): Compound File reader, Word 97-2003 piece table,
#      PowerPoint 97-2003 text records. LibreOffice is only a fallback for files these readers cannot decode.
cfb_u32 <- function(b, o) { x <- as.numeric(b[o:(o + 3L)]); x[1] + 256 * x[2] + 65536 * x[3] + 16777216 * x[4] }
cfb_u16 <- function(b, o) as.integer(b[o]) + 256L * as.integer(b[o + 1L])
cfb_read <- function(f) {
  b <- ext_read_all(f); if (length(b) < 512 || !identical(b[1:8], as.raw(c(0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1)))) stop("not a Compound File")
  ssz <- 2^cfb_u16(b, 31L); mss <- 2^cfb_u16(b, 33L); nfat <- cfb_u32(b, 45L); dir1 <- cfb_u32(b, 49L); cutoff <- cfb_u32(b, 57L)
  mfat1 <- cfb_u32(b, 61L); nmfat <- cfb_u32(b, 65L); difat1 <- cfb_u32(b, 69L); ndifat <- cfb_u32(b, 73L)
  sec <- function(n) { o <- (n + 1) * ssz + 1; if (o + ssz - 1 > length(b)) raw(0) else b[o:(o + ssz - 1)] }
  u32v <- function(r) { v <- readBin(r, "integer", n = length(r) %/% 4, size = 4, endian = "little"); v }
  fat_secs <- u32v(b[77:512]); fat_secs <- fat_secs[fat_secs >= 0]
  d <- difat1; k <- 0
  while (d >= 0 && d < 4294967290 && k < ndifat) { s <- u32v(sec(d)); fat_secs <- c(fat_secs, s[-length(s)][s[-length(s)] >= 0]); d <- s[length(s)]; if (d < 0) break; k <- k + 1 }
  fat <- unlist(lapply(head(fat_secs, nfat), function(n) u32v(sec(n))))
  chain <- function(start) { out <- integer(0); n <- start; seen <- 0
    while (n >= 0 && n < length(fat) && seen < length(fat)) { out <- c(out, n); n <- fat[n + 1]; seen <- seen + 1 }; out }
  big <- function(start, size) { r <- do.call(c, lapply(chain(start), sec)); r[seq_len(min(length(r), size))] }
  dirb <- big(dir1, 1e12); nent <- length(dirb) %/% 128
  ents <- lapply(seq_len(nent), function(i) { e <- dirb[((i - 1) * 128 + 1):(i * 128)]; nl <- cfb_u16(e, 65L)
    nm <- if (nl >= 2) iconv(list(e[1:(nl - 2)]), "UTF-16LE", "UTF-8")[[1]] %||% "" else ""
    list(name = nm, type = as.integer(e[67]), start = readBin(e[117:120], "integer", size = 4, endian = "little"), size = cfb_u32(e, 121L)) })
  root <- ents[[1]]; ministream <- if (root$start >= 0) big(root$start, root$size) else raw(0)
  minifat <- if (nmfat > 0 && mfat1 >= 0) u32v(do.call(c, lapply(chain(mfat1), sec))) else integer(0)
  get <- function(name) {
    e <- Filter(function(x) identical(x$name, name) && x$type == 2L, ents); if (!length(e)) return(NULL); e <- e[[1]]
    if (e$size < cutoff && length(minifat)) { out <- list(); n <- e$start; seen <- 0
      while (n >= 0 && n < length(minifat) && seen < length(minifat)) { o <- n * mss + 1; out[[length(out) + 1]] <- ministream[o:min(length(ministream), o + mss - 1)]; n <- minifat[n + 1]; seen <- seen + 1 }
      r <- do.call(c, out); r[seq_len(min(length(r), e$size))] }
    else big(e$start, e$size) }
  list(names = vapply(ents, `[[`, "", "name"), get = get)
}
# Word 97-2003: text of every piece (main text, footnotes, headers, comments, text boxes) in document order
proc_doc_native <- function(f) {
  cf <- cfb_read(f); wd <- cf$get("WordDocument"); if (is.null(wd)) stop("no WordDocument stream")
  if (cfb_u16(wd, 1L) != 0xA5EC) stop("not a Word 97-2003 document")
  flags <- cfb_u16(wd, 11L); if (bitwAnd(flags, 0x0100) > 0) stop("the document is password-protected (encrypted)")
  tbl <- cf$get(if (bitwAnd(flags, 0x0200) > 0) "1Table" else "0Table"); if (is.null(tbl)) stop("no table stream")
  csw <- cfb_u16(wd, 33L); cslw <- cfb_u16(wd, 33L + 2L + csw * 2L); base <- 32L + 2L + csw * 2L + 2L + cslw * 4L + 2L
  fcClx <- cfb_u32(wd, base + 33L * 8L + 1L); lcbClx <- cfb_u32(wd, base + 33L * 8L + 5L)
  clx <- tbl[(fcClx + 1):(fcClx + lcbClx)]; i <- 1L
  while (i <= length(clx) && clx[i] == as.raw(1)) i <- i + 3L + cfb_u16(clx, i + 1L)
  if (i > length(clx) || clx[i] != as.raw(2)) stop("piece table not found")
  lcb <- cfb_u32(clx, i + 1L); plc <- clx[(i + 5L):(i + 4L + lcb)]; n <- (lcb - 4) %/% 12
  cps <- vapply(0:n, function(k) cfb_u32(plc, 4L * k + 1L), 0); pcd0 <- 4L * (n + 1L)
  parts <- character(n)
  for (k in seq_len(n)) { fcv <- cfb_u32(plc, pcd0 + 8L * (k - 1L) + 3L); comp <- fcv >= 2^30 && bitwAnd(as.integer(fcv %/% 2^30), 1L) == 1L
    fc <- fcv %% 2^30; nch <- cps[k + 1] - cps[k]; if (nch <= 0) next
    if (comp) { o <- fc / 2; r <- wd[(o + 1):min(length(wd), o + nch)]; parts[k] <- iconv(rawToChar(r[r != as.raw(0)]), "CP1252", "UTF-8", sub = " ") }
    else { r <- wd[(fc + 1):min(length(wd), fc + 2 * nch)]; parts[k] <- iconv(list(r), "UTF-16LE", "UTF-8", sub = " ")[[1]] %||% "" } }
  t <- paste(parts, collapse = "")
  t <- gsub("\023[^\024\025]*\024", "", t); t <- gsub("\023[^\025]*\025", "", t); t <- gsub("[\024\025]", "", t)   # fields: keep the result only
  t <- gsub("\007", " | ", t); t <- gsub("[\r\013\014]", "\n", t); t <- gsub("[\001-\006\010\016-\037]", "", t)
  t <- ext_clean(t); if (!nzchar(t)) stop("no text in the document"); t
}
# PowerPoint 97-2003: every text record (TextCharsAtom, TextBytesAtom), slide by slide
proc_ppt_native <- function(f) {
  cf <- cfb_read(f); s <- cf$get("PowerPoint Document"); if (is.null(s)) stop("no PowerPoint Document stream")
  i <- 1L; L <- length(s); st_type <- integer(0); st_inst <- integer(0); st_end <- numeric(0)
  slide <- 0L; notes <- 0L; out <- list()
  add <- function(where, txt) { txt <- gsub("[\r\013]", "\n", txt); if (!nzchar(trimws(txt)) || trimws(txt) == "*") return()
    key <- where; out[[key]] <<- unique(c(out[[key]], txt)) }
  while (i + 7L <= L) {
    while (length(st_end) && i > st_end[length(st_end)]) { st_type <- st_type[-length(st_type)]; st_inst <- st_inst[-length(st_inst)]; st_end <- st_end[-length(st_end)] }
    verinst <- cfb_u16(s, i); typ <- cfb_u16(s, i + 2L); len <- cfb_u32(s, i + 4L); inst <- bitwShiftR(verinst, 4L)
    if (bitwAnd(verinst, 0x000F) == 0x000F) {                                   # container
      st_type <- c(st_type, typ); st_inst <- c(st_inst, inst); st_end <- c(st_end, i + 7L + len)
      if (typ == 0x03EE) { slide <- slide + 1L }                                  # SlideContainer
      if (typ == 0x03F0) { notes <- notes + 1L }                                  # NotesContainer
      i <- i + 8L; next }
    in_master <- any(st_type %in% c(0x03F8, 0x0FD9)) || any(st_type == 0x0FF0 & st_inst == 1L)
    if (!in_master && len > 0 && i + 7L + len <= L && typ %in% c(0x0FA0, 0x0FA8)) {
      r <- s[(i + 8L):(i + 7L + len)]
      txt <- if (typ == 0x0FA0) iconv(list(r), "UTF-16LE", "UTF-8", sub = " ")[[1]] %||% "" else iconv(rawToChar(r[r != as.raw(0)]), "CP1252", "UTF-8", sub = " ")
      where <- if (any(st_type == 0x0FF0 & st_inst == 2L) || any(st_type == 0x03F0)) "Speaker notes" else if (any(st_type == 0x03EE)) paste("Slide", slide) else if (any(st_type == 0x0FF0 & st_inst == 0L)) "Slide text (outline)" else "Other text"
      add(where, txt) }
    i <- i + 8L + len
  }
  if (!length(out)) stop("no text records in the presentation")
  keys <- names(out); ord <- c(grep("^Slide [0-9]+$", keys, value = TRUE)[order(as.integer(sub("Slide ", "", grep("^Slide [0-9]+$", keys, value = TRUE))))], intersect(c("Slide text (outline)", "Speaker notes", "Other text"), keys))
  shown <- character(0); res <- character(0)
  for (k in ord) { t <- setdiff(out[[k]], if (k == "Slide text (outline)") shown else character(0)); if (!length(t)) next
    res <- c(res, paste0("[", k, "]"), t); shown <- c(shown, t) }
  paste(res, collapse = "\n")
}
proc_ole_full <- function(f, ctx, settings) {
  cf <- tryCatch(cfb_read(f), error = function(e) NULL); nm <- if (is.null(cf)) character(0) else cf$names
  tries <- list()
  if ("WordDocument" %in% nm) tries$word <- function() proc_doc_native(f)
  if ("PowerPoint Document" %in% nm) tries$ppt <- function() proc_ppt_native(f)
  if (any(c("Workbook", "Book") %in% nm)) tries$xls <- function() proc_xls(f, settings)
  tries$libreoffice <- function() { t <- ext_libreoffice_text(f, ctx, settings); if (is.null(t)) stop("LibreOffice not installed") else t }
  tries$strings <- function() proc_ole_strings(f)
  errs <- character(0)
  for (k in names(tries)) { t <- tryCatch(tries[[k]](), error = function(e) { errs <<- c(errs, paste0(k, ": ", conditionMessage(e))); NULL })
    if (!is.null(t) && nzchar(trimws(t))) return(t) }
  stop(paste(errs, collapse = "; "))
}

# ---- Damaged PDFs (truncated downloads, broken page tree): read every object directly, decode the fonts' ToUnicode
#      character maps and the text operators of every content stream. Pure R.
ext_hex_raw <- function(h) { h <- gsub("[^0-9A-Fa-f]", "", h); if (nchar(h) %% 2) h <- paste0(h, "0"); if (!nzchar(h)) return(raw(0))
  as.raw(strtoi(substring(h, seq(1, nchar(h) - 1, 2), seq(2, nchar(h), 2)), 16L)) }
ext_u16be <- function(h) { r <- ext_hex_raw(h); if (!length(r)) return(""); if (length(r) %% 2) r <- c(as.raw(0), r); iconv(list(r), "UTF-16BE", "UTF-8", sub = "")[[1]] %||% "" }
ext_pdf_cmap <- function(txt) {
  nb <- 1L; cs <- regmatches(txt, regexpr("begincodespacerange[\\s\\S]*?endcodespacerange", txt, perl = TRUE))
  if (length(cs)) { h <- regmatches(cs, regexpr("<[0-9A-Fa-f]+>", cs)); if (length(h)) nb <- max(1L, (nchar(h) - 2L) %/% 2L) }
  map <- character(0)
  for (blk in regmatches(txt, gregexpr("beginbfchar[\\s\\S]*?endbfchar", txt, perl = TRUE))[[1]]) {
    p <- regmatches(blk, gregexpr("<([0-9A-Fa-f]+)>\\s*<([0-9A-Fa-f]*)>", blk, perl = TRUE))[[1]]
    for (x in p) { h <- regmatches(x, gregexpr("<[0-9A-Fa-f]*>", x))[[1]]; map[toupper(gsub("[<>]", "", h[1]))] <- ext_u16be(h[2]) } }
  for (blk in regmatches(txt, gregexpr("beginbfrange[\\s\\S]*?endbfrange", txt, perl = TRUE))[[1]]) {
    lines <- regmatches(blk, gregexpr("<[0-9A-Fa-f]+>\\s*<[0-9A-Fa-f]+>\\s*(<[0-9A-Fa-f]*>|\\[[^\\]]*\\])", blk, perl = TRUE))[[1]]
    for (x in lines) { h <- regmatches(x, gregexpr("<[0-9A-Fa-f]*>", x))[[1]]; lo <- strtoi(gsub("[<>]", "", h[1]), 16L); hi <- strtoi(gsub("[<>]", "", h[2]), 16L)
      w <- nchar(gsub("[<>]", "", h[1])); if (is.na(lo) || is.na(hi) || hi - lo > 5000) next
      if (grepl("\\[", x)) { dst <- h[-(1:2)]; for (k in seq_along(dst)) if (lo + k - 1 <= hi) map[sprintf(paste0("%0", w, "X"), lo + k - 1)] <- ext_u16be(dst[k]) }
      else { d0 <- gsub("[<>]", "", h[3]); base <- strtoi(substr(d0, nchar(d0) - 3, nchar(d0)), 16L); pre <- substr(d0, 1, nchar(d0) - 4)
        for (c0 in lo:hi) map[sprintf(paste0("%0", w, "X"), c0)] <- ext_u16be(paste0(pre, sprintf("%04X", base + c0 - lo))) } } }
  list(nb = nb, map = map)
}
ext_pdf_lit_bytes <- function(s) {                      # PDF literal string -> bytes
  r <- charToRaw(s); out <- raw(0); i <- 1L; n <- length(r)
  while (i <= n) { ch <- r[i]
    if (ch == as.raw(0x5c) && i < n) { nx <- rawToChar(r[i + 1L])
      if (grepl("[0-7]", nx)) { j <- i + 1L; dig <- ""; while (j <= n && nchar(dig) < 3 && grepl("[0-7]", rawToChar(r[j]))) { dig <- paste0(dig, rawToChar(r[j])); j <- j + 1L }
        out <- c(out, as.raw(strtoi(dig, 8L) %% 256)); i <- j; next }
      out <- c(out, switch(nx, n = as.raw(10), r = as.raw(13), t = as.raw(9), b = as.raw(8), f = as.raw(12), "\n" = raw(0), "\r" = raw(0), charToRaw(nx))); i <- i + 2L; next }
    out <- c(out, ch); i <- i + 1L }
  out
}
ext_pdf_decode <- function(bytes, cm) {
  if (!length(bytes)) return("")
  if (is.null(cm) || !length(cm$map)) { s <- rawToChar(bytes[bytes != as.raw(0)]); return(iconv(s, "CP1252", "UTF-8", sub = "")) }
  nb <- cm$nb; h <- toupper(paste(sprintf("%02x", as.integer(bytes)), collapse = "")); k <- nchar(h) %/% (2 * nb); if (!k) return("")
  codes <- substring(h, (seq_len(k) - 1) * 2 * nb + 1, seq_len(k) * 2 * nb); v <- cm$map[codes]
  miss <- is.na(v); if (any(miss)) v[miss] <- vapply(codes[miss], function(cd) { x <- strtoi(cd, 16L); if (!is.na(x) && x >= 32 && x < 127) intToUtf8(x) else "" }, "")
  paste(v, collapse = "")
}
ext_pdf_raw_text <- function(f) {
  b <- ext_read_all(f); L <- length(b)
  hdr <- grepRaw("[0-9]+[ \r\n]+[0-9]+[ \r\n]+obj", b, all = TRUE); if (!length(hdr)) return("")
  ends <- c(hdr[-1] - 1L, L)
  tochr <- function(r) { r <- r[r != as.raw(0)]; s <- rawToChar(r); Encoding(s) <- "bytes"; s }
  objs <- vector("list", length(hdr)); nums <- integer(length(hdr)); extra <- list()
  for (k in seq_along(hdr)) {
    seg <- b[hdr[k]:ends[k]]; sp <- grepRaw("stream", seg, fixed = TRUE)[1]
    head_txt <- tochr(if (!is.na(sp)) seg[seq_len(sp - 1L)] else seg[seq_len(min(length(seg), 20000L))])
    nums[k] <- as.integer(sub("^([0-9]+).*", "\\1", substr(head_txt, 1, 20)))
    data <- NULL
    if (!is.na(sp)) { i <- sp + 6L; while (i <= length(seg) && seg[i] %in% as.raw(c(0x0d, 0x0a))) i <- i + 1L
      e <- grepRaw("endstream", seg, fixed = TRUE); e <- if (length(e)) e[length(e)] - 1L else length(seg)
      body <- if (e >= i) seg[i:e] else raw(0)
      skip <- grepl("/Subtype\\s*/Image|/FontFile|/Length1|/Subtype\\s*/(Type1C|CIDFontType0C|OpenType)|/ICCBased|/Metadata|/XRef", head_txt, useBytes = TRUE) || grepl("/Type\\s*/(XObject|EmbeddedFile|Metadata|XRef|ObjStm)", head_txt, useBytes = TRUE)
      if (!skip) {
        if (grepl("FlateDecode", head_txt, fixed = TRUE)) data <- tryCatch(memDecompress(body, "gzip"), error = function(e1) NULL)
        else if (!grepl("/Filter", head_txt, fixed = TRUE)) data <- body
        if (!is.null(data) && !length(grepRaw("BT", data, fixed = TRUE)) && !length(grepRaw("begincmap", data, fixed = TRUE))) data <- NULL } }
    objs[[k]] <- list(dict = head_txt, data = data)
    # compressed object streams (PDF 1.5+): fonts, pages and resources are stored inside them
    if (!is.na(sp) && grepl("/Type\\s*/ObjStm", head_txt, useBytes = TRUE) && grepl("FlateDecode", head_txt, fixed = TRUE)) {
      i <- sp + 6L; while (i <= length(seg) && seg[i] %in% as.raw(c(0x0d, 0x0a))) i <- i + 1L
      e <- grepRaw("endstream", seg, fixed = TRUE); e <- if (length(e)) e[length(e)] - 1L else length(seg)
      os <- tryCatch(memDecompress(seg[i:e], "gzip"), error = function(e1) NULL)
      first <- suppressWarnings(as.integer(sub(".*?/First\\s+([0-9]+).*", "\\1", head_txt, perl = TRUE)))
      if (!is.null(os) && !is.na(first)) { ost <- tochr(os); hdrs <- as.integer(strsplit(trimws(substr(ost, 1, first)), "\\s+")[[1]])
        if (length(hdrs) >= 2) { on <- hdrs[c(TRUE, FALSE)]; oo <- hdrs[c(FALSE, TRUE)]
          for (q in seq_along(on)) { st0 <- first + oo[q] + 1; en0 <- if (q < length(oo)) first + oo[q + 1] else nchar(ost, type = "bytes")
            extra[[length(extra) + 1]] <- list(num = on[q], dict = substr(ost, st0, en0)) } } } }
  }
  for (x in extra) { objs[[length(objs) + 1]] <- list(dict = x$dict, data = NULL); nums <- c(nums, x$num) }
  names(objs) <- nums
  cmaps <- list(); fonts <- list(); fontname <- character(0)
  for (k in seq_along(objs)) { o <- objs[[k]]
    if (!is.null(o$data) && length(grepRaw("begincmap", o$data, fixed = TRUE))) cmaps[[as.character(nums[k])]] <- tryCatch(ext_pdf_cmap(tochr(o$data)), error = function(e) NULL)
    if (grepl("/Type\\s*/Font", o$dict, useBytes = TRUE)) { tu <- regmatches(o$dict, regexpr("/ToUnicode\\s+[0-9]+", o$dict, useBytes = TRUE))
      if (length(tu)) fonts[[as.character(nums[k])]] <- sub("/ToUnicode\\s+", "", tu) }
    fd <- regmatches(o$dict, gregexpr("/Font\\s*<<[^>]*>>", o$dict, useBytes = TRUE))[[1]]
    for (x in fd) { p <- regmatches(x, gregexpr("/[^\\s/<>]+\\s+[0-9]+\\s+[0-9]+\\s+R", x, useBytes = TRUE))[[1]]
      for (q in p) { nm <- sub("^/([^\\s]+)\\s.*$", "\\1", q, perl = TRUE); fontname[nm] <- sub("^/[^\\s]+\\s+([0-9]+).*$", "\\1", q, perl = TRUE) } } }
  for (k in seq_along(objs)) {                             # font resources stored in their own object: << /F1 12 0 R /F2 ... >>
    p <- regmatches(objs[[k]]$dict, gregexpr("/[^\\s/<>\\[\\]()]+\\s*[0-9]+\\s+[0-9]+\\s+R", objs[[k]]$dict, perl = TRUE, useBytes = TRUE))[[1]]
    for (q in p) { nm <- sub("^/([^\\s0-9][^\\s]*?)\\s*[0-9]+\\s+[0-9]+\\s+R$", "\\1", q, perl = TRUE); no <- sub("^.*?([0-9]+)\\s+[0-9]+\\s+R$", "\\1", q, perl = TRUE)
      if (!is.null(fonts[[no]]) && is.na(fontname[nm])) fontname[nm] <- no } }
  cmap_of <- function(nm) { fo <- fontname[nm]; if (is.na(fo)) return(NULL); cmo <- fonts[[fo]]; if (is.null(cmo)) return(NULL); cmaps[[cmo]] }
  out <- character(0)
  for (k in seq_along(objs)) { d <- objs[[k]]$data; if (is.null(d) || !length(grepRaw("BT", d, fixed = TRUE))) next
    s <- tochr(d); if (!grepl("T[Jj]", s, useBytes = TRUE)) next
    toks <- regmatches(s, gregexpr("/[^\\s/\\[\\]()<>]+\\s+[-0-9.]+\\s+Tf|\\[(?:[^\\]\\\\]|\\\\.)*\\]\\s*TJ|\\((?:[^()\\\\]|\\\\.)*\\)\\s*(?:Tj|'|\")|<[0-9A-Fa-f\\s]*>\\s*Tj|T\\*|Td|TD|ET", s, perl = TRUE, useBytes = TRUE))[[1]]
    cm <- NULL; line <- character(0)
    for (tk in toks) {
      if (grepl("Tf$", tk)) { cm <- cmap_of(sub("^/([^\\s]+)\\s.*$", "\\1", tk, perl = TRUE)); next }
      if (tk %in% c("T*", "Td", "TD", "ET")) { line <- c(line, "\n"); next }
      if (grepl("TJ$", tk)) { parts <- regmatches(tk, gregexpr("\\((?:[^()\\\\]|\\\\.)*\\)|<[0-9A-Fa-f\\s]*>|-?[0-9.]+", tk, perl = TRUE, useBytes = TRUE))[[1]]
        for (p in parts) { if (startsWith(p, "(")) line <- c(line, ext_pdf_decode(ext_pdf_lit_bytes(substr(p, 2, nchar(p) - 1)), cm))
          else if (startsWith(p, "<")) line <- c(line, ext_pdf_decode(ext_hex_raw(p), cm))
          else if (isTRUE(suppressWarnings(as.numeric(p)) < -180)) line <- c(line, " ") } }
      else if (startsWith(tk, "<")) line <- c(line, ext_pdf_decode(ext_hex_raw(sub(">\\s*Tj$", "", tk)), cm))
      else line <- c(line, ext_pdf_decode(ext_pdf_lit_bytes(sub("\\)\\s*(Tj|'|\")$", "", sub("^\\(", "", tk))), cm))
    }
    out <- c(out, paste(line, collapse = "")) }
  t <- paste(out, collapse = "\n"); Encoding(t) <- "UTF-8"; t <- iconv(t, "UTF-8", "UTF-8", sub = " ")
  t <- gsub("[\001-\010\013\014\016-\037]", "", t); t <- gsub("\n[ \t]*\n[ \t\n]*", "\n", t); t <- ext_clean(t)
  ext_text_quality_ok(t)
}
# Is recovered text real text? (enough words; letters dominate). Undecodable glyph codes fail this test.
ext_text_quality_ok <- function(t) {
  if (!nzchar(t)) return("")
  ns <- gsub("\\s", "", t); letters_n <- nchar(gsub("[^[:alpha:]]", "", ns)); words <- length(gregexpr("[[:alpha:]]{3,}", t)[[1]])
  if (letters_n < 20 || letters_n < 0.55 * nchar(ns) || words < 10) "" else t
}

# ---- large files and media -----------------------------------------------------------------------------------------------
EXT_MEDIA <- c("mp4", "mov", "avi", "wmv", "mkv", "m4v", "flv", "webm", "mpg", "mpeg", "3gp", "mp3", "wav", "m4a", "aac", "flac", "ogg", "wma", "aiff")
# readable text of any binary file, read in 16 MB pieces so a large file never fills the memory
ext_bin_strings_file <- function(f, min_len = 6, chunk = 16e6, max_lines = 200000) {
  n <- file.size(f); if (is.na(n) || n == 0) return(character(0))
  con <- file(f, "rb"); on.exit(close(con)); out <- character(0)
  repeat { b <- readBin(con, "raw", chunk); if (!length(b)) break; out <- c(out, ext_bin_strings(b, min_len)); if (length(out) >= max_lines) break }
  head(unique(out), max_lines)
}
proc_media <- function(f) {
  b <- tryCatch(ext_read_head(f, 262144), error = function(e) raw(0)); t <- ext_bin_strings(b, 6)
  t <- t[grepl(" ", t) & nchar(t) < 300]
  paste(c(paste0("[", toupper(tools::file_ext(ext_safe_name(f))), " video or audio file, ", ext_size(file.size(f)), ": recordings have no stored text; transcribing speech would need a speech-to-text service]"),
          if (length(t)) c("[Titles and tags stored in the file]", head(t, 50))), collapse = "\n")
}

# Does a run of characters look like human text? (words, vowels, few symbols) - filters the noise of binary data
ext_looks_like_text <- function(t, min_len = 5) {
  if (!length(t)) return(logical(0))
  V <- "aeiouAEIOU\u00e1\u00e9\u00ed\u00f3\u00fa\u00c1\u00c9\u00cd\u00d3\u00da"; LET <- "A-Za-z\u00e1\u00e9\u00ed\u00f3\u00fa\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00d1\u00fc\u00dc"
  n <- nchar(t); ns <- nchar(gsub(" ", "", t))
  letters_n <- nchar(gsub(paste0("[^", LET, "]"), "", t)); vowels <- nchar(gsub(paste0("[^", V, "]"), "", t))
  sym <- nchar(gsub(paste0("[", LET, "0-9 .,;:()%/=+'\"_-]"), "", t))
  words <- vapply(regmatches(t, gregexpr(paste0("[", LET, "]{3,}"), t)), length, 0L)
  longword <- grepl(paste0("[", LET, "]{4,}"), t)
  vr <- ifelse(letters_n > 0, vowels / letters_n, 0)
  mixed <- nchar(gsub("[^A-Z]", "", t)) > 0.5 * pmax(letters_n, 1) & letters_n > 6 & !grepl(" ", t)    # random capitals
  n >= min_len & letters_n >= 0.6 * pmax(ns, 1) & sym <= 0.1 * n & vr >= 0.2 & vr <= 0.7 & longword & !mixed &
    grepl("[a-z\\u00e1\\u00e9\\u00ed\\u00f3\\u00fa\\u00f1]{4,}", t) & (n >= 12 & words >= 2 | n >= 20 | (grepl(" ", t) & words >= 2))
}
