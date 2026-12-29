# R/utils_datascience.R
# -----------------------------------------------------------------------------
# Caroline Tamen's four deliverables (final_v1.1, handed over 23 December 2026)
# and our reading of what they do to the plan.
#
# NONE OF THIS IS SIMULATED. Every figure, date, owner, issue and quotation
# below is taken from the delivered documents as written:
#   D1  Matresa_D1_data_collection_final_v1.pdf  + matresa_d1_workbook_final_v1.1.xlsx
#   D2  Matresa_D2_research_data_gaps_final_v1.pdf
#   D3  Matresa_D3_prediction_feasibility_final_v1.pdf
#   D4  Matresa_D4_external_research_routes_final.pdf
# The issue register is generated from the workbook's Issues tab, so the table
# in the app cannot drift from the workbook.
#
# Where a line is our own advice rather than Caroline's finding, it sits in
# DS_IMPACT and is labelled as ours.
# -----------------------------------------------------------------------------

DS_META <- list(
  author        = "Caroline Tamen, health data science consultancy",
  version       = "final_v1.1",
  handover      = as.Date("2026-12-23"),
  workbook      = as.Date("2026-11-20"),
  extract       = as.Date("2026-10-15"),
  extract_name  = "Extract 02 (pre-launch database)",
  use_case_set  = as.Date("2026-10-22"),
  accounts      = 23L,
  beta_users    = 12L,
  test_accounts = 11L,
  joined_after_birth = 8L,
  median_span_days   = 11.5,
  median_active_days = 3.5,
  checkins      = 73L,
  checkin_users = 10L,
  outcomes      = 0L,
  wearable_rows = 116788L,
  wearable_beta = 14608L,
  prevalence    = 0.12,
  min_events    = 100L
)

# -- The four deliverables ----------------------------------------------------
DS_DELIVERABLES <- data.frame(
  id = c(
    "D1",
    "D2",
    "D3",
    "D4"),
  title = c(
    "Data collection and structure",
    "Research data gaps",
    "Perinatal mental health: prediction feasibility",
    "External research routes"),
  purpose = c(
    "What the second app extract shows, what it means for a first prediction model, and the fixes that matter most.",
    "What to collect, when, and at what cost to users, for perinatal mental health, gestational diabetes and pre-eclampsia.",
    "Define one prediction use case, assess whether Matresa's data can support it, and set out the modelling and validation approach.",
    "Research partners and datasets that could support work on perinatal depression, GDM and cardiovascular health."),
  verdict = c(
    "The extract matches the request bar three gaps, but no condition can be modelled yet and about half the detail rows cannot reach a person.",
    "Matresa cannot yet use its app data for research on any of the three conditions. No beta user has a recorded outcome.",
    "Feasible in principle with the questions the app already asks or could add, but not with today's data. A score can be tested once about 850 women have a validated outcome.",
    "Three UK routes recommended. None of the datasets is yet confirmed as suitable, and no outreach has been made."),
  status = c(
    "real",
    "real",
    "real",
    "real"),
  stringsAsFactors = FALSE
)

# -- D1: what the extract delivered -------------------------------------------
DS_D1_PASSED <- data.frame(
  item = c(
    "Every requested field received, for the tables delivered",
    "One pseudonymised ID format across all tables; no ID map",
    "No emails, phone or NHS numbers, postcodes or web links in any text field",
    "Dates of birth reduced to year and month",
    "Free-text questionnaire answers absent where we could check"),
  stringsAsFactors = FALSE
)

DS_D1_MISSING <- data.frame(
  item = c(
    "Post Birth questionnaire (header and answers)",
    "Childcare questionnaire header",
    "Code lists for coded fields, such as the number behind each mood label",
    "Subscriptions, diary and analytics tables: delivered empty"),
  stringsAsFactors = FALSE
)

# -- D1: child rows whose parent record was not exported (issue LK-07) --------
DS_D1_LINKAGE <- data.frame(
  table = c(
    "Tracked symptoms",
    "Ticked symptoms",
    "Pregnancy Questionnaire answers"),
  rows = c(
    "600",
    "138",
    "144"),
  linked = c(
    "277",
    "72",
    "80"),
  orphan = c(
    "323",
    "66",
    "64"),
  pct = c(
    "54%",
    "48%",
    "44%"),
  stringsAsFactors = FALSE
)

# -- D1: fields that are empty or hold 'not entered' codes --------------------
DS_D1_EMPTY <- data.frame(
  field = c(
    "Account creation date",
    "Blood pressure",
    "Sleep hours (profile)",
    "Conception date, first pregnancy",
    "Consent field",
    "17 coded fields"),
  found = c(
    "\"No date\" for every beta user",
    "0 stored when not entered; no beta user entered a reading",
    "0 on every profile",
    "Never filled",
    "False for every account, though beta users consented outside the app",
    "Exported as labels, with no code lists"),
  consequence = c(
    "Follow-up has to start from onboarding",
    "No real-world blood pressure for pre-eclampsia",
    "Not captured",
    "Gestational age rests on the due date alone",
    "Cannot define who may be analysed",
    "Mood numbers and unused options unknown"),
  stringsAsFactors = FALSE
)

# -- D1: the seven high-priority fixes, plus the one open question ------------
DS_D1_FIXES <- data.frame(
  fix = c(
    "Export detail rows only for people in the extract (filter each child table through its parent)",
    "Store skipped blood pressure, weight and sleep as empty, not as 0",
    "Fill the account creation date for every account",
    "Link check-ins, questionnaires and wearable data to a pregnancy (a pregnancy ID or an agreed date rule)",
    "Check the birth date against the due date, and record birth type and timing for every birth",
    "Pregnancy Updates: add a 'none of these' answer and the date of diagnosis",
    "Record research consent in one dated field, and use it to define who can be analysed",
    "Were the 20 demographic columns removed on 5 Oct dropped, and can they be recovered?"),
  owner = c(
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry, analyst",
    "Blueberry",
    "Blueberry, Matresa",
    "Matresa",
    "Matresa governance"),
  ref = c(
    "LK-07",
    "FD-06",
    "FD-17",
    "LK-01",
    "FD-02",
    "FD-03",
    "HC-06",
    "HC-03"),
  stringsAsFactors = FALSE
)

