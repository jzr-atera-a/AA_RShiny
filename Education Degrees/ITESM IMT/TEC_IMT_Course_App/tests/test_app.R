# tests/test_app.R - run from the app folder: Rscript tests/test_app.R
# Checks the plan, every study tab, every diagram and chart, the extraction to text files, search and the server.
invisible(suppressWarnings(Sys.setlocale("LC_ALL", if (.Platform$OS.type == "windows") "" else "C.UTF-8")))   # accented folder names
suppressMessages(source("global.R"))
ok <- function(cond, msg) if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE)

# 1. the plan matches the official IMT04 table (hours and credits per semester)
pf <- plan_frame()
ok(nrow(pf) == 67, "67 course entries")
exp <- list(`0` = c(40, 0, 80, 30), `1` = c(22, 0, 50, 18.8), `2` = c(17, 3, 48, 18), `3` = c(18, 1, 48, 18), `4` = c(19, 2, 52, 19.5),
            `5` = c(16, 7, 52, 19.5), `6` = c(16, 5, 48, 18), `7` = c(17, 2, 48, 18), `8` = c(16, 9, 52, 19.5), `9` = c(17, 3, 48, 18))
for (s in names(exp)) { x <- pf[pf$sem == as.integer(s), ]; got <- c(sum(x$cl), sum(x$l), sum(x$u), sum(x$ca))
  ok(all(abs(got - exp[[s]]) < 1e-6), paste("totals of semester", s)) }
for (c0 in PLAN$courses) { ok(nzchar(c0$descripcion), paste("description of", c0$id)); ok(length(c0$temario) > 0, paste("syllabus of", c0$id))
  ok(all(c0$req_ids %in% names(PLAN$courses)), paste("prerequisites of", c0$id)) }

# 2. every course has study tabs; every visual renders
ok(all(names(PLAN$courses) %in% names(UNITS)), "every course has a units file")
nvis <- 0; ndg <- 0; nmat <- 0
for (cid in names(UNITS)) {
  u <- UNITS[[cid]]
  for (v in c(u$overview$visuals, unlist(lapply(u$tabs, function(t) t$visuals), recursive = FALSE))) {
    nvis <- nvis + 1
    if (v$type %in% MAT_TYPES) { ok(inherits(mat_visual_ui(v), "shiny.tag"), paste("material visual", v$type, "in", cid)); nmat <- nmat + 1 }
    else if (v$type %in% DIAGRAM_TYPES) { r <- diagram_render(v); ok(r$ok, paste("diagram", v$title, "in", cid)); ndg <- ndg + 1 }
    else if (v$type %in% PLOTLY_TYPES) ok(inherits(build_chart(v), "plotly"), paste("chart", v$title, "in", cid))
    else ok(inherits(html_block(v), "shiny.tag"), paste("block", v$title, "in", cid))
  }
  for (t in u$tabs) ok(inherits(unit_page_ui(course(cid), t), "shiny.tag"), paste("tab", t$uid))
  ok(inherits(course_page_ui(course(cid)), "shiny.tag"), paste("course page", cid))
}
for (id in names(PLAN$courses)) ok(grepl("^<svg", seriation_svg(focus = id, depth = 3)), paste("seriation", id))
ok(grepl("^<svg", seriation_svg(all = TRUE, W = 1500)), "full seriation map")

