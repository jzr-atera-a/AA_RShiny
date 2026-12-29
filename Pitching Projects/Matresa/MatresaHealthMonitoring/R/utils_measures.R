# R/utils_measures.R
# ==============================================================================
# The measurement spine: PHQ-9 (depression), GAD-7 (anxiety) and EPDS, their
# scoring, severity bands, cut-offs, the measurement schedule and the
# safeguarding trigger.
#
# WHY PHQ-9 AND GAD-7 ARE PRIMARY
# -------------------------------
# The Warwick multimodal data framework specifies PHQ-9 and GAD-7 as the
# validated-measure layer. Two consequences follow, and both are why this app
# was changed:
#   1. Anxiety gets its own outcome. The earlier build modelled depression
#      alone, which left roughly half of the clinical picture unmeasured
#      (anxiety disorders are reported in around 15% of UK perinatal women,
#      against 11% for depression).
#   2. Repeated, scored measures make symptom TRAJECTORIES possible. A single
#      binary outcome at one time point cannot support the Stage 2 objective.
#
# EPDS is retained as a comparator only, because the mid-point feasibility work
# used it for the sample-size arithmetic and for the self-report validity
# evidence. It is not the app's primary outcome.
#
# CLINICAL SAFETY
# ---------------
# phq9_risk_item_flag() is a deterministic hard trigger on PHQ-9 item 9. It is
# never blended into a weighted composite, never smoothed, never passed through
# a model or an LLM, and never suppressed by a low total score. A woman can
# score 4 on PHQ-9 and still answer item 9 positively.
# ==============================================================================

# -- PHQ-9 --------------------------------------------------------------------
PHQ9_ITEMS <- c(
  "Little interest or pleasure in doing things",
  "Feeling down, depressed, or hopeless",
  "Trouble falling or staying asleep, or sleeping too much",
  "Feeling tired or having little energy",
  "Poor appetite or overeating",
  "Feeling bad about yourself, or that you are a failure",
  "Trouble concentrating on things",
  "Moving or speaking slowly, or being restless or fidgety",
  "Thoughts that you would be better off dead, or of hurting yourself"
)

PHQ9_RISK_ITEM <- 9L            # the safeguarding item
PHQ9_MAX       <- 27L           # 9 items x 0-3
PHQ9_CUTOFF    <- 10L           # conventional screening cut-off

PHQ9_BANDS <- data.frame(
  lower  = c(0, 5, 10, 15, 20),
  upper  = c(4, 9, 14, 19, 27),
  label  = c("None/minimal", "Mild", "Moderate", "Moderately severe", "Severe"),
  colour = c("#276B55", "#5E8F6E", "#8F6E12", "#9A5F12", "#C4452C"),
  stringsAsFactors = FALSE
)

# -- GAD-7 --------------------------------------------------------------------
GAD7_ITEMS <- c(
  "Feeling nervous, anxious, or on edge",
  "Not being able to stop or control worrying",
  "Worrying too much about different things",
  "Trouble relaxing",
  "Being so restless that it is hard to sit still",
  "Becoming easily annoyed or irritable",
  "Feeling afraid as if something awful might happen"
)

GAD7_MAX    <- 21L              # 7 items x 0-3
GAD7_CUTOFF <- 10L

GAD7_BANDS <- data.frame(
  lower  = c(0, 5, 10, 15),
  upper  = c(4, 9, 14, 21),
  label  = c("Minimal", "Mild", "Moderate", "Severe"),
  colour = c("#276B55", "#5E8F6E", "#9A5F12", "#C4452C"),
  stringsAsFactors = FALSE
)

# -- EPDS (comparator only) ---------------------------------------------------
EPDS_MAX            <- 30L
EPDS_CUTOFF         <- 13L      # probable depression
EPDS_CUTOFF_POSSIBLE <- 10L
EPDS_RISK_ITEM      <- 10L

