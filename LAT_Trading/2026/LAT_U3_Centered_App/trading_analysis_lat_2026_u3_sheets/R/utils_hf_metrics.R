# R/utils_hf_metrics.R - 22 Dec 2026: every metric the app can work out, in four areas the user chooses from: technical, statistical,
# fundamental and complementary. Pure functions; used by Hedge Fund > Choose metrics and Market Tools > Choose metrics.
# unit: pct, num, int, money, days, p (probability). dir: 1 higher is better, -1 lower is better, 0 neither. min = days needed.
hf_mt_txt <- "key|label|area|unit|dir|min|what
sma20|Price against its 20-day average|T|pct|0|20|above 0: short trend up
sma50|Price against its 50-day average|T|pct|1|50|above 0: medium trend up
sma200|Price against its 200-day average|T|pct|1|200|above 0: long trend up
cross|50-day against 200-day average|T|pct|1|200|above 0: golden cross; below: death cross
macd|MACD histogram (% of price)|T|pct|1|35|above 0: momentum is building up
rsi|RSI (14)|T|num|0|15|over 70 stretched up, under 30 stretched down
stochk|Stochastic %K (14)|T|num|0|14|place of the price in its 14-day range, 0 to 100
willr|Williams %R (14)|T|num|0|14|over -20 stretched up, under -80 stretched down
cci|CCI (20)|T|num|0|20|over 100 strong, under -100 weak
adx|ADX (14)|T|num|0|28|25 or more: there is a trend, up or down
dmi|+DI less -DI (14)|T|num|1|28|above 0: buyers lead the trend
aroon|Aroon oscillator (25)|T|num|1|26|100: new highs only, -100: new lows only
sar|Parabolic SAR side|T|num|1|10|1: price above the SAR (up), -1: below
bbp|Bollinger %B (20)|T|num|0|20|1: at the upper band, 0: at the lower band
bbw|Bollinger band width|T|pct|0|20|narrow bands often come before a large move
donch|Place in the 20-day range|T|pct|0|20|100%: at the 20-day high
ichi|Price against the Ichimoku cloud|T|num|1|78|1 above, 0 inside, -1 below
atr|ATR (14), % of price|T|pct|-1|15|the usual size of one day
roc20|Rate of change, 20 days|T|pct|1|21|
mom3|Momentum, 3 months|T|pct|1|64|
mom6|Momentum, 6 months|T|pct|1|127|
mom12|Momentum, 12 months less the last one|T|pct|1|253|the classic momentum measure
hi52|Below the 52-week high|T|pct|1|200|
lo52|Above the 52-week low|T|pct|1|200|
mfi|Money flow index (14)|T|num|0|15|an RSI that counts volume
cmf|Chaikin money flow (20)|T|num|1|20|above 0: buying pressure
obv|On-balance volume, 20-day change|T|num|1|21|in days of average volume
rvol|Volume against its 20-day average|T|num|0|20|over 1.5: unusual interest
tscore|Trend score (0 to 100)|T|int|1|253|the score behind KEEP, WATCH and CUT
ret|Return over the period|S|pct|1|2|
cagr|Growth a year|S|pct|1|225|only for periods of about a year or more
excess|Return less the comparison|S|pct|1|2|over the same days
vol|Volatility a year|S|pct|-1|8|
down|Downside deviation a year|S|pct|-1|8|counts only the days below the risk-free rate
ewma|Volatility now (EWMA)|S|pct|-1|20|recent days count more
sharpe|Sharpe ratio|S|num|1|8|return above cash for each unit of risk
sharpelo|Sharpe ratio, low end of its likely range|S|num|1|8|above 0: the result is more than luck
psr|Chance that the true Sharpe is above 0|S|p|1|20|allows for skew and fat tails
sortino|Sortino ratio|S|num|1|8|like Sharpe, but only falls count as risk
calmar|Calmar ratio|S|num|1|225|growth a year / deepest fall
recov|Return / deepest fall|S|num|1|8|Calmar for any period
omega|Omega ratio|S|num|1|8|gains / losses against the risk-free rate
treynor|Treynor ratio|S|pct|1|20|return above cash for each unit of beta
info|Information ratio|S|num|1|20|extra return / tracking error
m2|M2 (return at the comparison's risk)|S|pct|1|20|
martin|Martin ratio|S|num|1|20|return above cash / ulcer index
beta|Beta|S|num|0|20|move for each 1% of the comparison
betaup|Beta on rising days|S|num|1|40|
betadn|Beta on falling days|S|num|-1|40|below the one above: good
alpha|Jensen's alpha a year|S|pct|1|20|return that beta does not explain
corr|Correlation with the comparison|S|num|0|20|
r2|R squared|S|pct|0|20|share of the movement the comparison explains
te|Tracking error a year|S|pct|0|20|
upcap|Upside capture|S|pct|1|20|share of the comparison's rises
dncap|Downside capture|S|pct|-1|20|share of its falls
maxdd|Deepest fall|S|pct|1|8|
avgdd|Average fall below the high|S|pct|1|8|
ulcer|Ulcer index|S|pct|-1|8|depth and length of the falls together
under|Days below the last high|S|pct|-1|8|
var95|Bad day, 1 in 20 (VaR 95%)|S|pct|1|20|
es95|Average of those days (ES 95%)|S|pct|1|40|
cfvar|VaR 95% allowing for fat tails|S|pct|1|60|Cornish-Fisher
var99|Bad day, 1 in 100 (VaR 99%)|S|pct|1|100|
best|Best day|S|pct|1|2|
worst|Worst day|S|pct|1|2|
skew|Skew|S|num|1|30|below 0: bad surprises are bigger
kurt|Excess kurtosis|S|num|-1|30|above 0: more extreme days than normal
jb|Normal days? (Jarque-Bera p)|S|p|0|30|under 5%: not a normal distribution
tail|Tail ratio|S|num|1|40|size of good extremes / bad extremes
win|Days up|S|pct|1|8|
payoff|Average gain / average loss|S|num|1|8|
pf|Profit factor|S|num|1|8|all gains / all losses
gpr|Gain to pain|S|num|1|8|net gain / all losses
losing|Longest losing run|S|days|-1|8|
ac1|Day-to-day memory (autocorrelation)|S|num|0|40|above 0 trends, below 0 snaps back
hurst|Hurst exponent|S|num|0|120|over 0.5 trends, under 0.5 returns to its average
z|Distance from its average (z-score)|S|num|0|20|over 2 or under -2: unusual
kelly|Kelly fraction|S|num|0|60|the most that could ever be justified; use a small part
mcap|Market value|F|money|0|0|
pe|Price / earnings|F|num|-1|0|last 12 months
fpe|Price / expected earnings|F|num|-1|0|next 12 months, analysts
peg|PEG ratio|F|num|-1|0|price / earnings against growth
pb|Price / book value|F|num|-1|0|
ps|Price / sales|F|num|-1|0|
evs|Enterprise value / sales|F|num|-1|0|
evebitda|Enterprise value / EBITDA|F|num|-1|0|
fcfy|Free cash flow yield|F|pct|1|0|
divy|Dividend yield|F|pct|1|0|
payout|Payout ratio|F|pct|0|0|share of earnings paid out
gm|Gross margin|F|pct|1|0|
om|Operating margin|F|pct|1|0|
nm|Net margin|F|pct|1|0|
roe|Return on equity|F|pct|1|0|
roa|Return on assets|F|pct|1|0|
revg|Sales growth, a year|F|pct|1|0|
epsg|Earnings growth, a year|F|pct|1|0|
de|Debt / equity|F|pct|-1|0|
curr|Current ratio|F|num|1|0|short-term assets / short-term debts
target|Analysts' target against the price|F|pct|1|0|average of the analysts
rating|Analysts' rating|F|num|-1|0|1 strong buy, 5 sell
analysts|Number of analysts|F|int|0|0|
short|Shares sold short|F|pct|-1|0|share of those traded
inst|Held by institutions|F|pct|0|0|
volcap|Crypto: traded a day / market value|F|pct|1|0|
issued|Crypto: coins issued of the maximum|F|pct|1|0|low: many coins still to come
fdv|Crypto: value with every coin / value now|F|num|-1|0|1: nothing left to issue
ath|Crypto: below its record price|F|pct|1|0|
liq|Traded a day|C|money|1|20|20-day average, in the share's currency
effn|Holdings that count|C|num|1|0|10 equal holdings = 10
topw|Largest weight|C|pct|-1|0|
paircor|Average correlation between holdings|C|num|-1|60|
divr|Diversification ratio|C|num|1|60|1: no benefit from holding several
turn|Turnover a year|C|pct|-1|60|
honest|Honest test, a year|C|pct|1|0|chosen every quarter without knowing the future
flatter|Flattery (looking back less honest test)|C|pct|-1|0|what choosing winners afterwards adds
since|Days since the last high|C|days|-1|2|
cgold|Correlation with gold|C|num|0|20|
coil|Correlation with Brent|C|num|0|20|
cusd|Correlation with the dollar|C|num|0|20|
crate|Correlation with US 10-year yields|C|num|0|20|
cvix|Correlation with the fear index (VIX)|C|num|0|20|
cbtc|Correlation with Bitcoin|C|num|0|20|
season|This month in past years (average)|C|pct|1|0|from up to five years: a curiosity, not a signal
ploss|Chance of a loss in a year|C|p|-1|120|no past gains assumed
pdd|Chance of a 20% fall in a year|C|p|-1|120|
bear|Result in the 2022 bear market|C|pct|1|0|
tariff|Result in the spring 2025 tariff shock|C|pct|1|0|
earn|Days to the next results|C|days|0|0|expect a jump on the day"
hf_metrics <- utils::read.table(text = hf_mt_txt, sep = "|", header = TRUE, quote = "", comment.char = "", stringsAsFactors = FALSE)
hf_areas <- c(T = "Technical analysis", S = "Statistical analysis", F = "Fundamental analysis", C = "Other analysis"); hf_metrics$area <- ifelse(hf_metrics$area %in% c("TRUE", "T"), "T", ifelse(hf_metrics$area %in% c("FALSE", "F"), "F", hf_metrics$area))
hf_metric_presets <- list(Essentials = c("ret", "excess", "vol", "sharpe", "sharpelo", "sortino", "maxdd", "beta", "sma200", "rsi", "adx", "mom6", "hi52", "mcap", "pe", "fpe", "revg", "nm", "honest", "paircor", "ploss"),
  Performance = c("ret", "cagr", "excess", "sharpe", "sharpelo", "psr", "sortino", "calmar", "recov", "omega", "treynor", "info", "m2", "martin", "alpha", "win", "payoff", "pf", "gpr", "honest"), Risk = c("vol", "down", "ewma", "maxdd", "avgdd", "ulcer", "under", "var95", "es95", "cfvar", "var99", "worst", "skew", "kurt", "tail", "betadn", "dncap", "losing", "ploss", "pdd", "bear", "tariff"),
  Trend = c("sma20", "sma50", "sma200", "cross", "macd", "rsi", "adx", "dmi", "aroon", "sar", "ichi", "mom3", "mom6", "mom12", "hi52", "tscore"), Value = c("mcap", "pe", "fpe", "peg", "pb", "ps", "evebitda", "fcfy", "divy", "gm", "om", "nm", "roe", "revg", "epsg", "de", "target", "volcap", "issued", "fdv", "ath"))
hf_mfmt <- function(x, unit) { f <- function(v) if (!is.finite(v)) "-" else switch(unit, pct = sprintf("%.1f%%", 100 * v), p = sprintf("%.0f%%", 100 * v), int = sprintf("%.0f", v), days = sprintf("%.0f", v), money = if (abs(v) >= 1e12) sprintf("%.2f tn", v / 1e12) else if (abs(v) >= 1e9) sprintf("%.1f bn", v / 1e9) else sprintf("%.1f m", v / 1e6), sprintf("%.2f", v)); vapply(as.numeric(x), f, "") }

# ---- technical: from the daily candles (open, high, low, adjusted close, volume). Own look-backs, so the chosen period does not change them ----
hf_m_tech <- function(d, ohlc = TRUE) { o <- list(); d <- d[is.finite(d$adj), , drop = FALSE]; n <- nrow(d); if (n < 10) return(o); f <- if (ohlc) d$adj / d$close else 1; c <- d$adj; h <- if (ohlc) d$high * f else c; l <- if (ohlc) d$low * f else c; k <- c[n]; v <- d$volume; hv <- ohlc && !is.null(v) && sum(utils::tail(v, 20), na.rm = TRUE) > 0; hl <- ohlc && all(is.finite(utils::tail(h, 100))) && all(is.finite(utils::tail(l, 100)))
  t <- function(x) as.numeric(utils::tail(x, 1)); put <- function(k, need, e) if (n >= need) { z <- tryCatch(e(), error = function(x) NA_real_, warning = function(w) NA_real_); o[[k]] <<- if (length(z) == 1 && is.finite(z)) as.numeric(z) else NA_real_ }; m <- function(q) mean(utils::tail(c, q)); H <- cbind(h, l, c)
  put("sma20", 20, function() k / m(20) - 1); put("sma50", 50, function() k / m(50) - 1); put("sma200", 200, function() k / m(200) - 1); put("cross", 200, function() m(50) / m(200) - 1); put("macd", 35, function() { z <- TTR::MACD(c, 12, 26, 9, percent = FALSE); t(z[, 1] - z[, 2]) / k }); put("rsi", 15, function() t(TTR::RSI(c, 14)))
  rng <- function(q) { a <- max(utils::tail(h, q)); b <- min(utils::tail(l, q)); if (a > b) (k - b) / (a - b) else NA_real_ }; put("donch", 20, function() rng(20)); put("bbp", 20, function() t(TTR::BBands(c, 20)[, "pctB"])); put("bbw", 20, function() { z <- TTR::BBands(c, 20); t((z[, "up"] - z[, "dn"]) / z[, "mavg"]) }); put("roc20", 21, function() k / c[n - 20] - 1)
  put("mom3", 64, function() k / c[n - 63] - 1); put("mom6", 127, function() k / c[n - 126] - 1); put("mom12", 253, function() c[n - 21] / c[n - 252] - 1); put("hi52", 200, function() k / max(utils::tail(c, 252)) - 1); put("lo52", 200, function() k / min(utils::tail(c, 252)) - 1); put("aroon", 26, function() t(TTR::aroon(if (hl) cbind(h, l) else c, 25)[, "oscillator"]))
  if (hl) { put("stochk", 14, function() 100 * rng(14)); put("willr", 14, function() 100 * (rng(14) - 1)); put("cci", 20, function() t(TTR::CCI(H, 20))); put("adx", 28, function() t(TTR::ADX(H, 14)[, "ADX"])); put("dmi", 28, function() { z <- TTR::ADX(H, 14); t(z[, "DIp"] - z[, "DIn"]) }); put("sar", 10, function() if (k > t(TTR::SAR(cbind(h, l)))) 1 else -1); put("atr", 15, function() t(TTR::ATR(H, 14)[, "atr"]) / k)
    put("ichi", 78, function() { i <- n - 26; w <- function(q) (max(h[(i - q + 1):i]) + min(l[(i - q + 1):i])) / 2; a <- (w(9) + w(26)) / 2; b <- w(52); if (k > max(a, b)) 1 else if (k < min(a, b)) -1 else 0 }) }
  if (hv && hl) { put("mfi", 15, function() t(TTR::MFI(H, v, 14))); put("cmf", 20, function() t(TTR::CMF(H, v, 20))); put("rvol", 20, function() v[n] / mean(utils::tail(v, 20), na.rm = TRUE)); put("obv", 21, function() { z <- TTR::OBV(c, v); (z[n] - z[n - 20]) / mean(utils::tail(v, 20), na.rm = TRUE) }); put("liq", 20, function() mean(utils::tail(v * d$close, 20), na.rm = TRUE)) }
  put("tscore", 253, function() { s50 <- m(50); s200 <- m(200); 25 * (k > s200) + 15 * (s50 > s200) + 15 * (k > s50) + 20 * (c[n - 21] > c[n - 252]) + 10 * (k > c[n - 63]) + 10 * (o$macd > 0) + 5 * (k / max(utils::tail(c, 252)) > .9) }); o }

# ---- statistical: on the chosen period; b = the comparison on the same days -----------------------------------------------------------------
hf_m_stat <- function(v, dates, b = NULL, rf = 0.04, self = FALSE) { s <- hf_stats(v, dates, b, rf); if (is.null(s)) return(list()); r <- v[-1] / v[-length(v)] - 1; n <- length(r); rd <- (1 + rf)^(1 / 252) - 1; ex <- r - rd; sd_ <- stats::sd(r); dd <- hf_dd(v); a <- mean(ex) * 252; sr <- mean(ex) / sd_; up <- r[r > 0]; dn <- r[r < 0]; ul <- sqrt(mean(dd^2)); need <- function(k, x) if (n >= k) x else NA_real_
  m <- mean(r); s0 <- sqrt(mean((r - m)^2)); sk <- mean((r - m)^3) / s0^3; ku <- mean((r - m)^4) / s0^4; z <- -1.644854; zc <- z + (z^2 - 1) * sk / 6 + (z^3 - 3 * z) * (ku - 3) / 24 - (2 * z^3 - 5 * z) * sk^2 / 36
  o <- list(ret = s$total, cagr = s$cagr, vol = s$vol, down = sqrt(mean(pmin(ex, 0)^2)) * sqrt(252), ewma = need(20, { w <- .94^((n - 1):0); sqrt(sum(w * r^2) / sum(w)) * sqrt(252) }), sharpe = s$sharpe, sharpelo = s$sharpe - 1.96 * s$sharpe_se, psr = need(20, stats::pnorm(sr * sqrt(n - 1) / sqrt(max(1e-9, 1 - sk * sr + (ku - 1) / 4 * sr^2)))), sortino = s$sortino, calmar = s$calmar, recov = if (s$max_dd < 0) s$total / -s$max_dd else NA_real_, omega = s$omega, martin = if (ul > 0) need(20, a / ul) else NA_real_,
    maxdd = s$max_dd, avgdd = mean(dd), ulcer = ul, under = mean(dd < 0), var95 = need(20, s$var95), es95 = need(40, s$es95), cfvar = need(60, m + zc * s0), var99 = s$var99, best = max(r), worst = min(r), skew = need(30, sk), kurt = need(30, ku - 3), jb = need(30, stats::pchisq(n / 6 * (sk^2 + (ku - 3)^2 / 4), 2, lower.tail = FALSE)), tail = need(40, abs(unname(stats::quantile(r, .95) / stats::quantile(r, .05)))),
    win = mean(r > 0), payoff = if (length(up) && length(dn)) mean(up) / -mean(dn) else NA_real_, pf = if (length(dn)) sum(up) / -sum(dn) else NA_real_, gpr = if (length(dn)) sum(r) / -sum(dn) else NA_real_, losing = { q <- rle(r < 0); if (any(q$values)) max(q$lengths[q$values]) else 0 }, ac1 = need(40, stats::cor(r[-1], r[-n])), hurst = need(120, { x <- log(v); lg <- 2:20; y <- vapply(lg, function(q) stats::sd(diff(x, q)), 0); unname(stats::coef(stats::lm(log(y) ~ log(lg)))[2]) }), z = need(20, (v[length(v)] - mean(v)) / stats::sd(v)), kelly = need(60, mean(ex) / sd_^2), since = as.numeric(dates[length(v)] - dates[which.max(v)]))
  if (!is.null(b) && !self) { rb <- b[-1] / b[-length(b)] - 1; bt <- function(i) if (sum(i) >= 15 && stats::var(rb[i]) > 0) stats::cov(r[i], rb[i]) / stats::var(rb[i]) else NA_real_; vb <- stats::sd(rb) * sqrt(252); cash <- !is.finite(vb) || vb < 1e-6; o$excess <- s$total - (b[length(b)] / b[1] - 1)
    if (!cash) o <- c(o, list(beta = need(20, s$beta), alpha = need(20, s$alpha), corr = need(20, s$corr), r2 = need(20, s$corr^2), te = need(20, s$te), info = need(20, s$ir), upcap = need(20, s$up), dncap = need(20, s$down), treynor = need(20, if (abs(s$beta) > .05) a / s$beta else NA_real_), m2 = need(20, s$sharpe * vb + rf), betaup = need(40, bt(rb > 0)), betadn = need(40, bt(rb < 0)))) }
  if (isTRUE(s$vol < .005)) for (k in intersect(names(o), c("sharpe", "sharpelo", "psr", "sortino", "calmar", "recov", "omega", "martin", "treynor", "info", "m2", "beta", "betaup", "betadn", "alpha", "corr", "r2", "upcap", "dncap", "kelly", "hurst", "skew", "kurt", "jb", "tail", "payoff", "pf", "gpr", "ac1", "z"))) o[[k]] <- NA_real_   # cash: a ratio to almost no risk means nothing
  o }

# ---- fundamental: Yahoo (company accounts, analysts) and CoinGecko (coins) ----------------------------------------------------------------------
hf_fund_parse <- function(txt, now = Sys.time()) { q <- jsonlite::fromJSON(txt, simplifyVector = FALSE)$quoteSummary$result; if (!length(q)) stop("no accounts"); q <- q[[1]]; g <- function(m, k) { x <- q[[m]][[k]]; if (is.list(x)) x <- x$raw; if (is.null(x) || !length(x)) NA_real_ else suppressWarnings(as.numeric(x[[1]])) }; first <- function(...) { v <- c(...); v <- v[is.finite(v)]; if (length(v)) v[1] else NA_real_ }
  cap <- first(g("price", "marketCap"), g("summaryDetail", "marketCap"), g("summaryDetail", "totalAssets")); px <- first(g("financialData", "currentPrice"), g("price", "regularMarketPrice")); fc <- g("financialData", "freeCashflow"); e <- tryCatch({ x <- q$calendarEvents$earnings$earningsDate; x <- vapply(x, function(z) as.numeric(if (is.list(z)) z$raw else z), 0); x <- x[x > as.numeric(now)]; if (length(x)) (min(x) - as.numeric(now)) / 86400 else NA_real_ }, error = function(e) NA_real_)
  pc <- function(x, a) if (is.finite(x)) x / a else NA_real_
  list(mcap = cap, pe = g("summaryDetail", "trailingPE"), fpe = first(g("summaryDetail", "forwardPE"), g("defaultKeyStatistics", "forwardPE")), peg = first(g("defaultKeyStatistics", "pegRatio"), g("defaultKeyStatistics", "trailingPegRatio")), pb = g("defaultKeyStatistics", "priceToBook"), ps = g("summaryDetail", "priceToSalesTrailing12Months"), evs = g("defaultKeyStatistics", "enterpriseToRevenue"), evebitda = g("defaultKeyStatistics", "enterpriseToEbitda"), fcfy = if (isTRUE(cap > 0)) fc / cap else NA_real_, divy = first(g("summaryDetail", "dividendYield"), g("summaryDetail", "yield")), payout = g("summaryDetail", "payoutRatio"),
    gm = g("financialData", "grossMargins"), om = g("financialData", "operatingMargins"), nm = g("financialData", "profitMargins"), roe = g("financialData", "returnOnEquity"), roa = g("financialData", "returnOnAssets"), revg = g("financialData", "revenueGrowth"), epsg = g("financialData", "earningsGrowth"), de = pc(g("financialData", "debtToEquity"), 100), curr = g("financialData", "currentRatio"), target = if (isTRUE(px > 0)) g("financialData", "targetMeanPrice") / px - 1 else NA_real_, rating = g("financialData", "recommendationMean"), analysts = g("financialData", "numberOfAnalystOpinions"), short = g("defaultKeyStatistics", "shortPercentOfFloat"), inst = g("defaultKeyStatistics", "heldPercentInstitutions"), earn = e) }
# second way in, when Yahoo refuses the first: its yearly and 12-month accounts series
hf_ts_types <- c("trailingMarketCap", "trailingPeRatio", "trailingForwardPeRatio", "trailingPbRatio", "trailingPsRatio", "trailingPegRatio", "trailingEnterprisesValueEBITDARatio", "trailingEnterprisesValueRevenueRatio", "trailingTotalRevenue", "trailingGrossProfit", "trailingOperatingIncome", "trailingNetIncome", "trailingFreeCashFlow", "annualTotalRevenue", "annualNetIncome", "annualStockholdersEquity", "annualTotalAssets", "annualTotalDebt", "annualCurrentAssets", "annualCurrentLiabilities")
hf_ts_parse <- function(txt) { q <- jsonlite::fromJSON(txt, simplifyVector = FALSE)$timeseries$result; if (!length(q)) stop("no accounts"); S <- list(); for (x in q) { k <- x$meta$type[[1]]; v <- vapply(Filter(Negate(is.null), x[[k]]), function(z) as.numeric(z$reportedValue$raw %||% NA), 0); if (length(v)) S[[k]] <- v }; if (!length(S)) stop("no accounts"); L <- function(k, back = 0) { v <- S[[k]]; if (length(v) > back) v[length(v) - back] else NA_real_ }; rv <- L("trailingTotalRevenue"); if (!is.finite(rv)) rv <- L("annualTotalRevenue"); ni <- L("trailingNetIncome"); if (!is.finite(ni)) ni <- L("annualNetIncome")
  list(mcap = L("trailingMarketCap"), pe = L("trailingPeRatio"), fpe = L("trailingForwardPeRatio"), peg = L("trailingPegRatio"), pb = L("trailingPbRatio"), ps = L("trailingPsRatio"), evs = L("trailingEnterprisesValueRevenueRatio"), evebitda = L("trailingEnterprisesValueEBITDARatio"), fcfy = L("trailingFreeCashFlow") / L("trailingMarketCap"), gm = L("trailingGrossProfit") / rv, om = L("trailingOperatingIncome") / rv, nm = ni / rv, roe = ni / L("annualStockholdersEquity"), roa = ni / L("annualTotalAssets"), revg = L("annualTotalRevenue") / L("annualTotalRevenue", 1) - 1, epsg = { a <- L("annualNetIncome", 1); if (isTRUE(a > 0)) L("annualNetIncome") / a - 1 else NA_real_ }, de = L("annualTotalDebt") / L("annualStockholdersEquity"), curr = L("annualCurrentAssets") / L("annualCurrentLiabilities")) }
hf_fetch_fund <- function(symbols, progress = NULL) { out <- list(); err <- NULL; ua <- "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"; h <- curl::new_handle(); get <- function(u) { curl::handle_setopt(h, timeout = 12, followlocation = TRUE, cookiefile = ""); curl::handle_setheaders(h, `User-Agent` = ua, Accept = "*/*"); curl::curl_fetch_memory(u, h) }; bad <- 0L
  crumb <- tryCatch({ try(get("https://fc.yahoo.com"), silent = TRUE); r <- get("https://query1.finance.yahoo.com/v1/test/getcrumb"); x <- rawToChar(r$content); if (r$status_code != 200 || !nzchar(x) || nchar(x) > 40 || grepl("[<{ ]", x)) stop("Yahoo refused the session (HTTP ", r$status_code, ")"); x }, error = function(e) { err <<- conditionMessage(e); NULL })
  for (i in seq_along(symbols)) { s <- symbols[i]; if (!is.null(progress)) progress(i / length(symbols), s); x <- NULL; e2 <- NULL; u <- utils::URLencode(s, reserved = TRUE)
    if (!is.null(crumb)) x <- tryCatch({ r <- get(sprintf("https://query1.finance.yahoo.com/v10/finance/quoteSummary/%s?modules=price,summaryDetail,defaultKeyStatistics,financialData,calendarEvents&crumb=%s", u, utils::URLencode(crumb, reserved = TRUE))); if (r$status_code != 200) stop("HTTP ", r$status_code); hf_fund_parse(rawToChar(r$content)) }, error = function(e) { e2 <<- conditionMessage(e); NULL })
    if (is.null(x)) x <- tryCatch({ now <- as.integer(Sys.time()); r <- get(sprintf("https://query2.finance.yahoo.com/ws/fundamentals-timeseries/v1/finance/timeseries/%s?symbol=%s&type=%s&period1=%d&period2=%d", u, u, paste(hf_ts_types, collapse = ","), now - 5L * 365L * 86400L, now)); if (r$status_code != 200) stop("HTTP ", r$status_code); hf_ts_parse(rawToChar(r$content)) }, error = function(e) { e2 <<- conditionMessage(e); NULL })
    if (is.null(x)) { bad <- bad + 1L; err <- e2; if (bad >= 4 && !length(out)) break } else out[[s]] <- x }
  list(data = out, error = err) }
hf_coin_sym <- function(t) toupper(sub("[0-9]*-USD$", "", t))
hf_coins_parse <- function(txt) { q <- jsonlite::fromJSON(txt, simplifyVector = FALSE); if (!length(q) || is.null(q[[1]]$symbol)) stop("no coins"); g <- function(k) vapply(q, function(x) if (is.null(x[[k]])) NA_real_ else as.numeric(x[[k]]), 0); d <- data.frame(sym = toupper(vapply(q, function(x) x$symbol, "")), name = vapply(q, function(x) x$name, ""), mcap = g("market_cap"), vol = g("total_volume"), circ = g("circulating_supply"), max = g("max_supply"), fdv = g("fully_diluted_valuation"), ath = g("ath_change_percentage") / 100, stringsAsFactors = FALSE); d <- d[order(-d$mcap), , drop = FALSE]; d[!duplicated(d$sym), , drop = FALSE] }
hf_fetch_coins <- function() { r <- curl::curl_fetch_memory("https://api.coingecko.com/api/v3/coins/markets?vs_currency=usd&order=market_cap_desc&per_page=150&page=1", curl::new_handle(timeout = 15, useragent = "Mozilla/5.0")); if (r$status_code != 200) stop("CoinGecko HTTP ", r$status_code); hf_coins_parse(rawToChar(r$content)) }
hf_coin_order <- function(coins, tickers) { if (is.null(coins)) return(NULL); i <- match(hf_coin_sym(tickers), coins$sym); tickers[!is.na(i)][order(i[!is.na(i)])] }
hf_coin_fund <- function(coins, ticker) { if (is.null(coins)) return(NULL); i <- match(hf_coin_sym(ticker), coins$sym); if (is.na(i)) return(NULL); x <- coins[i, ]; list(mcap = x$mcap, volcap = x$vol / x$mcap, issued = if (isTRUE(x$max > 0)) x$circ / x$max else NA_real_, fdv = x$fdv / x$mcap, ath = x$ath) }
# a portfolio's figure: price ratios through the weighted average of their inverse (as an index does it), the rest weighted by money. Holdings
# without the figure are left out; cover = share of the money that has it
hf_fund_mix <- function(F, w) { keys <- unique(unlist(lapply(F, names))); o <- list(); cv <- numeric(0); for (k in setdiff(keys, "earn")) { v <- vapply(names(w), function(t) as.numeric(F[[t]][[k]] %||% NA), 0); inv <- k %in% c("pe", "fpe", "peg", "pb", "ps", "evs", "evebitda"); ok <- is.finite(v) & (!inv | v > 0); cv[k] <- sum(w[ok]) / sum(w); o[[k]] <- if (!any(ok)) NA_real_ else if (inv) sum(w[ok]) / sum(w[ok] / v[ok]) else sum(w[ok] * v[ok]) / sum(w[ok]) }; e <- vapply(names(w), function(t) as.numeric(F[[t]]$earn %||% NA), 0); if (any(is.finite(e))) o$earn <- min(e, na.rm = TRUE); structure(o, cover = cv) }

# ---- everything for one item ----------------------------------------------------------------------------------------------------------------------------
# item: name, v + dates (value on the chosen period), lv + ldates (long history), ohlc (own candles) or parts (candles of the holdings) + w,
# fund, wf_cagr, look_cagr, turnover. drivers = matrix of driver prices on ldates' calendar.
hf_item_metrics <- function(it, b, rf = 0.04, drivers = NULL, self = FALSE) { o <- hf_m_stat(it$v, it$dates, b, rf, self); own <- !is.null(it$ohlc); te <- if (own) hf_m_tech(it$ohlc) else hf_m_tech(data.frame(adj = it$lv, close = it$lv), FALSE)
  if (!own && length(it$parts)) { P <- lapply(it$parts, hf_m_tech); w <- it$w[names(P)]; for (k in setdiff(unique(unlist(lapply(P, names))), names(te))) { v <- vapply(P, function(x) as.numeric(x[[k]] %||% NA), 0); ok <- is.finite(v); if (any(ok)) te[[k]] <- if (k == "liq") sum(v[ok]) else sum(w[ok] * v[ok]) / sum(w[ok]) } }
  o <- c(o, te, it$fund); lr <- it$lv[-1] / it$lv[-length(it$lv)] - 1
  if (!is.null(it$w) && length(it$w) > 1) { w <- it$w / sum(it$w); o$effn <- 1 / sum(w^2); o$topw <- max(w); R <- it$rets; if (!is.null(R) && nrow(R) >= 60) { C <- stats::cor(R); o$paircor <- mean(C[upper.tri(C)]); s <- apply(R, 2, stats::sd); o$divr <- sum(w * s) / sqrt(as.numeric(t(w) %*% stats::cov(R) %*% w)) }; o$turn <- it$turnover; o$honest <- it$wf_cagr; o$flatter <- (it$look_cagr %||% NA) - (it$wf_cagr %||% NA) }
  if (!is.null(drivers)) { i <- match(it$dates, drivers$date); D <- drivers$px[i, , drop = FALSE]; r <- it$v[-1] / it$v[-length(it$v)] - 1; for (k in names(hf_drivers)) { s <- hf_drivers[[k]]; key <- c(Gold = "cgold", Brent = "coil", Dollar = "cusd", Rates = "crate", `Fear index` = "cvix", Bitcoin = "cbtc")[[k]]; if (s %in% colnames(D) && length(r) >= 20) { x <- D[-1, s] / D[-nrow(D), s] - 1; ok <- is.finite(x) & is.finite(r); if (sum(ok) >= 20 && stats::sd(x[ok]) > 0 && stats::sd(r[ok]) > 0) o[[key]] <- stats::cor(x[ok], r[ok]) } } }
  if (!is.null(it$season)) o$season <- it$season; if (length(lr) >= 120 && stats::sd(lr) > 1e-6) { mc <- hf_monte(utils::tail(lr, 504), paths = 400, rf = rf); o$ploss <- mc$p_loss; o$pdd <- mc$p_dd20 }; o$bear <- it$bear; o$tariff <- it$tariff
  o <- o[vapply(o, function(x) length(x) == 1, TRUE)]; vapply(hf_metrics$key, function(k) { x <- o[[k]]; if (is.null(x) || !is.finite(x)) NA_real_ else as.numeric(x) }, 0) }
hf_season <- function(v, dates, month = as.integer(format(max(dates), "%m"))) { m <- hf_months(v, dates); m <- m[-c(1, nrow(m)), , drop = FALSE]; x <- m$ret[as.integer(substr(m$month, 6, 7)) == month]; if (length(x) >= 2) mean(x) else NA_real_ }
hf_case <- function(P, w, n) { e <- hf_events[n, ]; if (P$date[1] > e$from + 5) return(NA_real_); i0 <- hf_at(P$date, e$from); i1 <- hf_at(P$date, e$to); r <- P$px[i1, names(w)] / P$px[i0, names(w)] - 1; ok <- is.finite(r); if (sum(w[ok]) < .5 * sum(w)) NA_real_ else sum(w[ok] * r[ok]) / sum(w[ok]) }
# matrix metric x item for the portfolios and comparators (view "all") or for the shares of one portfolio
hf_item <- function(P, data, t, name, rf, from, fund = NULL) { N <- length(P$date); l0 <- P$date[max(1, hf_at(P$date, hf_ago(max(P$date), "24m")), na.rm = TRUE)]; w <- hf_series(P, t, rf, from); l <- hf_series(P, t, rf, l0) %||% hf_series(P, t, rf, P$date[max(1, N - 260)]) %||% w; if (is.null(w) || is.null(l)) return(NULL); syn <- t %in% c("CASH", "MIX"); list(name = name, v = w$nav, dates = w$date, lv = l$nav, ldates = l$date, ohlc = if (syn) NULL else data[[t]], fund = if (syn) NULL else fund, season = if (syn) NULL else { x <- P$px[, t]; k <- is.finite(x); hf_season(unname(x[k]), P$date[k]) }, bear = if (syn) NA else hf_case(P, stats::setNames(1, t), 1), tariff = if (syn) NA else hf_case(P, stats::setNames(1, t), 4)) }
hf_metric_items <- function(H, data, funds = list(), coins = NULL, view = "all", compare = character(0)) { P <- H$P; from <- H$from; fof <- function(t) funds[[t]] %||% hf_coin_fund(coins, t); one <- function(t, name) hf_item(P, data, t, name, H$opt$rf, from, fof(t))
  if (view != "all") { x <- H$port[[view]]; if (is.null(x)) return(list()); return(Filter(Negate(is.null), stats::setNames(lapply(x$top, function(t) one(t, t)), x$top))) }
  a <- lapply(H$port, function(x) { if (x$name == "Nasdaq") { z <- one(H$index, "Nasdaq"); if (!is.null(z)) z$fund <- fof("QQQ"); return(z) }; dr <- attr(x$nav, "drift"); cv <- P$px[, x$top, drop = FALSE]; k <- which(stats::complete.cases(cv)); hv <- as.numeric((sweep(cv[k, , drop = FALSE], 2, cv[k[1], ], "/")) %*% x$w); list(name = x$name, v = x$nav$nav, dates = x$nav$date, lv = x$lnav$nav, ldates = x$lnav$date, parts = data[x$top], w = x$w, rets = utils::tail(x$rets, 252), fund = hf_fund_mix(stats::setNames(lapply(x$top, fof), x$top), x$w), turnover = attr(x$lnav, "turnover"), wf_cagr = if (is.null(x$wf)) NA_real_ else { q <- nrow(x$wf); (x$wf$nav[q])^(365.25 / as.numeric(x$wf$date[q] - x$wf$date[1])) - 1 }, look_cagr = x$lstats$cagr, season = hf_season(hv, P$date[k]), bear = hf_case(P, x$w, 1), tariff = hf_case(P, x$w, 4)) })
  Filter(Negate(is.null), c(a, stats::setNames(lapply(compare, function(k) one(k, names(hf_compare)[match(k, hf_compare)] %||% k)), names(hf_compare)[match(compare, hf_compare)]))) }
hf_metric_matrix <- function(items, bench, rf = 0.04, drivers = NULL, bench_name = "") { if (!length(items)) return(NULL); m <- vapply(items, function(it) { b <- if (is.null(bench)) NULL else { z <- bench$nav[match(it$dates, bench$date)]; if (anyNA(z)) NULL else z }; hf_item_metrics(it, b, rf, drivers, identical(it$name, bench_name)) }, numeric(nrow(hf_metrics))); if (!is.matrix(m)) m <- matrix(m, ncol = length(items)); dimnames(m) <- list(hf_metrics$key, vapply(items, `[[`, "", "name")); m }
if (exists("cc_tables")) cc_tables$hf_metrics <- list(table = "cc_hf_metrics", key = "row_id", cols = c(row_id = "STRING", saved_at = "TIMESTAMP", run_id = "STRING", source = "STRING", view = "STRING", item = "STRING", period = "STRING", from_date = "DATE", to_date = "DATE", against = "STRING", metrics_json = "STRING"))