# 3. Extraer material (same engine as the JBS MBA app): semester folders found inside the main folder, courses matched by
#    clave and by name, real PDF/Word/PowerPoint/text files read, ONE text file per semester written to the output folder,
#    and nothing written into the course tabs
source("tests/make_fixture.R")
src <- make_fixture(file.path(tempdir(), "IMT_material")); out <- file.path(tempdir(), "IMT_extraido"); unlink(out, recursive = TRUE)
mat_before <- tools::md5sum(list.files("data/material", full.names = TRUE, recursive = TRUE))
units_before <- tools::md5sum(list.files("data/units", full.names = TRUE))
s <- ext_settings_default(APP_DIR); s$root <- src; s$output_dir <- out
plan <- ext_scan(s, admin_course_dict())
ok(identical(basename(plan$terms[["Semestre 1"]]), "Semestre 1") && identical(basename(plan$terms[["Semestre 3"]]), "Tercer semestre"), "semester folders detected in the main folder")
codes <- unique(plan$files[, c("course_folder", "code")])
ok(identical(codes$code[codes$course_folder == "MA00815 Matematicas I"], "MA00815"), "course matched by clave")
ok(identical(codes$code[codes$course_folder == "F\u00edsica I"], "F00811"), "course matched by name with accents")
ok(identical(codes$code[codes$course_folder == "Quimica"], "Q00811"), "course matched by name without accents")
ok(identical(codes$code[codes$course_folder == "Circuitos el\u00e9ctricos I"], "E00831"), "course matched in semester 3")
ok(identical(codes$code[codes$course_folder == "Varios"], ""), "unrelated folder left without a course")
ok(any(grepl("datos.xlsx", plan$files$rel)) && !length(plan$skipped), "every format ticked by default (Excel included), nothing skipped")
s_x <- s; s_x$formats <- setdiff(ext_formats_default(), "excel"); px <- ext_scan(s_x, admin_course_dict())
ok(!any(grepl("datos.xlsx", px$files$rel)) && isTRUE(px$skipped[["excel"]] == 1), "an unticked format is skipped")
cm <- unique(plan$files[, c("term", "course_folder", "code")]); cm$title <- admin_code_title(cm$code); cm$include <- "Yes"
idx <- file.path(out, "_index"); ext_save_plan(idx, plan, s, cm); ext_write_status(idx, state = "ready")
res <- ext_run(idx); ok(identical(res, "finished"), "extraction run finished")
f1 <- file.path(out, "TEC_IMT_Semestre_1_contenido.txt"); f3 <- file.path(out, "TEC_IMT_Semestre_3_contenido.txt")
ok(file.exists(f1) && file.exists(f3), "one text file per semester written to the chosen output folder")
t1 <- paste(readLines(f1, encoding = "UTF-8"), collapse = "\n"); t3 <- paste(readLines(f3, encoding = "UTF-8"), collapse = "\n")
ok(grepl("Limites y continuidad", t1) && grepl("Teorema del valor intermedio", t1), "PDF text extracted")
ok(grepl("Cinematica en una dimension", t1) && grepl("19.6", t1), "Word heading and table extracted")
ok(grepl("Estructura atomica", t1) && grepl("Numero atomico Z", t1), "PowerPoint title and bullets extracted")
ok(grepl("Enlace covalente", t1) && grepl("Ley de Ohm", t3), "text notes extracted")
ok(grepl("MATERIA [0-9]+: MA00815 Matem", t1) && grepl("MATERIA [0-9]+: F00811", t1) && grepl("CONTENIDO", t1), "file organised course by course")
ok(identical(units_before, tools::md5sum(list.files("data/units", full.names = TRUE))), "course tabs untouched by the extraction")
ok(identical(mat_before, tools::md5sum(list.files("data/material", full.names = TRUE, recursive = TRUE))), "material corpus untouched by the extraction")
pr <- ext_progress(idx); ok(pr$pct == 100 && pr$failed == 0, "progress 100%, no failures")

