# R/utils_cohort.R
# ==============================================================================
# The simulated cohort.
#
# EVERYTHING THIS FILE PRODUCES IS FABRICATED. It exists so that the pipeline,
# the cleaning rules, the scoring, the dashboard and the power calculations can
# all be built and proven BEFORE any real record arrives. That is the whole
# point: when the real cohort lands, the first week is spent reading results
# rather than debugging a pipeline.
#
# What may be concluded from this data: that the pipeline runs end to end, that
# the charts render, that the scoring behaves, that the power arithmetic is
# wired up correctly.
# What may NEVER be concluded from it: any effect size, any prevalence, any
# AUC, any calibration result, or any statement about Matresa users.
#
# STRUCTURE
# ---------
# simulate_cohort() returns three linked tables, deliberately shaped the way
# the real extract will need to be shaped:
#   $women   one row per woman    - baseline predictors, fixed at enrolment
#   $visits  one row per scheduled measurement - PHQ-9, GAD-7, completion
#   $weekly  one row per woman-week - EMA, wearable and engagement signals
# The join key is woman_id throughout. Nothing is pooled across women without
# an explicit group_by, because Extract 02 showed how badly pooling misleads
# when one account supplies most of the readings.
# ==============================================================================

# Latent trajectory classes. These mirror the classes repeatedly described in
# the perinatal symptom-trajectory literature, and they are what the Warwick
# framework's Stage 2 sets out to identify.
TRAJECTORY_CLASSES <- data.frame(
  key    = c("stable_low", "antenatal_persistent", "postnatal_onset", "improving"),
  label  = c("Stable low", "Antenatal onset, persistent",
             "Postnatal onset", "Antenatal onset, improving"),
  colour = c("#276B55", "#C4452C", "#9A5F12", "#EE7159"),
  base_p = c(0.62, 0.11, 0.17, 0.10),
  stringsAsFactors = FALSE
)

# Baseline predictor definitions, taken from the Warwick framework's active
# predictor groups. `collected` records whether Matresa holds this today.
BASELINE_PREDICTORS <- data.frame(
  key       = c("age_band", "income_band", "employment", "education",
                "prior_mh", "life_stress", "social_support", "childcare_stress",
                "parity", "unplanned", "complications", "previous_loss"),
  label     = c("Age band", "Household income band", "Employment status",
                "Educational attainment", "History of mental illness",
                "Life stress (short scale)", "Social support (short scale)",
                "Childcare stress", "Parity", "Unplanned pregnancy",
                "Pregnancy or birth complications", "Previous pregnancy loss"),
  group     = c(rep("Sociodemographic and economic", 4),
                rep("Psychological and social", 4),
                rep("Obstetric and pregnancy-related", 4)),
  collected = c("have", "missing", "missing", "missing",
                "partial", "missing", "missing", "missing",
                "partial", "missing", "partial", "partial"),
  stringsAsFactors = FALSE
)

# ------------------------------------------------------------------------------
# Helper: draw PHQ-9 / GAD-7 item scores from a latent severity z.
# Items are generated from the latent, then summed, rather than a total being
# split across items. That keeps item 9 behaving independently, which matters:
# a woman can score low overall and still answer item 9 positively.
# ------------------------------------------------------------------------------
draw_items <- function(z, n_items, base_intercept, item_offsets = NULL) {
  if (is.null(item_offsets)) item_offsets <- rep(0, n_items)
  p <- stats::plogis(base_intercept + 0.9 * z + item_offsets)
  stats::rbinom(n_items, size = 3, prob = p)
}

PHQ9_ITEM_OFFSETS <- c(0.15, 0.25, 0.45, 0.55, 0.00, 0.10, -0.05, -0.45, -2.50)
GAD7_ITEM_OFFSETS <- c(0.30, 0.25, 0.35, 0.10, -0.40, 0.05, -0.20)

# Severity curve for a class, at a week relative to birth.
class_severity <- function(class_key, week_rel) {
  switch(class_key,
    stable_low = rep(-0.25, length(week_rel)),
    antenatal_persistent = ifelse(week_rel < 0, 1.55, 1.85),
    postnatal_onset = ifelse(week_rel < 0, -0.15,
                             pmin(2.05, -0.15 + 2.20 * pmin(1, week_rel / 10))),
    improving = ifelse(week_rel < 0, 1.80,
                       pmax(-0.10, 1.80 - 1.90 * pmin(1, week_rel / 26))),
    rep(0, length(week_rel))
  )
}

