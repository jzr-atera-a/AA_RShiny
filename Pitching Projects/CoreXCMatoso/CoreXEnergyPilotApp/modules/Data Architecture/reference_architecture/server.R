# modules/Data Architecture/reference_architecture/server.R

reference_architecture_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$exch <- plotly::renderPlotly({
      layers <- unique(ARCH_LAYERS$Layer)
      d <- data.frame(layer = EXCH_LAYER[EXCHANGES$id], phase = EXCHANGES$phase, stringsAsFactors = FALSE)
      tab <- table(factor(d$layer, levels = rev(layers)), d$phase)
      p <- plotly::plot_ly()
      cols <- c("Phase 1" = COL$bright, "Phase 2" = COL$amber)
      for (ph in colnames(tab)) p <- plotly::add_bars(p, y = rownames(tab), x = as.numeric(tab[, ph]), name = ph, orientation = "h",
                                                      marker = list(color = cols[[ph]]), text = as.numeric(tab[, ph]), textposition = "inside",
                                                      hovertemplate = paste0("%{y}: %{x} exchanges (", ph, ")<extra></extra>"))
      p %>% apply_plotly_theme(title = "Dated exchanges by the layer they feed", barmode = "stack") %>% plotly::layout(margin = list(l = 170, t = 40))
    })
    output$raci <- plotly::renderPlotly({
      m <- ARCH_RACI[rev(rownames(ARCH_RACI)), ]
      z <- matrix(match(m, c("", "P", "C", "R", "S")) - 1, nrow(m)); z[is.na(z)] <- 0
      lab <- c("", "provides", "checks", "runs", "signs off")
      hov <- matrix(paste0(rownames(m)[row(m)], " \u2013 ", colnames(m)[col(m)], ": ", ifelse(m == "", "no role", lab[z + 1])), nrow(m))
      plotly::plot_ly(x = colnames(m), y = rownames(m), z = z, type = "heatmap", text = m, texttemplate = "%{text}", hovertext = hov, hoverinfo = "text",
                      colorscale = list(c(0, "rgba(255,255,255,0.04)"), c(0.25, "#16A34A"), c(0.5, "#D97706"), c(0.75, "#4a90e2"), c(1, "#E11D48")),
                      zmin = 0, zmax = 4, showscale = FALSE, xgap = 3, ygap = 3, textfont = list(color = "#ffffff", size = 14)) %>%
        apply_plotly_theme(legend = FALSE) %>% plotly::layout(margin = list(l = 170, t = 10), xaxis = list(side = "top"))
    })
  })
}