# 3b. every file format offered, including damaged and mislabelled files (marker word per file must reach the text file)
source("tests/make_formats_fixture.R")
fx <- make_formats_fixture(file.path(tempdir(), "IMT_formatos")); out2 <- file.path(tempdir(), "IMT_formatos_out"); unlink(out2, recursive = TRUE)
s2 <- ext_settings_default(APP_DIR); s2$root <- dirname(dirname(fx)); s2$output_dir <- out2
plan2 <- ext_scan(s2, admin_course_dict()); cm2 <- unique(plan2$files[, c("term", "course_folder", "code")]); cm2$title <- admin_code_title(cm2$code); cm2$include <- "S\u00ed"
idx2 <- file.path(out2, "_index"); ext_save_plan(idx2, plan2, s2, cm2); ok(identical(ext_run(idx2), "finished"), "every-format run finished")
ok(ext_progress(idx2)$failed == 0, "no file failed")
t5 <- paste(readLines(file.path(out2, "TEC_IMT_Semestre_5_contenido.txt"), encoding = "UTF-8"), collapse = "\n")
markers <- c("ZQPDFNORMAL", "pagina 3", "ZQPDFBROKEN", "ZQFAKEPDF", "ZQDOCX", "ZQPPTX", "Margen de fase", "ZQPPTXBOX", "ZQXLSXLAST", "SUM(A2:A10)",
             "ZQTXTEND", "ZQCP1252 se\u00f1al el\u00e9ctrica", "ZQUTF16", "ZQCSV", "ZQMATLAB", "ZQHTMLTITLE", "ZQALT", "ZQRTF Se\u00f1al", "\u03c3",
             "ZQODT", "ZQODTCELL", "ZQODP", "ZQODPNOTES", "ZQODS", "ZQKEY", "ZQPAGES Sintonizacion de controladores PID", "ZQPNGTEXT", "ZQJPGCOMMENT", "ZQSVG",
             "ZQZIPINSIDE", "copia.docx", "docs.google.com", "ZQBINARY")
for (m in markers) ok(grepl(m, t5, fixed = TRUE), paste("format marker", m))
# old binary Office files read natively, without LibreOffice
legacy <- file.path(fx, c("documento.doc", "presentacion.ppt", "hoja.xls"))
if (all(file.exists(legacy))) {
  so_keep <- ext_soffice; ext_soffice <- function(settings) ""
  ctx0 <- list(index_dir = tempdir(), file_id = "L", step = function(m) NULL)
  ok(grepl("ZQDOCX", ext_read_any(legacy[1], ctx0, s2)) && grepl("1/(s+1)", ext_read_any(legacy[1], ctx0, s2), fixed = TRUE), ".doc read natively")
  tp <- ext_read_any(legacy[2], ctx0, s2); ok(grepl("[Slide 2]", tp, fixed = TRUE) && grepl("ZQPPTXBOX", tp) && !grepl("Click to edit Master", tp), ".ppt read natively, slide by slide, no master text")
  ok(grepl("ZQXLSXLAST", ext_read_any(legacy[3], ctx0, s2)), ".xls read in full")
  ext_soffice <- so_keep
}
# damaged PDF without its fonts: plain message, never binary noise
bad <- tempfile(fileext = ".pdf"); writeBin(c(charToRaw("%PDF-1.7\n1 0 obj\n<</Length 5/Filter/FlateDecode>>\nstream\n"), as.raw(sample(0:255, 400, TRUE))), bad)
ok(grepl("^\\[Damaged PDF", proc_pdf_full(bad, 1, 1e5, list(index_dir = tempdir(), file_id = "BAD", step = function(m) NULL), s2)), "unreadable PDF reported plainly")

# 3c. Depuracion: state in words, checks, report, console copy
ds <- debug_state(idx2); ok(grepl("terminada", ds$headline) && length(ds$rows) == 9, "debug state of a finished run")
ok(identical(debug_state("")$level, "info"), "debug state with no extraction")
ck <- debug_checks(idx2); ok(length(ck) == 12 + length(DBG_PKGS) && all(nzchar(names(ck))), "debug checks table")
rp <- debug_report(idx2); ok(any(grepl("^== REGISTRO DE LA EXTRACCI", rp)) && any(grepl("run finished", rp)), "diagnostic report contains the extraction log")
cat("debug-capture-probe\n"); ok(any(grepl("debug-capture-probe", get_debug_log_lines())), "console copy captures stdout")
testServer(debug_server, { session$flushReact(); ok(TRUE, "debug module server starts") })

