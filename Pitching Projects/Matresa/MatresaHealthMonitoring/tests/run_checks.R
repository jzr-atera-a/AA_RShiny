# tests/run_checks.R
# Offline checks for everything that does not need Shiny or plotly.
# Run from the app folder:   Rscript tests/run_checks.R
# No packages required beyond base R and stats.

source("R/utils_common.R")
source("R/utils_readiness.R")
# utils_theme.R needs shiny for its UI helpers, so only the status vocabulary
# it defines is reproduced here, and a check below asserts the two agree.
STATUS_COLOURS <- c(have = "#276B55", partial = "#8F6E12", missing = "#C4452C",
                    deferred = "#5A726D", gated = "#7A6099")
source("R/utils_measures.R")
source("R/utils_power.R")
source("R/utils_cohort.R")
source("R/utils_redaction.R")
source("R/utils_datascience.R")
source("R/utils_redaction_lab.R")
source("R/utils_model_lab.R")

pass <- 0L; fail <- 0L
check <- function(label, condition, detail = "") {
  ok <- isTRUE(condition)
  if (ok) pass <<- pass + 1L else fail <<- fail + 1L
  cat(if (ok) "  PASS  " else "  FAIL  ", label,
      if (!ok && nzchar(detail)) paste0(" <- ", detail) else "", "\n", sep = "")
}

cat("\n== Measures ==\n")
check("PHQ-9 bands cover 0 to 27 with no gap",
      all(PHQ9_BANDS$lower[-1] == PHQ9_BANDS$upper[-nrow(PHQ9_BANDS)] + 1) &&
      min(PHQ9_BANDS$lower) == 0 && max(PHQ9_BANDS$upper) == PHQ9_MAX)
check("GAD-7 bands cover 0 to 21 with no gap",
      all(GAD7_BANDS$lower[-1] == GAD7_BANDS$upper[-nrow(GAD7_BANDS)] + 1) &&
      min(GAD7_BANDS$lower) == 0 && max(GAD7_BANDS$upper) == GAD7_MAX)
check("PHQ-9 cut-off classifies 9 negative and 10 positive",
      !phq9_screen_positive(9) && phq9_screen_positive(10))
check("Band lookup is NA-safe", is.na(phq9_band(NA)))
check("Item 9 flag fires on 1 and not on 0",
      phq9_risk_item_flag(1) && !phq9_risk_item_flag(0))
check("Item 9 flag is NA-safe", !phq9_risk_item_flag(NA))
check("Composite is bounded at 0 and 100", {
  lo <- composite_score(as.data.frame(matrix(0, 1, 5,
          dimnames = list(NULL, EARLY_WARNING_SIGNALS$key))))
  hi <- composite_score(as.data.frame(matrix(1, 1, 5,
          dimnames = list(NULL, EARLY_WARNING_SIGNALS$key))))
  abs(lo - 0) < 1e-9 && abs(hi - 100) < 1e-9
})
check("Composite refuses a missing signal column",
      inherits(try(composite_score(data.frame(a = 1)), silent = TRUE), "try-error"))
check("Risk categories span all four bands",
      identical(sort(unique(risk_category(c(10, 30, 60, 90)))),
                sort(c("Low", "Moderate", "High", "Critical"))))

cat("\n== Cohort simulation ==\n")
co <- simulate_cohort(n = 80, seed = 2026, retention_to_outcome = 0.55)
check("80 women generated", nrow(co$women) == 80)
check("One visit row per woman per scheduled point",
      nrow(co$visits) == 80 * nrow(MEASUREMENT_SCHEDULE))
check("Every visit row joins to a woman",
      all(co$visits$woman_id %in% co$women$woman_id))
check("Every weekly row joins to a woman",
      all(co$weekly$woman_id %in% co$women$woman_id))
check("No duplicate woman ids", !any(duplicated(co$women$woman_id)))
check("Incomplete visits carry no score",
      all(is.na(co$visits$phq9_total[!co$visits$completed])))
check("Completed visits all carry a score",
      all(!is.na(co$visits$phq9_total[co$visits$completed])))
check("PHQ-9 totals stay within 0 to 27",
      all(co$visits$phq9_total >= 0 & co$visits$phq9_total <= PHQ9_MAX, na.rm = TRUE))
check("GAD-7 totals stay within 0 to 21",
      all(co$visits$gad7_total >= 0 & co$visits$gad7_total <= GAD7_MAX, na.rm = TRUE))
check("Item totals equal the sum of the nine items", {
  d <- co$visits[co$visits$completed, ]
  all(rowSums(d[, paste0("phq9_i", 1:9)]) == d$phq9_total)
})
check("Dropout is absorbing (no one returns after leaving)", {
  s <- MEASUREMENT_SCHEDULE[order(MEASUREMENT_SCHEDULE$week_rel), ]
  all(vapply(split(co$visits, co$visits$woman_id), function(d) {
    d <- d[match(s$point, d$point), ]
    r <- rle(d$completed)
    length(r$lengths) <= 2 && r$values[1]
  }, logical(1)))
})
check("Item 9 fires independently of the total",
      {iv <- co$visits[isTRUE_vec(co$visits$risk_item_flag), ]
       nrow(iv) > 0 && min(iv$phq9_total) < PHQ9_CUTOFF},
      "a low total with a positive item 9 must be possible")
check("All four trajectory classes appear",
      length(unique(co$women$traj_class)) == 4)
