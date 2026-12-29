# R/flows_app.R
# ===============================================================================
# Every module diagram as an animated flow spec (engine: R/flow.R + www/js/flow.js,
# adapted from AgentForge Academy). These replace the v3.5 story-player diagrams.
# Figures follow Caroline Tamen's final deliverables (D1-D4, 23 December 2026)
# where they differ from earlier drafts: wearables 99% from fewer than 5 accounts,
# outcome EPDS (or PHQ-9) at 6-8 weeks after the birth, about 850 women with an
# outcome to test a score.
# ===============================================================================

# Embed a diagram inside any module page, on the light theme
app_flow_block <- function(key, id, title = NULL, note = NULL, compact = FALSE, col = "#B23B22") {
  spec <- APP_FLOWS[[key]]
  if (is.null(spec)) return(tags$div(class = "flow-err", paste("Unknown diagram:", key)))
  tags$div(class = "mx-embed", style = sprintf("--gc:%s;--gt:%s;", col, mx_tint(col, 0.10)),
    if (!is.null(title)) tags$h4(class = "mx-embed-h", icon("diagram-project"), " ", title),
    if (!is.null(note)) tags$p(class = "mx-muted", note),
    flow_ui(spec, id = id, compact = compact))
}

APP_FLOWS <- list()

# ---------------------------------------------------------------- programme map (home)
APP_FLOWS$home <- flow("The Matresa programme on one page",
  lanes = c(app = "App and data", ds = "Evidence (D1-D4)", red = "PII redaction", pred = "Prediction (D3)", care = "Care and safety"),
  nodes = list(
    N("app", "Matresa app (Blueberry)", "check-ins, questionnaires, wearables, voice", "process", "app", 1),
    N("x02", "Extract 02, 15 Oct 2026", "23 accounts: 12 beta, 11 test", "store", "app", 2),
    N("lab", "Data Processing Lab", "profiling pipeline, ported from D1", "monitor", "app", 3),
    N("d1", "D1 Data collection", "23 issues, 9 high priority", "data", "ds", 1),
    N("d2", "D2 Research data gaps", "what to collect, at what burden", "data", "ds", 2),
    N("d4", "D4 External routes", "KCL, Born in Bradford, Imperial", "external", "ds", 3),
    N("cons", "Research consent field (HC-06)", "False for every account today", "guard", "red", 1),
    N("route", "Seven-step redaction route", "London, fail closed", "guard", "red", 2),
    N("rel", "Signed release record", "earliest week of 26 Jan 2027", "monitor", "red", 3),
    N("d3", "D3 Feasibility", "EPDS or PHQ-9 at 6-8 weeks", "model", "pred", 1),
    N("coh", "~850 women with an outcome", "to test a score", "store", "pred", 2),
    N("mdl", "Points score, validated", "internal to NHS pilot", "model", "pred", 3),
    N("resp", "Named responder", "same-day route for self-harm answers", "actor", "care", 1),
    N("mon", "Maternal Health Monitor", "monitoring and detection now", "service", "care", 2)),
  edges = list(E("app", "x02", "export"), E("x02", "lab", "profile"), E("lab", "d1", "same checks"), E("d1", "d2", "gaps"), E("d2", "d3", "measures"),
               E("x02", "cons", "who may be analysed", "control"), E("cons", "route"), E("route", "rel"), E("rel", "d3", "free text, later", "event"),
               E("d3", "coh", "measure well first"), E("coh", "mdl"), E("d4", "mdl", "external validation", "feedback"),
               E("resp", "coh", "before any outcome", "control"), E("d2", "mon", "monitoring"), E("mdl", "mon", "risk, after review", "event")),
  steps = list(
    S("The app and its extract", "Extract 02 came from the pre-launch database: 12 consented beta users and 11 internal test accounts, structured fields only.", c("app", "x02"), c("app>x02")),
    S("Profile it the same way every time", "The Data Processing Lab runs Caroline's D1 checks so each new extract is judged by the same rules.", c("x02", "lab", "d1"), c("x02>lab", "lab>d1")),
    S("Evidence turns into what to collect", "D1 finds the defects, D2 says what to collect and when, D3 decides what a model needs.", c("d1", "d2", "d3"), c("d1>d2", "d2>d3")),
    S("Consent comes before redaction", "No field yet defines who may be analysed. Fixing HC-06 is a decision, not a build, and it blocks everything after it.", c("x02", "cons", "route"), c("x02>cons", "cons>route")),
    S("Redaction is its own track", "The route makes free text safe to reuse. It is not on the critical path to the first model, which uses structured answers.", c("route", "rel", "d3"), c("route>rel", "rel>d3")),
    S("Measure well, then model", "About 850 women with a validated outcome are needed to test a score; developing a new one needs about 800-1,200.", c("d3", "coh", "mdl"), c("d3>coh", "coh>mdl")),
    S("Validate outside Matresa", "D4's academic routes give external validation once Matresa has its own outcomes.", c("d4", "mdl"), c("d4>mdl")),
    S("Safety first, monitoring now", "A named responder must exist before any outcome is collected. Monitoring and detection can run today; prediction comes later.", c("resp", "coh", "mon", "d2", "mdl"), c("resp>coh", "d2>mon", "mdl>mon"))),
  ambient = TRUE)

