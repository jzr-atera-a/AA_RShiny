"""Collaboration Planning 0.4: Calendar group, Admin > Funding scan and Titan, partner's My actions, every tab."""
import sys, time, os, datetime
from playwright.sync_api import sync_playwright
URL = sys.argv[1]; OUT = "/home/claude/tests/shots4"; os.makedirs(OUT, exist_ok=True)
js_errors, problems, log = [], [], []
def idle(page, t=1.0):
    time.sleep(t); page.wait_for_function("() => !document.documentElement.classList.contains('shiny-busy')", timeout=30000); time.sleep(0.3)
def errors_on(page, where):
    errs = page.evaluate("Array.from(document.querySelectorAll('.shiny-output-error:not(.shiny-output-error-validation)')).filter(e => e.offsetParent !== null).map(e => e.innerText.slice(0,200))")
    errs = [e for e in errs if e.strip()]
    if errs: problems.append(f"{where}: {errs}")
def setv(page, iid, val):
    page.evaluate("""([id, v]) => { const el = document.getElementById(id);
        if (el && el.selectize) { if (Array.isArray(v)) { v.forEach(x => { if (!el.selectize.options[x]) el.selectize.addOption({value:x, text:x}); }); el.selectize.setValue(v); }
                                  else { if (!el.selectize.options[v]) el.selectize.addOption({value:v, text:v}); el.selectize.setValue(v); } }
        else if (el && el.tagName === 'SELECT') { el.value = v; $(el).trigger('change'); }
        else Shiny.setInputValue(id, v); }""", [iid, val]); time.sleep(0.5)
def sel_first(page, iid, starts=""):
    v = page.evaluate("""([id, s]) => { const el = document.getElementById(id); if (!el) return null;
        let o = el.selectize ? Object.values(el.selectize.options).map(o => [o.value, o.label || o.text || '']) : Array.from(el.options).map(o => [o.value, o.text]);
        o = o.filter(x => x[0]); const h = s ? o.find(x => (x[1]||'').includes(s)) : o[0]; return h ? h[0] : null; }""", [iid, starts])
    if v: setv(page, iid, v)
    else: problems.append(f"no option '{starts}' in {iid}")
    return v
def click(page, sel, t=1.5): page.click(sel); idle(page, t)
def sub(page, g, s): click(page, f"#sub_{g} a[data-value='{s}']", 1.5)
def note(page):
    n = page.query_selector_all(".shiny-notification-content"); return n[-1].inner_text().strip() if n else ""
def login(page, email):
    page.goto(URL); idle(page, 2); page.fill("#login_email", email); page.click("#login_submit"); idle(page, 2)

