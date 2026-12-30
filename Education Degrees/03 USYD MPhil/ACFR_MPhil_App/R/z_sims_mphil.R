# R/z_sims_mphil.R - simulators built from the worked examples in the module folders (course notes, books, your own
# assignments). Where the data come from your files (Example 2 of the notes, the umbrella world, Results.xlsx) the
# simulator reproduces them; everything else is illustrative, computed from the textbook equations.

bars_plot <- function(labels, ys, cols = c(SG, SD), xt = "", yt = "") {
  p <- plotly::plot_ly()
  for (k in seq_along(ys)) p <- plotly::add_bars(p, x = factor(labels, levels = labels), y = ys[[k]], name = names(ys)[k], marker = list(color = cols[(k - 1) %% length(cols) + 1]),
                                                text = sprintf("%.4f", ys[[k]]), textposition = "outside")
  plotly::layout(sl(p, xt, yt), barmode = "group", yaxis = list(range = c(0, 1.1), title = yt))
}

L1 <- matrix(c(0.45, 0.45, 0.10, 0.45, 0.45, 0.10, 0.15, 0.15, 0.70), 3, byrow = TRUE)  # P1(z | x), rows x1..x3
L2 <- matrix(c(0.45, 0.10, 0.45, 0.10, 0.45, 0.45, 0.45, 0.45, 0.10), 3, byrow = TRUE)  # P2(z | x)
XLAB <- c("x1: type 1 target", "x2: type 2 target", "x3: no target")

