# R/utils_dataproc.R
# ===============================================================================
# Data Processing Lab: the D1 profiling pipeline, ported to R.
#
# Method source: Tamen, C. (2026) Matresa app extract - data profiling code (D1),
# v1.0 (six Python notebooks; src/integrity.py, screening.py, disclosure.py). The
# rules carried over: tables are read as text; placeholder dates (0001-01-01,
# -infinity, with or without a leading apostrophe) are "no date"; key checks
# return counts, never values; PHQ-4 scoring maps codes through option labels and
# fails closed; counts of people from 1 to 4 are masked as "<5" before sharing.
#
# The built-in source is a SYNTHETIC extract shaped like Extract 02 (23 accounts:
# 12 beta, 11 test) with D1's defects planted on purpose, so the checks find them.
# Each Blueberry or Matresa fix from the D1 issue register can be switched on to
# regenerate the extract and show what it changes. No real record is used.
# ===============================================================================

DP_FIXES <- c(
  "LK-07" = "Export child tables through their parent",
  "FD-06" = "Store skipped blood pressure, weight and sleep as empty, not 0",
  "FD-17" = "Fill the account creation date",
  "HC-06" = "Record research consent in one dated field",
  "LK-01" = "Save the pregnancy ID on check-ins and questionnaires",
  "TM-01" = "Log when each questionnaire is shown, dismissed and completed",
  "FD-02" = "Check the birth date against the due date"
)

DP_REQUESTED <- c("AspNetUsers", "UserOnboarding", "UserProfiles", "Pregnancies", "DailyCheckIns", "DailySymptom", "SymptomTrackers", "Symptoms",
                  "PregnancyQuizzes", "PregnancyQuizDatas", "SixToEightWeekChecks", "PostBirthQuestionnaire", "ChildcareQuestionnaire",
                  "HealthMetrics", "DiaryEntries", "Subscriptions", "AnalyticsEvents")

# child table, child key, parent table, parent key, plain-language name
DP_RELATIONS <- data.frame(
  child = c("DailySymptom", "Symptoms", "PregnancyQuizDatas", "DailyCheckIns", "Pregnancies", "UserProfiles", "HealthMetrics", "SixToEightWeekChecks", "UserOnboarding"),
  child_key = c("DailyCheckInId", "SymptomTrackerId", "PregnancyQuizId", "UserId", "UserId", "UserId", "UserId", "UserId", "UserId"),
  parent = c("DailyCheckIns", "SymptomTrackers", "PregnancyQuizzes", "AspNetUsers", "AspNetUsers", "AspNetUsers", "AspNetUsers", "AspNetUsers", "AspNetUsers"),
  parent_key = c("Id", "Id", "Id", "Id", "Id", "Id", "Id", "Id", "Id"),
  name = c("Ticked symptoms", "Tracked symptoms", "Pregnancy Questionnaire answers", "Check-ins", "Pregnancies", "Profiles", "Wearable readings", "6-8 Week checks", "Onboarding"),
  stringsAsFactors = FALSE)

DP_PLACEHOLDER_DATE <- "^'?(0001-01-01|-?infinity)"
DP_MISSING <- c("", "NULL", "null", "None", "nan", "NaN", "NA")
DP_PATTERNS <- c(
  Email = "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
  `UK phone` = "(\\+44\\s?7\\d{3}|\\b07\\d{3})\\s?\\d{3}\\s?\\d{3}\\b",
  `NHS number` = "\\b\\d{3}\\s?\\d{3}\\s?\\d{4}\\b",
  Postcode = "\\b[A-Z]{1,2}\\d[A-Z\\d]?\\s?\\d[A-Z]{2}\\b",
  `Web link` = "(https?://|www\\.)\\S+")
DP_RANGES <- list(BloodPressureSystolic = c(60, 250), BloodPressureDiastolic = c(30, 150), WeightKg = c(35, 250), SleepHours = c(0.5, 16))

dp_is_missing <- function(x) is.na(x) | trimws(as.character(x)) %in% DP_MISSING
dp_key <- function(x) { x <- trimws(as.character(x)); x[dp_is_missing(x)] <- NA; sub("^(-?\\d+)\\.0+$", "\\1", x) }
dp_date <- function(x) { x <- trimws(as.character(x)); x[dp_is_missing(x) | grepl(DP_PLACEHOLDER_DATE, x)] <- NA
  suppressWarnings(as.POSIXct(substr(x, 1, 19), format = "%Y-%m-%dT%H:%M:%S", tz = "UTC")) %||%
    rep(as.POSIXct(NA), length(x)) }