# ---------------------------------------------------------------- redaction route (Redaction Programme)
APP_FLOWS$redaction_route <- flow("Free-text redaction route: seven layers, each catching what the one before cannot",
  lanes = c(inp = "Input", det = "Deterministic layers", mod = "Model layer", asr = "Assurance", out = "Output"),
  nodes = list(
    N("c1", "Select fields", "consented people only", "data", "inp", 1),
    N("c2", "Drop columns", "names, tokens, audio", "guard", "det", 1),
    N("c3", "Match known values", "own name, GP, midwife, places", "process", "det", 2),
    N("c4", "Pattern rules", "email, phone, postcode, NHS no., URL", "process", "det", 3),
    N("c5", "Model in London", "Claude Opus 5.5, eu-west-2; spans only", "model", "mod", 2),
    N("c6", "Check", "re-run layers 3 and 4; human sample", "monitor", "asr", 2),
    N("c7", "Hold queue", "fails closed", "guard", "asr", 3),
    N("c8", "Release", "signed release record", "store", "out", 2)),
  edges = list(E("c1", "c2", "free text"), E("c2", "c3", "stripped"), E("c3", "c4", "known hits"), E("c4", "c5", "patterns"), E("c5", "c6", "spans"),
               E("c6", "c7", "fails", "control"), E("c6", "c8", "clean"), E("c7", "c5", "re-run", "feedback")),
  steps = list(
    S("Seven layers between raw text and release", "Every record passes every layer; nothing skips ahead.", c("c1", "c2", "c3", "c4", "c5", "c6", "c7", "c8"), character(0)),
    S("One diary entry travels the route", "Consented records only; identifier columns are dropped before any text is read.", c("c1", "c2", "c3"), c("c1>c2", "c2>c3")),
    S("The rules know each person's own details", "Matching the person's own name, GP and places is more reliable than any model.", c("c3", "c4"), c("c3>c4")),
    S("Pattern rules need no model at all", "Formatted identifiers are caught by rules, which also cuts the model's load.", c("c4", "c5"), c("c4>c5")),
    S("The model only lists spans", "Code does the replacing and logs hold counts, never text.", c("c5", "c6"), c("c5>c6")),
    S("Anything still matching is held", "Failures go to the hold queue and are re-run, never released.", c("c6", "c7", "c5"), c("c6>c7", "c7>c5")),
    S("Text safe to reuse, with a decision trail", "Clean records wait for the signed release record.", c("c6", "c8"), c("c6>c8"))),
  ambient = TRUE)

