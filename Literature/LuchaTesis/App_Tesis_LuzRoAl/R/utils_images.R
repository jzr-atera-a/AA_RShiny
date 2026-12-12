# ============================================================================
# IMÁGENES PARA LA TESIS
#
# Rule of the app (same as for references): the licence, the author and the institution of every
# image come from the SOURCE'S OWN API, never from Claude. Claude only proposes what to search,
# looks at the candidates (vision) and drafts the caption.
#
# Sources (all public APIs with machine-readable licences):
#   - Wikimedia Commons      (MediaWiki API + CommonsMetadata: LicenseShortName, Artist, Credit…)
#   - Openverse              (api.openverse.org/v1/images: openly licensed works of museums, archives…)
#   - Library of Congress    (loc.gov JSON API; rights are checked image by image)
#   - Smithsonian Open Access (api.si.edu, CC0 only; needs a free api.data.gov key)
#
# What may be used in the thesis:
#   libre       public domain / CC0 / "no known restrictions"         -> downloaded, credit given anyway
#   atribucion  CC BY, CC BY-SA, GFDL…                                -> downloaded, credit REQUIRED
#   nc          CC BY-NC… (non-commercial: a thesis qualifies)        -> downloaded, credit REQUIRED
#   referencia  rights reserved / not clear                           -> NOT downloaded, only cited + linked
# Images without a licence in the source's metadata are not offered at all.
#
# Stored in the work folder:  imagenes/imagenes.json  {formato_version, app_version, imagenes:[…]}
#                             imagenes/<id>.<ext>      the downloaded file
#                             imagenes/INDICE_IMAGENES.md  readable list with credits
# Each saved image is also: a reference (tipo "imagen", ✔ verificada by the source's API) and an
# apunte of the library (Mi tesis › Imágenes de mi tesis › <part>), linked through their ids.
# ============================================================================

IMG_FORMAT <- 1
IMG_FIELDS <- c("id", "creado", "actualizado", "parte", "titulo", "pie", "nota", "fuente", "institucion", "autor",
                "anio", "licencia", "licencia_url", "uso", "url_pagina", "url_imagen", "archivo", "ancho", "alto",
                "credito", "harvard", "ref_id", "apunte_id", "consulta", "relevancia", "orden", "etiquetas")
IMG_USOS <- c(libre = "Dominio público: uso libre", atribucion = "Uso libre dando crédito",
              nc = "Uso no comercial dando crédito", referencia = "Con derechos: solo se cita")
IMG_USO_COLOR <- c(libre = "green", atribucion = "blue", nc = "orange", referencia = "gray")
IMG_FUENTES <- c("Wikimedia Commons" = "commons", "Openverse (museos y archivos)" = "openverse",
                 "Biblioteca del Congreso de EE. UU." = "loc", "Smithsonian (necesita clave gratuita)" = "smithsonian")
IMG_UA <- "MiTesis/1.4 (aplicacion personal de tesis academica; R httr)"
# Openverse sources that are user uploads (less reliable for a thesis); excluded unless the admin allows Flickr
IMG_UGC <- c("flickr", "stocksnap", "wordpress", "rawpixel", "nappy", "inaturalist", "deviantart", "geographorum")

empty_img <- function() as.data.frame(setNames(replicate(length(IMG_FIELDS), character(), simplify = FALSE), IMG_FIELDS),
                                      stringsAsFactors = FALSE)
strip_html <- function(x) {
  x <- gsub("<[^>]+>", " ", x %||% "")
  x <- gsub("&amp;", "&", gsub("&quot;", "\"", gsub("&#039;|&#39;", "'", gsub("&nbsp;", " ", x))))
  trimws(gsub("\\s+", " ", x))
}
first_year <- function(x) { m <- regmatches(x %||% "", regexpr("(1[5-9]|20)\\d{2}", x %||% "")); if (length(m)) m else "" }
img_mock_on <- function() identical(Sys.getenv("TESIS_MOCK_IMAGES"), "1")

# Map a licence text to how the image may be used (NA = not offered)
img_uso <- function(licencia) {
  l <- tolower(licencia %||% "")
  if (!nzchar(l)) return(NA_character_)
  if (grepl("public domain|dominio p|^pd|pdm|cc0|no known restrictions|sin restricciones conocidas", l)) return("libre")
  if (grepl("all rights reserved|copyright|todos los derechos|rights reserved|restricted", l)) return("referencia")
  if (grepl("by-nc|by nc|noncommercial|non-commercial|-nc", l)) return("nc")
  if (grepl("cc|creative commons|gfdl|free art|ogl|attribution|by-sa|by", l)) return("atribucion")
  NA_character_
}
img_lic_label <- function(license, version = "") {
  l <- tolower(license %||% "")
  if (l == "cc0") return("CC0 1.0 (dominio público)")
  if (l == "pdm") return("Dominio público (Public Domain Mark)")
  paste0("CC ", toupper(l), if (nzchar(version %||% "")) paste0(" ", version) else "")
}

