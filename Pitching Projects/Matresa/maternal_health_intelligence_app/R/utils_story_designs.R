# R/utils_story_designs.R
# ==============================================================================
# The diagrams of this app, as designs plus storyboards.
#
# Every scene below is data. None of it chooses a position, a duration or a
# number: the layout engine places the blocks, the motion engine times the
# moves, and any figure shown is one the app already computes. Captions say
# why a step matters, in 12 words or fewer.
#
# The arcs follow the recommended shape: build, flow, the clever part, a real
# problem, the fix, the outcome.
# ==============================================================================

.sc <- function(order, move, caption, components = NULL, flow = NULL,
                packet = NULL, detail = NULL) {
  list(order = order, move = move, caption = caption, components = components,
       flow = flow, packet = packet, detail = detail)
}

# ------------------------------------------------------------------------------
# 1. The seven-step redaction route.
# ------------------------------------------------------------------------------
story_design_redaction <- function() {
  story_design(
    id = "redaction_route",
    title = "Free-text redaction route",
    subtitle = "Seven layers, each catching what the one before cannot",
    components = data.frame(
      id = c("C1", "C2", "C3", "C4", "C5", "C6", "C7", "C8"),
      label = c("Select fields", "Drop columns", "Match known values",
                "Pattern rules", "Model in London", "Check", "Hold queue",
                "Release"),
      tech = c("consented people only", "names, tokens, audio",
               "own name, GP, places", "email, phone, NHS no.",
               "Claude Opus 5.5, eu-west-2", "re-run 3 and 4", "fails closed",
               "signed release record"),
      parts = c("", "", "full name;first name;surname;GP;midwife;place",
                "email;phone;postcode;NHS number;URL;exact date",
                "spans and types only;code does the replacing;no text in logs", "", "", ""),
      stringsAsFactors = FALSE),
    connections = data.frame(
      from = c("C1", "C2", "C3", "C4", "C5", "C6", "C6", "C7"),
      to   = c("C2", "C3", "C4", "C5", "C6", "C7", "C8", "C5"),
      type = c("data", "data", "data", "data", "data", "control", "data", "feedback"),
      label = c("free text", "stripped", "known hits", "patterns", "spans",
                "fails", "clean", "re-run"),
      stringsAsFactors = FALSE),
    scenes = list(
      .sc(1, "build", "Seven layers between the raw text and release"),
      .sc(2, "flow", "One diary entry travels the whole route",
          flow = "C1>C2>C3>C4>C5>C6>C8", packet = "diary entry"),
      .sc(3, "drill", "The rules know each person's own details",
          components = "C3"),
      .sc(4, "spotlight", "Pattern rules need no model at all",
          components = "C4"),
      .sc(5, "overload", "Every record waits on one model call",
          components = "C5", flow = "C3>C4>C5", packet = "free text",
          detail = "throughput drops, cost climbs"),
      .sc(6, "scale", "Deterministic layers first cuts the model load",
          components = "C5", detail = "3"),
      .sc(7, "spotlight", "Anything still matching is held, never released",
          components = "C7"),
      .sc(8, "result", "Text safe to reuse, with a decision trail",
          detail = "Direct identifiers removed; held records never leave")
    ))
}

