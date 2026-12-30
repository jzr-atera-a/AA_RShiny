# modules/about.R - Acerca de: organización, fuentes, paleta y cómo ampliar la app.

about_ui <- function(id) {
  ntabs <- sum(vapply(UNITS, function(u) length(u$tabs), 0L))
  tagList(
    hero(kicker = "Herramientas", num = "/ i", title = "Acerca de la app",
         subtitle = "C\u00f3mo est\u00e1 organizada, de d\u00f3nde viene el contenido y c\u00f3mo ampliarlo.", badges = c(paste0("v", APP_VERSION), "R + Shiny", "Funciona sin conexi\u00f3n")),
    fluidRow(
      column(6, pbox("Organizaci\u00f3n", icon_name = "sitemap", status = "primary",
        tags$ul(class = "gold-list",
          tags$li(HTML("<b>M\u00f3dulos</b> (barra lateral): una entrada por cada uno de los 13 m\u00f3dulos de la carrera.")),
          tags$li(HTML("<b>Cada m\u00f3dulo</b> tiene pesta\u00f1as horizontales: <b>Panorama</b>, una pesta\u00f1a por <b>tema principal</b> del temario, <b>Diagrama animado</b>, <b>Conceptos y f\u00f3rmulas</b> (LaTeX), <b>Simulador</b>, <b>Autoevaluaci\u00f3n</b> y <b>Bibliograf\u00eda</b>.")),
          tags$li(HTML("<b>Proyecto integrador \u00b7 Tesis CPM</b>: el grupo debajo de los m\u00f3dulos con toda la app de la tesis: cap\u00edtulos, calculadoras, laboratorio de seguimiento, an\u00e1lisis en R, bibliograf\u00eda, ap\u00e9ndices y anexos.")),
          tags$li(HTML("<b>Plan de estudios</b>: mapa por bloques, seriaci\u00f3n, relaci\u00f3n de cada m\u00f3dulo con la tesis y tabla.")),
          tags$li(HTML("<b>Buscar</b> (lupa o Ctrl+K): m\u00f3dulos, temas, conceptos y f\u00f3rmulas."))))),
      column(6, pbox("De d\u00f3nde viene el contenido", icon_name = "book", status = "info",
        tags$ul(class = "gold-list",
          tags$li("M\u00f3dulos, temarios y duraci\u00f3n: el folleto de la carrera T\u00e9cnico en Automatizaci\u00f3n Industrial (inicio el 3 de abril de 2000)."),
          tags$li(paste0("Notas, ejemplos resueltos, f\u00f3rmulas, diagramas y autoevaluaciones (", ntabs, " pesta\u00f1as): escritos para cada tema a partir de la bibliograf\u00eda de cada m\u00f3dulo (Gussow, Hayt, Malvino, Tocci, Hermosa, Zaks, Rojas, Brey, Angulo, Navarro, Ogata, Bolton, Barrientos y otros), con fichas verificables en la pesta\u00f1a Bibliograf\u00eda.")),
          tags$li("Los datos del veh\u00edculo (PIC a 4 MHz, 9 600 baudios, MD22 en 0x58, generador a 5 Hz, curvatura saturada a 2.0 m\u207b\u00b9, etc.) vienen de la tesis CPM de Jos\u00e9 Francisco Zubizarreta Rodr\u00edguez (2026)."),
          tags$li("Los simuladores son ilustrativos: usan las f\u00f3rmulas de libro de cada tema, no mediciones."))))),
    fluidRow(
      column(6, pbox("A\u00f1adir o editar contenido", icon_name = "edit", status = "dark",
        tags$p(HTML("Cada m\u00f3dulo tiene un archivo <code>data/units/M01.json</code> \u2026 <code>M13.json</code> con su Panorama y sus pesta\u00f1as; el plan (m\u00f3dulos, semanas, temario, bibliograf\u00eda y relaci\u00f3n con la tesis) est\u00e1 en <code>data/plan.json</code>. Para a\u00f1adir una pesta\u00f1a basta con a\u00f1adir un elemento a <code>tabs</code>.")),
        tags$p(HTML("La app de la tesis est\u00e1 en la carpeta <code>tesis/</code> y se carga en su propio entorno; su estilo tiene alcance <code>.tesis-scope</code> (<code>www/css/tesis.css</code>).")))),
      column(6, pbox("Paleta y dise\u00f1o", icon_name = "palette", status = "teal",
        tags$div(class = "palette-row", lapply(list(c("Azul cl\u00e1sico", "#0F4C81"), c("Azul brillante", "#3E93EF"), c("Azul p\u00e1lido", "#E5EBF6"), c("Blanco", "#FFFFFF")),
          function(p) tags$div(class = "pal-swatch", tags$div(class = "pal-chip", style = paste0("background:", p[2])), tags$b(p[1]), tags$br(), tags$code(p[2])))),
        tags$p(class = "small-p", style = "margin-top:10px", "Los cuatro tonos de la imagen de referencia, en la interfaz, los diagramas y las gr\u00e1ficas. El logotipo conserva el azul propio de CPM."))))
  )
}
