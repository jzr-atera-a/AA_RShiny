# ============================================================================
# GLOBAL CONFIGURATION
# ============================================================================

cat("\n═══ MI TESIS - INITIALIZING ═══\n\n")

`%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x

APP_VERSION <- "1.4.1"     # shown in Administrador and written into every data file

# Core packages (always required)
suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(R6)
  library(yaml)
  library(jsonlite)
  library(httr)
})

# Source utility files
source("R/module_loader.R", encoding = "UTF-8")
source("R/utils_common.R", encoding = "UTF-8")
source("R/content_ibero.R", encoding = "UTF-8")
source("R/utils_claude.R", encoding = "UTF-8")
source("R/prompts.R", encoding = "UTF-8")
source("R/utils_refs.R", encoding = "UTF-8")
source("R/utils_library.R", encoding = "UTF-8")
source("R/utils_images.R", encoding = "UTF-8")
source("R/utils_motivacion.R", encoding = "UTF-8")
source("R/utils_reporte.R", encoding = "UTF-8")
source("R/utils_thesis.R", encoding = "UTF-8")
source("R/ui_helpers.R", encoding = "UTF-8")
source("R/writing_module.R", encoding = "UTF-8")

# UI Factory Function
create_ui <- function(module_loader, tm = NULL) {
  enabled_modules <- Filter(function(m) !identical(m$module$show_in_menu, FALSE), module_loader$get_enabled_modules())
  tabnames <- vapply(enabled_modules, function(m) m$module$menu$tabname, character(1))
  start_tab <- if (!is.null(tm)) tm$start_tab(tabnames) else tabnames[1]

  all_tabs <- list()
  for (module in enabled_modules) {
    module_id <- module$module$id
    ui_function_name <- paste0(module_id, "_ui")
    tabname <- module$module$menu$tabname
    if (exists(ui_function_name, envir = .GlobalEnv)) {
      ui_function <- get(ui_function_name, envir = .GlobalEnv)
      all_tabs[[length(all_tabs) + 1]] <- tabItem(tabName = tabname, ui_function(module_id))
      # bootstrap shows the first tabItem; mark the remembered one as active instead
      if (identical(tabname, start_tab)) all_tabs[[length(all_tabs)]]$attribs$class <- "tab-pane active"
      else all_tabs[[length(all_tabs)]]$attribs$class <- "tab-pane"
    }
  }

  all_menu_items <- lapply(enabled_modules, function(module) {
    menu_info <- module$module$menu
    menuItem(menu_info$label, tabName = menu_info$tabname, icon = icon(menu_info$icon),
             selected = identical(menu_info$tabname, start_tab))
  })

  zoom <- if (!is.null(tm)) tm$font_scale() else 100
  sencillo <- is.null(tm) || !identical(tm$config$modo_sencillo, FALSE)

  dashboardPage(
    skin = "purple",
    title = "Mi Tesis",

    dashboardHeader(
      title = "📘 Mi Tesis",
      titleWidth = 300,
      tags$li(class = "dropdown", actionLink("zoomOut", "A−", class = "header-zoom", title = "Letra más chica")),
      tags$li(class = "dropdown", actionLink("zoomIn", "A+", class = "header-zoom", title = "Letra más grande")),
      tags$li(class = "dropdown", actionLink("quickNote", tagList(icon("pen"), " Anotar"), class = "header-note",
                                             title = "Guardar una nota mía en la biblioteca")),
      tags$li(class = "dropdown", uiOutput("header_status", inline = TRUE))
    ),

    dashboardSidebar(
      width = 300,
      tags$head(
        tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
        tags$script(HTML("document.documentElement.lang = 'es-MX';")),
        tags$link(rel = "stylesheet", type = "text/css", href = "css/global.css"),
        tags$script(src = "js/app.js"),
        tags$style(HTML(sprintf(":root { --app-zoom: %s; }", zoom / 100))),
        if (sencillo) tags$script(HTML("document.addEventListener('DOMContentLoaded', function () { document.body.classList.add('modo-sencillo'); });")),
        tags$style(HTML("
          .main-header .navbar { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%) !important; }
          .main-header .logo { background: linear-gradient(135deg, #5a67d8 0%, #6b46a1 100%) !important; font-size: 22px !important; }
          .main-sidebar { background: linear-gradient(180deg, #2c3e50 0%, #34495e 100%) !important; }
          .sidebar-menu > li.active > a { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%) !important; }
          .content-wrapper { background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%) !important; }
          .box { border-radius: 12px !important; box-shadow: 0 4px 20px rgba(0,0,0,0.08) !important; }
          .box-header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%) !important; color: white !important; }
          .btn-primary { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%) !important; }
          .btn-success { background: linear-gradient(135deg, #11998e 0%, #38ef7d 100%) !important; }
        "))
      ),
      sidebarMenu(
        id = "sidebar_menu",
        do.call(tagList, all_menu_items)
      ),
      uiOutput("sidebar_progress")
    ),

    dashboardBody(
      do.call(tabItems, all_tabs)
    )
  )
}

# Server Factory Function
create_server <- function(module_loader, tm, session, input, output) {
  enabled_modules <- module_loader$get_enabled_modules()
  cat("Initializing", length(enabled_modules), "module server(s)...\n")

  # Small overall-progress widget under the sidebar menu (shared by every tab)
  output$sidebar_progress <- renderUI({
    tm$proj_trigger(); tm$cfg_trigger()
    p <- tm$progress()
    div(class = "side-progress",
        div(class = "side-progress-title", "Avance de mi tesis"),
        div(class = "side-progress-pct", paste0(p$overall, " %")),
        div(class = "stat-bar", div(style = sprintf("width: %s%%;", p$overall))),
        div(class = "side-progress-note", p$next_step))
  })

  output$header_status <- renderUI({
    tm$claude_trigger()
    if (tm$claude$connected) {
      span(class = "header-pill ok", icon("robot"), " Claude conectado")
    } else {
      span(class = "header-pill off", icon("robot"), " Claude sin conectar")
    }
  })

  # "📝 Anotar": a note of the user from any tab, filed in the same Categoría › Tema › Tópico hierarchy
  setup_lib_cascade(input, session, tm, "qn_", levels = 3)
  observeEvent(input$quickNote, {
    tab <- input$sidebar_menu %||% ""
    d <- tm$config$lib_dest[[tab]] %||% list()
    top <- "Mis notas"
    rf <- tm$lib$refs
    showModal(modalDialog(title = "📝 Anotar en mi biblioteca", size = "l", easyClose = TRUE,
      fluidRow(
        column(5, tags$b("¿Dónde la guardo?"),
               lib_cascade_ui(function(x) x, "qn_", 3, tm$lib, list(categoria = d$categoria %||% "Mi tesis",
                              tema = d$tema %||% (TAB_TOPICS[[tab]] %||% "Mis notas"), topico = top))),
        column(7, textInput("qn_titulo", "Título de la nota:", width = "100%"),
               textAreaInput("qn_texto", "Mi nota:", rows = 7, width = "100%", placeholder = "Lo que pienso, leí o quiero recordar…"),
               selectizeInput("qn_refs", "Fuente(s) de mi lista de referencias (opcional):", multiple = TRUE, width = "100%",
                              choices = setNames(rf$id, paste(rf$clave, substr(rf$titulo, 1, 60))),
                              options = list(placeholder = "Elija si la nota viene de una lectura")),
               checkboxInput("qn_star", "⭐ Importante", FALSE))),
      footer = tagList(modalButton("Cancelar"), actionButton("qn_save", "Guardar la nota", class = "btn-success", icon = icon("save")))))
  })
  observeEvent(input$qn_save, {
    t <- read_lib_cascade(input, "qn_")
    if (!nzchar(t$categoria) || !nzchar(t$tema) || !nzchar(t$topico)) { showNotification("Elija o escriba la categoría, el tema y el tópico.", type = "warning"); return() }
    if (!nzchar(trimws(input$qn_texto %||% ""))) { showNotification("Escriba su nota.", type = "warning"); return() }
    ttl <- trimws(input$qn_titulo %||% ""); if (!nzchar(ttl)) ttl <- substr(trimws(input$qn_texto), 1, 60)
    tm$lib$add(data.frame(categoria = t$categoria, tema = t$tema, topico = t$topico, titulo = ttl, contenido = trimws(input$qn_texto),
                          tipo = "propio", refs = paste(input$qn_refs %||% character(), collapse = ", "),
                          importante = isTRUE(input$qn_star), stringsAsFactors = FALSE))
    removeModal()
    showNotification(sprintf("📝 Nota guardada en %s › %s › %s", t$categoria, t$tema, t$topico), type = "message", duration = 6)
  })

  # ------------------------------------------------------------ 1.4.0: motivation
  # Letter size for her (A− / A+ in the header), remembered for next time
  zoom_by <- function(d) {
    fs <- max(80, min(170, tm$font_scale() + d))
    tm$set_config(font_scale = fs)
    session$sendCustomMessage("set-zoom", list(zoom = fs / 100))
  }
  observeEvent(input$zoomIn, zoom_by(10))
  observeEvent(input$zoomOut, zoom_by(-10))

  # Minutes of work: the browser sends a "latido" every minute while she is typing or clicking
  observeEvent(input$latido, tm$note_activity(minutos = 1, save = TRUE), ignoreInit = TRUE)

  # Welcome window + new logros at start; celebrations while she works
  go_continue <- function() {
    removeModal()
    u <- tm$project$actividad$ultima
    if (!is.null(u$tab) && nzchar(u$tab %||% "")) {
      go_to_tab(session, u$tab)
      tm$nav_request(list(tab = u$tab, key = u$key, n = Sys.time()))
    } else {
      st <- tm$progress()$steps
      nxt <- Filter(function(r) st[[r$key]] < 100 && r$tab != "admin_settings", RUTA)
      go_to_tab(session, if (length(nxt)) nxt[[1]]$tab else "guia_tesis")
    }
  }
  observeEvent(input$wl_go, go_continue())
  observeEvent(input$wl_avance, { removeModal(); go_to_tab(session, "guia_tesis") })
  observeEvent(input$cel_diploma, { l <- last_logros(); if (length(l)) show_diploma(tm, l[[1]]$id) })
  last_logros <- reactiveVal(list())
  celebrate <- function(nuevos) {
    last_logros(nuevos)
    showModal(celebration_ui(tm, nuevos), session = session)
    session$sendCustomMessage("confeti", list())
  }
  session$onFlushed(function() isolate({
    nuevos <- tryCatch(tm$check_logros(), error = function(e) { tm$log("logros: ", conditionMessage(e)); list() })
    last_logros(nuevos)
    if (!identical(tm$config$bienvenida, FALSE)) {
      showModal(welcome_ui(tm, nuevos), session = session)
      if (length(nuevos)) session$sendCustomMessage("confeti", list())
    } else if (length(nuevos)) celebrate(nuevos)
    later::later(function() reporte_auto(tm), 8)     # weekly progress report for the administrator (Drive)
  }), once = TRUE)
  logro_watch <- debounce(reactive(list(tm$proj_trigger(), tm$lib_trigger(), tm$img_trigger(), tm$act_trigger())), 3000)
  observeEvent(logro_watch(), {
    nuevos <- tryCatch(tm$check_logros(), error = function(e) list())
    if (length(nuevos)) celebrate(nuevos)
  }, ignoreInit = TRUE)

  # Remember the open tab (saved on every change and when the window closes)
  observeEvent(input$sidebar_menu, tm$remember_tab(input$sidebar_menu), ignoreInit = TRUE)
  session$onSessionEnded(function() isolate(tm$remember_tab(input$sidebar_menu)))

  for (module in enabled_modules) {
    module_id <- module$module$id
    server_function_name <- paste0(module_id, "_server")
    if (exists(server_function_name, envir = .GlobalEnv)) {
      server_function <- get(server_function_name, envir = .GlobalEnv)
      server_function(module_id, tm, session)
    }
  }
  cat("✓ All module servers initialized\n")
}

# ---------------------------------------------------------------- 1.4.0 windows
saludo_hora <- function() { h <- as.integer(format(Sys.time(), "%H")); if (h < 12) "Buenos días" else if (h < 19) "Buenas tardes" else "Buenas noches" }
nombre_usuaria <- function(cfg) { n <- cfg$nombre_corto %||% ""; if (nzchar(n)) n else cfg$author_name %||% "" }

meta_hoy_ui <- function(tm) {
  x <- tm$today(); cfg <- tm$config
  mp <- as.numeric(cfg$meta_palabras %||% 150); mm <- as.numeric(cfg$meta_minutos %||% 20)
  pct <- max(100 * x$palabras / mp, 100 * x$minutos / mm)
  div(class = "goal-box",
      div(class = "goal-title", if (pct >= 100) "⭐ ¡Meta de hoy cumplida!" else "Meta de hoy"),
      div(class = "goal-text", sprintf("%s de %s palabras  ·  %s de %s minutos", fmt_int(x$palabras), fmt_int(mp), round(x$minutos), mm)),
      progress_bar(pct, if (pct >= 100) "goal-done" else ""),
      div(class = "wm-hint", "Basta con cumplir una de las dos: las palabras o los minutos."))
}

welcome_ui <- function(tm, nuevos = list()) {
  cfg <- tm$config; dias <- tm$project$actividad$dias %||% list()
  u <- tm$project$actividad$ultima; nombre <- nombre_usuaria(cfg)
  r <- racha(dias); mes <- dias_mes(dias); p <- tm$progress()
  modalDialog(easyClose = TRUE, size = "m", footer = NULL,
    div(class = "welcome",
        div(class = "welcome-hi", paste0(saludo_hora(), if (nzchar(nombre)) paste0(", ", nombre) else "", " 🌷")),
        if (!is.null(u$titulo) && nzchar(u$titulo %||% ""))
          div(class = "welcome-last", "La última vez trabajó en ", tags$b(u$titulo), sprintf(" (%s).", fecha_dia(substr(u$cuando, 1, 10))))
        else div(class = "welcome-last", "Hoy es un buen día para avanzar en su tesis."),
        meta_hoy_ui(tm),
        div(class = "welcome-stats",
            if (r >= 2) span(class = "wstat", "🔥 ", tags$b(r), " días seguidos"),
            span(class = "wstat", "📅 ", tags$b(mes), if (mes == 1) " día trabajado este mes" else " días trabajados este mes"),
            span(class = "wstat", "📘 ", tags$b(paste0(p$overall, " %")), " de su tesis")),
        if (length(nuevos)) div(class = "welcome-logros", tags$b("🎉 ¡Nuevos logros!"),
                                lapply(nuevos, function(l) div(class = "wl-logro", span(class = "wl-emoji", l$emoji), l$titulo))),
        actionButton("wl_go", if (!is.null(u$tab) && nzchar(u$tab %||% "")) "Continuar donde me quedé" else "Empezar",
                     class = "btn-success btn-huge", icon = icon("play")),
        div(class = "welcome-next", p$next_step),
        div(class = "welcome-links", actionLink("wl_avance", "Ver mi avance y mis logros"), " · ", modalButton("Cerrar"))))
}

celebration_ui <- function(tm, nuevos) {
  nombre <- nombre_usuaria(tm$config)
  modalDialog(easyClose = TRUE, size = "m", footer = NULL,
    div(class = "celebrate",
        div(class = "cel-emoji", nuevos[[1]]$emoji),
        div(class = "cel-title", paste0("¡Felicidades", if (nzchar(nombre)) paste0(", ", nombre) else "", "!")),
        lapply(nuevos, function(l) div(class = "cel-logro", tags$b(l$titulo), div(l$texto))),
        div(class = "cel-buttons",
            actionButton("cel_diploma", "Ver mi diploma", class = "btn-primary btn-big", icon = icon("award")),
            modalButton("Seguir trabajando"))))
}

# Printable diploma of one logro (also from "Mi avance")
show_diploma <- function(tm, id) {
  l <- tm$project$logros[[id]]; if (is.null(l)) return(invisible())
  def <- Filter(function(d) identical(d$id, id), logros_def(tm))
  logro <- if (length(def)) def[[1]] else list(emoji = l$emoji %||% "🏅", titulo = l$titulo, texto = "")
  showModal(modalDialog(size = "l", easyClose = TRUE,
    diploma_ui(tm$config$author_name %||% "", logro, l$fecha),
    footer = tagList(tags$button(type = "button", class = "btn btn-primary btn-big js-print", icon("print"), " Imprimir o guardar como PDF"),
                     modalButton("Cerrar"))))
}

cat("✓ Global configuration complete\n\n")
