# app.R
# CPM_TAI_Course_App: la carrera Técnico en Automatización Industrial (CPM) organizada por módulo, con el
# proyecto integrador de la tesis CPM. Barra lateral: Inicio | Plan de estudios | Mi progreso | 13 módulos |
# Proyecto integrador · Tesis CPM | Acerca de.
# Ejecutar: shiny::runApp(".")   - ver README.md.

source("global.R", encoding = "UTF-8")

shinyApp(ui = create_ui(), server = create_server())
