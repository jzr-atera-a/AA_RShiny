# DSA Interactive Academy

An R Shiny app for Meta / Google interview preparation: step-through visualisers for every core
data-structure and algorithm topic, a local Python judge with 63 LeetCode-style problems, mock
interviews, an AI-assisted coding round, code-reading drills, behavioural (STAR) and system-design
practice, saved progress, and diagram export (PNG / SVG / PDF / HTML / GIF / JSON) to a local
folder or Google Drive.

## Version 9.0.1 — fix: "input string 1 is invalid UTF-8" at start on Windows

What changed:
- At start the app runs Python to read its version. On Windows, Python (or the Microsoft Store
  "python" alias, or the `py` launcher) can print in the Windows code page; R read that as UTF-8 and
  `trimws()` stopped the app. Python is now asked for UTF-8 (`PYTHONIOENCODING`, `PYTHONUTF8`), and all
  text coming back from Python (version check, judge, AI-round runner) is cleaned with `fix_utf8()`
  (`practice/engine.R`): Windows code-page text is converted, anything unreadable is dropped. The
  version check can no longer stop the app; if no usable Python is found the usual banner is shown.
- The bug was already in v8; it shows up only with some Python installs.

Tested: reproduced the exact error with a stand-in "python" that prints a code-page character — v8
fails with `Error in sub(re, "", x, perl = TRUE) : input string 1 is invalid UTF-8`, 9.0.1 starts. The judge
still runs with real Python 3.13; the 9.0.0 browser checks pass again.
Not tested: on Windows itself.

## Version 9.0.0 — same features as the Android app

What changed:
- Google Drive sign-in for a free Google account through `gd_cred.txt` in the keys folder (device flow:
  *Sign in with Google*, *Create gd_cred.txt template*, *Read gd_cred.txt again*), exactly as in the
  Android app. The old browser sign-in with a cached token in `data/.gargle` is gone.
- Keys are read in place and never copied. The Drive key is a file name in the keys folder (a full path
  still works), a key picked for this session only, or the BigQuery key. Uploads are no longer stored in
  `data/secrets` — delete that folder if an older version created it.
- Keys folder: `LAT_CRED_DIR`, else `C:/111_SecA/_q_api`, else `C:/111_SecA`.
- Changes not yet written to BigQuery, and the last data seen, are copied to `data/offline_cache.rds`
  a few seconds after each change and restored at start, so they survive a restart. BigQuery stays the
  master copy; the pending changes are written as soon as it connects.
- Version and *What's new* in the sidebar (`APP_VERSION` in `global.R`).
- Fonts (Inter, JetBrains Mono) are bundled in `www/fonts` with their SIL OFL licences; no Google Fonts
  request.
- Mock interview: *Run examples* sends the code that is in the editor at the moment of the click.

