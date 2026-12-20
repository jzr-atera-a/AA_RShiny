"""
tests/e2e_suite.py -- drives the running suite in headless Chrome against
tests/mock_services.py. Usage: python3 tests/e2e_suite.py <shiny_url> <shot_dir>
Prints PASS/FAIL per step; screenshots each tab.
"""
import json, sys, time, urllib.request
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1], sys.argv[2]
results = []

def step(name, ok, detail=""):
    results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name + (" - " + detail if detail else ""), flush=True)

def go(page, tab):
    page.evaluate(f"""() => {{ const a = document.querySelector('a[data-value="{tab}"]'); a.click(); }}""")
    page.wait_for_timeout(1200)

def shot(page, name):
    page.screenshot(path=f"{SHOTS}/{name}.png", full_page=True)

def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=60000)
    page.wait_for_timeout(ms)

with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    page = b.new_page(viewport={"width": 1440, "height": 1000})
    errors = []
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    bad = []
    page.on("response", lambda r: bad.append(r.url) if r.status == 404 and "strftime-0.9.2" not in r.url else None)
    page.goto(URL); page.wait_for_selector(".suite-hero"); page.wait_for_selector(".suite-kpi"); idle(page, 1500)
    shot(page, "01_overview")
    step("overview renders KPI cards", page.locator(".suite-kpi").count() == 4)
    step("five group cards", page.locator(".suite-group-card").count() == 5)

    # ---- EV routing --------------------------------------------------------
    go(page, "route_optimizer")
    page.click("#route_optimizer-calculateRoute"); idle(page, 1500)
    txt = page.inner_text("#route_optimizer-summary")
    step("EV plan computed (OSRM + Overpass + Nominatim mocks)", "km" in txt and "charging stops" in txt.lower(), txt.replace("\n", " | ")[:160])
    page.wait_for_selector("#route_optimizer-soc_plot .main-svg", timeout=20000)
    step("SoC chart rendered", page.locator("#route_optimizer-soc_plot .main-svg").count() > 0)
    shot(page, "02_ev_planner")
    page.click("#route_optimizer-publish"); idle(page)
    go(page, "route_map"); idle(page); shot(page, "03_ev_map")
    step("EV map server code ran", "map code executed OK" in page.inner_text("#route_map-routeMap"))
    go(page, "ev_publisher"); idle(page)
    step("EV route listed as published", "judge" in page.inner_text("#ev_publisher-published").lower())
    page.click("#ev_publisher-quest"); idle(page, 800)
    q = json.load(urllib.request.urlopen(URL.replace("3939", "5055").replace("127.0.0.1:5055", "127.0.0.1:5055") .split("/")[0] + "//127.0.0.1:5055/scenario"))
    step("EV route sent to Quest server", q.get("kind") == "ev" and len(q.get("points", [])) > 10, f"{len(q.get('points', []))} points, {len(q.get('markers', []))} markers")
    shot(page, "04_ev_publish")

    # ---- Charging data -----------------------------------------------------
    go(page, "charging_data")
    page.click("#charging_data-load"); idle(page, 1000)
    step("charging points loaded from OSM corridor", "charging points" in page.inner_text("#charging_data-summary").lower())
    shot(page, "05_charging")

    # ---- Isaac Sim with weather variations --------------------------------
    go(page, "omniverse_connection")
    page.click("#omniverse_connection-testConnection"); idle(page, 800)
    page.evaluate("""() => $('#omniverse_connection-numScenarios').data('ionRangeSlider').update({from: 2})""")
    page.wait_for_timeout(500)
    page.click("#omniverse_connection-generateScenarios")
    page.wait_for_timeout(9000); idle(page, 500)
    shot(page, "06_isaac")
    go(page, "sim_publisher"); idle(page)
    rows = page.locator("#sim_publisher-session tbody tr").count()
    step("two weather variations queued and returned", rows == 2, f"{rows} rows")

    go(page, "scenario_manager"); idle(page)
    page.locator("#scenario_manager-scenarioTable tbody tr, [id^='scenario_manager'] table tbody tr").first.click()
    idle(page, 800); shot(page, "07_scenarios")
    page.click("#scenario_manager-sendToQuest"); idle(page, 800)
    q = json.load(urllib.request.urlopen("http://127.0.0.1:5055/scenario"))
    step("scenario sent to Quest server", q.get("kind") == "sim" and q.get("value_name") == "AV readiness")
    go(page, "route_preview"); idle(page); shot(page, "08_route_preview")
    go(page, "advanced_viz"); idle(page, 2500); shot(page, "09_analytics")
    step("analytics charts render", page.locator("#tab-advanced_viz .main-svg, #shiny-tab-advanced_viz .main-svg").count() > 0)
    go(page, "metrics_statistics"); idle(page, 1500); shot(page, "10_metrics")
    mt = page.inner_text("#shiny-tab-metrics_statistics")
    step("metrics shows mass without %,d crash", "Curb Weight" in mt and "kg" in mt)

    go(page, "sim_publisher"); idle(page)
    page.click("#sim_publisher-publish_all"); idle(page, 800)
    step("sim scenarios published", page.locator("#sim_publisher-published tbody tr").count() >= 2)
    shot(page, "11_sim_publish")

    # ---- Settings ----------------------------------------------------------
    go(page, "suite_settings"); idle(page)
    page.click("#suite_settings-check"); idle(page, 1500)
    st = page.inner_text("#suite_settings-checks")
    step("connection checks run", st.count("Reachable") >= 3, st.replace("\n", " ")[:120])
    shot(page, "12_settings")

    # ---- CAV group still loads ---------------------------------------------
    for t in ["cav_route_sampler", "risk_map", "scenario_exporter", "road_network"]:
        go(page, t); idle(page)
    shot(page, "13_road_network")
    go(page, "home"); idle(page, 1000); shot(page, "14_overview_after")
    # Ubuntu's r-cran-shiny strips strftime-min.js (Debian drops minified
    # files), which logs one 404 console error per page load; not the app's.
    js_err = [e for e in errors if "favicon" not in e and "404" not in e]
    step("no browser console errors", not js_err, "; ".join(js_err[:3]))
    step("no missing app resources", not bad, "; ".join(bad[:3]))
    b.close()

print(f"\n{sum(ok for _, ok in results)}/{len(results)} steps passed")
