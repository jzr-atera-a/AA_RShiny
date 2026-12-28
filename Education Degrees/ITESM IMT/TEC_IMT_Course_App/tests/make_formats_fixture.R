# tests/make_formats_fixture.R - one course folder with every file format Extraer material offers, including damaged
# and mislabelled files. Each file carries a unique marker word (ZQ<name>) so the test can check it was read.
make_formats_fixture <- function(root) {
  unlink(root, recursive = TRUE); cdir <- file.path(root, "Semestre 5", "MR00021 Ingenieria de control"); dir.create(cdir, recursive = TRUE)
  P <- function(...) file.path(cdir, ...)
  so <- Sys.which("soffice"); env <- Sys.getenv(); env <- env[setdiff(names(env), "LD_LIBRARY_PATH")]
  conv <- function(src, to) if (nzchar(so)) suppressWarnings(try(processx::run(so, c("--headless", "--convert-to", to, "--outdir", cdir, src), error_on_status = FALSE, timeout = 120, env = env), silent = TRUE))
  # PDF: normal (3 pages), junk before the header, broken cross-reference table, and a web page saved with a .pdf name
  grDevices::pdf(P("normal.pdf")); for (i in 1:3) { graphics::plot.new(); graphics::text(0.5, 0.5, paste("ZQPDFNORMAL pagina", i, "lugar de las raices")) }; grDevices::dev.off()
  b <- readBin(P("normal.pdf"), "raw", file.size(P("normal.pdf")))
  writeBin(c(charToRaw("GARBAGE BYTES BEFORE THE HEADER\n"), b), P("junk prefix.pdf"))
  pdf2 <- tempfile(fileext = ".pdf"); grDevices::pdf(pdf2, compress = FALSE); graphics::plot.new(); graphics::text(0.5, 0.5, "ZQPDFBROKEN controlador PID"); grDevices::dev.off()
  b2 <- readBin(pdf2, "raw", file.size(pdf2)); x <- grepRaw("xref", b2, fixed = TRUE, all = TRUE); x <- x[length(x)]
  writeBin(c(b2[1:(x - 1)], charToRaw("xref\ngarbage garbage\ntrailer\n<< broken >>\n%%EOF\n")), P("broken xref.pdf"))
  writeLines(c("<!DOCTYPE html><html><head><title>Descarga</title></head><body><h1>ZQFAKEPDF pagina web</h1><p>Respuesta en frecuencia</p></body></html>"), P("web page named.pdf"))
  # Word: headings, table, header, footer, comment, footnote (made with officer)
  d <- officer::read_docx(); d <- officer::body_add_par(d, "ZQDOCX Modelado de sistemas", style = "heading 1")
  d <- officer::body_add_par(d, "Funcion de transferencia G(s) = 1/(s+1)"); d <- officer::body_add_table(d, data.frame(polo = c(-1, -2), cero = c(0, -3)))
  d <- officer::footers_replace_all_text(d, "Pie", "Pie", warn = FALSE)
  print(d, target = P("documento.docx"))
  # PowerPoint (.pptx and a .ppsx copy)
  pp <- officer::read_pptx(); pp <- officer::add_slide(pp, layout = "Title and Content", master = "Office Theme")
  pp <- officer::ph_with(pp, "ZQPPTX Estabilidad", location = officer::ph_location_type("title"))
  pp <- officer::ph_with(pp, c("Criterio de Routh", "Margen de fase"), location = officer::ph_location_type("body"))
  pp <- officer::add_slide(pp, layout = "Title Only", master = "Office Theme"); pp <- officer::ph_with(pp, "Segunda diapositiva", location = officer::ph_location_type("title"))
  pp <- officer::ph_with(pp, "ZQPPTXBOX texto libre", location = officer::ph_location(left = 1, top = 3, width = 5, height = 1))
  print(pp, target = P("presentacion.pptx")); file.copy(P("presentacion.pptx"), P("presentacion show.ppsx"))
  # Excel: 3,000 rows x 40 columns (above the old 250 x 30 caps) and formulas
  wb <- openxlsx::createWorkbook(); openxlsx::addWorksheet(wb, "Datos")
  m <- as.data.frame(matrix(seq_len(3000 * 40), 3000, 40)); m[2999, 40] <- "ZQXLSXLAST"; openxlsx::writeData(wb, "Datos", m)
  openxlsx::writeFormula(wb, "Datos", x = "SUM(A2:A10)", startCol = 42, startRow = 2)
  openxlsx::saveWorkbook(wb, P("hoja.xlsx"), overwrite = TRUE)
  # text: long UTF-8 notes (30,000 lines), Windows-1252 and UTF-16 with BOM, CSV, MATLAB code (no listed extension)
  writeLines(c(paste("linea", 1:30000), "ZQTXTEND al final"), P("notas largas.txt"))
  writeBin(iconv("ZQCP1252 se\u00f1al el\u00e9ctrica\n", "UTF-8", "CP1252", toRaw = TRUE)[[1]], P("windows.txt"))
  writeBin(c(as.raw(c(0xff, 0xfe)), iconv("ZQUTF16 respuesta transitoria\n", "UTF-8", "UTF-16LE", toRaw = TRUE)[[1]]), P("unicode.md"))
  writeLines(c("t,y", "0,0", "1,0.63", "ZQCSV,1"), P("datos.csv"))
  writeLines(c("% ZQMATLAB respuesta al escalon", "G = tf(1,[1 2 1]);", "step(G)"), P("simulacion.m"))
  writeLines(c("<html><head><title>ZQHTMLTITLE</title></head><body><p>ZQHTML lazo cerrado</p><img src='a.png' alt='ZQALT diagrama de bloques'></body></html>"), P("pagina.html"))
  # RTF (accents, \\u Unicode, table), OpenDocument text, presentation and spreadsheet (written by hand, no LibreOffice needed)
  writeLines("{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}{\\colortbl;\\red0\\green0\\blue0;}\\f0 ZQRTF Se\\'f1al de control\\par Polo en \\u963?\\par\\trowd\\cellx1000\\cellx2000 a\\cell b\\cell\\row}", P("apunte.rtf"))
  odf <- function(file, mime, content) { w <- tempfile(); dir.create(w); writeLines(mime, file.path(w, "mimetype"), sep = "")
    writeLines(content, file.path(w, "content.xml")); old <- setwd(w); on.exit(setwd(old)); utils::zip(file, c("mimetype", "content.xml"), flags = "-q") }
  ns <- 'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:presentation="urn:oasis:names:tc:opendocument:xmlns:presentation:1.0"'
  odf(P("texto.odt"), "application/vnd.oasis.opendocument.text", paste0('<office:document-content ', ns, '><office:body><office:text><text:h>ZQODT Titulo</text:h><text:p>Diagrama de Bode</text:p><table:table><table:table-row><table:table-cell><text:p>k</text:p></table:table-cell><table:table-cell><text:p>ZQODTCELL</text:p></table:table-cell></table:table-row></table:table></office:text></office:body></office:document-content>'))
  odf(P("diapos.odp"), "application/vnd.oasis.opendocument.presentation", paste0('<office:document-content ', ns, '><office:body><office:presentation><draw:page><draw:frame><draw:text-box><text:p>ZQODP Lugar geometrico</text:p></draw:text-box></draw:frame><presentation:notes><draw:frame><draw:text-box><text:p>ZQODPNOTES nota</text:p></draw:text-box></draw:frame></presentation:notes></draw:page></office:presentation></office:body></office:document-content>'))
  odf(P("calculo.ods"), "application/vnd.oasis.opendocument.spreadsheet", paste0('<office:document-content ', ns, '><office:body><office:spreadsheet><table:table table:name="Hoja1"><table:table-row><table:table-cell><text:p>ZQODS</text:p></table:table-cell><table:table-cell><text:p>42</text:p></table:table-cell></table:table-row></table:table></office:spreadsheet></office:body></office:document-content>'))
  # Apple iWork: Keynote 2009 (index.apxl) and Pages 2013+ (snappy-compressed IWA archive, literal + copy elements)
  w <- tempfile(); dir.create(w); writeLines('<key:presentation xmlns:sf="x" xmlns:key="y"><sf:p>ZQKEY Controlador PI</sf:p></key:presentation>', file.path(w, "index.apxl"))
  old <- setwd(w); utils::zip(P("charla.key"), "index.apxl", flags = "-q"); setwd(old)
  txt <- charToRaw("\x0a\x1aZQPAGES Sintonizacion de controladores PID"); n <- length(txt)
  sn <- c(as.raw(n + 10), as.raw(bitwShiftL(n - 1, 2)), txt, as.raw(bitwOr(bitwShiftL(10 - 1, 2), 2)), as.raw(n - 20), as.raw(0))   # literal, then copy of 10 bytes
  iwa <- c(as.raw(0), as.raw(length(sn) %% 256), as.raw(length(sn) %/% 256), as.raw(0), sn)
  w <- tempfile(); dir.create(file.path(w, "Index"), recursive = TRUE); writeBin(iwa, file.path(w, "Index", "Document.iwa"))
  old <- setwd(w); utils::zip(P("informe.pages"), "Index/Document.iwa", flags = "-q"); setwd(old)
  # images: PNG with a text chunk, JPEG with a comment, SVG with text
  grDevices::png(P("grafica.png"), 400, 300); graphics::plot(1:10); grDevices::dev.off()
  pb <- readBin(P("grafica.png"), "raw", file.size(P("grafica.png"))); chunk <- c(charToRaw("Title"), as.raw(0), charToRaw("ZQPNGTEXT respuesta al escalon"))
  len <- length(chunk); tx <- c(as.raw(c(0, 0, len %/% 256, len %% 256)), charToRaw("tEXt"), chunk, as.raw(c(0, 0, 0, 0)))
  writeBin(c(pb[1:33], tx, pb[34:length(pb)]), P("grafica.png"))
  grDevices::jpeg(P("foto.jpg"), 400, 300); graphics::plot(1); grDevices::dev.off()
  jb <- readBin(P("foto.jpg"), "raw", file.size(P("foto.jpg"))); cm <- charToRaw("ZQJPGCOMMENT banco de pruebas"); L <- length(cm) + 2
  writeBin(c(jb[1:2], as.raw(c(0xff, 0xfe, L %/% 256, L %% 256)), cm, jb[3:length(jb)]), P("foto.jpg"))
  writeLines('<svg xmlns="http://www.w3.org/2000/svg"><title>ZQSVG</title><text x="1" y="1">diagrama</text></svg>', P("figura.svg"))
  # archive with a text file and a Word file inside; Google Docs pointer; an unknown binary with text inside
  w <- tempfile(); dir.create(w); writeLines("ZQZIPINSIDE apuntes comprimidos", file.path(w, "dentro.txt")); file.copy(P("documento.docx"), file.path(w, "copia.docx"))
  old <- setwd(w); utils::zip(P("paquete.zip"), c("dentro.txt", "copia.docx"), flags = "-q"); setwd(old)
  writeLines('{"url": "https://docs.google.com/document/d/abc", "doc_id": "abc"}', P("enlace.gdoc"))
  writeBin(c(as.raw(sample(0:8, 300, TRUE)), charToRaw("ZQBINARY modelo de la planta"), as.raw(sample(0:8, 300, TRUE))), P("datos.mat"))
  # legacy binary Office files (made with LibreOffice when it is installed)
  if (nzchar(so)) { conv(P("documento.docx"), "doc"); conv(P("presentacion.pptx"), "ppt"); conv(P("hoja.xlsx"), "xls") }
  invisible(cdir)
}