# Raw download (mockable). Returns list(status, raw, type)
http_get_raw <- function(url, timeout = 40) {
  mock <- getOption("tesis.http_raw_mock")
  if (is.function(mock)) return(mock(url))
  if (img_mock_on()) return(mock_image_raw(url))
  res <- tryCatch(httr::GET(url, httr::timeout(timeout), httr::user_agent(IMG_UA)), error = function(e) NULL)
  if (is.null(res)) return(list(status = 0, raw = NULL, type = ""))
  list(status = httr::status_code(res), raw = httr::content(res, "raw"), type = httr::headers(res)[["content-type"]] %||% "")
}
img_ext <- function(type, url) {
  t <- tolower(type %||% "")
  if (grepl("png", t)) return("png")
  if (grepl("gif", t)) return("gif")
  if (grepl("webp", t)) return("webp")
  if (grepl("jpe?g", t)) return("jpg")
  e <- tolower(tools::file_ext(sub("[?#].*$", "", url %||% "")))
  if (e %in% c("jpg", "jpeg", "png", "gif", "webp", "tif", "tiff")) sub("jpeg", "jpg", e) else "jpg"
}

# ------------------------------------------------------------------ one candidate (common shape)
img_candidate <- function(fuente, titulo, autor, anio, licencia, licencia_url, uso, url_pagina, url_imagen, url_thumb,
                          ancho = "", alto = "", institucion = "", credito = "", descripcion = "") {
  autor <- if (nzchar(trimws(autor %||% ""))) trimws(autor) else "Autor desconocido"
  titulo <- trimws(titulo %||% ""); if (!nzchar(titulo)) titulo <- "Sin título"
  if (!nzchar(credito %||% "")) credito <- sprintf("%s, «%s», %s, %s", autor, titulo, institucion, licencia)
  list(cid = paste0(fuente, "_", substr(digest_short(url_pagina %||% url_imagen), 1, 10)),
       fuente = fuente, titulo = substr(titulo, 1, 200), autor = substr(autor, 1, 160), anio = anio %||% "",
       licencia = licencia, licencia_url = licencia_url %||% "", uso = uso, url_pagina = url_pagina %||% "",
       url_imagen = url_imagen %||% "", url_thumb = url_thumb %||% url_imagen %||% "",
       ancho = as.character(ancho %||% ""), alto = as.character(alto %||% ""), institucion = institucion,
       credito = substr(credito, 1, 400), descripcion = substr(descripcion %||% "", 1, 500),
       relevancia = "", por_que = "", pie = "")
}
digest_short <- function(x) {
  v <- utf8ToInt(paste0(x %||% "", "#"))
  h <- 7; for (k in v) h <- (h * 31 + k) %% 2147483647
  sprintf("%010.0f", h)
}

# ------------------------------------------------------------------ Wikimedia Commons
search_commons <- function(q, n = 12) {
  if (img_mock_on()) return(mock_candidates("commons", q))
  x <- http_get("https://commons.wikimedia.org/w/api.php", list(
    action = "query", format = "json", generator = "search", gsrsearch = paste(q, "filetype:bitmap"),
    gsrnamespace = 6, gsrlimit = n, prop = "imageinfo", iiprop = "url|size|mime|extmetadata", iiurlwidth = 1280,
    iiextmetadatafilter = "LicenseShortName|LicenseUrl|Artist|Credit|ImageDescription|DateTimeOriginal|ObjectName|UsageTerms"))
  pages <- x$body$query$pages
  if (is.null(pages)) return(list())
  out <- list()
  for (p in pages) {
    ii <- p$imageinfo[[1]]; if (is.null(ii)) next
    md <- ii$extmetadata
    lic <- strip_html(md$LicenseShortName$value %||% "")
    uso <- img_uso(lic); if (is.na(uso)) next
    titulo <- strip_html(md$ObjectName$value %||% "")
    if (!nzchar(titulo)) titulo <- sub("\\.[A-Za-z]+$", "", sub("^File:", "", p$title %||% ""))
    disp <- ii$thumburl %||% ii$url
    thumb <- sub("/\\d+px-", "/500px-", disp)
    out[[length(out) + 1]] <- img_candidate(
      "commons", titulo, strip_html(md$Artist$value %||% ""), first_year(strip_html(md$DateTimeOriginal$value %||% "")),
      lic, md$LicenseUrl$value %||% "", uso, ii$descriptionurl %||% "", disp, thumb,
      ii$width %||% "", ii$height %||% "", "Wikimedia Commons", "", strip_html(md$ImageDescription$value %||% ""))
  }
  out
}

