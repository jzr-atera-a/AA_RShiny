# R/utils_power.R
# ==============================================================================
# Sample size, power and the recruitment arithmetic.
#
# THE CENTRAL POINT OF THIS FILE
# ------------------------------
# The published recruitment range for this programme rests on a borrowed
# assumption: that 10 to 20 per cent of users stay engaged to the outcome.
# Nobody has measured our own. The confirmed cohort is the first chance to.
# If real retention is 40 per cent rather than 15, the number of women who must
# be recruited falls by roughly two thirds, and that single number moves the
# business case further than any early model result will.
#
# All formulas are closed-form Normal approximations, so they work offline with
# no extra package.
# ==============================================================================

# -- Two independent means (continuous outcome: PHQ-9, GAD-7, composite) ------
# n per group = 2 (z_alpha + z_beta)^2 / d^2
sample_size_two_means <- function(d, alpha = 0.05, power = 0.80, two_sided = TRUE,
                                  t_correction = TRUE) {
  stopifnot(d > 0, alpha > 0, alpha < 1, power > 0, power < 1)
  z_alpha <- stats::qnorm(1 - alpha / (if (two_sided) 2 else 1))
  z_beta  <- stats::qnorm(power)
  n <- 2 * ((z_alpha + z_beta)^2) / d^2
  # The Normal approximation runs about one or two short per group against the
  # exact t-based calculation, because it ignores the variance being estimated
  # rather than known. Julious recommends adding one per group to correct it.
  # Without this the function returns 63 for a medium effect at 80% power,
  # where every textbook and software package says 64, and anyone checking the
  # figure would reasonably conclude the app was wrong.
  if (isTRUE(t_correction)) n <- n + 1
  ceiling(n)
}

# -- Two independent proportions (binary outcome: screen positive, item 9) ----
sample_size_two_proportions <- function(p1, p2, alpha = 0.05, power = 0.80, two_sided = TRUE) {
  stopifnot(p1 > 0, p1 < 1, p2 > 0, p2 < 1, p1 != p2)
  z_alpha <- stats::qnorm(1 - alpha / (if (two_sided) 2 else 1))
  z_beta  <- stats::qnorm(power)
  pbar <- (p1 + p2) / 2
  n <- (z_alpha * sqrt(2 * pbar * (1 - pbar)) +
        z_beta  * sqrt(p1 * (1 - p1) + p2 * (1 - p2)))^2 / (p1 - p2)^2
  ceiling(n)
}

# -- Minimum sample to DEVELOP a prediction model -----------------------------
# A rule-of-thumb events-per-variable calculation, which is the arithmetic the
# feasibility work used to reach its build target. Reported alongside the
# principled approach (Riley et al. 2019) rather than instead of it.
sample_size_development <- function(n_predictors, events_per_variable = 10,
                                    outcome_prevalence = 0.13) {
  stopifnot(n_predictors >= 1, outcome_prevalence > 0, outcome_prevalence < 1)
  events_needed <- n_predictors * events_per_variable
  n_needed <- ceiling(events_needed / outcome_prevalence)
  list(events_needed = events_needed,
       n_needed = n_needed,
       prevalence = outcome_prevalence,
       n_predictors = n_predictors,
       epv = events_per_variable)
}

# -- Minimum sample to VALIDATE a model ---------------------------------------
# At least 100 outcome events is the conventional floor for external
# validation (Collins et al. 2016); 200 is the safer target.
sample_size_validation <- function(outcome_prevalence = 0.13, min_events = 100) {
  list(min_events = min_events,
       n_needed = ceiling(min_events / outcome_prevalence),
       prevalence = outcome_prevalence)
}

# -- Recruitment, given retention ---------------------------------------------
# The whole chain: recruit -> retained to outcome -> outcome events.
recruitment_needed <- function(n_with_outcome, retention) {
  stopifnot(retention > 0, retention <= 1)
  ceiling(n_with_outcome / retention)
}

# Build the retention sensitivity curve shown on the cohort tab.
retention_curve <- function(n_with_outcome, retention_seq = seq(0.05, 0.80, by = 0.05)) {
  data.frame(
    retention = retention_seq,
    recruit   = vapply(retention_seq,
                       function(r) recruitment_needed(n_with_outcome, r), numeric(1)),
    stringsAsFactors = FALSE
  )
}

# -- What the confirmed cohort can and cannot do ------------------------------
# Honest accounting, used to drive the cohort tab's verdict panel.
cohort_capability <- function(n_recruited, retention, outcome_prevalence = 0.13) {
  retained <- floor(n_recruited * retention)
  events   <- floor(retained * outcome_prevalence)
  val <- sample_size_validation(outcome_prevalence)

  # How large an effect could a two-arm comparison of this size detect at
  # 80% power? Invert the two-means formula.
  per_group <- floor(retained / 2)
  detectable_d <- if (per_group >= 2) {
    sqrt(2 * (stats::qnorm(0.975) + stats::qnorm(0.80))^2 / per_group)
  } else NA_real_

  list(
    n_recruited = n_recruited,
    retention = retention,
    retained = retained,
    outcome_events = events,
    events_needed_validate = val$min_events,
    shortfall_validate = max(0, val$min_events - events),
    ratio_to_validate = if (val$min_events > 0) events / val$min_events else NA_real_,
    detectable_d = detectable_d,
    can_describe = retained >= 30,
    can_validate = events >= val$min_events,
    can_develop  = FALSE  # never true at pilot scale; stated explicitly
  )
}

# -- Repeated measures: why trajectories need fewer PEOPLE than prediction ----
# A repeated-measures design gains power from observations within a woman, not
# only from the number of women. This is the reason Stage 1 (detection and
# monitoring) is reachable with the confirmed cohort while Stage 2 (prediction)
# is not: the same women contribute many measurements to a trajectory model,
# but only one outcome event each to a risk model.
effective_sample_repeated <- function(n_people, n_measures, icc = 0.55) {
  stopifnot(n_people >= 1, n_measures >= 1, icc >= 0, icc < 1)
  design_effect <- 1 + (n_measures - 1) * icc
  list(
    n_observations = n_people * n_measures,
    design_effect = design_effect,
    effective_n = (n_people * n_measures) / design_effect,
    icc = icc
  )
}

COHEN_D_BENCHMARKS <- c(Small = 0.2, Medium = 0.5, Large = 0.8)

# -- Outcome definitions offered on the power tab -----------------------------
POWER_OUTCOMES <- data.frame(
  outcome = c("PHQ-9 total (0-27)", "GAD-7 total (0-21)",
              "Composite early-warning score (0-100)",
              "PHQ-9 screen positive (>= 10)",
              "PHQ-9 item 9 answered positively"),
  type    = c("Continuous", "Continuous", "Continuous", "Binary", "Binary"),
  test    = c("Two-sample t-test", "Two-sample t-test", "Two-sample t-test",
              "Two-proportion z-test", "Two-proportion z-test"),
  note    = c(
    "The outcome a real study would most likely register as primary. Continuous measures carry graded information from every woman, so they need the smallest sample.",
    "Anxiety is the more commonly reported condition of the two, so powering on depression alone understates what the study can see.",
    "Not a validated instrument. Useful for the interface and for monitoring, never as a registered primary outcome.",
    "A threshold crossing discards information from every woman who did not cross it, so it needs a larger sample than the score it came from.",
    "A rare binary safety outcome. Always the least efficient to power, which is exactly why the app treats it as a deterministic trigger for each individual rather than a metric to compare."
  ),
  stringsAsFactors = FALSE
)
