"""tests/e2e_two_drones.py -- 1.8.0: two simulated drones from the Drone control tab.
Usage: python tests/e2e_two_drones.py <console_url> <shot_dir> [chrome_path]"""
import sys, time
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1:3]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
ns = "drone_control"
results = []


def step(name, ok, detail=""):
    results.append(ok); print(("PASS " if ok else "FAIL ") + name + (" - " + str(detail)[:200] if detail else ""), flush=True)


def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=60000); page.wait_for_timeout(ms)


with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME, args=["--no-sandbox"]) if CHROME else p.chromium.launch()
    page = b.new_page(viewport={"width": 1440, "height": 1000})
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal:visible", timeout=15000)       # What's new, on the first visit after an update
    except Exception:
        pass
    if page.locator("#shiny-modal:visible").count():
        page.locator("#shiny-modal button[data-dismiss='modal'], #shiny-modal .modal-footer button").first.click(); page.wait_for_timeout(800)
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{ns}', {{priority: 'event'}})"); idle(page, 2500)
    page.click(f"#{ns}-connect"); page.wait_for_selector(f"#{ns}-kpis:has-text('connected')", timeout=60000); idle(page)
    step("d1 connected (simulator)", True)
    page.click(f"#{ns}-add_drone"); idle(page, 1500)
    sel = page.locator(f"#{ns}-drone").input_value() if page.locator(f"select#{ns}-drone").count() else page.evaluate(f"() => Shiny.shinyapp.$inputValues['{ns}-drone']")
    step("second drone added and selected", sel == "d2", sel)
    page.wait_for_timeout(1500)
    lx = page.locator(f"#{ns}-lx").input_value()
    step("the form shows d2's own launch point (15 m east of d1)", lx == "15", lx)
    page.click(f"#{ns}-connect"); page.wait_for_timeout(4000); idle(page)
    step("d2 connected", "d2" in page.inner_text(f"#{ns}-kpis") and "connected" in page.inner_text(f"#{ns}-kpis"), page.inner_text(f"#{ns}-kpis")[:80].replace("\n", " "))
    page.fill(f"#{ns}-radius", "330"); page.click(f"#{ns}-apply"); idle(page)
    page.evaluate(f"() => {{ const e = document.getElementById('{ns}-drone'); if (e.selectize) e.selectize.setValue('d1'); else {{ e.value = 'd1'; e.dispatchEvent(new Event('change')); }} }}")
    page.wait_for_timeout(1500); page.fill(f"#{ns}-radius", "330"); page.click(f"#{ns}-apply"); idle(page)
    page.fill(f"#{ns}-pair_r", "20")
    page.click(f"#{ns}-pair_plan"); page.wait_for_selector(f"#{ns}-pair_out:has-text('Pair plan')", timeout=60000); idle(page)
    out = page.inner_text(f"#{ns}-pair_out")
    step("pair plan checked for separation", "Pair plan OK" in out and "Closest approach" in out, out.replace("\n", " | ")[:200])
    page.click(f"#{ns}-takeoff_all"); page.wait_for_timeout(9000); idle(page)
    page.click(f"#{ns}-start_all"); page.wait_for_timeout(8000); idle(page)
    out = page.inner_text(f"#{ns}-pair_out")
    step("both flying, live separation shown", "apart" in out and "in height" in out, out.replace("\n", " | ")[-160:])
    import re
    m = re.search(r"Closest in flight so far: ([0-9.]+) m", out)
    step("the drones kept apart in flight (closest over 3 m)", m is not None and float(m.group(1)) > 3, m.group(0) if m else out[-80:])
    ev = page.inner_text(f"#{ns}-events")
    page.screenshot(path=f"{SHOTS}/two_drones.png", full_page=True)
    page.click(f"#{ns}-land_all"); page.wait_for_timeout(15000); idle(page)
    errs = page.evaluate("() => Array.from(document.querySelectorAll('.tab-pane.active .shiny-output-error')).filter(e => !e.classList.contains('shiny-output-error-validation') && e.offsetParent !== null).length")
    step("no Shiny errors", errs == 0, errs)
    b.close()
print(f"{sum(results)}/{len(results)} passed")
sys.exit(0 if all(results) else 1)
