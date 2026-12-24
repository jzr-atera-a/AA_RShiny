"""
tests/e2e_console.py -- drives the running console in headless Chrome.
Usage: python tests/e2e_console.py <console_url> <shot_dir> [chrome_path]
Opens every tab by module id, checks for Shiny errors, and exercises the
platform layer: What's new, Today, lights, search, Save bar, dark mode.
Prints PASS/FAIL per step; screenshots each tab. Exit code 1 on any FAIL.
"""
import os, sys, glob
from playwright.sync_api import sync_playwright

URL, SHOTS = sys.argv[1], sys.argv[2]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
os.makedirs(SHOTS, exist_ok=True)
results = []

def step(name, ok, detail=""):
    results.append((name, ok)); print(("PASS " if ok else "FAIL ") + name + (" - " + detail if detail else ""), flush=True)

def idle(page, ms=600):
    page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=90000)
    page.wait_for_timeout(ms)

def pane(page, mid):
    # The visible inner tab (hidden sections keep their own active tab).
    return page.evaluate(f"""() => {{ const e = Array.from(document.querySelectorAll('.tab-pane.active[data-value="{mid}"]')).find(x => x.offsetParent !== null);
                                     return e ? e.innerText : ''; }}""")

def go(page, mid):
    page.evaluate(f"() => Shiny.setInputValue('nav_goto', '{mid}', {{priority: 'event'}})")
    page.wait_for_timeout(900); idle(page, 700)

