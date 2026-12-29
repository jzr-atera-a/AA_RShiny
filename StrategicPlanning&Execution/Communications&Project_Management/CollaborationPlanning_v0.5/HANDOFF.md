# Collaboration Planning: handoff for the next build phases

This file describes the whole **Collaboration Planning** R Shiny app as delivered in version 0.5 (all phases built, plus calendar, Titan and follow-up, section 14, and partner invitations, deals and documents, section 15).
Sections 8 and 9 were the specs for phases 2 to 5; they are now built and kept as the reference for how each tab behaves. It is written for another Claude chat (or a developer) picking up the work.
Read it fully before changing code.

- **App zip:** `CollaborationPlanning_v0.5.zip` (version `0.5.0 (invitations, deals, documents)`)
- **Research doc:** "Collaboration Planning: what leading tools do and what to add" (claude.ai artifact)
- **Design doc:** "Collaboration Planning: integrated design for funding, collaborators and execution" (claude.ai artifact)
- **Source apps** (separate zips, ask the user for them when a phase needs one): `Funding_programmes.zip`,
  `grant_compass.zip`, `BusinessOperationsSuite.zip`, `BooksNetworksStrategySixS.zip`, `VentureDeals_p.zip`
- **Also follow:** `Modular_RShiny_Improvement_Guide.md` in the "Modular RShiny" project

---

## 1. Purpose

One app that takes a funding programme from first find to a delivered project, in eight stages:

| # | Stage | What happens | Built in |
|---|---|---|---|
| 1 | Discover | Find programmes (live web search), import, browse, charts | Phase 1 (browse), phase 2 (rest) |
| 2 | Qualify | Eligibility check, team fit scoring, ranking, go/no-go tree | Phases 2 and 3 |
| 3 | Team up | Collaborators, partner match, outreach, consortium per bid | Phase 3 |
| 4 | Decide | Written decisions (Driver, Approver), decision log, ideas, meet by exception | Phase 3 |
| 5 | Plan | Project from a "go", work packages and Gantt, RACI, risks, budget by partner | Phase 4 |
| 6 | Write | Question sets (built), section drafts, canvases, submit checklist | Phase 1 (question sets), phase 4 (rest) |
| 7 | Deliver | Trello board, weekly updates, milestones and claims, reminders | Phase 5 |
| 8 | Learn | Outcome per bid, reviewer feedback, lessons, win rate | Phase 5 |

Plus **Home** (pipeline board, "Needs you", calendar), **Admin** (settings, admins only), and four groups added in 0.2:

| Group | Sub-tabs (all built) |
|---|---|
| Portfolio | `opportunities`, `portfolio_map`, `funding_rounds` (metered funding), `gate_reviews` |
| Experiments | `ideas_insights` (insights + RICE), `test_cards`, `learning_cards`, `experiment_library` |
| Technology | `tech_radar`, `technologies` (TRL), `poc_tracker`, `watch_list` (Claude web search) |
| Partners | `organisations` (health), `partner_access`, `agreements` (Lambert models), `ip_register`, `requests` (partners can answer) |

7 Deliver also has the post-award pack: `exploitation_plan`, `monitoring_meetings`, `spend_profile`.
Admin also has `admin_access_review` (and the view audit) and `admin_notifications` (SMTP, Slack, digest, .ics).

**Opportunity:** since 0.2 every row of the `programmes` table is an *opportunity* with `opp_type`
(`programme`, `project`, `idea`, `technology`, `request`; blank = programme). New phase tabs should work on any
opportunity type unless the spec says "programme".

## 2. Decisions already made by the user (do not change without asking)

| Topic | Decision |
|---|---|
| Name | Collaboration Planning |
| Storage | **Both** BigQuery and a Google Sheet. Writes go to both; reads from the Sheet, else BigQuery, else local CSV (testing) |
| Sign-in | Like VentureDeals: approved emails in the Sheet tab `allowed_emails`, roles, 5 attempts then a 5-minute lock, every attempt logged |
| Roles | `admin`, `member`, `partner`. Emails in `ADMIN_EMAILS` are always admins |
| Hosting | shinyapps.io |
| Admin | All API and general settings live in the Admin group, visible to admins only. Opening it needs code **7818** (`CP_ADMIN_CODE`) unless the app runs on **Windows** (`.Platform$OS.type == "windows"`), where no code is asked |
| Task boards | Trello |
| Question sets | Innovate UK Smart, CAM Pathfinder, Frontier AI loaded as examples, marked "Example" |
| Older apps | Not retired. Admin > Previous apps explains them |

## 3. Running it

```r
source("install.R")   # shiny, bslib, DT, R6, yaml, httr, jsonlite, openssl, base64enc, htmltools, bigrquery (optional)
shiny::runApp()
```
Testing mode (no Google set-up) keeps tables as CSV in `data/`. Sign in with `joseph.zr@atera-analytics.co.uk`
(seeded from `ADMIN_EMAILS`). Variables are listed in `.Renviron.example`.

## 4. Architecture

