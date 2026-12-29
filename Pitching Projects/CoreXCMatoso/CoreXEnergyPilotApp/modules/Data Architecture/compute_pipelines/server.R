# modules/Data Architecture/compute_pipelines/server.R

compute_pipelines_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$tests <- plotly::renderPlotly({
      # what each pipeline is made of: inputs and stores, computation, checks (guardrails and monitors), outputs
      grp <- c(store = "Inputs and stores", data = "Inputs and stores", actor = "Inputs and stores", gateway = "Inputs and stores", external = "Inputs and stores",
               process = "Computation", model = "Computation", guard = "Checks", monitor = "Checks", service = "Outputs")
      d <- do.call(rbind, lapply(names(PIPES), function(k) {
        kinds <- vapply(PIPES[[k]]$spec$nodes, `[[`, "", "kind")
        data.frame(pipe = PIPES[[k]]$short, g = grp[kinds], stringsAsFactors = FALSE)
      }))
      tab <- table(factor(d$pipe, levels = rev(vapply(PIPES, `[[`, "", "short"))), factor(d$g, levels = c("Inputs and stores", "Computation", "Checks", "Outputs")))
      cols <- c("Inputs and stores" = "#16A34A", "Computation" = "#7C3AED", "Checks" = "#E11D48", "Outputs" = "#0284C7")
      p <- plotly::plot_ly()
      for (g in colnames(tab)) p <- plotly::add_bars(p, y = rownames(tab), x = as.numeric(tab[, g]), name = g, orientation = "h",
                                                     marker = list(color = cols[[g]]), text = as.numeric(tab[, g]), textposition = "inside")
      p %>% apply_plotly_theme(title = "What each pipeline is made of (number of components by role)", barmode = "stack") %>%
        plotly::layout(margin = list(l = 140, t = 40))
    })
  })
}