# -- Generic band lookup ------------------------------------------------------
band_lookup <- function(score, bands) {
  score <- as.numeric(score)
  out_label  <- rep(NA_character_, length(score))
  out_colour <- rep("#5A726D",     length(score))
  for (i in seq_len(nrow(bands))) {
    hit <- !is.na(score) & score >= bands$lower[i] & score <= bands$upper[i]
    out_label[hit]  <- bands$label[i]
    out_colour[hit] <- bands$colour[i]
  }
  list(label = out_label, colour = out_colour)
}

phq9_band        <- function(total) band_lookup(total, PHQ9_BANDS)$label
phq9_band_colour <- function(total) band_lookup(total, PHQ9_BANDS)$colour
gad7_band        <- function(total) band_lookup(total, GAD7_BANDS)$label
gad7_band_colour <- function(total) band_lookup(total, GAD7_BANDS)$colour

phq9_screen_positive <- function(total) !is.na(total) & as.numeric(total) >= PHQ9_CUTOFF
gad7_screen_positive <- function(total) !is.na(total) & as.numeric(total) >= GAD7_CUTOFF

epds_band <- function(total) {
  total <- as.numeric(total)
  out <- rep("Low likelihood of depression", length(total))
  out[!is.na(total) & total >= EPDS_CUTOFF_POSSIBLE & total < EPDS_CUTOFF] <- "Possible depression - review"
  out[!is.na(total) & total >= EPDS_CUTOFF] <- "Probable depression - clinical review indicated"
  out[is.na(total)] <- NA_character_
  out
}

# -- Safeguarding trigger -----------------------------------------------------
# Deterministic. Never modelled, never averaged into anything.
phq9_risk_item_flag <- function(item_9_score) {
  v <- as.numeric(item_9_score)
  !is.na(v) & v > 0
}

# Response targets the project must agree with Matresa before enrolment.
# These are PLACEHOLDERS shown in the app so the gap is visible: none of them
# has been signed off, and the app says so wherever they appear.
SAFEGUARDING_SLA <- data.frame(
  severity = c("Item 9 scored 1 (several days)",
               "Item 9 scored 2 (more than half the days)",
               "Item 9 scored 3 (nearly every day)",
               "PHQ-9 total >= 20 with item 9 scored 0"),
  target   = c("Same working day", "Within 4 hours", "Immediate", "Within 1 working day"),
  route    = c("Named clinician reviews, in-app crisis resources shown",
               "Named clinician contacts the woman directly",
               "Named clinician contacts the woman; escalation to on-call if unreachable",
               "Named clinician reviews at next scheduled contact"),
  status   = rep("Not agreed", 4),
  stringsAsFactors = FALSE
)

# -- Measurement schedule -----------------------------------------------------
# The Warwick framework covers pregnancy to 24 months postpartum. This is the
# proposed cadence, expressed in weeks relative to birth (negative = antenatal).
# It is a PROPOSAL for Matresa to confirm: the cadence is one of the open
# decisions, and nothing downstream can be fixed until it is.
MEASUREMENT_SCHEDULE <- data.frame(
  point        = c("Booking (baseline)", "28-week check", "36-week check",
                   "2 weeks postpartum", "6-8 weeks postpartum",
                   "4 months postpartum", "6 months postpartum",
                   "12 months postpartum", "24 months postpartum"),
  week_rel     = c(-30, -12, -4, 2, 7, 17, 26, 52, 104),
  phase        = c("Antenatal", "Antenatal", "Antenatal", "Postnatal", "Postnatal",
                   "Postnatal", "Postnatal", "Postnatal", "Postnatal"),
  phq9         = rep(TRUE, 9),
  gad7         = rep(TRUE, 9),
  baseline_set = c(TRUE, rep(FALSE, 8)),
  role         = c("Baseline predictors + first scores",
                   "Candidate prediction time",
                   "Candidate prediction time",
                   "Early postnatal check (currently the only one the app has)",
                   "Primary outcome window",
                   "Trajectory point", "Trajectory point",
                   "Trajectory point", "Long-horizon trajectory point"),
  stringsAsFactors = FALSE
)

