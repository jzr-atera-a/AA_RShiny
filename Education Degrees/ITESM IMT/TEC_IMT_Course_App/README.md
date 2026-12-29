# TEC IMT Course App: Ingeniero en Mecatrónica (plan IMT04)

App en R Shiny con el plan de estudios IMT04 del Tecnológico de Monterrey organizado por semestre y por materia, toda en español.

## Ejecutar

```r
install.packages(c("shiny", "shinydashboard", "jsonlite", "htmltools", "plotly", "DT",
                   "pdftools", "xml2", "readxl", "callr", "processx", "ps", "qpdf"))   # solo para Extraer material
shiny::runApp(".")                                          # desde la carpeta de la app
```

`shinyFiles` es opcional: si está instalado aparece el botón «Examinar…» para elegir las carpetas en Extraer material. La app es autónoma y funciona sin internet: las tipografías (Inter y JetBrains Mono) y KaTeX van incluidas en `www/`.

En RStudio conviene `shiny::runApp(".", launch.browser = TRUE)`: abre la app en el navegador del sistema. Si se usa la ventana de RStudio, los enlaces externos (ficha SAMP, «Programa sintético del departamento») se abren igualmente en el navegador predeterminado.

## Organización

Menú lateral:

- **Inicio**: perfil del egresado, los cuatro pilares de la mecatrónica, los semestres, la carga por semestre y los créditos por área.
- **Plan de estudios**: tiene cuatro pestañas.
  - Mapa curricular: las 67 materias, coloreadas por área.
  - Seriación: el mapa de requisitos y las materias llave.
  - Carga académica.
  - Tabla filtrable de todas las materias.
- **Semestres**: el remedial y del 1.º al 9.º. Cada semestre abre con un **Resumen** y tiene **una pestaña horizontal por materia**. El resumen incluye tarjetas, horas por materia, créditos por área y la seriación del semestre.
- **Extraer material**: lee tus carpetas (otro disco, USB, Google Drive) y escribe un archivo de texto por semestre.
- **Acerca de**.
- **Buscar** (lupa o Ctrl+K): materias, temarios, temas, conceptos y fórmulas.

### Cada materia

1. **Descripción del curso**, en un recuadro en la parte superior. Es la descripción oficial redactada a partir de la ficha de SAMP o del programa sintético del departamento. Incluye enlaces a la ficha oficial y la fuente.
2. **Ficha de la materia**: clave, semestre, área, tipo y horas CL-L-U-CA. También muestra los requisitos (con enlaces) y las materias a las que abre paso.
3. **Temario oficial** y **bibliografía**.
4. **Pestañas de estudio**:
   - **Panorama**: lo que aprenderás, resultados, temas, el temario de un vistazo y la ruta de seriación.
   - **Tema 1, 2…**, **Laboratorio** o **Proyecto**: notas, conceptos clave, fórmulas, ejemplo resuelto, aplicaciones, diagramas y gráficas, y autoevaluación.

Los diagramas se pueden animar: botón «Animar este diagrama», con velocidad de 0.25x a 2x. Las curvas (respuestas al escalón, Bode, transitorios RC, distribuciones, Taylor, fatiga, VPN, etc.) se calculan con las fórmulas del propio tema.

Cada materia se construye la primera vez que se abre y queda en caché. Por eso la primera página carga rápido.

## Proyecto integrador: la tesis (8.º y 9.º)

Las materias MR00038 y MR00039 contienen la tesis «Control de vehículo robótico por Inteligencia Artificial» de José Francisco Zubizarreta Rodríguez (Tec de Monterrey, CCM, diciembre de 2008), dividida según sus propias etapas:

- **MR00038 · Proyectos I (8.º):** Introducción, Cap. 1 Marco teórico, Cap. 2 Rediseño mecánico y Cap. 3 Sistema de control.
- **MR00039 · Proyectos II (9.º):** Cap. 4 Visión computacional, Cap. 5 Planeación del movimiento, Cap. 6 Resultados, Conclusiones y Cap. 7 Trabajo futuro, Referencias en estilo Harvard y Anexos A–K (con los programas de MATLAB® de los anexos B, D y H).

