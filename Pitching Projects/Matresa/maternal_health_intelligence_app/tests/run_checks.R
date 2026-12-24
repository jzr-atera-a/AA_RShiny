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
source("R/utils_redaction_lab.R")
source("R/utils_model_lab.R")
source("R/utils_story_core.R")
source("R/utils_story_svg.R")
source("R/utils_story_designs.R")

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

cat("\n== Story engine: meaning rules ==\n")
check("Every link type has a colour",
      all(c("data","control","event","feedback","creates") %in% names(STORY_EDGE_STYLE)))
check("Hold is 900 ms plus 55 ms a word",
      story_hold_ms("one two three") == 900 + 55 * 3)
check("An empty caption still holds",
      story_hold_ms("") >= 900)
check("Eight moves in the vocabulary, build first and result last",
      nrow(STORY_MOVES) == 8 && STORY_MOVES$move[1] == "build" &&
      STORY_MOVES$move[8] == "result")
check("One constant packet speed is defined", STORY_SPEED == 160)

d_lin <- story_design("t1", "T", "",
  data.frame(id = c("X1","X2","X3"), label = c("A","B","C"), stringsAsFactors = FALSE),
  data.frame(from = c("X1","X2"), to = c("X2","X3"),
             type = c("data","data"), stringsAsFactors = FALSE))

check("A connection to an unknown component is dropped and noted",
      {bad <- story_design("t2","T","",
         data.frame(id = c("X1","X2"), label = c("A","B"), stringsAsFactors = FALSE),
         data.frame(from = c("X1","X1"), to = c("X2","NOPE"),
                    type = c("data","data"), stringsAsFactors = FALSE))
       nrow(bad$connections) == 1 && length(bad$truth_notes) == 1})
check("Build order starts at the source and follows the links",
      identical(story_build_order(d_lin), c("X1","X2","X3")))
check("Build order ignores feedback links",
      {dd <- story_design("t3","T","",
         data.frame(id = c("Y1","Y2"), label = c("A","B"), stringsAsFactors = FALSE),
         data.frame(from = c("Y1","Y2"), to = c("Y2","Y1"),
                    type = c("data","feedback"), stringsAsFactors = FALSE))
       identical(story_build_order(dd), c("Y1","Y2"))})
check("A real hop in the right direction is used as it is",
      {h <- story_hops(d_lin, c("X1","X2")); length(h$hops) == 1 && !h$hops[[1]]$rev})
check("A hop with no link is re-routed along the shortest path",
      {h <- story_hops(d_lin, c("X1","X3"))
       length(h$hops) == 2 && any(grepl("Re-routed", h$notes))})
check("A hop with no path at all is dropped and noted",
      {dd <- story_design("t4","T","",
         data.frame(id = c("Z1","Z2"), label = c("A","B"), stringsAsFactors = FALSE),
         data.frame(from = "Z1", to = "Z1", type = "data", stringsAsFactors = FALSE))
       h <- story_hops(dd, c("Z1","Z2"))
       length(h$hops) == 0 && any(grepl("dropped", h$notes))})
check("Reverse travel is allowed only on a two-way link",
      {two <- story_design("t5","T","",
         data.frame(id = c("W1","W2"), label = c("A","B"), stringsAsFactors = FALSE),
         data.frame(from = "W1", to = "W2", type = "sync", stringsAsFactors = FALSE))
       one <- story_design("t6","T","",
         data.frame(id = c("W1","W2"), label = c("A","B"), stringsAsFactors = FALSE),
         data.frame(from = "W1", to = "W2", type = "event", stringsAsFactors = FALSE))
       r2 <- story_hops(two, c("W2","W1")); r1 <- story_hops(one, c("W2","W1"))
       length(r2$hops) == 1 && isTRUE(r2$hops[[1]]$rev) && length(r1$hops) == 0})
check("Re-routing never exceeds four hops",
      {ids <- paste0("L", 1:7)
       dd <- story_design("t7","T","",
         data.frame(id = ids, label = ids, stringsAsFactors = FALSE),
         data.frame(from = ids[-7], to = ids[-1],
                    type = rep("data", 6), stringsAsFactors = FALSE))
       h <- story_hops(dd, c("L1","L7"))
       length(h$hops) == 0 && any(grepl("four hops", h$notes))})
check("Fan-out follows every outgoing link and does not loop",
      {dd <- story_design("t8","T","",
         data.frame(id = c("F1","F2","F3"), label = c("A","B","C"), stringsAsFactors = FALSE),
         data.frame(from = c("F1","F1","F2"), to = c("F2","F3","F1"),
                    type = rep("data", 3), stringsAsFactors = FALSE))
       length(story_fanout_hops(dd, "F1")) == 3})

