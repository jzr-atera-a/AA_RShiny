# R/utils_model_lab.R
# ==============================================================================
# The prediction claims, actually tested.
#
# The rest of the app asserts three things in prose:
#   (a) 80 women cannot support a prediction model;
#   (b) letting a measurement from at or after the prediction time into the
#       predictor set inflates discrimination and will not replicate;
#   (c) recovering symptom trajectory classes needs far more people than
#       describing them does.
# This file demonstrates all three on the simulated cohort, so the claims are
# shown rather than asserted.
#
# EVERYTHING HERE RUNS ON SIMULATED DATA. Any AUC printed by this file is a
# property of the simulation, not of Matresa users. What transfers is the SHAPE:
# the gap between apparent and corrected performance at small n, and the size of
# the inflation when leakage is allowed. Those behave the same way on real data.
#
# No modelling package is used: glm(), kmeans() and the base distributions are
# enough, and adding a dependency to a feasibility prototype is a cost with no
# return.
# ==============================================================================

# -- Discrimination -----------------------------------------------------------
# AUC by the Mann-Whitney identity: the probability that a randomly chosen case
# scores above a randomly chosen non-case. Ties count a half.
auc_score <- function(pred, outcome) {
  ok <- !is.na(pred) & !is.na(outcome)
  pred <- pred[ok]; outcome <- as.integer(outcome[ok])
  n1 <- sum(outcome == 1); n0 <- sum(outcome == 0)
  if (n1 == 0 || n0 == 0) return(NA_real_)
  r <- rank(pred)
  (sum(r[outcome == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}

roc_points <- function(pred, outcome) {
  ok <- !is.na(pred) & !is.na(outcome)
  pred <- pred[ok]; outcome <- as.integer(outcome[ok])
  if (length(unique(outcome)) < 2) {
    return(data.frame(fpr = c(0, 1), tpr = c(0, 1)))
  }
  thr <- sort(unique(pred), decreasing = TRUE)
  thr <- c(Inf, thr)
  tpr <- vapply(thr, function(t) sum(pred >= t & outcome == 1) / sum(outcome == 1), numeric(1))
  fpr <- vapply(thr, function(t) sum(pred >= t & outcome == 0) / sum(outcome == 0), numeric(1))
  data.frame(fpr = c(fpr, 1), tpr = c(tpr, 1))
}

# Calibration in groups. With few events the last group can be empty, so groups
# are formed on quantiles of the prediction and empty ones dropped rather than
# silently merged.
calibration_table <- function(pred, outcome, groups = 5) {
  ok <- !is.na(pred) & !is.na(outcome)
  pred <- pred[ok]; outcome <- as.integer(outcome[ok])
  if (length(pred) < groups * 2) groups <- max(2, floor(length(pred) / 2))
  brk <- unique(stats::quantile(pred, probs = seq(0, 1, length.out = groups + 1), na.rm = TRUE))
  if (length(brk) < 3) return(NULL)
  g <- cut(pred, breaks = brk, include.lowest = TRUE)
  out <- do.call(rbind, lapply(levels(g), function(lv) {
    idx <- which(g == lv)
    if (!length(idx)) return(NULL)
    data.frame(group = lv, n = length(idx),
               predicted = mean(pred[idx]), observed = mean(outcome[idx]),
               stringsAsFactors = FALSE)
  }))
  out
}

# -- Build the analysis table -------------------------------------------------
# One row per woman who reached the outcome window. Outcome: PHQ-9 at or above
# the screening cut-off in the 6-8 week window. Predictors: baseline fields plus
# the most recent scores recorded strictly BEFORE the prediction time.
#
# `allow_leakage` deliberately breaks that rule, to show what it costs.
build_analysis_table <- function(cohort, prediction_week = -12, allow_leakage = FALSE) {
  v <- cohort$visits
  w <- cohort$women

  outcome_rows <- v[v$completed &
                      v$week_rel >= OUTCOME_WINDOW_WEEKS[1] &
                      v$week_rel <= OUTCOME_WINDOW_WEEKS[2], , drop = FALSE]
  if (nrow(outcome_rows) == 0) return(NULL)
  outcome_rows <- outcome_rows[!duplicated(outcome_rows$woman_id), , drop = FALSE]

  pred_src <- if (allow_leakage) {
    v[v$completed & v$week_rel < OUTCOME_WINDOW_WEEKS[1], , drop = FALSE]
  } else {
    v[v$completed & v$week_rel < prediction_week, , drop = FALSE]
  }
  if (nrow(pred_src) == 0) return(NULL)

  # Most recent qualifying measurement per woman.
  pred_src <- pred_src[order(pred_src$woman_id, -pred_src$week_rel), , drop = FALSE]
  last_pred <- pred_src[!duplicated(pred_src$woman_id), , drop = FALSE]

  df <- merge(
    outcome_rows[, c("woman_id", "phq9_total")],
    last_pred[, c("woman_id", "phq9_total", "gad7_total", "week_rel")],
    by = "woman_id", suffixes = c("_outcome", "_pred"))
  df <- merge(df, w[, c("woman_id", "prior_mh", "life_stress", "social_support",
                        "childcare_stress", "parity", "unplanned", "complications",
                        "previous_loss", "traj_class", "risk_index")],
              by = "woman_id")

  df$outcome <- as.integer(df$phq9_total_outcome >= PHQ9_CUTOFF)
  df$leaked <- allow_leakage
  df
}

MODEL_PREDICTORS <- c("phq9_total_pred", "gad7_total_pred", "prior_mh",
                      "life_stress", "social_support", "childcare_stress",
                      "unplanned", "complications", "previous_loss")

# -- Fit, with honest internal validation -------------------------------------
# Apparent performance is what the model scores on the data it was fitted to.
# It is always optimistic, and at small n it is wildly so. The optimism is
# estimated by Harrell's bootstrap: refit on each resample, score that fit on
# the resample and on the original, and average the difference.
fit_risk_model <- function(df, predictors = MODEL_PREDICTORS, n_boot = 150, seed = 11) {
  if (is.null(df) || nrow(df) < 10) return(NULL)
  if (length(unique(df$outcome)) < 2) return(NULL)
  preds <- intersect(predictors, names(df))
  preds <- preds[vapply(preds, function(p) length(unique(df[[p]])) > 1, logical(1))]
  if (!length(preds)) return(NULL)

  f <- stats::as.formula(paste("outcome ~", paste(preds, collapse = " + ")))
  fit <- suppressWarnings(stats::glm(f, data = df, family = stats::binomial()))
  p_app <- stats::predict(fit, type = "response")
  auc_app <- auc_score(p_app, df$outcome)

  set.seed(seed)
  optimism <- numeric(0)
  for (b in seq_len(n_boot)) {
    idx <- sample(nrow(df), nrow(df), replace = TRUE)
    bd <- df[idx, , drop = FALSE]
    if (length(unique(bd$outcome)) < 2) next
    bfit <- try(suppressWarnings(stats::glm(f, data = bd, family = stats::binomial())),
                silent = TRUE)
    if (inherits(bfit, "try-error")) next
    a_boot <- auc_score(stats::predict(bfit, type = "response"), bd$outcome)
    a_orig <- auc_score(stats::predict(bfit, newdata = df, type = "response"), df$outcome)
    if (!is.na(a_boot) && !is.na(a_orig)) optimism <- c(optimism, a_boot - a_orig)
  }
  opt <- if (length(optimism)) mean(optimism) else NA_real_

  list(
    fit = fit, predictors = preds, n = nrow(df), events = sum(df$outcome),
    epv = if (length(preds)) sum(df$outcome) / length(preds) else NA_real_,
    pred = p_app,
    auc_apparent = auc_app,
    optimism = opt,
    auc_corrected = if (is.na(opt)) NA_real_ else auc_app - opt,
    n_boot_used = length(optimism),
    roc = roc_points(p_app, df$outcome),
    calibration = calibration_table(p_app, df$outcome),
    outcome = df$outcome
  )
}

# -- Sample-size sweep --------------------------------------------------------
# The central claim of the whole app, made testable: refit at increasing cohort
# sizes and watch the gap between apparent and corrected performance close.
sample_size_sweep <- function(sizes = c(80, 150, 300, 600, 1000),
                              retention = 0.55, prediction_week = -12,
                              seed = 2026, n_boot = 80) {
  out <- lapply(sizes, function(n) {
    co <- simulate_cohort(n = n, seed = seed + n, retention_to_outcome = retention)
    df <- build_analysis_table(co, prediction_week)
    m <- fit_risk_model(df, n_boot = n_boot)
    if (is.null(m)) {
      return(data.frame(n_recruited = n, n_analysed = if (is.null(df)) 0 else nrow(df),
                        events = NA_integer_, epv = NA_real_, auc_apparent = NA_real_,
                        auc_corrected = NA_real_, optimism = NA_real_,
                        stringsAsFactors = FALSE))
    }
    data.frame(n_recruited = n, n_analysed = m$n, events = m$events, epv = m$epv,
               auc_apparent = m$auc_apparent, auc_corrected = m$auc_corrected,
               optimism = m$optimism, stringsAsFactors = FALSE)
  })
  res <- do.call(rbind, out)
  res$meets_validation_floor <- !is.na(res$events) & res$events >= 100
  res
}

# -- Leakage demonstration ----------------------------------------------------
# Same cohort, same model, one rule changed.
leakage_demo <- function(cohort, prediction_week = -12, n_boot = 120) {
  clean <- fit_risk_model(build_analysis_table(cohort, prediction_week, FALSE), n_boot = n_boot)
  leaky <- fit_risk_model(build_analysis_table(cohort, prediction_week, TRUE), n_boot = n_boot)
  if (is.null(clean) || is.null(leaky)) return(NULL)
  list(
    clean = clean, leaky = leaky,
    inflation = leaky$auc_apparent - clean$auc_apparent,
    inflation_corrected = leaky$auc_corrected - clean$auc_corrected
  )
}

# -- Trajectory class recovery ------------------------------------------------
# Can the four latent classes be recovered from the score series alone? The
# adjusted Rand index compares the recovered grouping with the true one, and is
# 0 for chance agreement and 1 for a perfect match.
adjusted_rand_index <- function(a, b) {
  tab <- table(a, b)
  n <- sum(tab)
  if (n < 2) return(NA_real_)
  cm2 <- function(x) sum(choose(x, 2))
  sum_ij <- cm2(as.vector(tab))
  sum_i <- cm2(rowSums(tab)); sum_j <- cm2(colSums(tab))
  expected <- sum_i * sum_j / choose(n, 2)
  maxi <- (sum_i + sum_j) / 2
  if (maxi == expected) return(NA_real_)
  (sum_ij - expected) / (maxi - expected)
}

# Build a woman-by-timepoint matrix of PHQ-9, carrying the last value forward
# and dropping anyone with too few measurements to describe a shape.
trajectory_matrix <- function(cohort, min_points = 3) {
  v <- cohort$visits[cohort$visits$completed, , drop = FALSE]
  if (nrow(v) == 0) return(NULL)
  wks <- sort(unique(MEASUREMENT_SCHEDULE$week_rel))
  ids <- unique(v$woman_id)
  m <- matrix(NA_real_, nrow = length(ids), ncol = length(wks),
              dimnames = list(ids, as.character(wks)))
  for (i in seq_along(ids)) {
    s <- v[v$woman_id == ids[i], , drop = FALSE]
    m[i, as.character(s$week_rel)] <- s$phq9_total
  }
  keep <- rowSums(!is.na(m)) >= min_points
  m <- m[keep, , drop = FALSE]
  if (!nrow(m)) return(NULL)
  # Last observation carried forward, then backward for any leading gap.
  for (i in seq_len(nrow(m))) {
    r <- m[i, ]
    for (j in seq_along(r)) if (is.na(r[j]) && j > 1) r[j] <- r[j - 1]
    for (j in rev(seq_along(r))) if (is.na(r[j]) && j < length(r)) r[j] <- r[j + 1]
    m[i, ] <- r
  }
  m[, colSums(is.na(m)) == 0, drop = FALSE]
}

recover_classes <- function(cohort, k = 4, seed = 7) {
  m <- trajectory_matrix(cohort)
  if (is.null(m) || nrow(m) < k + 1) return(NULL)
  set.seed(seed)
  km <- try(stats::kmeans(m, centers = k, nstart = 10, iter.max = 50), silent = TRUE)
  if (inherits(km, "try-error")) return(NULL)
  truth <- cohort$women$traj_class[match(rownames(m), cohort$women$woman_id)]
  list(ari = adjusted_rand_index(truth, km$cluster),
       n = nrow(m), k = k,
       assigned = data.frame(woman_id = rownames(m), truth = truth,
                             cluster = km$cluster, stringsAsFactors = FALSE),
       centres = km$centers, weeks = as.numeric(colnames(m)))
}

class_recovery_sweep <- function(sizes = c(80, 200, 400, 800), retention = 0.75,
                                 seed = 2026) {
  do.call(rbind, lapply(sizes, function(n) {
    co <- simulate_cohort(n = n, seed = seed + n, retention_to_outcome = retention)
    r <- recover_classes(co)
    data.frame(n_recruited = n,
               n_with_shape = if (is.null(r)) 0L else r$n,
               ari = if (is.null(r)) NA_real_ else r$ari,
               stringsAsFactors = FALSE)
  }))
}

# How to read an adjusted Rand index, so nobody has to guess.
ari_verdict <- function(ari) {
  if (is.na(ari)) return("not estimable")
  if (ari < 0.10) return("no better than chance")
  if (ari < 0.30) return("weak; classes not separable")
  if (ari < 0.50) return("partial; shapes visible, membership unreliable")
  if (ari < 0.75) return("moderate; usable for description")
  "strong"
}
