admin_settings_server <- function(id, tm, parent_session) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    setup_common(input, parent_session)
    unlocked <- reactiveVal(FALSE)
    pending_path <- reactiveVal(NULL)
    pending_backup <- reactiveVal(NULL)
    exported <- reactiveVal(NULL)

    volumes <- get_volume_roots()
    shinyFiles::shinyDirChoose(input, "workDir", roots = volumes, session = session)
    shinyFiles::shinyDirChoose(input, "impDir", roots = volumes, session = session)
    shinyFiles::shinyDirChoose(input, "repDir", roots = volumes, session = session)
    imp_found <- reactiveVal(NULL)

    # ------------------------------------------------------------ lock screen
    locked_ui <- function() {
      fluidRow(column(12, box(
        title = "Acceso del administrador", status = "primary", solidHeader = TRUE, width = NULL,
        div(class = "lock-box",
            h3("🔒 Esta sección es solo para el administrador"),
            passwordInput(ns("code"), "Escriba el código de administrador:", width = "100%"),
            actionButton(ns("unlock"), "Entrar", class = "btn-primary btn-big", style = "width: 100%;"))
      )))
    }

    admin_ui <- function() {
      cfg <- tm$config
      tagList(
        div(class = "admin-topbar",
            span(icon("unlock"), " Sección de administrador abierta"),
            actionButton(ns("lock"), "Bloquear Administrador", class = "btn-danger", icon = icon("lock"))),
        box(title = tagList(icon("robot"), " Conexión con Claude"), status = "primary", solidHeader = TRUE, width = 12,
            collapsible = TRUE, collapsed = tm$claude$connected,
            p(class = "wm-hint", "La usuaria no ve esta sección: aquí se escribe la clave una sola vez y se eligen el modelo y los límites."),
            claude_api_ui("claude_api", tm$config)),
        box(title = tagList(icon("chart-line"), " 7. Reporte de avance de la tesis (para el administrador)"), status = "success",
            solidHeader = TRUE, width = 12, collapsible = TRUE,
            p(class = "wm-hint", "Un reporte objetivo con fecha: avance, palabras, días y tiempo de trabajo, partes escritas, fuentes y uso de Claude. ",
              "No evalúa la calidad del texto. Se guarda en la carpeta de trabajo y en Google Drive."),
            fluidRow(
              column(4, selectInput(ns("repPer"), "Periodo del reporte:", choices = REP_PERIODOS, selected = "ultimo", width = "100%")),
              column(4, actionButton(ns("repVer"), "Ver reporte", class = "btn-primary btn-big", icon = icon("eye"), style = "width: 100%; margin-top: 24px;")),
              column(4, actionButton(ns("repGuardar"), "Guardar reporte en Google Drive", class = "btn-success btn-big", icon = icon("cloud-upload-alt"),
                                     style = "width: 100%; margin-top: 24px; white-space: normal;"))),
            uiOutput(ns("repEstado")),
            uiOutput(ns("repOut")),
            tags$details(class = "rep-config", open = if (!nzchar(cfg$reporte_drive_carpeta %||% "") && !identical(cfg$reporte_drive_modo, "api")) NA else NULL,
              tags$summary(tags$b("Dónde se guarda en Google Drive")),
              radioButtons(ns("repModo"), NULL, width = "100%", selected = cfg$reporte_drive_modo %||% "carpeta",
                           choices = c("Carpeta de Google Drive en esta computadora (recomendado: Google Drive para escritorio la sube sola)" = "carpeta",
                                       "Subir directo con una cuenta de Google (la primera vez se abre el navegador para iniciar sesión)" = "api")),
              conditionalPanel("input.repModo == 'carpeta'", ns = ns,
                fluidRow(
                  column(6, textInput(ns("repCarpeta"), "Carpeta de Google Drive:", value = cfg$reporte_drive_carpeta %||% "", width = "100%",
                                      placeholder = "p. ej. G:/Mi unidad")),
                  column(3, shinyFiles::shinyDirButton(ns("repDir"), "Elegir carpeta…", "Seleccione su carpeta de Google Drive",
                                                       class = "btn-default", style = "width: 100%; margin-top: 24px;", icon = icon("folder-open"))),
                  column(3, actionButton(ns("repDetect"), "Buscar Google Drive", class = "btn-default", icon = icon("search"),
                                         style = "width: 100%; margin-top: 24px;"))),
                div(class = "wm-hint", HTML(paste0("Dentro de esa carpeta se crea <b>", REP_DRIVE_SUB, "</b>. Si no tiene Google Drive para escritorio, ",
                                                   "se descarga en drive.google.com/drive/download.")))),
              conditionalPanel("input.repModo == 'api'", ns = ns,
                textInput(ns("repEmail"), "Cuenta de Google:", value = cfg$reporte_drive_email %||% "", width = "100%", placeholder = "nombre@gmail.com"),
                div(class = "wm-hint", "Necesita el paquete googledrive. La autorización queda guardada solo en esta computadora (data/.gargle).")),
              checkboxInput(ns("repAuto"), HTML("<b>Guardar un reporte cada semana</b>, automáticamente, al abrir la app"), isTRUE(cfg$reporte_auto)),
              actionButton(ns("repSaveCfg"), "Guardar destino", class = "btn-primary", icon = icon("save"))),
            h4("Reportes guardados"),
            uiOutput(ns("repLista"))),
        fluidRow(
          column(7,
            box(title = "1. Carpeta de trabajo: dónde se guarda todo", status = "primary", solidHeader = TRUE, width = NULL,
                p("Elija la carpeta donde la app irá guardando la tesis mientras la persona escribe: ideas, bosquejo, textos, comentarios de Claude, versiones y respaldos."),
                uiOutput(ns("workStatus")),
                br(),
                fluidRow(
                  column(6, shinyFiles::shinyDirButton(ns("workDir"), "Elegir carpeta…", "Seleccione la carpeta de trabajo de la tesis",
                                                       class = "btn-info btn-big", style = "width: 100%;", icon = icon("folder-open"))),
                  column(6, actionButton(ns("openFolder"), "Abrir la carpeta", class = "btn-default btn-big", style = "width: 100%;", icon = icon("external-link-alt")))),
                tags$details(style = "margin-top: 10px;",
                  tags$summary(style = "cursor: pointer; font-size: 16px; color: #667eea;", "…o escriba / pegue la ruta de la carpeta"),
                  br(),
                  textInput(ns("workPath"), NULL, value = cfg$work_folder %||% "", width = "100%",
                            placeholder = "p. ej. C:/Users/Luz/Documents/Mi tesis"),
                  actionButton(ns("useTyped"), "Usar esta ruta", class = "btn-primary admin-btn")),
                div(class = "reference-box",
                    h4(style = "margin-top:0; color:#4f46e5;", "🗂 Qué hay dentro de la carpeta"),
                    tags$ul(
                      tags$li(tags$code("proyecto.json"), " – todo el trabajo (se actualiza cada vez que se guarda)"),
                      tags$li(tags$code("textos/"), " – copia legible de cada parte (.md, se abre con cualquier editor)"),
                      tags$li(tags$code("retroalimentacion/"), " – cada respuesta de Claude"),
                      tags$li(tags$code("versiones/"), " – versiones guardadas de cada parte"),
                      tags$li(tags$code("respaldos/"), " – una copia automática al día"),
                      tags$li(tags$code("exportar/"), " – la tesis completa en Word, HTML y Markdown")))),
            box(title = "2. Datos de la tesis", status = "primary", solidHeader = TRUE, width = NULL,
                fluidRow(
                  column(6, textInput(ns("author"), "Nombre de quien escribe la tesis:", value = cfg$author_name, width = "100%")),
                  column(6, textInput(ns("generacion"), "Generación (años en la IBERO):", value = cfg$generacion, width = "100%",
                                      placeholder = "p. ej. 1977–1981"))),
                textInput(ns("grado"), "Título que se obtiene:", value = cfg$titulo_grado, width = "100%"),
                textInput(ns("universidad"), "Universidad:", value = cfg$universidad, width = "100%"),
                selectInput(ns("citation"), "Estilo de citas:", width = "100%",
                            choices = c("Harvard", "APA 7.ª edición", "Chicago (autor-fecha)", "MLA"), selected = cfg$citation_style)),
            box(title = "3. Cómo da Claude sus comentarios", status = "primary", solidHeader = TRUE, width = NULL,
                radioButtons(ns("fbStyle"), "Estilo de retroalimentación:", choices = FEEDBACK_STYLES, selected = cfg$feedback_style),
                checkboxInput(ns("context"), "Mandar a Claude el tema y el bosquejo con cada pregunta (recomendado)", isTRUE(cfg$include_context)),
                checkboxInput(ns("webSearch"), HTML("<b>Búsqueda web de Claude</b>: que busque y confirme las fuentes antes de citarlas (recomendado; cuesta aprox. 1 centavo de dólar por búsqueda)"),
                              !identical(cfg$web_search, FALSE)),
                sliderInput(ns("maxSearches"), "Máximo de búsquedas por respuesta:", min = 1, max = 10, value = cfg$max_searches %||% 5, step = 1, width = "100%"),
                div(class = "wm-hint", "Las citas siempre se piden en estilo Harvard y la app comprueba cada fuente (Open Library, Google Books, Crossref y el enlace). Las que no puede comprobar quedan marcadas ⚠."),
                textAreaInput(ns("extra"), "Indicaciones adicionales para Claude (opcional):", value = cfg$extra_instructions %||% "",
                              rows = 3, width = "100%",
                              placeholder = "p. ej. Mi asesora pide capítulos de no más de 25 páginas. Recuérdame citar el DOF.")),
            box(title = "4. Metas, guardado y tamaño de letra", status = "primary", solidHeader = TRUE, width = NULL,
                fluidRow(
                  column(6, numericInput(ns("chTarget"), "Meta de palabras por capítulo:", value = cfg$chapter_target, min = 500, step = 500, width = "100%")),
                  column(6, numericInput(ns("autosave"), "Guardar solito después de (segundos sin escribir):", value = cfg$autosave_secs, min = 1, max = 30, width = "100%"))),
                sliderInput(ns("fontScale"), "Tamaño de toda la pantalla:", min = 80, max = 150, step = 5, value = cfg$font_scale, post = " %", width = "100%"),
                div(class = "wm-hint", "Se aplica al momento; se recuerda para la próxima vez. La usuaria también puede cambiarlo con A− / A+ arriba.")),
            box(title = "5. Motivación y facilidad de uso", status = "primary", solidHeader = TRUE, width = NULL,
                fluidRow(
                  column(6, textInput(ns("nombreCorto"), "¿Cómo le gusta que la llamen?", value = cfg$nombre_corto %||% "", width = "100%",
                                      placeholder = "p. ej. Luz María")),
                  column(3, numericInput(ns("metaPal"), "Meta diaria (palabras):", value = cfg$meta_palabras %||% 150, min = 20, step = 25, width = "100%")),
                  column(3, numericInput(ns("metaMin"), "…o minutos:", value = cfg$meta_minutos %||% 20, min = 5, step = 5, width = "100%"))),
                checkboxInput(ns("bienvenida"), HTML("<b>Ventana de bienvenida</b> al abrir: «Continuar donde me quedé», meta del día y logros"), !identical(cfg$bienvenida, FALSE)),
                checkboxInput(ns("sencillo"), HTML("<b>Modo sencillo</b>: menos botones, letra más grande y más contraste (las opciones avanzadas se ven aquí, en Administrador)"),
                              !identical(cfg$modo_sencillo, FALSE)),
                checkboxInput(ns("tutor"), HTML("<b>Claude como tutor cálido</b>: reconoce su avance y le pregunta por lo que ella vivió"), !identical(cfg$tutor_calido, FALSE)),
                tags$b("Familia que recibe el avance semanal"),
                fluidRow(
                  column(4, textInput(ns("famNombre"), "Nombre:", value = cfg$familia_nombre %||% "", width = "100%", placeholder = "Paco")),
                  column(4, textInput(ns("famEmail"), "Correo:", value = cfg$familia_email %||% "", width = "100%")),
                  column(4, textInput(ns("famWa"), "WhatsApp (con lada):", value = cfg$familia_whatsapp %||% "", width = "100%", placeholder = "52 55 1234 5678"))),
                div(class = "wm-hint", "El dictado por voz funciona en Google Chrome o Microsoft Edge. Conviene abrir la app con uno de ellos.")),
            box(title = "6. Imágenes para la tesis", status = "primary", solidHeader = TRUE, width = NULL,
                checkboxGroupInput(ns("imgFuentes"), "Fuentes que se usan por omisión:", choices = IMG_FUENTES,
                                   selected = unlist(cfg$img_fuentes %||% c("commons", "openverse", "loc")), width = "100%"),
                checkboxInput(ns("imgUgc"), "Incluir también fotos subidas por particulares en Openverse (Flickr y otras; son menos confiables)", isTRUE(cfg$img_ugc)),
                passwordInput(ns("siKey"), "Clave del Smithsonian (api.data.gov):", width = "100%",
                              placeholder = if (nzchar(tm$si_key())) "(ya hay una clave guardada)" else "Pegue aquí su clave gratuita"),
                actionButton(ns("saveSiKey"), "Guardar clave del Smithsonian", class = "btn-primary admin-btn", icon = icon("key")),
                actionButton(ns("testImg"), "Probar las fuentes de imágenes", class = "btn-default admin-btn", icon = icon("stethoscope")),
                uiOutput(ns("testImgOut")),
                div(class = "wm-hint", HTML("La clave se pide gratis en <b>api.data.gov/signup</b> y se guarda solo en esta computadora (data/.si_key)."))),
            actionButton(ns("saveCfg"), "Guardar ajustes", class = "btn-success btn-big", icon = icon("save"), style = "width: 100%; margin-bottom: 20px;")
          ),
          column(5,
            box(title = tagList(icon("file-word"), " La tesis completa"), status = "success", solidHeader = TRUE, width = NULL,
                p("Arma un solo documento con portada, introducción, capítulos, conclusiones y bibliografía. Se guarda en la carpeta ", tags$code("exportar/"), "."),
                actionButton(ns("export"), "Armar la tesis completa", class = "btn-success btn-big", icon = icon("cogs"), style = "width: 100%;"),
                uiOutput(ns("exportLinks"))),
            box(title = tagList(icon("life-ring"), " Respaldos"), status = "primary", solidHeader = TRUE, width = NULL,
                p("La app hace una copia automática al día. También puede hacer una ahora:"),
                actionButton(ns("backup"), "Hacer respaldo ahora", class = "btn-primary btn-big", icon = icon("copy"), style = "width: 100%;"),
                br(), br(),
                uiOutput(ns("backups"))),
            box(title = tagList(icon("file-import"), " Traer datos de una versión anterior"), status = "warning", solidHeader = TRUE, width = NULL,
                p("Para pasar el trabajo de otra copia de la app (o de otra computadora): elija la carpeta de esa app, su carpeta ",
                  tags$code("data"), " o su carpeta de trabajo."),
                shinyFiles::shinyDirButton(ns("impDir"), "Elegir la carpeta de la otra versión…", "Seleccione la carpeta de la versión anterior",
                                           class = "btn-info btn-big", style = "width: 100%; white-space: normal;", icon = icon("folder-open")),
                tags$details(style = "margin-top: 8px;", tags$summary(style = "cursor: pointer; color: #667eea;", "…o escriba la ruta"),
                  textInput(ns("impPath"), NULL, width = "100%"), actionButton(ns("impTyped"), "Revisar esa carpeta", class = "btn-primary admin-btn")),
                div(class = "wm-hint", sprintf("Esta app es la versión %s. Las instrucciones completas están en DATOS_Y_MIGRACION.md.", APP_VERSION))),
            box(title = tagList(icon("key"), " Código de administrador"), status = "primary", solidHeader = TRUE, width = NULL, collapsible = TRUE, collapsed = TRUE,
                passwordInput(ns("newCode1"), "Código nuevo:", width = "100%"),
                passwordInput(ns("newCode2"), "Repita el código nuevo:", width = "100%"),
                actionButton(ns("saveCode"), "Cambiar código", class = "btn-primary admin-btn", style = "width: 100%;")),
            box(title = "Resumen del proyecto", status = "info", solidHeader = TRUE, width = NULL, collapsible = TRUE,
                tableOutput(ns("summary")))
          )
        )
      )
    }

    output$panel <- renderUI(if (unlocked()) admin_ui() else locked_ui())

    observeEvent(input$unlock, {
      if (identical(trimws(input$code %||% ""), tm$admin_code())) {
        unlocked(TRUE); showNotification("Sección de administrador abierta", type = "message")
      } else {
        updateTextInput(session, "code", value = ""); showNotification("Código incorrecto", type = "error")
      }
    })
    observeEvent(input$lock, { unlocked(FALSE); showNotification("🔒 Administrador bloqueado", type = "message") })

    # ------------------------------------------------------------ work folder
    output$workStatus <- renderUI({
      tm$cfg_trigger(); tm$proj_trigger()
      wf <- tm$config$work_folder %||% ""
      tagList(
        tags$b("Carpeta de trabajo actual:"),
        div(class = "folder-path", tm$work_dir()),
        div(style = "margin-top: 8px;",
            if (!nzchar(wf)) span(class = "status-bad", "⚠ Se está usando la carpeta interna de la app. Conviene elegir una carpeta propia (por ejemplo en Documentos).")
            else if (tm$work_dir_ok()) span(class = "status-ok", "✔ Carpeta encontrada")
            else span(class = "status-bad", "✖ La carpeta elegida no está disponible; se usa la carpeta interna."),
            br(), sprintf("Último guardado: %s", fmt_fecha(tm$project$updated))))
    })

    propose_folder <- function(path) {
      path <- trimws(path)
      if (!nzchar(path) || !dir.exists(path)) { showNotification("Esa carpeta no existe.", type = "error"); return() }
      path <- normalizePath(path, winslash = "/")
      if (identical(path, normalizePath(tm$work_dir(), winslash = "/"))) { showNotification("Esa ya es la carpeta de trabajo.", type = "message"); return() }
      pending_path(path)
      has_project <- file.exists(file.path(path, "proyecto.json"))
      showModal(modalDialog(
        title = "¿Usar esta carpeta de trabajo?",
        div(class = "folder-path", path), br(),
        if (has_project) div(class = "big-message",
          p("En esta carpeta ", tags$b("ya hay una tesis guardada"), "."),
          p("Si la abre, la app mostrará ese trabajo. El trabajo actual se queda donde está.")) else
          div(class = "big-message", p("La app copiará ahí todo el trabajo actual y desde ahora guardará en esa carpeta.")),
        footer = tagList(modalButton("Cancelar"),
                         if (has_project) actionButton(ns("folderOpen"), "Abrir la tesis de esa carpeta", class = "btn-primary")
                         else actionButton(ns("folderCopy"), "Sí, guardar ahí mi trabajo", class = "btn-success")),
        easyClose = TRUE))
    }
    observeEvent(input$workDir, {
      if (is.integer(input$workDir)) return()
      path <- shinyFiles::parseDirPath(volumes, input$workDir)
      if (length(path)) propose_folder(as.character(path))
    })
    observeEvent(input$useTyped, propose_folder(input$workPath))
    observeEvent(input$folderCopy, {
      removeModal()
      tryCatch({ tm$set_work_folder(pending_path(), "copy"); showNotification("✔ Desde ahora todo se guarda en la nueva carpeta.", type = "message", duration = 6) },
               error = function(e) showNotification(paste("No se pudo usar la carpeta:", conditionMessage(e)), type = "error", duration = 10))
      updateTextInput(session, "workPath", value = tm$config$work_folder)
    })
    observeEvent(input$folderOpen, {
      removeModal()
      tryCatch({ tm$set_work_folder(pending_path(), "open"); showNotification("✔ Se abrió la tesis de esa carpeta.", type = "message", duration = 6) },
               error = function(e) showNotification(paste("No se pudo abrir:", conditionMessage(e)), type = "error", duration = 10))
      updateTextInput(session, "workPath", value = tm$config$work_folder)
    })
    observeEvent(input$openFolder, {
      ok <- open_in_file_manager(tm$work_dir())
      if (!ok) showNotification(paste("Ábrala desde el explorador de archivos:", tm$work_dir()), type = "warning", duration = 10)
    })

    # ------------------------------------------------------------ import from another version
    propose_import <- function(path) {
      path <- trimws(path %||% "")
      if (!nzchar(path) || !dir.exists(path)) { showNotification("Esa carpeta no existe.", type = "error"); return() }
      f <- tm$find_import(path)
      if (is.null(f)) { showNotification("En esa carpeta no encontré datos de Mi Tesis (proyecto.json o biblioteca).", type = "error", duration = 8); return() }
      if (identical(f$dir, normalizePath(tm$work_dir(), winslash = "/"))) { showNotification("Esa es la carpeta que ya está usando.", type = "warning"); return() }
      imp_found(f); s <- f$resumen
      showModal(modalDialog(title = "Datos encontrados", size = "l", easyClose = TRUE,
        div(class = "folder-path", f$dir), br(),
        tags$table(class = "table table-striped", tags$tbody(
          tags$tr(tags$td("Versión de la app"), tags$td(tags$b(s$version))),
          tags$tr(tags$td("Último guardado"), tags$td(fmt_fecha(s$guardado))),
          tags$tr(tags$td("Ideas"), tags$td(s$ideas)), tags$tr(tags$td("Capítulos en el bosquejo"), tags$td(s$capitulos)),
          tags$tr(tags$td("Palabras escritas"), tags$td(fmt_int(s$palabras))),
          tags$tr(tags$td("Comentarios de Claude"), tags$td(s$comentarios)),
          tags$tr(tags$td("Apuntes de la biblioteca"), tags$td(s$apuntes)), tags$tr(tags$td("Referencias"), tags$td(s$referencias)),
          tags$tr(tags$td("Imágenes de la tesis"), tags$td(s$imagenes %||% 0)))),
        radioButtons(ns("impMode"), "¿Qué hacer?", selected = "merge", width = "100%",
          choices = c("Sumar a lo que ya tengo aquí (recomendado): agrega lo que falta y no borra nada. Si un texto existe en los dos lados, el importado queda como versión." = "merge",
                      "Reemplazar todo lo de aquí con esos datos (antes se hace un respaldo)" = "replace")),
        footer = tagList(modalButton("Cancelar"), actionButton(ns("impOk"), "Traer los datos", class = "btn-success", icon = icon("file-import")))))
    }
    observeEvent(input$impDir, {
      if (is.integer(input$impDir)) return()
      path <- shinyFiles::parseDirPath(volumes, input$impDir)
      if (length(path)) propose_import(as.character(path))
    })
    observeEvent(input$impTyped, propose_import(input$impPath))
    observeEvent(input$impOk, {
      removeModal()
      n <- tryCatch(withProgress(message = "Trayendo los datos…", value = 0.5, tm$import_from(imp_found(), input$impMode)),
                    error = function(e) { showNotification(paste("No se pudo importar:", conditionMessage(e)), type = "error", duration = 10); NULL })
      if (is.null(n)) return()
      showModal(modalDialog(title = "✔ Datos importados",
        tags$ul(class = "guide-list", tags$li(sprintf("%d idea(s)", n$ideas)), tags$li(sprintf("%d texto(s) de la tesis", n$textos)),
                if (n$versiones) tags$li(sprintf("%d texto(s) guardados como versión (ya había texto aquí; véalos en “Ver versiones anteriores”)", n$versiones)),
                tags$li(sprintf("%d comentario(s) de Claude", n$comentarios)), tags$li(sprintf("%d apunte(s) de la biblioteca", n$apuntes)),
                tags$li(sprintf("%d referencia(s)", n$referencias)), tags$li(sprintf("%d imagen(es)", n$imagenes %||% 0))),
        p("Antes de importar se hizo un respaldo (Administrador → Respaldos)."), footer = modalButton("Cerrar"), easyClose = TRUE))
    })

    # ------------------------------------------------------------ settings
    observeEvent(input$fontScale, ignoreInit = TRUE, {
      session$sendCustomMessage("set-zoom", list(zoom = input$fontScale / 100))
    })
    observeEvent(input$saveCfg, {
      tm$set_config(author_name = trimws(input$author), generacion = trimws(input$generacion),
                    titulo_grado = trimws(input$grado), universidad = trimws(input$universidad),
                    citation_style = input$citation, feedback_style = input$fbStyle,
                    include_context = isTRUE(input$context), extra_instructions = trimws(input$extra),
                    web_search = isTRUE(input$webSearch), max_searches = as.integer(input$maxSearches %||% 5),
                    chapter_target = max(500, as.numeric(input$chTarget %||% 4000)),
                    autosave_secs = max(1, min(30, as.numeric(input$autosave %||% 2))),
                    font_scale = as.numeric(input$fontScale),
                    nombre_corto = trimws(input$nombreCorto %||% ""),
                    meta_palabras = max(20, as.numeric(input$metaPal %||% 150)), meta_minutos = max(5, as.numeric(input$metaMin %||% 20)),
                    bienvenida = isTRUE(input$bienvenida), modo_sencillo = isTRUE(input$sencillo), tutor_calido = isTRUE(input$tutor),
                    familia_nombre = trimws(input$famNombre %||% ""), familia_email = trimws(input$famEmail %||% ""),
                    familia_whatsapp = trimws(input$famWa %||% ""),
                    img_fuentes = as.list(input$imgFuentes %||% character()), img_ugc = isTRUE(input$imgUgc))
      session$sendCustomMessage("modo-sencillo", list(on = isTRUE(input$sencillo)))
      tm$touch()
      showNotification("✔ Ajustes guardados", type = "message")
    })
    img_test <- reactiveVal(NULL)
    observeEvent(input$testImg, {
      res <- withProgress(message = "Probando cada fuente de imágenes…", value = 0.3, img_sources_check(tm$si_key()))
      tm$log("Prueba de fuentes de imágenes: ", paste(res$Fuente, res$Resultado, collapse = " | "))
      img_test(res)
    })
    output$testImgOut <- renderUI({
      r <- img_test(); if (is.null(r)) return(NULL)
      tags$table(class = "table table-condensed", style = "margin-top: 10px; font-size: 16px;",
                 tags$tbody(lapply(seq_len(nrow(r)), function(i) tags$tr(tags$td(tags$b(r$Fuente[i])), tags$td(r$Resultado[i]),
                                                                       tags$td(paste(r$Segundos[i], "s"))))))
    })
    # ------------------------------------------------------------ 7. progress report
    rep_actual <- reactiveVal(NULL)
    rep_msg <- reactiveVal(NULL)
    rep_trigger <- reactiveVal(0)
    observeEvent(input$repDir, {
      p <- tryCatch(shinyFiles::parseDirPath(volumes, input$repDir), error = function(e) character())
      if (length(p) && nzchar(p)) updateTextInput(session, "repCarpeta", value = normalizePath(p, winslash = "/"))
    })
    observeEvent(input$repDetect, {
      d <- detectar_drive()
      if (nzchar(d)) { updateTextInput(session, "repCarpeta", value = d); showNotification(paste("Encontré Google Drive en", d), type = "message") }
      else showNotification("No encontré Google Drive para escritorio en esta computadora. Instálelo o elija la carpeta a mano.", type = "warning", duration = 8)
    })
    save_rep_cfg <- function() {
      carpeta <- trimws(input$repCarpeta %||% "")
      if (identical(input$repModo, "carpeta") && nzchar(carpeta) && !dir.exists(carpeta)) {
        showNotification("Esa carpeta no existe en esta computadora.", type = "error"); return(FALSE)
      }
      tm$set_config(reporte_drive_modo = input$repModo %||% "carpeta", reporte_drive_carpeta = carpeta,
                    reporte_drive_email = trimws(input$repEmail %||% ""), reporte_auto = isTRUE(input$repAuto))
      TRUE
    }
    observeEvent(input$repSaveCfg, if (save_rep_cfg()) showNotification("✔ Destino del reporte guardado", type = "message"))
    observeEvent(input$repVer, {
      d <- tryCatch(reporte_datos(tm, input$repPer %||% "ultimo"), error = function(e) { showNotification(conditionMessage(e), type = "error"); NULL })
      rep_actual(d); rep_msg(NULL)
    })
    observeEvent(input$repGuardar, {
      if (!save_rep_cfg()) return()
      if (identical(input$repModo, "carpeta") && !nzchar(trimws(input$repCarpeta %||% ""))) {
        showNotification("Primero elija la carpeta de Google Drive (abajo, en «Dónde se guarda en Google Drive»).", type = "warning", duration = 8); return()
      }
      res <- withProgress(message = "Guardando el reporte…", value = 0.5, {
        d <- reporte_datos(tm, input$repPer %||% "ultimo"); rep_actual(d)
        tryCatch(reporte_guardar(tm, d), error = function(e) list(error = conditionMessage(e)))
      })
      rep_trigger(rep_trigger() + 1)
      if (!is.null(res$error)) { rep_msg(div(class = "places-pending", icon("exclamation-triangle"), " No se pudo guardar: ", res$error)); return() }
      rep_msg(if (startsWith(res$drive %||% "", "ERROR"))
        div(class = "places-pending", icon("exclamation-triangle"), " Se guardó en la carpeta de trabajo, pero no en Google Drive: ", sub("^ERROR: ", "", res$drive))
        else div(class = "info-box-tpl", icon("check"), " Reporte guardado", if (nzchar(res$drive)) tagList(" en ", tags$b(res$drive)) else " en la carpeta de trabajo",
                 sprintf(" (%s%s y el historial).", basename(res$html), if (!is.null(res$docx)) " + Word" else "")))
    })
    output$repEstado <- renderUI(rep_msg())
    output$repOut <- renderUI({
      d <- rep_actual(); if (is.null(d)) return(NULL)
      div(class = "rep-box", tags$style(HTML(REP_CSS)), HTML(reporte_html_body(d)))
    })
    output$repLista <- renderUI({
      rep_trigger(); tm$proj_trigger()
      idx <- rev(rep_index(tm))
      if (!length(idx)) return(p(class = "wm-hint", "Todavía no hay reportes guardados."))
      tags$table(class = "table table-condensed", style = "font-size: 16px;",
        tags$thead(tags$tr(tags$th("Fecha"), tags$th("Periodo"), tags$th("Avance"), tags$th("Palabras (total / periodo)"), tags$th("Google Drive"))),
        tags$tbody(lapply(utils::head(idx, 12), function(r) tags$tr(
          tags$td(fmt_fecha(r$fecha)), tags$td(sprintf("%s – %s", rep_fecha(r$desde), rep_fecha(r$hasta))), tags$td(paste0(r$avance, " %")),
          tags$td(sprintf("%s / %s", fmt_int(r$palabras_total), fmt_int(r$palabras_periodo))),
          tags$td(if (startsWith(r$drive %||% "", "ERROR")) span(style = "color:#c0392b;", "No se subió") else if (nzchar(r$drive %||% "")) "✔ Guardado" else "Solo en la carpeta de trabajo")))))
    })

    observeEvent(input$saveSiKey, {
      tm$set_si_key(input$siKey)
      updateTextInput(session, "siKey", value = "")
      tm$set_config(img_fuentes = as.list(union(unlist(tm$config$img_fuentes), if (nzchar(tm$si_key())) "smithsonian")))
      showNotification(if (nzchar(tm$si_key())) "✔ Clave del Smithsonian guardada" else "Clave del Smithsonian borrada", type = "message")
    })
    observeEvent(input$saveCode, {
      a <- trimws(input$newCode1 %||% ""); b <- trimws(input$newCode2 %||% "")
      if (nchar(a) < 3) { showNotification("El código debe tener al menos 3 caracteres.", type = "warning"); return() }
      if (!identical(a, b)) { showNotification("Los dos códigos no coinciden.", type = "error"); return() }
      tm$set_config(admin_code = a)
      updateTextInput(session, "newCode1", value = ""); updateTextInput(session, "newCode2", value = "")
      showNotification("✔ Código cambiado. Anótelo en un lugar seguro.", type = "message", duration = 6)
    })

    # ------------------------------------------------------------ export
    observeEvent(input$export, {
      files <- withProgress(message = "Armando la tesis completa…", value = 0.5, tm$export_files())
      exported(files)
      showNotification(sprintf("✔ Tesis armada en %d formatos (carpeta exportar).", length(files)), type = "message", duration = 6)
    })
    output$exportLinks <- renderUI({
      f <- exported(); if (is.null(f)) return(NULL)
      tagList(br(),
        div(class = "places-ok", "✔ Listo. Se guardó en: ", div(class = "folder-path", dirname(f[[1]]))),
        if (!is.null(f$docx)) downloadButton(ns("dlDocx"), "Descargar en Word (.docx)", class = "btn-success admin-btn", style = "width: 100%; margin-bottom: 8px;"),
        downloadButton(ns("dlHtml"), "Descargar para ver o imprimir (.html)", class = "btn-primary admin-btn", style = "width: 100%; margin-bottom: 8px;"),
        downloadButton(ns("dlMd"), "Descargar en texto (.md)", class = "btn-default admin-btn", style = "width: 100%;"))
    })
    dl <- function(ext) downloadHandler(filename = function() basename(exported()[[ext]]),
                                        content = function(file) file.copy(exported()[[ext]], file))
    output$dlDocx <- dl("docx"); output$dlHtml <- dl("html"); output$dlMd <- dl("md")

    # ------------------------------------------------------------ backups
    backup_files <- reactive({
      tm$proj_trigger(); input$backup
      rev(sort(list.files(file.path(tm$work_dir(), "respaldos"), pattern = "^proyecto_.*\\.json$", full.names = TRUE)))
    })
    observeEvent(input$backup, {
      f <- tm$backup_now()
      showNotification(paste("✔ Respaldo guardado:", basename(f)), type = "message", duration = 6)
    })
    output$backups <- renderUI({
      fs <- head(backup_files(), 8)
      if (!length(fs)) return(p(class = "wm-hint", "Todavía no hay respaldos."))
      tagList(tags$b("Respaldos más recientes:"),
        lapply(fs, function(f) {
          stamp <- sub("^proyecto_(\\d{8}_\\d{6}).*$", "\\1", basename(f))
          div(class = "version-row compact",
              span(fmt_fecha(as.POSIXct(stamp, format = "%Y%m%d_%H%M%S")), if (grepl("_auto", f)) span(class = "wm-hint", " (automático)")),
              js_btn(" Recuperar", ns("bkEvt"), basename(f), "restore", "btn-default btn-sm", icon_name = "undo"))
        }))
    })
    observeEvent(input$bkEvt, {
      pending_backup(input$bkEvt$id)
      showModal(modalDialog(title = "¿Recuperar este respaldo?",
        div(class = "big-message", p("Todo el trabajo volverá a como estaba en ese respaldo."),
            p("Antes se hace un respaldo del estado actual, por si quiere regresar.")),
        footer = tagList(modalButton("Cancelar"), actionButton(ns("bkOk"), "Sí, recuperar", class = "btn-danger")), easyClose = TRUE))
    })
    observeEvent(input$bkOk, {
      removeModal()
      src <- file.path(tm$work_dir(), "respaldos", pending_backup())
      if (!file.exists(src)) return()
      tm$backup_now()
      file.copy(src, tm$project_file(), overwrite = TRUE)
      tm$load_project(); tm$save_project()
      showNotification("✔ Respaldo recuperado", type = "message", duration = 6)
    })

    output$summary <- renderTable({
      tm$proj_trigger(); tm$cfg_trigger()
      p <- tm$progress()$steps
      data.frame(
        Concepto = c("Ideas", "Tema elegido", "Bosquejo", "Capítulos", "Palabras: introducción", "Palabras: capítulos",
                     "Palabras: conclusiones", "Comentarios de Claude", "Consultas a Claude"),
        Valor = c(length(tm$ideas()), if (is.null(tm$chosen())) "—" else tm$chosen()$titulo, paste0(p$bosquejo, " %"),
                  length(tm$chapters()), fmt_int(tm$parts_words(INTRO_PARTS)), fmt_int(tm$chapters_words()),
                  fmt_int(tm$parts_words(CONCL_PARTS)), length(tm$project$feedback), fmt_int(tm$claude$calls)),
        check.names = FALSE)
    }, striped = TRUE, width = "100%")
  })
}

# Open a folder in Windows Explorer / Finder / the Linux file manager
open_in_file_manager <- function(path) {
  tryCatch({
    if (.Platform$OS.type == "windows") shell.exec(normalizePath(path))
    else if (Sys.info()[["sysname"]] == "Darwin") system2("open", shQuote(path), wait = FALSE)
    else system2("xdg-open", shQuote(path), wait = FALSE, stdout = FALSE, stderr = FALSE)
    TRUE
  }, error = function(e) FALSE)
}
