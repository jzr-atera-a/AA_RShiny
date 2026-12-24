"""tests/e2e_simhw.py -- 1.9.0: simulated hardware data and the purple legend on every tab that shows it.
Usage: python tests/e2e_simhw.py <console_url> <shot_dir> [chrome_path]"""
import sys
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1:3]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
results = []
LEGEND = "REPLACE WITH HARDWARE DATA"


def step(name, ok, detail=""):
    results.append(ok); print(("PASS " if ok else "FAIL ") + name + (" - " + str(detail)[:200] if detail else ""), flush=True)


def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=180000); page.wait_for_timeout(ms)


def close_modal(page):
    if page.locator("#shiny-modal:visible").count():
        page.locator("#shiny-modal button[data-dismiss='modal'], #shiny-modal .modal-footer button").first.click(); page.wait_for_timeout(800)


def go(page, mod, ms=2000):
    close_modal(page)
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{mod}', {{priority: 'event'}})"); idle(page, ms)


def pane(page, mod):
    return page.locator(f".tab-pane.active").first.inner_text()


errors = []
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME, args=["--no-sandbox"]) if CHROME else p.chromium.launch()
    page = b.new_page(viewport={"width": 1440, "height": 1000})
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    bad = []
    page.on("response", lambda r: bad.append(r.url) if r.status >= 400 and "strftime-0.9.2" not in r.url and "favicon" not in r.url else None)
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal:visible", timeout=15000)       # What's new, on the first visit after an update
    except Exception:
        pass
    close_modal(page)

    # every tab that shows simulated data shows the legend
    for mod in ["sapient_check", "fusion_hub", "detector", "precompliance", "install", "test_days", "results", "ai_synthetic",
                "jetson_cameras", "jetson_health", "ai_setup", "acoustic_sensor", "sensor_nodes", "metrics", "motion_lab", "drone_control"]:
        go(page, mod)
        if mod == "jetson_cameras":
            page.locator(".tab-pane.active summary, .tab-pane.active .box-header:has-text('Thermal')").first.click() if page.locator(".tab-pane.active .box-header:has-text('Thermal')").count() else None
        n = page.locator(".ag-hw:visible").count()
        step(f"{mod}: hardware legend shown", n > 0, f"{n} legend(s)")

    go(page, "sapient_check")
    page.click("#sapient_check-hsim"); page.wait_for_selector("#sapient_check-hout:has-text('All tests pass'), #sapient_check-hout:has-text('fail')", timeout=120000); idle(page)
    t = page.inner_text("#sapient_check-hout")
    step("harness emulation: simulated node passes, tasking included", "All tests pass" in t and "look at" in t and "rejected" in t, t[:120].replace("\n", " "))
    page.screenshot(path=f"{SHOTS}/simhw_harness.png", full_page=False)

    go(page, "fusion_hub", 3500)
    step("fusion hub lists the simulated commercial radar", "RADAR-A1" in page.inner_text("#fusion_hub-nodes"))
    page.evaluate("() => { const e = document.getElementById('fusion_hub-ttask'); if (e.selectize) e.selectize.setValue('mode:Turbo'); }")
    page.evaluate("() => { const e = document.getElementById('fusion_hub-ttask'); if (e.selectize) e.selectize.setValue('detection_threshold:high'); }")
    page.click("#fusion_hub-tsend"); page.wait_for_selector("#fusion_hub-tout:has-text('TaskAck')", timeout=30000)
    step("fusion hub: task answered (simulated TaskAck)", "accepted" in page.inner_text("#fusion_hub-tout"), page.inner_text("#fusion_hub-tout")[:100].replace("\n", " "))

    go(page, "precompliance")
    page.click("#precompliance-psim"); page.wait_for_selector("#precompliance-prec td:has-text('SIMULATED')", timeout=30000)
    step("pre-compliance: simulated EMC / IP66 / safety sheets", all(k in page.inner_text("#precompliance-prec") for k in ("EMC", "IP66")))

    go(page, "install")
    page.click("#install-isim"); page.wait_for_selector("#install-isteps td", timeout=30000); idle(page)
    step("install: simulated rehearsal with steps and total", "Test flight and first alert" in page.inner_text("#install-isteps") and "elapsed" in page.inner_text("#install-timer").lower())

    go(page, "test_days")
    page.click("#test_days-tsim"); page.wait_for_selector("#test_days-table td:has-text('SIMULATED')", timeout=30000)
    step("test days: simulated entries added", True)
    page.click("#test_days-tclear"); idle(page, 1500)
    step("test days: simulated entries deleted", "SIMULATED" not in (page.inner_text("#test_days-table") if page.locator("#test_days-table").count() else ""))

    go(page, "results")
    page.click("#results-rsim"); idle(page, 1500)
    step("results: simulated independent results fill the form", page.locator("#results-r_pd_overall").input_value() not in ("", "NA"), page.locator("#results-r_pd_overall").input_value())

    go(page, "motion_lab")
    page.click("#motion_lab-train"); page.wait_for_selector("#motion_lab-kpis:has-text('Accuracy')", timeout=300000); idle(page)
    step("motion classifier trains on simulated tracks", "SIMULATED" in page.inner_text("#motion_lab-kpis"), page.inner_text("#motion_lab-kpis")[:120].replace("\n", " "))
    page.screenshot(path=f"{SHOTS}/simhw_motion.png", full_page=False)

    go(page, "detector")
    page.click("#detector-fmake"); idle(page, 1500); page.wait_for_timeout(1000)
    page.click("#detector-fcheck"); page.wait_for_selector("#detector-fsum:has-text('Night')", timeout=240000); idle(page)
    step("recorded footage check: day and night rates (simulated detector)", "simulated" in page.inner_text("#detector-fsum"))
    go(page, "gate")
    step("gate shows the harness and footage evidence, with the legend", "SAPIENT harness" in page.inner_text("#gate-evidence") and page.locator(".ag-hw:visible").count() > 0)

    go(page, "revision_register")
    t = page.inner_text("#revision_register-hw")
    step("Needs revision lists the simulated data", "Replace with" in t and "Commercial radar" in t, f"{page.locator('#revision_register-hw tbody tr').count()} rows")
    page.screenshot(path=f"{SHOTS}/simhw_register.png", full_page=True)
    real = [e for e in errors if not e.startswith("Failed to load resource")] + bad   # strftime-0.9.2: known missing file in this Shiny release
    step("no browser console errors or failed requests", not real, "; ".join(real[:3]))
    b.close()
print(f"\n{sum(results)}/{len(results)} passed")
sys.exit(0 if all(results) else 1)