# -- D1: four points to settle when building a prediction model ---------------
DS_D1_QUESTIONS <- data.frame(
  n = c(
    "1",
    "2",
    "3",
    "4"),
  question = c(
    "Who receives a prediction, and when?",
    "Which outcome, in which window?",
    "Who was offered the assessment?",
    "Which predictors exist before that point?"),
  detail = c(
    "Most users join after the birth, so a pregnancy-start prediction would miss them.",
    "A positive screen, a symptom score and a diagnosis are different targets.",
    "Needs a log of questionnaires shown; being past a date is not enough.",
    "Only data recorded before the prediction can be used to make it."),
  stringsAsFactors = FALSE
)

# -- The issue register, generated from the workbook's Issues tab -------------
DS_ISSUES <- data.frame(
  id = c(
    "FD-01",
    "FD-02",
    "FD-03",
    "FD-04",
    "FD-05",
    "FD-06",
    "FD-07",
    "FD-08",
    "FD-10",
    "FD-13",
    "FD-17",
    "FD-22",
    "TM-01",
    "TM-03",
    "TM-06",
    "LK-01",
    "LK-07",
    "LK-02",
    "LK-05",
    "HC-03",
    "HC-05",
    "HC-06",
    "HC-12"),
  heading = c(
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Field definitions",
    "Collection timing and trigger rules",
    "Collection timing and trigger rules",
    "Collection timing and trigger rules",
    "Linkage to person and pregnancy",
    "Linkage to person and pregnancy",
    "Linkage to person and pregnancy",
    "Linkage to person and pregnancy",
    "Historical coverage, access and ownership",
    "Historical coverage, access and ownership",
    "Historical coverage, access and ownership",
    "Historical coverage, access and ownership"),
  issue = c(
    "Answers from fixed lists exported as words, without a code list",
    "Birth details: type of event, timing and date check",
    "Pregnancy health updates (outcome)",
    "Symptom tables",
    "Check-in date and backdating",
    "Skipped values stored as 0",
    "Wearable timestamps, device source, re-sync",
    "Pregnancy Questionnaire: which question each key stands for",
    "Subscriptions: history and dates",
    "Past appointments",
    "Account creation date is \"-infinity\"",
    "Loss of a baby after the birth",
    "Log of questionnaires shown",
    "6-8 Week timing rule",
    "Free-tier data collection",
    "Link to a pregnancy",
    "Child rows without a parent in the extract",
    "Several pregnancies per user",
    "Subscriptions: orphan user IDs",
    "Removed demographic columns",
    "Deleted and deactivated accounts",
    "Research consent field",
    "Missing and empty tables; extract manifest"),
  matters = c(
    "Internal names can change, and options nobody chose are invisible; codes stay stable. The two symptom tables can only be linked by matching names to IDs.",
    "The mother picks the timing and nothing checks it against the dates, even when the app knows both. \u201CEarly\u201D covers everything from very preterm to 36 weeks, so it is not precise enough for analysis, whether preterm birth is the outcome or a predictor (for example of postnatal depression); weeks of pregnancy at birth should be worked out from the dates where possible. Without a check, a typing error in the birth date cannot be told apart from a very early birth. For most real users (joined after the birth), birth details are missing from the pregnancy record, so preterm birth and type of birth cannot be used. Without any record of when a loss happened, mothers who had a miscarriage or stillbirth cannot be supported or studied over time.",
    "There is no \u201Cnone of these\u201D option (by design), so a mother without an update cannot be counted as condition-free: a missing update means unknown. Only the date a condition was reported is recorded, not when it was diagnosed, so it cannot be placed in the pregnancy (for example, pre-eclampsia before or after 20 weeks). The same condition can be entered several times. Counting each condition once per pregnancy handles the repeats, but a condition ticked by mistake cannot be corrected or removed, so it stays in the record as if diagnosed. \u201CSomething else\u201D says nothing about the condition, so it cannot be used in analysis. Only mothers active after the feature was added (6 Oct) could report a condition.",
    "A name is not a stable identifier: it can be reworded or translated, and it differs from the numeric ID used in DailySymptom. Linking the two symptom tables therefore relies on an assumed match that Blueberry has not confirmed, with a risk of off-by-one errors. Best practice is to export the ID (with a list of IDs and names), as for every coded field.",
    "With one date, a check-in entered on Wednesday for Monday cannot be placed on the right day, and a same-day answer cannot be told apart from one recalled days later. This affects day-by-day mood and symptom patterns, and how missing days and streaks are counted.",
    "A 0 looks like a real measurement: averages are pulled down, a 0/0 blood pressure cannot be told apart from a skipped one, and every analyst has to know to recode 0 to missing. A field that is never filled but holds 0, like sleep hours, can be mistaken for a real answer (0 hours of sleep). Without checks at entry, typing errors are saved: some (e.g. 12/8 for 120/80) do not trigger the high-reading alert, others (e.g. 1400/90) trigger it wrongly.",
    "Overlapping phone and watch readings would double-count steps and energy unless they can be told apart. Without the time zone, readings cannot be assigned to the right day. Both are needed before daily wearable features can be built.",
    "The screening items used for the mental health outcome (Whooley question, GAD-2) are found through these keys. The map is consistent with the answer options and the conditional questions in the data, so the risk is low, but a confirmation would remove any doubt.",
    "Free-tier users cannot open questionnaires (TM-06), so knowing whether a mother was subscribed at a given time can explain a missing questionnaire. That needs each subscription period, with reliable dates.",
    "If past appointments can be entered, the entry time is not the date of care, and appointment counts include records added afterwards. CreatedAt and StartTime are both stored, so past entries can be identified.",
    "Account creation is the natural start of follow-up. The onboarding date is a working substitute, but it is missing for anyone who signs up and never finishes onboarding, so their sign-up cannot be dated.",
    "A bereaved mother would keep seeing baby-centred content and reminders, which can be deeply distressing. For research, bereavement is a major risk factor for depression after the birth: without a record of it, these mothers cannot be supported, or set aside and studied separately, in mental health analyses.",
    "The app saves a questionnaire only when it is completed and keeps no record of when one was shown, reminded or dismissed. Response rates therefore cannot be calculated, and a missing questionnaire cannot be told apart from one that was never offered. Women who do not complete a questionnaire may differ from those who do (for example, more distressed), so without the log the outcome may be biased, and the bias cannot be measured. This applies directly to the 6-8 Week check, the main mental health outcome for D3.",
    "The 6-8 Week check is the main mental health outcome for D3, so when it is answered matters. According to the specification, it appears around 2 weeks after the birth, earlier than its name suggests, and mothers who join 8 or more weeks after the birth are not offered it. Whether this timing suits the intended outcome is for Matresa to check with its clinical adviser.",
    "Missing questionnaires may reflect subscription state, not user choice.",
    "The unit of analysis is the pregnancy, not the person. When a user has a second pregnancy, records near the end of one and the start of the next (for example the postnatal period of the first overlapping the early weeks of the second) can be assigned to the wrong one, and predictors and outcomes paired across different pregnancies. Not a problem with today's data; it becomes one as users stay in the app longer.",
    "Rows that cannot be linked to a person are set aside in every analysis, so this detail is lost. They may also belong to people outside the agreed population, which is a data-governance point.",
    "If a new pregnancy overwrites the previous one, the earlier pregnancy's dates and outcome (birth or loss) are lost for good, including for a mother whose new pregnancy follows a miscarriage. If due dates are overwritten, the weeks of pregnancy calculated for earlier records change.",
    "A subscription that points to an account that no longer exists cannot be matched to any mother, so it would be silently left out of any analysis that combines subscriptions with accounts.",
    "Without them there are no ethnicity, income, deprivation or education covariates, and no way to check whether the app works equally well for all groups of mothers.",
    "Decides who is missing from the extract and why.",
    "Defines the analysis population and whether the extract can be opened.",
    "Five requested sources cannot be assessed: Post Birth answers, the Childcare profile, diary use, app engagement and subscription state."),
  change = c(
    "General good practice: send a code list with each extract (code, stored name, wording shown in the app), including options nobody has chosen. Export tracked symptoms by ID.",
    "Type of event: keep the three options (miscarriage, stillbirth, birth) as the mother\u2019s choice. Record \u2018Birth\u2019 automatically when a mother signs up after the birth. Timing: when both the due date and the birth date are known, the app calculates it. For mothers who join after the birth, show the week range on each option (e.g. \u201CEarly (before 37 weeks)\u201D) or ask for the weeks of pregnancy at birth. Save type and timing with the pregnancy, whichever way the mother joined. Date check: when a birth date is far from the due date, ask the mother to confirm the date only. Document the week ranges behind Early, On Time and Late. After a loss: whether, how and when to ask about it (for example the week of pregnancy, optionally and later rather than at the moment of reporting) is for Matresa to decide with clinical and bereavement input.",
    "Keep one entry per condition per pregnancy, with the week of pregnancy when it was diagnosed. The mother sees the conditions she has already reported, adds new ones, and can correct or remove one entered by mistake; a removed condition is marked as removed (with the date) rather than deleted. When a mother picks \u201CSomething else\u201D, let her type the condition she was diagnosed with.",
    "Export Symptoms.SymptomTypeId as the ID (not the name) and document the two symptom tables and the Value scale.",
    "Record both the day a check-in is for and the time it was entered, so backdated check-ins can be told apart. If a day can have more than one check-in, document which one counts, or prevent it, as the specification intends.",
    "Store a skipped blood pressure or weight as empty, never as 0. Check entries at input: refuse impossible values (e.g. systolic outside 60-250 mmHg, diastolic outside 30-150 mmHg or above systolic, weight outside 35\u2013250 kg or the equivalent in lb) and ask the mother to confirm unusual ones; ranges to be confirmed clinically. Keep the existing alert for high readings. Sleep hours: fill it (for example from wearable sleep data) or remove it.",
    "Document the time zone of wearable timestamps (or store it). Export DeviceSource as the device type only (phone or watch). Document how overlapping and re-synced readings are handled.",
    "Confirm the key-to-question map, and record any change to the questionnaire's questions or keys with its date.",
    "Keep each subscription period with its start and end dates, rather than overwriting it. Keep the IsTestAccount flag in every extract and in the live database.",
    "None needed: past entries can be told apart using CreatedAt and StartTime.",
    "Fill AspNetUsers.CreatedAt for all new accounts (if this is not already the case), or document where the start date lives.",
    "Let a mother report the loss of her baby at any time after the birth: switch the app to the same support mode as after a miscarriage or stillbirth, pause baby-related content and reminders, and record the date. Wording and support to be agreed with clinical and bereavement input.",
    "Log each questionnaire event: user, questionnaire, event (shown, reminded, dismissed, completed) and date-time. Include the log in extracts.",
    "Confirm which timing rule is live.",
    "",
    "Save the current pregnancy's ID on each check-in and questionnaire. For wearable readings, which are far more numerous, assigning them by date is enough, provided each pregnancy has clear start and end dates. Until then, records are assigned by a documented date rule.",
    "Select each child table through its parent, so only rows of the agreed population are exported (Symptoms, DailySymptom, PregnancyQuizDatas, including nested answers; apply the same rule to every child table).",
    "Keep every pregnancy as its own row with its dates and outcome; do not overwrite earlier pregnancies. Linking records to the right pregnancy is covered in LK-01.",
    "",
    "Blueberry: say whether the removed values were kept and can be recovered. Matresa: decide which background items to collect, ethnicity at least, with its purpose explained to mothers (special category data).",
    "",
    "Use one dated research-consent field, with wording and version, to define who can be analysed; do not rely on ConsentTo.",
    "Send a manifest with every extract: each table, its row count and the snapshot date, plus a note on any requested table left out and why."),
  owner = c(
    "Blueberry",
    "Matresa (clinical rules) / Blueberry",
    "Matresa / Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Matresa (wording, support) / Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Blueberry",
    "Matresa governance (Blueberry: confirm recoverability)",
    "Blueberry",
    "Matresa governance",
    "Blueberry"),
  priority = c(
    "Medium",
    "High",
    "High",
    "Medium",
    "Medium",
    "High",
    "Medium",
    "Low",
    "Low",
    "Low",
    "Medium",
    "High",
    "High",
    "Medium",
    "Low",
    "High",
    "High",
    "Medium",
    "Low",
    "High",
    "Medium",
    "High",
    "Medium"),
  status = c(
    "Open",
    "Open",
    "Open",
    "Merged into FD-01 (20 Nov)",
    "Open",
    "Open",
    "Open",
    "Open",
    "Later (live data)",
    "Closed",
    "Open",
    "Open",
    "Open",
    "Open",
    "Later (live data)",
    "Open",
    "Open",
    "Later (live data)",
    "Later (live data)",
    "Open",
    "Open",
    "Open",
    "Open"),
  timing = c(
    "Before next extract",
    "Before launch",
    "Before launch",
    "",
    "Before launch (if time)",
    "Before launch",
    "Before launch (if time)",
    "When convenient",
    "When convenient",
    "",
    "Before launch",
    "Before launch",
    "Before launch",
    "When convenient",
    "When convenient",
    "Before launch (if time)",
    "Before next extract",
    "When convenient",
    "When convenient",
    "Before launch",
    "When convenient",
    "Before launch",
    "Before next extract"),
  stringsAsFactors = FALSE
)


