# modules/Resources/references/server.R

references_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$refs <- DT::renderDT({
      ids <- names(REFERENCES)
      d <- data.frame(Reference = unlist(REFERENCES[ids]), `Used for` = unname(REF_USE[ids]), check.names = FALSE)
      dt_dark(d[order(d$Reference), ], page = 20)
    })
  })
}