```
app.R                     UI shell, sign-in gate, admin lock, builds ctx, starts every module server
global.R                  library() block (deployment list), sources R/ in a fixed order, loader, store_init()
R/_disable_autoload.R     stops Shiny auto-sourcing R/ (sourced once by global.R)
R/config.R                cfg (env vars), IS_WINDOWS, CLAUDE_MODELS, SETTING_DEFAULTS, STAGES, SCHEMAS, CORE_TABLES
R/utils.R                 %||%, now_ts, new_id, is_true, blank, safe_sql_escape, conform, latest_by, log_debug,
                          UI helpers: note(), card(), status_pill(), example_badge()
R/google_sheets.R         Sheets REST API with a service-account JWT (no googlesheets4): gs_read, gs_append,
                          gs_write_all, gs_ensure_tab, gs_list_tabs
R/bigquery.R              bigrquery wrapper, all columns STRING, tables named <CP_BQ_PREFIX><table>:
                          bq_read, bq_append, bq_write_all, bq_ensure_table, bq_read_external
R/store.R                 storage interface (section 5), settings, users
R/seed.R                  first admin + example question sets (only when the table is empty)
R/programmes.R            map_programme_columns() (old app columns -> programme record), add_programmes() (dedup)
R/integrations.R          session keys (server memory), claude_ping(), trello_get(), trello_boards()
R/opportunities.R         OPP types, visible_opps() (who sees what), active_access(), evidence_scores(), rice_score(),
                          expected_value(), update_opp(), update_row(), log_view(), build_ics(), calendar_events()
R/claude.R                claude_call(prompt, system, max_tokens, web_search, model, max_searches) -> list(text, links);
                          claude_safe(df) drops confidential rows (call it on anything sent to Claude)
R/notify.R                send_email() (curl SMTP), slack_post(), notify_event(kind, text), build_digest(), send_all_digests()
R/stage_gate.R            request_stage_move(), apply_gate(), stage_mover_ui/server (shared stage picker),
                          update_opp_select(), team_only(ctx)
scripts/                  send_digest.R, check_watch_list.R (run on a schedule outside shinyapps.io)
R/auth.R                  login_ui/auth_server, admin_lock_ui/admin_lock_server
R/module_loader.R         ModuleLoader R6: scans modules/<Group>/<id>.R, reads headers, sources enabled files
R/nav.R                   sidebar links, group band, horizontal sub-tabs, "Coming next" card
modules/_module_registry.yml  groups (sidebar order, sub-tabs, planned sub-tabs), modules (enabled flags)
modules/<Group>/<id>.R    one file per sub-tab
www/styles.css            Grant Compass look (navy #0b2a3c / #0f4a5c, teal #1a9aa8, cyan #22c3d6), sidebar layout
www/mark.png              logo
auth/                     google_service_account.json goes here (never commit)
data/                     CSV tables in testing mode
```

### 4.1 Sidebar groups and current sub-tabs

| Group id | Label | Folder | Built sub-tabs (module ids) |
|---|---|---|---|
| home | Home | `modules/Home` | `home_board` |
| discover | 1 Discover | `modules/Discover` | `programmes_browse` |
| qualify | 2 Qualify | (create `modules/Qualify`) | none |
| teamup | 3 Team up | (create `modules/Team up`) | none |
| decide | 4 Decide | (create `modules/Decide`) | none |
| plan | 5 Plan | (create `modules/Plan`) | none |
| write | 6 Write | `modules/Write` | `question_sets` |
| deliver | 7 Deliver | `modules/Deliver` | `exploitation_plan`, `monitoring_meetings`, `spend_profile` |
| learn | 8 Learn | (create `modules/Learn`) | none |
| portfolio, experiments, technology, partners | (see section 1) | `modules/Portfolio`, `Experiments`, `Technology`, `Partners` | see section 1 |
| admin | Admin | `modules/Admin` | `admin_access`, `admin_access_review`, `admin_storage`, `admin_claude`, `admin_trello`, `admin_notifications`, `admin_general`, `admin_data`, `admin_previous_apps`, `admin_activity` |

**Roles per sub-tab:** registry `modules:` entries take `roles:`; default is admin + member. Only `home_board` and
`requests` list `partner`. A group is shown if the person may open one of its sub-tabs (members also see groups
that only have planned sub-tabs). Write actions in member-only tabs must still call `team_only(ctx)`.

Groups with `planned:` items and no `modules:` show "soon" in the sidebar and a "Coming next" card.
**When you build a planned sub-tab, remove its line from `planned:`.**

### 4.2 Module file format (follow exactly)

```r
# ---- module ----------------------------------------------
# id:           eligibility_check
# name:         Eligibility check
# icon:         clipboard-check
# description:  One line
# packages:     shiny, DT
# -----------------------------------------------------------

eligibility_check_ui <- function(id) {
  ns <- NS(id)
  tagList(...)
}

eligibility_check_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns   # define ns if renderUI builds inputs
    ...
  })
}
```
- File name = `id` = function prefix. The loader warns if the header `id` differs.
- `name` is the sub-tab label, `icon` a Font Awesome name (shiny::icon).
- Register it: add the id to the group's `modules:` list **and** to `modules:` (`{ enabled: true }`) in
  `_module_registry.yml`. The sub-tab's input namespace is its id (inputs are `<id>-<name>` in the browser).
- No new files in `R/` for one tab's logic. Shared logic goes in an `R/` helper only if two or more tabs use it,
  and then add it to the `source()` list in `global.R`.

### 4.3 The `ctx` object every server receives