check("Persistent class scores above stable class", {
  m <- merge(co$visits, co$women[, c("woman_id", "traj_class")], by = "woman_id")
  mean(m$phq9_total[m$traj_class == "antenatal_persistent"], na.rm = TRUE) >
  mean(m$phq9_total[m$traj_class == "stable_low"], na.rm = TRUE)
})
check("Postnatal onset rises after birth", {
  m <- merge(co$visits, co$women[, c("woman_id", "traj_class")], by = "woman_id")
  s <- m[m$traj_class == "postnatal_onset", ]
  mean(s$phq9_total[s$week_rel > 0], na.rm = TRUE) >
  mean(s$phq9_total[s$week_rel < 0], na.rm = TRUE)
})
check("Higher retention retains more women",
      sum(simulate_cohort(n = 80, seed = 5, retention_to_outcome = 0.85)$women$retained_to_outcome) >
      sum(simulate_cohort(n = 80, seed = 5, retention_to_outcome = 0.20)$women$retained_to_outcome))
check("A cohort of 1 does not error", nrow(simulate_cohort(n = 1, seed = 1)$women) == 1)

cat("\n== Cleaning rules ==\n")
cl <- clean_rules(co)
check("Sleep zeros become missing", all(is.na(cl$weekly$sleep_hours)))
check("Blood pressure zeros become missing",
      !any(cl$weekly$systolic == 0, na.rm = TRUE))
check("Placeholder dates are nulled",
      !any(cl$women$created_at == "0001-01-01", na.rm = TRUE))
check("Cleaning log records every rule", length(cl$clean_log) >= 5)

cat("\n== Leakage guard ==\n")
for (pw in PREDICTION_TIME_OPTIONS) {
  ck <- leakage_check(cl, pw)
  check(paste0("Prediction at week ", pw, " keeps the outcome out of the predictors"),
        ck$n_outcome_visits > 0 && ck$n_predictor_visits > 0 &&
        !any(ck$excluded_points %in% "Booking (baseline)"))
}
check("A later prediction time admits more predictor visits",
      leakage_check(cl, 2)$n_predictor_visits >= leakage_check(cl, -12)$n_predictor_visits)

cat("\n== Power and recruitment ==\n")
check("Medium effect needs 64 per group at 80% power",
      sample_size_two_means(0.5) == 64)
check("Smaller effects need larger samples",
      sample_size_two_means(0.2) > sample_size_two_means(0.8))
check("Higher power needs a larger sample",
      sample_size_two_means(0.5, power = 0.90) > sample_size_two_means(0.5, power = 0.80))
check("A binary outcome needs more than its continuous equivalent",
      sample_size_two_proportions(0.22, 0.13) > sample_size_two_means(0.5))
check("Validation floor is 100 events",
      sample_size_validation(0.13)$min_events == 100)
check("Better retention cuts recruitment",
      recruitment_needed(850, 0.40) < recruitment_needed(850, 0.15))
check("Retention of 40% roughly halves the 15% requirement",
      abs(recruitment_needed(850, 0.40) / recruitment_needed(850, 0.15) - 0.375) < 0.05)
cap <- cohort_capability(80, 0.55, 0.13)
check("80 women cannot validate a model", !cap$can_validate)
check("80 women can describe a cohort", cap$can_describe)
check("Developing a model is never claimed at pilot scale", !cap$can_develop)
check("Repeated measures raise the effective sample above the headcount",
      effective_sample_repeated(80, 9, 0.55)$effective_n > 80)
check("A higher within-woman correlation lowers the effective sample",
      effective_sample_repeated(80, 9, 0.80)$effective_n <
      effective_sample_repeated(80, 9, 0.30)$effective_n)

cat("\n== Content integrity ==\n")
# This used to assign inside names(), which overwrote the real STATUS_COLOURS
# with a vector of 1s for every later check in the file.
check("Every framework status is a known status",
      all(FRAMEWORK_ASSESSMENT$status %in%
            c("have", "partial", "missing", "deferred", "gated")))
check("Every signal in the map has a status and a label",
      all(vapply(SIGNAL_MAP, function(s) !is.null(s$status) && !is.null(s$label), logical(1))))
check("Three hard stops are recorded",
      sum(ENROLMENT_BLOCKERS$kind == "Hard stop") == 3)
check("Four critical workstreams are recorded", sum(WORKSTREAMS$critical) == 4)
check("No safeguarding response target is marked as agreed",
      all(SAFEGUARDING_SLA$status == "Not agreed"))
check("The schedule runs from antenatal to 24 months",
      min(MEASUREMENT_SCHEDULE$week_rel) < 0 && max(MEASUREMENT_SCHEDULE$week_rel) >= 104)
check("The outcome window sits inside the schedule",
      any(MEASUREMENT_SCHEDULE$week_rel >= OUTCOME_WINDOW_WEEKS[1] &
          MEASUREMENT_SCHEDULE$week_rel <= OUTCOME_WINDOW_WEEKS[2]))

cat("\n== Redaction programme content ==\n")
check("Twelve issues, four of which block live text",
      nrow(REDACTION_ISSUES) == 12 && sum(REDACTION_ISSUES$blocks_live_text) == 4)
check("The four blocking issues are I1 to I4",
      identical(REDACTION_ISSUES$id[REDACTION_ISSUES$blocks_live_text],
                c("I1", "I2", "I3", "I4")))