# ------------------------------------------------------------------------------
# 2. The intelligence layer.
# ------------------------------------------------------------------------------
story_design_intelligence <- function() {
  story_design(
    id = "intelligence_layer",
    title = "From signals to outputs",
    subtitle = "Everything passes through the longitudinal record",
    components = data.frame(
      id = c("S1", "S2", "S3", "S4", "S5", "R1", "O1", "O2", "O3", "O4"),
      label = c("PHQ-9 and GAD-7", "Daily check-ins", "Health history",
                "Wearables", "App engagement", "Longitudinal record",
                "Monitoring", "Detection", "Risk prediction", "Safeguarding"),
      tech = c("not collected yet", "collected", "9 of 23 accounts",
               "83% from one account", "collected",
               "pregnancy to 24 months", "Stage 1", "Stage 1", "Stage 2",
               "named clinician"),
      parts = c("nine items;scored 0 to 3;item 9 held separately", "", "", "", "",
                "one row per pregnancy;scores on a schedule;predictors before the cut",
                "", "", "", ""),
      stringsAsFactors = FALSE),
    connections = data.frame(
      from = c("S1", "S2", "S3", "S4", "S5", "R1", "R1", "R1", "S1", "O3"),
      to   = c("R1", "R1", "R1", "R1", "R1", "O1", "O2", "O3", "O4", "R1"),
      type = c("data", "data", "data", "data", "data", "data", "data",
               "data", "control", "feedback"),
      label = c("scores", "mood", "history", "sleep, HR", "events",
                "trends", "elevated", "risk", "item 9", "outcome"),
      stringsAsFactors = FALSE),
    scenes = list(
      .sc(1, "build", "Five signals, one record, four outputs"),
      .sc(2, "flow", "Every signal joins the same longitudinal record",
          flow = "S2>R1", packet = "check-in"),
      .sc(3, "drill", "What the record has to hold", components = "R1"),
      .sc(4, "spotlight", "Item 9 bypasses the model entirely",
          components = "S1,O4"),
      .sc(5, "overload", "Three of five signals are not collected yet",
          components = "R1", flow = "S1>R1", packet = "PHQ-9",
          detail = "half the predictors are missing"),
      .sc(6, "scale", "Adding the measures fills the record",
          components = "R1", detail = "2"),
      .sc(7, "flow", "Then the record can feed every output",
          components = "R1"),
      .sc(8, "result", "Monitoring now, prediction once the cohort exists",
          detail = "Stage 1 is reachable; Stage 2 needs the full cohort")
    ))
}

# ------------------------------------------------------------------------------
# 3. The prediction pipeline, with leakage as the realistic problem.
# ------------------------------------------------------------------------------
story_design_prediction <- function() {
  story_design(
    id = "prediction_pipeline",
    title = "Prediction pipeline",
    subtitle = "Where a model like this quietly goes wrong",
    components = data.frame(
      id = c("P1", "P2", "P3", "P4", "P5", "P6", "P7"),
      label = c("Cohort", "Baseline block", "Scores before the cut",
                "Prediction time", "Risk model", "Outcome at 6-8 weeks",
                "Honest validation"),
      tech = c("80 confirmed", "collected once", "28-week check",
               "the rule everything rests on", "logistic regression",
               "PHQ-9 at or above 10", "bootstrap optimism"),
      parts = c("", "income;employment;education;social support;life stress", "",
                "", "", "", "apparent AUC;optimism;corrected AUC"),
      stringsAsFactors = FALSE),
    connections = data.frame(
      from = c("P1", "P1", "P2", "P3", "P4", "P5", "P6", "P7", "P3"),
      to   = c("P2", "P3", "P4", "P4", "P5", "P7", "P7", "P5", "P6"),
      type = c("data", "data", "data", "data", "data", "data", "data",
               "feedback", "data"),
      label = c("enrol", "measure", "predictors", "predictors", "fit",
                "scores", "labels", "correct", "followed up"),
      stringsAsFactors = FALSE),
    scenes = list(
      .sc(1, "build", "From a cohort to a validated risk model"),
      .sc(2, "flow", "Predictors are fixed before the prediction time",
          flow = "P1>P3>P4>P5", packet = "one woman"),
      .sc(3, "spotlight", "The baseline block is collected once or never",
          components = "P2"),
      .sc(4, "drill", "What honest validation actually reports",
          components = "P7"),
      .sc(5, "overload", "Eighty women give about five outcome events",
          components = "P5", flow = "P4>P5", packet = "80 women",
          detail = "events per variable below one"),
      .sc(6, "scale", "The gap closes only as the cohort grows",
          components = "P5", detail = "4"),
      .sc(7, "result", "Describe the cohort now, predict much later",
          detail = "Pilot proves the pipeline; validation needs 100 events")
    ))
}

