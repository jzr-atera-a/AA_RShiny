"""tests/e2e_fixes191.py -- 1.9.1 in a real browser: the reported crash buttons, Acknowledge, simulated alerts off,
no flicker on Test site, Settings, Quest last, and the console staying responsive while Python runs.
Usage: python tests/e2e_fixes191.py <console_url> <shot_dir> [chrome_path]"""
import sys, time
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1:3]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
results = []


def step(name, ok, detail=""):
    results.append(bool(ok)); print(("PASS " if ok else "FAIL ") + name + (" - " + str(detail)[:220] if detail else ""), flush=True)


def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=180000); page.wait_for_timeout(ms)


def close_modal(page):
    if page.locator("#shiny-modal:visible").count():
        page.locator("#shiny-modal button[data-dismiss='modal'], #shiny-modal .modal-footer button").first.click(); page.wait_for_timeout(800)


def go(page, mod, ms=2000):
    close_modal(page)
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{mod}', {{priority: 'event'}})"); idle(page, ms)


def alive(page):
    return page.evaluate("() => !!(window.Shiny && Shiny.shinyapp && Shiny.shinyapp.isConnected())")


with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME, args=["--no-sandbox"]) if CHROME else p.chromium.launch()
    page = b.new_page(viewport={"width": 1920, "height": 1000})
    errors = []
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" and "Failed to load resource" not in m.text else None)
    page.add_init_script("""window.__v = {}; document.addEventListener('DOMContentLoaded', () => {
        jQuery(document).on('shiny:value', (e) => { window.__v[e.name] = (window.__v[e.name] || 0) + 1 }); });""")
    t0 = time.time()
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=120000)
    page.wait_for_function("() => window.Shiny && Shiny.shinyapp && Shiny.shinyapp.isConnected()", timeout=120000); idle(page, 500)
    step("first page ready", True, "%.1f s" % (time.time() - t0))
    try:
        page.wait_for_selector("#shiny-modal:visible", timeout=15000)
    except Exception:
        pass
    close_modal(page)

    # sidebar: Meta Quest last
    labels = page.eval_on_selector_all("#sidebar_menu > li > a, .sidebar-menu > li > a", "els => els.map(e => e.innerText.trim()).filter(t => t)")
    step("Meta Quest · 3D is the last sidebar group", bool(labels) and "Quest" in labels[-1], labels[-3:])

    # the reported crash: Acoustic lab > Simulate a pass; Flights > Simulate (the drone's path)
    go(page, "acoustic_lab")
    page.click("#acoustic_lab-example"); page.wait_for_timeout(1500)
    step("Acoustic lab: 'Simulate a pass' runs in the background (console still answers)", alive(page) and page.locator(".shiny-notification:has-text('Simulating')").count() > 0)
    go(page, "live_status", 1500)
    step("other tabs draw while Python works", alive(page) and page.locator("#live_status-kpis .kpi-card, #live_status-kpis div").count() > 0)
    go(page, "acoustic_lab", 500)
    page.wait_for_selector("#acoustic_lab-spec img, .shiny-notification-error", timeout=240000); idle(page)
    ok_spec = page.locator("#acoustic_lab-spec img").count() > 0
    step("Acoustic lab: the pass is drawn (or a readable error), the session stays open", alive(page),
         "spectrogram drawn" if ok_spec else page.locator(".shiny-notification-error").first.inner_text()[:200])
    go(page, "flight_sim")
    page.click("#flight_sim-sim")
    page.wait_for_selector(".shiny-notification:has-text('added as truth'), .shiny-notification-error", timeout=180000); idle(page)
    step("Flights: simulate the drone's path, session stays open", alive(page) and page.locator(".shiny-notification:has-text('added as truth')").count() > 0,
         page.locator(".shiny-notification").last.inner_text()[:150])

    # Test site: Proposed layout table redraws once, not every tick
    for mod in ("digital_twin", "test_site", "live_picture", "siting_planner"):
        go(page, mod, 2500)
        step(f"{mod}: map draws without an error", page.locator(".tab-pane.active .shiny-output-error:visible").count() == 0
             and page.locator(".tab-pane.active .leaflet, .tab-pane.active .html-widget").count() > 0)
    go(page, "test_site", 3000)
    page.evaluate("() => { window.__v = {} }"); page.wait_for_timeout(12000)
    n = page.evaluate("() => window.__v['test_site-layout'] || 0")
    rows = page.locator("#test_site-layout tbody tr").count()
    step("Test site > Proposed layout: no redraw in 12 s without interaction, rows stay", n == 0 and rows >= 5, f"{n} redraws, {rows} rows")
    v = page.evaluate("() => window.__v")
    v.pop("ag_header_status", None)          # shows the demo feed level, which really changes
    step("Test site: nothing redraws every second", max(list(v.values()) or [0]) <= 3, sorted(v.items(), key=lambda x: -x[1])[:5])
    sel = page.evaluate("() => { const e = document.getElementById('test_site-site'); return e.selectize ? e.selectize.getValue() : e.value }")
    step("Test site: the selector shows the site the hub loaded", sel == "hurn_test_range", sel)

    # 1.9.2: simulated alerts are off at start; no banner, then switch them on in Settings
    page.wait_for_timeout(5000)
    step("simulated alerts are off when the console starts", page.locator(".ag-alert-banner").count() == 0)
    first = page.evaluate("() => { const f = document.querySelector('.sidebar-menu > li'); const h = document.querySelector('.main-header'); return [f.innerText.trim(), f.getBoundingClientRect().top, h.getBoundingClientRect().bottom] }")
    step("the first sidebar item (Home) is below the header, not hidden", first[0] == "Home" and first[1] >= first[2] - 1, first)
    go(page, "console_settings", 1500)
    page.check("#console_settings-demo_alerts"); page.wait_for_timeout(1500)
    # alerts: wait for one, Acknowledge twice
    go(page, "live_picture", 500)
    page.wait_for_selector(".ag-alert-banner", timeout=240000); idle(page)
    page.screenshot(path=f"{SHOTS}/f191_banner.png")
    def unacked():
        t = page.inner_text(".ag-alert-banner") if page.locator(".ag-alert-banner").count() else ""
        import re
        m = re.search(r"(\d+) unacknowledged", t); return (int(m.group(1)) if m else 0), t
    n1, t1 = unacked()
    first_id = t1.split("·")[0].strip().split()[-1] if t1 else ""
    page.click(".ag-alert-banner .ag-ack-btn >> nth=0"); page.wait_for_timeout(2500)
    n2, t2 = unacked()
    step("banner Acknowledge removes the alert shown", (n2 < n1) or (first_id and first_id not in t2.split("·")[0]), f"{n1} -> {n2}")
    # second click (the old bug: only the first click worked)
    page.wait_for_selector(".ag-alert-banner", timeout=240000); n3, _ = unacked()
    page.click(".ag-alert-banner .ag-ack-btn >> nth=0"); page.wait_for_timeout(2500); n4, _ = unacked()
    step("banner Acknowledge works on the second click too", n4 < n3 or n3 == 0, f"{n3} -> {n4}")

    # Settings: simulated alerts off -> banner goes, no new ones
    go(page, "console_settings", 1500)
    step("Settings tab opens with the alerts switch", page.locator("#console_settings-demo_alerts").count() == 1)
    page.uncheck("#console_settings-demo_alerts"); page.wait_for_timeout(2500)
    step("simulated alerts off: the banner goes", page.locator(".ag-alert-banner").count() == 0, page.inner_text("#console_settings-saved"))
    page.wait_for_timeout(45000)
    step("simulated alerts off: no new alert in 45 s", page.locator(".ag-alert-banner").count() == 0)
    page.evaluate("() => { const e = document.getElementById('console_settings-map_default'); if (e.selectize) e.selectize.setValue('Street map'); else { e.value = 'Street map'; jQuery(e).trigger('change'); } }")
    page.click("#console_settings-save"); page.wait_for_timeout(1500)
    step("Settings saved", "Saved" in page.inner_text("#console_settings-saved"))
    page.screenshot(path=f"{SHOTS}/f191_settings.png", full_page=True)
    # Python section: Find Python
    page.click("#console_settings-py_find"); page.wait_for_selector("#console_settings-py_out .label, #console_settings-py_out span", timeout=60000)
    step("Settings > Find Python finds a python", "Found:" in page.inner_text("#console_settings-py_out"), page.inner_text("#console_settings-py_out")[:120])

    # Alerts tab: selection survives
    go(page, "alerts", 2500)
    if page.locator("#alerts-table tbody tr").count():
        page.locator("#alerts-table tbody tr").first.click(); page.wait_for_timeout(4000)
        step("Alerts table keeps the selected row", page.locator("#alerts-table tbody tr.selected").count() == 1)
    step("no page errors", not errors, "; ".join(errors[:3]))
    b.close()
print(f"\n{sum(results)}/{len(results)} passed")
sys.exit(0 if all(results) else 1)