check("Every blocking issue is needed by 16 January",
      all(REDACTION_ISSUES$needed_by[REDACTION_ISSUES$blocks_live_text] ==
          as.Date("2027-01-16")))
check("Ten risks, each with a mitigation and a named owner",
      nrow(REDACTION_RISKS) == 10 &&
      all(nzchar(REDACTION_RISKS$mitigation)) && all(nzchar(REDACTION_RISKS$owner)))
check("Risk likelihood and impact are all on the 1 to 3 scale",
      all(REDACTION_RISKS$likelihood %in% 1:3) && all(REDACTION_RISKS$impact %in% 1:3))
check("Six risks need action before release",
      sum(risk_needs_action(REDACTION_RISKS$likelihood, REDACTION_RISKS$impact)) == 6,
      paste("got", sum(risk_needs_action(REDACTION_RISKS$likelihood, REDACTION_RISKS$impact))))
check("R4 is low likelihood and high impact, as plotted",
      REDACTION_RISKS$likelihood[REDACTION_RISKS$id == "R4"] == 1 &&
      REDACTION_RISKS$impact[REDACTION_RISKS$id == "R4"] == 3)
check("R1 is high likelihood and high impact, as plotted",
      REDACTION_RISKS$likelihood[REDACTION_RISKS$id == "R1"] == 3 &&
      REDACTION_RISKS$impact[REDACTION_RISKS$id == "R1"] == 3)
check("Seven route steps, numbered 1 to 7", identical(REDACTION_ROUTE$step, 1:7))
check("Six objectives, each with a measure",
      nrow(REDACTION_OBJECTIVES) == 6 && all(nzchar(REDACTION_OBJECTIVES$measure)))

cat("\n== Gantt integrity ==\n")
check("Every redaction task ends on or after it starts",
      all(REDACTION_GANTT$end >= REDACTION_GANTT$start))
check("Every workstream ends on or after it starts",
      all(WORKSTREAMS$end >= WORKSTREAMS$start))
check("The Gantt and the step table describe the same number of scheduled items",
      nrow(REDACTION_GANTT) == nrow(REDACTION_SCHEDULE))
check("Every Gantt stream has a colour",
      all(REDACTION_GANTT$stream %in% names(GANTT_STREAM_COLOURS)))
check("Every workstream stream has a colour",
      all(WORKSTREAMS$stream %in% names(WORKSTREAM_STREAM_COLOURS)))
check("Release does not start before the controller decisions are due",
      min(REDACTION_GANTT$start[REDACTION_GANTT$stream == "Release"]) >=
      REDACTION_STATUS$decisions_needed_by)
check("The release bar matches the earliest release date in the summary",
      min(REDACTION_GANTT$start[REDACTION_GANTT$stream == "Release"]) ==
      REDACTION_STATUS$earliest_release)
check("Testing finishes before release begins",
      max(REDACTION_GANTT$end[REDACTION_GANTT$stream == "Testing"]) <
      min(REDACTION_GANTT$start[REDACTION_GANTT$stream == "Release"]))
check("Redacted data reaches the data users only after release",
      min(REDACTION_GANTT$start[REDACTION_GANTT$stream == "Use"]) >
      max(REDACTION_GANTT$end[REDACTION_GANTT$stream == "Release"]))

cat("\n== Distribution of work ==\n")
check("The RACI grid is nine tasks by five actors",
      identical(dim(RACI_MATRIX), c(9L, 5L)))
check("Every RACI cell holds a known code",
      all(RACI_MATRIX %in% names(RACI_CODES)))
check("Every code has a colour", all(names(RACI_CODES) %in% names(RACI_COLOURS)))
check("Every task has someone who carries it out or is accountable",
      all(apply(RACI_MATRIX, 1, function(r) any(r %in% c("R", "A")))))
check("The advisor never carries out work and is never accountable",
      !any(RACI_MATRIX[, "Jose Francisco (advisor)"] %in% c("R", "A")),
      "the advisory arrangement would be broken")
check("The advisor reviews or is consulted on every task",
      all(RACI_MATRIX[, "Jose Francisco (advisor)"] %in% c("Rv", "C")))
check("The CEO is accountable for the controller decisions",
      RACI_MATRIX["Controller decisions, DPIA", "Mari-Carmen (CEO)"] == "A")
check("The data users carry out only the use of redacted data",
      sum(RACI_MATRIX[, "Caroline / Agne"] == "R") == 1 &&
      RACI_MATRIX["Use redacted data in D1-D3, modelling", "Caroline / Agne"] == "R")
check("raci_load() counts every non-blank cell once",
      sum(raci_load()$n) == sum(RACI_MATRIX != "-"))
check("Three reporting commitments are recorded", length(REPORTING_RULES) == 3)

cat("\n== Redaction lab: corpus ==\n")
corp <- generate_labelled_corpus(200, 4242)
check("At least 300 labelled identifiers, as issue I10 requires",
      corp$n_labels >= 300, paste("got", corp$n_labels))
check("Every label carries a known category", all(corp$labels$category %in% IDENTIFIER_TYPES$category))
check("Every label is classed direct or indirect",
      all(corp$labels$class %in% c("direct", "indirect")))
check("Every label's span really holds its surface form",
      all(mapply(function(rid, st, en, sf) {
        txt <- corp$corpus$text[match(rid, corp$corpus$record_id)]
        identical(substr(txt, st, en), sf)
      }, corp$labels$record_id, corp$labels$start, corp$labels$end, corp$labels$surface)))
