guia_tesis_server <- function(id, tm, parent_session) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    setup_common(input, parent_session)

    observeEvent(TRUE, once = TRUE, {
      updateCheckboxInput(session, "guideRead", value = isTRUE(tm$project$guide_read))
    })
    observeEvent(input$guideRead, ignoreInit = TRUE, {
      if (!identical(isTRUE(input$guideRead), isTRUE(tm$project$guide_read))) {
        tm$project$guide_read <- isTRUE(input$guideRead)
        tm$save_project(write_texts = FALSE); tm$touch()
        if (isTRUE(input$guideRead)) showNotification("✔ ¡Muy bien! Siguiente paso: anotar sus ideas.", type = "message", duration = 5)
      }
    })
    # keep the checkbox in sync when another work folder is opened
    observeEvent(tm$proj_trigger(), {
      if (!identical(isTRUE(isolate(input$guideRead)), isTRUE(tm$project$guide_read)))
        updateCheckboxInput(session, "guideRead", value = isTRUE(tm$project$guide_read))
    }, ignoreInit = TRUE)

    output$greeting <- renderUI({
      tm$cfg_trigger()
      name <- nombre_usuaria(tm$config)
      h <- as.integer(format(Sys.time(), "%H"))
      saludo <- if (h < 12) "Buenos días" else if (h < 19) "Buenas tardes" else "Buenas noches"
      div(class = "suggest-banner greeting",
          HTML(sprintf("%s%s. Esta app le acompaña para escribir su tesis de <b>%s</b>, paso a paso y a su ritmo.",
                       saludo, if (nzchar(name)) paste0(", <b>", htmltools::htmlEscape(name), "</b>") else "", CARRERA)))
    })

    # ------------------------------------------------------------ 1.4.0: continue, goal of the day, calendar, logros, share
    output$continuar <- renderUI({
      tm$act_trigger(); tm$proj_trigger()
      u <- tm$project$actividad$ultima
      if (is.null(u$titulo) || !nzchar(u$titulo %||% "")) return(NULL)
      div(class = "continue-banner",
          div(class = "cb-text", icon("bookmark"), " La última vez trabajó en ", tags$b(u$titulo), sprintf(" (%s).", fecha_dia(substr(u$cuando, 1, 10)))),
          actionButton(ns("continuar_btn"), "Continuar donde me quedé", class = "btn-success btn-big", icon = icon("play")))
    })
    observeEvent(input$continuar_btn, {
      u <- tm$project$actividad$ultima; req(u$tab)
      go_to_tab(parent_session, u$tab)
      tm$nav_request(list(tab = u$tab, key = u$key, n = Sys.time()))
    })
    output$hoy <- renderUI({
      tm$act_trigger(); tm$cfg_trigger()
      dias <- tm$project$actividad$dias %||% list(); r <- racha(dias)
      fluidRow(
        column(6, meta_hoy_ui(tm)),
        column(3, div(class = "stat-tile orange", div(class = "stat-label", "Días seguidos"), div(class = "stat-value", paste0(if (r >= 2) "🔥 " else "", r)),
                      div(class = "stat-note", if (r >= 2) "¡Siga así!" else "Cada día cuenta, aunque sea un poco"))),
        column(3, div(class = "stat-tile purple", div(class = "stat-label", "Días trabajados este mes"), div(class = "stat-value", dias_mes(dias)),
                      div(class = "stat-note", sprintf("%d días con la meta cumplida en total", dias_meta_total(dias, tm$config))))))
    })

    output$calendario <- renderUI({
      tm$act_trigger(); tm$cfg_trigger()
      dias <- tm$project$actividad$dias %||% list()
      hoy <- Sys.Date(); m0 <- as.Date(format(hoy, "%Y-%m-01")); m_ant <- as.Date(format(m0 - 1, "%Y-%m-01"))
      cal <- function(m1) {
        last <- seq(m1, by = "month", length.out = 2)[2] - 1
        offset <- (as.POSIXlt(m1)$wday + 6) %% 7          # Monday first
        cells <- c(rep(list(NULL), offset), as.list(seq(m1, last, by = "day")))
        div(class = "cal",
            div(class = "cal-title", sprintf("%s %s", tools::toTitleCase(MESES_LARGO[as.POSIXlt(m1)$mon + 1]), format(m1, "%Y"))),
            div(class = "cal-grid",
                lapply(c("L", "M", "M", "J", "V", "S", "D"), function(x) div(class = "cal-h", x)),
                lapply(cells, function(d) {
                  if (is.null(d)) return(div(class = "cal-d empty"))
                  x <- dia_info(dias, d)
                  cls <- c("cal-d", if (meta_cumplida(x, tm$config)) "meta" else if (dia_trabajado(x)) "work",
                           if (d == hoy) "today", if (d > hoy) "future")
                  div(class = paste(cls, collapse = " "),
                      title = if (dia_trabajado(x)) sprintf("%s palabras · %s", fmt_int(x$palabras), fmt_minutos(x$minutos)) else NULL,
                      as.POSIXlt(d)$mday, if (meta_cumplida(x, tm$config)) span(class = "cal-star", "★"))
                })))
      }
      tagList(div(class = "cal-pair", cal(m_ant), cal(m0)),
              div(class = "cal-legend", span(class = "cal-d work", " "), " trabajó  ", span(class = "cal-d meta", "★"), " cumplió la meta"))
    })

    output$logros <- renderUI({
      tm$proj_trigger(); tm$lib_trigger(); tm$img_trigger(); tm$act_trigger()
      have <- tm$project$logros %||% list()
      defs <- logros_def(tm)
      done <- Filter(function(l) !is.null(have[[l$id]]), defs); todo <- Filter(function(l) is.null(have[[l$id]]), defs)
      tagList(
        div(class = "logros-count", sprintf("%d de %d logros", length(done), length(defs))),
        div(class = "logros-grid",
            lapply(done, function(l) tags$button(type = "button", class = "logro done js-evt", `data-input` = ns("logroEvt"), `data-id` = l$id,
                                                 `data-action` = "diploma", title = "Ver mi diploma",
                                                 span(class = "logro-emoji", l$emoji), span(class = "logro-t", l$titulo),
                                                 span(class = "logro-d", fmt_fecha(have[[l$id]]$fecha)))),
            lapply(utils::head(todo, 6), function(l) div(class = "logro todo", span(class = "logro-emoji", l$emoji),
                                                         span(class = "logro-t", l$titulo), span(class = "logro-d", l$texto)))),
        if (length(done)) div(class = "wm-hint", "Toque un logro para ver e imprimir su diploma."))
    })
    observeEvent(input$logroEvt, show_diploma(tm, input$logroEvt$id))

    output$compartir <- renderUI({
      tm$act_trigger(); tm$proj_trigger(); tm$cfg_trigger()
      rs <- resumen_semana(tm); cfg <- tm$config
      quien <- if (nzchar(cfg$familia_nombre %||% "")) cfg$familia_nombre else "mi familia"
      txt <- rs$texto
      wa_num <- gsub("[^0-9]", "", cfg$familia_whatsapp %||% "")
      wa <- paste0("https://wa.me/", wa_num, "?text=", utils::URLencode(txt, reserved = TRUE))
      mail <- paste0("mailto:", cfg$familia_email %||% "", "?subject=", utils::URLencode("Mi avance en la tesis", reserved = TRUE),
                     "&body=", utils::URLencode(txt, reserved = TRUE))
      fluidRow(
        column(7, div(class = "share-text", txt)),
        column(5,
          p(sprintf("Mándele a %s cómo va su semana. Se abre WhatsApp o su correo con el mensaje ya escrito; usted solo lo envía.", quien)),
          tags$a(class = "btn btn-success btn-big share-btn", href = wa, target = "_blank", rel = "noopener", icon("whatsapp"), " Enviar por WhatsApp"),
          tags$a(class = "btn btn-primary btn-big share-btn", href = mail, icon("envelope"), " Enviar por correo"),
          actionButton(ns("printReport"), "Imprimir mi avance", class = "btn-default btn-big share-btn", icon = icon("print"))))
    })
    observeEvent(input$printReport, {
      rs <- resumen_semana(tm); p <- tm$progress()
      showModal(modalDialog(size = "l", easyClose = TRUE,
        div(class = "diploma report",
            div(class = "diploma-inner",
                div(class = "diploma-top", "Mi avance de la semana"),
                div(class = "report-name", tm$config$author_name %||% ""),
                div(class = "share-text report-text", rs$texto),
                progress_bar(p$overall), div(class = "report-pct", sprintf("Avance total de la tesis: %d %%", p$overall)),
                div(class = "diploma-foot", sprintf("Mi Tesis · %s", fecha_larga(Sys.Date()))))),
        footer = tagList(tags$button(type = "button", class = "btn btn-primary btn-big js-print", icon("print"), " Imprimir o guardar como PDF"),
                         modalButton("Cerrar"))))
    })

    output$stats <- renderUI({
      tm$proj_trigger(); tm$claude_trigger()
      p <- tm$progress()
      tema <- tm$chosen()
      total_words <- tm$parts_words(INTRO_PARTS) + tm$chapters_words() + tm$parts_words(CONCL_PARTS)
      div(class = "stat-row",
          stat_tile("Avance total", paste0(p$overall, " %"), p$next_step, "green", p$overall),
          stat_tile("Mi tema", if (is.null(tema)) "Sin elegir" else HTML("<span style='font-size:22px;'>Elegido</span>"),
                    if (is.null(tema)) sprintf("%d ideas anotadas", length(tm$ideas())) else tema$titulo, "purple"),
          stat_tile("Palabras escritas", fmt_int(total_words), sprintf("≈ %s páginas", fmt_int(round(total_words / 300))), "orange"),
          stat_tile("Comentarios de Claude", fmt_int(length(tm$project$feedback)), "Guardados en su carpeta", ""))
    })

    output$route <- renderUI({
      tm$proj_trigger(); tm$claude_trigger()
      st <- tm$progress()$steps
      first_pending <- TRUE
      tagList(lapply(seq_along(RUTA), function(i) {
        r <- RUTA[[i]]; v <- st[[r$key]]
        cls <- if (v >= 100) "done" else if (first_pending) { first_pending <<- FALSE; "next" } else if (v > 0) "doing" else "todo"
        div(class = paste("route-step", cls),
            div(class = "route-num", if (v >= 100) HTML("&#10004;") else i),
            div(class = "route-body",
                div(class = "route-title", r$titulo, if (v > 0 && v < 100) span(class = "route-pct", paste0(v, " %"))),
                div(class = "route-text", r$texto),
                if (v > 0 && v < 100) progress_bar(v)),
            js_btn(if (cls == "next") " Ir ahora" else " Ir", ns("routeEvt"), r$tab, "go",
                   if (cls == "next") "btn-success" else "btn-default", icon_name = "arrow-right"))
      }))
    })

    observeEvent(input$routeEvt, {
      tab <- input$routeEvt$id
      if (identical(tab, "guia_tesis")) updateTabsetPanel(session, "subtabs", selected = "carrera")
      else go_to_tab(parent_session, tab)
    })

    observeEvent(input$bridgeEvt, {
      i <- as.integer(input$bridgeEvt$id)
      tm$add_idea(IDEAS_PUENTE[i], descripcion = "", origen = "guía")
      showNotification("✔ Se agregó a “Mis ideas y temas”. Ahí puede completarla y pedirle opinión a Claude.", type = "message", duration = 6)
    })

    output$targets <- renderUI({
      tm$cfg_trigger()
      tags$ul(class = "guide-list",
              tags$li(sprintf("Introducción: unas %s palabras", fmt_int(tm$part_target(INTRO_PARTS)))),
              tags$li(sprintf("Cada capítulo: unas %s palabras", fmt_int(tm$config$chapter_target %||% 4000))),
              tags$li(sprintf("Conclusiones y bibliografía: unas %s palabras", fmt_int(tm$part_target(CONCL_PARTS)))),
              tags$li("Una página tiene unas 300 palabras."))
    })

    ask <- function(q) {
      run_claude(session, tm, function() tm$ask(prompt_free_question(q, "Guía: cómo escribir una buena tesis"),
                                                tab = "guia_tesis", key = "guia", action = "question", title = substr(q, 1, 80)))
    }
    observeEvent(input$ask_send, {
      q <- trimws(input$ask_text %||% "")
      if (!nzchar(q)) { showNotification("Escriba primero su pregunta.", type = "warning"); return() }
      if (!is.null(ask(q))) updateTextAreaInput(session, "ask_text", value = "")
    })
    observeEvent(input$quickEvt, ask(GUIA_PREGUNTAS[as.integer(input$quickEvt$id)]))

    feedback_panel_server(input, output, session, tm, tab = "guia_tesis", keys_fun = reactive(NULL),
                          empty_msg = "Haga una pregunta y la respuesta de Claude aparecerá aquí.")
  })
}