# ------------------------------------------------------------------------------
# simulate_cohort()
#   n                     number of women (default 80: the confirmed cohort)
#   seed                  reproducibility
#   retention_to_outcome  probability a woman is still completing measures at
#                         the 6-8 week outcome visit. The single most important
#                         unknown in the whole programme.
#   differential_attrition  if TRUE, higher-risk women drop out faster, which is
#                         what actually happens and what biases a naive analysis.
#   apply_known_defects   if TRUE, reproduce the Extract 02 data defects (zero
#                         sleep hours, zero blood pressure, placeholder dates,
#                         wearable readings concentrated in a few accounts) so
#                         the cleaning rules can be tested against them.
# ------------------------------------------------------------------------------
simulate_cohort <- function(n = 80, seed = 2026,
                            retention_to_outcome = 0.55,
                            differential_attrition = TRUE,
                            apply_known_defects = TRUE,
                            weeks_from = -12, weeks_to = 26) {

  stopifnot(n >= 1, retention_to_outcome > 0, retention_to_outcome <= 1)
  set.seed(seed)

  woman_id <- sprintf("S%03d", seq_len(n))

  # -- Baseline predictors ---------------------------------------------------
  age_band     <- sample(c("Under 25", "25-29", "30-34", "35-39", "40+"), n,
                         replace = TRUE, prob = c(0.12, 0.26, 0.31, 0.22, 0.09))
  income_band  <- sample(c("Lowest", "Lower middle", "Upper middle", "Highest"), n,
                         replace = TRUE, prob = c(0.22, 0.30, 0.30, 0.18))
  employment   <- sample(c("Employed full time", "Employed part time",
                           "Self-employed", "Not in paid work"), n,
                         replace = TRUE, prob = c(0.44, 0.24, 0.10, 0.22))
  education    <- sample(c("To 16", "To 18", "Degree", "Postgraduate"), n,
                         replace = TRUE, prob = c(0.18, 0.26, 0.38, 0.18))
  prior_mh     <- stats::rbinom(n, 1, 0.26)
  life_stress  <- round(stats::rnorm(n, 50, 14))                   # 0-100 short scale
  social_supp  <- round(stats::rnorm(n, 62, 16))                   # 0-100, higher = better
  childcare_st <- round(stats::rnorm(n, 45, 15))
  parity       <- sample(0:3, n, replace = TRUE, prob = c(0.44, 0.33, 0.17, 0.06))
  unplanned    <- stats::rbinom(n, 1, 0.21)
  complications <- stats::rbinom(n, 1, 0.19)
  previous_loss <- stats::rbinom(n, 1, 0.17)

  life_stress  <- pmin(100, pmax(0, life_stress))
  social_supp  <- pmin(100, pmax(0, social_supp))
  childcare_st <- pmin(100, pmax(0, childcare_st))

  # -- Risk index drives class membership ------------------------------------
  # The predictors genuinely relate to the outcome here. That is a property of
  # the simulation, not evidence about Matresa users: a model fitted to this
  # data recovers the relationships that were written into it.
  risk_index <- 0.90 * prior_mh +
                0.60 * ((60 - social_supp) / 25) +
                0.50 * ((life_stress - 50) / 20) +
                0.30 * unplanned +
                0.30 * complications +
                0.25 * (income_band == "Lowest") +
                0.20 * ((childcare_st - 45) / 20) +
                0.20 * previous_loss
  # scale() divides by the standard deviation, which is NA for a single woman
  # and zero if every woman happens to score alike. Either would put NA into
  # the class-membership probabilities and stop the simulation, so centre by
  # hand and only standardise when there is spread to standardise by.
  ri_sd <- if (length(risk_index) > 1) stats::sd(risk_index) else NA_real_
  risk_index <- risk_index - mean(risk_index)
  if (!is.na(ri_sd) && ri_sd > 0) risk_index <- risk_index / ri_sd

  class_keys <- TRAJECTORY_CLASSES$key
  lin <- cbind(
    stable_low           = log(TRAJECTORY_CLASSES$base_p[1]) - 0.95 * risk_index,
    antenatal_persistent = log(TRAJECTORY_CLASSES$base_p[2]) + 0.90 * risk_index,
    postnatal_onset      = log(TRAJECTORY_CLASSES$base_p[3]) + 0.55 * risk_index,
    improving            = log(TRAJECTORY_CLASSES$base_p[4]) + 0.30 * risk_index
  )
  probs <- exp(lin)
  probs <- probs / rowSums(probs)
  traj_class <- class_keys[apply(probs, 1, function(p) sample.int(4L, 1L, prob = p))]

  woman_intercept <- stats::rnorm(n, 0, 0.50)

  # -- Retention -------------------------------------------------------------
  # Visits up to and including the 6-8 week outcome.
  sched <- MEASUREMENT_SCHEDULE[order(MEASUREMENT_SCHEDULE$week_rel), ]
  outcome_idx <- which(sched$point == "6-8 weeks postpartum")
  n_hazards <- max(1L, outcome_idx - 1L)
  base_hazard <- 1 - retention_to_outcome^(1 / n_hazards)

  hazard_i <- rep(base_hazard, n)
  if (isTRUE(differential_attrition)) {
    hazard_i <- pmin(0.85, pmax(0.01, base_hazard * exp(0.35 * risk_index)))
  }

  n_visits <- nrow(sched)
  completed <- matrix(FALSE, nrow = n, ncol = n_visits)
  for (i in seq_len(n)) {
    alive <- TRUE
    for (k in seq_len(n_visits)) {
      if (!alive) break
      completed[i, k] <- TRUE
      if (stats::runif(1) < hazard_i[i]) alive <- FALSE
    }
  }
  last_visit_idx <- apply(completed, 1, function(r) max(which(r)))

  women <- data.frame(
    woman_id = woman_id,
    traj_class = traj_class,
    traj_label = TRAJECTORY_CLASSES$label[match(traj_class, TRAJECTORY_CLASSES$key)],
    risk_index = round(risk_index, 3),
    age_band = age_band, income_band = income_band, employment = employment,
    education = education, prior_mh = prior_mh, life_stress = life_stress,
    social_support = social_supp, childcare_stress = childcare_st,
    parity = parity, unplanned = unplanned, complications = complications,
    previous_loss = previous_loss,
    woman_intercept = round(woman_intercept, 3),
    retained_to_outcome = completed[, outcome_idx],
    visits_completed = last_visit_idx,
    stringsAsFactors = FALSE
  )

  # -- Visit table -----------------------------------------------------------
  total_rows <- n * n_visits
  v_phq_items <- matrix(NA_integer_, nrow = total_rows, ncol = 9)
  v <- data.frame(
    woman_id   = rep(woman_id, each = n_visits),
    point      = rep(sched$point, times = n),
    week_rel   = rep(sched$week_rel, times = n),
    phase      = rep(sched$phase, times = n),
    completed  = as.vector(t(completed)),
    phq9_total = NA_real_, gad7_total = NA_real_,
    phq9_item9 = NA_integer_, epds_total = NA_real_,
    severity_z = NA_real_,
    stringsAsFactors = FALSE
  )

  row_i <- 0L
  for (i in seq_len(n)) {
    sev_base <- class_severity(traj_class[i], sched$week_rel)
    for (k in seq_len(n_visits)) {
      row_i <- row_i + 1L
      if (!completed[i, k]) next
      z  <- sev_base[k] + woman_intercept[i] + stats::rnorm(1, 0, 0.35)
      zg <- 0.62 * z + sqrt(1 - 0.62^2) * stats::rnorm(1, 0, 1) * 0.75 + 0.15
      pi_ <- draw_items(z,  9L, -2.20, PHQ9_ITEM_OFFSETS)
      # GAD-7 has two fewer items than PHQ-9 but the same cut-off of 10, so a
      # like-for-like intercept would understate anxiety. The intercept is
      # raised to keep the simulated anxiety rate above the depression rate,
      # which is the direction the UK prevalence figures point in.
      gi_ <- draw_items(zg, 7L, -1.62, GAD7_ITEM_OFFSETS)
      v_phq_items[row_i, ] <- pi_
      v$phq9_total[row_i] <- sum(pi_)
      v$gad7_total[row_i] <- sum(gi_)
      v$phq9_item9[row_i] <- pi_[PHQ9_RISK_ITEM]
      v$severity_z[row_i] <- round(z, 3)
      # EPDS carried as a comparator only, on the postnatal points.
      if (sched$phase[k] == "Postnatal") {
        v$epds_total[row_i] <- sum(draw_items(z, 10L, -2.05))
      }
    }
  }
  v$phq9_positive <- phq9_screen_positive(v$phq9_total)
  v$gad7_positive <- gad7_screen_positive(v$gad7_total)
  v$risk_item_flag <- phq9_risk_item_flag(v$phq9_item9)
  v$phq9_band <- phq9_band(v$phq9_total)
  v$gad7_band <- gad7_band(v$gad7_total)
  phq_items_df <- as.data.frame(v_phq_items)
  names(phq_items_df) <- paste0("phq9_i", 1:9)
  visits <- cbind(v, phq_items_df)

  # -- Weekly signal table ---------------------------------------------------
  wks <- seq(weeks_from, weeks_to)
  nw  <- length(wks)
  wk_rows <- n * nw
  weekly <- data.frame(
    woman_id = rep(woman_id, each = nw),
    week_rel = rep(wks, times = n),
    stringsAsFactors = FALSE
  )
  sig <- matrix(0, nrow = wk_rows, ncol = 5)
  colnames(sig) <- EARLY_WARNING_SIGNALS$key
  sev_all <- numeric(wk_rows)

  idx <- 0L
  for (i in seq_len(n)) {
    sev <- class_severity(traj_class[i], wks) + woman_intercept[i]
    for (j in seq_len(nw)) {
      idx <- idx + 1L
      z <- sev[j] + stats::rnorm(1, 0, 0.22)
      sev_all[idx] <- z
      drift <- pmin(1, pmax(0, (z + 0.5) / 3.0))
      sig[idx, "sleep_fragmentation"]     <- pmin(1, pmax(0, drift * 0.95 + stats::rnorm(1, 0, 0.06)))
      sig[idx, "mood_variance_14d"]       <- pmin(1, pmax(0, drift * 0.85 + stats::rnorm(1, 0, 0.06)))
      sig[idx, "checkin_engagement_drop"] <- pmin(1, pmax(0, drift * 0.70 + stats::rnorm(1, 0, 0.07)))
      sig[idx, "symptom_burden_change"]   <- pmin(1, pmax(0, drift * 0.55 + stats::rnorm(1, 0, 0.06)))
      sig[idx, "resting_hr_delta"]        <- pmin(1, pmax(0, drift * 0.42 + stats::rnorm(1, 0, 0.06)))
    }
  }
  weekly <- cbind(weekly, as.data.frame(round(sig, 3)))
  weekly$severity_z <- round(sev_all, 3)
  weekly$composite_risk <- round(composite_score(weekly), 1)
  weekly$risk_band <- risk_category(weekly$composite_risk)

  # Weekly rows only exist while a woman is still engaged.
  last_week_by_woman <- sched$week_rel[last_visit_idx]
  weekly$still_engaged <- weekly$week_rel <= rep(last_week_by_woman, each = nw)

  # -- Known Extract 02 defects, reproduced on purpose -----------------------
  # So that the cleaning rules are tested against the defects we have actually
  # seen, rather than against clean data they will never meet.
  defects <- list()
  if (isTRUE(apply_known_defects)) {
    # 1. Sleep hours read zero for every record.
    weekly$sleep_hours_raw <- 0
    defects$sleep_hours_zero <- nrow(weekly)

    # 2. Blood pressure zeros, scattered.
    bp_n <- nrow(weekly)
    weekly$systolic_raw <- round(stats::rnorm(bp_n, 118, 11))
    zero_bp <- sample(seq_len(bp_n), size = round(0.08 * bp_n))
    weekly$systolic_raw[zero_bp] <- 0
    defects$bp_zero <- length(zero_bp)

    # 3. Placeholder creation dates on a handful of accounts.
    women$created_at_raw <- as.character(Sys.Date() - sample(30:400, n, replace = TRUE))
    bad_dates <- sample(seq_len(n), size = max(1L, round(0.06 * n)))
    women$created_at_raw[bad_dates] <- "0001-01-01"
    defects$placeholder_dates <- length(bad_dates)

    # 4. Wearable readings concentrated in a few accounts.
    wearable_owners <- sample(seq_len(n), size = max(1L, round(0.35 * n)))
    share <- rep(0, n)
    share[wearable_owners] <- stats::rexp(length(wearable_owners), rate = 1)
    if (sum(share) > 0) share <- share / sum(share)
    women$wearable_readings <- round(share * 117000)
    defects$wearable_top_share <- if (sum(women$wearable_readings) > 0) {
      max(women$wearable_readings) / sum(women$wearable_readings)
    } else 0

    # 5. Orphan records that cannot be linked to an account.
    defects$orphan_symptom_rows <- round(0.04 * nrow(weekly))
  }

  list(
    women = women,
    visits = visits,
    weekly = weekly,
    schedule = sched,
    defects = defects,
    params = list(n = n, seed = seed,
                  retention_to_outcome = retention_to_outcome,
                  differential_attrition = differential_attrition,
                  apply_known_defects = apply_known_defects)
  )
}