# -- D2: the three condition areas --------------------------------------------
DS_D2_AREAS <- data.frame(
  area = c(
    "Perinatal mental health",
    "Gestational diabetes",
    "Pre-eclampsia"),
  focus = c(
    "Add the missing NICE depression question (loss of interest or pleasure) and score the two anxiety questions as NICE does; agree who responds to positive answers before adding anything; consider the EPDS at 6-8 weeks after birth and a short repeat check at about 28 and 36 weeks.",
    "Separate current and previous GDM; record diagnosis timing and treatment; add the two missing NICE risk factors (a previous baby of 4.5 kg or more; family origin).",
    "Complete the NICE checklist, prompt an aspirin discussion with the midwife and record whether aspirin was started; support follow-up after birth."),
  reason = c(
    "The app already asks most of the history that predicts depression after birth and logs daily mood, but it asks only half of the NICE questions, has no check between about 10 weeks and the birth, and no validated outcome after birth.",
    "The app cannot yet tell GDM in this pregnancy from a previous one. After birth, fewer than 1 in 4 women are tested each year, and reminders help.",
    "The strongest predictors are clinic tests the app cannot collect: blood pressure measured in clinic, uterine artery Doppler and a PlGF blood test. Home blood-pressure monitoring did not bring diagnosis forward in two English trials."),
  verdict = c(
    "Selected for D3",
    "Record properly now, score later",
    "Care support, not prediction"),
  stringsAsFactors = FALSE
)