MPHIL_SIMS <- list(
SIM("discrete_bayes", "Discrete Bayes fusion (Example 2 of the notes)", "Three hypotheses, two sensors with the likelihood matrices of the course notes. Choose how many times each sensor reports each observation; the posterior is the normalised product.",
  list(P("p1", "Prior of type 1 (type 2 equal, rest no-target)", 0.05, 0.45, 1/3, 0.01), P("a", "Sensor 1 reports z1 (times)", 0, 5, 1, 1), P("b", "Sensor 1 reports z3 (times)", 0, 5, 0, 1),
       P("c", "Sensor 2 reports z1 (times)", 0, 5, 0, 1), P("d", "Sensor 2 reports z2 (times)", 0, 5, 0, 1)),
  function(p) { pr <- c(p$p1, p$p1, 1 - 2 * p$p1); po <- pr * L1[, 1]^round(p$a) * L1[, 3]^round(p$b) * L2[, 1]^round(p$c) * L2[, 2]^round(p$d); po <- po / sum(po)
    H <- function(q) -sum(q[q > 0] * log2(q[q > 0]))
    list(plot = bars_plot(XLAB, list(Prior = pr, Posterior = po), yt = "probability"),
         stats = c(paste0("Posterior: (", paste(sprintf("%.4f", po), collapse = ", "), ")"), paste0("Entropy: prior ", sfmt(H(pr)), " bits \u2192 posterior ", sfmt(H(po)), " bits"),
                   paste0("Most probable: ", XLAB[which.max(po)]))) },
  c("With a uniform prior, one z1 from sensor 1 gives (0.4286, 0.4286, 0.1429) and a second one (0.4737, 0.4737, 0.0526), as in the notes.",
    "One z1 from each sensor gives (0.6429, 0.1429, 0.2143): sensor 2 separates the target types that sensor 1 cannot.")),
SIM("gauss_fusion", "Fusing two Gaussian estimates (information adds)", "A prior estimate and a sensor reading, both Gaussian. The posterior mean is the precision-weighted average; the precisions add.",
  list(P("m1", "Prior mean", -5, 5, -2, 0.1), P("s1", "Prior std", 0.2, 4, 2, 0.05), P("m2", "Observation z", -5, 5, 2, 0.1), P("s2", "Sensor std", 0.2, 4, 1.5, 0.05)),
  function(p) { x <- seq(-10, 10, length.out = 400); I1 <- 1 / p$s1^2; I2 <- 1 / p$s2^2; s <- sqrt(1 / (I1 + I2)); m <- (I1 * p$m1 + I2 * p$m2) / (I1 + I2)
    list(plot = lines_plot(x, list("Prior" = dnorm(x, p$m1, p$s1), "Likelihood" = dnorm(x, p$m2, p$s2), "Posterior" = dnorm(x, m, s)), cols = c(SG, SB, SD), dash = c("dot", "dash", "solid"), xt = "x", yt = "density"),
         stats = c(paste0("Posterior N(", sfmt(m), ", ", sfmt(s), "\u00b2)"), paste0("Information: ", sfmt(I1), " + ", sfmt(I2), " = ", sfmt(I1 + I2)),
                   paste0("Kalman gain K = \u03c3\u2081\u00b2/(\u03c3\u2081\u00b2 + \u03c3\u2082\u00b2) = ", sfmt(p$s1^2 / (p$s1^2 + p$s2^2))), paste0("Mutual information: ", sfmt(0.5 * log2(p$s1^2 / s^2)), " bits"))) },
  c("The posterior is always narrower than both inputs.", "Mutual information \u00bd log\u2082(\u03c3_prior\u00b2/\u03c3_post\u00b2) is what the sensor told you.")),
SIM("hmm_umbrella", "HMM filtering: the umbrella world (your Ch. 15 map)", "Transition T = [[0.7, 0.3], [0.3, 0.7]], sensor P(umbrella | rain) = 0.9, P(umbrella | dry) = 0.2. Set how many days the umbrella is seen, then not seen.",
  list(P("u", "Days with umbrella first", 0, 10, 2, 1), P("n", "Then days without umbrella", 0, 10, 0, 1), P("pr", "P(Rain on day 0)", 0.05, 0.95, 0.5, 0.05), P("st", "Persistence P(rain | rain)", 0.5, 0.95, 0.7, 0.05)),
  function(p) { Tm <- matrix(c(p$st, 1 - p$st, 1 - p$st, p$st), 2, byrow = TRUE); ev <- c(rep(1, round(p$u)), rep(0, round(p$n))); f <- c(p$pr, 1 - p$pr); out <- p$pr
    for (e in ev) { f <- as.vector(t(Tm) %*% f); f <- f * if (e == 1) c(0.9, 0.2) else c(0.1, 0.8); f <- f / sum(f); out <- c(out, f[1]) }
    d <- seq_along(out) - 1
    pl <- plotly::add_markers(lines_plot(d, list("P(Rain | evidence so far)" = out), cols = SD, xt = "day", yt = "P(rain)"), x = d[-1], y = ifelse(ev == 1, 1.02, -0.02), name = "Umbrella seen (top) / not (bottom)", marker = list(color = SB, size = 8, symbol = "diamond"))
    list(plot = plotly::layout(pl, yaxis = list(range = c(-0.08, 1.08)), xaxis = list(dtick = 1)),
         stats = c(paste0("Day 1: P(rain) = ", if (length(out) > 1) sfmt(out[2]) else "\u2014"), paste0("Day 2: P(rain) = ", if (length(out) > 2) sfmt(out[3]) else "\u2014"), paste0("Final: P(rain) = ", sfmt(tail(out, 1))))) },
  c("From 0.5 with T = 0.7: one umbrella gives 0.818, two give 0.883 (AIMA, Section 15.2).", "Filtering is predict (T\u1d40), weight (O), normalise \u2014 the same recursion as the Kalman filter.")),
SIM("chirps_reg", "Least squares on your chirps data (ENGG5210, Assignment 3 Q2)", "The 20 readings of Results.xlsx. Exclude the extreme readings to see how the fit and R\u00b2 change, and predict the temperature for a chirp count.",
  list(P("x", "Chirps per minute to predict", 30, 150, 100, 1), P("drop", "Drop the k most extreme readings", 0, 6, 0, 1)),
  function(p) { ch <- c(40, 50, 55, 63, 72, 70, 77, 73, 90, 93, 96, 88, 99, 110, 113, 120, 127, 137, 137, 132); tf <- c(46, 49, 51, 52, 54, 56, 57, 58, 59, 60, 61, 62, 63, 64, 66, 67, 68, 71, 71, 72)
    k <- round(p$drop); keep <- if (k > 0) order(abs(ch - mean(ch)))[seq_len(length(ch) - k)] else seq_along(ch)
    m <- lm(tf[keep] ~ ch[keep]); a <- coef(m)[1]; b <- coef(m)[2]; r2 <- summary(m)$r.squared; xs <- c(30, 150)
    pl <- plotly::add_markers(lines_plot(xs, list("Fitted line" = a + b * xs), cols = SD, xt = "chirps per minute", yt = "temperature (\u00b0F)"), x = ch, y = tf, name = "Readings", marker = list(color = ifelse(seq_along(ch) %in% keep, SB, "#CBD5E1"), size = 9))
    pl <- plotly::add_markers(pl, x = p$x, y = a + b * p$x, name = "Prediction", marker = list(color = "#EE243C", size = 13, symbol = "star"))
    list(plot = pl, stats = c(paste0("T = ", sfmt(b, 4), " \u00d7 chirps + ", sfmt(a, 4)), paste0("R\u00b2 = ", sfmt(r2, 4), " on ", length(keep), " readings"),
                               paste0("Predicted T at ", round(p$x), " chirps/min: ", sfmt(a + b * p$x), " \u00b0F"), paste0("Rule of thumb: chirps in 15 s + 37 = ", sfmt(p$x / 4 + 37), " \u00b0F"))) },
  c("With all 20 readings: T = 0.2526x + 37.08, R\u00b2 = 0.9749, exactly as in your assignment.", "The rule of thumb and the regression agree to within about 1 \u00b0F across the range.")),
SIM("normal_life", "Normal tail: product life N(585, 89\u00b2) h (Assignment 3 Q4)", "How many units must be made so that a target number last at least the guaranteed life? Move the guarantee and the window.",
  list(P("g", "Guaranteed life (h)", 600, 900, 750, 5), P("lo", "Window from (h)", 300, 800, 600, 5), P("hi", "Window to (h)", 400, 900, 700, 5), P("N", "Units that must meet the guarantee (millions)", 0.5, 5, 2, 0.1), P("sd", "Std of life (h)", 40, 150, 89, 1)),
  function(p) { mu <- 585; x <- seq(200, 1000, length.out = 500); d <- dnorm(x, mu, p$sd); pg <- 1 - pnorm(p$g, mu, p$sd); pw <- max(0, pnorm(p$hi, mu, p$sd) - pnorm(p$lo, mu, p$sd))
    pl <- plotly::plot_ly() |> plotly::add_lines(x = x, y = d, name = "density", line = list(color = SD, width = 2.5))
    pl <- plotly::add_ribbons(pl, x = x[x >= p$g], ymin = 0, ymax = d[x >= p$g], name = paste0("life \u2265 ", p$g, " h"), fillcolor = "rgba(238,36,60,0.30)", line = list(width = 0))
    pl <- plotly::add_ribbons(pl, x = x[x >= p$lo & x <= p$hi], ymin = 0, ymax = d[x >= p$lo & x <= p$hi], name = "window", fillcolor = "rgba(62,140,202,0.30)", line = list(width = 0))
    list(plot = sl(pl, "life (h)", "density"),
         stats = c(paste0("P(life \u2265 ", p$g, " h) = ", sfmt(100 * pg), " %"), paste0("Units to make: ", sfmt(p$N / pg), " million"),
                   paste0("P(", p$lo, " \u2264 life \u2264 ", p$hi, ") = ", sfmt(100 * pw), " %  \u2192 ", sfmt(p$N / pg * pw), " million units"))) },
  c("Continuous normal: 3.19 % above 750 h. Your MATLAB sum over whole hours 1\u20131170 gave 3.23 %, hence 61.96 million units.", "The window 600\u2013700 h holds 33.5 % (33.81 % in your discrete sum).")),
SIM("bandit", "The 10-armed testbed (Sutton & Barto, Ch. 2)", "Average reward of \u03b5-greedy action selection over 100 random bandit problems (illustrative, fixed seed). Compare with the greedy method.",
  list(P("eps", "\u03b5 (exploration rate)", 0, 0.5, 0.1, 0.01), P("steps", "Plays", 100, 1000, 500, 50), P("q0", "Initial estimates Q\u2080 (optimism)", 0, 5, 0, 0.5)),
  function(p) { set.seed(42); R <- 100; n <- round(p$steps); run <- function(eps) { avg <- numeric(n); opt <- numeric(n)
      for (r in seq_len(R)) { q <- rnorm(10); Q <- rep(p$q0, 10); N <- rep(0, 10); best <- which.max(q)
        for (t in seq_len(n)) { a <- if (runif(1) < eps) sample.int(10, 1) else which.max(Q + runif(10, 0, 1e-9)); rw <- rnorm(1, q[a]); N[a] <- N[a] + 1; Q[a] <- Q[a] + (rw - Q[a]) / N[a]
          avg[t] <- avg[t] + rw / R; opt[t] <- opt[t] + (a == best) / R } }
      list(avg = avg, opt = opt) }
    e <- run(p$eps); g <- run(0); sm <- function(v) stats::filter(v, rep(1 / 10, 10), sides = 1)
    ys <- list(); ys[[paste0("\u03b5 = ", p$eps)]] <- as.numeric(sm(e$avg)); ys[["Greedy (\u03b5 = 0)"]] <- as.numeric(sm(g$avg))
    list(plot = lines_plot(seq_len(n), ys, cols = c(SD, SG), xt = "plays", yt = "average reward"),
         stats = c(paste0("Final average reward: ", sfmt(mean(tail(e$avg, 50))), " (greedy ", sfmt(mean(tail(g$avg, 50))), ")"), paste0("Optimal action chosen: ", sfmt(100 * mean(tail(e$opt, 50))), " % (greedy ", sfmt(100 * mean(tail(g$opt, 50))), " %)"))) },
  c("Greedy locks onto a sub-optimal arm; a little exploration finds the best one.", "Optimistic initial values (Q\u2080 > 0) make even greedy explore early (Section 2.7).")),
SIM("value_iter", "Value iteration on a gridworld (Sutton & Barto, Ch. 4)", "A 6 \u00d7 6 grid with a goal (+1) and a trap (\u22121); each move costs a little. Watch the values converge sweep by sweep.",
  list(P("gamma", "Discount \u03b3", 0.5, 0.99, 0.9, 0.01), P("k", "Sweeps", 1, 60, 10, 1), P("slip", "Probability of slipping sideways", 0, 0.4, 0.1, 0.01), P("c", "Cost per move", 0, 0.2, 0.04, 0.01)),
  function(p) { n <- 6; V <- matrix(0, n, n); goal <- c(1, 6); trap <- c(3, 4); wall <- c(4, 2)
    mv <- list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1)); side <- list(c(3, 4), c(3, 4), c(1, 2), c(1, 2)); dl <- numeric(0)
    nxt <- function(i, j, d) { a <- i + d[1]; b <- j + d[2]; if (a < 1 || a > n || b < 1 || b > n || (a == wall[1] && b == wall[2])) c(i, j) else c(a, b) }
    for (s in seq_len(round(p$k))) { V2 <- V
      for (i in 1:n) for (j in 1:n) { if (all(c(i, j) == goal)) { V2[i, j] <- 1; next }; if (all(c(i, j) == trap)) { V2[i, j] <- -1; next }; if (all(c(i, j) == wall)) next
        vals <- sapply(1:4, function(a) { pr <- c(1 - p$slip, p$slip / 2, p$slip / 2); ds <- c(a, side[[a]])
          sum(sapply(1:3, function(z) { q <- nxt(i, j, mv[[ds[z]]]); pr[z] * (-p$c + p$gamma * V[q[1], q[2]]) })) })
        V2[i, j] <- max(vals) }
      dl <- c(dl, max(abs(V2 - V))); V <- V2 }
    V[wall[1], wall[2]] <- NA
    pl <- plotly::plot_ly(z = V[n:1, ], x = 1:n, y = n:1, type = "heatmap", colorscale = list(c(0, "#EE243C"), c(0.5, "#F1F5F9"), c(1, "#324CA0")), zmin = -1, zmax = 1,
                          text = matrix(sprintf("%.2f", V[n:1, ]), n), texttemplate = "%{text}", hoverinfo = "z")
    list(plot = plotly::layout(pl, xaxis = list(title = "column", dtick = 1), yaxis = list(title = "row", dtick = 1, autorange = "reversed")),
         stats = c(paste0("Largest change in the last sweep: ", sfmt(tail(dl, 1))), paste0("Contraction bound: error shrinks by \u03b3 = ", p$gamma, " per sweep"), paste0("Value next to the goal: ", sfmt(V[2, 6])))) },
  c("Values spread back from the goal one cell per sweep; the trap pushes them down nearby.", "This is the backup GPDP performs with GPs instead of a table.")),
