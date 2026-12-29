# app.R
# Atera Operations Hub - Business Operations Suite + BooksNetworksStrategySixS in one modular app
# Main groups: Start Here | API Settings | Funding & Projects | Strategy & Analysis | Knowledge & Library | Technical Designs |
#              Communications & Web | Plans & Calendar | Health Tracker | Media Processing | AV Development
# See modules/_module_registry.yml for the full sidebar structure.

source("global.R")

shinyApp(ui = create_ui(), server = create_server())