dp_day <- function(x) { x <- trimws(as.character(x)); x[dp_is_missing(x) | grepl(DP_PLACEHOLDER_DATE, x)] <- NA; suppressWarnings(as.Date(substr(x, 1, 10))) }

# ------------------------------------------------------------------ synthetic Extract 02
dp_make_extract <- function(fixes = character(0), plant_identifier = FALSE, seed = 15) {
  set.seed(seed); fx <- function(k) k %in% fixes
  n_beta <- 12; n_test <- 11; n <- n_beta + n_test
  uid <- sprintf("u-%04d-%s", seq_len(n), substr(sapply(seq_len(n), function(i) paste(sample(c(letters[1:6], 0:9), 8, TRUE), collapse = "")), 1, 8))
  beta <- c(rep(TRUE, n_beta), rep(FALSE, n_test))
  after_birth <- c(rep(TRUE, 8), rep(FALSE, 4), sample(c(TRUE, FALSE), n_test, TRUE))
  onboard <- as.Date("2026-08-20") + sample(0:50, n, TRUE)
  users <- data.frame(Id = uid,
    CreatedAt = ifelse(beta & !fx("FD-17"), "'-infinity", format(as.POSIXct(onboard, tz = "UTC") - 3600, "%Y-%m-%dT%H:%M:%S")),
    IsTestAccount = ifelse(beta, "False", "True"),
    ConsentTo = "False",
    ResearchConsentAt = if (fx("HC-06")) ifelse(beta, format(as.POSIXct(onboard, tz = "UTC"), "%Y-%m-%dT%H:%M:%S"), "") else "",
    DateOfBirth = sprintf("%d-%02d", sample(1986:1998, n, TRUE), sample(1:12, n, TRUE)), stringsAsFactors = FALSE)
  onb <- data.frame(UserId = uid, CompletedAt = format(as.POSIXct(onboard, tz = "UTC"), "%Y-%m-%dT%H:%M:%S"), JoinedAfterBirth = ifelse(after_birth, "True", "False"), stringsAsFactors = FALSE)
  zero_or <- function(v) if (fx("FD-06")) ifelse(is.na(v), "", as.character(v)) else ifelse(is.na(v), "0", as.character(v))
  prof <- data.frame(UserId = uid, SleepHours = zero_or(rep(NA, n)),
    BloodPressureSystolic = zero_or(ifelse(!beta & runif(n) < 0.4, round(rnorm(n, 118, 10)), NA)),
    BloodPressureDiastolic = zero_or(ifelse(!beta & runif(n) < 0.4, round(rnorm(n, 76, 8)), NA)),
    WeightKg = zero_or(ifelse(runif(n) < 0.15, round(rnorm(n, 68, 9)), NA)), stringsAsFactors = FALSE)
  prof$BloodPressureSystolic[n] <- if (fx("FD-06")) "" else "12"   # a typing error D1 describes (12/8 for 120/80)
  # pregnancies: 20 of 23 accounts
  pu <- uid[c(1:9, 11:12, 13:21)]; due <- as.Date("2026-07-01") + sample(0:200, length(pu), TRUE)
  born <- ifelse(after_birth[match(pu, uid)], as.character(due - sample(-10:20, length(pu), TRUE)), "")
  born[3] <- as.character(due[3] - 140)   # birth date months before due date, accepted without warning (FD-02)
  if (fx("FD-02")) born[3] <- as.character(due[3] - 9)
  preg <- data.frame(Id = seq_along(pu), UserId = pu, DueDate = as.character(due), BirthDate = born,
    EventType = ifelse(nzchar(born), "Birth", ""), BirthTiming = ifelse(nzchar(born), sample(c("Early", "On Time", "Late"), length(pu), TRUE), ""), stringsAsFactors = FALSE)
  # check-ins: 73 from 10 of 12 beta users, plus test accounts
  who <- c(sample(uid[1:10], 73, TRUE, prob = c(14, 12, 10, 9, 8, 7, 5, 4, 2, 2)), sample(uid[13:23], 60, TRUE))
  day <- onboard[match(who, uid)] + pmin(rexp(length(who), 1 / 4), 40)
  ci <- data.frame(Id = seq_along(who), UserId = who, CheckInDate = as.character(as.Date(day)),
    Mood = sample(c("Okay", "Good", "Low", "Great", "Struggling"), length(who), TRUE, prob = c(52, 40, 4, 2, 2)),
    Emotions = sample(c("Tired", "Anxious", "Happy"), length(who), TRUE, prob = c(55, 27, 12)),
    Reason = sample(c("Sleep", "Family", "Health, finances"), length(who), TRUE, prob = c(53, 33, 14)),
    PregnancyId = if (fx("LK-01")) as.character(preg$Id[match(who, preg$UserId)]) else "", stringsAsFactors = FALSE)
  # child tables with orphans unless LK-07 is fixed
  child <- function(n_rows, parent_ids, pct_orphan, key) {
    k <- sample(parent_ids, n_rows, TRUE); if (!fx("LK-07")) { o <- sample(n_rows, round(pct_orphan * n_rows)); k[o] <- max(parent_ids) + 100 + seq_along(o) }
    data.frame(Id = seq_len(n_rows), setNames(list(as.character(k)), key), stringsAsFactors = FALSE) }
  ds <- child(138, ci$Id, 0.48, "DailyCheckInId"); ds$SymptomName <- sample(c("Nausea", "Back pain", "Fatigue", "Headache"), nrow(ds), TRUE)
  trk <- data.frame(Id = 1:60, UserId = sample(uid, 60, TRUE), stringsAsFactors = FALSE)
  sym <- child(600, trk$Id, 0.54, "SymptomTrackerId"); sym$SymptomTypeName <- sample(c("Nausea", "Back pain", "Fatigue", "Swelling"), 600, TRUE); sym$Value <- sample(1:5, 600, TRUE)
  pq <- data.frame(Id = 1:24, UserId = sample(uid[!after_birth], 24, TRUE), CompletedAt = format(as.POSIXct("2026-09-01", tz = "UTC") + sample(0:5e6, 24), "%Y-%m-%dT%H:%M:%S"), stringsAsFactors = FALSE)
  pqd <- child(144, pq$Id, 0.44, "PregnancyQuizId"); pqd$QuestionKey <- sample(c("q1.1", "q6.1", "q6.2", "q2.3", "q3.1"), 144, TRUE)
  pqd$Answer <- sample(c("Not at all", "Several days", "More than half the days", "Nearly every day"), 144, TRUE)
  # 6-8 Week check: PHQ-4, fewer than 5, none from a beta user
  opts <- '[{"Value":"a","Label":"Not at all"},{"Value":"b","Label":"Several days"},{"Value":"c","Label":"More than half the days"},{"Value":"d","Label":"Nearly every day"}]'
  six <- data.frame(Id = 1:3, UserId = uid[c(14, 16, 19)], CompletedAt = c("2026-10-02T09:12:00", "2026-10-05T19:40:00", "2026-10-09T07:05:00"),
    Answer = c('{"having_little_interest_or_pleasure_in_doing_things":"a","feeling_down_depressed_or_hopeless":"b","feeling_nervous_anxious_or_on_edge":"b","not_being_able_to_stop_or_control_worrying":"a"}',
               '{"having_little_interest_or_pleasure_in_doing_things":"c","feeling_down_depressed_or_hopeless":"c","feeling_nervous_anxious_or_on_edge":"b","not_being_able_to_stop_or_control_worrying":"b"}',
               '{"having_little_interest_or_pleasure_in_doing_things":"a","feeling_down_depressed_or_hopeless":"x","feeling_nervous_anxious_or_on_edge":"a","not_being_able_to_stop_or_control_worrying":"a"}'),
    Options = opts, stringsAsFactors = FALSE)
  # wearables: ~1/10 scale of 116,788; 99% from fewer than 5 accounts; 30% of step readings overlap (phone + watch)
  wu <- c(uid[c(13, 15, 2, 17)], uid[c(5, 18, 20, 22)]); wn <- 11679
  wh <- sample(wu, wn, TRUE, prob = c(0.45, 0.30, 0.15, 0.09, rep(0.0025, 4)))
  wt <- as.POSIXct("2026-08-15", tz = "UTC") + sort(sample(0:(60 * 86400), wn))
  typ <- sample(c("Steps", "HeartRate", "HeartRateVariability", "RestingHeartRate", "SleepStage", "Energy"), wn, TRUE, prob = c(40, 30, 8, 5, 7, 10))
  hm <- data.frame(Id = seq_len(wn), UserId = wh, Type = typ, Value = round(ifelse(typ == "Steps", rpois(wn, 300), ifelse(grepl("Heart", typ), rnorm(wn, 75, 9), rnorm(wn, 50, 15))), 1),
    StartTime = format(wt, "%Y-%m-%dT%H:%M:%S"), DeviceSource = sample(c("phone", "watch"), wn, TRUE), stringsAsFactors = FALSE)
  st <- which(hm$Type == "Steps"); dup <- sample(st, round(0.3 * length(st)))
  hm <- rbind(hm, transform(hm[dup, ], Id = max(hm$Id) + seq_along(dup), DeviceSource = ifelse(hm$DeviceSource[dup] == "phone", "watch", "phone")))
  if (plant_identifier) ci$Reason[5] <- "Call me on 07700 900123 or jo.bloggs@example.com"
  out <- list(AspNetUsers = users, UserOnboarding = onb, UserProfiles = prof, Pregnancies = preg, DailyCheckIns = ci, DailySymptom = ds,
              SymptomTrackers = trk, Symptoms = sym, PregnancyQuizzes = pq, PregnancyQuizDatas = pqd, SixToEightWeekChecks = six, HealthMetrics = hm,
              DiaryEntries = data.frame(Id = character(0), UserId = character(0)), Subscriptions = data.frame(Id = character(0), UserId = character(0)),
              AnalyticsEvents = data.frame(Id = character(0), UserId = character(0)))
  if (fx("TM-01")) out$QuestionnaireEvents <- data.frame(UserId = rep(uid[beta & after_birth], each = 2), Questionnaire = "6-8 Week",
    Event = rep(c("shown", "dismissed"), sum(beta & after_birth)), At = "2026-10-01T10:00:00", stringsAsFactors = FALSE)
  lapply(out, function(d) { d[] <- lapply(d, as.character); d })
}