# ------------------------------------------------------------------ Openverse
search_openverse <- function(q, n = 12, allow_ugc = FALSE, skip_wikimedia = TRUE) {
  if (img_mock_on()) return(mock_candidates("openverse", q))
  x <- http_get("https://api.openverse.org/v1/images/", list(q = q, page_size = min(20, n * 2), mature = "false"))
  out <- list()
  for (r in x$body$results %||% list()) {
    src <- tolower(r$source %||% r$provider %||% "")
    if (!allow_ugc && src %in% IMG_UGC) next
    if (skip_wikimedia && src == "wikimedia") next
    lic <- img_lic_label(r$license, r$license_version)
    uso <- img_uso(if (tolower(r$license %||% "") %in% c("cc0", "pdm")) "cc0" else paste("cc", r$license))
    if (is.na(uso) || grepl("sampling", r$license %||% "")) next
    inst <- gsub("_", " ", r$source %||% r$provider %||% "Openverse")
    out[[length(out) + 1]] <- img_candidate(
      "openverse", r$title, r$creator, "", lic, r$license_url %||% "", uso, r$foreign_landing_url %||% "",
      r$url %||% "", r$thumbnail %||% r$url, r$width %||% "", r$height %||% "",
      paste0(tools::toTitleCase(inst), " (vía Openverse)"), r$attribution %||% "")
    if (length(out) >= n) break
  }
  out
}

# ------------------------------------------------------------------ Library of Congress
search_loc <- function(q, n = 12) {
  if (img_mock_on()) return(mock_candidates("loc", q))
  x <- http_get("https://www.loc.gov/photos/", list(q = q, fo = "json", c = n, at = "results"))
  out <- list()
  for (r in x$body$results %||% list()) {
    imgs <- unlist(r$image_url %||% list()); if (!length(imgs)) next
    imgs <- sub("#.*$", "", imgs)
    rights <- paste(unlist(c(r$rights_advisory, r$rights, r$rights_information)), collapse = " ")
    libre <- grepl("no known restrictions", rights, ignore.case = TRUE)
    lic <- if (libre) "Sin restricciones conocidas de publicación (Library of Congress)" else "Derechos por revisar (Library of Congress)"
    out[[length(out) + 1]] <- img_candidate(
      "loc", unlist(r$title)[1], paste(unlist(r$contributor %||% r$creator %||% list()), collapse = "; "),
      first_year(paste(unlist(r$date), collapse = " ")), lic, "https://www.loc.gov/legal/", if (libre) "libre" else "referencia",
      r$url %||% r$id %||% "", imgs[length(imgs)], imgs[1], "", "", "Library of Congress, Prints & Photographs Division")
  }
  out
}

# ------------------------------------------------------------------ Smithsonian Open Access (CC0)
search_smithsonian <- function(q, key, n = 12) {
  if (img_mock_on()) return(if (nzchar(key %||% "")) mock_candidates("smithsonian", q) else list())
  if (!nzchar(key %||% "")) return(list())
  x <- http_get("https://api.si.edu/openaccess/api/v1.0/search",
                list(q = paste0(q, ' AND online_media_type:"Images"'), rows = n, api_key = key))
  out <- list()
  for (r in x$body$response$rows %||% list()) {
    dn <- r$content$descriptiveNonRepeating
    media <- Filter(function(m) identical(toupper(m$usage$access %||% ""), "CC0") && nzchar(m$content %||% ""),
                    dn$online_media$media %||% list())
    if (!length(media)) next
    m <- media[[1]]
    autor <- unlist(lapply(r$content$freetext$name %||% list(), function(z) z$content))[1] %||% ""
    out[[length(out) + 1]] <- img_candidate(
      "smithsonian", r$title %||% dn$title$content, autor, first_year(paste(unlist(r$content$indexedStructured$date), collapse = " ")),
      "CC0 1.0 (dominio público)", "https://creativecommons.org/publicdomain/zero/1.0/", "libre", dn$record_link %||% "",
      paste0(m$content, if (grepl("ids.si.edu", m$content)) "&max=1600" else ""), m$thumbnail %||% m$content, "", "",
      paste0("Smithsonian Institution, ", dn$data_source %||% ""))
  }
  out
}

