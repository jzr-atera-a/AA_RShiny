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

## Changed in 1.13.1 (23 Dec 2026)

- Animations are optional and off by default. `app.R` has a small loader (`storySet`, `storyLoad`, localStorage `story_on`, input `story_on`): `www/js/story_player.js` and `www/css/story.css` are fetched only when the user turns animations on (Animated Diagrams page). Places for diagrams carry the class `st-only` and stay hidden and empty while off; `story_server` reads nothing until then.
- Start-up: the page is turned into HTML once when the app starts (end of `app.R`); R's byte compiler is off while the page is built and back on afterwards; whole tables are read with `bq_table_download(bq_table(...))` (no query job) in both stores; the calendar table check runs once per computer (marker file `~/.lat_u3_bq_ready_*`).
- LinkedIn 4:5: each diagram has a second drawing (`story_vertical`, optional `vcol`/`vrow` per component); the player's View (In the app / Video 16:9 / LinkedIn 4:5) redraws the preview as the exact video frame, charts are re-plotted with Plotly at that size; Record video saves exactly the preview.
- Readability: Course Quiz, the API Settings pages and the Debug Console sit on a white panel (`www/css/global.css`).

## Changed in 1.20.0 (26 Dec 2026)
- `R/utils_quant.R`: `QR_RATES_YE` from the BIS central bank policy rates (end of December 2015-2026, 16 currencies: G10 plus MXN, ZAR, BRL, TRY, INR, COP; Fed midpoint, ECB deposit rate); `qr_uip` and `qr_ols_nw` skip currencies without a rate.
- Diagrams: `HUBD_TABS`/`HUBD_DOMAIN_SUGGEST` gain `quant`; catalog keys `qr_spider`, `qr_wdm` (data) and `qr_mindmap` (Claude); builders `hubd_qr_spider_text`, `hubd_qr_wdm_text`, `hubd_qr_facts` in `R/utils_hub_diagrams.R`; `hubd_wdm_text(cell_note =)`. The Quant Research page servers return `list(page, table, note)` or `list(page, facts)`; `app.R` places `hubd_studio_ui("hubd_qr_<page>", "quant")` under five pages, each with `ctx$quant`.
- `modules/trading_desk.R`: `desk_chunks$po` follows the seven Plan & Order boxes again (po7 = this week's trend).
- `R/version.R`: `whats_new` (this version and 1.19.0) and `whats_new_earlier` (folded in the window).
- Tests: the four older files that halted now load the whole app first; `test_cc_advice` follows the no-trade rule; `tests/test_quant.R` 87.
- `REAL_ENVIRONMENT_CHECKS.md`: the checks to run on your computer.

## Added in 1.19.0 (26 Dec 2026)
- Sidebar group **Quant Research** (`app.R`): six pages, tab names `qr_fx`, `qr_pairs`, `qr_factor`, `qr_fc`, `qr_macro`, `qr_lib`. Nothing was added to the Unit 3 group, Step-by-Step Practice, Start here or Course Quiz.
- `R/utils_quant.R`: data layer (`qr_load`: Yahoo daily via `hf_fetch_many`, one file per symbol per day in `~/.lat_u3_cache/quant`, older files removed; `qr_align`; simulators `qr_sim_bars`, `qr_sim_panel` with planted pairs, `qr_sim_fx` with and without a carry premium), the shared harness (`qr_eval`, `qr_eval_table` with tries per strategy, `qr_bayes_sharpe`, `qr_ols_nw`; reuses `rl_metrics`, `rl_boot_p`, `rl_pbo`, `rl_sr_bar`), FX factors (`QR_FX`, `QR_RATES_YE` year-end policy rates 2015-2026, `qr_fx_monthly`, `qr_carry`, `qr_uip`, `qr_momentum`/`qr_mom_grid`, `qr_value`, `qr_combine`, `qr_regime_table`, `qr_states`, `qr_cot_parse`/`qr_cot_decay`, `qr_em_dm`), pairs (`qr_adf`, `qr_coint`, `qr_pair_scan`, `qr_pairs_bt`, `qr_pairs_grid`), factors (`QR_FACTORS` 22 incl. formulaic alphas, `qr_factors`, `qr_ic_table`, `qr_ic_pooled`, `qr_rolling_ic`, `qr_quantile_returns`, `qr_ridge_wf`, `qr_pca`, `qr_regimes`, `qr_anomaly`, `qr_info_bars`, `qr_bar_stats`), forecasts (`qr_forecast`, `qr_forecast_score`, `qr_vol_surface`, `qr_stress_*`).
- `R/utils_quant2.R`: `cc_tables$quant_runs` (cc_quant_runs, append-only) and `qr_run_row`; macro (`QR_FRED`, `qr_fred_events`, `qr_first_fridays`, `qr_events_parse`, `qr_expect`, `qr_reaction`, `qr_reaction_line`); news (`QR_POS`/`QR_NEG`, `qr_sent_score`, `qr_tfidf_top`, naive Bayes, `qr_headlines_parse`/`_from`, `qr_sent_eval`, `qr_sent_by_hour`); your trades (`qr_trade_mc`, `qr_trade_R`, `qr_trade_attrib`, `qr_trade_risk`, `qr_trade_hours`); portfolios (`qr_hrp`, `qr_bl`, `qr_bl_views_parse`, `qr_frontier`, `qr_port_compare`, `qr_pnl_attrib`, `qr_risk_factors`); Market Tools (`qr_hedge_compare`, `qr_dd_episodes`, `qr_ret_dist`, `qr_ma_compare`, `qr_futures_expiry`, `qr_convergence`, `qr_session_heat`, `QR_EIA`/`qr_eia_fetch`/`qr_eia_table`, `QR_SUPPLY`/`qr_supply_events`); H checks (`qr_ml_data`, `qr_cv_splits`, `qr_cv_compare`, `qr_perm_importance`, `qr_retrain`, `qr_psi`, `qr_drift`).
- `R/utils_quant_library.R`: `QR_LIBRARY` (concept cards), `QR_REFS` (checked references), `QR_LEFT_OUT`.
- `modules/quant_research.R` (FX Factors, Pairs & Spreads, Factor Lab; shared UI helpers `qr_*`), `modules/quant_research2.R` (Forecasts, Macro & News Lab, Learning Library), `modules/quant_desk.R` (`qr_dsx_*` in E, `qr_mlv_*` in H, `qr_hfb_*` Hedge Fund > Portfolio construction, `qr_mtx_*` nested in Market Tools).
- Changed: `modules/rl_lab.R` (box 4: Bayesian Sharpe, You vs the agents; `rl_lab_server(closed =)`), `modules/market_tools.R` (pieces in five tabs; `news`, `yahoo_hourly`, `fetch_text` arguments), `modules/hedge_fund.R` (tab and server), `R/utils_hedge_fund.R` (`hrp` in `hf_methods`/`hf_weights`), `modules/news_context.R` (reaction summary from `studio_ctx$reaction`), `R/utils_hub_diagrams.R` (spider and weighted decision matrix also in the Hedge Fund panel), `modules/trading_desk.R` (E section, H box), `global.R`.
- Keys: FRED and EIA keys typed in a page are used for that call only and not kept (otherwise `FRED_API_KEY` / `EIA_API_KEY`).
- Tests: `tests/test_quant.R` (80).

## Added in 1.18.0 (25 Dec 2026)
- `R/utils_rl.R`: `rl_run()` keeps the series the charts need; the tested agent is chosen on the training bars; `rl_boot_dist`, `rl_drawdown`, `rl_rolling_sharpe`, `rl_cost_curve`, `rl_fold_table`, `rl_agreement`, `rl_q_grid`, `rl_batch()` (many markets) and `rl_batch_findings()` (findings written from the numbers).
- `modules/rl_lab.R`: box 4 "Compare the algorithms" (8 tabs), box 5 "The policies" (6 tabs), box 7 "Automated analysis" (findings, hypothesis map, Sharpe per market, table; runs saved to cc_rl_runs).
- Tests: `tests/test_rl.R` now 39.

## Added in 1.17.0 (25 Dec 2026)
- `R/utils_rl.R`: simulator with known regimes (`rl_simulate`: random, trend, revert, mixed), causal features (returns over 1/5/20/60 bars scaled by volatility, MACD, RSI, ADX, DI, volatility regime), 54 market states, the volatility-scaled reward with costs (Zhang et al.), tabular Q-learning with counterfactual updates and data augmentation (Theate & Ernst), Recurrent RL on the differential Sharpe ratio (Moody & Saffell), seven baselines, metrics, moving-block bootstrap, PBO by CSCV (Gort et al.; Bailey et al.), the deflated-Sharpe bar, the exit-rule contextual bandit over `cc_manage_rules` with `cc_path`, `rl_run()` (walk-forward folds x seeds x agents, seven hypotheses), table `cc_rl_runs`.
- `modules/rl_lab.R`: tab H2 (research basis with the four sources, data and settings: simulated / Yahoo daily / Capital.com candles, hypotheses, equity and metrics, learning curves, Q policy, RRL weights, exit rule by state, method check, saved runs).
- Tests: `tests/test_rl.R` (25).

## Added in 1.16.0 (25 Dec 2026)
- `hub_lib/` updated to Atera Hub 1.4.44 (utils_common.R, utils_render_v3.R, hub_content.R, hub_charts.R; the rest unchanged). `www/css/hub_diagrams.css` regenerated from the Hub's 1.4.44 bns.css (scoped to `.hubd`).
- Content options in `modules/hub_studio.R`: Include animation (+ default speed) and Include LaTeX expressions, off by default. Claude prompts get the Hub's `hub_rules_text()` (explanation always, formulas when LaTeX is ticked, no URLs); replies go through the Hub's `hub_validate_repair()` (strategy and Six Sigma) and `hub_split_reply()`.
- `R/utils_hub_diagrams.R`: `HUBD_FORMULAS` (the formulas of the data-built diagrams; control limits as the Hub draws them, MR-bar / 1.128), `hubd_data_explain()`, `hubd_anim_spec()` (the Hub's anim_spec JSON on every row), `hubd_caption()` (the Hub's caption), `hubd_extras_row()` / `hubd_extras_find()` (cc_events HUB_DIAGRAM_EXTRAS), `hubd_hub_extras_put()` (the Hub's own extras store, only when the Hub's folder exists on this computer).
- `www/js/hub_anim.js`: the Hub's animation engine, limited to `.hubd-anim` (two marked lines). `www/js/hubd_loader.js`: loads it and MathJax 2.7.7 (cdnjs, as the Hub) only when a diagram asks for them.
- Animation applies to the Hub-drawn diagrams (strategy and Six Sigma); the app-drawn Sankey, mind map and graph stay still.

## Added in 1.15.0 (24 Dec 2026)
- `R/utils_news_context.R`: A2. News & Context. Two-week figures from daily bars (`nc_stats`: change, high/low, position in range, ATR %, volatility change, ADX, trend), Yahoo first then Capital.com (`nc_bars`), next-5-day releases from Forex Factory (`nc_events`), web research prompt/parse (`nc_prompt`, `nc_parse`), the app's fit line (`nc_fit`), the three tables (`nc_tables`), packing in the Hub's `|||COL|||` / `|||KV|||` format (`nc_pack`, `nc_unpack`), rows for `flex_comparison_tables` (`nc_flex_rows`, Domain in Topic: the Hub's flex table has no Domain column and is not altered), cc_events NEWS_CONTEXT (`nc_event_row`, `nc_from_events`).
- `modules/news_context.R`: the tab (build / reload, step-through card and chart, full grid with sticky first column, asset-class filter, column picker, sources) and `nc_flex_html`.
- `R/utils_hub_diagrams.R`: the Hub's six tables (`HUBD_SCHEMA`, word for word from the Hub's DDL), `hubd_prepare` (typed columns, Hub column order), `hubd_save` (CREATE TABLE IF NOT EXISTS once per computer, next id after MAX(id), WRITE_APPEND), domains / saved lists / read back, the catalogue of 17 diagrams and their tabs (`HUBD_CATALOG`), text writers in the Hub's bracket-tag format from the app's data (spider, decision matrix, decision tree, Pareto, control chart, Sankey, rules table), the Hub's own prompts for the Claude-written ones, `hubd_rows` (the Hub's parsers) and `hubd_render` (the Hub's renderers; Sankey, mind map and graph drawn here with plotly / HTML).
- `hub_lib/`: the Hub's parsing and drawing code copied unchanged from Atera Hub 1.4.37 (utils_common.R, utils_render_v2.R, utils_render_v3.R, utils_decision_tree.R, hub_content.R, hub_charts.R, utils_math_safe.R). Loaded into its own environment on the first Generate, never at start.
- `www/css/hub_diagrams.css`: the Hub's diagram styles (www/bns/bns.css) scoped to `.hubd`, plus the flex table, mind map and studio styles.
- `modules/hub_studio.R`: the diagram panel of each tab (dropdown, Category / Domain / Topic, Generate visual diagram, save status, Save to BigQuery when it was not connected, saved diagrams).
- Wiring: `modules/trading_desk.R` (tab A2, panels in B, C, E and Setup, Hub dataset field), `modules/hedge_fund.R` (panel), `app.R` (servers, `hubd_ctx`), `global.R` (sources).
- Tests: `tests/test_hub_diagrams.R` (112), `tests/test_news_context.R` (34); fixtures in `tests/fixtures/hub/` (the Hub's DDL and upload columns, replies in the Hub's format).

## Added in 1.14.0 (24 Dec 2026)

- Exit rules: `cc_path` (one walk for all rules), `cc_manage_rules` (none, be, trail, half_be, half_trail), `cc_exit_row` / `cc_exit_pick`, `cc_replay_trade` (own trades), `cc_split_parts` (two half deals) in `R/utils_cc_edge.R`. The long test returns `exits`. Edge Lab box 5 replays closed Capital.com trades. The ticket's send step loops over the parts; `cc_trades.group_id` links the halves; `cc_losses_in_row` counts a group once.
- IG trades: `R/utils_ig_import.R` (`ig_as_cc`, `ig_read_csv`, `ig_map`, `ig_match`, `ig_new_rows`, `ig_bind`). Statistics "Trades from" (Capital.com and IG / one), IG CSV import into trading_trades, records check with a Broker column.
- Step-by-Step charts: `weekly_cached` (shiny::bindCache, key = chart id + app version) with a disk cache set by `weekly_cache_setup()` in `~/LAT U3 Desk/.cache/chart_cache`; `pm_once` creates the pattern tables once per computer.
- Morning Sheet: `tr_week_lines`; `tr_morning_docx(..., week)`; `trading_records_server(week_fn = )` reads the WEEK_BIAS event of the sheet's week.
- Tests: `tests/test_exit_rules.R`, `tests/test_ig_import.R`, `tests/test_morning_week.R` (fixtures in `tests/fixtures/`).

## 1.21.0 (27 Dec 2026): the AI group and animated architecture diagrams
- Sidebar group **AI**: Machine Learning (`ai_ml`: the lab, formerly Trading Desk H, plus 8 diagrams), Reinforcement Learning (`ai_rl`: the lab, formerly H2, plus 7 diagrams), AI Agents (`ai_agents`: 3 architectures with detail views, shared platform, guardrails, evaluation, comparison and use-case tables). Module ids (`ml_lab`, `qr_mlv`, `rl_lab`) and servers are unchanged.
- `R/utils_ai_flow.R` (diagram helpers `ai_flow`, `AN`, `AE`, `AS`, `ai_flow_check`, `ai_flow_ui`, `ai_flow_parts_table`), `www/js/ai_flow.js` (layout + animation engine, Play/step/speed/tokens, SVG/PNG export) and `www/css/ai_flow.css` are adapted from AgentForge Academy (no new packages).
- `R/utils_ai_diagrams.R`: `AI_DIAGRAMS` (ml 8, rl 7, ag 9), `AI_ARCH_TABLE`, `AI_USE_CASES`. `modules/ai_group.R`: the three pages. `R/app_registry.R`: the AI rows (search opens the right page). Test: `tests/test_ai_group.R` (104 checks).