# -- D2: perinatal mental health, candidate information vs current capture ----
DS_D2_PMH <- data.frame(
  candidate = c(
    "Past mental health and treatment",
    "Current and later symptoms",
    "Support and social circumstances",
    "Daily mood and sleep",
    "Birth and neonatal circumstances",
    "Equity variables"),
  capture = c(
    "History exists in Medical History; current treatment and support need clearer capture.",
    "The Pregnancy Questionnaire asks only the first Whooley question (low mood) and raises an alert on either GAD-2 item rather than on the NICE total. No repeat in pregnancy is scheduled.",
    "Postnatal support is partly covered; antenatal support, financial strain and background fields are limited or absent.",
    "Mood is logged daily. Sleep hours are 0 on every profile of the extract.",
    "EventType is an event category, not confirmed delivery mode. Gestational age and neonatal stay need usable capture.",
    "Demographic columns were removed; recovery or prior collection is unresolved."),
  proposal = c(
    "Reuse history; add brief current treatment and support questions.",
    "Add the second Whooley question. Score the GAD-2 as NICE does (total of the two items; 3 or more is positive). Agree a repeat at about 28 and 36 weeks.",
    "Select a small optional set; justify each item and its timing.",
    "Preserve mood wording. Treat sleep as exploratory until a usable source is defined.",
    "Ask once, at the birth report or at sign-up after the birth: birth date, weeks of pregnancy at birth, type of birth, and neonatal unit admission.",
    "Agree optional ethnicity and a minimal background set with governance."),
  stringsAsFactors = FALSE
)

# -- D2: priority collection changes (high) -----------------------------------
DS_D2_PRIORITY <- data.frame(
  gap = c(
    "No agreed response to concerning answers",
    "Incomplete mental-health questions",
    "No standardised postnatal outcome",
    "Uncertain timing and late entry",
    "Optional condition outcomes",
    "History mixed with current pregnancy",
    "Key history not completed",
    "GDM diagnosis detail missing"),
  what = c(
    "Before new assessments, agree who reviews a positive depression or anxiety screen and how quickly, and how an answer to EPDS question 10 (self-harm) is escalated the same day. Confirm permission to use the EPDS in the app.",
    "At the Pregnancy Questionnaire, add the second Whooley question and score the two GAD-2 items as a total (3 or more is positive) instead of alerting on each item.",
    "Propose EPDS at 6-8 weeks from birth. Store items, total, instrument version and completion date.",
    "Confirm the rule that decides when the '6-8 Week' questionnaire appears; schedule it from the birth date. Record how long after the birth a late joiner answered.",
    "At birth and a defined postnatal follow-up, confirm clinician diagnoses in this pregnancy, including explicit none or unknown; record diagnosis and report dates separately.",
    "Split the relevant Pregnancy Questionnaire item into current and previous pregnancy.",
    "Prompt completion or move a small essential set into onboarding.",
    "After a GDM report, ask when diagnosed and treatment: diet, tablets and/or insulin, allowing changes or unknown."),
  burden = c(
    "Enables responsible collection. No additional survey items; service capacity required.",
    "One extra question; scoring the GAD-2 adds none.",
    "A net addition of 6 questions if it replaces the 4-question PHQ-4 at that contact, 10 if not.",
    "Timing changes add no items.",
    "One shared question plus conditional details.",
    "Separates history (a predictor) from this pregnancy.",
    "Reordering need not add questions.",
    "Two or three conditional items; avoid recalled laboratory values."),
  owner = c(
    "Matresa clinical lead and founders",
    "Clinical lead",
    "Clinical lead and product",
    "Product and Blueberry",
    "Clinical lead and product",
    "Clinical lead",
    "Product",
    "Clinical lead"),
  stringsAsFactors = FALSE
)

# -- D2: risks to check in the next collection cycle --------------------------
DS_D2_RISKS <- data.frame(
  risk = c(
    "Participants do not reach the outcome",
    "Added burden reduces participation",
    "Positive responses receive no follow-up",
    "Selection and unequal reach",
    "Inputs are recorded after the outcome"),
  measure = c(
    "Completed assessments in the agreed window / eligible users; also completion / confirmed offers. Report these separately.",
    "Median completion time; abandonment by timepoint; conditional items shown; reasons for declining where volunteered.",
    "Proportion reviewed within the clinically agreed time; unresolved alerts and escalations. Define ownership before collection.",
    "Compare available baseline characteristics for responders and non-responders; retain unknown categories and respect small-cell limits.",
    "Proportion of proposed predictors demonstrably available before the prediction point; separately flag retrospectively entered history."),
  stringsAsFactors = FALSE
)