# 3d. Tu material: corpus built from the semester text files (1-5, 8, 9), privacy, career page
mf <- list.files("data/material", pattern = "^[A-Z].*[.]json$")
ok(length(mf) >= 35, "material files for the courses")
ok(all(paste0(sub("[.]json$", "", mf)) %in% names(PLAN$courses)), "material files match course ids")
for (f in mf) { cid <- sub("[.]json$", "", f); ok(any(vapply(UNITS[[cid]]$tabs, function(t) identical(t$id, "material"), TRUE)), paste("Tu material tab in", cid)) }
alltxt <- paste(unlist(lapply(list.files("data/material", full.names = TRUE, recursive = TRUE), readLines, warn = FALSE, encoding = "UTF-8")), collapse = "\n")
priv <- vapply(c("OTkxNzk2", "czMxNjAxMjI=", "QXlhbGE="), function(b) rawToChar(jsonlite::base64_dec(b)), "")   # identifiers that must never appear (encoded)
ok(!any(vapply(priv, function(k) grepl(k, alltxt, ignore.case = TRUE), TRUE)) && !grepl("@(itesm|gmail|hotmail|yahoo)", alltxt, ignore.case = TRUE), "no student id, co-author or e-mail in the material")
ok(inherits(material_ui("material"), "shiny.tag.list") && length(MAT_CHARTS) == 3, "career material page builds")
for (ch in MAT_CHARTS) ok(inherits(build_chart(ch), "plotly"), paste("material chart", ch$title))
ok(grepl("^<svg", hc_bars_svg(c("a", "b"), c(3, 1), pareto = TRUE)) && grepl("^<svg", hc_line_svg(c("x", "y", "z"), list(list(name = "s", values = c(1, 2, 3))))), "hub-style SVG charts")
ok(file.exists("www/js/tec_kg.js"), "knowledge-graph script")

# 3e. study tools adapted from AgentForge Academy: animated diagrams, simulators, code labs, self-assessment
nk <- c(arq = 0, conceptos = 0, sim = 0, codelab = 0, autoeval = 0); nq <- 0
for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (t$kind %in% LEARN_KINDS) {
  nk[[t$kind]] <- nk[[t$kind]] + 1
  ok(inherits(learn_page_ui(course(cid), t), "shiny.tag"), paste("study tool page", cid, t$kind))
  if (t$kind == "arq") { ids <- vapply(t$flow$nodes, function(n) n$id, ""); ek <- vapply(t$flow$edges, function(e) paste0(e$from, ">", e$to), "")
    ok(length(ids) >= 4 && all(unlist(lapply(t$flow$steps, function(s) unlist(s$nodes))) %in% ids) && all(unlist(lapply(t$flow$steps, function(s) unlist(s$edges))) %in% ek), paste("animated diagram valid", cid)) }
  if (t$kind == "autoeval") { nq <- nq + length(t$quiz); ok(all(vapply(t$quiz, function(q) q$answer >= 0 && q$answer < length(q$options) && nzchar(q$why), TRUE)), paste("quiz keys", cid)) }
  if (t$kind == "sim") for (s in t$sims) { S <- SIMS[[s$id]]; ok(!is.null(S), paste("simulator exists", s$id))
    p <- lapply(S$params, function(q) s$values[[q$id]] %||% q$value); names(p) <- vapply(S$params, `[[`, "", "id"); r <- S$f(p)
    ok(inherits(r$plot, "plotly") && length(r$stats) > 0, paste("simulator runs", cid, s$id)) }
}
ok(all(nk[c("arq", "autoeval")] == length(PLAN$courses)), "every course has an animated diagram and a self-assessment")
ok(nq >= 5 * length(PLAN$courses), "at least five quiz questions per course")
ok(length(LEARN_SEM) == 10, "an animated overview for each semester")
ok(file.exists("www/js/tec_flow.js") && file.exists("www/ace/ace.js") && file.exists("www/ace/mode-r.js") && file.exists("tools/practice/runner_r.R"), "flow engine, editor and runner shipped")
l1 <- LAB_INDEX[[1]]; r1 <- run_lab(l1, l1$solution); ok(identical(r1$status, "ok") && r1$passed == r1$total, "code lab runner passes a reference solution")
r2 <- run_lab(l1, "stop('x')"); ok(identical(r2$status, "runtime_error"), "code lab runner reports errors")
old <- Sys.getenv("TEC_PROGRESS_DIR"); m0 <- course_mastery("MR00021"); ok(is.list(m0) && m0$mastery >= 0 && m0$mastery <= 1, "mastery is computed")
ok(inherits(progress_page_body(), "shiny.tag.list"), "progress page builds")

