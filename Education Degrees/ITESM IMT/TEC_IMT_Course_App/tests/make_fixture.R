# tests/make_fixture.R - builds a small course-material tree (real PDF, Word, PowerPoint, Excel and text files)
# in the layout the extraction expects: <root>/<semester folder>/<course folder>/files. Used by tests/test_app.R.
make_fixture <- function(root) {
  unlink(root, recursive = TRUE); dir.create(root, recursive = TRUE)
  d <- function(...) { p <- file.path(root, ...); dir.create(p, recursive = TRUE, showWarnings = FALSE); p }
  s1 <- "Semestre 1"; s3 <- "Tercer semestre"
  # PDF with a text layer (2 pages)
  p <- d(s1, "MA00815 Matematicas I")
  grDevices::pdf(file.path(p, "apuntes limites.pdf"), width = 8.5, height = 11)
  for (pg in 1:2) { graphics::plot.new(); graphics::text(0.5, 0.8, paste("Pagina", pg, "- Limites y continuidad"), cex = 1.4)
    graphics::text(0.5, 0.6, "Teorema del valor intermedio: si f es continua en [a,b]...") }
  grDevices::dev.off()
  # Word with heading and table
  p <- d(s1, "F\u00edsica I")
  doc <- officer::read_docx(); doc <- officer::body_add_par(doc, "Cinematica en una dimension", style = "heading 1")
  doc <- officer::body_add_par(doc, "La velocidad media es el desplazamiento entre el tiempo.")
  doc <- officer::body_add_table(doc, data.frame(t_s = c(0, 1, 2), x_m = c(0, 4.9, 19.6)))
  print(doc, target = file.path(p, "tarea 1.docx"))
  # PowerPoint with title and bullets
  p <- d(s1, "Quimica")
  pp <- officer::read_pptx(); pp <- officer::add_slide(pp, layout = "Title and Content", master = "Office Theme")
  pp <- officer::ph_with(pp, "Estructura atomica", location = officer::ph_location_type("title"))
  pp <- officer::ph_with(pp, c("Protones, neutrones y electrones", "Numero atomico Z"), location = officer::ph_location_type("body"))
  print(pp, target = file.path(p, "clase 1.pptx"))
  writexl::write_xlsx(data.frame(elemento = c("H", "He"), Z = 1:2), file.path(p, "datos.xlsx"))
  writeLines(c("Notas de quimica", "Enlace covalente y ionico"), file.path(p, "notas.txt"))
  # semester 3: course found by its Spanish name with accents; one folder that is no course
  p <- d(s3, "Circuitos el\u00e9ctricos I"); writeLines(c("# Ley de Ohm", "V = I R; leyes de Kirchhoff"), file.path(p, "resumen.md"))
  p <- d(s3, "Varios"); writeLines("Horario del semestre", file.path(p, "horario.txt"))
  invisible(root)
}
