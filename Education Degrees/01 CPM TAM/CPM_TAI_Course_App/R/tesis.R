# R/tesis.R - el proyecto integrador: la app completa de la tesis CPM (carpeta tesis/), dentro de esta app.
#   El código de la tesis se carga en su propio entorno (TESIS_ENV) para que sus funciones no choquen con las del
#   motor de la carrera. Sus pestañas usan los ids tesis_* y su estilo vive en www/css/tesis.css con alcance .tesis-scope.

TESIS_ENV <- new.env(parent = globalenv())
TESIS_ENV$validate <- shiny::validate   # jsonlite::validate la ocultaría (jsonlite se carga después de shiny)
tesis_load <- function() {
  if (exists(".cargada", envir = TESIS_ENV, inherits = FALSE)) return(invisible(TRUE))
  for (f in c("datos.R", "calculos.R", "utilidades.R", "tab_inicio_cap1.R", "tab_cap2.R", "tab_cap3.R", "tab_cap4.R",
              "tab_cap5.R", "tab_cap6.R", "tab_cap7_lab.R", "tab_cap8_extra.R", "tab_apendices.R"))
    sys.source(file.path("tesis", "modulos", f), envir = TESIS_ENV, keep.source = FALSE)
  with(TESIS_ENV, {
    GEO <- cargar_geojson("tesis/data/m25_londres.geojson")
    EJEMPLO_CSV <- utils::read.csv("tesis/data/ejemplo_seguimiento_simulado.csv")
    LISTADOS <- jsonlite::fromJSON("tesis/data/listados.json")
  })
  assign(".cargada", TRUE, envir = TESIS_ENV)
  invisible(TRUE)
}

tesis_banner <- function() tags$div(class = "tesis-banner",
  tags$img(src = "img/logo_cpm.svg", alt = "CPM"),
  tags$div(tags$div(class = "tb-k", "Proyecto integrador \u00b7 Tesis CPM 2026"),
           tags$div(class = "tb-t", "Integraci\u00f3n progresiva de elementos de microelectr\u00f3nica y rob\u00f3tica en un sistema de navegaci\u00f3n aut\u00f3noma con Realidad Aumentada")),
  tags$a(class = "btn-link-tec ghost", href = PLAN$program$url, target = "_blank", rel = "noopener", icon("external-link-alt"), " App publicada"))

tesis_tab_items <- function() {
  tesis_load()
  fns <- c("ui_inicio", "ui_cap1", "ui_cap2", "ui_cap3", "ui_cap4", "ui_cap5", "ui_cap6", "ui_cap7", "ui_cap8",
           "ui_lab", "ui_analisis", "ui_plan", "ui_biblio", "ui_apendices", "ui_anexos")
  lapply(fns, function(fn) {
    ti <- get(fn, envir = TESIS_ENV)()
    ti$attribs$class <- paste(ti$attribs$class, "tesis-scope")
    ti$children <- c(list(tesis_banner()), ti$children)
    ti
  })
}

tesis_server <- function(input, output, session) {
  tesis_load()
  e <- TESIS_ENV
  e$server_cap1(input, output, session); e$server_cap2(input, output, session); e$server_cap3(input, output, session)
  e$server_cap4(input, output, session); e$server_cap5(input, output, session); e$server_cap6(input, output, session, e$GEO)
  e$server_cap7_lab(input, output, session, e$GEO, e$EJEMPLO_CSV); e$server_cap8_extra(input, output, session)
  e$server_apendices(input, output, session, e$LISTADOS)
}
