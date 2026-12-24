"""
tests/e2e_signin.py -- the sign-in path in headless Chrome.
Start the console with AERAGUARD_AUTH=true and AERAGUARD_USERS="tester:<sha256 of the test password>",
then: python tests/e2e_signin.py <console_url> <test_password> [chrome_path]
"""
import sys, time
from playwright.sync_api import sync_playwright
URL, PW = sys.argv[1], sys.argv[2]
CHROME = sys.argv[3] if len(sys.argv) > 3 else None
res = []
def step(n, ok, d=""): res.append(ok); print(("PASS " if ok else "FAIL ") + n + (" - " + d if d else ""), flush=True)
with sync_playwright() as p:
    kw = {"args": ["--no-sandbox"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw); page = b.new_page(viewport={"width": 1440, "height": 1000})
    page.goto(URL); page.wait_for_selector("#ag_login", timeout=30000); page.wait_for_timeout(1500)
    step("nothing behind the sign-in starts", page.locator(".suite-today-box .suite-today-item").count() == 0)
    page.fill("#ag_user", "tester"); page.fill("#ag_pass", "wrong"); page.click("#ag_login_btn"); page.wait_for_timeout(2000)
    step("wrong password refused", "not recognised" in page.inner_text("#ag_login"))
    page.fill("#ag_pass", PW); t = time.time(); page.click("#ag_login_btn")
    step("waiting message shows at once", page.is_visible("#ag_login_wait"))
    page.wait_for_selector("#ag_login", state="detached", timeout=90000)
    step("console opens after sign-in", True, "%.1f s" % (time.time() - t))
    page.wait_for_timeout(2000)
    page.evaluate("() => Shiny.setInputValue('nav_goto', 'alerts', {priority: 'event'})"); page.wait_for_timeout(3000)
    step("tabs work after sign-in", "Acknowledge selected" in page.inner_text("body"))
    b.close()
print(f"\n{sum(res)}/{len(res)} passed"); sys.exit(0 if all(res) else 1)
