# modules/importer.R - Importar material: read course files from any folder or drive and populate the course tabs.
# Engine: R/material.R. The folder is remembered between sessions (~/.tec_imt_app/ultima_carpeta.txt);
# a default can be set in data/config.json ("material_dir").

importer_ui <- function(id) {
  ns <- NS(id); has_picker <- requireNamespace("shinyFiles", quietly = TRUE)
  tagList(
    hero(kicker = "Herramientas \u00b7 sin conexi\u00f3n, sin OCR, sin costo", num = "/ HD", title = "Importar material",
         subtitle = "Lee los apuntes, presentaciones, tareas y hojas de c\u00e1lculo de una carpeta de cualquier disco y los reparte entre las materias del plan.",
         badges = c("PDF", "Word", "PowerPoint", "Excel", "Texto", "HTML")),
    fluidRow(
      column(7, pbox("1. Carpeta del material", icon_name = "hdd", status = "primary",
        tags$p("Escribe la ruta de la carpeta (por ejemplo ", tags$code("D:/Mecatronica"), ", ", tags$code("E:/Respaldo/Tec/IMT"), " o ", tags$code("/Volumes/Disco/Tec"), "). Se leen todas sus subcarpetas."),
        tags$div(class = "dir-row", textInput(ns("root"), NULL, value = mat_last_dir(), width = "100%", placeholder = "Ruta de la carpeta del material"),
                 if (has_picker) shinyFiles::shinyDirButton(ns("pick"), "Examinar\u2026", "Elige la carpeta del material", class = "btn-browse")),
        checkboxGroupInput(ns("formats"), "Formatos que se leen", choices = setNames(names(MAT_LABELS), MAT_LABELS), selected = c("pdf", "word", "ppt", "excel", "texto"), inline = TRUE),
        actionButton(ns("scan"), tagList(icon("search"), " Explorar carpeta"), class = "btn-tec"))),
      column(5, pbox("C\u00f3mo se asigna cada archivo", icon_name = "magic", status = "info",
        tags$ol(class = "take-list",
          tags$li(HTML("Por <b>clave</b> en el nombre del archivo o de una carpeta: <code>MR00021</code>, <code>MR 00021</code>, <code>mr-00021</code>.")),
          tags$li(HTML("Si no hay clave, por el <b>nombre de la materia</b> (sin acentos): <code>.../Ingenieria de control/tarea3.pdf</code>.")),
          tags$li("Lo que no se reconoce queda \u00absin asignar\u00bb: escribe la clave en la columna Materia de la tabla para asignarlo a mano.")),
        tags$div(class = "tip-box", icon("lock"), " Todo ocurre en esta computadora: no se usa internet, ni OCR, ni servicios de pago. Se lee el texto que ya est\u00e1 dentro de cada archivo.")))),
    pbox("2. Archivos encontrados y su materia", icon_name = "tasks", status = "dark", uiOutput(ns("scan_summary")), DT::DTOutput(ns("files"))),
    pbox("3. Extraer y poblar las pesta\u00f1as", icon_name = "fill-drip", status = "success",
      tags$p("Extrae el texto de los archivos asignados y escribe un resumen por materia: archivos, p\u00e1ginas, t\u00edtulos, extracto, temas del temario que aparecen y t\u00e9rminos frecuentes. El resultado aparece en la pesta\u00f1a ", tags$b("Material del curso"), " de cada materia."),
      actionButton(ns("run"), tagList(icon("play"), " Extraer y poblar pesta\u00f1as"), class = "btn-tec"), uiOutput(ns("run_result"))),
    pbox("Material ya importado", icon_name = "archive", status = "teal", uiOutput(ns("have")),
      actionButton(ns("clear"), tagList(icon("trash"), " Borrar el material importado"), class = "btn-ghost")))
}

