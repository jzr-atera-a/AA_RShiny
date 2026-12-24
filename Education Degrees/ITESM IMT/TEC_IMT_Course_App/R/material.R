# R/material.R - course material from a folder on any drive (another hard disk, USB, Google Drive for desktop...).
#
# Importar material (modules/importer.R) does three steps, all offline and free (no OCR, no API):
#   1. scan     every file under the chosen folder, recursively
#   2. assign   each file to a course: by its clave in the file or folder name (MR00021, MR 00021, mr-00021),
#               else by the course name (without accents) in the path; the assignment can be corrected in the table
#   3. extract  the text stored inside PDF, Word, PowerPoint, Excel, text and web files (R/extract_engine.R readers),
#               then write data/material/<course id>.json: files, pages, words, headings, an excerpt, which topics of
#               the official syllabus appear in the material, and the most frequent technical terms.
# The "Material del curso" pill of every course reads that file, so the tabs fill in as soon as the import ends.
# Extracted text is cached by file (path + size + date), so a second import only reads new or changed files.

MAT_DIR <- "data/material"
MAT_FORMATS <- list(pdf = c("pdf"), word = c("docx", "docm"), ppt = c("pptx", "pptm"), excel = c("xlsx", "xlsm"),
                    texto = c("txt", "md", "csv"), web = c("html", "htm"))
MAT_LABELS <- c(pdf = "PDF", word = "Word (.docx)", ppt = "PowerPoint (.pptx)", excel = "Excel (.xlsx)", texto = "Texto (.txt .md .csv)", web = "P\u00e1ginas web (.html)")
STOP_ES <- c("de", "la", "el", "en", "y", "a", "los", "las", "del", "se", "por", "un", "una", "con", "para", "es", "al", "lo", "como", "su", "que",
             "o", "sus", "mas", "pero", "este", "esta", "son", "entre", "cuando", "sobre", "the", "of", "and", "to", "in", "is", "for", "on", "with",
             "page", "pagina", "slide", "title", "visual", "content", "table", "figure", "file", "see", "original", "itself", "picture")

mat_norm <- function(x) {
  x <- iconv(as.character(x), "UTF-8", "ASCII//TRANSLIT", sub = ""); x <- tolower(x)
  gsub("[^a-z0-9]+", " ", x)
}
config_read <- function() { f <- "data/config.json"; if (file.exists(f)) tryCatch(jsonlite::read_json(f), error = function(e) list()) else list() }
MAT_LAST <- file.path(path.expand("~"), ".tec_imt_app", "ultima_carpeta.txt")
mat_last_dir <- function() {
  if (file.exists(MAT_LAST)) { d <- trimws(readLines(MAT_LAST, warn = FALSE)[1]); if (nzchar(d)) return(d) }
  config_read()$material_dir %||% ""
}
mat_remember <- function(d) { dir.create(dirname(MAT_LAST), showWarnings = FALSE, recursive = TRUE); writeLines(d, MAT_LAST) }

# patterns that identify each course in a path
mat_dict <- function() {
  lapply(PLAN$courses, function(c0) {
    m <- regmatches(c0$id, regexec("^([A-Z]+)([0-9]+)$", c0$id))[[1]]
    code_re <- paste0("(^|[^a-z0-9])", tolower(m[2]), "[ _.-]?", m[3], "([^0-9]|$)")
    nm <- trimws(mat_norm(c0$nombre)); en <- trimws(mat_norm(c0$en %||% ""))
    list(id = c0$id, code_re = code_re, name = nm, en = en, n = nchar(nm))
  })
}

mat_match <- function(rel, dict) {
  low <- tolower(rel); nrm <- paste0(" ", mat_norm(rel), " ")
  for (d in dict) if (grepl(d$code_re, low, perl = TRUE)) return(list(id = d$id, how = "clave"))
  hit <- NULL; best <- 0
  for (d in dict) for (nm in c(d$name, d$en)) if (nchar(nm) >= 6 && grepl(paste0(" ", nm, " "), nrm, fixed = TRUE) && nchar(nm) > best) { best <- nchar(nm); hit <- d$id }
  if (!is.null(hit)) return(list(id = hit, how = "nombre"))
  list(id = "", how = "sin asignar")
}

