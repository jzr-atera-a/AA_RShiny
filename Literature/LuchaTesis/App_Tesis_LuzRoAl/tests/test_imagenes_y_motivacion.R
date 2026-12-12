# Run from the app folder:  Rscript tests/test_imagenes_y_motivacion.R   (no internet or Claude key needed)
suppressMessages({library(shiny); library(R6); library(jsonlite); library(httr)})
`%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x
APP_VERSION <- "test"
for (f in c("utils_common", "content_ibero", "utils_refs", "utils_library", "utils_images", "utils_motivacion", "utils_reporte",
            "utils_claude", "prompts", "utils_thesis", "ui_helpers"))
  source(paste0("R/", f, ".R"), encoding = "UTF-8")
ok <- function(name, cond) cat(if (isTRUE(cond)) "PASS" else "FAIL", "-", name, "\n")

# ---------------------------------------------------------------- fixtures shaped like the real APIs
png_raw <- local({ f <- tempfile(fileext = ".png"); png::writePNG(array(stats::runif(30 * 40 * 3), c(30, 40, 3)), f); readBin(f, "raw", file.info(f)$size) })
mock_json <- function(url, query, as_json) {
  if (grepl("commons.wikimedia.org", url)) return(list(status = 200, body = list(query = list(pages = list(
    "1" = list(title = "File:Palacio Nacional 1930.jpg", imageinfo = list(list(
      url = "https://upload.wikimedia.org/a/Palacio.jpg", thumburl = "https://upload.wikimedia.org/thumb/a/Palacio.jpg/1280px-Palacio.jpg",
      descriptionurl = "https://commons.wikimedia.org/wiki/File:Palacio_Nacional_1930.jpg", width = 2000, height = 1500,
      extmetadata = list(LicenseShortName = list(value = "Public domain"), Artist = list(value = "<a href='x'>Hugo Brehme</a>"),
                         DateTimeOriginal = list(value = "circa 1930"), ObjectName = list(value = "Palacio Nacional"),
                         ImageDescription = list(value = "<p>Fachada del Palacio Nacional</p>"))))),
    "2" = list(title = "File:Sin licencia.jpg", imageinfo = list(list(url = "https://u/x.jpg", descriptionurl = "https://c/x",
      extmetadata = list(Artist = list(value = "Alguien"))))),
    "3" = list(title = "File:Congreso.jpg", imageinfo = list(list(url = "https://u/c.jpg", thumburl = "https://u/thumb/c.jpg/1280px-c.jpg",
      descriptionurl = "https://commons.wikimedia.org/wiki/File:Congreso.jpg", width = 800, height = 600,
      extmetadata = list(LicenseShortName = list(value = "CC BY-SA 4.0"), Artist = list(value = "Cámara de Diputados"),
                         LicenseUrl = list(value = "https://creativecommons.org/licenses/by-sa/4.0"))))))))))
  if (grepl("openverse", url)) return(list(status = 200, body = list(results = list(
    list(title = "Cartel 1988", creator = "Museo X", license = "by-nc", license_version = "2.0", source = "met", url = "https://ov/1.jpg",
         thumbnail = "https://ov/1/thumb", foreign_landing_url = "https://met/1", attribution = "\"Cartel 1988\" by Museo X is licensed under CC BY-NC 2.0."),
    list(title = "Foto de Flickr", creator = "usuario", license = "by", license_version = "2.0", source = "flickr", url = "https://ov/2.jpg", foreign_landing_url = "https://flickr/2"),
    list(title = "Copia de Commons", creator = "c", license = "cc0", source = "wikimedia", url = "https://ov/3.jpg", foreign_landing_url = "https://commons/3"),
    list(title = "Edificio", creator = "Archivo", license = "cc0", license_version = "1.0", source = "smithsonian_nmah", url = "https://ov/4.jpg", foreign_landing_url = "https://si/4")))))
  if (grepl("loc.gov", url)) return(list(status = 200, body = list(results = list(
    list(title = "Mexico City, Zócalo", image_url = list("https://tile.loc.gov/s.jpg#h=150", "https://tile.loc.gov/l.jpg"), url = "https://www.loc.gov/item/1/",
         date = "1905", rights_advisory = list("No known restrictions on publication.")),
    list(title = "Rally", image_url = list("https://tile.loc.gov/r.jpg"), url = "https://www.loc.gov/item/2/", rights_advisory = list("Rights status not evaluated."))))))
  if (grepl("api.si.edu", url)) return(list(status = 200, body = list(response = list(rows = list(
    list(title = "Campaign poster", content = list(descriptiveNonRepeating = list(record_link = "https://si.edu/obj/1", data_source = "NMAH",
         online_media = list(media = list(list(content = "https://ids.si.edu/ids/deliveryService?id=X", thumbnail = "https://ids.si.edu/t", usage = list(access = "CC0"))))),
         indexedStructured = list(date = list("1970s")))),
    list(title = "Restricted", content = list(descriptiveNonRepeating = list(online_media = list(media = list(list(content = "https://ids/2", usage = list(access = "Usage conditions apply"))))))))))))
  list(status = 404, body = NULL)
}
options(tesis.http_mock = mock_json, tesis.http_raw_mock = function(url) list(status = 200, raw = png_raw, type = "image/png"))

# ---------------------------------------------------------------- licences and sources
ok("licence: public domain -> libre", identical(img_uso("Public domain"), "libre"))
ok("licence: CC BY-SA -> atribucion", identical(img_uso("CC BY-SA 4.0"), "atribucion"))
ok("licence: CC BY-NC -> nc", identical(img_uso("CC BY-NC 2.0"), "nc"))
ok("licence: empty -> not offered", is.na(img_uso("")))
cm <- search_commons("palacio")
ok("Commons: image without licence is not offered", length(cm) == 2 && !any(vapply(cm, function(x) x$titulo, "") == "Sin licencia"))
ok("Commons: author without HTML, year and licence from the metadata",
   cm[[1]]$autor == "Hugo Brehme" && cm[[1]]$anio == "1930" && cm[[1]]$uso == "libre" && grepl("/500px-", cm[[1]]$url_thumb))
ov <- search_openverse("cartel")
ok("Openverse: Flickr and Wikimedia copies excluded", length(ov) == 2 && !any(grepl("Flickr|Commons", vapply(ov, function(x) x$titulo, ""))))
ok("Openverse: BY-NC -> nc with its attribution text", ov[[1]]$uso == "nc" && grepl("licensed under", ov[[1]]$credito))
ok("Openverse: Flickr allowed when the admin says so", length(search_openverse("cartel", allow_ugc = TRUE)) == 3)
lc <- search_loc("zocalo")
ok("LoC: 'no known restrictions' -> libre; otherwise only cited", lc[[1]]$uso == "libre" && lc[[2]]$uso == "referencia" && !grepl("#", lc[[1]]$url_thumb))
si <- search_smithsonian("poster", "KEY")
ok("Smithsonian: only CC0 media", length(si) == 1 && si[[1]]$uso == "libre" && grepl("max=1600", si[[1]]$url_imagen))
ok("Smithsonian: nothing without a key", length(search_smithsonian("poster", "")) == 0)
all <- search_images("palacio", c("commons", "openverse", "loc"))
ok("search_images joins the sources", length(all) == 6)

# ---------------------------------------------------------------- saving images
d <- file.path(tempdir(), "t_img_a"); unlink(d, recursive = TRUE)
tm <- ThesisManager$new(d)
tm$set_outline(list(titulo = "T"), chapters = list(list(id = "c1", titulo = "El Estado", descripcion = ""), list(id = "c2", titulo = "Reformas", descripcion = "")))
id1 <- tm$img$add(cm[[1]], "cap_c2", pie = "Palacio Nacional hacia 1930.")
id2 <- tm$img$add(cm[[2]], "cap_c1", pie = "Sesión del Congreso.")
id3 <- tm$img$add(lc[[2]], "cap_c1", pie = "Mitin político.")
r1 <- tm$img$get(id1)
ok("image downloaded into imagenes/", file.exists(file.path(tm$img$dir(), r1$archivo)))
ok("image with rights is not downloaded", !nzchar(tm$img$get(id3)$archivo))
rf <- tm$lib$get_refs(r1$ref_id)
ok("reference: tipo imagen, verified by the source's API", rf$tipo == "imagen" && rf$estado == "verificada" && grepl("API", rf$verificada_por))
ok("Harvard of an image", grepl("^Hugo Brehme \\(1930\\) \\*Palacio Nacional\\* \\[Imagen\\]\\. Wikimedia Commons\\. Licencia: Public domain\\.", rf$harvard))
ap <- tm$lib$get(r1$apunte_id)
ok("apunte in the library (Mi tesis › Imágenes de mi tesis › part)", ap$tipo == "imagen" && ap$tema == "Imágenes de mi tesis" && grepl("Capítulo 2", ap$topico))
n <- tm$img$numbered()
ok("figures numbered in thesis order (chapter 1 before chapter 2)", identical(n$id[order(n$numero)], c(id2, id3, id1)))
v <- verify_reference(as.list(rf))
ok("re-checking an image keeps it verified", v$estado == "verificada")
tm$img$move(id3, "up")
ok("move up changes the order inside the part", tm$img$numbered()$id[1] == id3)
md <- tm$thesis_markdown()
ok("thesis Markdown: index of figures + figure with caption and credit",
   grepl("## Índice de figuras", md) && grepl("!\\[Figura 3\\. Palacio Nacional hacia 1930\\.\\]\\(\\.\\./imagenes/", md) && grepl("\\*Figura 3\\.\\* Palacio", md))
ok("thesis Markdown: image with rights only cited with its link", grepl("puede verse en: https://www.loc.gov/item/2/", md))
ex <- tm$export_files()
ok("Word export with the images", !is.null(ex$docx) && file.exists(ex$docx) && file.info(ex$docx)$size > 8000)
ok("index of images written", file.exists(file.path(tm$img$dir(), "INDICE_IMAGENES.md")))
ref_id <- tm$img$get(id2)$ref_id; f2 <- file.path(tm$img$dir(), tm$img$get(id2)$archivo)
tm$img$delete(id2)
ok("delete removes file, apunte and its reference", !file.exists(f2) && !(ref_id %in% tm$lib$refs$id) && nrow(tm$img$rows) == 2)

# ---------------------------------------------------------------- Claude looks at the candidates (mock)
Sys.setenv(TESIS_MOCK_CLAUDE = "1"); tm$claude$mock <- TRUE; tm$claude$set_credentials(api_key = "sk-test"); tm$claude$connected <- TRUE
rv <- img_review_with_claude(tm, cm, "Capítulo 1", "")
ok("vision review fills relevance and caption", all(nzchar(vapply(rv, function(x) x$relevancia, ""))) && nzchar(rv[[1]]$pie))
q <- extract_json(tm$claude$chat(messages = list(list(role = "user", content = prompt_img_queries("Cap", "guía", "")))) $text)
ok("Claude proposes searches (JSON)", length(q) >= 3 && nzchar(q[[1]]$en))
Sys.setenv(TESIS_MOCK_CLAUDE = "")

# ---------------------------------------------------------------- activity, goal, streak, logros, weekly summary
tm2 <- ThesisManager$new(file.path(tempdir(), "t_img_b"))
tm2$set_text("intro_contexto", paste(rep("palabra", 120), collapse = " "))
ok("words typed today are counted", tm2$today()$palabras == 120)
tm2$set_text("intro_contexto", paste(rep("palabra", 300), collapse = " "), count = FALSE)
ok("a correction of Claude is not counted as her writing", tm2$today()$palabras == 120)
ok("last place worked is remembered", identical(tm2$project$actividad$ultima$key, "intro_contexto") && tm2$project$actividad$ultima$tab == "introduccion")
for (k in 1:3) tm2$note_activity(minutos = 10)
ok("goal reached with 30 minutes", meta_cumplida(tm2$today(), tm2$config))
dd <- list(); for (k in 0:4) dd[[hoy_str(Sys.Date() - k)]] <- list(palabras = 10, minutos = 0)
dd[[hoy_str(Sys.Date() - 6)]] <- list(palabras = 10, minutos = 0)
ok("streak counts consecutive days", racha(dd) == 5)
dd[[hoy_str(Sys.Date())]] <- NULL
ok("streak is kept until she works today", racha(dd) == 4)
tm2$add_idea("Idea 1")
new1 <- tm2$check_logros(); new2 <- tm2$check_logros()
ok("logros: first idea and goal of the day, only once", "idea1" %in% vapply(new1, function(l) l$id, "") && "meta1" %in% vapply(new1, function(l) l$id, "") && !length(new2))
tm2$save_project(); tm3 <- ThesisManager$new(file.path(tempdir(), "t_img_b"))
ok("activity and logros survive closing the app", !is.null(tm3$project$logros$idea1) && tm3$today()$minutos == 30)
tm3$set_config(familia_nombre = "Paco", nombre_corto = "Luz María")
rs <- resumen_semana(tm3)
ok("weekly summary for the family", grepl("Hola Paco", rs$texto) && grepl("Escribí 120 palabras", rs$texto) && grepl("Con cariño, Luz María", rs$texto))

# ---------------------------------------------------------------- import images from an older copy
f <- tm3$find_import(d)
ok("find_import counts the images", f$resumen$imagenes == 2)
n1 <- tm3$import_from(f, "merge"); n2 <- tm3$import_from(tm3$find_import(d), "merge")
ok("import copies the images once (no duplicates the second time)", n1$imagenes == 2 && n2$imagenes == 0 &&
   all(file.exists(file.path(tm3$img$dir(), tm3$img$rows$archivo[nzchar(tm3$img$rows$archivo)]))))

# ---------------------------------------------------------------- progress report for the administrator (1.4.1)
drv <- file.path(tempdir(), "GoogleDriveFake", "Mi unidad"); dir.create(drv, recursive = TRUE, showWarnings = FALSE)
ok("detects the Google Drive folder", detectar_drive(c(file.path(tempdir(), "no_existe"), drv)) == normalizePath(drv, winslash = "/"))
tm3$set_config(author_name = "Luz María Rodríguez Alarcón", reporte_drive_carpeta = drv, reporte_drive_modo = "carpeta")
rd <- reporte_datos(tm3, "7")
ok("report: period of 7 days and figures of the period", rd$dias_periodo == 7 && rd$palabras_periodo == 120 && rd$minutos_periodo == 30 && rd$dias_activos == 1)
ok("report: words per part and weekly table", nrow(rd$partes) >= length(INTRO_PARTS) && nrow(rd$semanas) >= 1)
h <- reporte_html_body(rd)
ok("report: objective sections, no judgement", all(vapply(c("1. Resumen", "3. Extensión por parte", "7. Observaciones", "no evalúa la calidad"), function(x) grepl(x, h, fixed = TRUE), logical(1))))
r1 <- reporte_guardar(tm3, rd)
ok("report saved in the work folder (HTML + Word + history)", file.exists(r1$html) && !is.null(r1$docx) && file.exists(r1$docx) && file.exists(r1$csv))
ok("report copied to Google Drive › Mi Tesis - Reportes", file.exists(file.path(drv, REP_DRIVE_SUB, basename(r1$html))) && file.exists(file.path(drv, REP_DRIVE_SUB, "reportes_historial.csv")))
tm3$set_text("intro_pregunta", paste(rep("otra", 50), collapse = " "))
Sys.sleep(1.1); rd2 <- reporte_datos(tm3, "ultimo"); r2 <- reporte_guardar(tm3, rd2)
hist <- utils::read.csv(file.path(drv, REP_DRIVE_SUB, "reportes_historial.csv"), fileEncoding = "UTF-8-BOM")
ok("history in Drive keeps one line per report", nrow(hist) == 2 && hist$palabras_total[2] - hist$palabras_total[1] == 50)
ok("second report compares with the previous one", grepl("+50 vs. reporte anterior", reporte_html_body(rd2), fixed = TRUE))
ok("weekly automatic report waits 7 days", is.null(reporte_auto(tm3)) && length(rep_index(tm3)) == 2)