# -- D3: the use case, and how far today's data support each element ----------
DS_D3_USECASE <- data.frame(
  element = c(
    "Intended use",
    "Outcome",
    "Target population",
    "Prediction time",
    "Forecast horizon",
    "Predictors",
    "Outcome records",
    "Validation approach"),
  proposed = c(
    "A risk estimate that prompts an offer of support and routes the woman to her midwife or GP through a named responder; no diagnosis.",
    "EPDS (or PHQ-9) at 6-8 weeks after the birth, stored item by item; cut-off chosen by the clinical adviser; a screen-positive, not a diagnosis.",
    "(A) women who join in pregnancy; (B) women who join after the birth, before about 6 weeks. Later joiners: detection only.",
    "Six options compared. Matresa chooses, with the clinical adviser, once the action for a flagged woman is agreed.",
    "From the prediction point to the EPDS at 6-8 weeks after the birth: about 34-38 weeks from booking, down to 4-8 weeks from the birth report.",
    "8-12 pre-specified parameters: past depression or anxiety, current symptoms, family history of severe mental illness, support, worry about the birth, age; for route B, birth details.",
    "One validated, dated outcome per woman, with 'not offered' told apart from 'not completed'.",
    "Internal, then temporal (later users), then external (academic partner), then a silent run and an NHS pilot; reported to TRIPOD+AI and checked against PROBAST+AI."),
  ready = c(
    "Not yet: no responder agreed",
    "Not yet: no EPDS; the PHQ-4 is shown about 2 weeks after the birth",
    "Partly: both groups use the app; 8 of 12 beta users joined after the birth",
    "Not yet: no decision; no check at 28 or 36 weeks",
    "Follows from the prediction point",
    "Partly: history held; second Whooley question, repeat checks, support in pregnancy and birth details missing",
    "Not yet: no beta user has an outcome; no log of questionnaires",
    "Not yet"),
  stringsAsFactors = FALSE
)

# -- D3: six candidate prediction points --------------------------------------
DS_D3_POINTS <- data.frame(
  option = c(
    "1",
    "2",
    "3",
    "4",
    "5",
    "6"),
  point = c(
    "Early pregnancy, ~10-12 weeks",
    "About 28 weeks (proposed repeat check)",
    "About 36 weeks (proposed repeat check)",
    "Birth report, 0-2 weeks after the birth",
    "Sign-up after the birth (route B)",
    "Updating prediction"),
  info = c(
    "History; one Whooley question and the GAD-2 today; both Whooley questions once added",
    "Option 1 plus current symptoms scored",
    "Options 1-2 plus later symptoms",
    "Options 1-3 plus birth details",
    "History and birth details only",
    "Re-estimated at each contact (booking, 28 weeks, 36 weeks, birth), as in landmark models"),
  signal = c(
    "Moderate: first-trimester answers predicted depression in pregnancy, AUC 0.74-0.89 in one US app (Krishnamurti 2024; a different outcome)",
    "Likely better than option 1: a risk questionnaire did better from the second trimester (AUC 0.79) than the third (0.71) for disorder 3 months after birth (Reilly 2022)",
    "Strongest in pregnancy: scales at 35-40 weeks gave AUC 0.80 for the EPDS at 6 weeks, a horizon of only 7-11 weeks (Qi 2025)",
    "Adding care details 2 weeks after the birth",
    "No model found for this design",
    "Uses all the information available at each point"),
  time_to_act = c(
    "About 34-38 weeks",
    "About 18-20 weeks",
    "About 10-12 weeks",
    "About 4-8 weeks",
    "0-8 weeks, varies",
    "Shrinks from ~36 to ~6 weeks"),
  reach = c(
    "Only women who join early",
    "Women in the app by 28 weeks",
    "Women in the app by 36 weeks",
    "Women with a birth report",
    "Most current users",
    "All route A women"),
  burden = c(
    "Lowest; questions already asked",
    "Four answers more; needs the new check",
    "Four answers more; little time to arrange support",
    "Close to detection",
    "Often detection, not prediction; must be at least ~2-4 weeks before the outcome",
    "More complex to validate; each point needs its own check"),
  stringsAsFactors = FALSE
)

# -- D3: candidate outcome instruments ----------------------------------------
DS_D3_OUTCOMES <- data.frame(
  instrument = c(
    "EPDS",
    "PHQ-9",
    "PHQ-4 (in the app today)",
    "Health records"),
  accuracy = c(
    "At 11 or more: found 81% of women with major depression; 88% of women without it scored below 11. At 13 or more: 66% and 95% (Levis 2020).",
    "At 10 or more: found 84% of women with depression; 81% of women without it scored below 10. Almost the same as the EPDS where both were given (Wang 2021).",
    "No study validating it in pregnancy or after birth was found.",
    "Count only women who were treated: about 2% of Danish first-time mothers had psychiatric contact or an antidepressant within 6 months, against about 13% with depression in surveys (Munk-Olsen 2022)."),
  licence = c(
    "Copyright of the Royal College of Psychiatrists; in-app use needs permission.",
    "Free to use without a permission request.",
    "In use.",
    "Not available to Matresa."),
  verdict = c(
    "Most widely used and validated; the outcome in most published models.",
    "Free alternative; suits repeated monitoring, but sleep, tiredness and appetite items are changed by pregnancy and a new baby.",
    "Cannot be the outcome.",
    "Not used as the outcome."),
  stringsAsFactors = FALSE
)

# -- D3: model families compared for data like Matresa's ----------------------
DS_D3_FAMILIES <- data.frame(
  family = c(
    "Points score",
    "Penalised logistic regression",
    "Tree ensembles",
    "Neural networks",
    "TabPFN",
    "LLM as predictor"),
  data_needed = c(
    "Few (published score)",
    "Moderate: Riley 2020 calculation",
    "Larger: more parameters",
    "Much larger",
    "Small to moderate (up to ~10,000)",
    "None to fit; unreliable"),
  interpretable = c(
    "Yes",
    "Yes",
    "Partly (feature importance)",
    "No",
    "No",
    "No"),
  evidence = c(
    "ANRQ-R, NICE questions",
    "Matched or beat machine learning in most head-to-heads",
    "Used in most studies; no consistent gain",
    "Rare; no gain on worse than questionnaires",
    "Not yet tested in perinatal depression",
    "One preprint: worse than XGBoost"),
  verdict = c(
    "Transparent baseline",
    "Start here",
    "Pre-specified comparator",
    "Not now",
    "Worth testing as a comparator",
    "Not a calibrated probability"),
  stringsAsFactors = FALSE
)

