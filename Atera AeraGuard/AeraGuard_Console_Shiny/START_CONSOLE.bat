@echo off
REM Starts the AeraGuard Console on http://localhost:3838 and opens the browser.
cd /d "%~dp0"
Rscript -e "options(shiny.port = 3838, shiny.launch.browser = TRUE); shiny::runApp('.')"
pause