# ---------------------------------------------------------------- intelligence layer (Monitor)
APP_FLOWS$intelligence_layer <- flow("From signals to outputs: everything passes through the longitudinal record",
  lanes = c(sig = "Signals (D1 status)", rec = "Record", out = "Outputs (D3 tasks)"),
  nodes = list(
    N("s1", "Validated questionnaire", "EPDS or PHQ-9: not collected yet", "data", "sig", 1),
    N("s2", "Daily check-ins", "73 from 10 of 12 beta users", "data", "sig", 2),
    N("s3", "Health history", "Medical History: 9 of 20 pregnancies", "data", "sig", 3),
    N("s4", "Wearables", "116,788 readings; 99% from <5 accounts", "data", "sig", 4),
    N("s5", "App engagement", "median 3.5 active days", "data", "sig", 5),
    N("r1", "Longitudinal record", "one row per pregnancy; dated", "store", "rec", 3),
    N("o1", "Monitoring", "change between NHS contacts", "monitor", "out", 1),
    N("o2", "Detection", "symptoms now", "service", "out", 2),
    N("o3", "Prediction", "a later outcome, before it starts", "model", "out", 3),
    N("o4", "Care support and safeguarding", "named responder, same day", "guard", "out", 5)),
  edges = list(E("s1", "r1", "scores"), E("s2", "r1", "mood"), E("s3", "r1", "history"), E("s4", "r1", "sleep, HR"), E("s5", "r1", "events"),
               E("r1", "o1", "trends"), E("r1", "o2", "elevated"), E("r1", "o3", "risk"), E("s1", "o4", "self-harm item", "control"), E("o3", "r1", "outcome", "feedback")),
  steps = list(
    S("Five signals, one record, four tasks", "D3 keeps detection, prediction, monitoring and care support apart because each needs a different design.", c("s1", "s2", "s3", "s4", "s5", "r1"), character(0)),
    S("Every signal joins the same record", "Check-ins are the richest real-user source today; most other signals are thin.", c("s2", "s3", "s4", "s5", "r1"), c("s2>r1", "s3>r1", "s4>r1", "s5>r1")),
    S("The outcome questionnaire is missing", "No beta user has a validated outcome. The PHQ-4 shown about two weeks after birth has no perinatal validation.", c("s1", "r1"), c("s1>r1")),
    S("Monitoring and detection are reachable now", "They need the record, not a trained model.", c("r1", "o1", "o2"), c("r1>o1", "r1>o2")),
    S("Prediction needs outcomes first", "A score can be tested once about 850 women have a validated outcome.", c("r1", "o3"), c("r1>o3", "o3>r1")),
    S("The self-harm item bypasses everything", "EPDS question 10 or PHQ-9 question 9 goes to a named responder the same day.", c("s1", "o4"), c("s1>o4"))))

# ---------------------------------------------------------------- prediction pipeline (Model Lab)
APP_FLOWS$prediction_pipeline <- flow("Prediction pipeline (D3 example plan) and where it quietly goes wrong",
  lanes = c(pop = "Population", pred = "Predictors", fit = "Model", val = "Validation"),
  nodes = list(
    N("a", "Route A: join in pregnancy", "prediction possible", "actor", "pop", 1),
    N("b", "Route B: join after birth", "often detection, not prediction", "actor", "pop", 2),
    N("pp", "Prediction point", "one of six options; Matresa chooses", "guard", "pred", 1),
    N("x", "8-12 pre-specified parameters", "history, Whooley x2, GAD-2, support, age", "data", "pred", 2),
    N("lk", "Leakage rule", "only answers before the point", "guard", "pred", 3),
    N("m", "Penalised logistic regression", "turned into a points score", "model", "fit", 1),
    N("cmp", "Comparators agreed in advance", "NICE questions; boosting; TabPFN", "model", "fit", 2),
    N("o", "Outcome at 6-8 weeks", "EPDS or PHQ-9, item by item", "store", "fit", 3),
    N("v", "Validation ladder", "internal, temporal, external, silent, NHS", "monitor", "val", 2)),
  edges = list(E("a", "pp"), E("b", "pp", "if before ~6 weeks", "event"), E("pp", "x"), E("x", "lk"), E("lk", "m", "predictors"), E("lk", "cmp"),
               E("m", "v", "risks"), E("cmp", "v"), E("o", "v", "labels"), E("v", "m", "recalibrate", "feedback")),
  steps = list(
    S("Two ways in", "Most beta users joined after the birth (route B), where a prediction is often really detection.", c("a", "b", "pp"), c("a>pp", "b>pp")),
    S("Fix the prediction point first", "Six options trade signal against time to act; Matresa chooses once the action for a flagged woman is agreed.", c("pp", "x"), c("pp>x")),
    S("Predictors chosen from evidence, not data", "About 8-12 parameters, pre-specified; an unanswered question stays missing, never 'no'.", c("x", "lk"), c("x>lk")),
    S("The leakage rule", "Only answers recorded before the prediction point; data split by woman, never by record.", c("lk", "m", "cmp"), c("lk>m", "lk>cmp")),
    S("A simple main model", "Penalised logistic regression, which can become a points score; it must beat the NICE questions as asked.", c("m", "cmp"), character(0)),
    S("Validate in steps", "Internal (bootstrap), temporal, external with an academic partner, a silent run, then an NHS pilot; TRIPOD+AI and PROBAST+AI.", c("m", "cmp", "o", "v"), c("m>v", "cmp>v", "o>v", "v>m"))),
  ambient = TRUE)

