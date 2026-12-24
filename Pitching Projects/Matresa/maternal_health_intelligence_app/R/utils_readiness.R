# R/utils_readiness.R
# ==============================================================================
# Programme readiness content: what the real extract showed, which predictors
# the app can actually supply, what blocks enrolment, who decides what, and the
# references behind each claim.
#
# The numbers in EXTRACT02_FINDINGS come from the mid-point profile of the real
# 23-account extract. They are the only non-simulated figures in this app, and
# they are reported here exactly as profiled, not re-derived.
# ==============================================================================

# -- Headline programme facts -------------------------------------------------
PROGRAMME_FACTS <- list(
  extract_accounts     = 23L,
  extract_beta_testers = 12L,
  extract_testers      = 11L,
  confirmed_cohort     = 80L,
  validate_min_cases   = 100L,
  build_target         = 850L,
  recruit_low          = 4300L,
  recruit_high         = 8500L,
  retention_lit_low    = 0.10,
  retention_lit_high   = 0.20,
  horizon_months       = 24L
)

# -- What the real extract showed ---------------------------------------------
EXTRACT02_FINDINGS <- data.frame(
  n = 1:7,
  finding = c(
    "Uneven coverage: of 23 accounts, 20 have pregnancy records, 14 check-ins, 9 medical history, 8 health-metric data",
    "Sparse outcome capture: 18 of 20 pregnancies report no condition, and with no 'none' option this cannot be read as no complication",
    "Wearables concentrated: around 117,000 readings from 8 accounts, roughly 83% of them from a single account",
    "Values to clarify: blood pressure zeros, sleep hours always zero, unreadable account creation dates such as 0001-01-01",
    "Missing links: some symptom records and pregnancy-questionnaire answers cannot be linked to an account",
    "Possible repeated submissions: identical postnatal questionnaire answers recorded close together",
    "Reassuring: no missing or duplicate keys; pregnancies, check-ins and health metrics all link to accounts"
  ),
  severity = c("partial", "missing", "partial", "partial", "partial", "partial", "have"),
  consequence = c(
    "Any model restricted to complete cases would run on single figures",
    "The outcome label cannot be constructed at all until the 'none' option exists",
    "Pooled wearable statistics describe one person, not a cohort",
    "A zero read as a value biases every summary that includes it",
    "Orphan rows are silently dropped by a join, shrinking the cohort without warning",
    "Duplicates inflate apparent completion and distort repeated-measures models",
    "Linkage is sound, so the structural work can proceed"
  ),
  action = c(
    "Make history and check-in prompts compulsory at onboarding",
    "Add an explicit 'none' option and a diagnosis week",
    "Report per account; fix the ingest before pooling",
    "Apply the cleaning rules in R/utils_cohort.R",
    "Confirm the cause with the development team",
    "Review before de-duplicating; do not drop silently",
    "No action"
  ),
  stringsAsFactors = FALSE
)

