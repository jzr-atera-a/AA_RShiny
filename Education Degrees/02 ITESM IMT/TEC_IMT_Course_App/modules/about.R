# modules/about.R - Acerca de: how the app is organised, where the content comes from, and how to extend it.

about_ui <- function(id) {
  nunits <- sum(vapply(UNITS, function(u) length(u$tabs), 0L))
  tagList(
    hero(kicker = "Herramientas", num = "/ i", title = "Acerca de la app",
         subtitle = "C\u00f3mo est\u00e1 organizada, de d\u00f3nde viene el contenido y c\u00f3mo ampliarlo.", badges = c(paste0("v", APP_VERSION), "R + Shiny", "Sin conexi\u00f3n")),
    fluidRow(
      column(6, pbox("Organizaci\u00f3n", icon_name = "sitemap", status = "primary",
        tags$ul(class = "gold-list",
          tags$li(HTML("<b>Semestres</b> (men\u00fa lateral): uno por semestre, del remedial al noveno. Cada materia es una pesta\u00f1a horizontal.")),
          tags$li(HTML("<b>Cada materia</b> abre con su descripci\u00f3n oficial, la ficha (horas CL-L-U-CA, requisitos, a qu\u00e9 abre paso), el temario y la bibliograf\u00eda.")),
          tags$li(HTML("Debajo, sus pesta\u00f1as de estudio: <b>Panorama</b> (temario de un vistazo y seriaci\u00f3n), <b>Tema 1, 2\u2026</b>, <b>Laboratorio</b> o <b>Proyecto</b>.")),
          tags$li(HTML("<b>Plan de estudios</b>: mapa curricular, mapa de seriaci\u00f3n, carga acad\u00e9mica y tabla de todas las materias.")),
          tags$li(HTML("<b>Buscar</b> (lupa arriba a la derecha o Ctrl+K): materias, temas, conceptos y f\u00f3rmulas."))))),
      column(6, pbox("De d\u00f3nde viene el contenido", icon_name = "book", status = "info",
        tags$ul(class = "gold-list",
          tags$li(HTML("Horas y cr\u00e9ditos: el plan IMT04 en <a href='https://samp.itesm.mx/Programas/VistaPrograma?clave=IMT04&modoVista=Areas&idioma=ES&cols=0' target='_blank'>SAMP</a>.")),
          tags$li("Descripciones, temarios, requisitos y bibliograf\u00eda: la ficha de cada materia en SAMP y los programas sint\u00e9ticos y anal\u00edticos de cada departamento del Tec. Las descripciones est\u00e1n redactadas a partir de esas fichas; cada materia enlaza a su ficha oficial."),
          tags$li(paste0("Notas de estudio, ejemplos resueltos, gr\u00e1ficas y diagramas (", nunits, " pesta\u00f1as): escritos para cada tema del temario; las curvas se calculan con las f\u00f3rmulas del propio tema.")),
          tags$li("Extraer material: lee tus carpetas y escribe un archivo de texto por semestre (Remedial, Semestre 1 \u2026 9) en la carpeta de salida que elijas; no modifica las pesta\u00f1as."))))),
    fluidRow(
      column(6, pbox("A\u00f1adir o editar contenido", icon_name = "edit", status = "dark",
        tags$p(HTML("Cada materia tiene un archivo <code>data/units/&lt;clave&gt;.json</code> (por ejemplo <code>MR00021.json</code>) con su Panorama y sus pesta\u00f1as. Para a\u00f1adir una pesta\u00f1a basta con a\u00f1adir un elemento a <code>tabs</code>; no hay que tocar c\u00f3digo.")),
        tags$p(HTML("El plan completo (materias, horas, requisitos, descripciones) est\u00e1 en <code>data/plan.json</code>. El material extra\u00eddo se guarda por defecto en <code>data/extracted/</code> (un archivo <code>TEC_IMT_&lt;Semestre&gt;_contenido.txt</code> por semestre) y el \u00edndice para reanudar en <code>data/extracted/_index/</code>.")))),
      column(6, pbox("Paleta y dise\u00f1o", icon_name = "palette", status = "teal",
        tags$div(class = "palette-row", lapply(list(c("Neural Gray", "#8E99AB"), c("Neural Dark", "#111827"), c("Neural Blue", "#2563EB"), c("Blue 300", "#7FA2F7"), c("Gray 200", "#E2E6EC")),
          function(p) tags$div(class = "pal-swatch", tags$div(class = "pal-chip", style = paste0("background:", p[2])), tags$b(p[1]), tags$code(p[2])))),
        tags$p(class = "small-p", "Tonos azules y grises en toda la interfaz, los diagramas y las gr\u00e1ficas."))))
  )
}