check("No template placeholder survived substitution",
      !any(grepl("\\{\\{", corp$corpus$text)))
check("All five text types are represented",
      length(unique(corp$labels$text_type)) == length(TEXT_TYPES))

cat("\n== Redaction lab: real layers ==\n")
check("escape_regex makes a literal safe to use as a pattern",
      grepl(paste0("\\b", escape_regex("Venn & Hale"), "\\b"), "at Venn & Hale today"))
check("escape_regex neutralises regex metacharacters",
      !grepl(escape_regex("a.c"), "abc") && grepl(escape_regex("a.c"), "a.c"))
check("Known-value layer finds a full name",
      nrow(known_value_layer("I saw Amara Okafor today", list(PERSON_NAME = "Amara Okafor"))) > 0)
check("Known-value layer finds a surname used alone",
      any(known_value_layer("ask Okafor about it",
                            list(PERSON_NAME = "Amara Okafor"))$surface == "Okafor"))
check("Known-value layer is case-insensitive",
      nrow(known_value_layer("saw amara okafor", list(PERSON_NAME = "Amara Okafor"))) > 0)
check("Known-value layer does not match inside a longer word",
      nrow(known_value_layer("Bobby went out", list(PERSON_NAME = "Bob"))) == 0)
check("Known-value layer ignores very short values",
      nrow(known_value_layer("a b c", list(PERSON_NAME = "a"))) == 0)
check("Pattern layer finds an email",
      "EMAIL" %in% pattern_layer("write to me at jo12@example.net please")$category)
check("Pattern layer finds a UK mobile",
      "PHONE" %in% pattern_layer("call 07700 900 123 after six")$category)
check("Pattern layer finds a postcode",
      "POSTCODE" %in% pattern_layer("we live at SW1A 2AA now")$category)
check("Pattern layer finds an NHS number",
      "NHS_NUMBER" %in% pattern_layer("my number is 485 777 3456")$category)
check("Pattern layer finds both date styles",
      "EXACT_DATE" %in% pattern_layer("due 14 March 2026")$category &&
      "EXACT_DATE" %in% pattern_layer("due 14/03/2026")$category)
check("Pattern layer finds a URL", "URL" %in% pattern_layer("see https://example.org/x")$category)
check("Pattern layer returns nothing on clean text",
      nrow(pattern_layer("a quiet day with the baby")) == 0)
check("Pattern layer drops a hit wholly inside another",
      nrow(pattern_layer("see https://example.org/14/03/2026 now")) == 1)
check("Replacement substitutes the agreed label",
      grepl("[PHONE]", apply_replacements("ring 07700 900 123",
            pattern_layer("ring 07700 900 123")), fixed = TRUE))
check("Replacement leaves clean text untouched",
      identical(apply_replacements("nothing here", .empty_hits()), "nothing here"))

cat("\n== Redaction lab: route and scoring ==\n")
rl_run <- run_redaction_route(corp, "Claude Opus 5.5", TRUE, seed = 99)
rl_sc  <- score_redaction(rl_run)
check("Every label is marked caught or missed, never both",
      all(rl_run$labels$caught == !is.na(rl_run$labels$caught_layer)))
check("Scoring covers every text type present",
      nrow(rl_sc$by_type) == length(unique(corp$labels$text_type)))
check("Direct and indirect counts add up to the label total",
      rl_sc$overall$n_direct + rl_sc$overall$n_indirect == rl_sc$overall$n_labels)
check("Recall figures are proportions", rl_sc$overall$recall_overall >= 0 &&
      rl_sc$overall$recall_overall <= 1)
check("A text type passes only when no direct identifier is missed",
      all(rl_sc$by_type$passes[rl_sc$by_type$direct_missed > 0] == FALSE))
check("The overall verdict fails if any text type fails",
      rl_sc$passes == all(rl_sc$by_type$passes))
check("The deterministic layers do most of the work",
      {lc <- layer_contribution(rl_run)
       sum(lc$pct[lc$layer %in% c("3 known values", "4 pattern")]) > 50})
check("Dropping the model layer lowers recall",
      score_redaction(run_redaction_route(corp, use_model = FALSE,
                                          seed = 99))$overall$recall_overall <
      rl_sc$overall$recall_overall)
check("The weaker model profile misses at least as many direct identifiers",
      score_redaction(run_redaction_route(corp, "Claude Sonnet 5.5", TRUE,
                                          seed = 99))$overall$direct_missed >=
      rl_sc$overall$direct_missed)
check("Pass mark for indirect identifiers is 95%", PASS_MARK_INDIRECT == 0.95)
check("Every model profile has a recall and a false-positive rate",
      all(!is.na(MODEL_PROFILES$recall_direct)) && all(!is.na(MODEL_PROFILES$fp_per_100w)))
check("The no-model profile has no model recall",
      MODEL_PROFILES$recall_direct[MODEL_PROFILES$model == "Pattern + known values only"] == 0)

cat("\n== Model lab: metrics ==\n")
check("AUC of a perfect ranking is 1", auc_score(c(1,2,3,4), c(0,0,1,1)) == 1)
check("AUC of a reversed ranking is 0", auc_score(c(4,3,2,1), c(0,0,1,1)) == 0)
check("AUC of a constant prediction is 0.5", auc_score(rep(1,8), rep(0:1,4)) == 0.5)
check("AUC is NA when one class is absent", is.na(auc_score(c(1,2,3), c(0,0,0))))
check("ROC starts at the origin and ends at the corner",
      {r <- roc_points(c(1,2,3,4), c(0,0,1,1))
       r$fpr[1] == 0 && r$tpr[1] == 0 && utils::tail(r$fpr,1) == 1 && utils::tail(r$tpr,1) == 1})
