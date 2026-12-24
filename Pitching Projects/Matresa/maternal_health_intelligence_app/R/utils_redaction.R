# R/utils_redaction.R
# ==============================================================================
# The free-text PII redaction programme: roles, feedback, objectives, the
# seven-step route, the January-to-March plan, the issue log, the risk matrix
# and the distribution of work.
#
# Source: "Matresa: free-text PII redaction - feedback, objectives and route
# plan from January 2027", advisory paper of 22 December 2026.
#
# NONE OF THIS IS SIMULATED. Every date, owner, issue and risk below is taken
# from the advisory paper as written. Where the paper calls a date a proposal,
# this file records it as a proposal.
#
# STANDING POSITION
# -----------------
# The route is confirmed for set-up and testing. It is NOT confirmed for
# sharing the live extract. The extract stays inside Matresa's environment
# until the redaction has passed its test and Matresa has signed off in
# writing. The advisor advises and reviews: he writes no code, runs no step and
# handles no raw data.
# ==============================================================================

REDACTION_STATUS <- list(
  route_confirmed_for    = "Set-up and testing",
  route_not_confirmed_for = "Sharing the live extract",
  earliest_release       = as.Date("2027-01-26"),
  decisions_needed_by    = as.Date("2027-01-16"),
  paper_date             = as.Date("2026-12-22"),
  start_of_work          = as.Date("2027-01-05")
)

# -- Who does what ------------------------------------------------------------
REDACTION_ROLES <- data.frame(
  role = c("Matresa (data controller)", "Advisor and reviewer",
           "Technical delivery", "Data users after release"),
  who = c("Mari-Carmen Sanchez-Morris, CEO",
          "Jose Francisco",
          "Symran Wedge with the Blueberry developers",
          "Caroline Tamen (data science, D1-D4); Dr Agne, University of Warwick (modelling)"),
  does = c(paste("Kept informed. Makes, or names someone to make, the controller decisions",
                 "and the final sign-off. Decides what counts as personal information, what",
                 "level of risk is acceptable, and when data may be released."),
           paste("Advises on the route, rules, test design and pass marks. Reviews documents",
                 "and results. Does not write code, run the pipeline or handle raw data."),
           paste("Writes the prompt and rules, builds and runs the pipeline, scores the tests",
                 "and produces the extracts."),
           "Receives redacted data only, under agreement."),
  stringsAsFactors = FALSE
)

# -- Feedback on the work so far ---------------------------------------------
REDACTION_FEEDBACK <- data.frame(
  n = 1:6,
  point = c(
    "Model and region are settled on paper",
    "Splitting the live extract by hand should be avoided",
    "Redaction must come before, or alongside, pseudonymisation",
    "The test data has limits",
    "The full test copy held credentials",
    "Consent for deactivated users is not confirmed"
  ),
  detail = c(
    "AWS lists Claude Opus 5.5 and Claude Sonnet 5.5 as running in-region in London (eu-west-2). Sonnet 4.6, suggested earlier, is not recommended: published sources conflict on whether it can be pinned to London.",
    "Manual extraction from JSON is slow and likely to miss fields. The free-text fields carry the highest risk, so they should not be sent on their own before redaction.",
    "Step 3 matches each person's own name, GP and places in their text. If those values are pseudonymised first, the step loses its strongest evidence.",
    "The fictitious test database is useful, but some entries are keyboard filler, and the 12-record synthetic set can show the pipeline works, not that it is safe. About 300 labelled identifiers with none missed are needed to support a claim that fewer than 1% are missed.",
    "The 'All Tables' copy reviewed on 9 December contained password hashes, tokens and purchase records. Even with fictitious people, these tables should be removed from any copy outside production.",
    "Symran's note confirms consent for live users only."
  ),
  verdict = c("have", "partial", "partial", "missing", "missing", "missing"),
  stringsAsFactors = FALSE
)

