# Structure (build of 14 Nov 2026)

- `app.R`: entry point. Sources `global.R`, then every file in `modules/`, builds the sidebar and the server.
- `global.R`: packages and the one place where `R/` is sourced, in order. `R/_disable_autoload.R` stops Shiny sourcing `R/` a second time.
- `R/`: shared helpers (no UI). Capital.com side: `utils_cc_*.R` (api, catalog, patterns, chart, records + Trade Log, sheet, advice + evidence, plan + course checks).
- `modules/`: one file per screen or group of sub-tabs, each holding its `_ui` and `_server`:
  - `trading_desk.R`: the Trading Desk layout (A Morning Sheet, B Analyse & Place, C Review, D Trade Log, E-G, Setup). It arranges the pieces of `trading_records.R` (IG / Morning Sheet) and `cc_trading_records.R` (Capital.com).
  - `api_config.R`: BigQuery, Claude API, Capital.com, Trello & Jira configuration tabs.
  - `weekly_activities.R`: the six weekly activity sub-tabs used by `pattern_matrix.R`.
  - `unit3_workbench.R`: the workbench and its guides.
- `tests/`: `Rscript tests/test_*.R` with `R_LIBS` pointing at the stub libraries; `harness_cc_app.R` runs the Capital.com screen against a fake broker.

BigQuery: two stores, each reads a table once per session and appends its own writes to memory.
`cc_` tables: `R/utils_cc_records.R` (`cc_tables`); heavy JSON columns (`cc_heavy_cols`) are read one row at a time.
`trading_` tables: `R/utils_trading_records.R`.

To add a sub-tab: write `<id>_ui` and `<id>_server` in one file under `modules/`, add its `tabItem` and server call in `app.R`.

## Set-up success forecast (6 Dec 2026)
- `R/utils_cc_scorer.R`: chance that a live set-up reaches its target before its stop, from the scan's own past cases. Walk-forward test (5 time blocks), compared with the simple past rate (skill), trusted only as far as it beat it, break-even with the spread, calibration in three bands. Ridge logistic regression on ADX, distance from the 50 EMA, RSI and reward:risk.
- `modules/cc_trading_records.R`: forecast table under "Patterns alive" (tab 2), a forecast column on each scenario, an ML_SCORE event saved with each deal, and "Forecast check" in Statistics (Brier against the simple win rate, calibration on your closed trades).
- The Flutter app (`lib/core/scorer.dart`) gives identical numbers (tool/t_scorer.dart).

## Course Quiz (13 Dec 2026)
- `www/quiz/lat_u3_quiz.json`: 240 multiple-choice questions, 40 per week of the six-week course, the same file as the phone app.
- `R/utils_quiz.R`: the engine, with the same rules and the same attempt JSON as the phone (`lib/core/quiz.dart`). It also writes PDF (Cairo), HTML and CSV downloads.
- `modules/course_quiz.R`: the sidebar item "Course Quiz (Weeks 1-6)". Its tabs are Take a quiz (practice or exam, weeks, topics, difficulty, pools, timer, pass mark, shuffling, mock exam), Progress, Review mistakes and Question bank. Each finished quiz is saved as event QUIZ, and the history includes the phone's quizzes.
- `tests/test_quiz.R`: checks the bank and the engine, plus cross-app parity with tool/t_quiz.dart.

## 13 Dec 2026: in step with the phone app (guide Note20_3)
- R/app_registry.R + modules/_module_registry.yml (generated from the phone registry by tool/make_r_registry.py), sidebar Search, What's new (R/version.R), "API Settings".
- R/utils_save_formats.R: the phone's formats (PDF with page sizes, HTML, PowerPoint from R/save_templates, PNG, JPG, SVG, CSV, Excel, Word, Markdown, Text) made from the data. Checked: all 90 rows in PDF, Word, Excel and HTML; no word outside the PDF page; LibreOffice opens Word, PowerPoint and Excel. The Course Quiz tables have an "All formats (zip)" download.
- live_claude_model() in R/utils_api_manager.R: the same mapping as the phone.
- Not yet in R: the Today page, the Keys Folder / Audit section, session log files, and the full save bar on every table.

## v1.7.0 additions (same as the phone)
- `R/utils_app_rules.R`: Today (attention lines), Keys Folder status (masked), App Lock (salted SHA-256 in `~/LAT U3 Desk/lock.json`), audit, Session Logs (`~/LAT U3 Desk/Session Logs`, one file per run), prefs (`prefs.json`: recent tabs, lock, logs kept, save formats). Folder: `LAT_U3_HOME` overrides.
- `R/utils_table_save.R`: the save bar on every table. Modules use `save_DTOutput` / `save_renderDT` / `save_dataTableOutput` / `save_renderDataTable` / `save_tableOutput` / `save_renderTable` (same arguments as DT / shiny); the render side records the data and registers `<output id>__save`.
- `modules/app_extras.R`: Today, Keys Folder + App Lock & Audit, Session Logs, the lock cover.
- `tests/test_app_rules.R`: checks for both files (no Shiny needed).

## v1.9.0 additions (Improvements Proposed #3, #4, #8; same rules as the phone)
- `R/utils_week_bias.R`: this week's trend summary (Claude + web search), WEEK_BIAS events, with / against per scenario, plan rule "This week's bias".
- `R/utils_vol_rules.R`: volatility regime (ATR now vs last 100 candles, spike, size factor) and volume confirmation for breakouts; plan rules "Volatility regime" and "Volume confirms the breakout".
- All three rules have Block / Warn / Off in Setup (Warn by default). Tests: `tests/test_week_bias.R`, `tests/test_vol_rules.R`.

