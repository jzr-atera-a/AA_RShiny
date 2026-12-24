# CoreX Energy Pilot App v2.0 (unified) – Atera Analytics

One R Shiny app that merges the **CoreX Pilot Dashboard** (energy baseline, shifts, savings, fuel cost, data pack) and the **CoreX Pilot Intelligence** app (context, roles, CoreX's four questions), updated to **Technical Proposal v17**, Michael's acceptance criteria and payment terms (vMS, 21 Dec 2026), Joseph's brief and the input data checklist.

It shows the full analytics and M&V scope of **Joseph Zubizarreta (Atera Analytics), analytics and M&V lead**, on a simulated plant: data sources and quality, unit baselines, quick savings, fuel cost per tonne, gas-curtailment inputs, twin calibration, measured savings and a performance scorecard.

Architecture follows the reference apps (Maternal Health Intelligence, CompComm): `app.R` → `global.R` → R6 `ModuleLoader` → `modules/_module_registry.yml` → `modules/<Group>/<module>/{ui.R, server.R, manifest.yml}`.

## Sidebar

| Group | Pages |
|---|---|
| Project Overview | Context, partners, 18-week timeline, energy Sankey · **Delivery plan & roles** (work split L/C/K, Joseph's tasks, timeframes and days, handoffs) |
| Data Sources | Ten simulated sources, PI tag list, data-quality log (gap, stuck value, out of range, unit step), source explorer, change register |
| Energy Modelling | **Unit baselines** (6 regression models, ASHRAE G14 tests, drivers, control charts) · **Quick savings** (5 opportunities with 90% ranges) · **Fuel cost & curtailment** (US$/t Ni, fuel mix, headline measures, gas-curtailment scenarios) · **Twin calibration** (bias before/after on replayed shifts) |
| Phase 2 Results | **Measured savings** (adjusted baseline, advice on/off, uncertainty, weekly results, decision log) · **Performance metrics** (15-metric scorecard) |
| CoreX Questions | Q1 Acceptance criteria (with owners) · Q2 Incremental savings (attribution simulator) · Q3 Net operational effect (net-value ledger, detection limits) · Q4 After the pilot |
| Atera Internal | Fees, Reply to Mila – **disabled by default**, so the app can be shown to Michael, Vidina or CoreX |
| Resources | References (Harvard), App guide · API Configuration (optional Claude key) |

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