# -- D3: readiness of Matresa's data today ------------------------------------
DS_D3_READINESS <- data.frame(
  element = c(
    "Population",
    "Follow-up",
    "Predictors: history",
    "Predictors: symptoms",
    "Predictors: mood and sleep",
    "Outcome",
    "Baseline before outcome",
    "Who was offered what"),
  finding = c(
    "23 accounts: 12 beta users and 11 internal test accounts; 8 of 12 beta users joined after the birth",
    "Median 11.5 days between first and last record, 3.5 active days; none active from week 6",
    "Medical History completed for 9 of the 20 accounts with a pregnancy record; women who join after the birth are not offered the Pregnancy Questionnaire",
    "One of the two Whooley questions; GAD-2 and PHQ-4 stored item by item and scoreable; no check between about 10 weeks and the birth",
    "Daily mood used by 10 of 12 beta users, 'Okay' or 'Good' on 92% of check-ins; sleep hours 0 on every profile; about 78 nights of wearable sleep stages from a few users",
    "6-8 Week check: fewer than 5 questionnaires for 11 users past 6 weeks, none from a beta user; no EPDS",
    "No beta user has predictors recorded before a measured outcome",
    "No log of questionnaires shown: 'not offered' and 'not completed' look the same"),
  status = c(
    "partial",
    "missing",
    "partial",
    "partial",
    "partial",
    "missing",
    "missing",
    "missing"),
  stringsAsFactors = FALSE
)

# -- D3: from women with an outcome to women to recruit (target ~850) ---------
DS_D3_FUNNEL <- data.frame(
  reach = c(
    "10%",
    "20%",
    "40%"),
  recruit = c(
    "8,500",
    "4,250",
    "2,150"),
  note = c(
    "Lower bound seen in pregnancy-app studies",
    "In line with Allen 2024 and Krishnamurti 2024",
    "Optimistic case"),
  stringsAsFactors = FALSE
)

# -- D3: months to recruit 4,250 women at 20% reach ---------------------------
DS_D3_TIME <- data.frame(
  new_users_month = c(
    "100",
    "300",
    "1,000"),
  months = c(
    "about 43",
    "about 14",
    "about 4"),
  stringsAsFactors = FALSE
)

# -- D3: the flagging arithmetic (D3 section 3, 1,000 women, 12% screen positive)
# Close to the best published questionnaire model (Andersson 2021).
DS_D3_FLAG <- list(
  n = 1000L, positive = 120L, flagged = 250L,
  true_positive = 90L, false_positive = 160L,
  false_negative = 30L, true_negative = 720L
)


# -- D4: the three UK routes recommended --------------------------------------
DS_D4_ROUTES <- data.frame(
  route = c(
    "King's College London",
    "Born in Bradford",
    "Imperial College London"),
  purpose = c(
    "EMBRACE (digital maternal-health programme covering perinatal depression, GDM and pregnancy hypertension); eLIXIR (linked maternity, mental-health and GP records for over 80,000 pregnancies); PHYLLIS (cardiovascular prevention after high blood pressure or diabetes in pregnancy).",
    "Prioritise the original cohort for glucose outcomes and maternal risk factors. Request a variable list and measurement dates before deciding whether it supports early-pregnancy prediction.",
    "The Women's Health Network is open to external partners. Prof Catherine Williamson brings pregnancy and GDM research expertise; PREG-HEART, with King's, studies maternal heart health."),
  access = c(
    "Through a collaboration agreement. eLIXIR data stay inside the NHS trust, so access is through King's researchers. Costs and timing are not published.",
    "Expression of Interest, then technical, community and executive review, then a data access agreement. Submit 5 weeks before the target executive meeting. Paid access.",
    "Network membership is free to request but does not give data access. Collaboration costs and timing are unconfirmed."),
  stringsAsFactors = FALSE
)

# -- D4: existing datasets worth investigating --------------------------------
DS_D4_DATASETS <- data.frame(
  dataset = c(
    "BASIC (Sweden)",
    "Mom2B (Sweden)",
    "First Baby Study (US)",
    "Born in Bradford (UK)"),
  fit = c(
    "5,492 women. EPDS around pregnancy weeks 17 and 32, then 6 weeks and 6 months after birth. Strong timing match for early postnatal symptoms.",
    "App-based questionnaires, voice recordings and passive smartphone data, designed to predict perinatal depression. Closest to Matresa's approach.",
    "3,006 first-time mothers (Pennsylvania, 2009-2014). EPDS in the third trimester and at 1, 6 and 12 months after birth.",
    "Maternal characteristics, glucose-test values and linked records. Strongest GDM data candidate in this review."),
  limitation = c(
    "Request to the study steering committee through Uppsala. Company eligibility and model use unconfirmed. Participation and dropout limit representativeness.",
    "Requests need approval from the study board and Uppsala University; model use unconfirmed. App data collection was announced to close in December 2025.",
    "Free public-use files, limited to statistical analysis; use in a product is not established. One month after birth is not the 6-8-week outcome.",
    "Formal application and paid access. Much baseline collection was at 26-28 weeks. Check predictor timing, missingness and historic diagnostic definitions."),
  stringsAsFactors = FALSE
)

# -- D4: routes reviewed but not shortlisted ----------------------------------
DS_D4_EXCLUDED <- data.frame(
  route = c(
    "CPRD (GP records with a pregnancy register)",
    "IGEDEPP (France)",
    "ALSPAC (UK), MoBa (Norway), FinnBrain (Finland), All Our Families (Canada)",
    "GUSTO (Singapore), MPEWS (Australia)",
    "UCL / UCLH sleep research"),
  why = c(
    "Open to companies but costly; it holds coded diagnoses rather than questionnaire scores. A reserve once Matresa has its own outcome data.",
    "Baseline taken 2-5 days after birth, so no predictors collected in pregnancy; a gene-environment study.",
    "Rich depression data, but their terms exclude commercial or for-profit use.",
    "Depression measured at 3 months or later after birth, not at 6-8 weeks.",
    "Relevant only to a sleep question; its published work concerns psychosis and mania."),
  stringsAsFactors = FALSE
)

