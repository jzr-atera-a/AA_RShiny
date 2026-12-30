# R/z_sims_bayes.R - simulators for Bayesian learning in robotics. Each one computes its curves from the textbook
# equations at every slider move; they are illustrative (synthetic data with a fixed random seed), not measurements.

se_kernel <- function(a, b, ell, sf) sf^2 * exp(-0.5 * outer(a, b, "-")^2 / ell^2)
gp_post <- function(X, y, Xs, ell, sf, sn) {
  K <- se_kernel(X, X, ell, sf) + diag(sn^2 + 1e-9, length(X)); Ks <- se_kernel(Xs, X, ell, sf)
  L <- chol(K); alpha <- backsolve(L, forwardsolve(t(L), y))
  mu <- as.vector(Ks %*% alpha); v <- forwardsolve(t(L), t(Ks)); var <- pmax(sf^2 - colSums(v^2), 1e-12)
  lml <- -0.5 * sum(y * alpha) - sum(log(diag(L))) - length(X) / 2 * log(2 * pi)
  list(mu = mu, sd = sqrt(var), lml = lml)
}
band_plot <- function(xs, mu, sd, xt, yt, truth = NULL, pts = NULL, pick = NULL) {
  p <- plotly::plot_ly()
  p <- plotly::add_ribbons(p, x = xs, ymin = mu - 2 * sd, ymax = mu + 2 * sd, name = "\u00b12\u03c3 band", line = list(width = 0), fillcolor = "rgba(62,140,202,0.22)")
  if (!is.null(truth)) p <- plotly::add_lines(p, x = xs, y = truth, name = "True function", line = list(color = SG, width = 2, dash = "dot"))
  p <- plotly::add_lines(p, x = xs, y = mu, name = "Posterior mean", line = list(color = SD, width = 2.8))
  if (!is.null(pts)) p <- plotly::add_markers(p, x = pts$x, y = pts$y, name = "Observations", marker = list(color = SB, size = 8, line = list(color = "#fff", width = 1)))
  if (!is.null(pick)) p <- plotly::add_markers(p, x = pick$x, y = pick$y, name = "Selected by information gain", marker = list(color = "#EE243C", size = 11, symbol = "star"))
  sl(p, xt, yt)
}