# Uploaded CSVs: names like _<Table>__<suffix>__<YYYYMMDDHHMM>.csv, or <Table>.csv. An ID map file is skipped.
dp_read_uploads <- function(files) {
  if (is.null(files) || !nrow(files)) return(NULL)
  out <- list()
  for (i in seq_len(nrow(files))) {
    nm <- files$name[i]; if (grepl("UserIdMap", nm, ignore.case = TRUE)) next
    tb <- sub("^_?([A-Za-z0-9]+).*$", "\\1", sub("\\.csv$", "", nm, ignore.case = TRUE))
    d <- tryCatch(utils::read.csv(files$datapath[i], colClasses = "character", check.names = FALSE, na.strings = character(0)), error = function(e) NULL)
    if (!is.null(d)) out[[tb]] <- d
  }
  out
}

# ------------------------------------------------------------------ the seven checks
dp_inventory <- function(tb) {
  got <- names(tb)
  rows <- data.frame(Table = got, Rows = vapply(tb, nrow, 1L), Columns = vapply(tb, ncol, 1L), stringsAsFactors = FALSE)
  rows$Status <- ifelse(rows$Rows == 0, "Delivered empty", "Received")
  miss <- setdiff(DP_REQUESTED, got)
  if (length(miss)) rows <- rbind(rows, data.frame(Table = miss, Rows = NA_integer_, Columns = NA_integer_, Status = "Requested, not delivered"))
  rows$Requested <- rows$Table %in% DP_REQUESTED
  rows
}