# ------------------------------------------------------------------------------
# 4. Who does what, and the loop that is missing today.
# ------------------------------------------------------------------------------
story_design_programme <- function() {
  story_design(
    id = "programme_flow",
    title = "How the three plans fit together",
    subtitle = "Coherent in ambition, out of step in sequence",
    components = data.frame(
      id = c("A1", "A2", "A3", "A4", "A5", "A6"),
      label = c("Academic lead", "Data owner", "Data science",
                "Gap register", "Change request", "Controller"),
      tech = c("defines the model", "supplies the extract", "tests the supply",
               "what is missing", "prioritised by evidence", "decides and signs"),
      parts = c("", "", "coverage;completeness;linkage;defects",
                "", "evidence strength;cost to collect", ""),
      stringsAsFactors = FALSE),
    connections = data.frame(
      from = c("A1", "A2", "A3", "A4", "A5", "A6", "A5"),
      to   = c("A2", "A3", "A4", "A5", "A6", "A2", "A1"),
      type = c("control", "data", "data", "data", "control", "control", "sync"),
      label = c("what it needs", "what exists", "what is missing",
                "prioritise", "approve", "build it", "check"),
      stringsAsFactors = FALSE),
    scenes = list(
      .sc(1, "build", "Six parties, one loop that should close"),
      .sc(2, "flow", "The model definition reaches the data owner",
          flow = "A1>A2>A3", packet = "what the model needs"),
      .sc(3, "spotlight", "Testing the supply produces the gap register",
          components = "A3,A4"),
      .sc(4, "overload", "Today the loop runs once and stops here",
          components = "A4", flow = "A3>A4", packet = "findings",
          detail = "gaps never become a change request"),
      .sc(5, "drill", "What a change request has to weigh",
          components = "A5"),
      .sc(6, "flow", "Closing it sends the changes back to the app",
          flow = "A4>A5>A6>A2", packet = "approved change"),
      .sc(7, "result", "Run it as a cycle, not a relay",
          detail = "The gap register becomes the next version of the schema")
    ))
}

# ------------------------------------------------------------------------------
# 5. The extract, its defects, and what survives.
# ------------------------------------------------------------------------------
story_design_readiness <- function() {
  story_design(
    id = "data_readiness",
    title = "From extract to analysis table",
    subtitle = "What the cleaning rules remove, and what that costs",
    components = data.frame(
      id = c("D1", "D2", "D3", "D4", "D5", "D6"),
      label = c("Extract", "Cleaning rules", "Linked records",
                "Orphan rows", "Analysis table", "Held for review"),
      tech = c("23 accounts profiled", "zeros, dates, pooling",
               "joined on account", "cannot be linked",
               "one row per pregnancy", "duplicates, blanks"),
      parts = c("", "sleep zeros to missing;BP zeros to missing;placeholder dates nulled;wearables per account",
                "", "", "", ""),
      stringsAsFactors = FALSE),
    connections = data.frame(
      from = c("D1", "D2", "D2", "D3", "D3", "D6"),
      to   = c("D2", "D3", "D6", "D5", "D4", "D2"),
      type = c("data", "data", "control", "data", "event", "feedback"),
      label = c("raw", "cleaned", "flagged", "usable", "dropped", "re-check"),
      stringsAsFactors = FALSE),
    scenes = list(
      .sc(1, "build", "What happens between the extract and the model"),
      .sc(2, "flow", "Records pass through the cleaning rules",
          flow = "D1>D2>D3>D5", packet = "one account"),
      .sc(3, "drill", "Every rule, and what it changed",
          components = "D2"),
      .sc(4, "overload", "A zero read as a value biases every summary",
          components = "D2", flow = "D1>D2", packet = "sleep hours = 0",
          detail = "defects reach the model silently"),
      .sc(5, "scale", "The rules catch them and record the count",
          components = "D2", detail = "2"),
      .sc(6, "spotlight", "Orphan rows shrink the cohort without warning",
          components = "D4"),
      .sc(7, "result", "A table you can defend, and a count of what went",
          detail = "Nothing is dropped silently")
    ))
}

# ------------------------------------------------------------------------------
# Registry. One place the module reads from.
# ------------------------------------------------------------------------------
STORY_DESIGNS <- list(
  redaction_route    = story_design_redaction,
  intelligence_layer = story_design_intelligence,
  prediction_pipeline = story_design_prediction,
  programme_flow     = story_design_programme,
  data_readiness     = story_design_readiness
)

STORY_DESIGN_LABELS <- c(
  redaction_route     = "Redaction route (seven steps)",
  intelligence_layer  = "Intelligence layer (signals to outputs)",
  prediction_pipeline = "Prediction pipeline (and how it fails)",
  programme_flow      = "Programme flow (the loop that should close)",
  data_readiness      = "Data readiness (extract to analysis table)"
)

story_get <- function(key) {
  f <- STORY_DESIGNS[[key]]
  if (is.null(f)) f <- STORY_DESIGNS[[1]]
  f()
}
