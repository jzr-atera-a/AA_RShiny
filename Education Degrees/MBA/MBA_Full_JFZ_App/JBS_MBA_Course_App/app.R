# app.R
# JBS MBA Course App: the Cambridge MBA 2024-2025 organised by term and course.
# Sidebar: Start Here | Michaelmas | Lent | Easter | Summer | Tools.
# Each course page shows its units as horizontal tabs (guidelines, written work, frameworks, weeks).
# The term and course structure comes from data/courses.yml; see README.md.

source("global.R")

shinyApp(ui = create_ui(), server = create_server())