# All enabled sources, de-duplicated
search_images <- function(q, fuentes = c("commons", "openverse", "loc"), si_key = "", allow_ugc = FALSE, per = 8, progress = NULL) {
  out <- list()
  step <- function(msg) if (is.function(progress)) progress(msg)
  if ("commons" %in% fuentes) { step("Buscando en Wikimedia Commons…"); out <- c(out, tryCatch(search_commons(q, per), error = function(e) list())) }
  if ("openverse" %in% fuentes) { step("Buscando en Openverse…"); out <- c(out, tryCatch(search_openverse(q, per, allow_ugc, "commons" %in% fuentes), error = function(e) list())) }
  if ("loc" %in% fuentes) { step("Buscando en la Biblioteca del Congreso…"); out <- c(out, tryCatch(search_loc(q, per), error = function(e) list())) }
  if ("smithsonian" %in% fuentes) { step("Buscando en el Smithsonian…"); out <- c(out, tryCatch(search_smithsonian(q, si_key, per), error = function(e) list())) }
  keys <- vapply(out, function(x) paste(x$url_imagen, ref_norm(x$titulo)), "")
  out[!duplicated(vapply(out, function(x) x$url_imagen, "")) & !duplicated(keys)]
}

# Quick check of every source (Administrador → "Probar las fuentes de imágenes")
img_sources_check <- function(si_key = "", q = "Mexico City") {
  one <- function(name, f) {
    t0 <- Sys.time()
    r <- tryCatch(f(), error = function(e) e)
    secs <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
    if (inherits(r, "error")) return(data.frame(Fuente = name, Resultado = paste("Error:", conditionMessage(r)), Segundos = secs))
    data.frame(Fuente = name, Segundos = secs,
               Resultado = if (length(r)) sprintf("✔ Funciona: %d imágenes con licencia clara", length(r))
                           else "✖ Sin resultados: revise el internet o si un antivirus bloquea la página")
  }
  rbind(one("Wikimedia Commons", function() search_commons(q, 5)),
        one("Openverse", function() search_openverse(q, 5)),
        one("Biblioteca del Congreso", function() search_loc(q, 5)),
        if (nzchar(si_key %||% "")) one("Smithsonian", function() search_smithsonian(q, si_key, 5))
        else data.frame(Fuente = "Smithsonian", Resultado = "Sin clave (opcional)", Segundos = 0))[, c("Fuente", "Resultado", "Segundos")]
}

# Harvard reference of an image (tipo "imagen": contenedor = repository, editorial = licence)
img_ref_entry <- function(c) {
  list(tipo = "imagen", autores = if (identical(c$autor, "Autor desconocido")) "" else c$autor, anio = c$anio,
       titulo = c$titulo, contenedor = c$institucion, editorial = c$licencia, url = c$url_pagina)
}

