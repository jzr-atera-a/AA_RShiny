# app.R -- AeraGuard Console entry point
# Run with shiny::runApp(".") from this folder, or Rscript app.R.

source("global.R")

module_loader <- ModuleLoader$new("modules/_module_registry.yml")
module_loader$source_modules(verbose = isTRUE(module_loader$registry$settings$verbose))

app <- shinyApp(
  ui = create_ui(module_loader),
  server = function(input, output, session) {
    api_manager <- create_api_manager(HUB, CONSOLE_CONFIG, session = session, module_loader = module_loader)
    create_server(module_loader, api_manager, input, output, session)
  },
  options = list(
    port = getOption("shiny.port", 3838),
    host = getOption("shiny.host", "0.0.0.0"),
    launch.browser = getOption("shiny.launch.browser", interactive())
  )
)

app