# -- The Warwick framework, component by component ----------------------------
# status: have / partial / missing / deferred / gated
FRAMEWORK_ASSESSMENT <- data.frame(
  component = c(
    "Validated measures: PHQ-9 and GAD-7",
    "Daily EMA: mood and physical symptoms",
    "Structured self-report: history, pregnancy, birth",
    "Sociodemographic and economic",
    "Psychological and social scales",
    "Obstetric and pregnancy-related",
    "Wearables: sleep, activity, heart rate",
    "GPS and location",
    "Phone and social media use",
    "Voice acoustics",
    "Response to interventions",
    "Clinician-facing dashboard",
    "Illustrative outputs on synthetic data"
  ),
  proposed = c(
    "Repeated depression and anxiety scoring",
    "Momentary mood and symptom capture",
    "Health history and social context",
    "Income, employment, education, age",
    "Life stress, childcare stress, social support, marital satisfaction, abuse and domestic violence",
    "Complications, loss, unplanned pregnancy, hyperemesis, pre-eclampsia, infant feeding",
    "Total sleep, fragmentation, step count, heart rate variability",
    "Movement regularity, distance travelled, time at home",
    "Usage frequency and duration, posting and liking",
    "Pitch, speed, timing",
    "Symptom change following an intervention",
    "Longitudinal trends and risk estimates for treatment decisions",
    "Risk estimates, trajectories and a dashboard prototype"
  ),
  today = c(
    "PHQ-4 at about 2 weeks postpartum; no fixed schedule; no anxiety instrument",
    "Daily check-ins with mood, emotions and triggers; structured symptom tables",
    "Medical history on 9 of 23 accounts; pregnancy records on 20; social context absent",
    "Age only",
    "None as validated scales",
    "Pregnancy records present, but 18 of 20 report no condition with no 'none' option",
    "Around 117,000 readings from 8 accounts; sleep hours always zero",
    "Not collected",
    "Not collected; in-app engagement events only",
    "Speech transcripts with audio blob keys exist",
    "No intervention or exposure table at all",
    "Not built",
    "Synthetic template agreed as the working basis"
  ),
  status = c("missing", "have", "partial", "missing", "missing", "partial",
             "partial", "deferred", "deferred", "gated", "missing", "gated", "have"),
  recommendation = c(
    "Replace PHQ-4 with PHQ-9 and GAD-7 on a fixed cadence. The single highest-value change in the programme.",
    "Confirm timestamps are retained and complete; define the summary window before each prediction time.",
    "Add a short baseline block; make history questions compulsory with an explicit 'none'.",
    "Add as banded, prompted fields. Cheap to collect, strong in the evidence, no new permissions needed.",
    "Add short validated scales for stress and social support. Hold domestic violence screening pending a safeguarding review: it creates a duty to act.",
    "Add the 'none' option and a diagnosis week.",
    "Fix the ingest before any modelling. Report per account, never pooled, until the concentration is resolved.",
    "Defer. The most intrusive data in the most sensitive population, while text redaction governance is still a draft.",
    "Defer. Substitute in-app engagement, which is already collected and carries far less privacy weight.",
    "Technically feasible, but audio is the most identifying data held. Gate behind the redaction pilot and a separate assessment.",
    "Either build an exposure table recording what happened and when, or remove this objective from Stage 2.",
    "Software giving risk estimates for treatment decisions is likely a regulated device. Commission a classification opinion before building; label the prototype non-clinical.",
    "Proceed now. Apply the labelling rule: every synthetic figure marked in the figure itself."
  ),
  stringsAsFactors = FALSE
)

# -- Signal map for the intelligence-layer view -------------------------------
SIGNAL_MAP <- list(
  phq9 = list(
    label = "PHQ-9 (depression)", stream = "Active: validated measures", status = "missing",
    desc = paste("Nine items, scored 0 to 3, total 0 to 27. Primary outcome for detection and,",
                 "later, for prediction. Item 9 is handled separately as a safeguarding trigger and",
                 "is never blended into any score."),
    feeds = c("Detection", "Future risk prediction", "Safeguarding")),
  gad7 = list(
    label = "GAD-7 (anxiety)", stream = "Active: validated measures", status = "missing",
    desc = paste("Seven items, scored 0 to 3, total 0 to 21. Anxiety is reported more commonly than",
                 "depression in UK perinatal women, so an app that measures depression alone leaves",
                 "the larger group unmeasured."),
    feeds = c("Detection", "Future risk prediction")),
  ema = list(
    label = "Daily mood and symptoms (EMA)", stream = "Active: daily EMA", status = "have",
    desc = paste("Daily check-ins already carry mood, emotions and triggers. These are the only",
                 "high-frequency signal the app holds today, and they are what makes a trajectory",
                 "visible between scheduled measures."),
    feeds = c("Detection", "Monitoring")),
  history = list(
    label = "Health and obstetric history", stream = "Active: structured self-report", status = "partial",
    desc = paste("Present on 9 of 23 accounts in the extract, with no 'none' option, so absence",
                 "cannot be read as absence. Collected once at onboarding or not at all."),
    feeds = c("Future risk prediction", "Personalised guidance")),
  social = list(
    label = "Social and economic context", stream = "Active: structured self-report", status = "missing",
    desc = paste("Income, employment, education, social support, life stress. Among the strongest",
                 "predictors in the published evidence and among the cheapest to collect, needing",
                 "no new device permissions."),
    feeds = c("Future risk prediction")),
  wearable = list(
    label = "Wearable sleep, activity, heart rate", stream = "Passive: wearables", status = "partial",
    desc = paste("Around 117,000 readings, but roughly 83% from one account, and sleep hours read",
                 "zero throughout. Usable only per account until the ingest is repaired."),
    feeds = c("Detection", "Monitoring")),
  engagement = list(
    label = "In-app engagement", stream = "Passive: app telemetry", status = "have",
    desc = paste("Already collected and plentiful. Recommended as the substitute for phone and",
                 "social media usage: far less intrusive, and available today."),
    feeds = c("Detection", "Retention measurement")),
  location = list(
    label = "GPS and location", stream = "Passive: device", status = "deferred",
    desc = paste("Deferred by recommendation. Movement regularity and time at home are real signals",
                 "in the literature, but this would be the most intrusive data the product has ever",
                 "held, in the most sensitive population."),
    feeds = character(0)),
  voice = list(
    label = "Voice acoustics", stream = "Passive: audio", status = "gated",
    desc = paste("Speech transcripts and audio keys already exist, so this is technically feasible.",
                 "Audio is also the most identifying data held, so it is gated behind the free-text",
                 "redaction pilot and a separate assessment."),
    feeds = character(0))
)

