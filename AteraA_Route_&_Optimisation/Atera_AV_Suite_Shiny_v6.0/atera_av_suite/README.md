# Atera AV Suite (Shiny) — v6.0.0

One Shiny app combining the CAV Route Optimizer (v5.2) and the Atera Integrated AV Suite (v4), publishing to the
Atera mobile app (v3.0.0) and the Meta Quest 3 scenario viewer.

## Groups

| Group | Tabs | Source |
|---|---|---|
| Data & Network | Charging Points, Road Network | Charging Points is new (replaces the mock BigQuery tab); Road Network from Atera v4 |
| EV Routing | EV Route Planner, EV Route Map, Publish EV Route | New planner engine (`R/utils_ev_routing.R`) |
| CAV Risk | Route Sampler, Feature Detector, Street View, YOLO Detector, Risk Map, Mobile Export | v5.2 (Python-backed) |
| AV Simulation | Isaac Sim, Scenarios, Route Preview, Analytics, Metrics, Publish & Quest | Atera v4, fixed; Analytics rewritten |
| System | Settings | New |

The sidebar is generated from `modules/_module_registry.yml` (`groups:` + `modules:` with `group` and `priority`).
The loader also reads the Atera v3/v4 list format.

## Run

```r
shiny::runApp(".")          # the suite
```
```bash
Rscript api/run_api.R       # scenario API for the mobile app (port 8000)
```
Isaac Sim: `isaac_sim/START_SERVER.bat` then `isaac_sim/START_FLASK.bat` on the GPU workstation.

Addresses live in `config/suite_config.yml`, overridable with `ATERA_ISAAC_URL`, `ATERA_QUEST_URL`, `ATERA_OSRM_URL`,
`ATERA_NOMINATIM_URL`, `ATERA_OVERPASS_URL`, `ATERA_BQ_*`, and changeable per session on the Settings tab.
`CAV_SCENARIO_STORE` and `CAV_API_KEY` work as before.

Required packages: shiny, shinydashboard, R6, yaml, dplyr, jsonlite, DT, leaflet, htmltools, httr, plotly, plumber.
Optional (each only disables the features that need it): sf, dodgr, osmdata (Road Network tab), bigrquery (BigQuery
charging data), reticulate (Python CAV tools). EV routing needs none of them: it uses OSRM.

## Scenario API

| Endpoint | Returns |
|---|---|
| `GET /health` | status, store path, counts |
| `GET /scenarios`, `/scenarios/{route_id}` | CAV risk bundles (unchanged) |
| `GET /sim-scenarios`, `/sim-scenarios/{id}` | Isaac Sim scenarios (`atera.sim_scenario.v1`) |
| `GET /ev-routes`, `/ev-routes/{id}` | EV routes (`atera.ev_route.v1`) |

## Quest 3

"Send to Quest 3" (Scenarios, Publish & Quest, Publish EV Route) POSTs an `atera.quest_scenario.v1` payload to
`<quest_server_url>/set_scenario`. That server runs inside the Atera mobile app (Robot & Quest → Server); the headset
opens `https://<phone>:8443/ar`.

## Problems found in the source apps and fixed

| Where | Problem | Fix |
|---|---|---|
| Atera v4 Analytics | Charts drew invented data whenever a scenario existed: sine-wave "trajectory" on fixed London coordinates, `sin()+rnorm()` physics, Gaussian LiDAR "heatmap", `runif()` incidents, sine energy/friction | Rewritten; every chart reads the scenario |
| Atera v4 Route Optimizer | Called 5 `api_manager` functions never defined; `bq_authenticated` never set; `st_transform()` on a data frame; no battery model | Replaced by the battery-aware planner |
| Atera v4 BigQuery tab | Loaded 3 hard-coded mock chargers | Charging Points: OSM (Overpass), CSV, real BigQuery |
| Atera v4 Isaac Sim tab | Live job log errored on every job (`ns()` undefined); results overwrote earlier runs | Fixed; results accumulate |
| Atera v3→v4 | "Weather variations" slider sent `limit`, which the Flask API ignores | Each variation is queued as its own Isaac job |
| Atera v4 Scenarios | `updateActionButton(disabled=)` threw on Shiny < 1.8.1 and the button started disabled; Quest URL hard-coded | Fixed; URL from settings |
| Atera v4 Metrics | `sprintf("%,d")` (invalid in R) in 15 places; read a nested vehicle schema the server doesn't send | `fmt_int()` + `adapt_vehicle_config()` |
| Atera v4 "View on map" | Navigated to a tab name that didn't exist | Navigation by module id |

Data honesty: Isaac Sim camera/LiDAR/IMU values are modelled by the server (weather and time-of-day tables plus random
noise) and road type is assigned by position along the route. The suite and the mobile app say so wherever they appear.

## Tests

```bash
Rscript tests/testthat.R                                  # 5 files, all pass
python3 tests/mock_services.py 5055 <polyline.json>       # stand-ins for Isaac, OSRM, Nominatim, Overpass, Quest
python3 tests/e2e_suite.py http://127.0.0.1:3939 shots/   # 16 browser steps through every group
```
`tools/make_demo_sim_scenarios.py` builds DEMO scenarios in the Isaac result format without Isaac Sim
(a first-order speed model stands in for PhysX; everything is tagged DEMO).

Not run here: real Isaac Sim, real OSRM/Overpass/Nominatim (blocked network; exercised through the mocks), Leaflet
rendering (package unavailable; map code ran against a stub), dodgr/osmdata road network download.