dp_scan <- function(tb) {
  res <- list()
  for (t in names(tb)) for (c in names(tb[[t]])) {
    v <- tb[[t]][[c]]; if (!length(v) || grepl("Id$|At$|Date|Time", c)) next
    v <- v[!dp_is_missing(v)]; if (!length(v)) next
    for (p in names(DP_PATTERNS)) { k <- sum(grepl(DP_PATTERNS[[p]], v, perl = TRUE)); if (k > 0) res[[length(res) + 1]] <- data.frame(Table = t, Column = c, Pattern = p, Values = k, stringsAsFactors = FALSE) }
  }
  if (length(res)) do.call(rbind, res) else data.frame(Table = character(0), Column = character(0), Pattern = character(0), Values = integer(0))
}

dp_fk <- function(child, ck, parent, pk) {
  if (is.null(child) || is.null(parent) || !(ck %in% names(child)) || !(pk %in% names(parent))) return(NULL)
  k <- dp_key(child[[ck]]); pv <- dp_key(parent[[pk]]); pv <- pv[!is.na(pv)]
  has <- !is.na(k); orphan <- has & !(k %in% pv)
  c(rows = length(k), with_key = sum(has), orphan_rows = sum(orphan), orphan_keys = length(unique(k[orphan])),
    pct_orphan = if (sum(has)) round(100 * sum(orphan) / sum(has), 1) else NA)
}