mat_scan <- function(root, formats = names(MAT_FORMATS)) {
  exts <- unlist(MAT_FORMATS[formats])
  files <- list.files(root, recursive = TRUE, full.names = TRUE, all.files = FALSE)
  files <- files[tolower(tools::file_ext(files)) %in% exts & !grepl("(^|/)~\\$", files)]
  if (!length(files)) return(data.frame(rel = character(0), path = character(0), ext = character(0), size = numeric(0), course = character(0), how = character(0), stringsAsFactors = FALSE))
  rel <- substring(normalizePath(files, winslash = "/", mustWork = FALSE), nchar(normalizePath(root, winslash = "/")) + 2)
  dict <- mat_dict(); m <- lapply(rel, mat_match, dict = dict)
  data.frame(rel = rel, path = files, ext = tolower(tools::file_ext(files)), size = file.size(files),
             course = vapply(m, function(x) x$id, ""), how = vapply(m, function(x) x$how, ""), stringsAsFactors = FALSE)
}

mat_extract_one <- function(path, ext) {
  s <- ext_settings_default(); s$visual_notes <- FALSE; s$max_rows <- 120
  ctx <- list(course = "", file = basename(path), file_id = substr(digest_key(path), 1, 12), index_dir = tempdir(),
              heartbeat = function(...) NULL, step = function(...) NULL)
  tryCatch(switch(ext,
    pdf = { n <- pdftools::pdf_info(path)$pages; list(text = proc_pdf(path, 1, n, ctx, s), units = n, unit = "p\u00e1ginas") },
    docx = , docm = list(text = proc_docx(path, ctx, s), units = NA, unit = ""),
    pptx = , pptm = { t <- proc_pptx(path, 1, 9999, ctx, s); list(text = t, units = length(gregexpr("\\[Slide [0-9]+", t)[[1]]), unit = "diapositivas") },
    xlsx = , xlsm = list(text = proc_xlsx(path, ctx, s), units = NA, unit = ""),
    html = , htm = list(text = proc_html(path), units = NA, unit = ""),
    list(text = proc_text(path), units = NA, unit = "")),
    error = function(e) list(text = paste0("[No se pudo leer: ", conditionMessage(e), "]"), units = NA, unit = "", error = conditionMessage(e)))
}
digest_key <- function(path) { i <- file.info(path); paste(sprintf("%08x", sum(utf8ToInt(path)) %% 2^31), round(as.numeric(i$size)), as.integer(as.numeric(i$mtime)), sep = "_") }

mat_headings <- function(txt) {
  l <- strsplit(txt, "\n", fixed = TRUE)[[1]]; l <- trimws(l)
  h <- c(sub("^#+\\s*", "", grep("^#{1,3} ", l, value = TRUE)), sub("^Title:\\s*", "", grep("^Title:", l, value = TRUE)),
         sub("^\\s*- ", "", grep("^\\s{0,4}- .{4,90}$", l[seq_len(min(length(l), 400))], value = TRUE)))
  h <- h[nchar(h) >= 4 & nchar(h) <= 110]; unique(h)[seq_len(min(40, length(unique(h))))]
}
mat_clean_excerpt <- function(txt, n = 1400) {
  t <- gsub("\\[Document properties\\][^\n]*", " ", txt); t <- gsub("\\[Bookmarks[^]]*\\]", " ", t)
  t <- gsub("\\[(Page|Slide) [0-9]+[^]]*\\]", " ", t); t <- gsub("\\[[^]]{0,80}\\]", " ", t); t <- gsub("\\s+", " ", t); t <- trimws(t)
  if (nchar(t) > n) paste0(substr(t, 1, n), "\u2026") else t
}