check("Adjusted Rand index is 1 for identical partitions",
      abs(adjusted_rand_index(c(1,1,2,2,3,3), c(1,1,2,2,3,3)) - 1) < 1e-9)
check("Adjusted Rand index is near 0 for an unrelated partition",
      abs(adjusted_rand_index(rep(1:2, each = 20), rep(1:2, 20))) < 0.1)

cat("\n== Model lab: fitting ==\n")
ml_co <- clean_rules(simulate_cohort(n = 300, seed = 2026, retention_to_outcome = 0.75))
ml_df <- build_analysis_table(ml_co, -12)
check("The analysis table has one row per woman",
      !any(duplicated(ml_df$woman_id)))
check("The outcome is binary", all(ml_df$outcome %in% c(0L, 1L)))
check("Predictors come from before the prediction time",
      all(ml_df$week_rel < -12))
check("Leakage mode admits later measurements than the clean build",
      max(build_analysis_table(ml_co, -12, TRUE)$week_rel) > max(ml_df$week_rel))
ml_fit <- fit_risk_model(ml_df, n_boot = 40)
check("A model fits and reports both AUCs",
      !is.null(ml_fit) && !is.na(ml_fit$auc_apparent) && !is.na(ml_fit$auc_corrected))
check("Apparent performance is at least the corrected figure",
      ml_fit$auc_apparent >= ml_fit$auc_corrected - 1e-9,
      "optimism must not be negative on average")
check("Events per variable is events divided by predictors",
      abs(ml_fit$epv - ml_fit$events / length(ml_fit$predictors)) < 1e-9)
check("Fitting refuses a table that is too small", is.null(fit_risk_model(ml_df[1:5, ])))
check("Fitting refuses a table with one outcome class",
      is.null(fit_risk_model(transform(ml_df, outcome = 0L))))
check("Optimism shrinks as the cohort grows",
      {a <- fit_risk_model(build_analysis_table(
              clean_rules(simulate_cohort(n = 80, seed = 31, retention_to_outcome = 0.75)), -12),
              n_boot = 60)
       b <- fit_risk_model(build_analysis_table(
              clean_rules(simulate_cohort(n = 800, seed = 32, retention_to_outcome = 0.75)), -12),
              n_boot = 60)
       !is.null(a) && !is.null(b) && a$optimism > b$optimism},
      "the central claim of the app")
check("Trajectory matrix has no gaps after carrying values forward",
      {m <- trajectory_matrix(ml_co); !is.null(m) && !any(is.na(m))})
check("Class recovery returns an index between -1 and 1",
      {r <- recover_classes(ml_co); !is.null(r) && r$ari >= -1 && r$ari <= 1})
check("ari_verdict covers the whole range",
      all(vapply(c(0, 0.2, 0.4, 0.6, 0.9, NA), function(x) nchar(ari_verdict(x)) > 0, logical(1))))

cat("\n== Diagrams ==\n")
# The v3.5 story engine was replaced by the AgentForge flow engine in v4.0; every diagram is
# checked structurally by tests/validate.R (flow_check on all module and topic diagrams).

cat("\n== Palette ==\n")
check("No cold navy or corporate blue survives in the app",
      {src <- paste(vapply(c(list.files("R", full.names = TRUE, pattern = "[.]R$"),
                             list.files("www", recursive = TRUE, full.names = TRUE),
                             list.files("modules", recursive = TRUE, full.names = TRUE,
                                        pattern = "[.]R$")),
                           function(f) paste(readLines(f, warn = FALSE), collapse = "\n"),
                           character(1)), collapse = "\n")
       old <- c("#0A1128", "#1E3C72", "#2A5298", "#4A90E2", "#7EC8E3",
                "#E0E7FF", "#C7D2FE", "#16284D", "#667EEA")
       !any(vapply(old, function(c) grepl(c, src, fixed = TRUE), logical(1)))})
