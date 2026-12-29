# CoreX Energy Pilot App v2.1 (unified) – Atera Analytics

One R Shiny app that merges the **CoreX Pilot Dashboard** (energy baseline, shifts, savings, fuel cost, data pack) and the **CoreX Pilot Intelligence** app (context, roles, CoreX's four questions), updated to **Technical Proposal v17**, Michael's acceptance criteria and payment terms (vMS, 21 Dec 2026), Joseph's brief and the input data checklist.

It shows the full analytics and M&V scope of **Joseph Zubizarreta (Atera Analytics), analytics and M&V lead**, on a simulated plant: data sources and quality, unit baselines, quick savings, fuel cost per tonne, gas-curtailment inputs, twin calibration, measured savings and a performance scorecard.

Architecture follows the reference apps (Maternal Health Intelligence, CompComm): `app.R` → `global.R` → R6 `ModuleLoader` → `modules/_module_registry.yml` → `modules/<Group>/<module>/{ui.R, server.R, manifest.yml}`.

## Sidebar

| Group | Pages |
|---|---|
| Project Overview | Context, partners, 18-week timeline, energy Sankey · **Delivery plan & roles** (work split L/C/K, Joseph's tasks, timeframes and days, handoffs) |
| Data Sources | Ten simulated sources, PI tag list, data-quality log (gap, stuck value, out of range, unit step), source explorer, change register · **Data lineage** (sources → computations → deliverables, one tag end to end, data contract) |
| Data & Compute Architecture | **Reference architecture** · **Calculation pipelines** · **Data quality & drift** · **Recommendation lifecycle** · **Compute & refresh** (see below) |
| Energy Modelling | **Unit baselines** (6 regression models, ASHRAE G14 tests, drivers, control charts) · **Quick savings** (5 opportunities with 90% ranges) · **Fuel cost & curtailment** (US$/t Ni, fuel mix, headline measures, gas-curtailment scenarios) · **Twin calibration** (bias before/after on replayed shifts) |
| Phase 2 Results | **Measured savings** (adjusted baseline, advice on/off, uncertainty, weekly results, decision log) · **Performance metrics** (15-metric scorecard) |
| CoreX Questions | Q1 Acceptance criteria (with owners) · Q2 Incremental savings (attribution simulator) · Q3 Net operational effect (net-value ledger, detection limits) · Q4 After the pilot |
| Contract Objectives | 1% committed, 5% target · Deliverables & acceptance · Data exchanges (Draft 2) |
| Atera Internal | Commercial pages, Reply to Mila, Contract review – **disabled by default**, so the app can be shown to Michael, Vidina or CoreX |
| Resources | References (Harvard), App guide. The Claude API page is switched off: the CoreX app has no AI agent |

## Contract Objectives (Analytics Delivery Agreement, Draft 2, 23 Dec 2026)

- **1% committed, 5% target**: simulated savings path (cumulative Verified Net Savings vs 1% and 5%, milestone 4 on 7 May), route to 5% by change family and operator uptake, the Schedule 5 calculation (contract worked example vs simulated day), Part B milestones with simulated status, animated story.
- **Deliverables & acceptance**: J1–J14 timeline with gates and the Colombian holiday week, Schedule 4 criteria with who confirms them and simulated status, workload (delivery days vs meeting time per week), animated acceptance story.
- **Data exchanges**: map of the 20 Schedule 3 exchanges by sender and receiver, weekly load, register with receiver checks, Final Report countdown, exchange rules, animated story.
- **Contract review (internal, off by default)**: payments as drafted, money at risk as drafted vs as requested, and the 11 changes requested from Mila. Fee terms are confidential (clause 11.6).

Draft 2 is still under negotiation; every contract page carries that label.

## Data & Compute Architecture (v2.1)

Built with an architecture-diagram engine adapted from the AgentForge Academy app (`www/js/cx_flow.js`, `R/utils_flow.R`). A diagram is data: lanes (layers), boxes with a kind (store, gateway, process, model, guardrail, monitor, service, actor, data), links with a style (data, control, event, feedback) and steps with a "what" and a "why". The engine lays it out, routes links around boxes and keeps labels clear of boxes and of each other. Changes from AgentForge: **click to play only** (no autoplay, no ambient dots), CoreX colours, longer link labels. Every diagram exports to SVG or PNG, and the components table under it is generated from the diagram itself. All content is in `R/utils_arch.R`.

| Page | What it shows |
|---|---|
| Reference architecture | Site sources → data layer (i3X, Atelier, twin) → checks and stores → analytics and models → decisions and reporting, in 8 steps; data by layer; Schedule 3 exchanges by layer; who provides, runs, checks and signs off each component; design decisions and risks |
| Calculation pipelines | Unit baselines, quick savings, fuel cost per t Ni, twin calibration, Schedule 5 result and route to 5%, each through the same seven stages (question, data in, checks, model, test, output, monitor), with formulas, KPIs from the simulated data and a side-by-side table |
| Data quality & drift | The check chain (X12, X13, J8) and its rules; results on the simulated tag sample with owners; a drift simulator: sensor drift, feed change or real saving from day 45, detected by PSI on inputs and CUSUM on baseline residuals |
| Recommendation lifecycle | Proposed → checked → shown → decided → recorded → measured; the simulated Decision Log as a Sankey, uptake by type and week; change control and audit trail |
| Compute & refresh | The weekly compute calendar (daily feed, Tue X17, Wed X18, Thu X19, Fri X20); a calculator showing that faster sampling multiplies the data but barely shortens the time to prove a saving; refresh options |
| Data lineage (Data Sources) | Sources → computations → deliverables (Sankey and matrix), one tag followed end to end, and the data contract per source |

Components on the Digital2win side follow the Digital2win proposal and are to be confirmed by Digital2win. Draft 2 is still under negotiation.

## Checks before sharing: `Rscript tests/validate.R`

Fails (exit 1) if any architecture diagram or story is invalid, an enabled module is missing a file or function, a reference key is unknown, **an internal page is switched on or a shared page contains commercial terms**, an analysis page has no simulated-data or Draft 2 label, or an R source file contains non-ASCII characters.

Share the app with Michael, Vidina or CoreX as the **share** build (`CoreXEnergyPilotApp_share.zip`), which leaves out the `Atera Internal` folder altogether. The full build keeps it, switched off.

## Animated stories (optional, click to play)

Nine animated architecture stories follow the Atera story-diagram guide (truth → story → motion):
pilot architecture, RKEF energy line, data-quality pipeline, savings attribution (Q2), Phase 2 weekly loop,
delivery handoffs, gas curtailment, twin calibration, after the pilot (Q4). Each sits on its page (film icon tab)
and all are in **Project Overview → Animated stories**.

- Diagrams are static until clicked; click again to pause; click a scene to jump.
- Speed slider: 0.25×, 0.5×, 1×, 2× (one clock drives play, pause, speed and recording).
- Moves: build, flow, spotlight, overload, scale, drill, swap, result. Packets only travel along real links at one speed; colour = link type.
- `R/utils_story.R` parses the `@component / @connection / @scene` text, validates it (`td_story_plan`) and lays it out; notes on any change are shown under the player.
- `R/utils_story_designs.R` holds the storyboards; figures in captions come from sources or the app's own (simulated) calculations.
- **Frame** switches the on-screen preview: App view, Wide 16:9 (left-to-right layout) or LinkedIn 4:5 (re-laid out top to bottom, max three boxes per row), with title band, caption band, legend and footer.
- **Record video** exports exactly the framed preview (1920×1080 or 1080×1350), shows progress while it records, and downloads the file when done. Chrome writes MP4; convert to H.264 if LinkedIn refuses it.
- Box width is sized to the longest name and technology line; long technology lines wrap to two lines; chips, tags and drill parts size themselves to their text.
- `www/js/td_story.js` is the self-contained player (no CDN).

## Simulated data (R/utils_sim.R)

| Object | What it is |
|---|---|
| `UNIT_HIST` | PI history by shift × unit (Dryer 1–2, Kiln 1–2, Furnace 1–2), Jan 2025 – Dec 2026: 13,140 rows; LPG from Oct 2026, gas curtailment and stop in Dec 2026, equipment stops, retrofit works on Kiln 2 / Furnace 2 |
| `PI_TAGS`, `TAG_SAMPLE` | 18 priority tags with units and ranges; 14 days hourly with injected data problems |
| `LAB`, `ELEC`, `APC_LOG`, `CHANGE_REGISTER`, `FUEL_DELIV`, `MET_BALANCE`, `MAINT` | LIMS, Schneider electricity by area, APC advisor log, change register, fuel deliveries and prices, monthly metallurgical balance, maintenance and consumables |
| `P2` | Phase 2 post-retrofit data (5 Apr – 28 May 2027) with advice-on/off days and the Atelier decision log |

Replace each object with a reader for the real export returning the same columns; every page recomputes.

## Key simulated results

- All six unit baselines pass CV(RMSE) ≤ 15% and NMBE ±5% on held-out days.
- Quick savings: about US$1.9m/yr from four changes that need no simulation (kiln burner/O₂ retune after LPG, crew practice gaps).
- Twin: two units outside tolerance before calibration, six of six after.
- Phase 2: dryer and kiln fuel down about 2.0% on advice-on days (95% CI 1.4–2.7%), savings uncertainty about 24% (G14 limit 50%); furnace power effects too small to count in six weeks.
- Over an 8-week pilot, Ni recovery changes below about 0.6 pp cannot be detected from daily assays.

## Run

```r
setwd("corex_energy_pilot_app")
shiny::runApp()
```

Packages: shiny, shinydashboard, R6, yaml, purrr, shinyjs, httr, curl, jsonlite, DT, plotly, dplyr, stringr, tidyr.
