# app.R -- Atera AV Suite entry point
# Run with shiny::runApp(".") from this folder.

source("global.R")

module_loader <- ModuleLoader$new("modules/_module_registry.yml")
module_loader$source_modules(verbose = isTRUE(module_loader$registry$settings$verbose))

app <- shinyApp(
  ui = create_ui(module_loader),
  server = function(input, output, session) {
    api_manager <- create_api_manager(SUITE_CONFIG, session = session, module_loader = module_loader)
    # Scenarios already published to the store are loaded so the simulation
    # tabs have data without re-running Isaac Sim every session.
    api_manager$omniverse_scenarios <- load_published_sim_scenarios()
    create_server(module_loader, api_manager, input, output, session)
  },
  options = list(
    port = getOption("shiny.port", 3838),
    host = getOption("shiny.host", "0.0.0.0"),
    launch.browser = getOption("shiny.launch.browser", interactive())
  )
)

app