Las gráficas se calcularon con los datos de la tesis (tablas 2.1 y 3.1, anexo B y anexo H) y están guardadas en `data/units/MR00038.json` y `data/units/MR00039.json`.

## Herramientas de estudio (adaptadas de AgentForge Academy)

Las 67 materias del plan tienen herramientas de estudio interactivas, en pestañas nuevas dentro de cada materia:

- **Diagrama animado (67 materias):** muestra cómo funciona la materia (lazo de control, cadena de medición, microcontrolador, paquete TCP/IP, arquitectura de la tesis…) en capas y bloques por tipo.
  - Botones Reproducir, paso anterior y siguiente, y control de velocidad.
  - Puntos que viajan por las conexiones activas, con el «qué pasa y por qué» de cada paso.
  - Exportación a SVG y PNG.
  - Decisiones de diseño, una tabla de bloques y las referencias en estilo Harvard con botón Copiar.
- **Simulador (52 materias, 36 simuladores):** controles deslizantes, una gráfica Plotly y los paneles «Calculado por la app» y «Cómo leerlo». Algunos ejemplos:
  - tiro parabólico, RC, RLC (Bode), rectificador, amplificador operacional;
  - PID, muestreo y ZOH, motor de CD, viga, cuatro barras;
  - pared compuesta, tubería, límite central, X̄-R y Cpk, VPN y TIR;
  - Taylor, Simpson, Karnaugh, PWM, subredes;
  - control difuso, energía eólica y solar, maquinado, balanceo de línea;
  - puente de Wheatstone y ADC, convolución de imágenes, brazo 2R, regresión, ordenamiento, campo eléctrico, ondas, esfuerzo-deformación, gas ideal.
- **Laboratorio de código (35 materias, 55 ejercicios en R):**
  - Editor Ace con resaltado de R; Ctrl+Enter ejecuta.
  - Pruebas ocultas que comparan tu resultado con la solución de referencia, en un proceso de R aparte con límite de tiempo.
  - Pistas y la solución.
- **Autoevaluación (67 materias):**
  - Cuestionario de 5 preguntas con la explicación de cada respuesta (335 en total).
  - Prueba de salida: escribes tu respuesta, ves los puntos clave y te autoevalúas.
  - Tarjeta de dominio de la materia con el siguiente paso recomendado.
- **Panorama de cada semestre:** logros esperados, un diagrama animado del semestre y las referencias.
- **Mi progreso** (menú lateral): el dominio de cada materia y el promedio por semestre.
  - Se guarda en esta computadora (`tools::R_user_dir("TEC_IMT_Course_App", "data")/progreso.csv`), así que sobrevive a reinstalar la app.
  - Cambia la carpeta con la variable de entorno `TEC_PROGRESS_DIR`.

**Semestres 6.º y 7.º (RMIT, 2007).** El material se asigna según el mapeo que confirmaste:

| Materia de RMIT | Materias de IMT revalidadas |
|---|---|
| EEET2105 Industrial Automation | E00007 + MR00036 |
| EEET2290 Network Engineering | CS00881 + VA00801 |
| EEET2096 Computer Systems Eng. 3 | CS00002 + MR00022 |
| MIET2062 Renewable Energy Systems | VA00802 |
| EEET2109/2110 Mechatronics and Control | MR00021 |
| MANU2095 Manufacturing Systems | M00007 + IN00852 |
| MIET2095 Thermofluid Mechanics | M00005 |
| EEET2171 Intelligent Systems | OP00811 |

- La carpeta «Sistemas de Percepción» (8.º) pasó a OP00812.
- Las carpetas de 7.º que la extracción aún no leyó aparecen como «Archivos pendientes de extracción» en «Tu material». Son Manufacturing Systems, Mechatronics and Control y Thermofluid Mechanics.

**Requisitos:** los mismos paquetes de siempre. El laboratorio de código usa `Rscript` de tu instalación de R. El editor y el motor de diagramas van incluidos en `www/` (Ace: licencia BSD, en `www/ace/LICENSE.txt`).