# -- Objectives ---------------------------------------------------------------
REDACTION_OBJECTIVES <- data.frame(
  n = 1:6,
  objective = c(
    "Remove personal information reliably: names, contact details, exact dates, places, clinicians, rare conditions, babies' and partners' names",
    "Keep the text useful for research",
    "Keep processing in the UK, under Matresa's control",
    "Fail safely",
    "Keep a clear decision trail",
    "Use only consented data"
  ),
  measure = c(
    "Recall per text type against a labelled test set",
    "Over-redaction rate (precision); dates kept as gestation week or weeks after birth",
    "In-region model ID in eu-west-2; prompt logging off; no text in logs",
    "Anything unchecked is held back; held-item count reported per batch",
    "Written rules, pass marks, sign-off and a release record per batch",
    "Extract filtered on research consent; deactivated users decided separately"
  ),
  stringsAsFactors = FALSE
)

# -- The seven-step route -----------------------------------------------------
# Each step catches what the one before cannot. The model returns a list of
# what it found and its type; code makes the replacement, so the model never
# rewrites the text and every removal can be checked.
REDACTION_ROUTE <- data.frame(
  step = 1:7,
  name = c("Select", "Drop columns", "Match known values", "Pattern rules",
           "Model", "Check", "Hold or release"),
  detail = c("agreed fields; consented people only",
             "names, emails, phones, GP, tokens, links, audio",
             "each person's own names, GP, places",
             "emails, phones, postcodes, NHS numbers, URLs",
             "Claude in London finds contextual details; code replaces",
             "re-run 3 and 4 on output; human sample",
             "failures held back; release after sign-off"),
  stringsAsFactors = FALSE
)

REDACTION_SETTINGS <- data.frame(
  setting = c("Model to test first", "Model to compare", "Region and endpoint",
              "Logging", "Optional extra layer"),
  recommendation = c(
    "Claude Opus 5.5, model ID anthropic.claude-opus-5-5",
    "Claude Sonnet 5.5, model ID anthropic.claude-sonnet-5-5",
    "London, eu-west-2, on bedrock-runtime. Do not use IDs starting eu. or global., which can process data outside the UK",
    "CloudWatch prompt logging off. Logs record IDs and counts only",
    "OpenAI Privacy Filter, run locally, as a comparison in testing only"
  ),
  stringsAsFactors = FALSE
)

# -- Gantt: the route plan ----------------------------------------------------
# Bars as drawn in the advisory paper. Dates are proposals and need agreeing
# with the owners.
REDACTION_GANTT <- data.frame(
  task = c("Bedrock access, logging off",
           "Prompt, rules, field list",
           "Controller decisions, DPIA",
           "Synthetic and test DB runs",
           "Approved live sample check",
           "Full extract, sign-off, release",
           "Redacted data to D1-D3, modelling",
           "Re-test on any model change"),
  start = as.Date(c("2027-01-05", "2027-01-05", "2027-01-04", "2027-01-12",
                    "2027-01-19", "2027-01-26", "2027-02-01", "2027-02-01")),
  end   = as.Date(c("2027-01-09", "2027-01-09", "2027-01-23", "2027-01-16",
                    "2027-01-23", "2027-01-30", "2027-03-01", "2027-03-08")),
  owner = c("Symran, Blueberry", "Symran, Blueberry", "Matresa",
            "Symran, Blueberry", "Matresa; Symran; named readers",
            "Symran; Matresa sign-off", "Caroline, Agne", "Symran, Blueberry"),
  stream = c("Set-up", "Set-up", "Decisions", "Testing",
             "Testing", "Release", "Use", "Ongoing"),
  critical = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE),
  stringsAsFactors = FALSE
)

GANTT_STREAM_COLOURS <- c(
  "Set-up"    = "#224B4D",
  "Decisions" = "#C4452C",
  "Testing"   = "#8F6E12",
  "Release"   = "#276B55",
  "Use"       = "#D96A28",
  "Ongoing"   = "#5A726D"
)