# ---------------------------------------------------------------- programme loop (Readiness)
APP_FLOWS$programme_flow <- flow("How the plans fit together: a loop that should close",
  lanes = c(def = "Define", sup = "Supply", test = "Test", dec = "Decide"),
  nodes = list(
    N("a1", "Academic lead", "defines what the model needs", "actor", "def", 1),
    N("a2", "Data owner (Blueberry)", "supplies the extract", "actor", "sup", 1),
    N("a3", "Data science", "tests the supply (D1)", "process", "test", 1),
    N("a4", "Gap register", "23 issues; what is missing", "data", "test", 2),
    N("a5", "Change request", "prioritised by evidence and burden (D2)", "process", "dec", 2),
    N("a6", "Controller (Matresa)", "decides and signs", "actor", "dec", 1)),
  edges = list(E("a1", "a2", "what it needs", "control"), E("a2", "a3", "what exists"), E("a3", "a4", "what is missing"), E("a4", "a5", "prioritise"),
               E("a5", "a6", "approve", "control"), E("a6", "a2", "build it", "control"), E("a5", "a1", "check", "feedback")),
  steps = list(
    S("Six parties, one loop", "Ambition is coherent; the sequence is out of step.", c("a1", "a2", "a3", "a4", "a5", "a6"), character(0)),
    S("The model definition reaches the data owner", "What the model needs becomes a request for data.", c("a1", "a2", "a3"), c("a1>a2", "a2>a3")),
    S("Testing the supply produces the gap register", "D1's workbook holds 23 issues; 9 are high priority.", c("a3", "a4"), c("a3>a4")),
    S("Gaps must become change requests", "D2 weighs each change by evidence and by the burden on mothers.", c("a4", "a5", "a1"), c("a4>a5", "a5>a1")),
    S("Closing the loop", "Matresa approves and Blueberry builds; the register becomes the next version of the schema.", c("a5", "a6", "a2"), c("a5>a6", "a6>a2"))),
  ambient = TRUE)

