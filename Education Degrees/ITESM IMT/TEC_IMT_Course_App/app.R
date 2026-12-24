# app.R
# TEC IMT Course App: el plan de estudios IMT04 (Ingeniero en Mecatronica, Tecnologico de Monterrey)
# organizado por semestre y materia. Sidebar: Inicio | Plan de estudios | Semestres | Importar material | Acerca de.
# Run: shiny::runApp(".")   - see README.md.

source("global.R")

shinyApp(ui = create_ui(), server = create_server())