# -- The same plan as a table -------------------------------------------------
REDACTION_SCHEDULE <- data.frame(
  when = c("22 Dec - 4 Jan", "5-9 Jan", "5-9 Jan", "12-16 Jan", "19-23 Jan",
           "26-30 Jan", "February", "Ongoing"),
  step = c(
    "Confirm the route to Symran; keep the live extract where it is; send the controller decisions to Matresa",
    "Enable model access in eu-west-2; switch off prompt logging; remove credential tables from the test copy",
    "Write the prompt, pattern rules, field list and scoring sheet",
    "Run the 12 synthetic records and the fictitious test text on both models; score recall and precision",
    "Controller decisions and DPIA signed; small approved live sample run and checked by two named readers",
    "Full extract redacted; release record signed; redacted extract shared",
    "Redacted data to Caroline (D1-D3) and Dr Agne; text predictors only from this point",
    "Re-test whenever the model version, prompt or app fields change"
  ),
  carried_out_by = c("Mari-Carmen", "Symran, Blueberry", "Symran, Blueberry",
                     "Symran, Blueberry", "Matresa; Symran; named readers",
                     "Symran; Matresa sign-off", "Caroline, Agne", "Symran, Blueberry"),
  reviewed_by = rep("Jose", 8),
  done_when = c("Messages sent; extract not moved",
                "One made-up sentence processed in London",
                "Files approved for testing",
                "Results by text type; model chosen",
                "Pass marks met, or fixes listed",
                "Signed release record",
                "Data received under agreement",
                "Re-test record on file"),
  stringsAsFactors = FALSE
)

# -- Issues to solve ----------------------------------------------------------
# The first four block live text; the rest can be closed in parallel with
# testing.
REDACTION_ISSUES <- data.frame(
  id = paste0("I", 1:12),
  issue = c(
    "What counts as personal information, and what replaces it",
    "Pass marks",
    "Consent for deactivated users",
    "Who may read raw text for checking",
    "Bedrock access in Matresa's account",
    "Credential and token tables in the test copy",
    "Free text kept exactly as typed in the extract?",
    "Where the combined live extract is held and who can open it",
    "Audio and voice files",
    "Thin test material",
    "DPIA and Article 9 condition for health text",
    "Self-harm content found in free text"
  ),
  resolution = c(
    "Names of anyone, contact details, exact dates, places, clinicians, rare conditions; labels such as [BABY NAME]",
    "No direct identifiers missed in the test sample; at least 95% of indirect identifiers caught, per text type",
    "Exclude from research extract unless consent is confirmed",
    "Two named people, inside Matresa's environment only",
    "Enable Opus 5.5 and Sonnet 5.5 in eu-west-2; test call",
    "Remove from every copy outside production",
    "Confirm; any pre-processing must be documented",
    "Written access list; one controlled location",
    "Excluded from research extracts by default",
    "Add written examples of hard cases to reach about 300 labelled identifiers",
    "Complete before any live text is processed",
    "Agree who is told and how, before live text is read"
  ),
  owner = c("Matresa (Mari-Carmen or delegate)", "Matresa, on Jose's advice",
            "Symran to confirm; Matresa decides", "Matresa", "Symran",
            "Symran, Blueberry", "Symran", "Symran", "Matresa",
            "Blueberry; reviewed by Jose", "Matresa", "Matresa, clinical lead"),
  needed_by = as.Date(c("2027-01-16", "2027-01-16", "2027-01-16", "2027-01-16",
                        "2027-01-09", "2027-01-09", "2027-01-09", "2027-01-09",
                        "2027-01-16", "2027-01-14", "2027-01-21", "2027-01-21")),
  blocks_live_text = c(TRUE, TRUE, TRUE, TRUE, rep(FALSE, 8)),
  stringsAsFactors = FALSE
)

# -- Risk matrix --------------------------------------------------------------
# Cell positions exactly as plotted in the advisory paper: likelihood on the
# vertical, impact on the horizontal, each 1 = Low, 2 = Medium, 3 = High.
REDACTION_RISKS <- data.frame(
  id = paste0("R", 1:10),
  risk = c("Matresa decisions arrive late",
           "Redaction misses a name or rare detail",
           "Whole extract shared before sign-off",
           "Processing leaves the UK (wrong model ID)",
           "Deactivated users lack research consent",
           "Text logged in CloudWatch or app logs",
           "Test data too thin to prove recall",
           "Developer capacity (leave, Blueberry load)",
           "Over-redaction removes research value",
           "Unredacted copies left in shared folders"),
  likelihood = c(3, 2, 2, 1, 2, 2, 3, 3, 2, 2),
  impact     = c(3, 3, 3, 3, 3, 2, 2, 2, 1, 2),
  mitigation = c(
    "Send proposed answers now so Matresa only confirms or amends; keep testing on fictitious data meanwhile",
    "Layered route; known-value matching; human sample; recall pass mark set in advance",
    "No extract leaves before a signed release record",
    "Bare in-region model ID only; IAM policy blocks eu. and global. profiles",
    "Filter on research consent; deactivated users excluded until confirmed",
    "Prompt logging off; check app and error logs before first live run",
    "Add written hard cases; report results per text type",
    "Use a short script for any field selection; keep SQL work for the final extract",
    "Track precision; replace dates with gestation week rather than delete",
    "Inventory of copies; delete unapproved ones; separate raw and redacted folders"
  ),
  owner = c("Mari-Carmen", "Symran; reviewed by Jose", "Symran; Matresa", "Symran",
            "Matresa", "Symran, Blueberry", "Blueberry; reviewed by Jose",
            "Symran, Blueberry", "Symran; Caroline advises", "Symran; Matresa"),
  stringsAsFactors = FALSE
)