# ---------------------------------------------------------------- data readiness (Readiness)
APP_FLOWS$data_readiness <- flow("From extract to analysis table: what the rules remove, and what that costs",
  lanes = c(raw = "Extract", rule = "Rules", link = "Linkage", out = "Result"),
  nodes = list(
    N("d1", "Extract 02", "23 accounts profiled", "store", "raw", 2),
    N("d2", "Cleaning rules", "zeros, placeholder dates, per-account wearables", "process", "rule", 2),
    N("d6", "Held for review", "duplicates, impossible values", "guard", "rule", 3),
    N("d3", "Linked records", "joined through their parent", "data", "link", 1),
    N("d4", "Orphan rows (LK-07)", "54%, 48%, 44% of three detail tables", "external", "link", 3),
    N("d5", "Analysis table", "one row per pregnancy", "store", "out", 2)),
  edges = list(E("d1", "d2", "raw"), E("d2", "d3", "cleaned"), E("d2", "d6", "flagged", "control"), E("d3", "d5", "usable"), E("d3", "d4", "cannot link", "event"), E("d6", "d2", "re-check", "feedback")),
  steps = list(
    S("Between the extract and the model", "Every rule is written down, versioned and counted.", c("d1", "d2"), c("d1>d2")),
    S("A zero read as a value biases every summary", "Blood pressure, weight and sleep stored as 0 when skipped (FD-06) become missing.", c("d2", "d6"), c("d2>d6", "d6>d2")),
    S("Records link through their parent", "Check-ins, questionnaires and symptoms join to a person and, once LK-01 is fixed, to a pregnancy.", c("d2", "d3"), c("d2>d3")),
    S("Orphan rows shrink the cohort without warning", "About half of the detail rows in three tables cannot reach a person; a one-line export change recovers them.", c("d3", "d4"), c("d3>d4")),
    S("A table you can defend", "Nothing is dropped silently; every removal has a count.", c("d3", "d5"), c("d3>d5"))))

# ---------------------------------------------------------------- D1 extract review (Data Science)
APP_FLOWS$d1_review <- flow("D1: how the extract was checked and what came out",
  lanes = c(rec = "Received", chk = "Checks (six notebooks)", fnd = "Findings", act = "Actions"),
  nodes = list(
    N("x", "Extract 02 (CSV)", "structured fields only", "store", "rec", 2),
    N("n1", "1 Load and schema", "did we get what we asked for?", "process", "chk", 1),
    N("n2", "2 Identifiers and free text", "hidden typed text?", "guard", "chk", 2),
    N("n4", "4 Linkage and integrity", "do records reach a person?", "process", "chk", 3),
    N("n6", "3, 5, 6 Profile to follow-up", "missing, consistency, outcomes", "monitor", "chk", 4),
    N("f1", "Matches the request bar 3 gaps", "no identifiers found", "data", "fnd", 1),
    N("f2", "About half of detail rows orphaned", "LK-07", "external", "fnd", 3),
    N("f3", "No beta user has an outcome", "no condition can be modelled yet", "data", "fnd", 4),
    N("fx", "Seven high-priority fixes", "mostly Blueberry export rules", "process", "act", 2),
    N("q", "Four points before a model", "who, which outcome, offered, predictors", "guard", "act", 4)),
  edges = list(E("x", "n1"), E("n1", "n2"), E("n2", "n4"), E("n4", "n6"), E("n1", "f1"), E("n4", "f2"), E("n6", "f3"), E("f2", "fx"), E("f1", "fx"), E("f3", "q")),
  steps = list(
    S("The extract arrives", "Extract 02, taken on 15 October 2026 from the pre-launch database; no free text, audio or transcripts.", c("x", "n1"), c("x>n1")),
    S("Did we get what we asked for?", "Every requested field arrived for the tables delivered; three requested items are missing.", c("n1", "f1"), c("n1>f1")),
    S("Is anything identifying hidden?", "No emails, phone or NHS numbers, postcodes or web links were found in any text field.", c("n1", "n2"), c("n1>n2")),
    S("Do records reach a person?", "Detail rows were exported without their parent records: 54%, 48% and 44% orphaned.", c("n2", "n4", "f2"), c("n2>n4", "n4>f2")),
    S("Can anything be modelled?", "No beta user has a recorded outcome in any condition area.", c("n4", "n6", "f3"), c("n4>n6", "n6>f3")),
    S("What to fix, and what to decide", "Seven high-priority fixes, and four points to settle before a prediction model.", c("f1", "f2", "fx", "f3", "q"), c("f1>fx", "f2>fx", "f3>q"))))