dp_linkage <- function(tb) {
  r <- lapply(seq_len(nrow(DP_RELATIONS)), function(i) { x <- DP_RELATIONS[i, ]; v <- dp_fk(tb[[x$child]], x$child_key, tb[[x$parent]], x$parent_key)
    if (is.null(v)) return(NULL); data.frame(Relationship = x$name, Child = paste0(x$child, ".", x$child_key), Parent = paste0(x$parent, ".", x$parent_key),
      Rows = v[["rows"]], Linked = v[["with_key"]] - v[["orphan_rows"]], Orphaned = v[["orphan_rows"]], `Orphaned %` = v[["pct_orphan"]], check.names = FALSE, stringsAsFactors = FALSE) })
  r <- r[!vapply(r, is.null, TRUE)]; if (length(r)) do.call(rbind, r) else NULL
}

dp_profile <- function(tb) {
  r <- list()
  for (t in names(tb)) { d <- tb[[t]]; if (!nrow(d)) next
    for (c in names(d)) { v <- d[[c]]
      ph <- sum(grepl(DP_PLACEHOLDER_DATE, trimws(v))); miss <- sum(dp_is_missing(v))
      zero <- if (c %in% names(DP_RANGES)) sum(trimws(v) == "0") else NA
      num <- suppressWarnings(as.numeric(v)); oor <- if (c %in% names(DP_RANGES)) sum(!is.na(num) & num != 0 & (num < DP_RANGES[[c]][1] | num > DP_RANGES[[c]][2])) else NA
      r[[length(r) + 1]] <- data.frame(Table = t, Column = c, Rows = length(v), `Missing %` = round(100 * miss / length(v), 1), `Placeholder dates` = ph,
                                       `Zeros meaning 'not entered'` = zero, `Out of range` = oor, check.names = FALSE, stringsAsFactors = FALSE) } }
  do.call(rbind, r)
}

dp_consistency <- function(tb) {
  out <- list(); p <- tb$Pregnancies
  if (!is.null(p) && all(c("DueDate", "BirthDate") %in% names(p))) {
    due <- dp_day(p$DueDate); b <- dp_day(p$BirthDate); gap <- as.numeric(due - b)
    out[[1]] <- data.frame(Check = "Birth date more than 10 weeks before the due date (FD-02)", Count = sum(gap > 70, na.rm = TRUE), Of = sum(!is.na(gap)))
    if ("BirthTiming" %in% names(p)) { lab <- ifelse(gap > 21, "Early", ifelse(gap < -14, "Late", "On Time"))
      out[[2]] <- data.frame(Check = "Timing label disagrees with the dates", Count = sum(!is.na(gap) & p$BirthTiming != lab), Of = sum(!is.na(gap))) }
    out[[3]] <- data.frame(Check = "Due date passed by 14+ days with no birth date", Count = sum(is.na(b) & !is.na(due) & due < as.Date("2026-10-15") - 14), Of = sum(!is.na(due)))
  }
  ci <- tb$DailyCheckIns
  if (!is.null(ci) && all(c("UserId", "CheckInDate") %in% names(ci))) out[[4]] <- data.frame(Check = "More than one check-in for the same user and day", Count = sum(duplicated(paste(ci$UserId, ci$CheckInDate))), Of = nrow(ci))
  hm <- tb$HealthMetrics
  if (!is.null(hm) && all(c("UserId", "Type", "StartTime") %in% names(hm))) { s <- hm[hm$Type == "Steps", ]
    out[[5]] <- data.frame(Check = "Step readings overlapping another reading (phone and watch)", Count = sum(duplicated(paste(s$UserId, s$StartTime))), Of = nrow(s)) }
  if (!is.null(ci) && "Mood" %in% names(ci)) out[[6]] <- data.frame(Check = "Coded fields exported as labels without a code list (FD-01)", Count = length(unique(ci$Mood)), Of = NA)
  do.call(rbind, out)
}