## Conceptos y fórmulas (LaTeX)

30 materias cuantitativas tienen la pestaña **«Conceptos y fórmulas»**, escrita a partir de su temario y del texto de tus archivos:

- **Matemáticas y física:** MA00801, MA00815, MA00816, MA00817, MA00841, F00811, M00823.
- **Estadística y calidad:** MA00835, IN00852, MR00002, IN00861.
- **Programación y sistemas digitales:** CB00801, CB00822, CB00823, CS00002, MR00033, MR00034, MR00035, CS00881, MR00037.
- **Control y sistemas inteligentes:** MR00021, MR00022, MR00007, OP00811.
- **Circuitos, electrónica y actuadores:** E00831, E00832, E00854, E00861, E00006, E00007.

Cada pestaña contiene:

- la idea central y las ideas clave;
- de 4 a 7 fórmulas tipografiadas con KaTeX, con sus variables («donde …») y notas;
- derivaciones que se recorren paso a paso (Anterior, Siguiente paso, Ver todo), cada paso con su porqué;
- un ejemplo resuelto con números;
- gráficas interactivas con «Qué muestra»;
- errores comunes y puntos para recordar;
- las fórmulas y preguntas encontradas en tus propios apuntes y exámenes de esa materia.

El contenido se genera con `content/learn/sk*.py` (función `K(...)`) y queda en `data/units/<clave>.json` con `kind = "conceptos"`.

## Tu material (semestres 1.º a 9.º)

El contenido de los archivos de texto por semestre (los que escribe **Extraer material**) ya está incorporado a la app como contenido fijo en `data/material/` (51 materias, 1151 documentos con texto, 1000 preguntas, 324 programas, 186 libros y manuales de referencia). Los semestres 6.º y 7.º (RMIT) se asignan a las materias IMT con la equivalencia confirmada. Del 7.º semestre solo está incorporada la parte extraída hasta ahora; tres carpetas (Manufacturing Systems, Mechatronics and Control, Thermofluid Mechanics) quedan como pendientes.

- **Menú › Tu material**: panorama de la carrera. Indicadores, actividad mes a mes con franjas por semestre, Pareto de documentos por materia, flujo semestre → materia → tipo de documento (sankey), mapa de calor materia × tipo, mapa de palabras (treemap), grafo de materias conectadas por el vocabulario que comparten y la tabla de todos los documentos.
- **Pestaña «Tu material» en cada materia** (la última, junto a Repaso): resumen por parciales; actividad en el tiempo; tipos de documento (Pareto); mapa de documentos; cobertura del temario oficial por parcial; grafo interactivo de términos (arrastrar, acercar, «Desenredar», «Ajustar a la vista»); términos característicos (tf-idf); lector de documentos con filtros y búsqueda en el texto completo; banco de preguntas con «Pregunta al azar»; fórmulas; tus programas; y libros de referencia (solo título y estructura, por derechos de autor).
- Las gráficas siguen el estilo del Atera Operations Hub: título, ejes con unidades, panel «Calculado por la app», panel «Cómo leer la gráfica» y animación de entrada.
- La búsqueda (lupa o Ctrl+K) incluye ahora el texto de tus documentos y tus preguntas.
- Privacidad: se eliminaron correos, matrícula, teléfonos, direcciones y listas de integrantes. También se excluyeron documentos personales (CV y similares) y la tesis compartida.
- **Texto completo:** el lector muestra los primeros 60 000 caracteres de cada documento. Los 16 documentos más largos guardan su texto íntegro en `data/material/full/` y el botón «Mostrar el texto completo» lo carga al momento, así no se pierde nada.
- Extraer material no modifica `data/material/`; sigue escribiendo solo los archivos de texto en la carpeta que elijas.

## Extraer material (Herramientas › Extraer material)

Es la misma herramienta que **Admin** en la app del MBA de Cambridge (JBS), con semestres en lugar de trimestres. Lee tus carpetas en esta computadora y escribe **un archivo de texto legible por semestre** en la carpeta de salida que elijas, materia por materia y archivo por archivo:

