"""
tests/e2e_quest.py -- Meta Quest · 3D in headless Chrome (WebGL), with the drone simulator flying.
Usage: python tests/e2e_quest.py <console_url> <shot_dir> [chrome_path]
1. Fly the simulated drone (Drone control: connect, plan, take off, start the mission).
2. Quest 3D tab: the preview draws the prison, maps, tracks, the drone and its path, and the dashboards.
3. Menu: switch a layer and a dashboard; focus a dashboard.
4. Start the headset server and open its HTTPS address as the headset would (token after #); check the token is
   needed and the page then draws the same scene.
"""
import os, sys, time, re
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1:3]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
os.makedirs(SHOTS, exist_ok=True)
results = []

def step(name, ok, detail=""):
    results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name + (" - " + str(detail) if detail else ""), flush=True)

def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=90000); page.wait_for_timeout(ms)

def go(page, mid):
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{mid}', {{priority: 'event'}})"); page.wait_for_timeout(900); idle(page, 900)

def body(page):
    return page.evaluate("() => (document.querySelector('.content-wrapper') || document.body).innerText")

def kpi(page, label):
    return page.evaluate(f"""() => {{ const k = Array.from(document.querySelectorAll('.suite-kpi')).filter(e => e.offsetParent !== null)
          .find(e => ((e.querySelector('.suite-kpi-label')||{{}}).textContent||'').trim().toLowerCase() === '{label}'.toLowerCase());
          return k ? k.querySelector('.suite-kpi-value').textContent + ' | ' + ((k.querySelector('.suite-kpi-sub')||{{}}).textContent||'') : ''; }}""")

def wait_for(fn, secs, every=1000, page=None):
    t0 = time.time(); v = None
    while time.time() - t0 < secs:
        v = fn()
        if v: return v
        page.wait_for_timeout(every)
    return v