# PHQ-4 scoring, ported from screening.py: codes are mapped through option labels; anything else fails closed.
DP_PHQ2 <- c("having_little_interest_or_pleasure_in_doing_things", "feeling_down_depressed_or_hopeless")
DP_GAD2 <- c("feeling_nervous_anxious_or_on_edge", "not_being_able_to_stop_or_control_worrying")
DP_LABELS <- c("not at all" = 0, "several days" = 1, "more than half the days" = 2, "nearly every day" = 3)
dp_score_phq4 <- function(answer_json, options_json) {
  fail <- function(why) list(ok = FALSE, phq2 = NA, gad2 = NA, state = "unknown", reason = why)
  a <- tryCatch(jsonlite::fromJSON(answer_json), error = function(e) NULL); o <- tryCatch(jsonlite::fromJSON(options_json), error = function(e) NULL)
  if (is.null(a) || !setequal(names(a), c(DP_PHQ2, DP_GAD2))) return(fail("missing or unexpected item keys"))
  if (!is.data.frame(o) || nrow(o) != 4) return(fail("unconfirmed response definition"))
  lab <- tolower(trimws(gsub("\\s+", " ", o$Label))); if (!all(lab %in% names(DP_LABELS)) || anyDuplicated(o$Value)) return(fail("unconfirmed response definition"))
  map <- setNames(DP_LABELS[lab], o$Value); v <- unlist(a)
  if (!all(v %in% names(map))) return(fail("missing or unknown response code"))
  p <- sum(map[v[DP_PHQ2]]); g <- sum(map[v[DP_GAD2]])
  list(ok = TRUE, phq2 = p, gad2 = g, state = if (p >= 3 || g >= 3) "positive" else "negative", reason = "scoreable")
}

dp_followup <- function(tb) {
  u <- tb$AspNetUsers; if (is.null(u)) return(NULL)
  beta <- if ("IsTestAccount" %in% names(u)) tolower(u$IsTestAccount) %in% c("false", "0", "f") else rep(TRUE, nrow(u))
  ids <- u$Id[beta]
  dates <- function(t, col) { d <- tb[[t]]; if (is.null(d) || !(col %in% names(d)) || !("UserId" %in% names(d))) return(NULL); data.frame(UserId = d$UserId, day = dp_day(d[[col]])) }
  act <- do.call(rbind, Filter(Negate(is.null), list(dates("DailyCheckIns", "CheckInDate"), dates("PregnancyQuizzes", "CompletedAt"), dates("SixToEightWeekChecks", "CompletedAt"))))
  act <- act[act$UserId %in% ids & !is.na(act$day), ]
  span <- tapply(act$day, act$UserId, function(d) as.numeric(max(d) - min(d))); actv <- tapply(act$day, act$UserId, function(d) length(unique(d)))
  six <- tb$SixToEightWeekChecks
  sc <- if (!is.null(six) && nrow(six)) lapply(seq_len(nrow(six)), function(i) dp_score_phq4(six$Answer[i], six$Options[i])) else list()
  consent <- if ("ResearchConsentAt" %in% names(u)) sum(beta & !dp_is_missing(u$ResearchConsentAt)) else 0
  onb <- tb$UserOnboarding; after <- if (!is.null(onb) && "JoinedAfterBirth" %in% names(onb)) sum(tolower(onb$JoinedAfterBirth[onb$UserId %in% ids]) == "true") else NA
  list(beta = length(ids), consented = consent, after_birth = after, median_span = if (length(span)) stats::median(span) else NA, median_active = if (length(actv)) stats::median(actv) else NA,
       users_with_activity = length(span), six_total = length(sc), six_scoreable = sum(vapply(sc, function(x) x$ok, TRUE)),
       six_beta = if (!is.null(six)) sum(six$UserId %in% ids) else 0, six_reasons = vapply(sc, function(x) x$reason, ""),
       questionnaire_log = !is.null(tb$QuestionnaireEvents), pairs = 0L)
}

