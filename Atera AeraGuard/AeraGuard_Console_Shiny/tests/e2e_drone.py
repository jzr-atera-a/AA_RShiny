"""
tests/e2e_drone.py -- Test flights in headless Chrome, with the built-in drone simulator (no drone needed).
Usage: python tests/e2e_drone.py <console_url> <shot_dir> [chrome_path]
Connects the simulator (with wind), plans a figure of eight, runs the preflight check, takes off, flies the mission,
takes over by keyboard, returns to launch and lands; then checks the Detection check sees the flight.
"""
import os, sys, time
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1:3]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
os.makedirs(SHOTS, exist_ok=True)
results = []

def step(name, ok, detail=""):
    results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name + (" - " + detail if detail else ""), flush=True)

def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=90000)
    page.wait_for_timeout(ms)

def go(page, mid):
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{mid}', {{priority: 'event'}})")
    page.wait_for_timeout(900); idle(page, 900)

def body(page):
    return page.evaluate("() => (document.querySelector('.content-wrapper') || document.body).innerText")

def shiny_errors(page):
    return page.evaluate("""() => Array.from(document.querySelectorAll('.shiny-output-error'))
         .filter(e => !e.classList.contains('shiny-output-error-validation') && e.offsetParent !== null).map(e => e.id + ': ' + e.innerText.slice(0,160))""")

def wait_text(page, words, secs):
    t0 = time.time(); t = ""
    while time.time() - t0 < secs:
        t = body(page)
        if all(w in t for w in words): return True, t
        page.wait_for_timeout(1000)
    return False, t

def kpi(page, label):
    return page.evaluate(f"""() => {{ const k = Array.from(document.querySelectorAll('.suite-kpi')).filter(e => e.offsetParent !== null)
                                     .find(e => ((e.querySelector('.suite-kpi-label')||{{}}).textContent||'').trim().toLowerCase() === '{label}'.toLowerCase());
                                     return k ? k.querySelector('.suite-kpi-value').textContent + ' | ' + ((k.querySelector('.suite-kpi-sub')||{{}}).textContent||'') : ''; }}""")

with sync_playwright() as p:
    kw = {"args": ["--no-sandbox"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw)
    page = b.new_page(viewport={"width": 1500, "height": 1100})
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal", timeout=15000)
        page.click("#shiny-modal button[data-dismiss='modal']"); page.wait_for_timeout(800)
    except Exception:
        pass

    go(page, "drone_control")
    ns = page.evaluate("() => { const e = document.querySelector('[id$=\"-estop\"]'); return e ? e.id.replace(/-estop$/, '') : ''; }")
    step("Drone control tab open", bool(ns), ns)
    page.screenshot(path=f"{SHOTS}/d0_tab.png", full_page=True)
    page.fill(f"#{ns}-wind", "1"); page.fill(f"#{ns}-gust", "0.3")
    page.click(f"#{ns}-connect")
    ok, t = wait_text(page, ["SIMULATOR", "connected"], 40)
    step("Simulator connected (controller started, SDK answered)", ok, kpi(page, "Drone"))

    page.evaluate(f"() => Shiny.setInputValue('{ns}-pattern', 'figure8')"); idle(page)   # selectize: figure8 is the default too
    page.fill(f"#{ns}-alt", "12"); page.fill(f"#{ns}-f8r", "12"); page.fill(f"#{ns}-speed", "2")
    page.click(f"#{ns}-plan")
    ok, t = wait_text(page, ["Plan OK", "Battery"], 40)
    step("Figure of eight planned and checked", ok, t[t.find("Plan"):][:220].replace("\n", " | ") if "Plan" in t else "")
    page.wait_for_timeout(2500)
    stub = page.evaluate(f"() => document.getElementById('{ns}-map').classList.contains('leaflet-stub')")
    paths = page.evaluate(f"() => document.querySelectorAll('#{ns}-map path.leaflet-interactive').length")
    if stub:
        print("SKIP Planned path drawn on the map - leaflet is a stub in this test install")
    else:
        step("Planned path and geofence drawn on the map", paths >= 2, str(paths))

    page.click(f"#{ns}-preflight")
    ok, t = wait_text(page, ["Ready to take off"], 20)
    step("Preflight check passes", ok)
    page.click(f"#{ns}-takeoff")
    ok, t = wait_text(page, ["hover"], 40)
    step("Took off and holding", ok, kpi(page, "Height"))
    page.click(f"#{ns}-start")
    ok, t = wait_text(page, ["mission"], 20)
    page.wait_for_timeout(20000)
    prog = kpi(page, "Mission")
    step("Mission flying, progress and cross-track shown", "%" in prog and "off the path" in prog, prog)
    page.screenshot(path=f"{SHOTS}/d1_mission.png", full_page=True)
    step("No Shiny errors during the mission", not shiny_errors(page), "; ".join(shiny_errors(page)))

    page.click(f"#{ns}-pause"); wait_text(page, ["hover"], 15)
    page.check(f"#{ns}-manual"); idle(page)
    page.click("body", position={"x": 5, "y": 5})
    before = kpi(page, "Position")
    page.keyboard.down("w"); page.wait_for_timeout(3000); page.keyboard.up("w"); page.wait_for_timeout(1500)
    after = kpi(page, "Position")
    step("Keyboard take-over moves the drone", before != after and "manual" in body(page), before + " -> " + after)
    page.uncheck(f"#{ns}-manual")
    page.click(f"#{ns}-rtl_btn")
    t0 = time.time()
    while time.time() - t0 < 150 and not kpi(page, "Drone").startswith("connected"):
        page.wait_for_timeout(1000)
    step("Returned to launch and landed", kpi(page, "Drone").startswith("connected"), kpi(page, "Drone"))
    page.wait_for_timeout(2500)
    ev = ""
    for _ in range(10):
        ev = page.evaluate(f"() => (document.getElementById('{ns}-events')||{{}}).textContent || ''")
        if "saved" in ev.lower(): break
        page.wait_for_timeout(1000)
    step("Events logged (takeoff, mission, return, landed, flight saved)", "Mission started" in ev and "saved" in ev.lower(), ev[:200].replace("\n", " | "))
    page.screenshot(path=f"{SHOTS}/d2_landed.png", full_page=True)

    go(page, "drone_detection"); page.wait_for_timeout(4000); idle(page, 1500)
    seen = kpi(page, "Seen")
    step("Detection check compares the flight with the system's tracks", "%" in seen and "points" in seen, seen)
    step("Demo hub saw the test drone (seen > 0 %)", seen[:1].isdigit() and not seen.startswith("0 %"), seen)
    page.screenshot(path=f"{SHOTS}/d3_detection.png", full_page=True)
    step("No Shiny errors on Detection check", not shiny_errors(page), "; ".join(shiny_errors(page)))
    b.close()

fails = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(fails)}/{len(results)} passed")
sys.exit(1 if fails else 0)