# write data/material/<id>.json for every course that has files; returns the ids written
mat_import <- function(root, df, progress = function(i, n, what) NULL) {
  dir.create(file.path(MAT_DIR, "_cache"), showWarnings = FALSE, recursive = TRUE)
  df <- df[nzchar(df$course), , drop = FALSE]; done <- character(0)
  texts <- vector("list", nrow(df))
  for (i in seq_len(nrow(df))) {
    progress(i, nrow(df), df$rel[i])
    key <- file.path(MAT_DIR, "_cache", paste0(gsub("[^A-Za-z0-9_]", "_", digest_key(df$path[i])), ".rds"))
    r <- if (file.exists(key)) tryCatch(readRDS(key), error = function(e) NULL) else NULL
    if (is.null(r)) { r <- mat_extract_one(df$path[i], df$ext[i]); try(saveRDS(r, key), silent = TRUE) }
    texts[[i]] <- r
  }
  for (cid in unique(df$course)) {
    ix <- which(df$course == cid); c0 <- course(cid); if (is.null(c0)) next
    files <- lapply(ix, function(i) { r <- texts[[i]]; t <- r$text %||% ""
      list(rel = df$rel[i], name = basename(df$rel[i]), ext = df$ext[i], size = df$size[i], how = df$how[i],
           units = r$units, unit = r$unit, words = length(strsplit(mat_clean_excerpt(t, 1e8), "\\s+")[[1]]),
           headings = as.list(mat_headings(t)), excerpt = mat_clean_excerpt(t), error = r$error) })
    alltxt <- mat_norm(paste(vapply(ix, function(i) texts[[i]]$text %||% "", ""), collapse = " "))
    topics <- lapply(c0$temario, function(tp) {
      keys <- strsplit(trimws(mat_norm(tp)), " ")[[1]]; keys <- keys[nchar(keys) >= 5 & !keys %in% STOP_ES]
      hits <- if (length(keys)) sum(vapply(keys, function(k) lengths(regmatches(alltxt, gregexpr(paste0("\\b", k), alltxt))), 0)) else 0
      list(topic = tp, hits = hits) })
    w <- strsplit(alltxt, " ")[[1]]; w <- w[nchar(w) >= 5 & !w %in% STOP_ES & !grepl("^[0-9]+$", w)]
    tb <- sort(table(w), decreasing = TRUE); tb <- head(tb, 18)
    out <- list(course = cid, updated = format(Sys.time(), "%Y-%m-%d %H:%M"), root = root, files = files, topics = topics,
                keywords = lapply(names(tb), function(k) list(term = k, n = as.integer(tb[[k]]))),
                words = sum(vapply(files, function(f) as.numeric(f$words), 0)))
    jsonlite::write_json(out, file.path(MAT_DIR, paste0(cid, ".json")), auto_unbox = TRUE, pretty = TRUE)
    done <- c(done, cid)
  }
  done
}

load_material <- function(dir = MAT_DIR) {
  out <- list()
  for (f in list.files(dir, pattern = "[.]json$", full.names = TRUE)) {
    m <- tryCatch(jsonlite::read_json(f, simplifyVector = FALSE), error = function(e) NULL)
    if (!is.null(m$course)) out[[m$course]] <- m
  }
  out
}