# The prediction time matters more than any modelling choice: only data
# recorded strictly BEFORE it may be used as a predictor. Without this rule a
# model trained on the 6-8 week outcome can quietly read the 2-week score and
# report an AUC that will never replicate.
PREDICTION_TIME_OPTIONS <- c(
  "28-week antenatal check" = -12,
  "36-week antenatal check" = -4,
  "2 weeks postpartum"      = 2
)

OUTCOME_WINDOW_WEEKS <- c(6, 8)   # the primary outcome window, postpartum

# -- Illustrative composite early-warning score -------------------------------
# IMPORTANT: these weights are ILLUSTRATIVE. They were not estimated from
# Matresa data and they are not published coefficients. They exist so the
# interface can be built and tested before any real cohort arrives, and the app
# labels them as such everywhere they are shown.
#
# The `availability` column is the point of this table: the signal carrying the
# heaviest illustrative weight is also the one with the worst data today.
EARLY_WARNING_SIGNALS <- data.frame(
  key          = c("sleep_fragmentation", "mood_variance_14d", "checkin_engagement_drop",
                   "symptom_burden_change", "resting_hr_delta"),
  label        = c("Sleep fragmentation", "Mood variance (14-day)",
                   "Check-in engagement drop", "Symptom burden change",
                   "Resting heart rate vs own baseline"),
  weight       = c(0.89, 0.74, 0.61, 0.49, 0.39),
  source       = c("Wearable", "Daily EMA", "App engagement", "Daily EMA", "Wearable"),
  availability = c("partial", "have", "have", "have", "partial"),
  note         = c("Sleep hours read zero for every record in Extract 02; the ingest is broken",
                   "Daily check-ins carry mood; confirm timestamps are complete",
                   "Engagement events are collected and plentiful",
                   "Structured symptom tables exist and link to accounts",
                   "Readings concentrated: 116,788 readings, 99% from fewer than 5 of 8 accounts (D1)"),
  stringsAsFactors = FALSE
)

composite_weights <- function() {
  setNames(EARLY_WARNING_SIGNALS$weight, EARLY_WARNING_SIGNALS$key)
}

composite_score <- function(signal_matrix) {
  w <- composite_weights()
  cols <- names(w)
  missing_cols <- setdiff(cols, colnames(signal_matrix))
  if (length(missing_cols) > 0) {
    stop("composite_score(): missing signal columns: ", paste(missing_cols, collapse = ", "))
  }
  m <- as.matrix(signal_matrix[, cols, drop = FALSE])
  raw <- as.numeric(m %*% w) / sum(w)
  pmin(100, pmax(0, raw * 100))
}

composite_breakdown <- function(signal_row) {
  w <- composite_weights()
  contrib <- vapply(names(w), function(k) as.numeric(signal_row[[k]]) * w[[k]], numeric(1))
  names(contrib) <- EARLY_WARNING_SIGNALS$label[match(names(w), EARLY_WARNING_SIGNALS$key)]
  sort(contrib, decreasing = TRUE)
}

# -- Risk bands for the composite --------------------------------------------
RISK_SCALE_LABELS  <- c("Low (0-25)", "Moderate (25-50)", "High (50-75)", "Critical (75-100)")
RISK_SCALE_COLOURS <- c("#276B55", "#8F6E12", "#9A5F12", "#C4452C")

risk_category <- function(score) {
  score <- as.numeric(score)
  out <- rep("Low", length(score))
  out[!is.na(score) & score >= 25 & score < 50] <- "Moderate"
  out[!is.na(score) & score >= 50 & score < 75] <- "High"
  out[!is.na(score) & score >= 75]              <- "Critical"
  out[is.na(score)] <- NA_character_
  out
}

risk_colour <- function(score) {
  cat_ <- risk_category(score)
  out <- setNames(RISK_SCALE_COLOURS, c("Low", "Moderate", "High", "Critical"))[cat_]
  out[is.na(out)] <- "#5A726D"
  unname(out)
}