| Member | Type | Use |
|---|---|---|
| `ctx$user()` | reactive chr | signed-in email (use for `added_by`, change log) |
| `ctx$auth$name()`, `ctx$auth$role()` | reactive chr | display name; `admin` / `member` / `partner` |
| `ctx$is_admin()` | reactive lgl | role is admin |
| `ctx$admin_ok()` | reactive lgl | admin **and** unlocked (code or Windows). Guard every admin action with `req(ctx$admin_ok())` |
| `ctx$data$programmes()`, `$question_sets()`, `$users()`, `$login_log()`, `$changelog()` | reactive df | cached reads, refreshed every 30 s and after `ctx$bump()` |
| `ctx$tick()` | reactive | depend on it to refresh any other `store_read()` |
| `ctx$bump()` | function | call after every write so all tabs refresh |
| `ctx$settings()` | reactive list | `SETTING_DEFAULTS` overlaid with the `settings` table |
| `ctx$nav(group, sub)` | function | jump to a group and sub-tab, e.g. `ctx$nav("decide", "decisions")` |
| `ctx$role()`, `ctx$is_partner()` | reactive | role of the signed-in person |
| `ctx$data$programmes()` | reactive df | **already filtered** by `visible_opps()` to what this person may see |
| `ctx$data$all_programmes()` | reactive df | every opportunity (only for name look-ups and admin tabs) |
| `ctx$data$access()`, `$view_log()` | reactive df | partner access rows; audit of views |
| `ctx$read(tab)` | function | inside a reactive: cached read of any table, refreshed with the tick |
| `ctx$log_view(entity, id, action, sensitivity)` | function | record a view of a shared/confidential item or any download |

For a new table, read it with `reactive({ ctx$tick(); store_read("decisions") })`, or add it to `ctx$data` in `app.R`
if three or more tabs use it.

## 5. Storage rules

```r
store_read(tab, fresh = FALSE)        # data frame with exactly SCHEMAS[[tab]] columns, all character
store_append(tab, df, user)           # appends to Sheet AND BigQuery (CSV in testing mode); logs to changelog
store_replace(tab, df, user, detail)  # rewrites the whole table everywhere (edits, deletes)
set_setting(key, value, user); get_settings()
get_users(); user_record(email); is_admin_email(email)
log_change(user, action, entity, detail)
```
- **Every column is text.** Dates are ISO `YYYY-MM-DD`, times `YYYY-MM-DD HH:MM:SS` (`now_ts()`), booleans
  `"TRUE"`/`"FALSE"` (test with `is_true()`), numbers as plain strings (`as.numeric()` when used).
- **Adding a table:** add its columns to `SCHEMAS` in `R/config.R`. The Sheet tab and BigQuery table are created on
  first use with that header. Never rename or reorder existing columns: append new columns at the **end** only,
  and add them to the existing Sheet tab header and BigQuery table (`ALTER TABLE ... ADD COLUMN x STRING`).
- **Prefer append-only with "latest row wins"** for things people change often (`priorities`, votes, decision inputs,
  settings): append a new row with a fresh `updated_at`, read with `latest_by(df, keys)`. Use `store_replace()`
  only for small tables or real edits.
- IDs: `new_id("dec")`, `new_id("proj")` and so on.
- Any SQL text built by hand must use `safe_sql_escape()` (BigQuery uses backslash escapes).
- Tables added in 0.2 (all in `SCHEMAS`): `access`, `view_log`, `gate_reviews`, `funding_rounds`, `insights`,
  `test_cards`, `learning_cards`, `pocs`, `watch`, `organisations`, `agreements`, `ip_register`, `requests`,
  `responses`, `exploitation`, `monitoring`, `spend`, `notifications_log`. Existing Sheet tabs and BigQuery tables get
  new columns added to the end automatically (`gs_ensure_tab`, `bq_ensure_table`).
- Tables already defined for later phases: `priorities`, `eligibility`, `consortium`, `messages`, `decisions`,
  `projects`, `tasks`, `weekly`, `outcomes`. Extend them as the specs below say. Still to add: `ideas`, `idea_votes`,
  `decision_options`, `decision_inputs`, `raci`, `risks`, `answers`, `budget`.

### Programme record (`programmes`)
`programme_id, programme_name, funder, category, country, city_region, summary, themes, conditions, key_sponsors,
key_organiser_profiles, amount_text, min_gbp, max_gbp, funding_rate_pct, opens_date, closes_date, deadline_text,
rolling, recommendations, verified_urls, source_url, verified_at, verified_by, stage, owner, source, is_example,
added_by, added_at, updated_at, opp_type, sensitivity, explore_exploit, expected_value_gbp, reach, impact, confidence,
effort, trl_current, trl_target, trl_target_date, trl_evidence, radar_ring, radar_segment, linked_id`

- `stage` is one of `STAGES`. **Never change `stage` directly:** call `request_stage_move(opp, to, ticked, user,
  is_admin, approve_now)`, or put `stage_mover_ui/server` in the tab. Moving forward needs the gate checklist in
  `GATE_CRITERIA` (R/config.R) and an admin's approval; moving back is free. When phase 2 adds eligibility, add a
  check in `request_stage_move()` that refuses a move to Decide or later while any condition is "not met".
- `sensitivity`: `internal` (team), `shared` (invited partners), `confidential` (admins, owner, adder and people with
  access). Use the same column, `sens_badge()` and `claude_safe()` on any new table that holds sensitive text.
- `verified_at` blank, or older than the `verify_days` setting = show "check at source".
- Dedup key = funder + name, lower-case alphanumerics (`programme_key()`); use `add_programmes()` to add.

