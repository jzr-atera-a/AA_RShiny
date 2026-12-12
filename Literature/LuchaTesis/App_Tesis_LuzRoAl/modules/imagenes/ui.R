imagenes_ui <- function(id) {
  ns <- NS(id)
  div(
    class = "explorer-tabs",
    tabsetPanel(
      id = ns("subtabs"), type = "tabs", selected = "buscar",

      # ------------------------------------------------------------ 1. Search
      tabPanel(
        title = "1. Buscar imágenes", value = "buscar", icon = icon("search"),
        fluidRow(
          column(4,
            box(title = tagList(icon("images"), " ¿Para qué parte de la tesis?"), status = "primary", solidHeader = TRUE, width = NULL,
                uiOutput(ns("partSel")),
                actionButton(ns("suggest"), "Que Claude me sugiera qué buscar", class = "btn-warning btn-big", icon = icon("lightbulb"),
                             style = "width: 100%; white-space: normal;"),
                uiOutput(ns("suggestions")),
                textInput(ns("q"), "¿Qué busco?", width = "100%", placeholder = "p. ej. Palacio Nacional 1980"),
                uiOutput(ns("fuentesUI")),
                actionButton(ns("search"), "Buscar imágenes", class = "btn-primary btn-big", icon = icon("search"), style = "width: 100%;"),
                div(class = "wm-hint", style = "margin-top: 10px;",
                    "Solo aparecen imágenes cuya licencia viene en los datos de la propia fuente. Si una imagen no tiene licencia clara, no se ofrece.")),
            box(title = "Qué significa cada etiqueta", status = "info", solidHeader = TRUE, width = NULL,
                div(class = "lic-legend",
                    div(span(class = "lic lic-green", "Dominio público"), " Se puede usar libremente. Igual se da el crédito."),
                    div(span(class = "lic lic-blue", "CC BY / CC BY-SA"), " Se puede usar ", tags$b("dando crédito"), " al autor y a la fuente."),
                    div(span(class = "lic lic-orange", "CC BY-NC"), " Uso no comercial (una tesis lo es), ", tags$b("dando crédito"), "."),
                    div(span(class = "lic lic-gray", "Con derechos"), " No se descarga: solo se cita en la tesis con su enlace.")))
          ),
          column(8,
            box(title = tagList(icon("th"), " Resultados"), status = "primary", solidHeader = TRUE, width = NULL,
                uiOutput(ns("resBar")),
                uiOutput(ns("results"))))
        )
      ),

      # ------------------------------------------------------------ 2. My images
      tabPanel(
        title = "2. Mis imágenes", value = "mias", icon = icon("images"),
        uiOutput(ns("mineStats")),
        fluidRow(column(12, box(title = "Las imágenes de mi tesis, en el orden en que aparecen", status = "primary", solidHeader = TRUE, width = NULL,
                                uiOutput(ns("mine")))))
      ),

      # ------------------------------------------------------------ 3. Help
      tabPanel(
        title = "3. Derechos y cómo funciona", value = "ayuda", icon = icon("info-circle"),
        fluidRow(
          column(6, box(title = "¿De dónde vienen las imágenes?", status = "primary", solidHeader = TRUE, width = NULL,
            tags$ul(class = "guide-list",
              tags$li(HTML("<b>Wikimedia Commons</b>: el archivo de imágenes libres de Wikipedia. Cada imagen trae su autor y su licencia.")),
              tags$li(HTML("<b>Openverse</b>: buscador de obras con licencia abierta de museos, bibliotecas y archivos. Las fotos subidas por particulares (como Flickr) no se muestran, salvo que el administrador lo permita.")),
              tags$li(HTML("<b>Biblioteca del Congreso de los Estados Unidos</b>: muchas fotografías históricas, también de México. Si no dice “sin restricciones conocidas”, solo se cita.")),
              tags$li(HTML("<b>Smithsonian</b>: millones de imágenes en dominio público (CC0). Necesita una clave gratuita que se escribe en Administrador."))))),
          column(6, box(title = "Cómo usarlas bien en la tesis", status = "success", solidHeader = TRUE, width = NULL,
            tags$ol(class = "guide-list",
              tags$li("Elija la parte de la tesis y pídale a Claude ideas de qué buscar, o escriba usted la búsqueda."),
              tags$li("Pida a Claude que revise los resultados: le dice cuáles sirven y le propone un pie de figura."),
              tags$li("Guarde la imagen: la app la descarga, le pone número de figura y crea su referencia en formato Harvard."),
              tags$li("Al armar la tesis completa (Administrador), las figuras aparecen en su lugar con su pie y su crédito, y se agrega un índice de figuras."),
              tags$li(HTML("<b>Claude no decide los derechos</b>: el autor y la licencia vienen siempre de la fuente. Aun así, revise la página original antes de entregar la tesis."))))))
      )
    )
  )
}