`<carpeta de salida>/TEC_IMT_Remedial_contenido.txt`, `TEC_IMT_Semestre_1_contenido.txt` … `TEC_IMT_Semestre_9_contenido.txt`

La carpeta de salida por defecto es `data/extracted/`. **La app no llena ni modifica las pestañas de las materias**: los archivos de texto son el resultado, para revisarlos o compartirlos y escribir después el contenido de cada materia.

1. **Carpetas de origen.** Elige con **Examinar…** (unidades, OneDrive, Google Drive, Documentos, Escritorio) o escribe:
   - la **carpeta principal** de la carrera: dentro se detectan las carpetas de semestre por su nombre (`Semestre 3`, `3er semestre`, `Tercer semestre`, `Sem 03`, `S3`, `3`, `Remedial`) y se llenan los campos; o
   - la carpeta de **cada semestre** directamente.

   Cada carpeta de semestre debe tener **una subcarpeta por materia**; también se leen las subcarpetas dentro de cada materia. La materia se reconoce por la **clave** en el nombre de la carpeta (`MR00021`, `MR 00021`) o por su **nombre** (con o sin acentos).
2. **Opciones.** Una casilla por formato (PDF, Word, PowerPoint, Excel, notas de texto, datos y código, páginas web, imágenes, enlaces de Google, otros), un límite de tamaño opcional y un límite de tiempo por paso. Gratis y sin conexión: sin OCR, sin IA, sin internet.
3. **Explorar carpetas** y revisa la tabla *Materias encontradas*. Doble clic para corregir la clave o para escribir No en *Incluir*.
4. **Iniciar / reanudar.** Corre en un proceso de R aparte, así que puedes seguir usando la app (o cerrarla). Muestra el % total y por materia, el tiempo restante y el archivo actual; **Pausar**, **Detener ya**, **Omitir este archivo**, **Reintentar partes fallidas**, **Reconstruir archivos de texto** y **Abrir carpeta de salida**.
5. **Archivos de texto.** Descarga cada archivo o revisa una vista previa.

Todos los formatos vienen marcados. Cada archivo se identifica por su **contenido**, no solo por la extensión (un `.pdf` que en realidad es una página web se lee como página web), y cada formato tiene lectores de respaldo, así que un archivo dañado o un programa faltante no deja el texto fuera. Todo es gratis y sin conexión: sin OCR, sin IA, sin internet.