## 6. Conventions

- Look: `card(title, ...)`, `note("ok"|"warn"|"bad"|"info", ...)`, buttons `class = "btn-brand"` (primary) or
  `"btn-ghost"`, `example_badge()`, `status_pill()`. Use `layout_columns(col_widths = ...)` for columns. No new colours.
- Writing style in the UI: plain British English, short sentences, no jargon, no emoji.
- Show errors with `note("bad", safe_error_text(e))` and log them with `log_debug("[Tab] ...")`.
- Secrets (API keys, tokens) are never written to the Sheet, BigQuery, the browser or the change log. They come from
  env vars or `session_key_set()` (server memory). Read them with `claude_key()`, `trello_key()`, `trello_token()`.
- Partners: a partner sees only opportunities in an active, unexpired `access` row for them (Partners > Partner access),
  and never Internal ones; `ctx$data$programmes()` already applies this. When phase 3 adds `consortium`, adding a
  partner as `committed` should also create an `access` row (end date = default `partner_access_days`).
  Filter every other table by `programme_id %in% ctx$data$programmes()$programme_id`.
- Don't add features the user didn't ask for. Don't rename visible text without reason. Don't split files
  into many small ones.

## 7. Claude calls

`R/claude.R` already exists (0.2); use it in every tab. Its signature:

```r
claude_call <- function(prompt, system = NULL, max_tokens = 4000, web_search = FALSE, model = get_settings()$claude_model)
```
- POST `https://api.anthropic.com/v1/messages`, headers `x-api-key: claude_key()`, `anthropic-version: 2023-06-01`.
- When `web_search = TRUE` (and the setting `claude_web_search` is true) add the server web search tool:
  `tools = list(list(type = "web_search_20250305", name = "web_search", max_uses = 8))`. Check the current tool
  version name in the Anthropic docs (docs.claude.com) before coding; it may have changed.
- Join all `text` blocks of the reply; keep any citation URLs returned with the text.
- Time out after 120 s; return a clear error the tab can show. Log the model and token use with `log_debug()`.
- Models allowed: `claude-sonnet-5-5` (default), `claude-opus-5-5`, `claude-haiku-5-5`.

## 8. Specs for the pending tabs

Each spec gives the tab id, folder, source to port, behaviour and "done when". Build one phase at a time, and test
each one (section 9) before starting the next.

### Phase 2: Discover and Qualify

**`programme_search`**, Discover, "Live search". Port from Funding Programmes `modules/generate_programme`
(and BOS `modules/Funding Programmes/generate_programme.R`).
- Inputs: category (Grant/Incubator/Accelerator/Competition/other), country, city or region (default "All"),
  focus text, number of results (1 to 8).
- Calls `claude_call(..., web_search = TRUE)`. The prompt must ask for the bracket-tag format the old app parses
  (see `parse_programme_text()` in Funding Programmes `R/utils_common.R`, or BOS `R/api_manager.R`) **plus** one source URL per programme and per date
  and amount, and must say: only include programmes found on a live page, never from memory.
- Show results as cards with a checkbox each; "Save selected" maps them with `map_programme_columns()` and calls
  `add_programmes()`, setting `source = "Live search"`, `verified_at = now_ts()`, `verified_by = "Claude web search"`.
- Programmes with no source URL are saved with `verified_at` blank (shown as unverified).
- Done when: a search returns programmes with links, saving twice adds no duplicates.

**`programme_bulk_import`**, Discover. Port `modules/bulk_import` (bracket-tag text pasted, parsed, previewed, saved).
Keep the CSV upload in `programmes_browse` as it is.

**`programme_add`**, Discover, "Add entry". Port `modules/add_single`, with date inputs for `opens_date` and
`closes_date`, a "rolling" checkbox and numeric `min_gbp`/`max_gbp`.

**`programme_charts`**, Discover, "Charts and calendar". Port `modules/visualizations` (filters for category,
country, region, date ranges; counters; chart by category). Add a **deadline calendar**: programmes at Qualify or
later by `closes_date`, plus a `.ics` download of the deadlines (one VEVENT per programme, with a VALARM 7 days before).
Rolling programmes must still appear when no date filter is set.

**Re-check in `programmes_browse`**: add a "Re-check at source" button in the detail card. It calls Claude with web
search on `source_url`, shows what changed (amount, dates, status) side by side, and on "Accept" updates the row
and sets `verified_at`/`verified_by`. Remove "Live web search", "Bulk import", "Add entry" and "Charts..." from
`planned:` in the registry.

**`eligibility_check`**, Qualify, new.
- Pick a programme (Discover or Qualify stage). Split its `conditions` into separate conditions (Claude, or split on
  `;` and new lines). For each, Claude compares it with the `company_profile` setting and returns
  met / unclear / not met + one line of evidence. People can override each result.
- Save to `eligibility` (append; latest per programme + condition wins).
- Any "not met" marks the programme **ineligible**: it shows a red badge everywhere and cannot be moved to Decide
  (enforce in every stage-move control). Done when: the gate stops a move and says why.

**`team_scoring`**, Qualify. Port Grant Compass `R/mod_prioritise.R`.
- Each person scores alignment, interest, capability (1 to 5), picks a stance (lead / partner / watch / pass) and a note.
- Save to `priorities` (append, latest per email + programme_id). Fit score = Grant Compass `calc_score()`:
  `round((w1*a + w2*i + w3*c) / (w1+w2+w3) * 20)`, weights from settings `w_alignment`, `w_interest`, `w_capability`.
