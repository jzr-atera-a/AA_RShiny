# R/sims.R - interactive MBA simulators (the "Simulator" tab), engine ported from the TEC IMT app.
# A simulator is data plus one function: sliders (P), and f(p) -> list(plot = plotly, stats = character).
# The tab shows "What it illustrates and what to try", the sliders, the chart, "Computed by the app" and "How to read it".

P <- function(id, label, min, max, value, step = NULL, unit = "") list(id = id, label = label, min = min, max = max, value = value, step = step %||% signif((max - min) / 100, 2), unit = unit)
SIM <- function(id, title, desc, params, f, notes = character(0), guide = NULL) list(id = id, title = title, desc = desc, params = params, f = f, notes = notes, guide = guide)
SC <- c(gold = "#E8A020", navy = "#1a3a6a", teal = "#1e5a5a", blue = "#2A6FB5", red = "#C0392B", green = "#2E9D6A", grey = "#90a4ae")
sl <- function(p, xt, yt, ...) plotly::layout(p, xaxis = list(title = xt, gridcolor = "#dde3ea", zeroline = FALSE), yaxis = list(title = yt, gridcolor = "#dde3ea", zeroline = FALSE),
  font = list(family = "Nunito, system-ui, sans-serif", size = 12, color = "#2c3e50"), legend = list(orientation = "h", y = -0.22), margin = list(l = 65, r = 20, t = 20, b = 55),
  paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", hovermode = "x unified", ...) |> plotly::config(displaylogo = FALSE)
sfmt <- function(x, d = 3) trimws(formatC(signif(x, d), format = "fg", big.mark = ",", digits = d))
pct <- function(x, d = 1) paste0(formatC(100 * x, format = "f", digits = d), "%")
money <- function(x, d = 1, u = "") paste0(if (x < 0) "\u2212" else "", u, formatC(abs(x), format = "f", digits = d, big.mark = ","))
lines_plot <- function(x, ys, cols = unname(SC), dash = NULL, xt = "", yt = "") {
  p <- plotly::plot_ly()
  for (k in seq_along(ys)) p <- plotly::add_lines(p, x = x, y = ys[[k]], name = names(ys)[k], line = list(color = cols[(k - 1) %% length(cols) + 1], width = 2.6, dash = dash[k] %||% "solid"))
  sl(p, xt, yt)
}
add_pt <- function(p, x, y, label, col = SC[["red"]]) plotly::add_markers(p, x = x, y = y, name = label, marker = list(size = 11, color = col, line = list(color = "#fff", width = 1.5)))
pnorm_ <- stats::pnorm

SIMS <- list(
# ---------------------------------------------------------------- Corporate finance (MBA4) ----------------------------
SIM("npv", "NPV, IRR and payback of a project", "A project costs I\u2080 today and returns a cash flow that grows at g for N years. The curve is the NPV at every discount rate; where it crosses zero is the IRR.",
  list(P("I0", "Investment today", 50, 2000, 500, 10, "\u00a3k"), P("C1", "Cash flow in year 1", 10, 500, 110, 5, "\u00a3k"), P("g", "Growth of the cash flow", -10, 15, 2, 0.5, "%"),
       P("N", "Life", 1, 30, 8, 1, "years"), P("r", "Discount rate (cost of capital)", 1, 25, 9, 0.5, "%")),
  function(p) { t <- seq_len(p$N); cf <- p$C1 * (1 + p$g / 100)^(t - 1)
    npv <- function(r) -p$I0 + sum(cf / (1 + r)^t); rs <- seq(0, 0.4, length.out = 200); v <- vapply(rs, npv, 0)
    irr <- tryCatch(stats::uniroot(npv, c(-0.95, 5))$root, error = function(e) NA)
    cum <- cumsum(cf); pb <- if (any(cum >= p$I0)) { k <- which(cum >= p$I0)[1]; k - 1 + (p$I0 - c(0, cum)[k]) / cf[k] } else NA
    pl <- lines_plot(100 * rs, list("NPV" = v), xt = "Discount rate (%)", yt = "NPV (\u00a3k)") |> add_pt(p$r, npv(p$r / 100), "NPV at your rate")
    if (!is.na(irr) && irr < 0.4) pl <- add_pt(pl, 100 * irr, 0, "IRR", SC[["gold"]])
    list(plot = plotly::layout(pl, shapes = list(list(type = "line", x0 = 0, x1 = 40, y0 = 0, y1 = 0, line = list(color = SC[["grey"]], dash = "dot")))),
         stats = c(paste0("NPV at ", p$r, "% = ", money(npv(p$r / 100), 1, "\u00a3"), "k ", if (npv(p$r / 100) >= 0) "(accept: creates value)" else "(reject: destroys value)"),
                   paste0("IRR = ", if (is.na(irr)) "none" else pct(irr)), paste0("Payback = ", if (is.na(pb)) "not within the life" else paste(sfmt(pb), "years")),
                   paste0("Profitability index = PV of inflows / I\u2080 = ", sfmt((npv(p$r / 100) + p$I0) / p$I0)))) },
  c("NPV falls as the discount rate rises because distant cash flows are discounted more.", "A project with positive NPV earns more than the cost of capital; the IRR is the rate at which it just breaks even.")),
SIM("wacc", "Capital structure: cost of equity, WACC and leverage", "Relevers beta with the Hamada formula and lets the cost of debt rise with leverage; the WACC curve shows the trade-off between the tax shield and financial distress.",
  list(P("rf", "Risk-free rate", 0, 8, 4, 0.1, "%"), P("bu", "Unlevered (asset) beta", 0.3, 2, 1, 0.05), P("mrp", "Market risk premium", 3, 9, 5.5, 0.1, "%"),
       P("t", "Tax rate", 0, 40, 25, 1, "%"), P("rd0", "Cost of debt at low leverage", 2, 10, 5, 0.1, "%"), P("dv", "Your debt / value", 0, 80, 30, 1, "%")),
  function(p) { w <- seq(0, 0.85, length.out = 171); tx <- p$t / 100
    f <- function(w) { de <- w / (1 - w); bl <- p$bu * (1 + (1 - tx) * de); re <- p$rf / 100 + bl * p$mrp / 100; rd <- p$rd0 / 100 + 0.08 * w^3 / 0.5
      list(re = re, rd = rd, wacc = (1 - w) * re + w * rd * (1 - tx), bl = bl) }
    z <- lapply(w, f); wacc <- vapply(z, `[[`, 0, "wacc"); k <- which.min(wacc); me <- f(p$dv / 100)
    pl <- lines_plot(100 * w, list("Cost of equity" = 100 * vapply(z, `[[`, 0, "re"), "After-tax cost of debt" = 100 * vapply(z, function(x) x$rd * (1 - tx), 0), "WACC" = 100 * wacc),
                     cols = c(SC[["blue"]], SC[["teal"]], SC[["gold"]]), xt = "Debt / value (%)", yt = "%") |> add_pt(p$dv, 100 * me$wacc, "Your structure") |> add_pt(100 * w[k], 100 * wacc[k], "Minimum WACC", SC[["navy"]])
    list(plot = pl, stats = c(paste0("Levered beta = ", sfmt(me$bl), "; cost of equity = rf + \u03b2\u00b7MRP = ", pct(me$re)), paste0("Cost of debt = ", pct(me$rd), " (after tax ", pct(me$rd * (1 - tx)), ")"),
      paste0("WACC at ", p$dv, "% debt = ", pct(me$wacc, 2)), paste0("Minimum WACC ", pct(wacc[k], 2), " at about ", round(100 * w[k]), "% debt"))) },
  c("Without taxes and distress costs the WACC would be flat (Modigliani-Miller).", "The tax shield lowers the WACC at first; rising default risk pushes it back up.")),
SIM("bs", "Option pricing: Black-Scholes", "Value of a European call and put today and their payoff at expiry, as the share price moves.",
  list(P("S", "Share price today", 20, 200, 100, 1, "\u00a3"), P("K", "Strike", 20, 200, 100, 1, "\u00a3"), P("T", "Time to expiry", 0.05, 3, 1, 0.05, "years"),
       P("sig", "Volatility", 5, 80, 25, 1, "%"), P("r", "Risk-free rate", 0, 10, 4, 0.1, "%")),
  function(p) { bs <- function(S) { s <- p$sig / 100; r <- p$r / 100; d1 <- (log(S / p$K) + (r + s^2 / 2) * p$T) / (s * sqrt(p$T)); d2 <- d1 - s * sqrt(p$T)
      list(c = S * pnorm_(d1) - p$K * exp(-r * p$T) * pnorm_(d2), p = p$K * exp(-r * p$T) * pnorm_(-d2) - S * pnorm_(-d1), d = pnorm_(d1), d2 = d2) }
    Ss <- seq(max(1, 0.3 * p$K), 1.8 * p$K, length.out = 200); v <- lapply(Ss, bs); o <- bs(p$S)
    pl <- lines_plot(Ss, list("Call value today" = vapply(v, `[[`, 0, "c"), "Call payoff at expiry" = pmax(Ss - p$K, 0), "Put value today" = vapply(v, `[[`, 0, "p")),
                     cols = c(SC[["blue"]], SC[["grey"]], SC[["red"]]), dash = c("solid", "dot", "solid"), xt = "Share price (\u00a3)", yt = "Value (\u00a3)") |> add_pt(p$S, o$c, "Call at today's price", SC[["gold"]])
    list(plot = pl, stats = c(paste0("Call = ", money(o$c, 2, "\u00a3"), "; put = ", money(o$p, 2, "\u00a3")), paste0("Delta of the call N(d\u2081) = ", sfmt(o$d)),
      paste0("Risk-neutral probability of exercise N(d\u2082) = ", pct(pnorm_(o$d2))), paste0("Put-call parity: C \u2212 P = S \u2212 K e^{\u2212rT} = ", money(p$S - p$K * exp(-p$r / 100 * p$T), 2, "\u00a3")))) },
  c("The gap between the value today and the payoff at expiry is time value; it is largest at the money.", "Higher volatility raises both call and put values: the holder keeps the upside and limits the downside.")),
# ---------------------------------------------------------------- Investments (MFIN16) ---------------------------------
SIM("frontier", "Two-asset portfolio and the efficient frontier", "Risk and return of every mix of two assets; with a risk-free asset the best risky mix is the tangency portfolio (maximum Sharpe ratio).",
  list(P("m1", "Expected return, asset A", 1, 15, 6, 0.1, "%"), P("s1", "Volatility, asset A", 2, 40, 12, 0.5, "%"), P("m2", "Expected return, asset B", 1, 20, 10, 0.1, "%"),
       P("s2", "Volatility, asset B", 2, 50, 22, 0.5, "%"), P("rho", "Correlation", -1, 1, 0.2, 0.05), P("rf", "Risk-free rate", 0, 6, 3, 0.1, "%")),
  function(p) { w <- seq(0, 1, length.out = 201); m <- w * p$m1 + (1 - w) * p$m2; s <- sqrt((w * p$s1)^2 + ((1 - w) * p$s2)^2 + 2 * w * (1 - w) * p$rho * p$s1 * p$s2)
    k0 <- which.min(s); sh <- (m - p$rf) / s; k1 <- which.max(sh)
    pl <- plotly::add_lines(plotly::plot_ly(), x = s, y = m, name = "All mixes of A and B", line = list(color = SC[["blue"]], width = 2.6)) |>
      plotly::add_lines(x = c(0, s[k1] * 1.6), y = c(p$rf, p$rf + sh[k1] * s[k1] * 1.6), name = "Capital market line", line = list(color = SC[["gold"]], dash = "dash")) |>
      sl("Volatility (%)", "Expected return (%)") |> add_pt(s[k0], m[k0], "Minimum variance", SC[["teal"]]) |> add_pt(s[k1], m[k1], "Tangency (max Sharpe)")
    list(plot = pl, stats = c(paste0("Minimum-variance mix: ", round(100 * w[k0]), "% A, ", 100 - round(100 * w[k0]), "% B (\u03c3 = ", sfmt(s[k0]), "%)"),
      paste0("Tangency mix: ", round(100 * w[k1]), "% A; Sharpe ratio ", sfmt(sh[k1])), paste0("Diversification: with \u03c1 = ", p$rho, " the 50/50 mix has \u03c3 = ", sfmt(s[101]), "% against ", sfmt((p$s1 + p$s2) / 2), "% average"))) },
  c("The lower the correlation, the more the curve bends left: diversification removes risk at no cost in return.", "Every investor should hold the tangency mix, combined with the risk-free asset according to their risk appetite.")),
# ---------------------------------------------------------------- New venture finance (MBA58) ----------------------------
SIM("vc", "Venture capital method", "The VC method values a start-up backwards from its exit: exit value discounted at the VC's target return gives today's post-money valuation, and the investment buys a share of it.",
  list(P("exit", "Exit value (sale or IPO)", 10, 1000, 200, 5, "\u00a3m"), P("yrs", "Years to exit", 2, 10, 5, 1, "years"), P("tr", "Target return of the VC", 20, 80, 45, 1, "%"),
       P("inv", "Investment now", 0.5, 50, 5, 0.5, "\u00a3m"), P("ret", "Retention (dilution by later rounds)", 30, 100, 70, 1, "%")),
  function(p) { pv <- function(tr) p$exit / (1 + tr / 100)^p$yrs; trs <- seq(20, 80, by = 1)
    own <- function(tr) p$inv / pv(tr) / (p$ret / 100); post <- pv(p$tr) * p$ret / 100; o <- p$inv / post
    pl <- lines_plot(trs, list("Ownership needed today" = 100 * vapply(trs, own, 0)), xt = "Target return (%)", yt = "Ownership needed (%)") |> add_pt(p$tr, 100 * o, "Your target return")
    list(plot = pl, stats = c(paste0("PV of the exit at ", p$tr, "% = ", money(pv(p$tr), 1, "\u00a3"), "m"), paste0("Ownership needed at exit = ", pct(p$inv / pv(p$tr)), "; today, with ", p$ret, "% retention = ", pct(o)),
      paste0("Post-money = ", money(post, 1, "\u00a3"), "m; pre-money = ", money(post - p$inv, 1, "\u00a3"), "m"), paste0("Implied exit multiple on the investment = ", sfmt((o * p$ret / 100) * p$exit / p$inv), "\u00d7"))) },
  c("High target returns (40-60%) reflect the risk of failure, illiquidity and the VC's work, not the expected outcome of a typical start-up.", "Your MBA58 write-up applied this method to Alpha, Beta and Gamma.")),
# ---------------------------------------------------------------- International finance (MBA130) ------------------------
SIM("fx", "Covered interest parity and the carry trade", "CIP fixes the forward rate from the two interest rates. The carry trade borrows the low-rate currency and invests in the high-rate one: it earns the interest differential unless the high-rate currency falls by more.",
  list(P("S", "Spot (units of EM currency per US$)", 1, 40, 18, 0.1), P("iem", "Interest rate, emerging market", 0, 25, 10, 0.25, "%"), P("ius", "Interest rate, US", 0, 8, 4.5, 0.25, "%"),
       P("T", "Horizon", 0.25, 3, 1, 0.25, "years"), P("dep", "Realised depreciation of the EM currency", -20, 30, 3, 0.5, "%")),
  function(p) { F <- p$S * ((1 + p$iem / 100) / (1 + p$ius / 100))^p$T; d <- seq(-20, 30, length.out = 101)
    carry <- function(x) ((1 + p$iem / 100)^p$T / (1 + x / 100) - (1 + p$ius / 100)^p$T) * 100
    be <- 100 * ((1 + p$iem / 100)^p$T / (1 + p$ius / 100)^p$T - 1)
    pl <- lines_plot(d, list("Carry-trade return" = carry(d)), xt = "Realised depreciation of the EM currency (%)", yt = "Return per US$ 100 borrowed") |> add_pt(p$dep, carry(p$dep), "Your scenario") |>
      add_pt(be, 0, "Break-even = forward premium", SC[["gold"]])
    list(plot = pl, stats = c(paste0("CIP forward F = S\u00b7((1+i_EM)/(1+i_US))^T = ", sfmt(F, 4)), paste0("Forward premium (expected depreciation under UIP) = ", pct(F / p$S - 1, 2)),
      paste0("Carry return at ", p$dep, "% depreciation = ", sfmt(carry(p$dep)), " per US$ 100"), "UIP says the carry should earn nothing on average; the forward-premium puzzle (Fama, 1984) is that it usually earns something - until a crash.")) },
  c("Your MBA130 op-ed (Lanvern Prize) argued that EM currencies are an opportunity in the eye of the storm; this is the arithmetic behind that risk-reward.", "Large, sudden depreciations are the risk the carry premium pays for.")),
# ---------------------------------------------------------------- Behavioural finance (MBA83) ----------------------------
SIM("prospect", "Prospect theory: the value function", "Kahneman and Tversky's value function: concave for gains, convex and steeper for losses. It explains loss aversion, the disposition effect and why a fair coin-flip bet is refused.",
  list(P("lam", "Loss aversion \u03bb", 1, 4, 2.25, 0.05), P("a", "Curvature \u03b1", 0.3, 1, 0.88, 0.01), P("x", "Size of a 50/50 bet (win or lose)", 10, 1000, 100, 10, "\u00a3"),
       P("gam", "Probability weighting \u03b3", 0.3, 1, 0.61, 0.01)),
  function(p) { x <- seq(-1000, 1000, length.out = 401); v <- function(z) ifelse(z >= 0, abs(z)^p$a, -p$lam * abs(z)^p$a)
    w <- function(q) q^p$gam / (q^p$gam + (1 - q)^p$gam)^(1 / p$gam)
    bet <- w(0.5) * v(p$x) + w(0.5) * v(-p$x); need <- (p$lam)^(1 / p$a) * p$x
    pl <- lines_plot(x, list("Value v(x)" = v(x), "Linear (no bias)" = x^1 * (max(v(x)) / 1000)), cols = c(SC[["navy"]], SC[["grey"]]), dash = c("solid", "dot"), xt = "Gain or loss (\u00a3)", yt = "Subjective value")
    list(plot = pl, stats = c(paste0("Value of a 50/50 bet of \u00b1\u00a3", p$x, " = ", sfmt(bet), " (", if (bet < 0) "rejected" else "accepted", ")"),
      paste0("Win needed to accept a 50/50 bet that can lose \u00a3", p$x, ": about \u00a3", sfmt(need)), paste0("Decision weight of a 1% chance: ", pct(w(0.01), 1), "; of a 99% chance: ", pct(w(0.99), 1)))) },
  c("The kink at zero is loss aversion: losses hurt about twice as much as equal gains please.", "Your MBA83 essay asked whether pollution is a risk factor or a behavioural factor in asset prices.")),
# ---------------------------------------------------------------- Microeconomics (MBA1) -----------------------------------
SIM("market", "Supply, demand and a tax", "Linear demand and supply; a per-unit tax drives a wedge between what buyers pay and sellers receive. Who bears it depends on the slopes, not on who sends the cheque.",
  list(P("a", "Demand intercept (choke price)", 50, 200, 120, 1, "\u00a3"), P("b", "Demand slope", 0.2, 5, 1, 0.1), P("c", "Supply intercept", 0, 60, 20, 1, "\u00a3"),
       P("d", "Supply slope", 0.2, 5, 1, 0.1), P("tax", "Tax per unit", 0, 40, 10, 1, "\u00a3")),
  function(p) { q0 <- (p$a - p$c) / (p$b + p$d); P0 <- p$a - p$b * q0; q1 <- max(0, (p$a - p$c - p$tax) / (p$b + p$d)); pb <- p$a - p$b * q1; ps <- pb - p$tax
    q <- seq(0, (p$a) / p$b, length.out = 200)
    pl <- lines_plot(q, list("Demand" = p$a - p$b * q, "Supply" = p$c + p$d * q, "Supply + tax" = p$c + p$d * q + p$tax), cols = c(SC[["blue"]], SC[["green"]], SC[["red"]]), dash = c("solid", "solid", "dash"),
                     xt = "Quantity", yt = "Price (\u00a3)") |> add_pt(q0, P0, "Equilibrium without tax", SC[["gold"]]) |> add_pt(q1, pb, "Price buyers pay")
    list(plot = plotly::layout(pl, yaxis = list(range = c(0, p$a * 1.05))), stats = c(paste0("Without tax: Q = ", sfmt(q0), ", P = \u00a3", sfmt(P0)), paste0("With tax: Q = ", sfmt(q1), "; buyers pay \u00a3", sfmt(pb), ", sellers get \u00a3", sfmt(ps)),
      paste0("Buyers bear ", pct((pb - P0) / max(p$tax, 1e-9), 0), " of the tax (= d/(b+d))"), paste0("Tax revenue \u00a3", sfmt(p$tax * q1), "; deadweight loss \u00a3", sfmt(0.5 * p$tax * (q0 - q1))))) },
  c("The steeper (more inelastic) side of the market bears more of the tax.", "Deadweight loss grows with the square of the tax.")),
SIM("cournot", "Oligopoly: Cournot duopoly", "Two firms choose quantities; each best-responds to the other. The Cournot outcome lies between monopoly and perfect competition.",
  list(P("a", "Demand intercept a (P = a \u2212 bQ)", 50, 200, 120, 1), P("b", "Demand slope b", 0.5, 3, 1, 0.1), P("c1", "Marginal cost, firm 1", 0, 60, 20, 1), P("c2", "Marginal cost, firm 2", 0, 60, 30, 1)),
  function(p) { q1 <- max(0, (p$a - 2 * p$c1 + p$c2) / (3 * p$b)); q2 <- max(0, (p$a - 2 * p$c2 + p$c1) / (3 * p$b)); Q <- q1 + q2; Pc <- p$a - p$b * Q
    cm <- min(p$c1, p$c2); qm <- (p$a - cm) / (2 * p$b); qpc <- (p$a - cm) / p$b
    x <- seq(0, p$a / p$b, length.out = 200)
    pl <- lines_plot(x, list("Firm 1 best response q\u2081(q\u2082)" = pmax(0, (p$a - p$c1 - p$b * x) / (2 * p$b))), cols = SC[["blue"]], xt = "q\u2082", yt = "q\u2081") |>
      plotly::add_lines(x = pmax(0, (p$a - p$c2 - p$b * x) / (2 * p$b)), y = x, name = "Firm 2 best response q\u2082(q\u2081)", line = list(color = SC[["green"]], width = 2.6)) |> add_pt(q2, q1, "Cournot equilibrium")
    list(plot = pl, stats = c(paste0("Cournot: q\u2081 = ", sfmt(q1), ", q\u2082 = ", sfmt(q2), ", price ", sfmt(Pc)), paste0("Profits: firm 1 ", sfmt((Pc - p$c1) * q1), ", firm 2 ", sfmt((Pc - p$c2) * q2)),
      paste0("Total output: monopoly ", sfmt(qm), " < Cournot ", sfmt(Q), " < competition ", sfmt(qpc)))) },
  c("The lower-cost firm produces more and earns more.", "With more firms the Cournot outcome approaches perfect competition.")),
# ---------------------------------------------------------------- Business analytics (MBA2) -------------------------------
SIM("ols", "Regression: estimating a relationship from noisy data", "Simulated data y = \u03b1 + \u03b2x + noise and the least-squares line; the estimate wobbles around the truth, more so with less data and more noise.",
  list(P("n", "Observations", 5, 500, 40, 1), P("beta", "True slope \u03b2", -3, 3, 1.5, 0.1), P("noise", "Noise (s.d.)", 0.1, 10, 3, 0.1), P("seed", "Sample (random seed)", 1, 50, 7, 1)),
  function(p) { set.seed(p$seed); x <- stats::runif(p$n, 0, 10); y <- 2 + p$beta * x + stats::rnorm(p$n, 0, p$noise); m <- stats::lm(y ~ x); cf <- summary(m)$coefficients
    xs <- c(0, 10)
    pl <- plotly::add_markers(plotly::plot_ly(), x = x, y = y, name = "Data", marker = list(color = SC[["blue"]], opacity = 0.6)) |>
      plotly::add_lines(x = xs, y = stats::coef(m)[1] + stats::coef(m)[2] * xs, name = "OLS fit", line = list(color = SC[["gold"]], width = 3)) |>
      plotly::add_lines(x = xs, y = 2 + p$beta * xs, name = "True line", line = list(color = SC[["grey"]], dash = "dot")) |> sl("x", "y")
    list(plot = pl, stats = c(paste0("\u03b2\u0302 = ", sfmt(cf[2, 1]), " (true ", p$beta, "), standard error ", sfmt(cf[2, 2])), paste0("t = ", sfmt(cf[2, 3]), ", p-value ", formatC(cf[2, 4], format = "g", digits = 3)),
      paste0("95% CI for \u03b2: [", sfmt(cf[2, 1] - 1.96 * cf[2, 2]), ", ", sfmt(cf[2, 1] + 1.96 * cf[2, 2]), "]"), paste0("R\u00b2 = ", sfmt(summary(m)$r.squared)))) },
  c("The standard error shrinks with \u221an: four times the data halves it.", "R\u00b2 measures fit, not causality: an omitted variable can bias \u03b2\u0302 even with a high R\u00b2.")),
# ---------------------------------------------------------------- Operations (MBA15) --------------------------------------
SIM("newsvendor", "Newsvendor: how much to order", "One order before uncertain (normal) demand. Each unsold unit costs c \u2212 salvage; each unit short costs the lost margin. The optimal order sets the probability of selling out equal to the critical ratio.",
  list(P("price", "Price", 2, 100, 20, 0.5, "\u00a3"), P("cost", "Unit cost", 1, 80, 8, 0.5, "\u00a3"), P("salv", "Salvage value", 0, 40, 2, 0.5, "\u00a3"),
       P("mu", "Mean demand", 50, 2000, 500, 10, "units"), P("sd", "Demand s.d.", 5, 800, 150, 5, "units")),
  function(p) { cu <- p$price - p$cost; co <- p$cost - p$salv; cr <- cu / (cu + co); qs <- seq(max(0, p$mu - 3 * p$sd), p$mu + 3 * p$sd, length.out = 200)
    ep <- function(q) { z <- (q - p$mu) / p$sd; ls <- p$sd * (stats::dnorm(z) - z * (1 - pnorm_(z))); sales <- p$mu - ls; p$price * sales + p$salv * (q - sales) - p$cost * q }
    qo <- stats::qnorm(min(max(cr, 1e-4), 1 - 1e-4), p$mu, p$sd)
    pl <- lines_plot(qs, list("Expected profit" = vapply(qs, ep, 0)), xt = "Order quantity", yt = "Expected profit (\u00a3)") |> add_pt(qo, ep(qo), "Optimal order") |> add_pt(p$mu, ep(p$mu), "Order = mean demand", SC[["gold"]])
    list(plot = pl, stats = c(paste0("Critical ratio = cu/(cu+co) = ", sfmt(cu), "/(", sfmt(cu), "+", sfmt(co), ") = ", pct(cr)), paste0("Optimal order Q* = ", round(qo), " units (z = ", sfmt(stats::qnorm(cr)), ")"),
      paste0("Expected profit at Q*: \u00a3", sfmt(ep(qo), 4), " vs \u00a3", sfmt(ep(p$mu), 4), " ordering the mean"))) },
  c("High-margin products are over-stocked (cr > 50%), low-margin ones under-stocked.", "More demand uncertainty moves Q* further from the mean and lowers profit: forecasting has a value.")),
SIM("queue", "Queues: waiting time and utilisation", "M/M/c queue (random arrivals and service times) with c servers. Waiting time explodes as utilisation approaches 100%.",
  list(P("lam", "Arrivals per hour", 1, 100, 18, 1), P("mu", "Services per hour per server", 1, 60, 10, 1), P("c", "Servers", 1, 10, 2, 1)),
  function(p) { erl <- function(l, m, c) { a <- l / m; r <- a / c; if (r >= 1) return(NA); s <- sum(a^(0:(c - 1)) / factorial(0:(c - 1))); pc <- a^c / factorial(c) / (1 - r); pw <- pc / (s + pc); pw / (c * m - l) }
    ls <- seq(0.5, p$c * p$mu * 0.98, length.out = 150); wq <- vapply(ls, function(l) erl(l, p$mu, p$c), 0) * 60
    w0 <- erl(p$lam, p$mu, p$c)
    pl <- lines_plot(100 * ls / (p$c * p$mu), list("Average wait in queue (min)" = wq), xt = "Utilisation (%)", yt = "Minutes")
    if (!is.na(w0)) pl <- add_pt(pl, 100 * p$lam / (p$c * p$mu), 60 * w0, "Your system")
    list(plot = pl, stats = c(paste0("Utilisation \u03c1 = \u03bb/(c\u03bc) = ", pct(p$lam / (p$c * p$mu))), if (is.na(w0)) "Unstable: arrivals exceed capacity, the queue grows without limit." else
      paste0("Average wait in queue = ", sfmt(60 * w0), " min; in system = ", sfmt(60 * (w0 + 1 / p$mu)), " min"), if (!is.na(w0)) paste0("Average number waiting (Little's law L = \u03bbW) = ", sfmt(p$lam * w0)))) },
  c("Running resources close to 100% busy makes customers wait a very long time: slack capacity buys service.", "Pooling servers (one queue for c servers) waits less than c separate queues.")),
SIM("sixsigma", "Process capability and sigma level", "A normal process against its specification limits: Cp, Cpk, defects per million and the sigma level (with the conventional 1.5\u03c3 shift).",
  list(P("mean", "Process mean", 90, 110, 101, 0.1), P("sd", "Process s.d.", 0.2, 6, 1.5, 0.05), P("lsl", "Lower spec limit", 80, 100, 95, 0.5), P("usl", "Upper spec limit", 100, 120, 105, 0.5)),
  function(p) { x <- seq(p$mean - 5 * p$sd, p$mean + 5 * p$sd, length.out = 300); y <- stats::dnorm(x, p$mean, p$sd)
    cp <- (p$usl - p$lsl) / (6 * p$sd); cpk <- min(p$usl - p$mean, p$mean - p$lsl) / (3 * p$sd)
    dp <- pnorm_(p$lsl, p$mean, p$sd) + 1 - pnorm_(p$usl, p$mean, p$sd); dpmo <- 1e6 * dp; sig <- stats::qnorm(1 - max(dp, 1e-12)) + 1.5
    pl <- lines_plot(x, list("Process" = y), xt = "Measurement", yt = "Density") |>
      plotly::layout(shapes = list(list(type = "line", x0 = p$lsl, x1 = p$lsl, y0 = 0, y1 = max(y), line = list(color = SC[["red"]], dash = "dash")),
                                   list(type = "line", x0 = p$usl, x1 = p$usl, y0 = 0, y1 = max(y), line = list(color = SC[["red"]], dash = "dash"))))
    list(plot = pl, stats = c(paste0("Cp = (USL \u2212 LSL)/6\u03c3 = ", sfmt(cp)), paste0("Cpk = ", sfmt(cpk), if (cpk < 1.33) " (below the usual 1.33 target)" else " (capable)"),
      paste0("Defects per million = ", sfmt(dpmo, 4)), paste0("Sigma level (short-term, +1.5\u03c3 shift) = ", sfmt(sig)))) },
  c("Cp only compares spread with tolerance; Cpk also punishes an off-centre mean.", "Six Sigma = 3.4 defects per million: the spec limit sits 6\u03c3 from the mean (4.5\u03c3 after the shift).")),
# ---------------------------------------------------------------- Summer project: AI inference (MBA36IP) ------------------
SIM("inference", "AI inference: energy, cost and carbon", "A first-principles estimate in the spirit of your CCAF reflective report: a model of N parameters needs about 2N floating-point operations per generated token; GPUs deliver a fraction of their peak.",
  list(P("N", "Model size", 1, 1000, 70, 1, "billion parameters"), P("tok", "Tokens generated per query", 50, 4000, 500, 50), P("q", "Queries per day", 1, 1000, 100, 1, "million"),
       P("peak", "GPU peak throughput", 100, 2000, 989, 1, "TFLOP/s"), P("util", "Utilisation achieved", 5, 70, 30, 1, "%"), P("pw", "GPU power", 300, 1200, 700, 10, "W"),
       P("pue", "Data-centre PUE", 1, 2, 1.2, 0.01), P("price", "Electricity price", 0.03, 0.4, 0.1, 0.01, "$/kWh"), P("ci", "Grid carbon intensity", 20, 800, 350, 10, "gCO\u2082/kWh")),
  function(p) { ewh <- function(N) { fl <- 2 * N * 1e9 * p$tok; secs <- fl / (p$peak * 1e12 * p$util / 100); secs * p$pw * p$pue / 3600 }
    Ns <- 10^seq(0, 3, length.out = 100); e <- ewh(p$N); day <- e * p$q * 1e6 / 1e6
    pl <- lines_plot(Ns, list("Energy per query (Wh)" = vapply(Ns, ewh, 0)), xt = "Model size (billion parameters)", yt = "Wh per query") |> plotly::layout(xaxis = list(type = "log"), yaxis = list(type = "log")) |> add_pt(p$N, e, "Your model")
    list(plot = pl, stats = c(paste0("Energy per query \u2248 ", sfmt(e), " Wh"), paste0("Per day: ", sfmt(day), " MWh = ", sfmt(day / 24), " MW average draw"),
      paste0("Electricity cost: $", sfmt(day * 1000 * p$price, 4), " per day ($", sfmt(day * 1000 * p$price * 365 / 1e6), "m per year)"),
      paste0("Emissions: ", sfmt(day * p$ci / 1000), " tCO\u2082 per day"))) },
  c("Energy scales with model size \u00d7 tokens: smaller models, shorter answers and better utilisation are the levers.", "PUE and the grid's carbon intensity turn the same compute into very different footprints (see also MBA116 Green Data).")),
# ---------------------------------------------------------------- Private credit (ELEC_PC, MBA35) -------------------------
SIM("privcredit", "Private credit vs high-yield bonds: net return", "Expected loss = default rate \u00d7 (1 \u2212 recovery). Private credit earns a floating base rate plus a wider spread and fees; fund leverage and fees change what the investor keeps.",
  list(P("base", "Base rate (SOFR)", 0, 7, 4.3, 0.1, "%"), P("sp", "Private credit spread", 3, 9, 5.75, 0.05, "%"), P("fee", "Upfront fees (annualised)", 0, 2, 0.6, 0.05, "%"),
       P("dr", "Annual default rate", 0, 10, 2, 0.1, "%"), P("rec", "Recovery rate", 20, 80, 60, 1, "%"), P("lev", "Fund leverage (debt/equity)", 0, 2, 1, 0.05, "\u00d7"),
       P("col", "Cost of fund leverage", 2, 10, 6.5, 0.1, "%"), P("mf", "Management and incentive fees", 0, 3, 1.5, 0.1, "%"), P("hys", "HY bond spread", 2, 8, 3.5, 0.05, "%")),
  function(p) { pc <- function(dr) { u <- p$base + p$sp + p$fee - dr * (1 - p$rec / 100); u + p$lev * (u - p$col) - p$mf }
    hy <- function(dr) 4.2 + p$hys - dr * (1 - 0.4)
    d <- seq(0, 10, length.out = 101)
    pl <- lines_plot(d, list("Private credit fund (net, levered)" = pc(d), "Private credit loans (unlevered, gross)" = p$base + p$sp + p$fee - d * (1 - p$rec / 100), "High-yield bonds (40% recovery)" = hy(d)),
                     cols = c(SC[["navy"]], SC[["blue"]], SC[["gold"]]), dash = c("solid", "dot", "solid"), xt = "Annual default rate (%)", yt = "Expected return (%)") |> add_pt(p$dr, pc(p$dr), "Your scenario")
    be <- tryCatch(stats::uniroot(function(x) pc(x) - hy(x), c(0, 30))$root, error = function(e) NA)
    list(plot = pl, stats = c(paste0("Unlevered loan yield = ", sfmt(p$base + p$sp + p$fee), "%; expected loss = ", sfmt(p$dr * (1 - p$rec / 100)), "%"),
      paste0("Net levered fund return = ", sfmt(pc(p$dr)), "% vs HY ", sfmt(hy(p$dr)), "%"), paste0("Illiquidity premium over HY at this default rate: ", sfmt(pc(p$dr) - hy(p$dr)), " pp"),
      if (!is.na(be)) paste0("Defaults at which the edge over HY disappears: ", sfmt(be), "% a year") else "The fund keeps an edge over HY at every default rate up to 30%.")) },
  c("Your Finance Concentration draft asked whether institutional investors should increase their allocation to private credit; the premium has to pay for illiquidity, leverage and fees.", "Leverage magnifies both the spread over the cost of debt and the credit losses.")),
# ---------------------------------------------------------------- Private equity (MFIN19) ---------------------------------
SIM("lbo", "Leveraged buyout returns", "Buy a company with debt and equity, grow EBITDA, pay down debt with cash flow and sell. Returns come from EBITDA growth, multiple expansion and deleveraging.",
  list(P("e0", "Entry EBITDA", 10, 200, 50, 1, "\u00a3m"), P("m0", "Entry multiple", 4, 16, 10, 0.25, "\u00d7"), P("debt", "Debt at entry", 0, 75, 55, 1, "% of price"),
       P("g", "EBITDA growth", -5, 20, 6, 0.5, "%/yr"), P("m1", "Exit multiple", 4, 16, 10, 0.25, "\u00d7"), P("yrs", "Holding period", 2, 8, 5, 1, "years"),
       P("int", "Interest rate on debt", 3, 14, 8, 0.25, "%"), P("fcf", "Free cash flow before interest (% of EBITDA)", 20, 70, 45, 1, "%")),
  function(p) { price <- p$e0 * p$m0; D <- price * p$debt / 100; E0 <- price - D; e <- p$e0; d <- D; path <- E0
    for (y in seq_len(p$yrs)) { e <- e * (1 + p$g / 100); cash <- e * p$fcf / 100 - d * p$int / 100; d <- max(0, d - cash); path <- c(path, e * p$m1 - d) }
    EV1 <- e * p$m1; E1 <- EV1 - d; moic <- E1 / E0; irr <- moic^(1 / p$yrs) - 1
    gro <- (e - p$e0) * p$m0; mult <- e * (p$m1 - p$m0); del <- D - d
    pl <- plotly::plot_ly(x = c("Equity in", "EBITDA growth", "Multiple change", "Debt paydown", "Equity out"), y = c(E0, gro, mult, del, E1),
      type = "waterfall", measure = c("absolute", "relative", "relative", "relative", "total"), connector = list(line = list(color = SC[["grey"]])),
      increasing = list(marker = list(color = SC[["green"]])), decreasing = list(marker = list(color = SC[["red"]])), totals = list(marker = list(color = SC[["navy"]]))) |> sl("", "\u00a3m")
    list(plot = pl, stats = c(paste0("Entry price \u00a3", sfmt(price), "m = debt \u00a3", sfmt(D), "m + equity \u00a3", sfmt(E0), "m"), paste0("Exit EV \u00a3", sfmt(EV1), "m, remaining debt \u00a3", sfmt(d), "m"),
      paste0("MOIC = ", sfmt(moic), "\u00d7; IRR = ", pct(irr)), "Value bridge: equity in + growth + multiple change + debt paydown = equity out")) },
  c("More debt raises the equity IRR when the business performs, and wipes out equity when it does not.", "Paying a high entry multiple and exiting at a lower one (multiple contraction) is the classic LBO trap.")),
# ---------------------------------------------------------------- Financial reporting (MBA5) ------------------------------
SIM("dupont", "DuPont analysis of ROE", "Return on equity split into profitability (margin), efficiency (asset turnover) and leverage (equity multiplier).",
  list(P("pm", "Net profit margin", -10, 30, 8, 0.5, "%"), P("at", "Asset turnover", 0.2, 3, 1.1, 0.05, "\u00d7"), P("em", "Equity multiplier (assets/equity)", 1, 6, 2, 0.05, "\u00d7")),
  function(p) { roa <- p$pm / 100 * p$at; roe <- roa * p$em
    pl <- plotly::plot_ly(x = c("Net margin", "\u00d7 Asset turnover = ROA", "\u00d7 Equity multiplier = ROE"), y = 100 * c(p$pm / 100, roa, roe), type = "bar",
                          marker = list(color = c(SC[["blue"]], SC[["teal"]], SC[["gold"]])), text = paste0(sfmt(100 * c(p$pm / 100, roa, roe)), "%"), textposition = "outside") |> sl("", "%")
    list(plot = pl, stats = c(paste0("ROA = margin \u00d7 turnover = ", pct(roa)), paste0("ROE = ROA \u00d7 equity multiplier = ", pct(roe)), paste0("Debt / assets implied by the multiplier = ", pct(1 - 1 / p$em)))) },
  c("Two companies with the same ROE can get there very differently: a supermarket by turnover, a luxury brand by margin, a bank by leverage.", "ROE raised by leverage carries more risk than ROE raised by margin or turnover.")),
# ---------------------------------------------------------------- Marketing (MBA11) -----------------------------------------
SIM("clv", "Customer lifetime value", "Present value of the margin a customer generates while they stay, minus what it costs to acquire them.",
  list(P("m", "Margin per customer per year", 5, 500, 120, 5, "\u00a3"), P("ret", "Retention rate", 10, 98, 75, 1, "%"), P("r", "Discount rate", 2, 25, 10, 0.5, "%"), P("cac", "Acquisition cost", 0, 1000, 200, 10, "\u00a3")),
  function(p) { yrs <- 0:20; surv <- (p$ret / 100)^yrs; pv <- p$m * surv / (1 + p$r / 100)^yrs; clv <- p$m * (1 + p$r / 100) / (1 + p$r / 100 - p$ret / 100)
    pl <- lines_plot(yrs, list("Cumulative discounted margin" = cumsum(pv), "Acquisition cost" = rep(p$cac, length(yrs))), cols = c(SC[["blue"]], SC[["red"]]), dash = c("solid", "dash"), xt = "Years since acquisition", yt = "\u00a3")
    list(plot = pl, stats = c(paste0("CLV = m(1+r)/(1+r\u2212retention) = \u00a3", sfmt(clv)), paste0("CLV \u2212 acquisition cost = \u00a3", sfmt(clv - p$cac)), paste0("Expected customer life = 1/(1\u2212retention) = ", sfmt(1 / (1 - p$ret / 100)), " years"))) },
  c("Retention is the strongest lever: going from 75% to 85% raises CLV far more than a 10% higher margin.", "Spend on acquisition only while CLV exceeds it.")),
SIM("bass", "Diffusion of an innovation (Bass model)", "Adoption driven by innovators (p) and imitators (q): the S-curve behind EV charging (your MBA108 essay on BP) and new products in emerging markets (MBA96).",
  list(P("p", "Innovation coefficient p", 0.001, 0.1, 0.01, 0.001), P("q", "Imitation coefficient q", 0.05, 0.9, 0.4, 0.01), P("M", "Market potential", 1, 100, 30, 1, "million")),
  function(p) { t <- seq(0, 25, length.out = 251); e <- exp(-(p$p + p$q) * t); F <- (1 - e) / (1 + p$q / p$p * e); f <- diff(c(0, F)) / diff(c(0, t)); f[1] <- p$p
    tp <- log(p$q / p$p) / (p$p + p$q)
    pl <- lines_plot(t, list("Cumulative adopters (million)" = p$M * F, "New adopters per year (million)" = p$M * f), cols = c(SC[["navy"]], SC[["gold"]]), xt = "Years from launch", yt = "Million")
    list(plot = pl, stats = c(paste0("Peak adoption at t* = ln(q/p)/(p+q) = ", if (tp > 0) paste(sfmt(tp), "years") else "launch"), paste0("Half the market reached after ", sfmt(t[which(F >= 0.5)[1]]), " years"),
      paste0("Share of adopters by year 5: ", pct(F[which.min(abs(t - 5))])))) },
  c("A high q/p ratio gives a slow start and an explosive middle: word of mouth dominates.", "Planning capacity (charging points, factories) for the middle of the S-curve avoids both shortage and idle assets.")),
# ---------------------------------------------------------------- Negotiations (MBA33) -------------------------------------
SIM("zopa", "Negotiation: reservation values, ZOPA and the split", "A seller and a buyer each have a walk-away point (from their BATNA). Any deal inside the zone of possible agreement beats both BATNAs; how the surplus is split depends on bargaining power and anchors.",
  list(P("sr", "Seller's reservation price", 50, 150, 80, 1, "\u00a3k"), P("br", "Buyer's reservation price", 50, 150, 110, 1, "\u00a3k"), P("pow", "Seller's bargaining power", 0, 100, 50, 1, "%"),
       P("anch", "Seller's first offer (anchor)", 50, 200, 130, 1, "\u00a3k")),
  function(p) { z <- p$br - p$sr
    if (z <= 0) return(list(plot = plotly::plot_ly(x = c("Seller walks away below", "Buyer walks away above"), y = c(p$sr, p$br), type = "bar", marker = list(color = c(SC[["red"]], SC[["blue"]]))) |> sl("", "\u00a3k"),
      stats = c("No ZOPA: the buyer's maximum is below the seller's minimum.", "Options: improve your BATNA, add issues (terms, timing) to create value, or walk away.")))
    nb <- p$sr + p$pow / 100 * z; anch <- min(1, max(0, (p$anch - p$br) / (abs(p$br - p$sr) + 1))); deal <- min(p$br, nb + 0.15 * anch * (p$br - nb))
    pl <- plotly::plot_ly() |> plotly::add_segments(x = p$sr, xend = p$br, y = 1, yend = 1, name = "ZOPA", line = list(color = SC[["green"]], width = 14)) |>
      add_pt(deal, 1, "Likely deal") |> add_pt(p$anch, 1, "Seller's anchor", SC[["gold"]]) |> sl("Price (\u00a3k)", "") |> plotly::layout(yaxis = list(showticklabels = FALSE, range = c(0.5, 1.5)))
    list(plot = pl, stats = c(paste0("ZOPA = \u00a3", p$sr, "k to \u00a3", p$br, "k (surplus \u00a3", z, "k)"), paste0("Nash split with ", p$pow, "% seller power: \u00a3", sfmt(nb), "k"),
      paste0("With an ambitious first offer the deal drifts to about \u00a3", sfmt(deal), "k (anchoring)"), paste0("Seller gains \u00a3", sfmt(deal - p$sr), "k over BATNA; buyer \u00a3", sfmt(p$br - deal), "k"))) },
  c("Improving your BATNA moves your reservation price and your share of the surplus.", "Your Negotiations Lab diary reflects on these dynamics across the cases.")),
# ---------------------------------------------------------------- Macroeconomics (MBA54) -----------------------------------
SIM("taylor", "Monetary policy: the Taylor rule", "A central bank sets its rate from inflation and the output gap: i = r* + \u03c0 + a(\u03c0 \u2212 \u03c0*) + b\u00b7gap. Leaning against inflation by more than one-for-one (the Taylor principle) stabilises prices.",
  list(P("pi", "Inflation", -2, 12, 3.5, 0.1, "%"), P("tgt", "Inflation target", 0, 5, 2, 0.1, "%"), P("gap", "Output gap", -6, 6, -0.5, 0.1, "% of potential"),
       P("rs", "Neutral real rate r*", -1, 4, 1, 0.1, "%"), P("a", "Weight on inflation a", 0, 2, 0.5, 0.05), P("b", "Weight on the output gap b", 0, 2, 0.5, 0.05)),
  function(p) { tr <- function(pi, g) p$rs + pi + p$a * (pi - p$tgt) + p$b * g; pis <- seq(-2, 12, length.out = 141); i0 <- tr(p$pi, p$gap)
    pl <- lines_plot(pis, list("Output gap \u22123%" = tr(pis, -3), "Output gap 0" = tr(pis, 0), "Output gap +3%" = tr(pis, 3)), cols = c(SC[["blue"]], SC[["navy"]], SC[["red"]]), xt = "Inflation (%)", yt = "Policy rate (%)") |>
      add_pt(p$pi, i0, "Your economy", SC[["gold"]])
    list(plot = pl, stats = c(paste0("Taylor rate = ", sfmt(i0), "%", if (i0 < 0) " (below zero: the lower bound binds, so QE or forward guidance)" else ""), paste0("Real policy rate = ", sfmt(i0 - p$pi), "% vs neutral ", p$rs, "%"),
      paste0("Stance: ", if (i0 - p$pi > p$rs) "restrictive" else "accommodative"))) },
  c("The slope of each line is 1 + a: above one, a rise in inflation raises the real rate (Taylor principle).", "Your MBA54 letter asked whether AI financial advice is a helpful tool or a dangerous shortcut for households facing these rates.")),
# ---------------------------------------------------------------- Organisations vs markets (MBA117) --------------------------
SIM("agency", "Incentive contracts: the principal-agent trade-off", "Linear contract w = salary + b \u00d7 output. Strong incentives raise effort but load risk on a risk-averse agent; the optimal bonus share falls with noise and risk aversion (Holmstr\u00f6m-Milgrom).",
  list(P("r", "Agent's risk aversion", 0, 5, 1, 0.05), P("s2", "Noise in measured output (variance)", 0, 10, 2, 0.1), P("c", "Effort cost curvature", 0.1, 3, 1, 0.05)),
  function(p) { bstar <- function(s2) 1 / (1 + p$r * p$c * s2); ss <- seq(0, 10, length.out = 101); b <- bstar(p$s2); eff <- b / p$c
    pl <- lines_plot(ss, list("Optimal bonus share b*" = bstar(ss)), xt = "Noise in measured output", yt = "b*") |> add_pt(p$s2, b, "Your setting")
    list(plot = pl, stats = c(paste0("b* = 1/(1 + r\u00b7c\u00b7\u03c3\u00b2) = ", sfmt(b)), paste0("Effort induced = b/c = ", sfmt(eff), " (first-best ", sfmt(1 / p$c), ")"),
      paste0("Risk premium paid to the agent = \u00bd r b\u00b2 \u03c3\u00b2 = ", sfmt(0.5 * p$r * b^2 * p$s2)))) },
  c("When performance is hard to measure, pay should be flatter and other tools (monitoring, career concerns, culture) matter more.", "Your MBA117 essay applied incentive design to a bank's green-loan decision for H&M.")),
# ---------------------------------------------------------------- M&A (MBA141) ----------------------------------------------
SIM("accretion", "M&A: EPS accretion or dilution", "An acquirer buys a target with a mix of cash (borrowed) and new shares. The deal is accretive if the acquirer's earnings per share rise.",
  list(P("ae", "Acquirer net income", 50, 2000, 500, 10, "\u00a3m"), P("ash", "Acquirer shares", 50, 1000, 250, 5, "m"), P("apx", "Acquirer share price", 5, 100, 30, 0.5, "\u00a3"),
       P("te", "Target net income", 5, 500, 60, 1, "\u00a3m"), P("price", "Price paid for the target", 100, 5000, 1000, 10, "\u00a3m"), P("stock", "Paid in shares", 0, 100, 50, 1, "%"),
       P("kd", "Pre-tax cost of debt for the cash part", 1, 12, 6, 0.25, "%"), P("syn", "After-tax synergies", 0, 200, 20, 1, "\u00a3m")),
  function(p) { eps0 <- p$ae / p$ash; f <- function(s) { new <- p$price * s / 100 / p$apx; int <- p$price * (1 - s / 100) * p$kd / 100 * 0.75; (p$ae + p$te + p$syn - int) / (p$ash + new) }
    ss <- 0:100; acc <- (vapply(ss, f, 0) / eps0 - 1) * 100
    pl <- lines_plot(ss, list("EPS accretion (+) / dilution (\u2212)" = acc), xt = "Share of the price paid in stock (%)", yt = "%") |> add_pt(p$stock, (f(p$stock) / eps0 - 1) * 100, "Your deal") |>
      plotly::layout(shapes = list(list(type = "line", x0 = 0, x1 = 100, y0 = 0, y1 = 0, line = list(color = SC[["grey"]], dash = "dot"))))
    list(plot = pl, stats = c(paste0("EPS before = \u00a3", sfmt(eps0), "; after = \u00a3", sfmt(f(p$stock))), paste0("Accretion = ", sfmt((f(p$stock) / eps0 - 1) * 100), "%"),
      paste0("P/E paid for the target = ", sfmt(p$price / p$te), " vs acquirer P/E ", sfmt(p$apx / eps0)), "Rule of thumb: buying a target on a lower P/E than your own with stock is accretive; EPS accretion is not the same as value creation.")) },
  c("Accretion depends on financing, not only on value: cheap debt makes almost any deal look accretive.", "Synergies are what justify a premium; ESG integration (MBA141) can be a source of both risk and synergy."))
)
names(SIMS) <- vapply(SIMS, function(s) s$id, "")

sim_ui <- function(s, inst) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(tags$div(class = "tip-box", "Simulator not found: ", s$id))
  ns <- function(x) paste0("sim_", inst, "_", x)
  g <- SIM_GUIDE[[s$id]]
  pbox(s$title %||% S$title, icon_name = "sliders-h", status = "primary", cls = "sim-card",
    tags$p(class = "muted", HTML(md_inline(s$desc %||% S$desc))),
    if (!is.null(g)) tags$div(class = "sim-guide", tags$div(class = "sg-h", icon("lightbulb"), " What it illustrates and what to try"), tags$p(g[[1]]), if (length(g[[2]])) tags$ul(lapply(g[[2]], tags$li))),
    tags$div(class = "sim-grid",
      tags$div(class = "sim-ctl", lapply(S$params, function(q) { v <- s$values[[q$id]] %||% q$value
        sliderInput(ns(q$id), paste0(q$label, if (nzchar(q$unit)) paste0(" (", q$unit, ")") else ""), min = q$min, max = q$max, value = v, step = q$step, width = "100%") })),
      tags$div(class = "sim-plot", plotly::plotlyOutput(ns("plot"), height = s$height %||% "420px"))),
    tags$div(class = "hc-panel", tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("calculator"), " Computed by the app"), uiOutput(ns("stats"))),
             tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("book-reader"), " How to read it"), lapply(c(unlist(s$notes), S$notes), function(n) tags$div(class = "hc-li muted", HTML(md_inline(n)))))))
}
sim_server <- function(s, inst, input, output) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(invisible())
  ns <- function(x) paste0("sim_", inst, "_", x)
  res <- reactive({ p <- lapply(S$params, function(q) input[[ns(q$id)]] %||% (s$values[[q$id]] %||% q$value)); names(p) <- vapply(S$params, `[[`, "", "id")
    tryCatch(S$f(p), error = function(e) list(plot = NULL, stats = paste("Could not compute:", conditionMessage(e)))) })
  output[[ns("plot")]] <- plotly::renderPlotly({ r <- res(); req(r$plot); r$plot })
  output[[ns("stats")]] <- renderUI(tagList(lapply(Filter(Negate(is.null), as.list(res()$stats)), function(x) tags$div(class = "hc-li", x))))
}