| Formato | Qué se extrae | Si el archivo está dañado o falta un programa |
|---|---|---|
| PDF | Texto de cada página, título y autor, marcadores; se señalan páginas con gráficas o escaneadas | Se repara (bytes basura antes del encabezado, tabla de referencias rota) con qpdf; si aun así no abre, el texto se recupera directamente de sus flujos de contenido, decodificando los mapas de caracteres de las fuentes (ToUnicode). Si el archivo está incompleto y no conserva sus fuentes, se indica con claridad |
| Word .docx .docm | Títulos, listas, tablas, ecuaciones, notas al pie y finales, comentarios, encabezados y pies, controles de contenido, cuadros de texto, gráficas, imágenes con texto alternativo | Todo el texto de cada parte XML del paquete |
| Word .doc (97-2003) | Lector propio en R: todo el texto del documento en orden (cuerpo, tablas, notas, encabezados) | LibreOffice si está instalado; después, el texto guardado en el binario |
| PowerPoint .pptx .pptm .ppsx | Por diapositiva: título, viñetas, tablas, datos de gráficas, SmartArt, conexiones entre formas, notas del orador, y cualquier otro texto (formas agrupadas, WordArt) | Todo el texto de cada diapositiva |
| PowerPoint .ppt .pps (97-2003) | Lector propio en R: texto por diapositiva y notas del orador, sin el texto de los patrones | LibreOffice; después, el texto guardado en el binario |
| Excel .xlsx .xlsm | Cada hoja completa (todas las filas y columnas usadas), cada fórmula con su valor, rangos con nombre, datos de gráficas | — |
| Excel .xls | Cada hoja completa (readxl) | Lector de archivos binarios de Office |
| OpenDocument .odt .odp .ods | Lector propio en R: títulos, párrafos, listas, tablas, diapositivas con notas, hojas, encabezados y pies | — |
| RTF | Lector propio en R: texto, acentos, Unicode, tablas | LibreOffice |
| Pages / Keynote | Formato 2009 (XML), formato 2013+ (archivos IWA comprimidos, descomprimidos en R) y el PDF de vista previa | — |
| Texto, Markdown, CSV, JSON, código (.txt .md .csv .tsv .json .r .py .sql .tex .log) | El archivo completo, sin límite de líneas; codificación detectada (UTF-8, UTF-16, Windows-1252) | — |
| Páginas web .html .htm | Título, descripción, texto visible, texto alternativo de imágenes | Texto sin etiquetas |
| Imágenes (.png .jpg .gif .tif .bmp .webp .svg) | Tamaño y todo el texto guardado en el archivo: título y comentarios PNG, comentario JPEG, EXIF, IPTC, XMP; texto de los dibujos SVG | El contenido de la imagen en sí requiere OCR, que no se usa |
| Comprimidos .zip | Cada archivo de dentro se lee con los mismos lectores | — |
| Google Docs/Sheets/Slides (.gdoc …) | Enlace al documento: su contenido vive en Google Drive, no en la computadora; descárgalo como .docx/.xlsx/.pptx/.pdf | — |
| Cualquier otro archivo (.m .c .ino .vhd .mat …) | Si es texto, el archivo completo; si es binario, sus fragmentos de texto legible (leído por partes, sin llenar la memoria) | Video y audio: se identifican; no tienen texto guardado |

**Índice para reanudar.** Todo queda en `<carpeta de salida>/_index/`: `files.csv`, `units.csv` (cada paso con su estado), `status.json`, `cache/` (texto de cada paso terminado) y `log.txt`. Tras una pausa, un fallo o cerrar la app, **Iniciar / reanudar** sigue desde el primer paso pendiente; volver a explorar conserva lo terminado de los archivos que no cambiaron. También se puede correr sin la app: `Rscript tools/extract_worker.R data/extracted/_index`.

## Depuración (Herramientas › Depuración)

Para saber qué está haciendo la app en todo momento (como la *Debug Console* de Atera Operations Hub):

1. **Qué está pasando ahora** (cada 2 s): estado de la extracción en palabras simples (trabajando, atorado, proceso terminado sin avisar, en pausa, terminado o error), el proceso en segundo plano (vivo, CPU, memoria), la última señal, el archivo y el paso actuales con su tiempo, el avance y los archivos de texto escritos.
2. **Consola de R (en vivo)**: todo lo que la app escribe, más los mensajes, avisos y errores de R (marcados `[stderr]`). Pausar, Borrar, Actualizar, Copiar todo y Guardar .txt.
3. **Registro de la extracción** (`_index/log.txt`) con filtro: todo, solo errores, inicio y fin de cada archivo, o los pasos del archivo actual.
4. **Salida del proceso en segundo plano** (`worker_output.txt`): el error exacto si el proceso no arranca.
5. **Comprobaciones**: versión de R y de cada paquete (marca los que faltan), codificación, LibreOffice, carpetas y si se puede escribir en ellas.
   - **Probar el proceso en segundo plano**: arranca un proceso de R aparte, carga los lectores y lee un PDF de prueba.
   - **Leer un archivo**: lee un archivo concreto en un proceso aparte con límite de tiempo; muestra el tipo detectado, los pasos, el tiempo y el texto. Sirve para encontrar el archivo que atora la extracción.
6. **Informe de diagnóstico**: un solo `.txt` con todo lo anterior para enviarlo.

Si el proceso en segundo plano no arranca en 45 s, la extracción continúa dentro de la app (también con el botón **Ejecutar en esta sesión**); ahí cada paso respeta el límite de tiempo, así que un archivo que se atora se omite y la extracción sigue.

## Archivos

