# modules/Data Sources/data_lineage/server.R

data_lineage_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    pipes <- vapply(PIPES, `[[`, "", "short")
    output$sankey <- plotly::renderPlotly({
      srcs <- names(LINEAGE); dl <- sort(unique(unlist(PIPE_DELIV))); dl <- dl[order(as.integer(sub("J", "", dl)))]
      dname <- setNames(paste(DELIVERABLES$id, DELIVERABLES$name), DELIVERABLES$id)
      nodes <- c(srcs, unname(pipes), unname(dname[dl]))
      s1 <- unlist(lapply(srcs, function(s) rep(s, length(LINEAGE[[s]])))); t1 <- unname(pipes[unlist(LINEAGE)])
      s2 <- unlist(lapply(names(PIPE_DELIV), function(k) rep(pipes[[k]], length(PIPE_DELIV[[k]])))); t2 <- unname(dname[unlist(PIPE_DELIV)])
      ncol <- c(rep("#16A34A", length(srcs)), rep("#7C3AED", length(pipes)), rep("#0284C7", length(dl)))
      plotly::plot_ly(type = "sankey", arrangement = "snap",
        node = list(label = nodes, color = ncol, pad = 12, thickness = 14, line = list(color = "rgba(0,0,0,0)")),
        link = list(source = match(c(s1, s2), nodes) - 1, target = match(c(t1, t2), nodes) - 1, value = rep(1, length(c(s1, s2))),
                    color = c(rep("rgba(22,163,74,0.30)", length(s1)), rep("rgba(124,58,237,0.30)", length(s2))))) %>%
        plotly::layout(paper_bgcolor = "rgba(0,0,0,0)", font = list(color = "#e0e7ff", size = 11.5), margin = list(t = 10, l = 10, r = 10, b = 10))
    })
    output$matrix <- plotly::renderPlotly({
      srcs <- names(LINEAGE)
      m <- t(vapply(srcs, function(s) as.numeric(names(PIPES) %in% LINEAGE[[s]]), numeric(length(PIPES))))
      colnames(m) <- pipes; m <- m[order(rowSums(m)), , drop = FALSE]
      plotly::plot_ly(x = colnames(m), y = paste0(rownames(m), " (", rowSums(m), ")"), z = m, type = "heatmap", showscale = FALSE, xgap = 3, ygap = 3,
                      colorscale = list(c(0, "rgba(255,255,255,0.04)"), c(1, "#16A34A")), hoverinfo = "x+y") %>%
        apply_plotly_theme(title = "Which computation uses which source (number of computations in brackets)", legend = FALSE) %>%
        plotly::layout(margin = list(l = 250, t = 40), xaxis = list(side = "bottom"))
    })
  })
}