# -- Our reading of what the deliverables do to the plan ----------------------
# This table is Atera's advice, not Caroline's finding. Every row cites the
# deliverable it rests on so the two can be told apart.
DS_IMPACT <- data.frame(
  n = c(
    "1",
    "2",
    "3",
    "4",
    "5",
    "6",
    "7",
    "8",
    "9",
    "10"),
  finding = c(
    "The redaction programme is not on the critical path to the model",
    "Consent, not redaction, is the first blocker",
    "Half the detail already collected is unusable, and the fix is small",
    "The cohort arithmetic has moved a long way from 80",
    "Most users join after the birth, which changes the product claim",
    "The outcome instrument is an open clinical decision, not a settled one",
    "Anxiety cannot be a co-primary forecast target",
    "Equity analysis is currently impossible",
    "The app's power arithmetic is vindicated",
    "External validation has named candidates, and a commercial constraint"),
  evidence = c(
    "The January route is a free-text pipeline: its layers match names, GPs and places inside a person's own text. D1 section 3 says Extract 02 was structured fields only, no free text, audio or transcripts. The voice material it was built for sits in D3 section 7 as a later research question.",
    "HC-06: the research consent field is False for every account, including beta users who consented outside the app. No field currently defines who may lawfully be analysed.",
    "LK-07: 54% of tracked symptom rows, 48% of ticked symptoms and 44% of Pregnancy Questionnaire answers have no parent record. The cause looks like the export filtering parent tables by population but not their child tables.",
    "D3 section 5: about 850 women with a validated outcome to test a score, 800-1,200 to develop one, and 4,250 to recruit at 20% reach. Observed engagement is a median 3.5 active days, with nobody active from week 6.",
    "8 of 12 beta users joined after the birth. D3 calls route B 'often detection, not prediction'.",
    "D3 section 2 leaves EPDS against PHQ-9 to the clinical adviser; the EPDS needs Royal College of Psychiatrists permission. The PHQ-4 shown today has no perinatal validation Caroline could find.",
    "D3 section 2: the GAD-2 finds 26-38% of anxiety disorders at the NICE cut-off, and no model was found that predicts a postnatal anxiety disorder from pregnancy answers in a general maternity population.",
    "HC-03: the 20 demographic columns were removed on 5 October, so there are no ethnicity, deprivation or education covariates. D3's example plan requires results reported by group.",
    "Our power module uses 100 events at 13% prevalence (770 women); D3 uses 100 events at 12% (about 850). Same method, same source (Collins 2016).",
    "BASIC is a strong timing match at 5,492 women. But ALSPAC, MoBa, FinnBrain and All Our Families exclude for-profit use, and Mom2B's collection closed in December 2025."),
  hits = c(
    "Redaction Programme; the January-to-March Gantt",
    "Redaction Programme; Programme Readiness governance gate",
    "Programme Readiness; Model Lab inputs",
    "Programme Readiness cohort tab; Model Lab sample-size sweep",
    "Maternal Health Monitor; Model Lab prediction time",
    "Model Lab; Maternal Health Monitor measurement spine",
    "Maternal Health Monitor; Model Lab",
    "Model Lab validation plan",
    "Programme Readiness (confirms, does not change)",
    "Model Lab validation ladder"),
  change = c(
    "Separate the two tracks. Re-justify the January plan on its own terms (voice and free-text research, or a general safety capability), not as a prerequisite for modelling. The governance half - consent, release agreements, column-dropping - does stay on the critical path.",
    "Put HC-06 ahead of the redaction build. It is a decision, not a build, and it is Matresa-owned.",
    "Raise LK-07 with Blueberry as a one-line export change. It recovers about half the detail rows already collected.",
    "Re-baseline the programme horizon on D3's recruitment table rather than on the 80 confirmed patients.",
    "Add entry route A versus B as an explicit open decision, and show route B separately wherever the app reports prediction.",
    "Present the outcome instrument as an open decision in the Model Lab, and start the EPDS permission question now because it has a lead time.",
    "Demote anxiety to a secondary outcome throughout, and stop presenting GAD-7 as a co-primary forecast target.",
    "Ask Matresa whether the dropped columns can be recovered. This is time-critical: the data may already be unrecoverable.",
    "No change needed. Keep the 100-event floor and the optimism correction as they are.",
    "Record BASIC, Mom2B and First Baby Study as candidates, with the commercial exclusion noted against the datasets that carry it."),
  source = c(
    "ours",
    "ours",
    "ours",
    "ours",
    "ours",
    "ours",
    "ours",
    "ours",
    "ours",
    "ours"),
  stringsAsFactors = FALSE
)

# -- Computed figures ---------------------------------------------------------
# The guide's rule: numbers quoted in page text are computed from the data at
# load time, never typed into the text.

ds_issue_counts <- function(issues = DS_ISSUES) {
  p <- table(factor(issues$priority, levels = c("High", "Medium", "Low")))
  list(total = nrow(issues), high = as.integer(p[["High"]]),
       medium = as.integer(p[["Medium"]]), low = as.integer(p[["Low"]]),
       open = sum(grepl("^Open", issues$status)),
       matresa = sum(grepl("Matresa", issues$owner)),
       blueberry = sum(grepl("Blueberry", issues$owner)))
}

# D3's floor: at least 100 outcome events (Collins 2016) at about 12%
# prevalence (Woody 2017). Reported as "about 850" in D3 section 5.
ds_outcome_target <- function(prevalence = DS_META$prevalence,
                              min_events = DS_META$min_events) {
  ceiling(min_events / prevalence)
}

# How far the confirmed cohort gets towards that floor.
ds_cohort_shortfall <- function(confirmed, prevalence = DS_META$prevalence) {
  target <- ds_outcome_target(prevalence)
  list(confirmed = confirmed, target = target,
       share = confirmed / target, shortfall = target - confirmed)
}

# The flagging arithmetic, as sensitivity and positive predictive value.
ds_flag_rates <- function(f = DS_D3_FLAG) {
  list(sensitivity = f$true_positive / f$positive,
       ppv         = f$true_positive / f$flagged,
       per_true    = f$false_positive / f$true_positive)
}

ds_readiness_counts <- function(r = DS_D3_READINESS) {
  list(ready = sum(r$status == "have"), partly = sum(r$status == "partial"),
       not_yet = sum(r$status == "missing"), total = nrow(r))
}

# -- A marker for content taken from a delivered document ---------------------
# sim_badge()'s opposite. The validator requires every analysis page to carry
# one label or the other; this one says the figures are real.
source_badge <- function(note = NULL) {
  tags$span(class = "source-badge",
            icon("file-lines"), " FROM DELIVERABLES",
            if (!is.null(note)) tags$span(class = "sim-badge-note",
                                          paste0(" \u00B7 ", note)))
}


