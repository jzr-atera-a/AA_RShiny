# CPM · Técnico en Automatización Industrial — app de la carrera

App en R Shiny con los 13 módulos de la carrera **Técnico en Automatización Industrial** de CPM (Colegio y Proyectos en Microelectrónica, S.C.) y, como proyecto integrador, la app completa de la tesis:

> Zubizarreta Rodríguez, J. F. (2026) *Integración progresiva de elementos de microelectrónica y robótica en un sistema de navegación autónoma con Realidad Aumentada*. CPM, Ciudad de México.

## Cómo ejecutarla

1. Instala R (4.1 o posterior) y, una sola vez, los paquetes:
   ```r
   install.packages(c("shiny", "shinydashboard", "jsonlite", "htmltools", "plotly", "DT"))
   ```
2. Abre `app.R` en RStudio y pulsa **Run App**, o desde la consola de R, en esta carpeta:
   ```r
   shiny::runApp(".")
   ```

Funciona sin conexión a internet. Lo único que usa la red es el resaltado de color de los listados de código en los apéndices de la tesis (highlight.js); sin red, los listados se ven igual pero en un solo color.

## Organización

**Barra lateral**

- **Inicio** · **Plan de estudios** · **Mi progreso**
- **Módulos de la carrera**: una entrada por módulo, del I (Fundamentos de la Electricidad) al XIII (Robótica).
- **Proyecto integrador · Tesis CPM**: el grupo con todo el contenido de la app de la tesis: capítulos 1 a 8, laboratorio de seguimiento, análisis de pruebas en R, plan de estudios y tesis, bibliografía, apéndices y anexos.
- **Acerca de**

**Cada módulo** tiene pestañas horizontales:

| Pestaña | Contenido |
|---|---|
| Panorama | Indicadores, papel del módulo en la tesis CPM, resultados de aprendizaje, ficha, ruta de estudio y seriación |
| Tema 1 … Tema n | Una por tema principal del temario: notas, ejemplo resuelto, conceptos clave, fórmulas, diagramas y gráficas, preguntas de repaso |
| Diagrama animado | Arquitectura del módulo con reproductor paso a paso, al estilo de Agent Forge Academy, exportable a SVG y PNG |
| Conceptos y fórmulas | Fórmulas en LaTeX (KaTeX) y derivaciones paso a paso |
| Simulador | Simuladores interactivos con controles deslizantes (Plotly) |
| Autoevaluación | Cuestionario con explicación, prueba de salida y nivel de dominio |
| Bibliografía | Referencias del módulo en estilo Harvard |

## Contenido en cifras

- 13 módulos, 58 temas principales, 110 pestañas de estudio
- 13 diagramas animados, 24 simuladores, 13 autoevaluaciones
- 25 referencias bibliográficas verificables (editorial, año y, cuando existe, ISBN)

## Fuentes

- Módulos, temario y duración: folleto de la carrera *Técnico en Automatización Industrial* (inicio el 3 de abril de 2000).
- Contenido técnico: Gussow; Hayt, Kemmerly y Durbin; Malvino y Bates; Boylestad y Nashelsky; Coughlin y Driscoll; Rashid; Tocci y Widmer; Hermosa Donate; Floyd; Mano y Kime; Zaks; Rojas Ponce; Zilog; Brey; Angulo Usategui; Microchip; Navarro Viadana; Ogata; Pallás Areny; Bolton; Barrientos y otros; Craig. Las fichas completas están en la pestaña Bibliografía de cada módulo.
- Datos del vehículo y del proyecto integrador: tesis CPM (2026) y Zubizarreta Rodríguez y Ayala Solares (2008), *Control de vehículo robótico por Inteligencia Artificial*, ITESM.

Los simuladores son **ilustrativos**: aplican las fórmulas de libro de cada tema y no sustituyen a las mediciones.

## Archivos

```
app.R, global.R            arranque, interfaz y servidor
R/                         motor: navegación, páginas, diagramas, gráficas, simuladores (R/z_sims_cpm.R), tesis (R/tesis.R)
modules/                   Inicio, Plan de estudios, Acerca de
data/plan.json             carrera, bloques, módulos, temario, bibliografía y relación con la tesis
data/units/M01..M13.json   pestañas de estudio de cada módulo
tesis/                     app de la tesis (código y datos), cargada en su propio entorno
www/                       estilos (css/cpm.css: paleta), scripts, KaTeX, imágenes, logotipo CPM
tools/practice/            ejecutor de los laboratorios de código
```

## Paleta

| Azul clásico | Azul brillante | Azul pálido | Blanco |
|---|---|---|---|
| `#0F4C81` | `#3E93EF` | `#E5EBF6` | `#FFFFFF` |

El avance de cada estudiante (cuestionarios y pruebas de salida) se guarda en su computadora, en la carpeta de datos de usuario de R (`tools::R_user_dir("CPM_TAI_Course_App", "data")`).