# -- Blockers before enrolment ------------------------------------------------
ENROLMENT_BLOCKERS <- data.frame(
  n = 1:6,
  item = c(
    "A named person for positive self-harm answers",
    "PHQ-9 and GAD-7 live in the app on a fixed cadence",
    "Consent text and data protection assessment updated",
    "An explicit 'none' option on condition reporting",
    "Known data defects fixed",
    "The baseline predictor block collected at enrolment"
  ),
  detail = c(
    "PHQ-9 item 9 asks about thoughts of self-harm. A positive answer creates a duty to respond. A named clinician, an agreed timeframe and a written escalation route are required.",
    "Without an agreed schedule there are no trajectories and no defined prediction time.",
    "Covering research use, the new measures and the new baseline fields, with the lawful basis for health data recorded.",
    "So that absence can be read as absence rather than as 'not asked'.",
    "Placeholder dates, zero blood pressure, zero sleep hours, and records that cannot be linked to an account.",
    "Collected once at enrolment or not at all. It cannot be back-filled afterwards."
  ),
  kind = c("Hard stop", "Hard stop", "Hard stop",
           "Degrades cohort", "Degrades cohort", "Degrades cohort"),
  owner = c("Clinical lead", "Development team", "Controller and us",
            "Development team", "Development team", "Academic lead and development team"),
  stringsAsFactors = FALSE
)

