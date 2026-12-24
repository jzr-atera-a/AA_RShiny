# TEC IMT Course App: Ingeniero en Mecatrónica (plan IMT04)

App en R Shiny con el plan de estudios IMT04 del Tecnológico de Monterrey organizado por semestre y por materia, toda en español.

## Ejecutar

```r
install.packages(c("shiny", "shinydashboard", "jsonlite", "htmltools", "plotly", "DT",
                   "pdftools", "xml2", "readxl"))          # pdftools, xml2 y readxl solo para Importar material
shiny::runApp(".")                                          # desde la carpeta de la app
```

`shinyFiles` es opcional: si está instalado aparece el botón «Examinar…» para elegir la carpeta del material. La app funciona sin internet; solo las tipografías Inter y JetBrains Mono se descargan de Google Fonts si hay conexión.

## Organización

Menú lateral:

- **Inicio**: perfil del egresado, los cuatro pilares de la mecatrónica, los semestres, la carga por semestre y los créditos por área.
- **Plan de estudios**: tiene cuatro pestañas.
  - Mapa curricular: las 67 materias, coloreadas por área.
  - Seriación: el mapa de requisitos y las materias llave.
  - Carga académica.
  - Tabla filtrable de todas las materias.
- **Semestres**: el remedial y del 1.º al 9.º. Cada semestre abre con un **Resumen** y tiene **una pestaña horizontal por materia**. El resumen incluye tarjetas, horas por materia, créditos por área y la seriación del semestre.
- **Importar material**: lee tus archivos desde otro disco o carpeta.
- **Acerca de**.
- **Buscar** (lupa o Ctrl+K): materias, temarios, temas, conceptos, fórmulas y el material importado.

### Cada materia

1. **Descripción del curso**, en un recuadro en la parte superior. Es la descripción oficial redactada a partir de la ficha de SAMP o del programa sintético del departamento. Incluye enlaces a la ficha oficial y la fuente.
2. **Ficha de la materia**: clave, semestre, área, tipo y horas CL-L-U-CA. También muestra los requisitos (con enlaces) y las materias a las que abre paso.
3. **Temario oficial** y **bibliografía**.
4. **Pestañas de estudio**:
   - **Panorama**: lo que aprenderás, resultados, temas, el temario de un vistazo y la ruta de seriación.
   - **Tema 1, 2…**, **Laboratorio** o **Proyecto**: notas, conceptos clave, fórmulas, ejemplo resuelto, aplicaciones, diagramas y gráficas, y autoevaluación.
   - **Material del curso**: lo importado desde tu disco.

Los diagramas se pueden animar: botón «Animar este diagrama», con velocidad de 0.25x a 2x. Las curvas (respuestas al escalón, Bode, transitorios RC, distribuciones, Taylor, fatiga, VPN, etc.) se calculan con las fórmulas del propio tema.

Cada materia se construye la primera vez que se abre y queda en caché. Por eso la primera página carga rápido.

## Importar material (otro disco duro)

1. Escribe o elige la carpeta (por ejemplo `D:/Mecatronica` o una unidad USB). Se recuerda para la próxima vez. Para fijar una carpeta por defecto, edita `data/config.json` (`"material_dir": "D:/Mecatronica"`).
2. Pulsa **Explorar carpeta**. Cada archivo se asigna a una materia de dos maneras:
   - por **clave** en el nombre del archivo o de una carpeta (`MR00021`, `MR 00021`, `mr-00021`);
   - o por el **nombre de la materia** (sin acentos: `.../Ingenieria de control/...`).

   Lo no reconocido queda «sin asignar». Escribe la clave en la columna *Materia* para asignarlo a mano.
3. Pulsa **Extraer y poblar pestañas**. Se lee el texto que ya está dentro de los archivos PDF, Word, PowerPoint, Excel, texto y HTML. No usa OCR, ni internet, ni servicios de pago. Se escribe `data/material/<clave>.json` con:
   - los archivos, sus páginas, palabras, títulos y un extracto;
   - los temas del temario que aparecen en el material;
   - los términos más frecuentes.

   La pestaña **Material del curso** se actualiza al instante. El texto extraído queda en caché por archivo, así que la siguiente importación solo lee lo nuevo o modificado.

## Archivos

| Ruta | Contenido |
|---|---|
| `data/plan.json` | Programa, áreas, semestres y las 67 materias: horas, requisitos, descripción, temario, bibliografía, fuente y URL de SAMP |
| `data/units/<clave>.json` | Panorama y pestañas de estudio de cada materia (113 pestañas, 409 visuales) |
| `data/material/` | Material importado (se crea al importar) |
| `data/config.json` | Carpeta por defecto del material |
| `R/plan.R` | Carga del plan y seriación |
| `R/views.R` | Páginas de semestre y de materia, mapa de seriación SVG y pestañas diferidas |
| `R/units.R` | Pestañas de estudio |
| `R/diagrams.R`, `R/diagram_story.R` | Diagramas SVG y su animación |
| `R/charts.R` | Gráficas plotly y bloques visuales |
| `R/material.R`, `R/extract_engine.R` | Importación de material |
| `R/nav.R` | Navegación |
| `R/search.R` | Búsqueda |
| `modules/` | Inicio, Plan de estudios, Importar material y Acerca de |
| `www/css/theme.css` | Paleta Neural: Neural Gray `#8E99AB`, Neural Dark `#111827`, Neural Blue `#2563EB` y sus tintes |
| `tests/test_app.R` | Pruebas: totales del plan, todos los diagramas y gráficas, importación, búsqueda y servidor |

## Añadir o editar contenido

- Para añadir una pestaña a una materia, agrega un elemento a `tabs` en `data/units/<clave>.json`. Sus tipos posibles son `unit`, `lab`, `practice`, `project`, `assessment` y `exam`. No hay que tocar código.
- Los campos de una pestaña son: `title`, `tagline`, `topics`, `lead`, `sections` (`h`, `p`, `bullets`), `concepts`, `formulas`, `example`, `cases`, `visuals`, `takeaways` y `check`.
- Tipos de visual:
  - **diagramas**: `chevrons`, `grid`, `hub`, `cycle`, `layers`, `funnel`, `tree`, `matrix`, `flow`, `fishbone`, `timeline`;
  - **gráficas**: `line` (con `xlog` y `ylog`), `bar`, `grouped`, `donut`, `waterfall`, `range`, `gantt`, `milestones`;
  - **bloques**: `table`, `steps`, `versus`, `cards`.
- Para cambiar una descripción, un requisito o el temario, edita `data/plan.json`.

## Fuentes

- **Horas y créditos**: el plan IMT04 en SAMP (`samp.itesm.mx/Programas/VistaPrograma?clave=IMT04`). Los totales por semestre se verifican en las pruebas.
- **Descripciones, temarios, requisitos y bibliografía**: fichas de cada materia en SAMP (`samp.itesm.mx/Materias/VistaPreliminarMateria?clave=...`) y programas sintéticos y analíticos de los departamentos del ITESM (`sitios.itesm.mx/va/...`).
  - Las descripciones están redactadas a partir de esas fichas.
  - Donde la ficha de este plan no publica temario o requisitos, la materia lo indica con una nota.
- **Notas de estudio, ejemplos, gráficas y diagramas**: escritos para cada tema del temario oficial.

## Registro

`~/.tec_imt_app/app_log.txt` (en Windows, `Documentos/.tec_imt_app/`).