# Disclosure control (disclosure.py): counts of people from 1 to min_n - 1 become "<min_n"
dp_mask <- function(x, min_n = 5) { v <- suppressWarnings(as.numeric(x)); ifelse(!is.na(v) & v >= 1 & v < min_n, paste0("<", min_n), as.character(x)) }

# ------------------------------------------------------------------ run everything, grade each step
dp_run <- function(tb) {
  inv <- dp_inventory(tb); scan <- dp_scan(tb); lk <- dp_linkage(tb); pr <- dp_profile(tb); cs <- dp_consistency(tb); fu <- dp_followup(tb)
  orphan_max <- if (!is.null(lk) && nrow(lk)) max(lk$`Orphaned %`, na.rm = TRUE) else 0
  zeros <- sum(pr$`Zeros meaning 'not entered'`, na.rm = TRUE); ph <- sum(pr$`Placeholder dates`, na.rm = TRUE)
  grade <- function(bad, warn) if (bad) "fail" else if (warn) "warn" else "pass"
  steps <- data.frame(
    step = c("1 Inventory and schema", "2 Identifiers and free text", "3 Linkage and integrity", "4 Table profile", "5 Content consistency", "6 Follow-up and outcomes", "7 Disclosure control"),
    status = c(grade(FALSE, any(inv$Status != "Received")), grade(nrow(scan) > 0, FALSE), grade(orphan_max >= 20, orphan_max > 0), grade(FALSE, zeros > 0 || ph > 0),
               grade(FALSE, !is.null(cs) && any(cs$Count > 0 & !is.na(cs$Of))), grade(is.null(fu) || fu$six_beta == 0 || fu$consented == 0, !isTRUE(fu$questionnaire_log)), "pass"),
    headline = c(sprintf("%d tables received, %d empty, %d requested but not delivered", sum(inv$Status == "Received"), sum(inv$Status == "Delivered empty"), sum(inv$Status == "Requested, not delivered")),
                 if (nrow(scan)) sprintf("%d values matching identifier patterns in %d column(s): stop and investigate", sum(scan$Values), nrow(unique(scan[, 1:2])))
                 else "No emails, phone or NHS numbers, postcodes or web links in any text field",
                 if (orphan_max > 0) sprintf("Up to %.0f%% of a detail table cannot reach a person (LK-07)", orphan_max) else "Every detail row reaches a person",
                 sprintf("%d zeros meaning 'not entered'; %d placeholder dates", zeros, ph),
                 if (!is.null(cs)) sprintf("%d consistency problems found across %d checks", sum(cs$Count[!is.na(cs$Of)] > 0), sum(!is.na(cs$Of))) else "Not assessable",
                 if (!is.null(fu)) sprintf("%d of %d beta users with recorded research consent; %d beta 6-8 Week checks; questionnaire log %s", fu$consented, fu$beta, fu$six_beta, if (fu$questionnaire_log) "present" else "absent") else "Not assessable",
                 "Counts of people from 1 to 4 are masked as '<5' in every shared output"),
    stringsAsFactors = FALSE)
  list(tables = tb, inventory = inv, scan = scan, linkage = lk, profile = pr, consistency = cs, followup = fu, steps = steps, run_at = Sys.time())
}

# Headline metrics, for the before/after fix comparison
dp_metrics <- function(r) {
  lk <- r$linkage; pr <- r$profile; fu <- r$followup
  c(`Detail rows that reach a person` = if (!is.null(lk)) sum(lk$Linked[lk$Relationship %in% c("Ticked symptoms", "Tracked symptoms", "Pregnancy Questionnaire answers")]) else NA,
    `Orphaned detail rows` = if (!is.null(lk)) sum(lk$Orphaned[lk$Relationship %in% c("Ticked symptoms", "Tracked symptoms", "Pregnancy Questionnaire answers")]) else NA,
    `Zeros meaning 'not entered'` = sum(pr$`Zeros meaning 'not entered'`, na.rm = TRUE),
    `Placeholder dates` = sum(pr$`Placeholder dates`, na.rm = TRUE),
    `Beta users analysable (consent recorded)` = fu$consented %||% 0,
    `Check-ins linked to a pregnancy` = { ci <- r$tables$DailyCheckIns; if (!is.null(ci) && "PregnancyId" %in% names(ci)) sum(!dp_is_missing(ci$PregnancyId)) else 0 },
    `Birth dates months before due date` = { cs <- r$consistency; if (!is.null(cs)) cs$Count[grepl("FD-02", cs$Check)][1] else NA })
}