- Partners do not score in phase 2.

**`team_ranking`**, Qualify. Port the ranking view from `mod_prioritise.R`: average fit score, number of scorers,
stance counts, eligibility badge, closing date. A "Move to Team up" button for Lead/Partner programmes.

**Home board**: show the fit score and an ineligible badge on each card.

### Phase 3: Team up and Decide

**Tables:** extend `allowed_emails`? **No.** Keep `allowed_emails` for sign-in only; people who are contacts but
don't sign in go in a new `people` table:
`person_id, email, name, organisation, role_title, type (team|partner|contact), interests, past_projects, phone,
linkedin, notes, source, added_by, added_at, updated_at`. Use `email` to join with `allowed_emails`.

**`collaborators`**, Team up. Port BOS `modules/Communications/process_contact.R` (Claude reads a CV, signature or
pasted text into contact fields) and `explore_contacts.R` (browse and filter). Save to `people`. A button "Invite to
sign in" adds them to `allowed_emails` with role `partner` (admins only).

**`partner_match`**, Team up, new. For a chosen programme, rank `people` by overlap between their `interests` and
`past_projects` and the programme's `themes` and `conditions` (simple word overlap first; Claude explanation as an
option). "Add to consortium" adds a row with status `asked`.

**`outreach`**, Team up. Port BOS `customise_communication.R` (message by channel and purpose) and `send_email.R`
(use `send_email()` from R/notify.R; SMTP is already set up in Admin > Notifications, so no new Admin tab). Save messages to `messages`
with `programme_id`.

**`consortium`**, Team up, new. Per programme: partners, role (lead / partner / subcontractor), status
(asked / interested / committed / declined), budget share %, documents owed (letter of support, finance form...).
Warn when shares don't add to 100%. Save to `consortium` (append, latest per programme + email).

**`decisions`**, Decide. Port Grant Compass `R/mod_decisions.R` with `collab_helpers.R`.
- Decision fields as in Grant Compass, with `linked_grant` renamed `programme_id`; add tables `decision_options`
  (`decision_id, option_id, label, detail, created_at`) and `decision_inputs`
  (`decision_id, email, option_id, stance (support|concern|object), comment, updated_at`, latest per decision + email).