# ------------------------------------------------------------------ manager
ImageManager <- R6::R6Class(
  "ImageManager",
  public = list(
    tm = NULL, rows = NULL,
    initialize = function(tm) { self$tm <- tm; self$load() },
    dir = function() file.path(self$tm$work_dir(), "imagenes"),
    file = function() file.path(self$dir(), "imagenes.json"),

    load = function() {
      dir.create(self$dir(), showWarnings = FALSE, recursive = TRUE)
      self$rows <- self$normalize(read_rows_file(self$file(), "imagenes"))
      try(shiny::addResourcePath("imgtesis", normalizePath(self$dir(), winslash = "/")), silent = TRUE)
      if (!is.null(self$tm$img_trigger)) bump(self$tm$img_trigger)
    },
    normalize = function(x) {
      if (is.null(x) || !is.data.frame(x) || !nrow(x)) return(empty_img())
      for (f in setdiff(IMG_FIELDS, names(x))) x[[f]] <- ""
      x <- x[, IMG_FIELDS, drop = FALSE]
      x[] <- lapply(x, function(v) { v <- as.character(v); v[is.na(v)] <- ""; v })
      x
    },
    save = function() {
      dir.create(self$dir(), showWarnings = FALSE, recursive = TRUE)
      safe_write(self$file(), function(p) jsonlite::write_json(
        list(formato_version = IMG_FORMAT, app_version = APP_VERSION, imagenes = self$rows),
        p, auto_unbox = TRUE, pretty = TRUE, dataframe = "rows"))
      tryCatch(self$write_index_md(), error = function(e) self$tm$log("img index: ", conditionMessage(e)))
      bump(self$tm$img_trigger)
    },
    get = function(id) self$rows[self$rows$id == id, , drop = FALSE],
    path = function(r) if (nzchar(r$archivo %||% "")) file.path(self$dir(), r$archivo) else "",
    src = function(r) if (nzchar(r$archivo %||% "")) paste0("imgtesis/", utils::URLencode(r$archivo)) else "",

    # Images in thesis order with their figure number
    numbered = function() {
      r <- self$rows
      if (!nrow(r)) { r$numero <- integer(); return(r) }
      keys <- vapply(self$tm$thesis_parts(), function(p) p$key, "")
      pos <- match(r$parte, keys)
      r <- r[order(is.na(pos), pos, suppressWarnings(as.numeric(r$orden)), r$creado), , drop = FALSE]
      pos <- match(r$parte, keys)
      r$numero <- ifelse(is.na(pos), NA, cumsum(!is.na(pos)))
      r
    },
    for_part = function(key) { n <- self$numbered(); n[n$parte == key, , drop = FALSE] },

    # Save a candidate for the thesis. Returns the new id.
    add = function(c, parte, pie = "", nota = "", etiquetas = "", consulta = "") {
      id <- new_id("img")
      archivo <- ""
      if (!identical(c$uso, "referencia")) {
        d <- http_get_raw(c$url_imagen)
        if (!identical(as.integer(d$status), 200L) || is.null(d$raw) || length(d$raw) < 200)
          stop("No se pudo descargar la imagen desde la fuente. Revise el internet e intente de nuevo.")
        if (length(d$raw) > 25e6) stop("La imagen es demasiado grande (más de 25 MB). Elija otra.")
        archivo <- paste0(id, ".", img_ext(d$type, c$url_imagen))
        writeBin(d$raw, file.path(self$dir(), archivo))
      }
      pie <- trimws(pie %||% ""); if (!nzchar(pie)) pie <- c$titulo
      # reference: verified by the source's own API (licence + author come from there)
      e <- img_ref_entry(c)
      r <- setNames(as.list(rep("", length(REF_FIELDS))), REF_FIELDS)
      for (f in names(e)) r[[f]] <- e[[f]] %||% ""
      r$id <- new_id("ref"); r$creado <- now_str()
      r$estado <- "verificada"; r$verificada_por <- paste0(names(IMG_FUENTES)[IMG_FUENTES == c$fuente] %||% c$fuente, " (API)")
      r$evidencia <- c$url_pagina; r$detalle <- "Autor, licencia e institución tomados de los metadatos de la fuente."
      r$verificada_fecha <- now_str()
      r$harvard <- format_harvard(r); r$clave <- ref_key(r)
      lib <- self$tm$lib
      lib$refs <- rbind(lib$refs, as.data.frame(r, stringsAsFactors = FALSE)[, REF_FIELDS])
      lib$save()
      parte_t <- self$tm$part_title(parte)
      orden <- max(c(0, suppressWarnings(as.numeric(self$rows$orden[self$rows$parte == parte]))), na.rm = TRUE) + 1
      row <- list(id = id, creado = now_str(), actualizado = now_str(), parte = parte, titulo = c$titulo, pie = pie, nota = nota,
                  fuente = c$fuente, institucion = c$institucion, autor = c$autor, anio = c$anio, licencia = c$licencia,
                  licencia_url = c$licencia_url, uso = c$uso, url_pagina = c$url_pagina, url_imagen = c$url_imagen,
                  archivo = archivo, ancho = c$ancho, alto = c$alto, credito = c$credito, harvard = r$harvard, ref_id = r$id,
                  apunte_id = "", consulta = consulta, relevancia = c$relevancia %||% "", orden = as.character(orden),
                  etiquetas = etiquetas)
      self$rows <- rbind(self$rows, as.data.frame(row, stringsAsFactors = FALSE)[, IMG_FIELDS])
      # apunte in the library, so the image is found and classified with everything else
      ap <- lib$add(data.frame(categoria = "Mi tesis", tema = "Imágenes de mi tesis", topico = parte_t, titulo = pie,
                               contenido = self$apunte_text(as.list(self$rows[nrow(self$rows), ])), tipo = "imagen", origen = id,
                               refs = r$id, etiquetas = paste(c("imagen", etiquetas[nzchar(etiquetas)]), collapse = ", "),
                               parte_tesis = parte_t, url = c$url_pagina, stringsAsFactors = FALSE))
      self$rows$apunte_id[self$rows$id == id] <- ap[1] %||% ""
      self$save()
      self$tm$log("Imagen guardada: ", id, " (", c$fuente, ", ", c$licencia, ")")
      id
    },
    apunte_text = function(r) {
      paste0("**Pie de figura:** ", r$pie, "\n\n",
             "**Crédito:** ", r$credito, "\n\n",
             "**Licencia:** ", r$licencia, " — ", IMG_USOS[[r$uso]] %||% r$uso, "\n\n",
             if (nzchar(r$archivo)) paste0("**Archivo:** imagenes/", r$archivo, "\n\n") else "**No se descargó** (tiene derechos): solo se cita.\n\n",
             "**Fuente original:** ", r$url_pagina,
             if (nzchar(r$nota)) paste0("\n\n**Para qué la uso:** ", r$nota) else "")
    },
    update = function(id, ...) {
      i <- which(self$rows$id == id); if (!length(i)) return(invisible(FALSE))
      vals <- list(...)
      for (n in names(vals)) self$rows[[n]][i] <- as.character(vals[[n]])
      self$rows$actualizado[i] <- now_str()
      r <- as.list(self$rows[i, ])
      ap <- r$apunte_id
      if (nzchar(ap) && ap %in% self$tm$lib$rows$id) {
        pt <- self$tm$part_title(r$parte)
        self$tm$lib$update(ap, titulo = r$pie, contenido = self$apunte_text(r), topico = pt, parte_tesis = pt)
      }
      self$save(); invisible(TRUE)
    },
    move = function(id, dir = c("up", "down")) {
      dir <- match.arg(dir)
      r <- self$get(id); if (!nrow(r)) return(invisible())
      same <- self$numbered(); same <- same[same$parte == r$parte, , drop = FALSE]
      k <- match(id, same$id); j <- if (dir == "up") k - 1 else k + 1
      if (j < 1 || j > nrow(same)) return(invisible())
      ids <- same$id; ids[c(k, j)] <- ids[c(j, k)]
      for (m in seq_along(ids)) self$rows$orden[self$rows$id == ids[m]] <- as.character(m)
      self$save()
    },
    delete = function(id) {
      r <- self$get(id); if (!nrow(r)) return(invisible(FALSE))
      if (nzchar(r$archivo)) unlink(file.path(self$dir(), r$archivo))
      lib <- self$tm$lib
      if (nzchar(r$apunte_id) && r$apunte_id %in% lib$rows$id) lib$delete(r$apunte_id)
      if (nzchar(r$ref_id) && lib$refs_used_by(r$ref_id) == 0) lib$delete_ref(r$ref_id)
      self$rows <- self$rows[self$rows$id != id, , drop = FALSE]
      self$save(); invisible(TRUE)
    },
    write_index_md = function() {
      n <- self$numbered()
      lines <- c("# Imágenes de mi tesis", "", sprintf("*Actualizado: %s*", fmt_fecha(now_str())), "")
      for (i in seq_len(nrow(n))) {
        r <- n[i, ]
        lines <- c(lines, sprintf("## %s%s", if (is.na(r$numero)) "Sin asignar · " else sprintf("Figura %d · ", r$numero), r$pie),
                   sprintf("- Parte: %s", self$tm$part_title(r$parte)), sprintf("- Crédito: %s", r$credito),
                   sprintf("- Licencia: %s (%s)", r$licencia, IMG_USOS[[r$uso]] %||% r$uso),
                   sprintf("- Referencia: %s", r$harvard),
                   sprintf("- Archivo: %s", if (nzchar(r$archivo)) r$archivo else "(no descargada: solo se cita)"), "")
      }
      write_utf8(lines, file.path(self$dir(), "INDICE_IMAGENES.md"))
    },
    # Markdown of the figures of one part (used by the thesis export)
    figures_md = function(key, numbered = self$numbered()) {
      f <- numbered[numbered$parte == key & !is.na(numbered$numero), , drop = FALSE]
      if (!nrow(f)) return("")
      paste(vapply(seq_len(nrow(f)), function(i) {
        r <- f[i, ]
        cap <- sprintf("*Figura %d.* %s Fuente: %s.", r$numero, sub("[.]?$", ".", r$pie), sub("[.]+$", "", r$credito))
        if (nzchar(r$archivo)) sprintf("![Figura %d. %s](../imagenes/%s)\n\n%s", r$numero, r$pie, r$archivo, cap)
        else sprintf("%s (Imagen con derechos reservados; puede verse en: %s)", cap, r$url_pagina)
      }, ""), collapse = "\n\n")
    }
  )
)