with sync_playwright() as p:
    kw = {"args": ["--no-sandbox"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw)
    page = b.new_page(viewport={"width": 1440, "height": 1000}, accept_downloads=True)
    errors = []
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    bad = []
    page.on("response", lambda r: bad.append(r.url) if r.status >= 400 and "strftime-0.9.2" not in r.url else None)
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    page.wait_for_selector("#shiny-modal", timeout=15000)
    ver = page.get_attribute("#suite-version", "data-suite-version")
    step("What's new shows on first visit", f"What's new in {ver}" in page.inner_text("#shiny-modal"), ver)
    page.click("#shiny-modal button[data-dismiss='modal']"); page.wait_for_timeout(800)
    page.wait_for_selector(".suite-today-box", timeout=20000); page.wait_for_timeout(2500)
    step("Today box on the Overview", page.locator(".suite-today-box").count() == 1, page.inner_text(".suite-today-box")[:140].replace("\n", " | "))
    page.screenshot(path=f"{SHOTS}/00_overview.png", full_page=True)

    mods = page.evaluate("() => Array.from(document.querySelectorAll('[data-module-id]')).map(e => e.getAttribute('data-module-id'))")
    if not mods:
        mods = page.evaluate("() => Array.from(document.querySelectorAll('.suite-strip a[data-value]')).map(e => e.getAttribute('data-value'))")
    with open(os.path.join(os.path.dirname(__file__), "e2e_modules.txt")) as f:
        mods = [l.strip() for l in f if l.strip()]
    failed = []
    for i, m in enumerate(mods):
        go(page, m)
        errs = page.evaluate("""() => Array.from(document.querySelectorAll('.tab-pane.active .shiny-output-error'))
             .filter(e => !e.classList.contains('shiny-output-error-validation') && e.offsetParent !== null).map(e => e.id + ': ' + e.innerText.slice(0,120))""")
        if errs: failed.append(f"{m}: {errs[0]}")
        page.screenshot(path=f"{SHOTS}/{i+1:02d}_{m}.png", full_page=False)
    step(f"all {len(mods)} tabs open without a Shiny error", not failed, "; ".join(failed[:5]))

    go(page, "alerts"); page.wait_for_timeout(1500)
    lights = page.locator(".suite-conn .conn-dot, .suite-conn-light, #conn_lights span").count()
    step("connection lights drawn after opening a group", lights > 0, f"{lights} lights")

    go(page, "evidence_log")
    step("evidence chain verifies", "verified" in pane(page, "evidence_log").lower())

    # Search: type a keyword, pick the first hit.
    page.click(".suite-search .selectize-input"); page.keyboard.type("ofcom"); page.wait_for_timeout(2000)
    opts = page.locator(".suite-search .selectize-dropdown .option").all_inner_texts()
    step("header search finds a tab by purpose", any("QinetiQ" in o for o in opts), ", ".join(opts[:3]))
    page.keyboard.press("Enter"); page.wait_for_timeout(2000); idle(page)
    step("picking a search hit opens that tab", "16 test-plan questions" in pane(page, "qinetiq_answers"))

    # Save bar: page PNG as a download, then into the console folder.
    go(page, "metrics")
    with page.expect_download(timeout=60000) as d:
        page.locator(".tab-pane.active [data-suite-save='page_png']").first.click()
    step("Save bar: page PNG downloads", d.value.suggested_filename.endswith(".png"), d.value.suggested_filename)
    page.select_option(".tab-pane.active .suite-save-where >> nth=0", "folder")
    page.locator(".tab-pane.active [data-suite-save='page_png']").first.click()
    page.wait_for_function("() => Array.from(document.querySelectorAll('.suite-save-note')).some(n => n.textContent.startsWith('Saved to'))", timeout=60000)
    step("Save bar: page PNG saved in the console folder", True, page.locator(".suite-save-note").first.inner_text())

    # ---- Lab · Open tools (needs the lab's Python packages) ----
    go(page, "sapient_check")
    page.locator("#sapient_check-selftest").click()
    page.wait_for_function("() => (document.querySelector('#sapient_check-send_out') || {}).innerText && document.querySelector('#sapient_check-send_out').innerText.includes('Registration')", timeout=120000)
    txt = pane(page, "sapient_check")
    step("SAPIENT: messages pass the harness rules", "all messages pass" in txt)
    so = page.locator("#sapient_check-send_out").inner_text()
    step("SAPIENT: local test node accepts the registrations", "Registration accepted" in so and "rejected" not in so)
    go(page, "fusion_lab")
    page.locator("#fusion_lab-go").click()
    page.wait_for_function("() => document.body.innerText.toLowerCase().includes('drone time tracked')", timeout=180000)
    step("Fusion lab (Stone Soup) runs and scores", "false tracks / hour" in pane(page, "fusion_lab").lower())
    go(page, "terrain_lab")
    page.locator("#terrain_lab-test").click()
    page.wait_for_function("() => document.body.innerText.includes('Used in line of sight')", timeout=180000)
    step("Terrain: LiDAR grid built and used in line of sight", "used in line of sight" in pane(page, "terrain_lab").lower())
    go(page, "open_sources")
    page.locator("#open_sources-check").click()
    page.wait_for_function("() => document.body.innerText.includes('lab packages found') || document.body.innerText.includes('Missing:')", timeout=120000)
    step("Lab Python packages all found", "all lab packages found" in page.inner_text("body").lower())
    page.screenshot(path=f"{SHOTS}/zz_lab_licences.png", full_page=False)
    go(page, "fusion_lab"); page.screenshot(path=f"{SHOTS}/zz_lab_fusion.png", full_page=True)

    page.click("[data-suite-ux='dark']"); page.wait_for_timeout(500)
    step("dark mode toggles", "suite-dark" in page.evaluate("() => document.body.className"))
    page.screenshot(path=f"{SHOTS}/zz_dark_metrics.png", full_page=False)
    page.click("[data-suite-ux='dark']")

    go(page, "debug_console")
    step("Debug Console lists this session's log", "session_" in pane(page, "debug_console"))
    with page.expect_download(timeout=60000) as d:
        page.locator(".tab-pane.active a[id$='diag']").first.click()
    path = d.value.path()
    import zipfile
    z = zipfile.ZipFile(path); names = z.namelist()
    blob = b"".join(z.read(n) for n in names)
    step("Diagnostics zip has no secrets", b"SECRET_TOKEN_E2E" not in blob and b"SECRET_KEY_E2E" not in blob, ", ".join(names))

    go(page, "audit_log_view")
    step("Audit lists the saved file", "save_file" in pane(page, "audit_log_view"))

    # strftime-0.9.2 is a known missing file in this Shiny release (also filtered in the AV Suite 6.1 test).
    real_err = [e for e in errors if "favicon" not in e and not (e.startswith("Failed to load resource") and len(bad) == 0)]
    step("no browser console errors", not real_err, "; ".join(real_err[:3]))
    step("no failed requests", not [u for u in bad if "favicon" not in u], "; ".join(bad[:3]))
    b.close()

print(f"\n{sum(ok for _, ok in results)}/{len(results)} passed")
sys.exit(0 if all(ok for _, ok in results) else 1)