BAYES_SIMS <- list(
SIM("bayes_coin", "Bayes' rule: Beta prior, Bernoulli data", "Belief about the success probability \u03b8 of a binary event (a grasp succeeds, a sensor fires) before and after seeing data.",
  list(P("a", "Prior \u03b1 (pseudo-successes)", 0.5, 20, 2, 0.5), P("b", "Prior \u03b2 (pseudo-failures)", 0.5, 20, 2, 0.5), P("n", "Trials observed", 0, 100, 20, 1), P("k", "Successes observed", 0, 100, 14, 1)),
  function(p) { n <- round(p$n); k <- min(round(p$k), n); th <- seq(0.001, 0.999, length.out = 400)
    pr <- dbeta(th, p$a, p$b); po <- dbeta(th, p$a + k, p$b + n - k); lk <- if (n > 0) dbinom(k, n, th) else rep(1, length(th)); lk <- lk / max(lk) * max(po)
    ci <- qbeta(c(0.025, 0.975), p$a + k, p$b + n - k); pm <- (p$a + k) / (p$a + p$b + n)
    list(plot = lines_plot(th, list("Prior" = pr, "Likelihood (scaled)" = lk, "Posterior" = po), cols = c(SG, SL, SD), dash = c("dot", "dash", "solid"), xt = "\u03b8", yt = "density"),
         stats = c(paste0("Posterior: Beta(", sfmt(p$a + k), ", ", sfmt(p$b + n - k), ")"), paste0("Posterior mean E[\u03b8] = ", sfmt(pm)),
                   paste0("95 % credible interval: [", sfmt(ci[1]), ", ", sfmt(ci[2]), "]"), if (n > 0) paste0("Maximum likelihood k/n = ", sfmt(k / n)) else "No data yet: the posterior is the prior")) },
  c("The posterior is proportional to prior \u00d7 likelihood; with a Beta prior it stays a Beta (conjugacy).", "As n grows the data dominate and the credible interval shrinks.")),
SIM("gp_reg", "Gaussian process regression", "A GP with a squared-exponential kernel learns f(x) = sin(x) + x/4 from noisy samples. Move the hyperparameters and watch the posterior mean and uncertainty.",
  list(P("n", "Observations", 2, 40, 8, 1), P("ell", "Length-scale \u2113", 0.1, 4, 1, 0.05), P("sf", "Signal std \u03c3f", 0.2, 3, 1, 0.05), P("sn", "Noise std \u03c3n", 0.01, 1, 0.1, 0.01)),
  function(p) { set.seed(7); f <- function(x) sin(x) + x / 4; X <- sort(runif(round(p$n), -5, 5)); y <- f(X) + rnorm(length(X), 0, p$sn)
    xs <- seq(-6, 6, length.out = 240); g <- gp_post(X, y, xs, p$ell, p$sf, p$sn); rmse <- sqrt(mean((g$mu - f(xs))^2))
    list(plot = band_plot(xs, g$mu, g$sd, "x", "f(x)", truth = f(xs), pts = list(x = X, y = y)),
         stats = c(paste0("Log marginal likelihood: ", sfmt(g$lml, 4)), paste0("RMSE of the mean against the true function: ", sfmt(rmse)),
                   paste0("Mean predictive std: ", sfmt(mean(g$sd))), paste0("Cost: O(N\u00b3) = ", round(p$n)^3, " operations to invert K"))) },
  c("Far from the data the uncertainty grows back to \u03c3f: the GP knows what it does not know.", "Maximising the log marginal likelihood is how the hyperparameters are learned.")),
SIM("info_gain", "Active learning by maximum information gain", "Start from a few observations; at each step the GP observes the point of largest predictive variance (largest entropy). Compare with random sampling.",
  list(P("n0", "Initial observations", 2, 10, 3, 1), P("steps", "Points added", 0, 25, 8, 1), P("ell", "Length-scale \u2113", 0.3, 3, 1, 0.05), P("sn", "Noise std \u03c3n", 0.01, 0.5, 0.05, 0.01)),
  function(p) { set.seed(3); f <- function(x) sin(x) + x / 4; xs <- seq(-6, 6, length.out = 240)
    X <- runif(round(p$n0), -6, -2); Xr <- X; picks <- numeric(0)
    for (k in seq_len(round(p$steps))) { g <- gp_post(X, f(X), xs, p$ell, 1, p$sn); xn <- xs[which.max(g$sd)]; X <- c(X, xn); picks <- c(picks, xn); Xr <- c(Xr, runif(1, -6, 6)) }
    g <- gp_post(X, f(X), xs, p$ell, 1, p$sn); gr <- gp_post(Xr, f(Xr), xs, p$ell, 1, p$sn)
    e_ig <- sqrt(mean((g$mu - f(xs))^2)); e_r <- sqrt(mean((gr$mu - f(xs))^2))
    H <- function(s) 0.5 * log(2 * pi * exp(1) * s^2)
    list(plot = band_plot(xs, g$mu, g$sd, "state x", "f(x)", truth = f(xs), pts = list(x = X, y = f(X)), pick = if (length(picks)) list(x = picks, y = f(picks)) else NULL),
         stats = c(paste0("RMSE with information gain: ", sfmt(e_ig)), paste0("RMSE with the same number of random points: ", sfmt(e_r)),
                   paste0("Mean entropy of the prediction: ", sfmt(mean(H(g$sd)), 3), " nats (random: ", sfmt(mean(H(gr$sd)), 3), ")"),
                   paste0("Total observations: ", length(X)))) },
  c("Red stars: points chosen where the model was most uncertain; they spread over the state space.", "This is the idea of the thesis and the ICRA paper: fewer, better observations, so GP inference stays cheap.")),
SIM("kalman1d", "Bayesian filtering: a 1-D Kalman filter", "A robot moves at constant speed; a noisy sensor measures its position. The Kalman filter fuses prediction and measurement.",
  list(P("q", "Process noise std", 0.01, 1, 0.1, 0.01), P("r", "Measurement noise std", 0.1, 5, 1.5, 0.05), P("v", "Speed", 0, 3, 1, 0.1, "m/s")),
  function(p) { set.seed(11); n <- 60; dt <- 0.5; xt <- numeric(n); z <- numeric(n); xt[1] <- 0
    for (k in 2:n) xt[k] <- xt[k - 1] + p$v * dt + rnorm(1, 0, p$q)
    z <- xt + rnorm(n, 0, p$r); xh <- numeric(n); P0 <- numeric(n); xh[1] <- z[1]; P0[1] <- p$r^2
    for (k in 2:n) { xp <- xh[k - 1] + p$v * dt; Pp <- P0[k - 1] + p$q^2; K <- Pp / (Pp + p$r^2); xh[k] <- xp + K * (z[k] - xp); P0[k] <- (1 - K) * Pp }
    t <- (seq_len(n) - 1) * dt
    pl <- plotly::add_markers(lines_plot(t, list("True position" = xt, "Kalman estimate" = xh), cols = c(SG, SD), dash = c("dot", "solid"), xt = "t (s)", yt = "position (m)"),
                              x = t, y = z, name = "Measurements", marker = list(color = SB, size = 5))
    list(plot = pl, stats = c(paste0("RMSE of the measurements: ", sfmt(sqrt(mean((z - xt)^2)))), paste0("RMSE of the Kalman estimate: ", sfmt(sqrt(mean((xh - xt)^2)))),
                              paste0("Steady-state gain K \u2248 ", sfmt((P0[n - 1] + p$q^2) / (P0[n - 1] + p$q^2 + p$r^2))),
                              paste0("Steady-state std of the estimate: ", sfmt(sqrt(P0[n])), " m"))) },
  c("The gain K weighs the measurement against the prediction: noisy sensors give a small K.", "It is Bayes' rule applied recursively with Gaussian beliefs."))
)
for (s in BAYES_SIMS) SIMS[[s$id]] <- s
rm(s)
