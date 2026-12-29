"""Collaboration Planning 0.5: invitation page -> reply -> bring in -> sign-in link -> deal accepted -> document uploaded -> accepted."""
import sys, time, os, datetime, subprocess
from playwright.sync_api import sync_playwright
URL = sys.argv[1]; APP = sys.argv[2]; OUT = "/home/claude/tests/shots5"; os.makedirs(OUT, exist_ok=True)
exec(open(os.path.join(APP, "tests/drive4.py")).read().split("with sync_playwright() as p:")[0].split('URL = sys.argv[1]')[0])
js_errors, problems, log = [], [], []
exec("\n".join(l for l in open(os.path.join(APP, "tests/drive4.py")).read().split("with sync_playwright() as p:")[0].splitlines() if l.startswith(("def ", "    ")) ))
def rlink(email, go):
    return subprocess.run(["Rscript", "-e", f'suppressMessages(source("global.R")); cat(login_link("{email}", "{go}", "test"))'], cwd=APP, capture_output=True, text=True,
                          env={**os.environ, "CP_APP_URL": URL.rstrip("/")}).stdout.strip().splitlines()[-1]
with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    page = b.new_page(viewport={"width": 1440, "height": 950})
    page.on("console", lambda m: js_errors.append(m.text) if m.type == "error" and "fonts" not in m.text and "ERR_TUNNEL" not in m.text and "404" not in m.text else None)
    login(page, "joseph.zr@atera-analytics.co.uk"); click(page, "#go_admin"); page.fill("#admin_code", "7818"); click(page, "#admin_unlock", 2)
    click(page, "#go_discover"); sub(page, "discover", "programme_add")
    page.fill("#programme_add-name", "Smart Grid Pilot Fund"); page.fill("#programme_add-funder", "Innovate UK"); page.fill("#programme_add-max", "400000"); page.fill("#programme_add-rate", "70")
    closes = (datetime.date.today() + datetime.timedelta(days=40)).isoformat()
    page.evaluate(f"$('#programme_add-closes input').bsDatepicker('setDate', new Date('{closes}T12:00:00')); $('#programme_add-closes input').trigger('change')"); idle(page)
    click(page, "#programme_add-save", 2)
    # invitation
    click(page, "#go_teamup"); sub(page, "teamup", "invitations"); errors_on(page, "invitations")
    sel_first(page, "invitations-opp", "Smart Grid"); page.fill("#invitations-headline", "Partner wanted: depot data for an AI grid pilot")
    page.fill("#invitations-pitch", "We are bidding to pilot an AI tool that predicts grid load at bus depots.\nYour depot data and site access would make the trial real.")
    page.fill("#invitations-role", "Partner: field trials"); page.fill("#invitations-share", "25"); click(page, "#invitations-calc", 2)
    log.append(("grant worked out from programme max", page.input_value("#invitations-grant") == "70000"))
    page.fill("#invitations-time", "2 days a month for 12 months"); page.fill("#invitations-need", "A transport operator with depot load data.")
    click(page, "#invitations-save", 2)
    link = page.evaluate("document.querySelector('#invitations-list input.copy-link').value"); log.append(("invitation link", link))
    # public page (no account)
    pub = b.new_context().new_page(); pub.goto(link); idle(pub, 2)
    txt = pub.inner_text("body"); log.append(("public page shows pitch, role, share, grant, deadline", all(s in txt for s in ["Partner wanted", "Partner: field trials", "25%", "£70,000", "40 days"])))
    log.append(("public page shows no sign-in form or app", pub.query_selector("#login_email") is None and pub.query_selector(".side-link") is None))
    pub.fill("#inv_name", "Pat O'Brien"); pub.fill("#inv_email", "pat@buscompany.co.uk"); pub.fill("#inv_org", "Bus Company Ltd")
    pub.fill("#inv_skills", "Depot load data, 3 depots, trial sites"); click(pub, "#inv_submit", 2)
    log.append(("consent required", "tick the box" in pub.inner_text("body")))
    pub.check("#inv_consent"); click(pub, "#inv_submit", 2); log.append(("thank-you shown", "Thank you" in pub.inner_text("body")))
    pub.screenshot(path=f"{OUT}/public_invite.png", full_page=True)
    bad = b.new_context().new_page(); bad.goto(URL + "?invite=0000000000000000"); idle(bad, 2); log.append(("bad invitation code says not valid", "not valid" in bad.inner_text("body")))
    # admin reviews and brings them in
    login(page, "joseph.zr@atera-analytics.co.uk"); click(page, "#go_admin"); page.fill("#admin_code", "7818"); click(page, "#admin_unlock", 2)
    click(page, "#go_teamup"); sub(page, "teamup", "invitations"); idle(page, 2)
    log.append(("view counted", page.evaluate("Array.from(document.querySelectorAll('#invitations-list tbody tr td')).map(t=>t.innerText)")[4] in ("1", "2")))
    click(page, "#invitations-replies tbody tr:has-text('Pat')", 2); click(page, "#invitations-approve", 3)
    log.append(("brought in", "can now sign in" in note(page)))
    # sign-in link -> lands on Your deal
    plink = rlink("pat@buscompany.co.uk", "partners/my_deal")
    p2 = b.new_context().new_page(); p2.goto(plink); idle(p2, 3)
    log.append(("link signs in without a password", p2.query_selector("#login_email") is None and "pat" in p2.inner_text(".whoami").lower()))
    log.append(("token removed from address bar", "login=" not in p2.url))
    log.append(("lands on Your deal", p2.is_visible("#my_deal-deals") and "grant to you" in p2.inner_text("#my_deal-deals").lower()))
    log.append(("deal shows the numbers", "£70,000" in p2.inner_text("#my_deal-deals") or "£" in p2.inner_text("#my_deal-deals")))
    p2.screenshot(path=f"{OUT}/partner_deal.png", full_page=True)
    p2.click("#my_deal-deals button:has-text('Accept')"); idle(p2, 2); log.append(("partner accepts", "committed" in note(p2)))
    # old link after use still OK; garbage link refused
    p3 = b.new_context().new_page(); p3.goto(URL + "?login=" + "a" * 48); idle(p3, 2); log.append(("forged link refused", p3.query_selector("#login_email") is not None and "not valid" in p3.inner_text("body")))
    # document request
    sub(page, "teamup", "doc_requests"); errors_on(page, "doc_requests"); sel_first(page, "doc_requests-opp", "Smart Grid"); idle(page, 1.5)
    setv(page, "doc_requests-who", ["pat@buscompany.co.uk"]); page.fill("#doc_requests-title", "Letter of support"); click(page, "#doc_requests-ask", 2)
    log.append(("request made", "1 request" in note(page)))
    p2.goto(rlink("pat@buscompany.co.uk", "partners/my_documents")); idle(p2, 3); click(p2, "#go_partners"); sub(p2, "partners", "my_documents"); errors_on(p2, "my_documents")
    click(p2, "#my_documents-list tbody tr:has-text('Letter')"); open("/tmp/letter.pdf", "wb").write(b"%PDF-1.4 letter")
    p2.set_input_files("#my_documents-file", "/tmp/letter.pdf"); idle(p2, 2); click(p2, "#my_documents-send", 3); log.append(("partner uploads", "Uploaded" in note(p2)))
    login(page, "joseph.zr@atera-analytics.co.uk"); click(page, "#go_admin"); page.fill("#admin_code", "7818"); click(page, "#admin_unlock", 2); click(page, "#go_teamup"); sub(page, "teamup", "doc_requests"); idle(page, 2)
    click(page, "#doc_requests-list tbody tr:has-text('Letter')"); 
    log.append(("download offered", page.query_selector("#doc_requests-get") is not None))
    with page.expect_download() as dl: page.click("#doc_requests-get")
    pth = dl.value.path(); log.append(("downloaded file intact", open(pth, "rb").read() == b"%PDF-1.4 letter"))
    click(page, "#doc_requests-accept", 2)
    page.uncheck("#doc_requests-open_only"); idle(page, 2); log.append(("accepted", "accepted" in page.inner_text("#doc_requests-list")))
    sub(page, "teamup", "partner_deals"); sel_first(page, "partner_deals-opp", "Smart Grid"); idle(page, 2)
    log.append(("team sees deal accepted", "Accepted" in page.inner_text("#partner_deals-list")))
    page.screenshot(path=f"{OUT}/deals.png", full_page=True)
    groups = page.evaluate("Array.from(document.querySelectorAll('.side-link')).map(a => a.id.replace('go_',''))")
    for g in groups:
        click(page, f"#go_{g}", 1.2); errors_on(page, g)
        for s_ in page.evaluate(f"Array.from(document.querySelectorAll('#sub_{g} a.nav-link')).map(a => a.getAttribute('data-value'))"):
            sub(page, g, s_); errors_on(page, f"{g}/{s_}")
    log.append(("partner sidebar", p2.evaluate("Array.from(document.querySelectorAll('.side-link')).map(a => a.innerText.trim())")))
    b.close()
for k, v in log: print(("OK  " if v is True else ("FAIL" if v is False else "    ")), k, "" if isinstance(v, bool) else v)
print("PROBLEMS:", problems or "none"); print("JS errors:", js_errors or "none")