Tested (R 4.3.3, headless Chromium, DuckDB stand-in for BigQuery, Python stand-in for Google's OAuth server):
- Every R file parses. The existing BigQuery store test passes (offline queue, connect, create tables,
  flush, reload, coalescing, bad-change isolation, reset).
- Offline copy: changes made with no connection are restored in a new R process, shown before
  connecting, written to BigQuery on connect and read back without duplicates. The timer save fires.
- `gd_cred.txt`: template (same text as the phone), clear message when client_id is empty, device code,
  pending → ok, refresh token written back with comment lines kept, token refreshed, googledrive accepts
  the token (`drive_has_token()` TRUE), service key by name from the keys folder, session-only key,
  missing-key message, nothing written to `data/secrets`.
- In the browser: sidebar shows *DSA Academy 9.0.0 · What's new*; Inter loads from `www/fonts`, no
  request to Google Fonts; Drive page status, template button and full *Sign in with Google* flow
  (code shown → approved → signed in, token in the file, app still running); interview *Run examples*
  judges code typed into the editor just before the click.
- A crash found in testing was fixed: the sign-in poll read a reactive value outside a reactive context.

Not tested:
- Real Google sign-in and real Drive uploads (no access to Google from the test machine); real BigQuery.
- Windows paths (`C:/111_SecA/...`) — only the `LAT_CRED_DIR` route was exercised.
- The 404 for `strftime-min.js` seen in the test browser also happens with v8; it comes from the plotly
  install on the test machine, not from this change.

## Run it

```r
install.packages(c("shiny", "shinydashboard", "plotly", "DT", "jsonlite", "later", "bigrquery", "httr"))
install.packages("googledrive")   # optional — only for saving diagrams straight to Google Drive
shiny::runApp("path/to/this/folder")
```

Python 3.8+ must be on the PATH (or set `Sys.setenv(DSA_PYTHON = "C:/Python312/python.exe")`
before launching) for the judge, the AI-assisted round and "Run it" in Code Reading.
Code runs **on your own computer** — run the app locally, not on a shared server.

### Where progress is saved: Google BigQuery

Every record (submissions, drafts, time on task, reviews, quizzes, mock interviews, AI-round, code-reading,
behavioural and design attempts, STAR stories, settings, export history) is stored in BigQuery, in 14 tables
named `dsa_*` in one dataset (default project `atera-2`, dataset `business_strategy`).

* **Connect automatically:** put the service-account `.json` key in `C:/111_SecA/_q_api` (Windows) or in the folder
  named by `LAT_CRED_DIR`, or point `DSA_BQ_KEY_FILE` / `ATERA_BQ_KEY_FILE` / `GOOGLE_APPLICATION_CREDENTIALS` at it.
* **Or connect by hand** in **APIs › BigQuery** (upload or paste the key, change project / dataset / prefix).
* Override defaults with `DSA_BQ_PROJECT`, `DSA_BQ_DATASET`, `DSA_BQ_PREFIX`, `DSA_BQ_LOCATION`.
* The service account needs *BigQuery Job User* on the project and *BigQuery Data Editor* on the dataset.
* Connecting creates the dataset if needed, runs `CREATE TABLE IF NOT EXISTS` for missing tables and
  `ALTER TABLE … ADD COLUMN IF NOT EXISTS` for missing columns. Nothing existing is dropped or rewritten.
* All tables are read in one query at connect; pages read from memory. Changes are written as one
  `BEGIN TRANSACTION … COMMIT` script a few seconds after you act (a minute for autosaved drafts and
  time on task), when a browser tab closes and when the app stops. The sidebar light shows the state.

`data/` next to the app (or `DSA_DATA_DIR`) only holds diagram exports and an optional Google Drive key — no database.

## Layout

| Path | What it is |
|---|---|
| `app.R` | Catalogue of pages, sidebar, server wiring |
| `global.R` | Palette, shared UI helpers, step player, quiz engine, topic problem lists |
| `modules/mod_*.R` | One module per page |
| `practice/runner.py`, `problems.json`, `build_bank.py`, `bank/` | Judge and problem bank (rebuild with `python build_bank.py`) |
| `practice/project_runner.py`, `projects/`, `build_projects.py` | AI-assisted round projects (rebuild / validate with `python build_projects.py`) |
| `practice/reading/` | Code-reading exercises (`python build_reading.py` re-validates answers by running them) |
| `practice/exporter.R`, `modules/mod_drive.R`, `www/js/export.js` | Diagram export and the Google Drive settings page (APIs › Google Drive) |
| `www/` | CSS, Ace editor, export libraries (all bundled for offline use) |

## Google Drive exports

Open **APIs › Google Drive**. Choose *Service account* (type the key's file name in the keys folder
`C:/111_SecA/_q_api`, or pick a key for this session only, or leave it empty to use the BigQuery key; share
the target folder or shared drive with the service-account e-mail — service accounts have no storage of
their own) or *My Google account*, which signs in through `gd_cred.txt` in the keys folder (OAuth client of
type "TVs and Limited Input devices", scope `drive.file`; the app writes the refresh token back into the
file). It is the same file the Android app uses. Keys are never copied into the app's data folder.
Files are saved as `{app}/{group}/{topic}/{diagram}/{yyyy}-{mm}/{stamp}_{diagram}.{ext}` (editable
template); missing folders are created and cached. Every export is listed in
`{app}/_index/manifest.csv` and `manifest.json`, which other Shiny apps can read — the settings page shows
ready-to-copy R snippets.