# Findings log, as share_outputs.py would write it (counts masked)
dp_findings <- function(r) {
  f <- data.frame(step = r$steps$step, status = r$steps$status, finding = r$steps$headline, stringsAsFactors = FALSE)
  if (!is.null(r$linkage)) f <- rbind(f, data.frame(step = "3 Linkage and integrity", status = ifelse(r$linkage$Orphaned > 0, "warn", "pass"),
    finding = sprintf("%s: %s of %s rows orphaned (%s%%)", r$linkage$Relationship, dp_mask(r$linkage$Orphaned), r$linkage$Rows, r$linkage$`Orphaned %`)))
  f
}

dp_share_zip <- function(r, file) {
  d <- file.path(tempdir(), paste0("dp_share_", format(Sys.time(), "%H%M%S"))); dir.create(d, showWarnings = FALSE)
  utils::write.csv(dp_findings(r), file.path(d, "findings_log.csv"), row.names = FALSE)
  utils::write.csv(r$inventory, file.path(d, "inventory.csv"), row.names = FALSE)
  if (!is.null(r$linkage)) utils::write.csv(transform(r$linkage, Orphaned = dp_mask(Orphaned)), file.path(d, "linkage_summary.csv"), row.names = FALSE)
  utils::write.csv(r$profile, file.path(d, "profile_columns.csv"), row.names = FALSE)
  if (!is.null(r$consistency)) utils::write.csv(r$consistency, file.path(d, "consistency_check.csv"), row.names = FALSE)
  jsonlite::write_json(list(generated = format(r$run_at, "%Y-%m-%d %H:%M:%S"), tables = setNames(as.list(r$inventory$Rows), r$inventory$Table),
                            note = "Counts of people below 5 are masked. No record values are included."), file.path(d, "manifest.json"), auto_unbox = TRUE, pretty = TRUE)
  old <- setwd(d); on.exit(setwd(old)); utils::zip(file, list.files(d), flags = "-q")
}

# Analysis table: one row per pregnancy, predictors before the prediction point only
dp_analysis_table <- function(r, point_weeks_after_due = -12) {
  tb <- r$tables; p <- tb$Pregnancies; ci <- tb$DailyCheckIns; u <- tb$AspNetUsers
  if (is.null(p) || !nrow(p)) return(NULL)
  due <- dp_day(p$DueDate); cut <- due + 7 * point_weeks_after_due
  ci$day <- dp_day(ci$CheckInDate)
  n_before <- vapply(seq_len(nrow(p)), function(i) sum(ci$UserId == p$UserId[i] & !is.na(ci$day) & ci$day < cut[i]), 1L)
  n_after <- vapply(seq_len(nrow(p)), function(i) sum(ci$UserId == p$UserId[i] & !is.na(ci$day) & ci$day >= cut[i]), 1L)
  low <- vapply(seq_len(nrow(p)), function(i) { m <- ci$Mood[ci$UserId == p$UserId[i] & !is.na(ci$day) & ci$day < cut[i]]; if (length(m)) round(mean(m %in% c("Low", "Struggling")), 2) else NA_real_ }, 0)
  six <- tb$SixToEightWeekChecks
  data.frame(pregnancy_id = p$Id, user = substr(p$UserId, 1, 6), beta = u$IsTestAccount[match(p$UserId, u$Id)] == "False",
             route = ifelse(nzchar(p$BirthDate), "B (joined after birth)", "A (in pregnancy)"), prediction_point = as.character(cut),
             checkins_before_point = n_before, checkins_excluded = n_after, share_low_mood = low,
             outcome_6_8_weeks = ifelse(p$UserId %in% (six$UserId %||% character(0)), "PHQ-4 only (not a validated outcome)", "missing"), stringsAsFactors = FALSE)
}