# -- Sources: the delivered documents -----------------------------------------
DS_DOCUMENTS <- data.frame(
  ref = c(
    "Tamen, C. (2026a) Matresa Deliverable 1: data collection and structure - what the extract shows. Final v1, November 2026. Health data science consultancy.",
    "Tamen, C. (2026b) Matresa Deliverable 1 working workbook. Version 1.1, 20 November 2026. Tabs: Read me, Sources, Fields, Issues, preg_questionnaire_map.",
    "Tamen, C. (2026c) Matresa Deliverable 2: research data gaps. Final v1. Health data science consultancy.",
    "Tamen, C. (2026d) Matresa Deliverable 3: perinatal mental health prediction feasibility brief. Final v1. Health data science consultancy.",
    "Tamen, C. (2026e) Matresa Deliverable 4: external research routes. Final. Health data science consultancy.",
    "Blueberry (2026) Matresa application specification v1.5, schema and data dictionary v3, and Extract 02 (15 October 2026)."),
  stringsAsFactors = FALSE
)

# -- Sources: literature cited for the figures reproduced here ----------------
DS_LITERATURE <- data.frame(
  ref = c(
    "Allen, A. et al. (2024) Prediction of depressive symptoms in the next 30 days of pregnancy from history, daily mood and diary text. [Cited in Tamen 2026d.]",
    "Andersson, S. et al. (2021) Predicting women with depressive symptoms postpartum with machine learning methods. [Cited in Tamen 2026d.]",
    "Ayers, S. et al. (2024) Measurement of anxiety in pregnancy and after birth: a comparison of instruments. [Cited in Tamen 2026d.]",
    "Collins, G.S. et al. (2016) 'Sample size considerations for the external validation of a multivariable prognostic model', Statistics in Medicine. [Basis for the 100-event floor.]",
    "Collins, G.S. et al. (2024) 'TRIPOD+AI statement: updated guidance for reporting clinical prediction models', BMJ.",
    "Fawcett, E.J. et al. (2019) 'The prevalence of anxiety disorders during pregnancy and the postpartum period', Journal of Clinical Psychiatry.",
    "Hinkle, S.N. et al. (2017) Validity of self-reported gestational diabetes and treatment after pregnancy. [Cited in Tamen 2026c.]",
    "Hollmann, N. et al. (2025) 'Accurate predictions on small data with a tabular foundation model', Nature.",
    "Krishnamurti, T. et al. (2024) Prediction of first-time depression later in pregnancy from first-trimester app answers. [Cited in Tamen 2026d.]",
    "Levis, B. et al. (2020) 'Accuracy of the Edinburgh Postnatal Depression Scale for screening to detect major depression: individual participant data meta-analysis', BMJ, 371, m4022.",
    "Matsuo, K. et al. (2022) Comparison of regression and machine learning in 10,013 Japanese women. [Cited in Tamen 2026d.]",
    "Moons, K.G.M. et al. (2025) 'PROBAST+AI: an assessment tool for prediction models using regression or artificial intelligence methods', BMJ.",
    "Munk-Olsen, T. et al. (2022) Psychiatric contact and antidepressant treatment after childbirth in Danish registers. [Cited in Tamen 2026d.]",
    "Nath, S. et al. (2018) Accuracy of the GAD-2 for detecting anxiety disorders in pregnancy. [Cited in Tamen 2026d.]",
    "O'Connor, E. et al. (2019) 'Interventions to prevent perinatal depression: evidence report and systematic review for the US Preventive Services Task Force', JAMA.",
    "Qi, W. et al. (2025) Prediction of EPDS 11 or more at 6 weeks from late-pregnancy symptoms, one Chinese hospital. [Cited in Tamen 2026d.]",
    "Reilly, N. et al. (2022) Antenatal psychosocial risk assessment and prediction of disorder three months after birth. [Cited in Tamen 2026d.]",
    "Riley, R.D. et al. (2020) 'Calculating the sample size required for developing a clinical prediction model', BMJ, 368, m441.",
    "Seifu, B.L. et al. (2026) External validation of the Teede gestational diabetes risk score across 11 settings. [Cited in Tamen 2026c.]",
    "Snell, K.I.E. et al. (2020) Prediction models for pre-eclampsia using history alone in UK data. [Cited in Tamen 2026c.]",
    "Stuart, J.J. et al. (2024) Agreement between self-reported and clinician-diagnosed pre-eclampsia. [Cited in Tamen 2026c.]",
    "Tan, M.Y. et al. (2018) 'Screening for pre-eclampsia by maternal factors and biomarkers at 11-13 weeks' gestation', Ultrasound in Obstetrics and Gynecology.",
    "Wang, S. et al. (2021) Comparison of the PHQ-9 and EPDS where both were administered, pregnancy and postpartum pooled. [Cited in Tamen 2026d.]",
    "Wang, S. et al. (2026) Review of 13 studies comparing machine learning and regression for perinatal depression prediction. [Cited in Tamen 2026d.]",
    "Woody, C.A. et al. (2017) 'A systematic review and meta-regression of the prevalence and incidence of perinatal depression', Journal of Affective Disorders.",
    "Zhang, Y. et al. (2021) Prediction of postpartum depression from US records, tested in other health systems. [Cited in Tamen 2026d.]"),
  stringsAsFactors = FALSE
)

# -- Sources: guidance referenced ---------------------------------------------
DS_GUIDANCE <- data.frame(
  ref = c(
    "MBRRACE-UK (2026) Saving Lives, Improving Mothers' Care. Maternal mortality surveillance report.",
    "National Institute for Health and Care Excellence (2014, updated) CG192: Antenatal and postnatal mental health - clinical management and service guidance.",
    "National Institute for Health and Care Excellence (2015) NG3: Diabetes in pregnancy - management from preconception to the postnatal period.",
    "National Institute for Health and Care Excellence (2019) NG133: Hypertension in pregnancy - diagnosis and management.",
    "National Institute for Health and Care Excellence (2021) NG194: Postnatal care.",
    "National Institute for Health and Care Excellence (2016) QS115: Antenatal and postnatal mental health quality standard.",
    "Scottish Intercollegiate Guidelines Network (2024) SIGN 169: Perinatal mental health conditions.",
    "UK National Screening Committee (2026) Recommendations, March 2026."),
  stringsAsFactors = FALSE
)

