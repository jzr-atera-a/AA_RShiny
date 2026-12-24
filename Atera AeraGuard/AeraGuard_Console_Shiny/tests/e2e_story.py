"""
tests/e2e_story.py -- animated story diagrams in headless Chrome (guide section 8: frames, determinism, speed, recording).
Usage: python tests/e2e_story.py <console_url> <shot_dir> [chrome_path]
"""
import os, sys, time, json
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

errors = []
with sync_playwright() as p:
    kw = {"args": ["--no-sandbox"]}
    if CHROME: kw["executable_path"] = CHROME
    b = p.chromium.launch(**kw)
    page = b.new_page(viewport={"width": 1500, "height": 1100})
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto(URL); page.wait_for_selector(".suite-hero", timeout=60000); idle(page, 1500)
    try:
        page.wait_for_selector("#shiny-modal", timeout=12000); page.click("#shiny-modal button[data-dismiss='modal']"); page.wait_for_timeout(800)
    except Exception:
        pass
    go(page, "how_it_works")
    ids = page.evaluate("() => Array.from(document.querySelectorAll('#how_it_works-pick input')).map(i => i.value)")
    step("Gallery lists the diagrams", len(ids) == 10, ids)
    total_scenes = 0
    for did in ids:
        page.check(f"#how_it_works-pick input[value='{did}']"); idle(page, 1200)
        root = page.wait_for_selector(f"#how_it_works-box .ag-story[data-diagram='{did}']", timeout=15000)
        rid = root.get_attribute("id")
        page.wait_for_function(f"() => window.AGStory && AGStory.players['{rid}']", timeout=10000)
        page.click(f"#{rid} .ag-story-animate")
        n = page.evaluate(f"() => AGStory.players['{rid}'].plan.scenes.length")
        page.evaluate(f"() => {{ const P = AGStory.players['{rid}']; P.reset(0, false); P.run(0); }}")
        shots = 0; scene_order = []
        moves = page.evaluate(f"() => AGStory.players['{rid}'].plan.scenes.map(s => s.move)")
        for i in range(n):
            if moves[i] in ("drill", "scale", "swap", "overload", "flow"):
                # a frame in the middle of the move too (drill zooms back out at its end)
                for _ in range(400):
                    st = page.evaluate(f"async () => {{ const P = AGStory.players['{rid}']; await P.advance(200); return [P.scene, P.phase]; }}")
                    if st[0] >= i: break
                mid = {"drill": 2600, "scale": 700, "swap": 450, "overload": 1900, "flow": 1500}[moves[i]]
                page.evaluate(f"async () => {{ await AGStory.players['{rid}'].advance({mid}); }}")
                page.locator(f"#{rid} .ag-story-stage").screenshot(path=f"{SHOTS}/{did}_{i+1:02d}_mid.png")
            # advance until scene i is holding (its move is finished)
            for _ in range(400):
                st = page.evaluate(f"async () => {{ const P = AGStory.players['{rid}']; await P.advance(200); return [P.scene, P.phase, P.done]; }}")
                if (st[0] == i and st[1] == 'hold') or st[0] > i or st[2]: break
            scene_order.append(st[0])
            page.locator(f"#{rid} .ag-story-player").screenshot(path=f"{SHOTS}/{did}_{i+1:02d}.png"); shots += 1
        ok_order = scene_order == list(range(n))
        step(f"{did}: all {n} scenes play in order, one frame each", ok_order and shots == n, scene_order)
        total_scenes += n
        # determinism: the same story twice gives the same frame at the same clock time
        snaps = []
        for _ in range(2):
            snaps.append(page.evaluate(f"""async () => {{ const P = AGStory.players['{rid}']; P.reset(0, false); P.run(0); await P.advance(9000);
                                         return new XMLSerializer().serializeToString(P.svg).length + ':' + P.scene + ':' + P.clock.toFixed(0) + ':' + (new XMLSerializer().serializeToString(P.svg)).slice(-4000); }}"""))
        step(f"{did}: deterministic (same frame at the same time)", snaps[0] == snaps[1], snaps[0][:30])
        page.evaluate(f"() => AGStory.players['{rid}'].bClose.click()")
    step("Ten diagrams, scenes checked", total_scenes > 60, total_scenes)

    # speed: the slider drives the one clock (0.25x, 0.5x, 1x, 2x); pause stops it
    page.check("#how_it_works-pick input[value='alert']"); idle(page, 1200)
    rid = page.get_attribute("#how_it_works-box .ag-story[data-diagram='alert']", "id")
    page.click(f"#{rid} .ag-story-animate")
    rates = {}
    for idx, sp in enumerate([0.25, 0.5, 1, 2]):
        page.evaluate(f"() => {{ const P = AGStory.players['{rid}']; P.range.value = '{idx}'; P.range.dispatchEvent(new Event('input')); P.reset(0, false); P.play(); }}")
        c0 = page.evaluate(f"() => AGStory.players['{rid}'].clock"); t0 = time.time()
        page.wait_for_timeout(2000)
        c1 = page.evaluate(f"() => AGStory.players['{rid}'].clock"); t1 = time.time()
        rates[sp] = round((c1 - c0) / ((t1 - t0) * 1000), 2)
        lab = page.evaluate(f"() => AGStory.players['{rid}'].speedOut.textContent")
    step("Speed slider sets 0.25x, 0.5x, 1x and 2x on the clock", all(abs(rates[s] - s) / s < 0.3 for s in rates), rates)
    page.click(f"#{rid} .ag-story-controls .btn-primary")   # pause
    c0 = page.evaluate(f"() => AGStory.players['{rid}'].clock"); page.wait_for_timeout(1000); c1 = page.evaluate(f"() => AGStory.players['{rid}'].clock")
    step("Pause stops the story", c1 == c0, f"{c0:.0f} -> {c1:.0f}")
    # end states equal at 0.25x and 2x: same scenes, same final SVG, whatever the speed
    finals = []
    for sp in ("0", "3"):
        finals.append(page.evaluate(f"""async () => {{ const P = AGStory.players['{rid}']; P.pause(); P.range.value = '{sp}'; P.range.dispatchEvent(new Event('input'));
                                        P.reset(0, false); P.run(0); for (let k = 0; k < 2000 && !P.done; k++) await P.advance(250);
                                        return [P.done, P.scene, new XMLSerializer().serializeToString(P.svg).length]; }}"""))
    step("Same end state at 0.25x and 2x", finals[0] == finals[1] and finals[0][0], finals)
    # a scene from the list: restarts there with the full picture
    page.evaluate(f"() => AGStory.players['{rid}'].list.querySelectorAll('button')[4].click()")
    page.wait_for_timeout(500)
    st = page.evaluate(f"() => {{ const P = AGStory.players['{rid}']; return [P.scene, P.playing, P.nodes[Object.keys(P.nodes)[0]].outer.getAttribute('opacity')]; }}")
    step("Scene list jumps to that scene with the full picture", st[0] == 4 and st[1] and st[2] in (None, "1"), st)
    notes = page.evaluate(f"() => document.querySelector('#{rid} .ag-story-notes').textContent")
    step("The app's notes are shown under the player", len(notes) > 10, notes[:80])

    # recording (LinkedIn 4:5) at 2x
    page.evaluate(f"() => {{ const P = AGStory.players['{rid}']; P.pause(); P.selFrame.value = 'li'; P.selFrame.dispatchEvent(new Event('change')); P.setSpeed(3); }}")
    dur = page.evaluate(f"""async () => {{ const P = AGStory.players['{rid}']; P.reset(0, false); P.run(0); let t = 0; for (let k = 0; k < 3000 && !P.done; k++) {{ await P.advance(250); }} return P.clock; }}""")
    t0 = time.time()
    page.evaluate(f"() => AGStory.players['{rid}'].bRec.click()")
    page.wait_for_function(f"() => AGStory.players['{rid}'].lastVideo", timeout=180000, polling=1000)
    v = page.evaluate(f"() => AGStory.players['{rid}'].lastVideo")
    expect = dur / 1000 / 2
    step("Video recorded, length close to the story at 2x", v["size"] > 50000 and abs(v["seconds"] - expect) < 0.25 * expect + 2, f"{v} story {expect:.1f} s, wall {time.time()-t0:.0f} s")
    page.locator(f"#{rid} .ag-story-player").screenshot(path=f"{SHOTS}/zz_player_after_record.png")
    # a frame of the LinkedIn layout, drawn the way the recorder draws it
    png = page.evaluate(f"""async () => {{ const P = AGStory.players['{rid}']; P.reset(0, false); P.run(0); for (let k = 0; k < 60; k++) await P.advance(250);
                         const c = document.createElement('canvas'); c.width = 1080; c.height = 1350; P.frame = 'li'; P.cam = null; for (let f = 0; f < 40; f++) await P.drawFrame(c.getContext('2d'), {{w: 1080, h: 1350}}); return c.toDataURL('image/png'); }}""")
    import base64
    open(f"{SHOTS}/zz_linkedin_frame.png", "wb").write(base64.b64decode(png.split(",")[1]))
    step("LinkedIn 4:5 frame drawn", len(png) > 20000)
    known = [e for e in errors if "GLOBAL is not defined" in e or "datepicker is not a function" in e]
    other = [e for e in errors if e not in known]
    step("No page errors from the diagrams", not other, "; ".join(other[:3]))
    b.close()
fails = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(fails)}/{len(results)} passed")
sys.exit(1 if fails else 0)