SIM("poly_fit", "Polynomial curve fitting and regularisation (Bishop, Ch. 1)", "Fit a polynomial of order M to N noisy samples of sin(2\u03c0x) (illustrative, fixed seed). ln \u03bb controls the penalty.",
  list(P("M", "Order M", 0, 9, 9, 1), P("N", "Training points N", 5, 100, 10, 1), P("ll", "ln \u03bb (\u221230 = no penalty)", -30, 0, -30, 0.5), P("s", "Noise std", 0.05, 0.6, 0.3, 0.01)),
  function(p) { set.seed(5); N <- round(p$N); M <- round(p$M); x <- seq(0, 1, length.out = N); t <- sin(2 * pi * x) + rnorm(N, 0, p$s)
    xt <- runif(100); tt <- sin(2 * pi * xt) + rnorm(100, 0, p$s); Phi <- function(z) outer(z, 0:M, `^`); lam <- if (p$ll <= -29.9) 0 else exp(p$ll)
    w <- if (lam == 0) { w0 <- qr.coef(qr(Phi(x)), t); w0[is.na(w0)] <- 0; w0 } else solve(t(Phi(x)) %*% Phi(x) + diag(lam, M + 1), t(Phi(x)) %*% t); xs <- seq(0, 1, length.out = 300)
    rms <- function(z, y) sqrt(mean((Phi(z) %*% w - y)^2))
    pl <- plotly::add_markers(lines_plot(xs, list("sin(2\u03c0x)" = sin(2 * pi * xs), "Fit" = as.vector(Phi(xs) %*% w)), cols = c(SG, SD), dash = c("dot", "solid"), xt = "x", yt = "t"), x = x, y = t, name = "Training data", marker = list(color = SB, size = 8))
    list(plot = plotly::layout(pl, yaxis = list(range = c(-1.8, 1.8))),
         stats = c(paste0("Training RMS: ", sfmt(rms(x, t))), paste0("Test RMS (100 new points): ", sfmt(rms(xt, tt))), paste0("Largest |w|: ", sfmt(max(abs(w)))))) },
  c("M = 9 with N = 10 interpolates the noise: training error ~0, test error large.", "Raise ln \u03bb to about \u221218, or add data, and the fit recovers the sine (Bishop Fig. 1.7).")))
for (s in MPHIL_SIMS) SIMS[[s$id]] <- s
rm(s)
