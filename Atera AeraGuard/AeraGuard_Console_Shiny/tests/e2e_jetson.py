"""
tests/e2e_jetson.py -- the Jetson · Live group in headless Chrome against a running Jetson node.
Usage: python tests/e2e_jetson.py <console_url> <shot_dir> <jetson_host> <jetson_port> <token> [chrome_path]
Finds the Jetson from the Connect tab, checks its certificate, connects with the token, then opens the 3D prison,
Cameras, Node health and Objectives tabs and checks they show live Jetson data with no Shiny errors.
The token is typed into the password box only; it is never printed.
"""
import os, sys
from playwright.sync_api import sync_playwright

URL, SHOTS, HOST, PORT, TOKEN = sys.argv[1:6]
CHROME = sys.argv[6] if len(sys.argv) > 6 else None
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

def pane(page, mid):
    # single-module sections have no inner tab: fall back to the visible page body
    return page.evaluate(f"""() => {{ const e = Array.from(document.querySelectorAll('.tab-pane.active[data-value="{mid}"]')).find(x => x.offsetParent !== null);
                                     if (e) return e.innerText;
                                     const c = document.querySelector('.content-wrapper'); return c ? c.innerText : ''; }}""")

def shiny_errors(page):
    return page.evaluate("""() => Array.from(document.querySelectorAll('.tab-pane.active .shiny-output-error'))
         .filter(e => !e.classList.contains('shiny-output-error-validation') && e.offsetParent !== null).map(e => e.id + ': ' + e.innerText.slice(0,160))""")

with sync_playwright() as p:
    kw = {"args": ["--no-sandbox", "--use-gl=swiftshader", "--enable-webgl", "--ignore-gpu-blocklist"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw)
    page = b.new_page(viewport={"width": 1500, "height": 1050})
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal", timeout=15000)
        page.click("#shiny-modal button[data-dismiss='modal']"); page.wait_for_timeout(800)
    except Exception:
        pass

    go(page, "jetson_link")
    ns = page.evaluate("() => { const e = document.querySelector('[id$=\"-find\"]'); return e ? e.id.replace(/-find$/, '') : ''; }")
    step("Connect tab open", bool(ns), ns)
    page.fill(f"#{ns}-port", PORT)
    page.click(f"#{ns}-find"); page.wait_for_timeout(1500); idle(page, 1500)
    found = pane(page, "jetson_link")
    step("Find Jetsons lists the node", "Yes" in found and ("jetson" in found.lower() or HOST in found), found[found.find("1. Find"):][:300].replace("\n", " | "))
    page.screenshot(path=f"{SHOTS}/j1_find.png", full_page=True)

    page.fill(f"#{ns}-host", HOST)
    page.click(f"#{ns}-check"); idle(page, 1200)
    txt = pane(page, "jetson_link")
    step("Certificate fingerprint shown", "Certificate SHA-256" in txt and "AeraGuard node" in txt)
    page.fill(f"#{ns}-token", TOKEN)
    page.check(f"#{ns}-fp_ok")
    page.click(f"#{ns}-connect"); page.wait_for_timeout(6000); idle(page, 2000)
    page.wait_for_timeout(5000); idle(page, 1000)
    txt = pane(page, "jetson_link")
    step("Connected to the Jetson (live, pinned)", "live" in txt.lower() and "pinned" in txt.lower() and "Version" in txt, txt[:260].replace("\n", " | "))
    for _ in range(10):
        if "same site geometry" in txt: break
        page.wait_for_timeout(1500); txt = pane(page, "jetson_link")
    step("Site geometry matches", "same site geometry" in txt)
    page.screenshot(path=f"{SHOTS}/j2_connected.png", full_page=True)
    step("No Shiny errors on Connect", not shiny_errors(page), "; ".join(shiny_errors(page)))

    go(page, "jetson_scene"); page.wait_for_timeout(4000); idle(page, 1500)
    n3d = page.evaluate("() => Array.from(document.querySelectorAll('.js-plotly-plot')).filter(e => e.offsetParent !== null && e._fullLayout && e._fullLayout.scene).length")
    names = page.evaluate("""() => { const e = Array.from(document.querySelectorAll('.js-plotly-plot')).find(x => x.offsetParent !== null && x._fullLayout && x._fullLayout.scene);
                                   return e ? e.data.map(t => t.name || '') : []; }""")
    step("3D prison drawn", n3d == 1 and any("Perimeter wall" in n for n in names) and "Fields of view" in names, ", ".join(n for n in names if n)[:200])
    t = pane(page, "jetson_scene")
    step("3D prison fed by the Jetson", "Jetson" in t and "up" in t, t[:160].replace("\n", " | "))
    page.wait_for_timeout(6000)
    names = page.evaluate("""() => { const e = Array.from(document.querySelectorAll('.js-plotly-plot')).find(x => x.offsetParent !== null && x._fullLayout && x._fullLayout.scene);
                                   return e ? e.data.map(t => t.name || '') : []; }""")
    step("Live tracks or rays in the scene", "Live tracks" in names or "Detection rays (3 s)" in names, ", ".join(n for n in names if n)[:200])
    page.screenshot(path=f"{SHOTS}/j3_scene.png", full_page=False)
    step("No Shiny errors on 3D prison", not shiny_errors(page), "; ".join(shiny_errors(page)))

    go(page, "jetson_cameras"); page.wait_for_timeout(5000); idle(page, 1500)
    imgs = page.evaluate("() => Array.from(document.querySelectorAll('.tab-pane.active img')).filter(i => i.offsetParent !== null && i.src.startsWith('data:image/jpeg') && i.naturalWidth > 100).length")
    step("Camera frames from the Jetson", imgs >= 2, f"{imgs} images")
    page.screenshot(path=f"{SHOTS}/j4_cameras.png", full_page=True)
    step("No Shiny errors on Cameras", not shiny_errors(page), "; ".join(shiny_errors(page)))

    go(page, "jetson_health"); page.wait_for_timeout(7000); idle(page, 1500)
    t = pane(page, "jetson_health")
    step("Node health shows the board", "soc temperature" in t.lower() and "cam1" in t and "Registered" in t, t[:200].replace("\n", " | "))
    page.screenshot(path=f"{SHOTS}/j5_health.png", full_page=True)
    step("No Shiny errors on Node health", not shiny_errors(page), "; ".join(shiny_errors(page)))

    go(page, "jetson_objectives"); page.wait_for_timeout(7000); idle(page, 1500)
    t = pane(page, "jetson_objectives")
    for _ in range(10):
        if "under 200 ms" in t and "Clock offset" in t: break
        page.wait_for_timeout(1500); t = pane(page, "jetson_objectives")
    step("Objectives scorecard measured", "under 200 ms" in t and "pass" in t and "Clock offset" in t, t[:220].replace("\n", " | "))
    page.screenshot(path=f"{SHOTS}/j6_objectives.png", full_page=True)
    step("No Shiny errors on Objectives", not shiny_errors(page), "; ".join(shiny_errors(page)))

    go(page, "live_picture"); page.wait_for_timeout(3000)
    step("Existing Live picture works on the Jetson feed", not shiny_errors(page))
    go(page, "sapient"); page.wait_for_timeout(12000); idle(page)
    t = pane(page, "sapient")
    step("M1 SAPIENT tab reads the Jetson's links (pinned HTTPS)", "Yes" in t, t[:200].replace("\n", " | "))
    b.close()

fails = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(fails)}/{len(results)} passed")
sys.exit(1 if fails else 0)