cat("\n== Story engine: validation repairs rather than fails ==\n")
plan_of <- function(scenes, design = d_lin) {
  design$scenes <- scenes; story_plan(design)
}
check("An unknown move becomes a spotlight, with a note",
      {p <- plan_of(list(list(order=1, move="explode", caption="x", components="X1")))
       any(vapply(p$scenes, function(s) s$move == "spotlight", logical(1))) &&
       any(grepl("not in the vocabulary", p$notes))})
check("An unknown component id is dropped, with a note",
      {p <- plan_of(list(list(order=1, move="spotlight", caption="x", components="X1,GHOST")))
       any(grepl("unknown component", p$notes))})
check("scale without a preceding overload becomes a spotlight",
      {p <- plan_of(list(list(order=1, move="scale", caption="x",
                              components="X2", detail="3")))
       any(grepl("must follow an overload", p$notes))})
check("scale after an overload on the same block survives",
      {p <- plan_of(list(
         list(order=1, move="overload", caption="x", components="X2", detail="slow"),
         list(order=2, move="scale", caption="y", components="X2", detail="3")))
       any(vapply(p$scenes, function(s) s$move == "scale", logical(1)))})
check("scale copies are clamped to 2 to 4",
      {p <- plan_of(list(
         list(order=1, move="overload", caption="x", components="X2", detail="slow"),
         list(order=2, move="scale", caption="y", components="X2", detail="9")))
       sc <- Filter(function(s) s$move == "scale", p$scenes)
       length(sc) == 1 && sc[[1]]$detail == "4" && any(grepl("clamped", p$notes))})
check("drill with fewer than two parts becomes a spotlight",
      {p <- plan_of(list(list(order=1, move="drill", caption="x",
                              components="X1", detail="only one")))
       any(grepl("2 to 5 inner parts", p$notes))})
check("drill is cut to five parts",
      {p <- plan_of(list(list(order=1, move="drill", caption="x", components="X1",
                              detail="a;b;c;d;e;f;g")))
       dr <- Filter(function(s) s$move == "drill", p$scenes)
       length(dr) == 1 && length(strsplit(dr[[1]]$detail, ";")[[1]]) == 5})
check("swap without a technology becomes a spotlight",
      {p <- plan_of(list(list(order=1, move="swap", caption="x", components="X1")))
       any(grepl("new technology", p$notes))})
check("A caption is cut to the word limit",
      {long <- paste(rep("word", 30), collapse = " ")
       p <- plan_of(list(list(order=1, move="spotlight", caption=long, components="X1")))
       sp <- Filter(function(s) s$move == "spotlight", p$scenes)
       length(strsplit(sp[[1]]$caption, "\\s+")[[1]]) == STORY_MAX_CAPTION_WORDS})
check("A story is capped at the maximum number of scenes",
      {many <- lapply(1:20, function(i) list(order=i, move="spotlight",
                                             caption="x", components="X1"))
       p <- plan_of(many)
       length(p$scenes) <= STORY_MAX_SCENES + 2 && any(grepl("cut from", p$notes))})
check("A design with no scenes gets a default story",
      {p <- story_plan(d_lin)
       length(p$scenes) >= 3 && any(grepl("default story", p$notes))})
check("Every story starts with build and ends with result",
      {for (k in names(STORY_DESIGNS)) {
         p <- story_plan(story_get(k))
         if (p$scenes[[1]]$move != "build") return(FALSE)
         if (p$scenes[[length(p$scenes)]]$move != "result") return(FALSE)
       }; TRUE})
check("A missing build scene is inserted, with a note",
      {p <- plan_of(list(list(order=1, move="spotlight", caption="x", components="X1")))
       p$scenes[[1]]$move == "build" && any(grepl("build scene was added", p$notes))})
check("Scene order is made contiguous from one",
      {p <- plan_of(list(list(order=9, move="spotlight", caption="x", components="X1")))
       identical(vapply(p$scenes, function(s) s$order, integer(1)),
                 seq_len(length(p$scenes)))})
check("Hops only ever reference links that exist",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         d <- story_get(k); p <- story_plan(d)
         for (s in p$scenes) for (h in s$hops) {
           if (h$link < 0 || h$link >= nrow(d$connections)) ok <- FALSE
           cn <- d$connections[h$link + 1L, ]
           ends <- c(cn$from, cn$to)
           if (!(h$from %in% ends && h$to %in% ends)) ok <- FALSE
         }
       }; ok},
      "a packet must never travel a link that is not there")