# -- Workstreams --------------------------------------------------------------
WORKSTREAMS <- data.frame(
  id = paste0("W", 1:10),
  workstream = c(
    "Safeguarding route for positive self-harm answers",
    "PHQ-9 and GAD-7 instrumentation on a fixed cadence",
    "Consent text and data protection assessment",
    "Baseline predictor block",
    "Synthetic pipeline and dashboard prototype",
    "Free-text redaction pilot",
    "Data defect fixes and wearable ingest repair",
    "Retention measurement plan for the confirmed cohort",
    "Medical device classification opinion",
    "Deliverable completion and schedule reset"
  ),
  output = c(
    "Named person, timeframe, written escalation procedure",
    "Scored items in the app, schedule agreed and documented",
    "Signed assessment and revised consent",
    "Short form at onboarding, with explicit 'none'",
    "Working end-to-end pipeline and labelled illustrative outputs",
    "Pilot result, pass or fail, with the evidence pack",
    "Dates, blood pressure, sleep hours, record linkage",
    "Definition of retention, follow-up windows, reporting cadence",
    "Written regulatory position on the clinician dashboard",
    "Revised timetable and a confirmed handover date"
  ),
  owner = c("Clinical lead", "Development team", "Controller and us",
            "Academic lead and development team", "Us", "Us",
            "Development team", "Data science", "Controller", "Data science"),
  # Named people, where the 22 December advisory paper names them.
  people = c("Matresa clinical lead", "Symran, Blueberry", "Mari-Carmen; Jose",
             "Dr Agne; Blueberry", "Jose", "Symran, Blueberry",
             "Symran, Blueberry", "Caroline", "Mari-Carmen", "Caroline; Jose"),
  when = c("Before enrolment", "Before enrolment", "Before enrolment",
           "Before enrolment", "Started", "Next 4 weeks", "Next 4 weeks",
           "Next 2 weeks", "Next 6 weeks", "This week"),
  # Dates anchored on the redaction route plan, so the programme Gantt and the
  # redaction Gantt share one calendar. Proposals, not agreed dates.
  start = as.Date(c("2027-01-05", "2027-01-05", "2027-01-04", "2027-01-12",
                    "2026-12-22", "2027-01-05", "2027-01-12", "2026-12-22",
                    "2027-01-12", "2026-12-22")),
  end = as.Date(c("2027-01-23", "2027-02-06", "2027-01-21", "2027-02-06",
                  "2027-01-30", "2027-01-30", "2027-02-13", "2027-01-09",
                  "2027-02-20", "2027-01-02")),
  stream = c("Blocker", "Blocker", "Blocker", "Blocker", "Synthetic track",
             "Redaction", "Data fixes", "Measurement", "Governance", "Admin"),
  critical = c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
  stringsAsFactors = FALSE
)

WORKSTREAM_STREAM_COLOURS <- c(
  "Blocker"         = "#C4452C",
  "Redaction"       = "#7A6099",
  "Synthetic track" = "#276B55",
  "Data fixes"      = "#8F6E12",
  "Measurement"     = "#224B4D",
  "Governance"      = "#D96A28",
  "Admin"           = "#5A726D"
)

# -- Decisions needed ---------------------------------------------------------
OPEN_DECISIONS <- data.frame(
  decision = c("Measurement cadence", "Cut-offs and case definition", "Named responder",
               "Passive data scope", "Voice in or out", "Research or operational",
               "Interventions recorded or objective dropped", "Handover date"),
  detail = c(
    "How often PHQ-9 and GAD-7 are asked, and at which points before and after birth.",
    "Which thresholds define an elevated score, and whether the outcome is a threshold crossing or a continuous score.",
    "Who receives a positive self-harm answer, within what timeframe, and what they must do.",
    "Whether GPS, phone usage and social media are pursued at all, or ruled out for this phase.",
    "Whether speech recordings enter research scope, and on what redaction and consent conditions.",
    "Whether models are research only, or may inform what a user sees in the product.",
    "Either an exposure table is built, or response to interventions comes out of Stage 2.",
    "The earlier timetable has passed; a new date is needed for the deliverables and the handover."
  ),
  owner = c("Academic lead with controller", "Academic lead with data science",
            "Clinical lead", "Controller", "Controller, after the pilot",
            "Controller", "Academic lead with development team", "Data science with us"),
  stringsAsFactors = FALSE
)

# -- The synthetic-data labelling rule ---------------------------------------
LABELLING_RULE <- c(
  "Every figure built from simulated records carries a visible marker in the figure itself, not only in the caption.",
  "No simulated number appears in a results or findings section of any deliverable.",
  "Every document states at the top which data each section used.",
  "No effect size, prevalence, discrimination or calibration figure is ever quoted from simulated data."
)