## v1.10.0 additions (20 Dec 2026): improvements taken from the Atera Operations Hub (R app 1.4.18)
- `R/utils_hub_extras.R`: Claude continuation (`CLAUDE_ANSWER_TOKENS` 64,000, `CLAUDE_AUTO_CONTINUE` 3, `claude_continue_prompt`, `claude_join_continuation`, used by `call_claude_web` in `R/utils_api_manager.R`; a refused max_tokens is halved and asked again); offline answers (`hub_cache_put` / `hub_cache_get`, `<LAT U3 Desk>/.cache/bigquery/<table>.rds`, used by the read of both stores); `rt_from_df` (a data frame as a rich table).
- `R/utils_table_rich.R` (Hub file): vector PDF tables and styled Excel. `vis_save_formats` uses them whenever a save holds one table (the save bar on every table), falling back to the old layout on any error.
- `R/utils_bq_backup.R` (Hub file) + `modules/hub_tools.R`: API Settings > Tables Check and Database Stats & Backup (registry rows with platform "r").
- `www/js/app_ux.js` (Hub file, without tap-to-edit), `www/js/hub_full.js`, CSS at the end of `www/css/global.css`: read aloud, text size, dark mode, dictation, full screen.
- Tests: `tests/test_hub_extras.R` (continuation against a stand-in Claude stream, offline copies through the real store, PDF / Excel tables checked with pdftotext / openxlsx, backup DDL and INSERT quoting, registry).
- Not taken: the Hub's Look bar / palettes and page footer (its saves are browser pictures; this app's saves are made from the data), lazy module loading (the app is small enough to load at once), Parse & Preview (this app has no bulk-upload tabs).
- Also in 1.10.0: `cc_ml_runs` gets sharpe, sortino, max_dd, size_risk_pct, size_why (`added`, ALTER on first write); H. Machine Learning "Send this size to the ticket" -> `session$userData$ml_ticket` -> tab B box 2 "Use the machine-learning size" (size = box-2 size x ML risk / scenario risk); the Trade Sheet prints the scenario score and chance (`cc_scenario_snapshot` keeps score / chance / score_why). The registry was regenerated from the phone (Tables Check and Database Stats & Backup are in both apps).

## Added in 1.11.0 (22 Dec 2026)

- `R/utils_cc_edge.R` (pure) + `modules/edge_lab.R`: replay of past cases with the scenario's own stop, target and spread (`cc_replay`, `cc_edge`, `cc_edge_scenarios`), long test of the two course set-ups (`cc_lab_test`), no-edge test, size from risk, shock day, trade manager, loss limits, frozen-rules demo test, records check, verdict bar. `cc_edge_desk()` runs inside `cc_trading_records_server`. Table `cc_edge_tests`; new columns in `cc_trades`: rules_version, edge_code, edge_exp_r, spread_entry. Tests: `tests/test_cc_edge.R`.
- `R/utils_hedge_fund.R` (pure) + `modules/hedge_fund.R`: Hedge Fund group (sidebar `hedge_fund`). Tables `cc_hf_selections`, `cc_hf_snapshots`, `cc_hf_allocations`. Candidate lists are saved in `cc_settings` (`hf_u_*`). Prices: Yahoo, kept one day in the cache folder. Tests: `tests/test_hedge_fund.R`.
- `modules/market_tools.R` (sidebar `market_tools`): compare markets, one market in depth, hedge, energy reports and weather, futures and options.
- `R/utils_cc_patterns.R`: scans use light lists instead of data frames (`cc_fast`); results unchanged.

## Added in 1.12.0 (22 Dec 2026)

- `R/utils_hf_metrics.R` (pure) + `modules/hf_metrics.R`: the metric catalogue (`hf_metrics`, 128 rows in four areas) and the chooser used by Hedge Fund and Market Tools. Company accounts from Yahoo (`hf_fetch_fund`, two ways in), coins from CoinGecko (`hf_fetch_coins`). Table `cc_hf_metrics`; the chosen set is saved in `cc_settings` (`hf_metric_set`).
- `R/utils_hedge_fund.R`: period of analysis (`hf_horizons`, `window`), selection period (`select`), Crypto portfolio, comparators (`hf_compare`, `hf_peer`). Each portfolio has `nav` (the chosen period) and `lnav` (up to 24 months, for trend, hedge and rolling lines).

## Added in 1.13.0 (23 Dec 2026)

- `www/js/story_player.js` + `www/css/story.css`: one clock for all motion (play, pause, 0.25x to 2x, video). Part 2 plays the flow diagrams, part 3 any Plotly chart (lines and candles, bars, points, grids). It works on a copy laid over the original and is self-contained.
- `R/utils_story.R` (pure): text format (`@design`, `@component`, `@connection`, `@scene`), checks before playing (`story_plan`), layout and static SVG (`story_svg`), prompt for Claude, stories with today's facts (`story_live_trade`, `story_live_fund`).
- `seed/stories/*.txt`: the nine diagrams. To add one, add a file here and, to show it on a screen, a line in `story_places` and a `story_slot(id, place)` in that screen.
- `modules/story_ui.R`: slots, the Animated Diagrams page (sidebar `stories`), saved stories in `cc_settings` (`story_<id>`).
- Tests: `tests/test_story.R`.