# ---------------------------------------------------------------- D3 validation ladder (Data Science)
APP_FLOWS$d3_ladder <- flow("D3: from idea to use, one rung at a time",
  lanes = c(dev = "Develop", chk = "Check", ext = "External", live = "In use"),
  nodes = list(
    N("plan", "Example analysis plan", "agreed before any data", "data", "dev", 1),
    N("fit", "Fit on Matresa users", "penalised regression, points score", "model", "dev", 2),
    N("int", "Internal validation", "bootstrap", "monitor", "chk", 1),
    N("tmp", "Temporal validation", "later users; entry route", "monitor", "chk", 2),
    N("ext", "External validation", "academic partner (D4)", "external", "ext", 2),
    N("sil", "Silent run in the app", "scores not shown", "guard", "live", 1),
    N("nhs", "NHS pilot", "with a named responder", "service", "live", 2)),
  edges = list(E("plan", "fit"), E("fit", "int"), E("int", "tmp"), E("tmp", "ext"), E("ext", "sil"), E("sil", "nhs")),
  steps = list(
    S("Agree the plan first", "Predictors, comparators, data rules and performance measures are fixed before any data are analysed.", c("plan", "fit"), c("plan>fit")),
    S("Check on the same users", "Bootstrap internal validation corrects for optimism.", c("fit", "int"), c("fit>int")),
    S("Check on later users", "Temporal validation and checks by entry route show whether the score travels.", c("int", "tmp"), c("int>tmp")),
    S("Check outside Matresa", "An academic partner tests it on data it has never seen.", c("tmp", "ext"), c("tmp>ext")),
    S("Run it silently, then pilot", "Scores are computed but not shown, then piloted with an NHS service. A risk score would probably make the app a medical device.", c("ext", "sil", "nhs"), c("ext>sil", "sil>nhs"))),
  ambient = TRUE)

# ---------------------------------------------------------------- D4 routes (Data Science)
APP_FLOWS$d4_routes <- flow("D4: external research routes and datasets",
  lanes = c(m = "Matresa", uk = "UK routes", ds = "Datasets to investigate", no = "Not shortlisted"),
  nodes = list(
    N("mt", "Matresa", "no outreach made yet", "actor", "m", 2),
    N("kcl", "King's College London", "EMBRACE, eLIXIR, PHYLLIS", "external", "uk", 1),
    N("bib", "Born in Bradford", "EoI, reviews, paid access", "external", "uk", 2),
    N("imp", "Imperial College London", "Women's Health Network", "external", "uk", 3),
    N("basic", "BASIC (Sweden)", "5,492 women; EPDS at 6 weeks", "store", "ds", 1),
    N("mom2b", "Mom2B (Sweden)", "app, voice, passive data", "store", "ds", 2),
    N("fbs", "First Baby Study (US)", "3,006 mothers; public files", "store", "ds", 3),
    N("ex", "ALSPAC, MoBa, FinnBrain, AOF", "exclude commercial use", "guard", "no", 2)),
  edges = list(E("mt", "kcl"), E("mt", "bib"), E("mt", "imp"), E("kcl", "basic", "validation", "event"), E("bib", "fbs", "", "event"), E("imp", "mom2b", "", "event"), E("mt", "ex", "blocked", "control")),
  steps = list(
    S("Three UK routes", "King's, Born in Bradford and Imperial are recommended; none is yet confirmed.", c("mt", "kcl", "bib", "imp"), c("mt>kcl", "mt>bib", "mt>imp")),
    S("Datasets worth investigating", "BASIC is the strongest timing match for early postnatal symptoms; Mom2B is closest to Matresa's approach.", c("kcl", "basic", "imp", "mom2b", "bib", "fbs"), c("kcl>basic", "imp>mom2b", "bib>fbs")),
    S("Commercial terms matter", "Several rich cohorts exclude for-profit use, and Mom2B's app collection closed in December 2025.", c("mt", "ex"), c("mt>ex"))))

