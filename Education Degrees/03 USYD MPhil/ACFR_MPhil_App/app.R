# app.R
# ACFR MPhil app: Master of Philosophy - Bayesian Learning applied in Robotics (School of Engineering and IT,
# The University of Sydney). Sidebar: Home | Programme | My progress | Modules | Research Thesis |
# Research Publications | PostDoc Research Publications | Extract material | About.
# Run: shiny::runApp(".")   - see README.md.

source("global.R", encoding = "UTF-8")

shinyApp(ui = create_ui(), server = create_server())