# 4. search and server
s <- search_index(); ok(nrow(s) > 1000, "search index")
# 3f. "Conceptos y formulas": LaTeX tabs for the math, statistics, programming and control courses; bundled KaTeX; full texts
for (f in c("katex.min.js", "katex.min.css", "auto-render.min.js")) ok(file.exists(file.path("www/katex", f)), paste("KaTeX asset", f))
ok(length(list.files("www/katex/fonts", "woff2$")) >= 10, "KaTeX fonts bundled")
ncx <- 0
for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (identical(t$kind, "conceptos")) {
  ncx <- ncx + 1
  ok(length(t$formulas) >= 4 && length(t$cards) >= 3 && length(t$takeaways) >= 2, paste("conceptos complete", cid))
  for (fm in t$formulas) ok(nzchar(fm$tex) && !grepl("\\$", fm$tex), paste("formula tex", cid, fm$name))
  for (v in t$visuals) { ok(length(v$x) == length(v$series[[1]]$values), paste("plot aligned", cid)); ok(inherits(build_chart(v), "plotly"), paste("plot builds", cid)) }
  ok(inherits(conceptos_ui(PLAN$courses[[cid]] %||% list(id = cid), t), "shiny.tag.list"), paste("conceptos UI", cid))
}
for (cid in c("MA00801","MA00815","MA00816","MA00817","MA00841","MA00835","IN00852","CB00801","CB00822","CB00823","CS00002","MR00033","MR00021","MR00022","MR00007","OP00811"))
  ok(any(vapply(UNITS[[cid]]$tabs, function(t) identical(t$kind, "conceptos"), TRUE)), paste("conceptos tab present", cid))
fulls <- list.files("data/material/full"); ok(length(fulls) > 0, "full texts of long documents kept")
for (cid in names(UNITS)) { m <- mat_get(cid); if (!is.null(m)) for (d in m$docs) if (!is.null(d$full)) ok(d$full %in% fulls, paste("full text file", d$full)) }
ok(ncx >= 30, "at least 30 conceptos tabs")
ok(!any(grepl("fonts.googleapis|cdn\\.|unpkg", readLines("global.R", warn = FALSE))), "no external fonts or CDNs: the app is self-contained")
ok(file.exists("www/css/fonts.css") && length(list.files("www/fonts", "woff2$")) >= 20, "Inter and JetBrains Mono bundled")
cat(sprintf("conceptos tabs: %d\n", ncx))

shiny::testServer(create_server(), { session$setInputs(nav_go = "MR00021"); session$setInputs(search_q = "laplace") })
ui <- create_ui(); ok(inherits(ui, "shiny.tag"), "UI builds")

cat(sprintf("All checks passed: %d courses, %d study tabs, %d visuals (%d diagrams, %d material), %d study-tool tabs, %d quiz questions, %d code labs, %d simulators, plan totals match IMT04, extraction of every format to text files and search OK\n",
            length(PLAN$courses), sum(vapply(UNITS, function(u) length(u$tabs), 0L)), nvis, ndg, nmat, sum(nk), nq, length(LAB_INDEX), length(SIMS)))