- Rules from settings: `blind_input` (hide others' inputs until you add yours), `decision_days`, `silence_agrees`.
- "Decide whether to bid" button (in `team_ranking` and the Home card) creates a decision with options Go / No go,
  pre-filled with the fit score, eligibility results and the go/no-go tree value.
- Recording outcome **Go** moves the programme to Plan and creates a `projects` row (phase 4 uses it).
  **No go** moves it to Learn with result "not pursued".

**`decision_log`**, Decide. Port `R/mod_declog.R`. **`ideas`**, Decide. Port `R/mod_ideas.R` (+ tables `ideas`,
`idea_votes`, add `programme_id`). **`meet_by_exception`**, Decide. Port `R/mod_meet.R`.

**`go_no_go`**, Qualify. Port the decision tree from BooksNetworks `R/utils_decision_tree.R` (expected value
rolled back in R). Fixed template: Bid (cost of writing, negative) -> chance node Win (probability, grant value) /
Lose (0); Don't bid (0). Inputs pre-filled from the programme (`max_gbp`, `funding_rate_pct`) and the team's
estimate. Show expected value of bidding vs not; save the inputs with the decision.

**Partner view**: in every tab, partners only see their consortium programmes (section 6). Done when a partner can sign
in, see one bid, weigh in on its decision, and nothing else.

### Phase 4: Plan and Write

**Tables:** `projects` exists. Add `raci` (`project_id, task_id, email, letter (R|A|C|I), updated_at`),
`risks` (`risk_id, project_id, risk, cause, effect, likelihood 1-5, impact 1-5, owner_email, mitigation, status,
updated_at`), `budget` (`project_id, partner, category, amount_gbp, funded_pct, note, updated_at`),
`answers` (`project_id, set_id, question_no, version, text, words, updated_by, updated_at`).

**`work_packages`**, Plan. Port BOS `modules/Gantt to Tickets/upload_gantt.R` and `review_edit.R`.
- New projects get work packages from a template by programme category (Project management; Technical work;
  Testing and validation; Dissemination and exploitation), editable. Excel Gantt upload still works.
- Save to `tasks`; show a Gantt chart (plotly timeline or a DT with bars).

**`raci`**, Plan. Grid of tasks by consortium people, one letter per cell. Exactly one **A** per task (warn otherwise).
**`risk_register`**, Plan. Port the FMEA/risk idea from BooksNetworks Six Sigma (`modules/Six Sigma Analysis`):
score = likelihood x impact, colour by score, sort by score.
**`budget`**, Plan. Per partner and cost category; totals, grant at `funding_rate_pct`, check against the
programme's `max_gbp` and the consortium shares.

**`section_drafts`**, Write. Port BOS `modules/Project Application/project_details.R`, `business_case.R`,
`team_impact.R`, but driven by `question_sets` instead of fixed CAM questions:
- Pick project -> pick question set -> one text box per question with a live word count against `word_limit`
  (red when over).
- "Draft with Claude" per question uses: the programme record, company profile, consortium, work packages, risks
  and budget. Save every save as a new `version` in `answers`. Download all answers as .docx or .md.
**`canvases_diagrams`**, Write. Port BOS `Strategy Canvases/bm_canvas_*.R`, `de_canvas_generate.R`, and
`Project Application/diagram_generator.R`, `claude_diagrams.R`, keyed to `project_id`.
**`submit_checklist`**, Write, new. Per project: every question under its limit, budget adds up, all consortium
documents received, eligibility all met, deadline. "Mark submitted" sets the project status `submitted`.

### Phase 5: Deliver and Learn

**`trello_board`**, Deliver. Port BOS `submit_boards.R` (Trello part only). Sends `tasks` of a project to the board
in the `trello_board_id` setting: one list per work package, one card per task with due date and description;
stores `trello_card_id` so re-sending updates instead of duplicating. A "Pull status" button reads card
list/completion back into `tasks$status`.
**`weekly_updates`**, Deliver. Port Grant Compass `R/mod_weekly.R`, with `project_id`. "Blocked" items raise a flag on Home.
**`milestones`**, Deliver. Milestones and grant claim dates per project, with status; a missed milestone creates a
decision ("Milestone X missed: what now?").
**`reminders`**, Deliver. Add tasks due in 7 days and decisions closing to `build_digest()` in R/notify.R, rather than a
separate mailer; the digest is already sent from Admin > Notifications or `scripts/send_digest.R`.
**`outcomes`**, Learn. Per finished bid: result (won / lost / withdrawn / not pursued), score, reviewer feedback,
lessons. Save to `outcomes`; move the programme to Learn.
**`win_rate`**, Learn. Win rate by funder, category and theme; average fit score of won vs lost bids (to tune the
weights in Admin > General settings).

## 9. How to test each phase (required before delivering)

1. Start from an empty folder in testing mode (delete `data/*.csv`): `Rscript -e 'shiny::runApp(port=4321)'`.
   The start-up log must have no warnings and `loader warnings: 0`.
2. Drive the app headless with Playwright (Chrome): sign in as the seeded admin, open every group and sub-tab,
   screenshot each, use each new feature once, including awkward text (apostrophes, new lines, accents).
   Selectize dropdowns: set them through the widget, `document.getElementById(id).selectize.setValue(v)`, and read
   options from `.selectize.options` (setting the Shiny input directly is overwritten). The 0.2 test is
   `tests/drive2.py` in the build notes; reuse its helpers.
3. Sign in as a `partner` in a second browser and check what they can and cannot see.
4. Admin lock: wrong code refused, 7818 accepted, "Lock again" works.
5. Google paths: test `gs_*`/`bq_*` functions with stand-ins (mock `httr::GET/POST` in the httr namespace) unless the
   user provides credentials. Say clearly what was only tested against stand-ins.
6. Static scan: every function in `.GlobalEnv` checked with `codetools::findGlobals()`; zero undefined functions.
7. Zip the app folder (exclude `data/*.csv`, `.Renviron`, `auth/*.json`), unzip into a new folder, start it, confirm
   HTTP 200 and a clean log.
8. Bump `APP_VERSION` in `R/config.R` (`0.2.0 (phase 2)` and so on) and update README.md's phase list.

## 10. Known limits and gotchas

- shinyapps.io deletes files in `data/` on restart: connect the Sheet and BigQuery before real use.
- Google Sheets reads are capped (about 60 per minute per user); reads are cached for `CP_CACHE_SECS` (30 s).
  Don't call `store_read(fresh = TRUE)` inside reactives; only just before a write.
- `store_replace()` rewrites the whole table on both services; keep it for small tables. For large or busy tables
  use append + `latest_by()`.
- Sign-in is an approved-email check, not a password. For stronger protection, turn on shinyapps.io authentication too.
- Keys pasted in Admin last until the app restarts; permanent keys go in shinyapps.io > Settings > Variables.
- `bigrquery` is optional; without it the app runs on the Sheet only. Keep `library(bigrquery)` guarded in global.R.
- Font Awesome icons: use names that exist in the shiny version installed (check with `shiny::icon("name")`).
- bslib on the build machine was 0.6.1: `navset_hidden`, `nav_panel_hidden`, `layout_columns` are available.
- The previous-apps text in `modules/Admin/admin_previous_apps.R` (`PREVIOUS_APPS`) should be updated if apps move
  or get URLs (only Funding Programmes and VentureDeals have URLs so far).

## 11. Where the source code for each feature is

| Feature | App | Path in its zip |
|---|---|---|
| Programme search, bulk import, add, browse, charts | Funding Programmes | `modules/generate_programme`, `bulk_import`, `add_single`, `browse_data`, `visualizations`; parser in `R/utils_common.R` |
| Same, newer layout | Business Operations Suite | `modules/Funding Programmes/*.R` |
| Fit scoring, ranking | Grant Compass | `R/mod_prioritise.R`, `calc_score()` in `R/utils.R` |
| Decisions, decision log, meet, ideas, weekly | Grant Compass | `R/mod_decisions.R`, `mod_declog.R`, `mod_meet.R`, `mod_ideas.R`, `mod_weekly.R`, `R/collab_helpers.R`, `R/ideas_engine.R` |
| Contacts, outreach, email | Business Operations Suite | `modules/Communications/process_contact.R`, `explore_contacts.R`, `customise_communication.R`, `send_email.R`, `smtp_config.R` |
| Application sections | Business Operations Suite | `modules/Project Application/project_details.R`, `business_case.R`, `team_impact.R`, `diagram_generator.R`, `claude_diagrams.R` |
| Canvases | Business Operations Suite | `modules/Strategy Canvases/bm_canvas_generate.R`, `bm_canvas_view.R`, `de_canvas_generate.R` |
| Gantt, Trello, email notices | Business Operations Suite | `modules/Gantt to Tickets/upload_gantt.R`, `review_edit.R`, `submit_boards.R`, `email_*.R` |
| Decision tree with expected value | BooksNetworks StrategySixS | `R/utils_decision_tree.R` |
| RACI, FMEA, risk | BooksNetworks StrategySixS | `modules/Six Sigma Analysis/*`, `modules/Strategic Analysis/*` |
| Sign-in, Sheets via service account | VentureDeals | `R/auth.R`, `R/sheets_backend.R` (already ported) |

When porting: keep the old logic and prompts, but swap their storage calls for `store_*`, their API code for
`claude_call()`, their layout for the module format in 4.2, and their styling for the classes in section 6.

## 12. What 0.2 added (from the research doc) and how it was tested

All 12 additions in the research doc's priority table are built: per-opportunity partner access with end dates and
reviews, view audit, sharing labels, one-time sign-in codes, opportunity types, agreements and IP register, stage gates,
test and learning cards with an experiment library, technology radar with TRL and POC tracker, post-award pack,
portfolio map with metered funding, Monday digest, calendar file and Slack posts, the Claude web-search watch list,
and requests/challenges partners can answer.

Tested in testing mode (CSV): every group and sub-tab opened with no errors; each feature used once; a partner saw
only Home and Requests and only the one opportunity shared with them, and could answer a request; an expired user was
refused; one-time codes (wrong code refused, right code signs in); 27 unit checks (visibility rules, Claude filter,
gates, RICE, iCalendar, Sheet header migration, sign-in expiry, plus the phase 1 checks). **Not tested against the real
services:** Google Sheet, BigQuery, SMTP, Slack, Trello and Claude web search (no credentials in the build sandbox).


## 13. What 0.3 added (phases 2 to 5) and how it was tested
- **New helpers:** `R/qualify.R` (programme text parser, fit score, eligibility status) and `R/decide.R`
  (decision records; a Go moves the opportunity to Plan and opens a `projects` row; a No go moves it to Learn with
  outcome "not pursued").
- **New tables:** people, decision_options, decision_inputs, raci, risks, budget, answers, milestones (added to the
  Sheet or BigQuery automatically on first write).
- **No `planned:` entries remain** in the registry; 60 modules, 14 groups.
- **Partner modules:** home_board, requests, decisions, decision_log, weekly_updates.
- **Fixes found in testing:** dropdowns with no rows (`choices_of()` in utils.R), `jsonlite::validate` masking
  `shiny::validate` (always write `shiny::validate`), length-zero `if` in observers (an error in an observer ends the
  session: guard with `isTRUE()` and `[1]`).
- **Tests (testing mode only):** `tests/drive3.py` runs the whole lifecycle in a browser (add, bulk import, eligibility,
  scoring, ranking, decision Go, work packages, RACI, risk, budget, draft, checklist, submit, weekly update with blocker,
  missed milestone into Meet by exception, outcome, win rate, every tab, partner view); `drive2.py` still passes;
  unit.R, unit_sheets.R and unit2.R pass with 0 failures. Real services are untested.
- **Next ideas:** test against the real Sheet and keys; Trello card sync both ways; reviewer-score import in Learn.


## 14. What 0.4 added (calendar, Titan, follow-up) and how it was tested
Asked for: an admin tab where Claude finds grants, programmes and other schemes with descriptions and deadlines; everything
found goes into a calendar; admins appoint people to events; the app emails them directly so every action is followed up
before the deadline; the same Titan connection as Atera Operations Hub; admin pages behind code 7818; visualisations.

- **R/titan.R** (ported from Atera Operations Hub `R/dpet/utils_titan.R` and `modules/API Settings/titan_auth.R`, rewritten
  for httr): sign-in parser for `authenticateT.R` (plain text, never sourced), auto sign-in at start from `TITAN_EMAIL` /
  `TITAN_PASSWORD` or the keys folder (`CP_KEYS_DIR`, on Windows `C:/111_SecA/_q_api`), SMTP through
  smtpout.secureserver.net or smtp.titan.email:465, CalDAV discovery on dav.myprofessionalmail.com / dav.titan.email /
  dav-eu.titan.email, event PUT, iCalendar builder (UTC times, escaping, folding, ATTENDEE, METHOD:REQUEST), MIME message with a
  text/calendar invitation. The password is only in `.titan` (server memory).
- **R/notify.R `send_email(to, subject, body, cc, calendar)`** is the one send step: Titan when signed in (setting
  `mail_route`: auto | titan | smtp), else the SMTP variables. Every send is in `notifications_log` (no secrets).
- **R/events.R**: `all_events()` (fund_events + closing and opening dates + milestones + POC, TRL and monitoring dates, with
  fixed ids such as `close-<programme_id>` so any of them can be assigned), `events_for(ctx)` (partners also get events they
  are appointed to), `assignment_view()`, templates (`MESSAGE_TEMPLATES`, `{placeholders}`), `email_assignee()`,
  `push_event_to_titan()`, `due_reminders()` / `send_event_reminders()` (days in `reminder_days`; overdue or unconfirmed are
  chased every `chase_after_days`; once a day at most), scan prompt, parser and `save_scan()` (dedup programmes by funder +
  name, events by programme + kind + date).
- **Tables:** `fund_events`, `assignments` (append, latest per `assign_id`; status `removed` hides one), `scan_log`;
  `messages` gained `event_id, subject, cc, status, detail, direction` (added to the end of old headers automatically).
- **Tabs:** Calendar group (`calendar_view`, `my_actions` for members and partners; `follow_up`, `comms_log`, `calendar_charts`
  for members; appointing, sending and adding events need `ctx$admin_ok()`); Admin `admin_funding_scan`, `admin_titan`.
  General settings got reminder days, chase interval, scan horizon and time zone. Slack event `assign`.
- **Scripts:** `scripts/send_reminders.R` (run daily); the weekly digest now lists "Your actions" and, for admins,
  deadlines with nobody appointed and actions overdue or unconfirmed.
- **Admin lock:** unchanged: Admin needs code 7818 (`CP_ADMIN_CODE`) except on Windows, as the user first asked.
- **Tests (testing mode):** `tests/unit4.R` 35 checks (sign-in file, keys folder, no password in logs, ics, MIME, routing
  through Titan with `curl::send_mail` replaced, CalDAV PUT with `httr::VERB` replaced, scan parse and dedup, reminders,
  chasers, digest, send checks). `tests/drive4.py` browser run: wrong code refused and 7818 accepted, Titan file sign-in and
  sign-out, scan without key, event added, two people appointed (email failure reported when no mailbox), board and mark
  done, send checks, charts, every tab, partner sees only their action and updates it, admin sees the update.
  Fixed on the way: chart with no unassigned deadlines, an old `team_ranking` NA-name error, dropdowns rendered inside
  `renderUI` getting no choices.
- **Not tested:** a real Titan mailbox and calendar, real Claude web search.
- **Note:** Atera Operations Hub contains a copy of CollaborationPlanning's storage code marked v0.8.0 (`R/collab_planning/`).
  This 0.4 build continues from 0.3 in the "Modular RShiny" chat. If a v0.8 exists elsewhere, merge before deploying.


## 15. What 0.5 added (bringing partners in) and how it was tested
Asked for: what would make people want to join the collaborations; the user chose to build a shareable invitation page,
one-click sign-in from emails, a clear deal for each partner, and document requests with upload.

- **R/collab.R:** `login_link()` / `link_line()` / `check_login_token()` / `revoke_links()` (48-hex token, only its SHA-256 in
  `login_links`, valid `magic_link_days`, refused if the person is inactive or expired; `go` = "group/sub" opens that tab);
  `add_partner_user()`, `grant_partner_access()` (Internal becomes Shared, Confidential refused), `add_contact()`;
  invitations (`invite_url()`, `invitation_by_code()`, `invite_public_ui()`, `invite_public_server()` with consent,
  honeypot field and 3 replies per visit); `track_record()`; `deal_numbers()` (share x budget, else programme maximum;
  grant at the budget's funded % or the programme rate); document requests (`new_doc_request()` also creates assignment
  `asg-<id>` on event `doc-<id>`, so reminders, My actions and Follow-up work; `update_doc()` keeps it in step);
  `file_put()` / `file_get()` (Google Drive shared-drive folder via the service account, scope drive, else `uploads/`).
- **Sign-in:** `auth_server()` reads `?login=` once, signs in (no one-time code: the link proves the mailbox), removes the token
  from the address bar, and app.R opens `go` after the first flush. Deactivating a person revokes their links.
- **Public page:** app.R shows `invite_public_ui()` instead of the sign-in page when `?invite=` is present and nobody is signed in.
  Views are counted in `view_log` (entity `invitation`, email `public`).
- **Emails:** every appointment, reminder, chaser, welcome, deal offer, document request and the digest now carry a personal
  sign-in link (when `{app_url}` is in the template and `CP_APP_URL` is set).
- **Tables:** `login_links`, `invitations`, `invite_responses`, `deals`, `doc_requests`. Settings: `org_name`, `privacy_contact`,
  `privacy_notice`, `track_record`, `drive_folder_id`, `magic_link_days`, `max_upload_mb`.
- **Tabs:** Team up `invitations` (admin creates, approves: user + access + contact + consortium "interested" + deal offered +
  welcome email), `partner_deals` (members draft, admins offer; offering also gives access), `doc_requests` (members);
  Partners `my_deal` (accept = consortium "committed"; question or decline needs a message; the offerer is emailed) and
  `my_documents` (upload; type and size checked; requester emailed). Submit checklist: "Every requested document uploaded".
- **Tests (testing mode):** `tests/unit5.R` 31 checks; `tests/drive5.py` browser journey (invitation made, public page seen
  without an account, consent required, reply, view counted, brought in, sign-in link lands on Your deal, deal accepted,
  forged link refused, document requested, uploaded, downloaded intact, accepted, every tab). `drive4.py` and `unit4.R`
  still pass. Fixed on the way: empty invitation tables, the public form losing typed text when showing an error.
- **Not tested:** real Google Drive upload, real email delivery of links.
- **Next ideas from the review (not built):** partner self-service profile, "new calls that fit you" emails, partners
  drafting assigned sections in 6 Write with comment threads, a partner bid-status view, an unsubscribe link and an NDA
  tick before Confidential items are shared.
