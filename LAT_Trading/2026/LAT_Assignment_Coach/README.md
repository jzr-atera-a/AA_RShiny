# LAT Assignment Coach (v1.2.0, 29 Dec 2026)

An R Shiny app for writing the LAT Level 5 Unit 1, 2 and 3 assignments yourself, with criteria-based feedback from Claude. Claude never writes, rewrites, suggests wording, or supplies facts, examples or sources; every reply is checked before it is shown (`fb_guard`, `guard_fields`).

## New in 1.2.0
- **Claude connects by itself**, like the Atera Operations Hub: the key is read at start-up from `ap_claude_1_line.txt` (first non-empty line) in the keys folder (`LAT_CRED_DIR`, else the folder saved in Settings, else `C:/111_SecA/_q_api` on Windows), then `ANTHROPIC_API_KEY`. It is tested once the page is up; the status strip at the top shows the result, the model, the masked key and today's calls and cost. The key is never written or printed by the app.
- **Whole-task feedback & versions** (a tab in every unit, one sub-tab per task): every part's answer box in one place (the same text as the question tabs: edits carry over both ways), **Send the whole task for feedback** (per-part feedback against each part's criteria, then the whole task: strengths, weaknesses, constructive criticism, how the parts work together, priorities, understanding checks), the feedback beside your answers, and **Save version + feedback**.
- **One text file per unit**: `Unit1_Assignment.txt`, `Unit2_Assignment.txt`, `Unit3_Assignment.txt` in the app's folder. Each save appends a block (version, date, task, words, readiness, note, every part's text, the references, the feedback in readable form and as one JSON line). Nothing is overwritten. If you edited the text after the feedback arrived, the save keeps the exact pair (the text that got the feedback) and then your newer text as the next version.
- **Load, improve, resend**: the version list loads any version (text and its feedback) back into the boxes, with a warning if your current text is not saved; compare any two versions (sentences added and removed, criteria that changed). Unsaved feedback is saved automatically when the app closes.
- **Sturdier calls**: retries when Claude is busy (429, 5xx, 529, network), a reply cut off by the length limit is asked for again with a higher limit, plain error messages, tokens and cost logged per call (`usage.json`), shown in Settings.
- **Design**: status strip, cleaner type (answers in a serif reading font), task workspace with a sticky feedback panel, works at laptop widths.

## Layout
- **Sidebar:** Start here, Unit 1, Unit 2, Unit 3, Dashboard, Understanding drills, Settings (and a Ready bar per unit).
- **Each unit:** Brief & progress, one tab per marked question (Unit 1: 1(a), 1(b), 2, 3, 4(a), 4(b); Unit 2: 1, 2, 3(i), 3(ii), 4(i), 4(ii), 4(iii); Unit 3: 1, 2, 3), Sources, References, Submission check.
- **Each question:** on the left the question with its command words highlighted and explained, and the criteria with their latest status and a rough coverage bar. On the right, six stages:
  1. **Ideas & plan:** idea cards in your own words (claim, evidence, example, source note, counter-argument, judgement, section), tagged to criteria and linked to sources; criteria with no idea yet; the plan with word budgets; plan as Word.
  2. **Write:** the answer box (saved as you type), a word bar, live flags, Save a version, Focus mode with a timer.
  3. **Checks (no AI):** required elements, rough criteria coverage, the analysis meter per paragraph, evidence and citations, the answer-sheet instructions, readability.
  4. **Feedback:** self-assessment first (with your calibration over rounds), criteria feedback, paragraph by paragraph, devil's advocate objections (as questions), second opinion from another model.
  5. **Viva:** six questions answered from memory, checked for understanding.
  6. **Versions & authorship:** compare any two versions sentence by sentence with the criteria that moved, the criteria heatmap, the authorship log (time in the box, typed and pasted characters), the history.
- **Sources:** your source log (Harvard lines from your own entries), cited or not, into the References box. **References:** citations found and feedback on the list.
- **Submission check:** the seven instructions, words per task and in total, Ready status, open accuracy flags, unused sources, the Learner Statement ticks; Word, PDF (with LibreOffice) and notes exports; a statement on the use of AI built from the authorship log.
- **Dashboard:** readiness per unit, writing days and streak against your daily goal, deadlines, milestones, strong and weak points across every question, your own checklist, progress chart and table.
- **Understanding drills:** the "check your understanding" questions from feedback, answered from memory and rated; spaced review after 1, 3, 7, 14 or 30 days.

## Run
```r
install.packages(c("shiny", "shinydashboard", "httr2", "jsonlite", "officer"))   # bigrquery only if you use BigQuery
shiny::runApp("path/to/lat_assignment_coach")
```
Claude key: `ap_claude_1_line.txt` in your keys folder (`C:/111_SecA/_q_api` by default on Windows, or `LAT_CRED_DIR`, or the folder in Settings); or `ANTHROPIC_API_KEY` in `.Renviron` (see `Renviron.example`); or typed in Settings for one session.

## Where things are kept
`~/LAT_Assignment_Coach` (or `LAT_COACH_DIR`): drafts, ideas, sources, history (versions and feedback of every mode), vivas, drills, daily words, authorship log, preferences, checklist. BigQuery (optional, append-only): `atera-2.business_strategy.cc_assignment_feedback` when `LAT_COACH_BQ_JSON` points to a service-account key file.

## Files and tests
`app.R`, `global.R`, `R/claude.R` (key, calls, usage), `R/briefs.R`, `R/feedback.R`, `R/taskfb.R` (whole-task feedback), `R/txtstore.R` (unit text files), `R/checks.R`, `R/workspace.R`, `R/store.R`, `modules/ui_parts.R`, `modules/task_ui.R`, `modules/server_question.R`, `modules/server_task.R`, `modules/server_unit.R`, `www/app.css`, `www/coach.js`. Tests: `Rscript tests/test_core.R` (53), `Rscript tests/test_more.R` (39), `Rscript tests/test_task.R` (41).