# ---------------------------------------------------------------- deliverables chain (Data Science handover)
APP_FLOWS$handover <- flow("How the four deliverables build on each other",
  lanes = c(d1 = "D1", d2 = "D2", d3 = "D3", d4 = "D4"),
  nodes = list(
    N("a", "What the extract shows", "23 issues; fixes", "data", "d1", 1),
    N("b", "What to collect, when, at what burden", "three condition areas", "data", "d2", 1),
    N("c", "One use case, feasibility, example plan", "perinatal mental health", "model", "d3", 1),
    N("d", "Partners and datasets", "external validation", "external", "d4", 1)),
  edges = list(E("a", "b", "defects and gaps"), E("b", "c", "measures"), E("c", "d", "validation need")),
  steps = list(S("D1 profiles the data", "It finds what is there and what is broken.", c("a"), character(0)),
               S("D2 says what to collect", "Changes are weighed by evidence and burden.", c("a", "b"), c("a>b")),
               S("D3 sets the use case", "Feasible in principle, not with today's data.", c("b", "c"), c("b>c")),
               S("D4 finds partners", "For external validation and datasets.", c("c", "d"), c("c>d"))),
  ambient = TRUE)

# ---------------------------------------------------------------- Data Processing Lab pipeline
APP_FLOWS$dataproc <- flow("The D1 profiling pipeline, as run in the Data Processing Lab",
  lanes = c(src = "Source", chk = "Checks (counts, never values)", out = "Outputs"),
  nodes = list(
    N("syn", "Synthetic Extract 02", "23 accounts; D1 defects planted", "data", "src", 1),
    N("up", "Uploaded CSV extract", "_Table__suffix__stamp.csv", "store", "src", 3),
    N("s1", "1 Inventory and schema", "requested vs delivered", "process", "chk", 1),
    N("s2", "2 Identifiers and free text", "pattern scan per column", "guard", "chk", 2),
    N("s3", "3 Linkage and integrity", "orphans per relationship", "process", "chk", 3),
    N("s4", "4 Table profile", "missing, placeholders, zeros, ranges", "monitor", "chk", 4),
    N("s5", "5 Content consistency", "dates, labels, overlaps", "monitor", "chk", 5),
    N("s6", "6 Follow-up and outcomes", "consent, PHQ-4 fail-closed, log", "model", "chk", 6),
    N("s7", "7 Disclosure control", "counts 1-4 shown as <5", "guard", "out", 4),
    N("tab", "Analysis table", "one row per pregnancy, before the point", "store", "out", 6),
    N("zip", "Shareable outputs", "findings log, manifest", "service", "out", 2)),
  edges = list(E("syn", "s1"), E("up", "s1", "or"), E("s1", "s2"), E("s2", "s3"), E("s3", "s4"), E("s4", "s5"), E("s5", "s6"),
               E("s6", "s7"), E("s6", "tab", "predictors before the point"), E("s7", "zip", "masked")),
  steps = list(
    S("Choose a source", "The synthetic Extract 02 reproduces D1's defects; or upload your own CSV export, read as text.", c("syn", "up", "s1"), c("syn>s1", "up>s1")),
    S("Did we get what we asked for?", "Tables and rows against the request list; empty and missing tables are named.", c("s1"), character(0)),
    S("Is identifying text hidden anywhere?", "Every text column is scanned for emails, phone and NHS numbers, postcodes and links. Only counts are reported.", c("s1", "s2"), c("s1>s2")),
    S("Does every row reach a person?", "Each child key is checked against its parent; orphaned rows are counted, never silently dropped.", c("s2", "s3"), c("s2>s3")),
    S("What is missing, and what only looks present?", "Placeholder dates and zeros meaning 'not entered' are found; values outside plausible ranges are flagged.", c("s3", "s4"), c("s3>s4")),
    S("Do the records agree?", "Birth dates against due dates, timing labels, duplicate check-ins, phone and watch overlaps.", c("s4", "s5"), c("s4>s5")),
    S("Who can be followed, and to what outcome?", "Research consent, follow-up per user, and PHQ-4 scoring that fails closed on any unconfirmed code.", c("s5", "s6"), c("s5>s6")),
    S("Build, mask and share", "An analysis table with predictors before the prediction point; shareable outputs with small counts masked.", c("s6", "s7", "tab", "zip"), c("s6>s7", "s6>tab", "s7>zip"))),
  ambient = TRUE)