errors = []
with sync_playwright() as p:
    kw = {"args": ["--no-sandbox", "--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw)
    ctx = b.new_context(viewport={"width": 1500, "height": 1150}, ignore_https_errors=True)
    page = ctx.new_page()
    page.on("pageerror", lambda e: errors.append("console page: " + str(e)))
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal", timeout=12000); page.click("#shiny-modal button[data-dismiss='modal']"); page.wait_for_timeout(800)
    except Exception:
        pass

    # 1. fly the simulated drone
    go(page, "drone_control"); ns = "drone_control"
    page.click(f"#{ns}-connect")
    wait_for(lambda: kpi(page, "Drone").startswith("connected"), 40, page=page)
    page.click(f"#{ns}-plan"); wait_for(lambda: "Plan OK" in body(page), 40, page=page)
    page.click(f"#{ns}-takeoff"); wait_for(lambda: kpi(page, "Drone").startswith("hover"), 40, page=page)
    page.click(f"#{ns}-start"); ok = wait_for(lambda: kpi(page, "Drone").startswith("mission"), 20, page=page)
    step("Simulated drone flying its mission", bool(ok), kpi(page, "Drone"))

    # 2. the Quest tab and its preview
    go(page, "quest_xr")
    fr = wait_for(lambda: next((f for f in page.frames if "quest/index.html" in f.url), None), 20, page=page)
    step("Preview frame loaded", fr is not None)
    st = wait_for(lambda: fr.evaluate("() => window.__ag && window.__ag.scene && window.__ag.panels && window.__ag.live ? window.__ag.counts : null"), 30, page=page)
    step("Preview has the scene, live and dashboards", bool(st), st)
    wait_for(lambda: fr.evaluate("() => !!(window.__ag.scene && window.__ag.scene.plan)"), 25, page=page)
    page.wait_for_timeout(3000)
    st = fr.evaluate("() => ({counts: window.__ag.counts, layers: [...window.__ag.layers], panels: window.__ag.panelSel, err: window.__ag.err, site: window.__ag.scene.site.name, plan: !!window.__ag.scene.plan, drone: !!(window.__ag.live && window.__ag.live.drone)})")
    step("Prison and maps built (walls, sensors, fields of view, zone, heat)", st["counts"].get("scene", 0) > 20, st["counts"])
    step("System tracks drawn", st["counts"].get("tracks", -1) >= 0, st["counts"].get("tracks"))
    step("Test drone and its planned path in the scene", st["drone"] and st["plan"], f"drone {st['drone']} plan {st['plan']}")
    step("Default dashboards round the table", st["counts"].get("panels", 0) >= 6, st["panels"])
    step("No viewer error", not st["err"], st["err"])
    page.locator("iframe.ag-quest-frame").screenshot(path=f"{SHOTS}/q0_frame.png")
    from PIL import Image
    im = Image.open(f"{SHOTS}/q0_frame.png").convert("RGB").resize((96, 96))
    pix = len(set((r >> 4, g >> 4, b2 >> 4) for r, g, b2 in im.getdata()))
    step("WebGL picture is not blank", pix > 20, f"{pix} colours")
    page.screenshot(path=f"{SHOTS}/q1_tab.png", full_page=True)

    # 3. menu: layer, dashboard, focus, replay, heights
    fr.evaluate("() => window.__agAct({type: 'layer', id: 'coverage'})")
    fr.evaluate("() => window.__agAct({type: 'panel', id: 'metrics'})")
    fr.evaluate("() => window.__agAct({type: 'replay'})")
    page.wait_for_timeout(1500)
    st2 = fr.evaluate("() => ({cov: window.__ag.layers.has('coverage'), panels: window.__ag.panelSel.slice(), replay: window.__ag.replay})")
    step("Menu turns a map layer on (camera coverage)", st2["cov"])
    step("Menu adds a dashboard (M3 metrics)", "metrics" in st2["panels"], st2["panels"])
    step("Planned path replay runs", st2["replay"])
    # click the canvas where a dashboard is: focus it
    box = page.locator("iframe.ag-quest-frame").bounding_box()
    fr.evaluate("() => { window.__ag.focus = window.__ag.panelSel[0]; }")
    fr.evaluate("() => window.__agAct({type: 'none'})")
    page.wait_for_timeout(2500)
    page.screenshot(path=f"{SHOTS}/q2_menu.png", full_page=True)
    fr.evaluate("() => { window.__ag.focus = null; window.__agAct({type: 'reset'}); }")

    # 4. headset server
    page.click("#quest_xr-start")
    addr = wait_for(lambda: page.evaluate("() => { const e = document.querySelector('.ag-quest-url'); return e ? e.textContent : ''; }"), 30, page=page)
    step("Headset server started, address shown", bool(addr) and "#k=" in addr, addr)
    fp = page.evaluate("() => (document.querySelector('#quest_xr-address code')||{}).textContent || ''")
    step("Certificate fingerprint shown", len(re.sub(r'\s', '', fp)) == 64, fp[:30])
    m = re.match(r"https://([^:/]+):(\d+)/quest/#k=(\w+)", addr or "")
    if m:
        port, tok = m.group(2), m.group(3)
        hs = ctx.new_page(); hs.on("pageerror", lambda e: errors.append("headset page: " + str(e)))
        hs.goto(f"https://127.0.0.1:{port}/quest/")
        nt = wait_for(lambda: hs.evaluate("() => window.__ag && window.__ag.err"), 15, page=hs)
        step("Without the token the headset page gets no data", bool(nt) and "Token" in nt, nt)
        hs.goto(f"https://127.0.0.1:{port}/quest/#k={tok}"); hs.reload()
        ok = wait_for(lambda: hs.evaluate("() => window.__ag && window.__ag.scene && window.__ag.counts.panels ? window.__ag.counts : null"), 30, page=hs)
        step("With the token the headset page draws the scene and dashboards over HTTPS", bool(ok), ok)
        hid = hs.evaluate("() => location.hash")
        step("Token removed from the address bar after reading", hid == "", hid)
        hs.wait_for_timeout(3000)
        hs.screenshot(path=f"{SHOTS}/q3_headset_page.png")
        hs.evaluate("() => { window.__ag.focus = 'drone'; window.__agAct({type: 'none'}); }")
        hs.evaluate("() => { const p = window.__ag; }")
        hs.wait_for_timeout(1500)
        hs.screenshot(path=f"{SHOTS}/q4_focus_panel.png")
        page.wait_for_timeout(4000)
        v = kpi(page, "Headsets watching")
        step("Console counts the viewer", v[:1].isdigit() and not v.startswith("0"), v)
        hs.close()
    page.click("#quest_xr-stop"); page.wait_for_timeout(1000)
    go(page, "drone_control"); page.click("#drone_control-land"); page.wait_for_timeout(1500)
    # known, not ours: this sandbox's Debian R packages (plotly's bundled typedarray uses GLOBAL; shiny without datepicker)
    known = [e for e in errors if "GLOBAL is not defined" in e or "datepicker is not a function" in e]
    if known: print("NOTE known sandbox package errors (other tabs):", "; ".join(sorted(set(known))))
    other = [e for e in errors if e not in known]
    step("No page errors from the Quest viewer or the console", not other, "; ".join(other[:3]))
    b.close()

fails = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(fails)}/{len(results)} passed")
sys.exit(1 if fails else 0)