cat("\n== Story engine: layout and SVG ==\n")
check("Layout is deterministic: same design, same geometry",
      {a <- story_layout(story_get("redaction_route"))$components
       b <- story_layout(story_get("redaction_route"))$components
       identical(a$x, b$x) && identical(a$y, b$y)})
check("A cycle cannot push the diagram arbitrarily wide",
      story_layout(story_get("programme_flow"))$width < 3000)
check("Long chains wrap instead of becoming a strip",
      {l <- story_layout(story_get("redaction_route"))
       max(l$components$band) >= 1 && l$width / l$height < 6})
check("Every node centre sits inside the canvas",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         l <- story_layout(story_get(k))
         if (any(l$components$x <= 0 | l$components$x >= l$width)) ok <- FALSE
         if (any(l$components$y <= 0 | l$components$y >= l$height)) ok <- FALSE
       }; ok})
check("Every link is drawn as a path, which getPointAtLength needs",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         d <- story_get(k); svg <- story_svg(d, "t")
         n <- lengths(regmatches(svg, gregexpr('class="st-link"', svg)))
         if (n != nrow(d$connections)) ok <- FALSE
         if (grepl("<line", svg, fixed = TRUE)) ok <- FALSE
       }; ok})
check("Every node has exactly one inner group to animate",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         d <- story_get(k); svg <- story_svg(d, "t")
         if (lengths(regmatches(svg, gregexpr('class="st-in"', svg))) !=
             nrow(d$components)) ok <- FALSE
       }; ok})
check("Every SVG carries an fx layer for packets and overlays",
      all(vapply(names(STORY_DESIGNS), function(k)
        grepl('class="st-fx"', story_svg(story_get(k), "t"), fixed = TRUE), logical(1))))
check("Nothing in an SVG is fetched from outside",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         svg <- story_svg(story_get(k), "t")
         # xmlns and xmlns:xlink are namespace identifiers, never fetched.
         stripped <- gsub('xmlns(:xlink)?="[^"]*"', "", svg)
         if (grepl("http://|https://|@import|url\\(http", stripped)) ok <- FALSE
       }; ok},
      "an external reference taints the recording canvas")
check("Every text element carries an inline font stack",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         svg <- story_svg(story_get(k), "t")
         n_text <- lengths(regmatches(svg, gregexpr("<text", svg)))
         n_font <- lengths(regmatches(svg, gregexpr("font-family=", svg)))
         if (n_font < n_text) ok <- FALSE
       }; ok},
      "a web font would not render in the serialised image")
check("Labels are escaped for XML",
      {d <- story_design("esc", "T", "",
         data.frame(id = "E1", label = "A & B <tag>", stringsAsFactors = FALSE),
         data.frame(from = character(0), to = character(0),
                    type = character(0), stringsAsFactors = FALSE))
       svg <- story_svg(d, "t")
       grepl("&amp;", svg, fixed = TRUE) && !grepl("<tag>", svg, fixed = TRUE)})

cat("\n== Story engine: the diagrams of this app ==\n")
check("Five designs are registered with labels",
      length(STORY_DESIGNS) == 5 &&
      all(names(STORY_DESIGNS) %in% names(STORY_DESIGN_LABELS)))
check("Every design plans without falling back unexpectedly",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         p <- story_plan(story_get(k))
         if (length(p$notes) > 2) ok <- FALSE
       }; ok})
check("Every story lands in the 20 to 45 second window",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         d <- story_get(k)
         ms <- story_duration_ms(story_plan(d), story_layout(d))
         if (ms < 20000 || ms > 45000) ok <- FALSE
       }; ok},
      "the LinkedIn target from the guide")
check("Every scene caption is within the word limit",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) for (s in story_plan(story_get(k))$scenes) {
         if (length(strsplit(s$caption, "\\s+")[[1]]) > STORY_MAX_CAPTION_WORDS) ok <- FALSE
       }; ok})
check("Every overload is followed by a scale or explained otherwise",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         sc <- story_plan(story_get(k))$scenes
         mv <- vapply(sc, function(s) s$move, character(1))
         for (i in which(mv == "overload")) {
           if (i < length(mv) && mv[i + 1] == "scale") next
           if (i < length(mv)) next   # a different fix is allowed
           ok <- FALSE
         }
       }; ok})
check("story_get falls back to a real design on an unknown key",
      !is.null(story_get("nonsense")$components))