| Ruta | Contenido |
|---|---|
| `data/plan.json` | Programa, áreas, semestres y las 67 materias: horas, requisitos, descripción, temario, bibliografía, fuente y URL de SAMP |
| `data/units/<clave>.json` | Panorama y pestañas de estudio de cada materia (425 pestañas, 1098 visuales) |
| `data/extracted/` | Salida por defecto de Extraer material: un `.txt` por semestre y `_index/` (se crea al extraer) |
| `R/plan.R` | Carga del plan y seriación |
| `R/views.R` | Páginas de semestre y de materia, mapa de seriación SVG y pestañas diferidas |
| `R/units.R` | Pestañas de estudio |
| `R/conceptos.R`, `www/katex/` | Pestaña «Conceptos y fórmulas» y KaTeX 0.16.11 (licencia MIT) incluido |
| `data/material/full/` | Texto íntegro de los documentos largos, cargado bajo demanda |
| `www/fonts/`, `www/css/fonts.css` | Inter y JetBrains Mono (licencia SIL OFL 1.1) incluidas |
| `R/diagrams.R`, `R/diagram_story.R` | Diagramas SVG y su animación |
| `R/charts.R` | Gráficas plotly y bloques visuales |
| `R/extract_engine.R`, `modules/admin.R`, `tools/extract_worker.R` | Extraer material (motor, pantalla y proceso en segundo plano) |
| `modules/debug.R`, `R/debug_capture.R` | Depuración: estado en vivo, copia de la consola, pruebas e informe |
| `R/nav.R` | Navegación |
| `R/search.R` | Búsqueda |
| `modules/` | Inicio, Plan de estudios, Extraer material y Acerca de |
| `www/css/theme.css` | Paleta Neural: Neural Gray `#8E99AB`, Neural Dark `#111827`, Neural Blue `#2563EB` y sus tintes |
| `tests/test_app.R` | Pruebas: totales del plan, todos los diagramas y gráficas, importación, búsqueda y servidor |

## Añadir o editar contenido

- Para añadir una pestaña a una materia, agrega un elemento a `tabs` en `data/units/<clave>.json`. Sus tipos posibles son `unit`, `lab`, `practice`, `project`, `assessment` y `exam`. No hay que tocar código.
- Los campos de una pestaña son: `title`, `tagline`, `topics`, `lead`, `sections` (`h`, `p`, `bullets`), `concepts`, `formulas`, `example`, `cases`, `visuals`, `takeaways` y `check`.
- Tipos de visual:
  - **diagramas**: `chevrons`, `grid`, `hub`, `cycle`, `layers`, `funnel`, `tree`, `matrix`, `flow`, `fishbone`, `timeline`;
  - **gráficas**: `line` (con `xlog` y `ylog`), `bar`, `grouped`, `donut`, `waterfall`, `range`, `gantt`, `milestones`;
  - **bloques**: `table`, `steps`, `versus`, `cards`.
- Una sección puede incluir un listado de código con `code` y `code_title` (se muestra en un bloque plegable).
- En una gráfica `line`, cada serie acepta `mode` (`lines`, `markers`, `lines+markers`), `symbol` y `size`.
- Para cambiar una descripción, un requisito o el temario, edita `data/plan.json`.

## Fuentes

- **Horas y créditos**: el plan IMT04 en SAMP (`samp.itesm.mx/Programas/VistaPrograma?clave=IMT04`). Los totales por semestre se verifican en las pruebas.
- **Descripciones, temarios, requisitos y bibliografía**: fichas de cada materia en SAMP (`samp.itesm.mx/Materias/VistaPreliminarMateria?clave=...`) y programas sintéticos y analíticos de los departamentos del ITESM (`sitios.itesm.mx/va/...`).
  - Las descripciones están redactadas a partir de esas fichas.
  - Donde la ficha de este plan no publica temario o requisitos, la materia lo indica con una nota.
- **Notas de estudio, ejemplos, gráficas y diagramas**: escritos para cada tema del temario oficial.

## Registro

`~/.tec_imt_app/app_log.txt` (en Windows, `Documentos/.tec_imt_app/`).