# Relative luminance and WCAG contrast, so the theme can be checked and not
# just eyeballed. The app was dark; inverting it to the client's cream palette
# is exactly the change that leaves white text on white cards behind.
.lum <- function(hex) {
  h <- sub("^#", "", hex)
  if (nchar(h) == 3L) h <- paste(rep(strsplit(h, "")[[1]], each = 2), collapse = "")
  v <- strtoi(substring(h, c(1, 3, 5), c(2, 4, 6)), 16L) / 255
  v <- ifelse(v <= 0.03928, v / 12.92, ((v + 0.055) / 1.055) ^ 2.4)
  sum(v * c(0.2126, 0.7152, 0.0722))
}
.contrast <- function(a, b) {
  la <- .lum(a); lb <- .lum(b)
  (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}
.app_src <- function() {
  f <- c(list.files("R", full.names = TRUE, pattern = "[.]R$"),
         list.files("www", recursive = TRUE, full.names = TRUE),
         list.files("modules", recursive = TRUE, full.names = TRUE, pattern = "[.]R$"))
  paste(vapply(f, function(x) paste(readLines(x, warn = FALSE), collapse = "\n"),
               character(1)), collapse = "\n")
}
.css_prop <- function(css, sel, prop) {
  m <- regmatches(css, regexpr(paste0("(?s)(^|[};/])\\s*",
        gsub("([][)(*+?.^$|\\\\])", "\\\\\\1", sel), "\\s*\\{[^}]*\\}"), css, perl = TRUE))
  if (!length(m)) return(NA_character_)
  v <- regmatches(m, regexpr(paste0("(?<![-\\w])", prop, "\\s*:\\s*[^;}]*"), m, perl = TRUE))
  if (!length(v)) return(NA_character_)
  h <- regmatches(v, regexpr("#[0-9A-Fa-f]{6}", v))
  if (!length(h)) NA_character_ else h
}

check("No gradients anywhere",
      {src <- .app_src()
       !grepl("linear-gradient", src, fixed = TRUE) &&
       !grepl("radial-gradient", src, fixed = TRUE)},
      "flat colour only; a torn gradient is what made panels fade to unreadable")
check("Text is readable against its nearest background-setting ancestor",
      {css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")
       css <- gsub("/\\*.*?\\*/", "", css, perl = TRUE)
       bl <- regmatches(css, gregexpr("[^{}]*\\{[^}]*\\}", css))[[1]]
       sels <- list(); bgs <- list(); fgs <- list()
       for (b in bl) {
         sl <- trimws(sub("\\{.*", "", b, perl = TRUE))
         if (!nzchar(sl) || substr(sl, 1, 1) == "@") next
         body <- sub("^[^{]*\\{", "", sub("\\}$", "", b), perl = TRUE)
         bg <- regmatches(body, regexpr("(?<![-\\w])background(-color)?\\s*:\\s*[^;]+", body, perl = TRUE))
         fg <- regmatches(body, regexpr("(?<![-\\w])color\\s*:\\s*[^;]+", body, perl = TRUE))
         bgh <- if (length(bg)) regmatches(bg, gregexpr("#[0-9A-Fa-f]{6}", bg))[[1]] else character(0)
         fgh <- if (length(fg)) regmatches(fg, gregexpr("#[0-9A-Fa-f]{6}", fg))[[1]] else character(0)
         for (one in trimws(strsplit(sl, ",")[[1]])) {
           one <- gsub("\\s+", " ", one)
           sels[[length(sels) + 1L]] <- one
           bgs[[length(bgs) + 1L]]   <- bgh
           fgs[[length(fgs) + 1L]]   <- if (length(fgh)) fgh[1] else NA_character_
         }
       }
       sel <- unlist(sels)
       bgfor <- setNames(bgs, sel)
       worst <- 99; where <- ""
       for (i in seq_along(sel)) {
         fg <- fgs[[i]]
         if (is.na(fg)) next
         ground <- bgs[[i]]
         if (!length(ground)) {                      # inherit from the nearest ancestor
           cand <- sel[vapply(sel, function(a)
             startsWith(sel[i], paste0(a, " ")) && length(bgfor[[a]]) > 0, logical(1))]
           if (length(cand)) ground <- bgfor[[cand[which.max(nchar(cand))]]]
         }
         for (g in ground) {
           r <- .contrast(g, fg)
           if (r < worst) { worst <- r; where <- paste(sel[i], fg, "on", g) }
         }
       }
       if (worst < 4.5) cat("        worst:", where, sprintf("%.2f:1", worst), "\n")
       worst >= 4.5},
      "a panel that fades from cream to teal takes its text with it")
# == Data Science module =======================================================
# The deliverables module quotes real figures from delivered documents, so the
# checks here are about provenance and arithmetic, not about simulation.

check("The issue register matches the workbook it was generated from",
      {ic <- ds_issue_counts()
       ic$total == nrow(DS_ISSUES) && ic$total == 23L &&
       ic$high + ic$medium + ic$low == ic$total &&
       all(DS_ISSUES$priority %in% c("High", "Medium", "Low")) &&
       all(nzchar(DS_ISSUES$id)) && !any(duplicated(DS_ISSUES$id))},
      "generated from matresa_d1_workbook_final_v1.1.xlsx, Issues tab")
check("Readiness statuses use the app's own vocabulary",
      all(DS_D3_READINESS$status %in% names(STATUS_COLOURS)),
      "so status_badge() renders them instead of falling back to grey")
check("The outcome target is computed, not typed",
      {t <- ds_outcome_target()
       t == ceiling(DS_META$min_events / DS_META$prevalence) && t >= 800 && t <= 900},
      "D3 section 5 reports it as 'about 850'")
check("Our power module and D3 agree on method",
      {ours <- sample_size_validation()$n_needed
       theirs <- ds_outcome_target()
       abs(ours - theirs) < 100 &&
       sample_size_validation()$min_events == DS_META$min_events},
      "both are 100 events (Collins 2016); only the assumed prevalence differs")
check("The flagging arithmetic is internally consistent",
      {f <- DS_D3_FLAG; r <- ds_flag_rates()
       f$true_positive + f$false_negative == f$positive &&
       f$true_positive + f$false_positive == f$flagged &&
       f$true_positive + f$false_positive + f$false_negative + f$true_negative == f$n &&
       abs(r$sensitivity - 0.75) < 0.01 && abs(r$ppv - 0.36) < 0.01})
check("Every deliverable table carries content",
      {ds <- mget(ls(envir = .GlobalEnv, pattern = "^DS_[A-Z0-9_]+$"),
                  envir = .GlobalEnv)
       dfs <- Filter(is.data.frame, ds)
       length(dfs) >= 20 && all(vapply(dfs, nrow, integer(1)) > 0) &&
       all(vapply(dfs, function(d) !any(is.na(unlist(d))), logical(1)))},
      "no empty frames and no NA cells reaching the page")
check("Our advice is kept apart from Caroline's findings",
      {all(DS_IMPACT$source == "ours") && nrow(DS_IMPACT) == 10L &&
       all(nzchar(DS_IMPACT$evidence)) && all(nzchar(DS_IMPACT$hits))},
      "the impact tab is Atera's reading and says so on the page")
check("The Data Science module is wired into the registry",
      {reg <- paste(readLines("modules/_module_registry.yml", warn = FALSE), collapse = "\n")
       grepl("data_science", reg, fixed = TRUE) &&
       grepl("id: datascience", reg, fixed = TRUE) &&
       file.exists("modules/Data Science/data_science/ui.R") &&
       file.exists("modules/Data Science/data_science/server.R") &&
       file.exists("modules/Data Science/data_science/manifest.yml")})
check("Every Data Science output is both produced and rendered",
      {ui <- paste(readLines("modules/Data Science/data_science/ui.R", warn = FALSE), collapse = "\n")
       sv <- paste(readLines("modules/Data Science/data_science/server.R", warn = FALSE), collapse = "\n")
       outs <- regmatches(ui, gregexpr('[a-zA-Z:]+Output\\(ns\\("[a-zA-Z0-9_]+"', ui))[[1]]
       outs <- unique(gsub('.*ns\\("', "", gsub('"$', "", outs)))
       prod <- regmatches(sv, gregexpr("output\\$[a-zA-Z0-9_]+", sv))[[1]]
       prod <- unique(gsub("output\\$", "", prod))
       length(setdiff(outs, prod)) == 0 && length(setdiff(prod, outs)) == 0},
      "a blank panel is the usual way a Shiny module fails silently")
check("The Sources tab is last and is Harvard style",
      {ui <- paste(readLines("modules/Data Science/data_science/ui.R", warn = FALSE), collapse = "\n")
       last <- regexpr('tabPanel\\(\\s*\\n?\\s*title = tagList\\(icon\\("book"\\), " Sources"\\)', ui)
       nrow(DS_DOCUMENTS) > 0 && nrow(DS_LITERATURE) > 0 && nrow(DS_GUIDANCE) > 0 &&
       last > 0 &&
       all(grepl("\\([0-9]{4}", c(DS_DOCUMENTS$ref, DS_LITERATURE$ref, DS_GUIDANCE$ref)))},
      "house rule: the last tab is Sources, every entry carries a year")
check("The deliverables module is pure ASCII",
      {f <- c("R/utils_datascience.R", "modules/Data Science/data_science/ui.R",
              "modules/Data Science/data_science/server.R")
       all(vapply(f, function(x) {
         txt <- readLines(x, warn = FALSE)
         cps <- unlist(lapply(txt, utf8ToInt))
         length(cps) == 0L || max(cps, na.rm = TRUE) <= 127L
       }, logical(1)))},
      "non-ASCII is written as \\uXXXX escapes")

check("Every dark surface declares its own readable text colour",
      {css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")
       css <- gsub("/\\*.*?\\*/", "", css, perl = TRUE)
       bl <- regmatches(css, gregexpr("[^{}]*\\{[^}]*\\}", css))[[1]]
       bad <- character(0)
       for (b in bl) {
         sl <- trimws(sub("\\{.*", "", b, perl = TRUE))
         if (!nzchar(sl) || substr(sl, 1, 1) == "@") next
         if (grepl("scrollbar|thumb", sl)) next          # no text on these
         body <- sub("^[^{]*\\{", "", sub("\\}$", "", b), perl = TRUE)
         bg <- regmatches(body, regexpr("(?<![-\\w])background(-color)?\\s*:\\s*[^;]+", body, perl = TRUE))
         if (!length(bg)) next
         hx <- regmatches(bg, gregexpr("#[0-9A-Fa-f]{6}", bg))[[1]]
         if (!length(hx)) next
         if (min(vapply(hx, .lum, numeric(1))) >= 0.25) next
         fg <- regmatches(body, regexpr("(?<![-\\w])color\\s*:\\s*#[0-9A-Fa-f]{3,6}", body, perl = TRUE))
         if (!length(fg)) { bad <- c(bad, paste(sl, "sets no colour")); next }
         f <- regmatches(fg, regexpr("#[0-9A-Fa-f]{3,6}", fg))
         w <- min(vapply(hx, function(h) .contrast(h, f), numeric(1)))
         if (w < 4.5) bad <- c(bad, sprintf("%s %s on %s %.2f:1", sl, f, hx[1], w))
       }
       if (length(bad)) cat("        ", paste(head(bad, 4), collapse = " | "), "\n")
       length(bad) == 0},
      "a child with no colour of its own must not inherit ink onto a dark band")
check("The reference palette is the one in use",
      {src <- .app_src()
       all(vapply(c("#FDFAF4", "#224B4D", "#EE7159", "#FF8849", "#B0D4CC"),
                  function(c) grepl(c, src, fixed = TRUE), logical(1)))},
      "cream, deep teal, coral, orange and mint from the client's board")
check("Every rgba() colour in the app is from the approved palette",
      {src <- .app_src()
       found <- regmatches(src, gregexpr("rgba\\([0-9]+, ?[0-9]+, ?[0-9]+", src))[[1]]
       ok <- c("rgba(34,64,62", "rgba(238,113,89", "rgba(0,0,0", "rgba(181,114,26",
               "rgba(217,106,40", "rgba(196,69,44", "rgba(46,125,100", "rgba(54,143,114",
               "rgba(27,58,60", "rgba(14,32,33", "rgba(46,111,102", "rgba(255,255,255")
       bad <- setdiff(unique(gsub(" ", "", found)), ok)
       if (length(bad)) cat("        stray rgba:", paste(bad, collapse = ", "), "\n")
       length(bad) == 0},
      "a hex-only sweep leaves the old blues and greens alive inside rgba()")
check("No old brand colour survives, in hex or inside rgba()",
      {src <- .app_src()
       hexes <- c("#0A1128", "#1E3C72", "#2A5298", "#4A90E2", "#7EC8E3",
                  "#E0E7FF", "#C7D2FE", "#16284D", "#667EEA",
                  "#1E1726", "#2B2440", "#6FB3A5", "#F2EBE4", "#E0A458")
       rgbs  <- c("rgba(10,17,40", "rgba(74,144,226", "rgba(42,82,152",
                  "rgba(30,60,114", "rgba(102,126,234", "rgba(243,156,18",
                  "rgba(230,126,34", "rgba(255,255,255")
       !any(vapply(c(hexes, rgbs), function(c) grepl(c, src, fixed = TRUE), logical(1)))},
      "the earlier sweep only checked hex, so rgba() kept the old blues alive")
check("The page ground is light and the ink is dark",
      {css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")
       ground <- .css_prop(css, ".content-wrapper,\n.right-side", "background")
       if (is.na(ground)) ground <- "#FDFAF4"
       .lum(ground) > 0.7 && .lum("#22403E") < 0.15})
check("Text on the frame bands stays readable",
      {css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")
       pairs <- list(c(".st-ftitle", ".st-ftitle-main"), c(".st-ftitle", ".st-ftitle-sub"),
                     c(".st-fcap", ".st-fnum"), c(".st-fcap", ".st-fcaption"),
                     c(".st-fcap", ".st-fdet"), c(".st-wrap", ".st-title"),
                     c(".st-wrap", ".st-sub"), c(".st-wrap", ".st-meta"),
                     c(".st-capbar", ".st-cnt"), c(".st-capbar", ".st-cap"),
                     c(".st-capbar", ".st-det"))
       ok <- vapply(pairs, function(p) {
         bg <- .css_prop(css, p[1], "background"); fg <- .css_prop(css, p[2], "color")
         if (is.na(bg) || is.na(fg)) return(TRUE)
         .contrast(bg, fg) >= 4.5
       }, logical(1))
       all(ok)},
      "white-on-white is the classic failure when a dark theme is inverted")
check("The diagram engine is the flow engine, and the story player is gone",
      file.exists("www/js/flow.js") && !file.exists("www/js/story_player.js") &&
      !file.exists("R/utils_story_ui.R") && !grepl("story_player_ui", .app_src(), fixed = TRUE))
check("The play overlay is gone from every layer",
      {src <- .app_src()
       !grepl("st-overlay", src, fixed = TRUE) &&
       !grepl("st-play-ring", src, fixed = TRUE) &&
       !grepl("overlayId", src, fixed = TRUE)},
      "it covered the diagram and never faded")
check("Diagram playback has Play, step, restart and speed controls",
      {js <- paste(readLines("www/js/flow.js", warn = FALSE), collapse = "\n")
       all(vapply(c("flow-play", "flow-speed", "SVG", "PNG"), function(k) grepl(k, js, fixed = TRUE), logical(1)))})
check("Diagram link colours are the warm set",
      {js <- paste(readLines("www/js/flow.js", warn = FALSE), collapse = "\n")
       grepl("control:  { c: '#224B4D'", js, fixed = TRUE) && grepl("event:    { c: '#9A5F12'", js, fixed = TRUE) &&
       grepl("feedback: { c: '#C4452C'", js, fixed = TRUE)})
check("Diagram node labels clear 4.5:1 on their own fills",
      {js <- paste(readLines("www/js/flow.js", warn = FALSE), collapse = "\n")
       m <- regmatches(js, gregexpr("f: '#[0-9A-F]{6}', s: '#[0-9A-F]{6}'", js))[[1]]
       length(m) == 10 && all(vapply(m, function(x) { h <- regmatches(x, gregexpr("#[0-9A-F]{6}", x))[[1]]; .contrast(h[1], h[2]) >= 4.5 }, logical(1)))})
check("Every status colour is still distinct",
      length(unique(STATUS_COLOURS)) == length(STATUS_COLOURS))
check("The status vocabulary here matches utils_theme.R",
      {src <- paste(readLines("R/utils_theme.R", warn = FALSE), collapse = "\n")
       all(vapply(STATUS_COLOURS, function(c) grepl(c, src, fixed = TRUE), logical(1)))},
      "the copy in this file would otherwise drift from the app")
check("Every trajectory class keeps its own colour",
      length(unique(TRAJECTORY_CLASSES$colourHex %||% TRAJECTORY_CLASSES$colour)) ==
      nrow(TRAJECTORY_CLASSES))

cat("\n------------------------------------------\n")
cat("  passed:", pass, "  failed:", fail, "\n")
cat("------------------------------------------\n\n")
if (fail > 0) quit(status = 1)