# ------------------------------------------------------------------ prompts
prompt_img_queries <- function(part_title, guide, text, tema = "") {
  paste0(
    "Quiero ilustrar esta sección de mi tesis con imágenes de archivos y museos confiables (Wikimedia Commons, ",
    "Biblioteca del Congreso, Smithsonian, museos y archivos en Openverse).\n\n",
    "**Sección:** ", part_title, "\n**Lo que debe lograr:** ", guide, "\n",
    if (nzchar(tema)) paste0("**Mi tema:** ", tema, "\n") else "",
    "\nPropón 5 búsquedas que tengan buenas probabilidades de encontrar imágenes útiles: fotografías históricas, ",
    "retratos de personajes públicos, edificios e instituciones, mapas, carteles, documentos o gráficas de la época. ",
    "Usa nombres propios, lugares y años concretos cuando ayuden.\n\n",
    "FORMATO_JSON_CONSULTAS: responde SOLO con un arreglo JSON (sin texto antes ni después) de 5 objetos con las claves ",
    "\"es\" (búsqueda en español, de 2 a 6 palabras), \"en\" (la misma búsqueda en inglés) y \"por_que\" (una frase: qué aportaría a la sección).",
    if (nzchar(trimws(text))) paste0("\n\n=== LO QUE LLEVO ESCRITO ===\n", clip_text(text, 6000)) else "")
}