# -- References ---------------------------------------------------------------
REFERENCES <- list(
  bauer2014 = list(key = "Bauer et al. (2014)", text = "Bauer, A., Parsonage, M., Knapp, M., Iemmi, V. and Adelaja, B. (2014) The Costs of Perinatal Mental Health Problems. London: Centre for Mental Health and London School of Economics and Political Science."),
  cox1987 = list(key = "Cox, Holden and Sagovsky (1987)", text = "Cox, J.L., Holden, J.M. and Sagovsky, R. (1987) 'Detection of postnatal depression: development of the 10-item Edinburgh Postnatal Depression Scale', British Journal of Psychiatry, 150(6), pp. 782\u2013786."),
  kroenke2001 = list(key = "Kroenke, Spitzer and Williams (2001)", text = "Kroenke, K., Spitzer, R.L. and Williams, J.B.W. (2001) 'The PHQ-9: validity of a brief depression severity measure', Journal of General Internal Medicine, 16(9), pp. 606\u2013613."),
  spitzer2006 = list(key = "Spitzer et al. (2006)", text = "Spitzer, R.L., Kroenke, K., Williams, J.B.W. and L\u00F6we, B. (2006) 'A brief measure for assessing generalized anxiety disorder: the GAD-7', Archives of Internal Medicine, 166(10), pp. 1092\u20131097."),
  levis2020 = list(key = "Levis et al. (2020)", text = "Levis, B., Negeri, Z., Sun, Y., Benedetti, A. and Thombs, B.D. (2020) 'Accuracy of the Edinburgh Postnatal Depression Scale (EPDS) for screening to detect major depression among pregnant and postpartum women', BMJ, 371, m4022."),
  collins2016 = list(key = "Collins et al. (2016)", text = "Collins, G.S., Ogundimu, E.O. and Altman, D.G. (2016) 'Sample size considerations for the external validation of a multivariable prognostic model: a resampling study', Statistics in Medicine, 35(2), pp. 214\u2013226."),
  riley2019 = list(key = "Riley et al. (2019)", text = "Riley, R.D., Snell, K.I.E., Ensor, J., Burke, D.L., Harrell, F.E., Moons, K.G.M. and Collins, G.S. (2019) 'Minimum sample size for developing a multivariable prediction model', Statistics in Medicine, 38(7), pp. 1262\u20131275."),
  woody2017 = list(key = "Woody et al. (2017)", text = "Woody, C.A., Ferrari, A.J., Siskind, D.J., Whiteford, H.A. and Harris, M.G. (2017) 'A systematic review and meta-regression of the prevalence and incidence of perinatal depression', Journal of Affective Disorders, 219, pp. 86\u201392."),
  oconnor2019 = list(key = "O'Connor et al. (2019)", text = "O'Connor, E., Senger, C.A., Henninger, M.L., Coppola, E. and Gaynes, B.N. (2019) 'Interventions to prevent perinatal depression: evidence report and systematic review for the US Preventive Services Task Force', JAMA, 321(6), pp. 588\u2013601."),
  dennis2013 = list(key = "Dennis and Dowswell (2013)", text = "Dennis, C.-L. and Dowswell, T. (2013) 'Psychosocial and psychological interventions for preventing postpartum depression', Cochrane Database of Systematic Reviews, Issue 2, Art. No. CD001134."),
  cohen1988 = list(key = "Cohen (1988)", text = "Cohen, J. (1988) Statistical Power Analysis for the Behavioral Sciences. 2nd edn. Hillsdale, NJ: Lawrence Erlbaum Associates."),
  julious2004 = list(key = "Julious (2004)", text = "Julious, S.A. (2004) 'Tutorial in biostatistics: sample sizes for clinical trials with Normal data', Statistics in Medicine, 23(12), pp. 1921\u20131986."),
  nice2020 = list(key = "NICE (2020)", text = "National Institute for Health and Care Excellence (2020) Antenatal and postnatal mental health: clinical management and service guidance. Clinical guideline CG192. London: NICE."),
  hurwitz2024 = list(key = "Hurwitz et al. (2024)", text = "Hurwitz, E., Butzin-Dozier, Z., Master, H., O'Neil, S.T., Walden, A., Holko, M., Patel, R.C. and Haendel, M.A. (2024) 'Harnessing consumer wearable digital biomarkers for individualized recognition of postpartum depression using the All of Us Research Program data set: cross-sectional study', JMIR mHealth and uHealth, 12, e54622."),
  abdalrazaq2023 = list(key = "Abd-Alrazaq et al. (2023)", text = "Abd-Alrazaq, A., AlSaad, R., Shuweihdi, F., Ahmed, A., Aziz, S. and Sheikh, J. (2023) 'Systematic review and meta-analysis of performance of wearable artificial intelligence in detecting and predicting depression', npj Digital Medicine, 6, 84.")
)