RISK_LEVEL_LABELS <- c("Low", "Medium", "High")

# A risk needs action before release when it sits in the top-right cells:
# likelihood and impact both at least Medium, and at least one of them High.
risk_needs_action <- function(likelihood, impact) {
  likelihood >= 2 & impact >= 2 & (likelihood == 3 | impact == 3)
}

# -- Distribution of work (RACI) ---------------------------------------------
# R = carries out the work, A = accountable for the decision, Rv = reviews,
# C = consulted, I = kept informed, "-" = not involved.
RACI_ACTORS <- c("Jose Francisco (advisor)", "Symran Wedge", "Blueberry devs",
                 "Mari-Carmen (CEO)", "Caroline / Agne")

RACI_TASKS <- c("Route, rules, prompt",
                "Bedrock set-up, logging, access",
                "Clean the test copy",
                "Run tests and score results",
                "Controller decisions, DPIA",
                "Approved live sample check",
                "Full run and release",
                "Use redacted data in D1-D3, modelling",
                "Weekly status note to the CEO")

# One row per task, one column per actor, in the order above.
RACI_MATRIX <- rbind(
  c("Rv", "R",  "R", "I", "C"),
  c("Rv", "R",  "R", "I", "-"),
  c("Rv", "A",  "R", "I", "-"),
  c("Rv", "R",  "R", "I", "-"),
  c("C",  "C",  "-", "A", "-"),
  c("Rv", "R",  "-", "A", "-"),
  c("Rv", "R",  "C", "A", "I"),
  c("C",  "I",  "-", "I", "R"),
  c("Rv", "R",  "C", "I", "-")
)
dimnames(RACI_MATRIX) <- list(RACI_TASKS, RACI_ACTORS)

RACI_CODES <- c(R = "Carries out the work", A = "Accountable for the decision",
                Rv = "Reviews", C = "Consulted", I = "Kept informed",
                `-` = "Not involved")

RACI_COLOURS <- c(R = "#276B55", A = "#C4452C", Rv = "#224B4D",
                  C = "#8F6E12", I = "#5A726D", `-` = "#F5EFE6")

# Count how many tasks each person holds in each role.
raci_load <- function() {
  out <- expand.grid(actor = RACI_ACTORS, code = names(RACI_CODES),
                     stringsAsFactors = FALSE)
  out$n <- mapply(function(a, k) sum(RACI_MATRIX[, a] == k), out$actor, out$code)
  out[out$code != "-", , drop = FALSE]
}

# -- Keeping the CEO informed -------------------------------------------------
REPORTING_RULES <- c(
  "A short weekly note each Friday from 9 January, prepared by Symran and reviewed by Jose: done, next, blocked, decisions needed.",
  "An immediate message if a test misses a direct identifier, if data may have left the UK, or if a copy turns up outside the approved location.",
  "The release record, for signature, in the week of 26 January."
)

# -- How this links to the prediction work ------------------------------------
REDACTION_TO_PREDICTION <- paste(
  "The mid-point review recommended perinatal mental health as the prediction use case, and",
  "Dr Agne's framework names PHQ-9 and GAD-7 as the measures. Diary and Second Ear text are",
  "candidate predictors, but only once this redaction has passed. Until then, the modelling",
  "pipeline should be built and tested on synthetic data, with no results reported as findings.",
  "The cohort is far from the roughly 850 women with an outcome that a model needs, so redaction",
  "does not change the timeline for a validated model; it removes one gate on the way."
)