prompt_img_review_text <- function(part_title, text, metas) {
  paste0(
    "Te muestro ", length(metas), " imágenes candidatas para la sección **", part_title, "** de mi tesis. ",
    "Para cada una dime si sirve para ilustrar esa sección y propón un pie de figura.\n\n",
    "Reglas para el pie: una o dos frases en español académico; básate SOLO en lo que se ve y en los datos de la fuente ",
    "que te doy; no inventes fechas, lugares ni nombres de personas que no aparezcan en esos datos; si no puedes identificar algo, ",
    "descríbelo de forma general (por ejemplo, «Edificio de gobierno con fachada de cantera»).\n\n",
    "Datos de cada imagen (vienen de la fuente, son confiables):\n",
    paste(sprintf("Imagen %d: «%s» · %s · %s%s", seq_along(metas), vapply(metas, function(m) m$titulo, ""),
                  vapply(metas, function(m) m$autor, ""), vapply(metas, function(m) m$institucion, ""),
                  vapply(metas, function(m) if (nzchar(m$descripcion)) paste0(" · ", substr(m$descripcion, 1, 200)) else "", "")), collapse = "\n"),
    if (nzchar(trimws(text))) paste0("\n\n=== LO QUE LLEVO ESCRITO EN ESA SECCIÓN (resumen) ===\n", clip_text(text, 3000)) else "",
    "\n\nFORMATO_JSON_REVISION_IMAGENES: responde SOLO con un arreglo JSON de ", length(metas), " objetos con las claves ",
    "\"n\" (número de la imagen), \"relevancia\" (\"alta\", \"media\" o \"baja\"), \"por_que\" (una frase) y \"pie\" (el pie de figura).")
}

# Claude looks at the candidates (thumbnails sent as base64). Returns the list with relevancia / por_que / pie filled.
img_review_with_claude <- function(tm, cands, part_title, text, progress = NULL) {
  idx <- utils::head(seq_along(cands), 8)
  blocks <- list(); metas <- list(); used <- integer()
  for (k in idx) {
    if (is.function(progress)) progress(sprintf("Preparando la imagen %d de %d…", k, length(idx)))
    d <- tryCatch(http_get_raw(cands[[k]]$url_thumb, timeout = 20), error = function(e) NULL)
    if (is.null(d) || !identical(as.integer(d$status), 200L) || is.null(d$raw) || length(d$raw) > 4.5e6) next
    mt <- switch(img_ext(d$type, cands[[k]]$url_thumb), png = "image/png", gif = "image/gif", webp = "image/webp", "image/jpeg")
    used <- c(used, k); metas[[length(metas) + 1]] <- cands[[k]]
    blocks[[length(blocks) + 1]] <- list(type = "text", text = sprintf("Imagen %d:", length(used)))
    blocks[[length(blocks) + 1]] <- list(type = "image", source = list(type = "base64", media_type = mt, data = base64enc::base64encode(d$raw)))
  }
  if (!length(used)) stop("No se pudieron abrir las imágenes para que Claude las vea. Revise el internet.")
  blocks <- c(blocks, list(list(type = "text", text = prompt_img_review_text(part_title, text, metas))))
  if (is.function(progress)) progress("Claude está mirando las imágenes…")
  ctx <- if (isTRUE(tm$config$include_context)) tm$project_context() else ""
  res <- tm$claude$chat(system = build_system_prompt(tm$config, ctx, refs = FALSE), messages = list(list(role = "user", content = blocks)),
                        max_tokens = 2500)
  tm$save_usage(); bump(tm$claude_trigger)
  js <- extract_json(res$text)
  if (!is.list(js)) stop("Claude no devolvió la revisión en el formato esperado. Intente de nuevo.")
  for (o in js) {
    n <- suppressWarnings(as.integer(o$n %||% NA)); if (is.na(n) || n < 1 || n > length(used)) next
    k <- used[n]
    cands[[k]]$relevancia <- tolower(o$relevancia %||% "")
    cands[[k]]$por_que <- o$por_que %||% ""
    cands[[k]]$pie <- o$pie %||% ""
  }
  cands
}