# ---- the "Material del curso" pill ----------------------------------------------------------------------------
material_ui <- function(c0, m) {
  if (is.null(m)) return(tagList(
    pbox("Material del curso", icon_name = "folder-open", status = "info",
      tags$p("Todav\u00eda no hay material importado para esta materia."),
      tags$ol(class = "take-list",
        tags$li("Abre ", go_link("importar", "Importar material"), " en el men\u00fa lateral."),
        tags$li("Elige la carpeta del disco donde guardas los apuntes, presentaciones y tareas (por ejemplo otro disco duro o una unidad USB)."),
        tags$li(HTML(paste0("Los archivos se asignan solos si su nombre o su carpeta contiene la clave (<code>", c0$clave, "</code>) o el nombre de la materia."))),
        tags$li("Pulsa \u00abExtraer y poblar pesta\u00f1as\u00bb: esta pesta\u00f1a mostrar\u00e1 los archivos, su texto, los temas del temario que cubren y los t\u00e9rminos m\u00e1s frecuentes.")))))
  files <- m$files; nf <- length(files)
  kinds <- table(vapply(files, function(f) f$ext, "")); pages <- sum(vapply(files, function(f) as.numeric(f$units %||% 0), 0), na.rm = TRUE)
  tagList(
    tags$div(class = "kpi-row", stat_tile(nf, "archivos"), stat_tile(fmt_int(m$words), "palabras de texto"), stat_tile(fmt_int(pages), "p\u00e1ginas y diapositivas"),
             stat_tile(sum(vapply(m$topics, function(t) t$hits > 0, TRUE)), paste("de", length(m$topics), "temas cubiertos"))),
    tags$div(class = "tip-box", icon("hdd"), " Importado el ", m$updated, " desde ", tags$code(m$root)),
    local({ ch <- material_charts(m); tags$div(class = "vis-grid", chart_box(paste0("mat_", c0$id), 1, ch[[1]]), chart_box(paste0("mat_", c0$id), 2, ch[[2]])) }),
    pbox("Archivos", icon_name = "file-alt", status = "primary", sub = paste(nf, "archivos \u00b7", paste(names(kinds), kinds, collapse = ", ")),
      lapply(files, function(f) tags$details(class = "mat-file",
        tags$summary(tags$span(class = "src-kind", toupper(f$ext)), tags$b(f$name), tags$span(class = "mat-meta",
          paste0(fmt_int(f$words), " palabras", if (!is.na(f$units %||% NA) && nzchar(f$unit %||% "")) paste0(" \u00b7 ", f$units, " ", f$unit), " \u00b7 asignado por ", f$how))),
        tags$div(class = "mat-path", icon("folder"), " ", f$rel),
        if (length(f$headings)) tags$div(tags$div(class = "sh", "T\u00edtulos y secciones"), tags$ul(class = "gold-list", lapply(head(unlist(f$headings), 15), tags$li))),
        tags$div(class = "sh", "Extracto"), tags$p(class = "mat-excerpt", f$excerpt %||% ""),
        if (!is.null(f$error)) tags$div(class = "warn-box", "No se pudo leer: ", f$error)))))
}

material_charts <- function(m) {
  tp <- m$topics; o <- order(-vapply(tp, function(t) t$hits, 0)); tp <- tp[o]
  kw <- m$keywords
  list(list(type = "bar", horizontal = TRUE, title = "Temas del temario que aparecen en el material", labels = lapply(tp, function(t) t$topic),
            values = lapply(tp, function(t) t$hits), colors = lapply(tp, function(t) if (t$hits > 0) "#2563EB" else "#C5CBD5"), suffix = " menciones"),
       list(type = "bar", horizontal = TRUE, title = "T\u00e9rminos m\u00e1s frecuentes", labels = lapply(kw, function(k) k$term), values = lapply(kw, function(k) k$n), colors = rep(list("#111827"), length(kw))))
}

register_material <- function(output, mat_rv) {
  for (id in names(PLAN$courses)) local({
    cid <- id
    output[[paste0("mat_", cid)]] <- renderUI({ mat_rv(); material_ui(course(cid), MATERIAL[[cid]]) })
    for (k in 1:2) local({ kk <- k
      output[[paste0("ich_mat_", cid, "_", kk)]] <- plotly::renderPlotly({ mat_rv(); m <- MATERIAL[[cid]]; req(m); build_chart(material_charts(m)[[kk]]) }) })
  })
}