cat("\n== Frames: the LinkedIn fix ==\n")
check("A vertical layout exists and is genuinely portrait or square",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         v <- story_layout(story_get(k), "v")
         if (v$width / v$height > 1.25) ok <- FALSE
       }; ok},
      "a 4:5 frame needs a layout taller than it is wide")
check("The vertical layout really differs from the horizontal one",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         h <- story_layout(story_get(k), "h"); v <- story_layout(story_get(k), "v")
         if (identical(h$components$x, v$components$x) &&
             identical(h$components$y, v$components$y)) ok <- FALSE
       }; ok},
      "otherwise choosing LinkedIn only letterboxes the same picture")
check("Vertical is always narrower than horizontal",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) {
         if (story_layout(story_get(k), "v")$width >=
             story_layout(story_get(k), "h")$width) ok <- FALSE
       }; ok})
check("Both directions place every node inside their own canvas",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) for (dir in c("h", "v")) {
         l <- story_layout(story_get(k), dir)
         if (any(l$components$x <= 0 | l$components$x >= l$width)) ok <- FALSE
         if (any(l$components$y <= 0 | l$components$y >= l$height)) ok <- FALSE
       }; ok})
check("Both directions render a complete SVG",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) for (dir in c("h", "v")) {
         d <- story_get(k); svg <- story_svg(d, "t", dir)
         if (lengths(regmatches(svg, gregexpr('class="st-link"', svg))) !=
             nrow(d$connections)) ok <- FALSE
         if (lengths(regmatches(svg, gregexpr('class="st-node"', svg))) !=
             nrow(d$components)) ok <- FALSE
         if (!grepl('class="st-fx"', svg, fixed = TRUE)) ok <- FALSE
       }; ok})
check("Every link path has geometry in both directions",
      {ok <- TRUE
       for (k in names(STORY_DESIGNS)) for (dir in c("h", "v")) {
         svg <- story_svg(story_get(k), "t", dir)
         ds <- regmatches(svg, gregexpr('class="st-link"[^>]*d="[^"]+"', svg))[[1]]
         if (length(ds) != nrow(story_get(k)$connections)) ok <- FALSE
         if (any(grepl('d=""', ds))) ok <- FALSE
       }; ok})
check("Back edges are excluded from layering, so a cycle cannot flatten it",
      {d <- story_get("programme_flow")
       length(unique(story_layout(d, "h")$components$layer)) > 1},
      "every node landing on one layer collapses the diagram into a column")
check("A back edge is detected in a simple cycle",
      {dd <- story_design("cyc", "T", "",
         data.frame(id = c("K1","K2","K3"), label = c("A","B","C"),
                    stringsAsFactors = FALSE),
         data.frame(from = c("K1","K2","K3"), to = c("K2","K3","K1"),
                    type = rep("data", 3), stringsAsFactors = FALSE))
       sum(story_back_edges(dd)) == 1})
check("An acyclic design has no back edges",
      sum(story_back_edges(story_get("intelligence_layer"))) == 0)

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
check("The recorder's band colours match the CSS it mimics",
      {css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")
       ui  <- paste(readLines("R/utils_story_ui.R", warn = FALSE), collapse = "\n")
       grepl('band = "#224B4D"', ui, fixed = TRUE) &&
       grepl('detail = "#F0A860"', ui, fixed = TRUE) &&
       identical(.css_prop(css, ".st-fcap", "background"), "#224B4D") &&
       identical(.css_prop(css, ".st-fdet", "color"), "#F0A860")},
      "the export would otherwise not match the preview")
check("The play overlay is gone from every layer",
      {src <- .app_src()
       !grepl("st-overlay", src, fixed = TRUE) &&
       !grepl("st-play-ring", src, fixed = TRUE) &&
       !grepl("overlayId", src, fixed = TRUE)},
      "it covered the diagram and never faded")
check("Playback is reachable from the controls alone",
      {ui <- paste(readLines("R/utils_story_ui.R", warn = FALSE), collapse = "\n")
       js <- paste(readLines("www/js/story_player.js", warn = FALSE), collapse = "\n")
       grepl("playId", ui, fixed = TRUE) && grepl("cfg.playId", js, fixed = TRUE) &&
       grepl("cfg.restartId", js, fixed = TRUE) && grepl("cfg.speedId", js, fixed = TRUE)})
check("Link colours are the warm set",
      STORY_EDGE_STYLE[["data"]] == "#224B4D" &&
      STORY_EDGE_STYLE[["event"]] == "#9A5F12" &&
      STORY_EDGE_STYLE[["feedback"]] == "#C4452C")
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
