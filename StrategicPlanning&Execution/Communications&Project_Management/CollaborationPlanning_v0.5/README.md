# Collaboration Planning

Choose the right funding programmes, team up with collaborators, and deliver the work.
Built from Funding Programmes, Grant Compass, Business Operations Suite, BooksNetworks StrategySixS, VentureDeals and Atera Operations Hub
(see Admin > Previous apps). Version **0.5**: every group is built, plus the Calendar group, the Claude funding scan, the Titan mailbox, public invitations, partner deals, document uploads and sign-in links in emails.

## What's in it
| Group | Sub-tabs |
|---|---|
| Home | Pipeline board of every opportunity, "Needs you" box, calendar download |
| Calendar | Calendar (month view of every deadline and key date; admins appoint people and email them with a calendar invitation), My actions, Follow-up (board, reminders, chasers), Messages (templates, checks before sending, timeline per person), Charts (timeline, weekly load, readiness, workload, funnel) |
| 3 Team up (0.5 additions) | Invitations (a public page per call, replies, "Bring them in"), Partner deals (role, share, grant, time, IP, payment; offered and accepted), Document requests (ask, chase, accept or send back) |
| Partners (0.5 additions) | Your deal and Your documents (for partners: accept the deal, upload what is asked) |
| Portfolio | Opportunities (any type, sharing label, RICE, explore/exploit), Portfolio map, Metered funding, Gate reviews |
| 1 Discover | Browse (re-check at source, stage gate), Claude live search, Bulk import (labelled text), Add entry, Charts |
| 2 Qualify | Eligibility check (met / not met / unclear per condition), Team scoring, Team ranking, Go/no-go tree |
| 3 Team up | Collaborators (people), Partner match, Outreach (Claude drafts), Consortium per bid |
| 4 Decide | Decisions (options, inputs, Driver and Approver, Go opens a project), Decision log, Meet by exception |
| 5 Plan | Work packages (template, Gantt), RACI, Risk register, Budget by partner |
| 6 Write | Section drafts (versions, Claude drafts), Question sets, Canvas, Submit checklist |
| 7 Deliver | Weekly updates, Milestones (missed ones open a decision), Trello board, Exploitation plan (versions), Monitoring meetings, Spend against profile |
| 8 Learn | Outcomes and lessons, Win rate |
| Experiments | Ideas and insights, Test cards, Learning cards, Experiment library |
| Technology | Radar, Technologies (TRL 1-9 with evidence), Proofs of concept, Watch list (Claude web search) |
| Partners | Organisations (health), Partner access (per opportunity, with end date), Agreements (NDA... Lambert models), IP register, Requests and challenges |
| Admin | Funding scan (Claude finds schemes with descriptions and key dates, into Discover and the Calendar), Titan mail and calendar, Users and access, Access review (and view audit), Storage, Claude API, Trello, Notifications (email, Slack, digest, calendar), General settings, Data import, Previous apps, Activity |

Partners see Home, 4 Decide, 7 Deliver and Partners, and only opportunities shared with them.

**Opportunity** = one row in the `programmes` table with a type: funding programme, project, idea, technology or partner request.

## Security
- Partners see only Home and Requests, and only opportunities an admin has shared with them (Partners > Partner access), never Internal ones, and only until the access end date.
- Sharing label on opportunities, insights, agreements, IP: Internal (team), Shared (invited partners), Confidential (admins, owner and named people only; never sent to Claude).
- Sign-in can end on a date (`expires_on`); optional emailed one-time code (General settings > Security).
- Admin > Access review: confirm or remove partner access that is due; see every view of shared or confidential items and every download.
- Titan mailbox password: from `TITAN_EMAIL`/`TITAN_PASSWORD`, `authenticateT.R` in the keys folder (Windows `C:/111_SecA/_q_api` or `CP_KEYS_DIR`) or a file an admin loads; held in server memory only, never stored or logged.
- A partner appointed to an event sees that event and their action in Calendar > My actions, not the opportunity behind it (share that in Partners > Partner access).
- Invitation pages (`?invite=<code>`) show only what the invitation says (and the funder, amount and deadline if "Show the funder" is ticked); Confidential opportunities cannot have one. Replies need consent to the privacy notice (General settings) and are kept with the notice version.
- Sign-in links in emails (`?login=<token>`) need `CP_APP_URL`. Only a hash of each token is stored; links end after `magic_link_days`, stop when the person is deactivated or their access ends, and the token is removed from the address bar on use.
- Uploads: allowed file types and size limit (`UPLOAD_TYPES`, `max_upload_mb`); kept in a Google shared-drive folder (General settings, shared with the service account) or, if none, in `uploads/` on the server (lost on shinyapps.io restarts).
- Moving an opportunity forward goes through a stage gate (checklist + admin approval; checklists in `GATE_CRITERIA`, R/config.R).

## Scheduled jobs (shinyapps.io has none)
`Rscript scripts/send_reminders.R` (daily: calendar reminders and chasers), `Rscript scripts/send_digest.R` (weekly digest) and `Rscript scripts/check_watch_list.R` (watch list), for example from
Windows Task Scheduler on a computer with the same `.Renviron`. Both can also be run from buttons in the app.

