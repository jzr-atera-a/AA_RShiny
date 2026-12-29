# Matresa Health Monitoring — v4.0.0

One R Shiny app for the whole Matresa perinatal mental health programme. It
merges the three earlier versions into one shell. It brings in Caroline Tamen's
final deliverables (D1-D4, final_v1.1, handed over 23 December 2026). It adds
a working data-processing pipeline ported from her D1 profiling code.

**Cohort data in this app is simulated; deliverable figures are real.** Every
page built from D1-D4 or the advisory paper names its source. Every simulated
figure is labelled as simulated, and none may be quoted as a finding. No record
value from either extract is reproduced anywhere. Only the counts and rates
the deliverables report are used.

---

## What was merged

| Source | What it contributed | What happened to it |
|---|---|---|
| v3.5.0 (Maternal Health Intelligence) | Base shell, light theme, Data Science (D1-D4) module, Redaction Lab, Model Lab, Programme Readiness, Redaction Programme, PHQ-9 monitor, check suite | **Kept as the base.** The story-player diagrams were replaced by the flow engine (see below) |
| v2.0 (the AgentForge-style update) | Content-group framework (guide page + topic pages with Learn / Architecture / Interactive / Check & Feedback / Read & Cite), 14 topics, 18 interactive tools, 57 quiz questions | **Merged in** and recoloured to the light theme. Updated to D1-D4 final figures |
| v1.0 (original) | PHQ-9 monitor and risk utilities | **Superseded.** Everything useful was already carried into v3.5.0 |
| AgentForge Academy (reference) | Flow diagram engine: lanes, node kinds, animated tokens, play / step / speed, SVG and PNG export; module data-processing pattern | **Used as the reference** for every diagram and for the Data Processing Lab |

The old Governance group duplicated the Redaction Programme module. Its gates
topic now sits inside PII Redaction, with a new gate G0 for the research
consent field (HC-06).

## Navigation

| Sidebar group | Pages |
|---|---|
| Programme Home | Overview: KPIs, the whole programme on one animated map, the 8-step critical path, deliverables, real vs simulated |
| Data Science (D1-D4) | Handover, D1 Data, D2 Gaps, D3 Feasibility, D4 Routes, Issue register, What it changes, Sources |
| Data & Processing | Guide, platform, data quality (D1 figures), linkage, and the **Data Processing Lab** |
| PII Redaction | Guide, redaction topics (gates now including G0), Redaction Programme, Redaction Lab |
| Prediction Modelling (D3) | Guide, outcome and prediction point, predictors, sample size, pipeline, safeguarding, Model Lab, Programme Readiness |
| Maternal Health Monitor | Continuity Gap, Measurement Spine, Intelligence Layer, Trajectories, with new animated continuity, trajectory and pathway diagrams |
| API Configuration | BigQuery and Claude credentials (optional) |

## What the data scientist's work changed in the app

- **Outcome:** EPDS (or PHQ-9) at 6-8 weeks after the birth. Anxiety is now a
  secondary outcome. Six candidate prediction points, routes A and B.
- **Numbers:** about 850 women with an outcome are needed to test a score (100
  cases at 12%), and 800-1,200 to develop one. The recruitment target is
  2,150-8,500, depending on retention.
- **Extract 02 (D1):** 23 accounts (12 beta, 11 test); orphan rates of 54%,
  48% and 44% in three detail tables (LK-07); zero means "not entered"
  (FD-06); a placeholder creation date (FD-17); the consent field is False for
  every account (HC-06); 99% of the wearable readings come from fewer than 5
  accounts; no beta user was active from week 6. 23 issues, 9 of them high
  priority.
- **Our reading, labelled as ours:**
  - Consent (HC-06) is the first blocker.
  - Redaction runs as its own track and is not on the model's critical path.
  - The action for a flagged woman has to be decided before the prediction
    point.
  - The self-harm item needs a named responder the same day.