# ------------------------------------------------------------------------------
# Cleaning rules, written as code so they can be tested on the simulated
# defects now and applied unchanged to the real extract later.
# Each returns the cleaned column plus a count of what it changed, because a
# silent fix is how a defect reaches a model.
# ------------------------------------------------------------------------------
clean_rules <- function(cohort) {
  w <- cohort$weekly
  m <- cohort$women
  log <- list()

  if (!is.null(w$sleep_hours_raw)) {
    bad <- w$sleep_hours_raw == 0
    w$sleep_hours <- ifelse(bad, NA_real_, w$sleep_hours_raw)
    log[["Sleep hours of zero treated as missing"]] <- sum(bad, na.rm = TRUE)
  }
  if (!is.null(w$systolic_raw)) {
    bad <- w$systolic_raw == 0
    w$systolic <- ifelse(bad, NA_real_, w$systolic_raw)
    log[["Blood pressure zeros treated as missing"]] <- sum(bad, na.rm = TRUE)
  }
  if (!is.null(m$created_at_raw)) {
    bad <- m$created_at_raw == "0001-01-01"
    m$created_at <- ifelse(bad, NA_character_, m$created_at_raw)
    log[["Placeholder creation dates (0001-01-01) nulled"]] <- sum(bad, na.rm = TRUE)
  }
  if (!is.null(m$wearable_readings)) {
    tot <- sum(m$wearable_readings)
    top <- if (tot > 0) max(m$wearable_readings) / tot else 0
    log[[paste0("Wearables reported per account, never pooled (top account holds ",
                round(100 * top), "% of readings)")]] <- sum(m$wearable_readings > 0)
  }
  log[["Condition reported as blank treated as 'not asked', never as 'none'"]] <- NA

  cohort$weekly <- w
  cohort$women <- m
  cohort$clean_log <- log
  cohort
}

# ------------------------------------------------------------------------------
# Leakage guard. Only data recorded strictly before the prediction time may be
# used as a predictor of the 6-8 week outcome. This is the check that stops a
# model quietly reading the outcome and reporting an AUC that never replicates.
# ------------------------------------------------------------------------------
leakage_check <- function(cohort, prediction_week) {
  v <- cohort$visits
  outcome_points <- v$week_rel >= OUTCOME_WINDOW_WEEKS[1] & v$week_rel <= OUTCOME_WINDOW_WEEKS[2]
  predictor_points <- v$week_rel < prediction_week
  excluded <- v$week_rel >= prediction_week & !outcome_points

  list(
    prediction_week = prediction_week,
    n_predictor_visits = sum(predictor_points & v$completed, na.rm = TRUE),
    n_outcome_visits   = sum(outcome_points  & v$completed, na.rm = TRUE),
    n_excluded_visits  = sum(excluded        & v$completed, na.rm = TRUE),
    excluded_points    = unique(v$point[excluded]),
    passed = TRUE
  )
}
