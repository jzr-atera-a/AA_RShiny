imagenes_server <- function(id, tm, parent_session) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    setup_common(input, parent_session)
    if (img_mock_on()) mock_setup_thumbs()

    cands <- reactiveVal(list())        # current search results
    searched <- reactiveVal("")         # last search text
    sugg <- reactiveVal(list())         # Claude's suggested searches
    current <- reactiveVal(NULL)        # candidate being saved / image being edited
    sel_part <- reactiveVal(NULL)

    part_guide <- function(key) {
      for (p in c(INTRO_PARTS, CONCL_PARTS)) if (identical(p$key, key)) return(p$guia)
      for (ch in tm$chapters()) if (identical(tm$chapter_key(ch$id), key)) return(paste(ch$descripcion %||% "", CHAPTER_GUIDE))
      "Material de apoyo para los anexos de la tesis."
    }
    part_choices <- function() {
      ps <- tm$thesis_parts()
      g <- vapply(ps, function(p) p$grupo, ""); out <- list()
      for (gr in unique(g)) out[[gr]] <- setNames(vapply(ps[g == gr], function(p) p$key, ""), vapply(ps[g == gr], function(p) p$titulo, ""))
      out
    }
    parte <- reactive(input$parte %||% "")

    output$partSel <- renderUI({
      tm$proj_trigger()
      selectInput(ns("parte"), NULL, choices = part_choices(), selected = isolate(sel_part()) %||% isolate(input$parte), width = "100%")
    })
    # "Buscar imágenes para esta parte" from a writing tab
    observeEvent(tm$nav_request(), {
      r <- tm$nav_request()
      if (!identical(r$tab, "imagenes") || is.null(r$key)) return()
      sel_part(r$key)
      updateSelectInput(session, "parte", selected = r$key)
      updateTabsetPanel(session, "subtabs", selected = "buscar")
    }, ignoreNULL = TRUE)

    output$fuentesUI <- renderUI({
      tm$cfg_trigger()
      has_key <- nzchar(tm$si_key())
      ch <- IMG_FUENTES
      if (!has_key) names(ch)[ch == "smithsonian"] <- "Smithsonian (falta la clave en Administrador)"
      sel <- intersect(unlist(tm$config$img_fuentes %||% c("commons", "openverse", "loc")), ch)
      if (!has_key) sel <- setdiff(sel, "smithsonian")
      checkboxGroupInput(ns("fuentes"), "Buscar en:", choices = ch, selected = sel, width = "100%")
    })

    # ------------------------------------------------------------ Claude suggests searches
    observeEvent(input$suggest, {
      key <- parte(); req(nzchar(key))
      tema <- tm$chosen(); txt <- tm$get_text(key)
      fb <- run_claude(session, tm, function() tm$ask(prompt_img_queries(tm$part_title(key), gsub("<[^>]+>", "", part_guide(key)), txt,
                                                                         if (is.null(tema)) "" else tema$titulo),
                                                      tab = "imagenes", key = key, action = "img_queries", title = "Búsquedas de imágenes",
                                                      max_tokens = 1200, store = FALSE, refs = FALSE, search = FALSE),
                       message = "Claude está pensando qué imágenes buscar…")
      if (is.null(fb)) return()
      js <- extract_json(fb$messages[[2]]$content)
      js <- Filter(function(x) is.list(x) && nzchar(x$es %||% ""), js %||% list())
      if (!length(js)) { showNotification("Claude no propuso búsquedas esta vez. Intente de nuevo o escriba la suya.", type = "warning"); return() }
      sugg(js)
    })
    output$suggestions <- renderUI({
      s <- sugg(); if (!length(s)) return(NULL)
      div(class = "img-sugg",
          div(class = "wm-hint", "Ideas de Claude (toque una para buscarla):"),
          lapply(seq_along(s), function(i) js_btn(paste0(" ", s[[i]]$es), ns("sgEvt"), i, "search", "btn-default img-sugg-btn",
                                                  title = s[[i]]$por_que %||% "", icon_name = "search")))
    })

    # ------------------------------------------------------------ search
    do_search <- function(q, q2 = "") {
      q <- trimws(q %||% "")
      if (!nzchar(q)) { showNotification("Escriba qué quiere buscar, o pida ideas a Claude.", type = "warning"); return() }
      fu <- input$fuentes %||% character()
      if (!length(fu)) { showNotification("Elija al menos un lugar donde buscar.", type = "warning"); return() }
      res <- withProgress(message = "Buscando imágenes con licencia clara…", value = 0.2, {
        prog <- function(m) setProgress(detail = m)
        out <- search_images(q, fu, tm$si_key(), isTRUE(tm$config$img_ugc), per = 8, progress = prog)
        if (nzchar(q2) && !identical(tolower(q2), tolower(q))) {
          out2 <- search_images(q2, fu, tm$si_key(), isTRUE(tm$config$img_ugc), per = 6, progress = prog)
          have <- vapply(out, function(x) x$url_imagen, "")
          out <- c(out, Filter(function(x) !(x$url_imagen %in% have), out2))
        }
        setProgress(1); out
      })
      searched(q); cands(res)
      tm$log("Imágenes: búsqueda «", q, "» → ", length(res), " resultado(s)")
      if (!length(res)) showNotification("No se encontraron imágenes con licencia clara. Pruebe con otras palabras, más generales o en inglés.", type = "warning", duration = 8)
    }
    observeEvent(input$search, do_search(input$q))
    observeEvent(input$sgEvt, {
      s <- sugg()[[as.integer(input$sgEvt$id)]]; req(s)
      updateTextInput(session, "q", value = s$es)
      do_search(s$es, s$en %||% "")
    })

    # ------------------------------------------------------------ Claude reviews the results (vision)
    output$resBar <- renderUI({
      cs <- cands()
      if (!length(cs)) return(NULL)
      reviewed <- sum(vapply(cs, function(c) nzchar(c$relevancia), logical(1)))
      div(class = "img-resbar",
          span(class = "img-count", sprintf("%d imágenes para «%s»", length(cs), searched())),
          if (reviewed < length(cs)) actionButton(ns("review"), "Que Claude las revise y proponga el pie", class = "btn-success", icon = icon("eye"))
          else span(class = "status-ok", icon("check"), " Revisadas por Claude"))
    })
    observeEvent(input$review, {
      cs <- cands(); req(length(cs))
      key <- parte()
      todo <- which(!vapply(cs, function(c) nzchar(c$relevancia), logical(1)))
      res <- run_claude(session, tm, function() img_review_with_claude(tm, cs[todo], tm$part_title(key), tm$get_text(key),
                                                                         progress = function(m) setProgress(detail = m)),
                        message = "Claude está mirando las imágenes…")
      if (is.null(res)) return()
      cs[todo] <- res
      ord <- order(match(vapply(cs, function(c) c$relevancia, ""), c("alta", "media", "", "baja")))
      cands(cs[ord])
    })

    rel_label <- c(alta = "⭐ Muy útil", media = "Puede servir", baja = "Poco relacionada")
    output$results <- renderUI({
      cs <- cands()
      if (!length(cs)) return(div(class = "empty-state", icon("images"), p("Elija la parte de su tesis, pida ideas a Claude o escriba qué busca, y presione “Buscar imágenes”.")))
      div(class = "img-grid", lapply(cs, function(c) {
        div(class = paste("img-card", if (identical(c$relevancia, "baja")) "img-low", if (isTRUE(c$guardada)) "img-saved"),
            div(class = "img-thumb", tags$img(src = c$url_thumb, loading = "lazy", alt = c$titulo, referrerpolicy = "no-referrer")),
            div(class = "img-body",
                if (nzchar(c$relevancia)) span(class = paste0("rel rel-", c$relevancia), rel_label[[c$relevancia]] %||% c$relevancia),
                div(class = "img-title", c$titulo),
                div(class = "img-meta", icon("user"), " ", c$autor, if (nzchar(c$anio)) paste0(" · ", c$anio)),
                div(class = "img-meta", icon("university"), " ", c$institucion),
                span(class = paste0("lic lic-", IMG_USO_COLOR[[c$uso]]), c$licencia),
                div(class = "lic-use", IMG_USOS[[c$uso]]),
                if (nzchar(c$por_que)) div(class = "img-why", icon("robot"), " ", c$por_que),
                div(class = "img-actions",
                    if (isTRUE(c$guardada)) span(class = "status-ok", icon("check"), " Guardada")
                    else js_btn(if (c$uso == "referencia") " Guardar como referencia" else " Guardar en mi tesis", ns("cEvt"), c$cid, "save", "btn-success", icon_name = "plus"),
                    js_btn(" Ver grande", ns("cEvt"), c$cid, "zoom", "btn-default", icon_name = "search-plus"),
                    tags$a(class = "btn btn-default", href = c$url_pagina, target = "_blank", rel = "noopener", icon("external-link-alt"), " Fuente"))))
      }))
    })

    find_cand <- function(cid) { cs <- cands(); i <- which(vapply(cs, function(c) c$cid, "") == cid); if (length(i)) cs[[i[1]]] else NULL }
    save_form <- function(c) {
      showModal(modalDialog(title = tagList(icon("plus"), " Guardar en mi tesis"), size = "l", easyClose = TRUE,
        fluidRow(
          column(5, tags$img(class = "img-modal-thumb", src = c$url_thumb, referrerpolicy = "no-referrer"),
                 div(class = "img-meta", tags$b(c$titulo)), div(class = "img-meta", c$autor, if (nzchar(c$anio)) paste0(" · ", c$anio)),
                 div(class = "img-meta", c$institucion), span(class = paste0("lic lic-", IMG_USO_COLOR[[c$uso]]), c$licencia)),
          column(7,
            selectInput(ns("sv_parte"), "¿En qué parte de la tesis va?", choices = part_choices(), selected = parte(), width = "100%"),
            textAreaInput(ns("sv_pie"), "Pie de figura:", value = if (nzchar(c$pie)) c$pie else c$titulo, rows = 3, width = "100%"),
            div(class = "wm-hint", "Revíselo: debe decir lo que se ve. El crédito (autor, fuente y licencia) se agrega solo."),
            textInput(ns("sv_nota"), "¿Para qué la uso? (opcional)", width = "100%", placeholder = "p. ej. Para mostrar la sede del Ejecutivo en 1980"),
            switch(c$uso,
              referencia = div(class = "places-pending", icon("exclamation-triangle"), " Esta imagen tiene derechos: ", tags$b("no se descargará"),
                               ". Quedará en su tesis como figura citada, con su enlace."),
              nc = div(class = "info-box-tpl", icon("info-circle"), " Licencia no comercial: una tesis puede usarla dando crédito. Si dice ND, no la recorte ni la modifique."),
              div(class = "info-box-tpl", icon("check"), " Se descargará a su carpeta de trabajo con su crédito y su referencia Harvard.")))),
        footer = tagList(modalButton("Cancelar"), actionButton(ns("svOk"), "Guardar", class = "btn-success btn-big", icon = icon("save")))))
    }
    observeEvent(input$cEvt, {
      c <- find_cand(input$cEvt$id); req(c)
      current(c$cid)
      if (identical(input$cEvt$action, "save")) return(save_form(c))
      showModal(modalDialog(title = c$titulo, size = "l", easyClose = TRUE,
        div(class = "zoom-body",
            tags$img(class = "zoom-img", src = if (nzchar(c$url_imagen) && !img_mock_on()) c$url_imagen else c$url_thumb, referrerpolicy = "no-referrer"),
            div(class = "img-credit", tags$b("Crédito: "), c$credito),
            div(class = "img-meta", span(class = paste0("lic lic-", IMG_USO_COLOR[[c$uso]]), c$licencia), " ", IMG_USOS[[c$uso]],
                if (nzchar(c$licencia_url)) tags$a(href = c$licencia_url, target = "_blank", " (ver la licencia)")),
            if (nzchar(c$descripcion)) div(class = "img-desc", c$descripcion)),
        footer = tagList(tags$a(class = "btn btn-default", href = c$url_pagina, target = "_blank", icon("external-link-alt"), " Ver en la fuente"),
                         if (!isTRUE(c$guardada)) actionButton(ns("zoomSave"), "Guardar en mi tesis", class = "btn-success", icon = icon("plus")),
                         modalButton("Cerrar"))))
    })
    observeEvent(input$zoomSave, { c <- find_cand(current()); req(c); save_form(c) })

    observeEvent(input$svOk, {
      c <- find_cand(current()); req(c)
      pt <- input$sv_parte %||% parte()
      id <- withProgress(message = if (c$uso == "referencia") "Guardando la referencia…" else "Descargando la imagen a su carpeta…", value = 0.4,
        tryCatch(tm$img$add(c, pt, pie = input$sv_pie, nota = trimws(input$sv_nota %||% ""), consulta = searched()),
                 error = function(e) { showNotification(conditionMessage(e), type = "error", duration = 10); NULL }))
      if (is.null(id)) return()
      removeModal()
      cs <- cands(); for (i in seq_along(cs)) if (identical(cs[[i]]$cid, c$cid)) cs[[i]]$guardada <- TRUE
      cands(cs)
      r <- tm$img$numbered(); r <- r[r$id == id, ]
      showNotification(sprintf("✔ Guardada como Figura %s en «%s». También quedó su referencia Harvard y un apunte en su biblioteca.",
                               r$numero %||% "", tm$part_title(pt)), type = "message", duration = 8)
    })

    # ------------------------------------------------------------ my images
    output$mineStats <- renderUI({
      tm$img_trigger()
      r <- tm$img$numbered()
      div(class = "stat-row",
          stat_tile("Imágenes guardadas", nrow(r), NULL, "purple"),
          stat_tile("Figuras en la tesis", sum(!is.na(r$numero)), "Con número de figura", "green"),
          stat_tile("Partes con imágenes", length(unique(r$parte[!is.na(r$numero)])), NULL, "orange"),
          stat_tile("Solo citadas", sum(r$uso == "referencia"), "Tienen derechos: no se descargaron", ""))
    })
    output$mine <- renderUI({
      tm$img_trigger(); tm$proj_trigger()
      r <- tm$img$numbered()
      if (!nrow(r)) return(div(class = "empty-state", icon("images"), p("Todavía no ha guardado imágenes. Empiece en “1. Buscar imágenes”.")))
      partes <- unique(r$parte)
      tagList(lapply(partes, function(pk) {
        rr <- r[r$parte == pk, , drop = FALSE]
        div(class = "img-part",
            h4(class = "img-part-title", icon("bookmark"), " ", tm$part_title(pk),
               if (nzchar(tm$tab_of_key(pk))) js_btn(" Ir a esta parte", ns("mEvt"), pk, "gopart", "btn-default btn-sm", icon_name = "arrow-right")),
            lapply(seq_len(nrow(rr)), function(i) {
              x <- rr[i, ]
              div(class = "img-row",
                  div(class = "img-row-thumb", if (nzchar(x$archivo)) tags$img(src = tm$img$src(x), alt = x$pie) else div(class = "fig-ref", icon("link"), " Solo se cita")),
                  div(class = "img-row-body",
                      div(class = "img-row-fig", if (is.na(x$numero)) "Sin número (no está en una parte de la tesis)" else sprintf("Figura %d", x$numero)),
                      div(class = "img-row-pie", x$pie),
                      div(class = "img-meta", tags$b("Crédito: "), x$credito),
                      span(class = paste0("lic lic-", IMG_USO_COLOR[[x$uso]] %||% "gray"), x$licencia),
                      div(class = "ref-text", md_inline(x$harvard)),
                      if (nzchar(x$nota)) div(class = "wm-hint", icon("sticky-note"), " ", x$nota),
                      div(class = "img-actions",
                          js_btn(" Editar pie o parte", ns("mEvt"), x$id, "edit", "btn-primary", icon_name = "pen"),
                          js_btn("", ns("mEvt"), x$id, "up", "btn-default", title = "Subir", icon_name = "arrow-up"),
                          js_btn("", ns("mEvt"), x$id, "down", "btn-default", title = "Bajar", icon_name = "arrow-down"),
                          tags$a(class = "btn btn-default", href = x$url_pagina, target = "_blank", icon("external-link-alt"), " Fuente"),
                          js_btn(" Quitar", ns("mEvt"), x$id, "delete", "btn-default fb-del", icon_name = "trash"))))
            }))
      }))
    })
    observeEvent(input$mEvt, {
      e <- input$mEvt
      if (identical(e$action, "gopart")) {
        tab <- tm$tab_of_key(e$id); go_to_tab(parent_session, tab)
        tm$nav_request(list(tab = tab, key = e$id, n = Sys.time())); return()
      }
      x <- tm$img$get(e$id); req(nrow(x))
      current(x$id)
      if (e$action %in% c("up", "down")) return(tm$img$move(x$id, e$action))
      if (identical(e$action, "delete")) {
        return(showModal(modalDialog(title = "¿Quitar esta imagen?",
          p("Se quita de su tesis, de su biblioteca y se borra el archivo descargado. Puede volver a buscarla después."),
          footer = tagList(modalButton("Cancelar"), actionButton(ns("delOk"), "Sí, quitar", class = "btn-danger")), easyClose = TRUE)))
      }
      showModal(modalDialog(title = "Editar la imagen", size = "m", easyClose = TRUE,
        selectInput(ns("ed_parte"), "Parte de la tesis:", choices = part_choices(), selected = x$parte, width = "100%"),
        textAreaInput(ns("ed_pie"), "Pie de figura:", value = x$pie, rows = 3, width = "100%"),
        textInput(ns("ed_nota"), "¿Para qué la uso?", value = x$nota, width = "100%"),
        footer = tagList(modalButton("Cancelar"), actionButton(ns("edOk"), "Guardar", class = "btn-success", icon = icon("save")))))
    })
    observeEvent(input$edOk, {
      x <- tm$img$get(current()); req(nrow(x))
      np <- input$ed_parte %||% x$parte
      orden <- if (!identical(np, x$parte)) max(c(0, suppressWarnings(as.numeric(tm$img$rows$orden[tm$img$rows$parte == np]))), na.rm = TRUE) + 1 else x$orden
      tm$img$update(x$id, parte = np, pie = trimws(input$ed_pie %||% x$pie), nota = trimws(input$ed_nota %||% ""), orden = orden)
      removeModal(); showNotification("✔ Imagen actualizada", type = "message")
    })
    observeEvent(input$delOk, { removeModal(); tm$img$delete(current()); showNotification("Imagen quitada.", type = "message") })
  })
}