- Stale figures from earlier drafts (for example "83%" wearable coverage) were
  corrected, and a test now stops them coming back.

## Data Processing Lab

Caroline's D1 profiling rules, ported to R (`R/utils_dataproc.R`) and runnable
in the app:

1. **Inventory and schema:** tables requested vs delivered.
2. **Identifiers and free text:** pattern scan for emails, phone and NHS
   numbers, postcodes and links.
3. **Linkage and integrity:** foreign-key checks that report counts, never
   values.
4. **Table profile:** zeros meaning "not entered", placeholder dates
   (`0001-01-01`, `-infinity`).
5. **Content consistency.**
6. **Follow-up and outcomes:** PHQ-4 scored through option labels, failing
   closed.
7. **Disclosure control:** counts of people from 1 to 4 are masked as `<5` in
   every shared output.

Run it on a **synthetic Extract 02** that reproduces D1's defects (orphans of
47.8%, 54.0% and 43.8%; 12 placeholder dates; 79 zeros; 0 consented), or on
your own CSV export. Tick fixes from the D1 issue register (LK-07, FD-06,
FD-17, HC-06, LK-01, TM-01, FD-02) to see what each one recovers. With all of
them ticked, orphans, zeros and placeholder dates fall to 0, and 12 users have
consent. The Lab also builds the analysis table, which applies the prediction
point and the leakage rule, and downloads a ZIP of shareable outputs.
Optionally, plant an identifier to prove the scan catches it.

## Diagrams

All 32 diagrams run on one engine (`www/js/flow.js` + `R/flow.R`): 15 in the
modules and the home page, 17 in the topic pages, with 181 animated steps in total. Each one has
Play, step, speed and SVG/PNG export. Node kinds and edges use the warm palette
and flat colour, and node labels are held to a contrast of at least 4.5:1.

## Structure

```
app.R, global.R          shell; manifest-driven module loader
modules/                 one folder per module + _module_registry.yml (v4.0.0)
content/                 content groups gA (data), gB (redaction), gD (prediction)
R/flow.R, flows_app.R    flow engine and app diagrams
R/mx_*.R, viz_mx_*.R     page framework, references (43), interactive tools (18)
R/utils_dataproc.R       Data Processing Lab engine
R/utils_*.R              v3.5 utilities (simulation, redaction, models, readiness)
www/css, www/js          mx.css (light theme), flow.js, mx.js
tests/                   validate.R and run_checks.R
CHANGELOG.md             history from v1.0 to v3.5.0
```

## Running it

```r
setwd("MatresaHealthMonitoring")
shiny::runApp()
```

Requires: shiny, shinydashboard, R6, yaml, purrr, shinyjs, httr, curl,
jsonlite, DT, plotly, dplyr, stringr, tidyr. bigrquery is optional, because
the app loads it only if it is installed. Credentials are optional too, and
every module works offline.

```r
Rscript tests/validate.R     # diagrams, topics, quizzes, Lab reproduces D1, masking, fail-closed PHQ-4
Rscript tests/run_checks.R   # 165 checks: modules, theme, contrast, flow engine
```

## Clinical and safety notes

- The self-harm item (EPDS Q10 / PHQ-9 Q9) is a deterministic hard stop. It is
  never blended into a score or passed through a model, and it needs a named
  responder the same day.
- A flagged score means a clinician should have a conversation with the woman.
  It is not a diagnosis.
- Software that gives a clinician an individual risk estimate is likely a
  regulated medical device. A classification opinion is an open workstream.

## Verification status (29 December 2026)

- `tests/validate.R`: all checks pass.
- `tests/run_checks.R`: 165 passed, 0 failed.
- Browser walk: every view on all 27 sidebar pages (111 views) rendered with no
  output, diagram or server errors.
- Data Processing Lab tested in the browser: run, all fixes, ZIP and CSV
  downloads.
