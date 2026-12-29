# ---- module ----------------------------------------------
# id:           tech_radar
# name:         Radar
# icon:         bullseye
# description:  Technologies in four rings (adopt, trial, assess, hold) and up to four segments
# packages:     shiny, DT
# -----------------------------------------------------------

tech_radar_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Adopt: use it by default. Trial: use on a real piece of work to learn. Assess: worth exploring. ",
         "Hold: don't start new work with it. Only move a technology to Trial after serious use on real work. ",
         "Segments are set in Admin > General settings."),
    layout_columns(col_widths = c(7, 5),
      card(NULL, plotOutput(ns("radar"), height = "520px")),
      card("Key", DTOutput(ns("key")))))
}

tech_radar_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    techs <- reactive({
      p <- ctx$data$programmes(); p <- p[opp_type_of(p) == "technology", , drop = FALSE]
      segs <- trimws(strsplit(ctx$settings()$radar_segments, ";")[[1]])[1:4]
      p$ring <- ifelse(p$radar_ring %in% RADAR_RINGS, p$radar_ring, "Assess")
      p$seg <- ifelse(p$radar_segment %in% segs, p$radar_segment, segs[1])
      p <- p[order(p$seg, p$ring, p$programme_name), , drop = FALSE]
      p$n <- seq_len(nrow(p))
      attr(p, "segs") <- segs
      p
    })
    output$radar <- renderPlot({
      p <- techs(); segs <- attr(p, "segs")
      par(mar = c(1, 1, 1, 1))
      plot(NA, xlim = c(-1.15, 1.15), ylim = c(-1.15, 1.15), asp = 1, axes = FALSE, xlab = "", ylab = "")
      radii <- c(0.35, 0.6, 0.82, 1)
      for (k in 4:1) symbols(0, 0, circles = radii[k], inches = FALSE, add = TRUE, bg = c("#e3f3f5", "#eef7f8", "#f5fafb", "#fbfdfd")[k], fg = "#cfdde3")
      segments(-1, 0, 1, 0, col = "#cfdde3"); segments(0, -1, 0, 1, col = "#cfdde3")
      inner <- c(0, radii[1:3])
      for (k in 1:4) text(0, (inner[k] + radii[k]) / 2, RADAR_RINGS[k], col = "#5b6b77", cex = 0.8, font = 2)
      corners <- list(c(1.1, 1.1), c(-1.1, 1.1), c(-1.1, -1.1), c(1.1, -1.1))
      for (s in seq_along(segs)) if (!is.na(segs[s])) text(corners[[s]][1], corners[[s]][2], segs[s], adj = c(ifelse(s %in% c(1, 4), 1, 0), 0.5), col = "#0f4a5c", font = 2, cex = 0.9)
      if (!nrow(p)) { text(0, -0.2, "No technologies yet. Add one in Technologies.", col = "#5b6b77"); return() }
      for (i in seq_len(nrow(p))) {
        s <- match(p$seg[i], segs); k <- match(p$ring[i], RADAR_RINGS)
        same <- which(p$seg == p$seg[i] & p$ring == p$ring[i]); j <- match(i, same)
        a0 <- (s - 1) * pi / 2; a <- a0 + (j / (length(same) + 1)) * pi / 2
        r <- inner[k] + (radii[k] - inner[k]) * (0.35 + 0.3 * ((j %% 2)))
        col <- c("#2f9e6e", "#1a9aa8", "#e3a21a", "#d6336c")[k]
        points(r * cos(a), r * sin(a), pch = 21, bg = col, col = "white", cex = 2.6, lwd = 1.5)
        text(r * cos(a), r * sin(a), p$n[i], col = "white", cex = 0.7, font = 2)
      }
    }, res = 96)
    output$key <- renderDT({
      p <- techs()
      datatable(data.frame(`#` = p$n, Technology = p$programme_name, Ring = p$ring, Segment = p$seg,
                           TRL = p$trl_current, Target = p$trl_target, check.names = FALSE),
                rownames = FALSE, options = list(pageLength = 15, dom = "tip"))
    })
  })
}