with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    page = b.new_page(viewport={"width": 1440, "height": 950})
    page.on("console", lambda m: js_errors.append(m.text) if m.type == "error" and "fonts" not in m.text and "ERR_TUNNEL" not in m.text and "404" not in m.text else None)
    login(page, "joseph.zr@atera-analytics.co.uk")
    # admin lock: wrong code first
    click(page, "#go_admin"); page.fill("#admin_code", "1234"); click(page, "#admin_unlock")
    log.append(("wrong code keeps admin locked", page.query_selector("#admin_code") is not None and page.is_visible("#admin_code")))
    page.fill("#admin_code", "7818"); click(page, "#admin_unlock", 2)
    log.append(("7818 unlocks admin", not page.is_visible("#admin_code")))
    sub(page, "admin", "admin_access")
    page.fill("#admin_access-email", "pat@uni.ac.uk"); setv(page, "admin_access-role", "partner"); page.fill("#admin_access-name", "Pat Partner"); click(page, "#admin_access-add", 2)
    page.fill("#admin_access-email", "sam@atera-analytics.co.uk"); setv(page, "admin_access-role", "member"); page.fill("#admin_access-name", "Sam Member"); click(page, "#admin_access-add", 2)
    # Titan tab: load a sign-in file (no network here: only the sign-in state is checked)
    sub(page, "admin", "admin_titan"); errors_on(page, "admin_titan")
    open("/tmp/authenticateT.R", "w").write("e:test.mailbox@atera-analytics.co.uk\np:not-a-real-password\n")
    page.set_input_files("#admin_titan-file", "/tmp/authenticateT.R"); idle(page, 2)
    st = page.inner_text("#admin_titan-state"); log.append(("Titan signed in from file", "test.mailbox@" in st and "Signed in" in st))
    log.append(("password not shown on page", "not-a-real-password" not in page.content()))
    click(page, "#admin_titan-signout"); log.append(("Titan sign out", "Not signed in" in page.inner_text("#admin_titan-state")))
    # Funding scan without a key
    sub(page, "admin", "admin_funding_scan"); click(page, "#admin_funding_scan-go", 2); log.append(("scan without key says so", "key" in note(page).lower()))
    # a programme with a closing date -> derived deadline
    click(page, "#go_discover"); sub(page, "discover", "programme_add")
    page.fill("#programme_add-name", "Smart Grid Pilot Fund"); page.fill("#programme_add-funder", "Innovate UK")
    closes = (datetime.date.today() + datetime.timedelta(days=20)).isoformat()
    page.evaluate(f"$('#programme_add-closes input').bsDatepicker('setDate', new Date('{closes}T12:00:00')); $('#programme_add-closes input').trigger('change')"); idle(page)
    click(page, "#programme_add-save", 2); log.append(("programme added", "added" in note(page).lower()))
    # Calendar: add an event by hand, open it, appoint two people
    click(page, "#go_calendar", 2); errors_on(page, "calendar_view")
    brief = (datetime.date.today() + datetime.timedelta(days=5)).isoformat()
    page.fill("#calendar_view-n_title", "Briefing webinar: Smart Grid"); setv(page, "calendar_view-n_kind", "briefing")
    page.evaluate(f"$('#calendar_view-n_date input').bsDatepicker('setDate', new Date('{brief}T12:00:00')); $('#calendar_view-n_date input').trigger('change')")
    page.fill("#calendar_view-n_time", "10:30"); sel_first(page, "calendar_view-n_opp", "Smart Grid"); click(page, "#calendar_view-n_save", 2)
    chips = page.evaluate("Array.from(document.querySelectorAll('#calendar_view-grid .cal-chip')).map(c => c.innerText)")
    log.append(("calendar shows the briefing chip", any("Briefing" in c for c in chips)))
    # go to the deadline month and pick the deadline
    page.evaluate(f"Shiny.setInputValue('calendar_view-pick', 'close-' + '', {{priority:'event'}})")
    dl = page.evaluate("Array.from(document.querySelectorAll('#calendar_view-upcoming tbody tr')).map(r => r.innerText)")
    log.append(("upcoming list has the deadline", any("Deadline: Smart Grid" in r for r in dl)))
    page.click("#calendar_view-upcoming tbody tr:has-text('Deadline: Smart Grid')"); idle(page, 2)
    log.append(("deadline detail says nobody appointed", "Nobody is appointed" in page.inner_text("#calendar_view-detail")))
    setv(page, "calendar_view-who", ["pat@uni.ac.uk", "sam@atera-analytics.co.uk"]); page.fill("#calendar_view-action", "Draft the technical section")
    click(page, "#calendar_view-assign", 3)
    res = page.inner_text("#calendar_view-assign_result"); log.append(("appointed 2, email not set up reported", "2 appointed" in res and "Not sent" in res))
    log.append(("detail lists both people", page.inner_text("#calendar_view-detail").count("Draft the technical section") == 2))
    page.screenshot(path=f"{OUT}/calendar.png", full_page=True)
    # Follow-up board
    sub(page, "calendar", "follow_up"); errors_on(page, "follow_up")
    log.append(("board shows 2 assigned", page.evaluate("document.querySelectorAll('#follow_up-board .kan-card').length") == 2))
    click(page, "#follow_up-list tbody tr:has-text('sam@')"); click(page, "#follow_up-done", 2)
    log.append(("mark done moves the card", page.evaluate("Array.from(document.querySelectorAll('#follow_up-list tbody tr')).some(r => r.innerText.includes('sam@') && r.innerText.includes('Done'))")))
    page.screenshot(path=f"{OUT}/follow_up.png", full_page=True)
    # Messages: checks block a placeholder
    sub(page, "calendar", "comms_log"); errors_on(page, "comms_log")
    sel_first(page, "comms_log-ev", "Deadline: Smart Grid"); idle(page, 1.5)
    page.fill("#comms_log-subject", "Hi [Name]"); idle(page, 1)
    log.append(("send checks block [Name]", "Placeholder" in page.inner_text("#comms_log-checks")))
    log.append(("message log has the failed appointment emails", page.evaluate("document.querySelectorAll('#comms_log-log tbody tr').length") >= 2))
    sub(page, "calendar", "calendar_charts"); idle(page, 3); errors_on(page, "calendar_charts")
    log.append(("charts drawn", page.evaluate("document.querySelectorAll('#calendar_charts-timeline img, #calendar_charts-load img, #calendar_charts-funnel img').length") == 3))
    page.screenshot(path=f"{OUT}/charts.png", full_page=True)
    # every tab
    groups = page.evaluate("Array.from(document.querySelectorAll('.side-link')).map(a => a.id.replace('go_',''))")
    for g in groups:
        click(page, f"#go_{g}", 1.2); errors_on(page, g)
        for s_ in page.evaluate(f"Array.from(document.querySelectorAll('#sub_{g} a.nav-link')).map(a => a.getAttribute('data-value'))"):
            sub(page, g, s_); errors_on(page, f"{g}/{s_}")
    log.append(("tabs visited", len(groups)))
    # partner
    p2 = b.new_page(viewport={"width": 1440, "height": 900}); login(p2, "pat@uni.ac.uk")
    side = p2.evaluate("Array.from(document.querySelectorAll('.side-link')).map(a => a.innerText.trim())"); log.append(("partner sidebar", side))
    click(p2, "#go_calendar", 2)
    log.append(("partner sees no admin appoint box", p2.query_selector("#calendar_view-assign") is None))
    log.append(("partner subtabs", p2.evaluate("Array.from(document.querySelectorAll('#sub_calendar a.nav-link')).map(a => a.innerText.trim())")))
    sub(p2, "calendar", "my_actions"); errors_on(p2, "partner my_actions")
    rows = p2.evaluate("Array.from(document.querySelectorAll('#my_actions-list tbody tr')).map(r => r.innerText)")
    log.append(("partner sees own action only", len(rows) == 1 and "Draft the technical section" in rows[0]))
    click(p2, "#my_actions-list tbody tr"); setv(p2, "my_actions-status", "in_progress"); p2.fill("#my_actions-note", "Started, waiting for data")
    click(p2, "#my_actions-save", 2); log.append(("partner update saved", "Saved" in note(p2)))
    p2.screenshot(path=f"{OUT}/partner_actions.png", full_page=True)
    # admin sees the update
    click(page, "#go_calendar"); sub(page, "calendar", "follow_up"); idle(page, 2)
    log.append(("admin board shows In progress", page.evaluate("Array.from(document.querySelectorAll('#follow_up-list tbody tr')).some(r => r.innerText.includes('pat@') && r.innerText.includes('In progress'))")))
    b.close()
for k, v in log: print(("OK  " if v is True else ("FAIL" if v is False else "    ")), k, "" if isinstance(v, bool) else v)
print("PROBLEMS:", problems or "none"); print("JS errors:", js_errors or "none")