## Run it now (testing mode)
```r
source("install.R")   # once
shiny::runApp()
```
With no Google set-up, data is kept in CSV files in `data/`. Sign in with an email listed in `ADMIN_EMAILS`
(default `joseph.zr@atera-analytics.co.uk`), then add the team in Admin > Users and access.

## Sign-in and admin
- **Sign-in** works like VentureDeals: the email must be in the `allowed_emails` tab of the Google Sheet (or the local
  CSV in testing mode) and active. Five wrong attempts lock the form for five minutes. Every attempt goes to `login_log`.
- **Roles**: `admin`, `member`, `partner`. People in `ADMIN_EMAILS` are always admins.
- **Admin group** (all API and general settings) is visible to admins only. Opening it asks for the admin code
  (`CP_ADMIN_CODE`, default **7818**) unless the app is running on **Windows**, where no code is needed.
  shinyapps.io runs on Linux, so the code is always asked for there.

## Storage: Google Sheet and BigQuery
Every write goes to both services when they are set up; reads come from the Sheet (quick), else BigQuery, else CSV.
If one service fails, the other still saves and the error appears in Admin > Activity.
1. In Google Cloud, create a service account; enable the **Google Sheets API** and **BigQuery API**; download its JSON key.
2. Save the key as `auth/google_service_account.json` (it is bundled when you deploy; never commit it).
3. Create a Google Sheet; share it with the service account's email as **Editor**.
4. Give the service account **BigQuery Data Editor** and **BigQuery Job User** on your project.
5. Copy `.Renviron.example` to `.Renviron` and fill it in (on shinyapps.io: app Settings > Variables).
6. Start the app and open Admin > Storage. Missing tabs and tables (`cp_` prefix in BigQuery) are created with headers.

Tables: `allowed_emails`, `login_log`, `settings`, `changelog`, `programmes`, `question_sets`
(later phases add `priorities`, `eligibility`, `consortium`, `decisions`, `projects`, `tasks`, `weekly`, `outcomes`, ...).
All columns are stored as text so the Sheet and BigQuery hold the same rows.

## Deploy to shinyapps.io
```r
rsconnect::deployApp(appDir = ".", appName = "collaboration_planning")
```
Then set the variables from `.Renviron.example` in the app's Settings > Variables and restart.
Files written to `data/` on shinyapps.io are lost on restart, so connect the Sheet and BigQuery before real use.

## Layout
```
app.R                     UI shell, sign-in gate, admin lock, wires the modules
global.R                  packages (deployment list), sourcing order, start-up
R/config.R                variables, settings defaults, stages, table schemas
R/google_sheets.R         Sheets REST API with a service account (no googlesheets4)
R/bigquery.R              BigQuery through bigrquery (optional package)
R/store.R                 one storage interface: Sheet + BigQuery + CSV, cache, change log, settings, users
R/auth.R                  sign-in and the admin code lock
R/programmes.R            maps old Funding Programmes / Grant Compass columns to one programme record
R/integrations.R          session keys, Claude test call, Trello
R/opportunities.R         opportunity types, who can see what (visible_opps), evidence score, RICE, audit, calendar
R/claude.R                claude_call() with optional web search; claude_safe() drops confidential rows
R/notify.R                email (curl SMTP), Slack webhook, weekly digest
R/stage_gate.R            stage moves with gates, shared stage picker, team_only()
scripts/                  send_digest.R, check_watch_list.R
R/seed.R                  first admin and the three example question sets
R/module_loader.R         finds and loads modules/<Group>/<id>.R from their headers
R/nav.R                   sidebar and group pages from the registry
modules/_module_registry.yml   groups, sub-tabs, planned sub-tabs
modules/<Group>/<id>.R    one file per sub-tab: header + <id>_ui(id) + <id>_server(id, ctx)
www/styles.css            Grant Compass design language
```

### Add a sub-tab
1. Create `modules/<Group>/<new_id>.R` starting with the header block (copy one from any module) and define
   `<new_id>_ui(id)` and `<new_id>_server(id, ctx)`.
2. Add `<new_id>` to the group's `modules:` list and to `modules:` in `_module_registry.yml`.
3. `ctx` gives you `ctx$user()`, `ctx$is_admin()`, `ctx$admin_ok()`, `ctx$data$<table>()`, `ctx$bump()`,
   `ctx$settings()`, `ctx$role()`, `ctx$is_partner()`, `ctx$read(tab)`, `ctx$log_view(...)` and `ctx$nav(group, sub)`.
   Save with `store_append()` / `store_replace()`. `ctx$data$programmes()` is already filtered to what the person may see.
4. Partners can open a sub-tab only if its registry entry lists `roles: [member, partner]`; guard writes with `team_only(ctx)`.

## Build phases
All five phases are built (0.3); 0.4 added the Calendar group, Admin > Funding scan and Titan; 0.5 added invitations,
partner deals, document requests and sign-in links. Tested in testing mode (CSV files, no keys): browser runs of every
tab, the invitation-to-upload journey and the partner's view, plus 66 unit checks for 0.4 and 0.5.
**Not tested against the real services:** Titan (email and calendar), Claude web search, Google Sheet, Google Drive,
BigQuery, Slack, Trello.