# ------------------------------------------------------------------ offline stand-ins (tests only)
mock_candidates <- function(fuente, q) {
  base <- list(
    commons = list(c("Palacio Nacional de México, 1930", "Hugo Brehme", "1930", "Public domain"),
                   c("Sesión del Congreso de la Unión", "Secretaría de Cultura", "1985", "CC BY-SA 4.0"),
                   c("Mapa de la República Mexicana", "INEGI", "1980", "CC BY 4.0")),
    openverse = list(c("Cartel electoral de 1988", "Museo Nacional de Historia", "", "CC BY-NC 2.0"),
                     c("Edificio de la Secretaría de Gobernación", "Archivo fotográfico", "", "CC0 1.0 (dominio público)")),
    loc = list(c("Mexico City, Zócalo", "Detroit Publishing Co.", "1905", "Sin restricciones conocidas de publicación (Library of Congress)"),
               c("Political rally in Mexico", "Unknown", "1964", "Derechos por revisar (Library of Congress)")),
    smithsonian = list(c("Mexican campaign poster", "", "1970", "CC0 1.0 (dominio público)")))
  inst <- c(commons = "Wikimedia Commons", openverse = "Museo Nacional de Historia (vía Openverse)",
            loc = "Library of Congress, Prints & Photographs Division", smithsonian = "Smithsonian Institution, NMAH")
  lapply(seq_along(base[[fuente]]), function(i) {
    b <- base[[fuente]][[i]]; u <- sprintf("https://example.org/%s/%d/%s", fuente, i, gsub("\\W+", "_", q))
    uso <- if (grepl("^Derechos por revisar", b[4])) "referencia" else img_uso(b[4])
    img_candidate(fuente, b[1], b[2], b[3], b[4], "https://creativecommons.org/licenses/", uso, u, paste0(u, "/full.png"),
                  sprintf("imgmock/%s_%d.png", fuente, i), 800, 600, inst[[fuente]], "", "Descripción de prueba de la fuente.")
  })
}
mock_image_raw <- function(url) {
  f <- mock_png_file(substr(digest_short(url), 1, 6))
  list(status = 200, raw = readBin(f, "raw", file.info(f)$size), type = "image/png")
}
mock_png_file <- function(seed) {
  d <- file.path(tempdir(), "imgmock"); dir.create(d, showWarnings = FALSE)
  f <- file.path(d, paste0(seed, ".png"))
  if (!file.exists(f) && requireNamespace("png", quietly = TRUE)) {
    set.seed(sum(utf8ToInt(seed)))
    col <- stats::runif(3, 0.3, 0.9)
    a <- array(0, c(300, 400, 3))
    for (k in 1:3) a[, , k] <- outer(seq(0, 1, length.out = 300), seq(0, 1, length.out = 400), function(x, y) (col[k] * (1 - x) + y * 0.4) %% 1)
    png::writePNG(a, f)
  }
  f
}
# Thumbnails used by the mock candidates (served under imgmock/)
mock_setup_thumbs <- function() {
  d <- file.path(tempdir(), "imgmock"); dir.create(d, showWarnings = FALSE)
  for (s in c(paste0("commons_", 1:3), paste0("openverse_", 1:2), paste0("loc_", 1:2), "smithsonian_1")) {
    f <- mock_png_file(s); file.copy(f, file.path(d, paste0(s, ".png")), overwrite = FALSE)
  }
  shiny::addResourcePath("imgmock", d)
}