importer_server <- function(id, mat_rv) moduleServer(id, function(input, output, session) {
  rv <- reactiveValues(df = NULL, done = NULL)
  if (requireNamespace("shinyFiles", quietly = TRUE)) {
    vols <- c(Inicio = path.expand("~"), shinyFiles::getVolumes()())
    shinyFiles::shinyDirChoose(input, "pick", roots = vols, session = session)
    observeEvent(input$pick, { p <- shinyFiles::parseDirPath(vols, input$pick); if (length(p) && nzchar(p)) updateTextInput(session, "root", value = as.character(p)) })
  }
  observeEvent(input$scan, {
    root <- trimws(input$root)
    if (!nzchar(root) || !dir.exists(root)) { showNotification("La carpeta no existe o no se puede leer.", type = "error"); return() }
    mat_remember(root)
    df <- withProgress(message = "Explorando la carpeta\u2026", value = .3, mat_scan(root, input$formats))
    rv$df <- df; app_log("INFO", "Material scan: ", nrow(df), " files in ", root)
    if (!nrow(df)) showNotification("No se encontraron archivos de los formatos elegidos.", type = "warning")
  })
  output$scan_summary <- renderUI({
    df <- rv$df; if (is.null(df)) return(tags$p(class = "muted", "Explora una carpeta para ver aqu\u00ed sus archivos."))
    a <- sum(nzchar(df$course)); cs <- length(unique(df$course[nzchar(df$course)]))
    tags$div(class = "kpi-row", stat_tile(nrow(df), "archivos"), stat_tile(a, "asignados"), stat_tile(nrow(df) - a, "sin asignar"), stat_tile(cs, "materias con material"))
  })
  output$files <- DT::renderDT({
    df <- rv$df; req(df)
    show <- data.frame(Archivo = df$rel, Tipo = toupper(df$ext), Tam = vapply(df$size, ext_size, ""), Materia = df$course,
                       Nombre = vapply(df$course, function(i) if (nzchar(i)) course(i)$nombre else "", ""), Por = df$how, check.names = FALSE)
    names(show) <- c("Archivo", "Tipo", "Tama\u00f1o", "Materia", "Nombre", "Asignado por")
    DT::datatable(show, rownames = FALSE, editable = list(target = "cell", disable = list(columns = c(0, 1, 2, 4, 5))), filter = "top",
                  options = list(pageLength = 15, dom = "tip", language = list(info = "_START_ a _END_ de _TOTAL_ archivos", paginate = list(previous = "Anterior", `next` = "Siguiente"))))
  })
  observeEvent(input$files_cell_edit, {
    e <- input$files_cell_edit; if (e$col != 3) return()
    v <- toupper(gsub("\\s+", "", e$value)); if (nzchar(v) && is.null(course(v))) { showNotification(paste("No existe la clave", v), type = "error"); return() }
    df <- rv$df; df$course[e$row] <- v; df$how[e$row] <- if (nzchar(v)) "a mano" else "sin asignar"; rv$df <- df
  })
  observeEvent(input$run, {
    df <- rv$df; if (is.null(df) || !any(nzchar(df$course))) { showNotification("Primero explora una carpeta con archivos asignados.", type = "warning"); return() }
    done <- withProgress(message = "Extrayendo texto\u2026", value = 0, {
      mat_import(trimws(input$root), df, progress = function(i, n, what) incProgress(1 / n, detail = paste0(i, "/", n, ": ", basename(what))))
    })
    MATERIAL <<- load_material(); mat_rv(mat_rv() + 1); rv$done <- done
    app_log("INFO", "Material imported for ", length(done), " courses")
    showNotification(paste("Material listo para", length(done), "materias."), type = "message")
  })
  output$run_result <- renderUI({
    d <- rv$done; if (is.null(d)) return(NULL)
    tags$div(class = "chip-col", style = "margin-top:12px", lapply(d, function(i) course_chip(i)))
  })
  output$have <- renderUI({
    mat_rv(); m <- MATERIAL
    if (!length(m)) return(tags$p(class = "muted", "A\u00fan no hay material importado."))
    tags$div(class = "chip-col", lapply(names(m), function(i) tags$div(class = "have-row", course_chip(i), tags$span(class = "muted", length(m[[i]]$files), " archivos \u00b7 ", m[[i]]$updated))))
  })
  observeEvent(input$clear, {
    unlink(list.files(MAT_DIR, pattern = "[.]json$", full.names = TRUE)); MATERIAL <<- list(); mat_rv(mat_rv() + 1)
    showNotification("Material importado borrado (la cach\u00e9 de texto se conserva).", type = "message")
  })
})
