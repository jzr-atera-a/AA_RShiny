# Builds docs/requirements_tracker.csv and docs/IMPROVEMENT_TRACKER.md from the baseline inventory and the status
# rules below. Re-run after each piece of work: python3 docs/make_tracker.py
import csv, os, re
D = os.path.dirname(os.path.abspath(__file__))
rows = []
for line in open(os.path.join(D, "inventory_baseline.md")):
    c = [x.strip() for x in line.strip().strip("|").split("|")]
    if len(c) >= 9 and c[0].isdigit(): rows.append(c)
V, I, PA, P = "Verified 4/4", "Implemented - confirm in app", "Partial", "Pending"
def rng(a, b): return set(range(a, b + 1))
status = {}
def put(ids, st, c, q, ev, wp): [status.__setitem__(i, (st, c, q, ev, wp)) for i in ids]
G = "tests/hub/gallery/shots/<type>.png"
put(rng(15, 31) | rng(35, 46) | rng(53, 85), V, 4, 4, "Reference reply rendered through the app's parser and renderer; screenshot viewed; scores + evidence panel, Hub tokens, caption, validate-and-repair gate (tests/hub/test_gate.R)", "WP2-WP5")
put({32, 33}, V, 4, 4, "Was 4/4; re-rendered with the new tokens and caption; screenshot viewed", "Foundations")
put({34, 51}, I, 4, 4, "Questions wheel (baseline 4/4) and its blank template use the same renderer; LaTeX and source options through the gateway", "Foundations")
put(rng(47, 50), I, 4, 4, "Decision-tree workbench outputs, drawn inside the verified Decision Tree", "Foundations")
put({52}, I, 4, 4, "Business Consulting shows a loaded diagram through the upgraded strategy / Six Sigma renderers", "WP4")
put({7}, V, 4, 4, "Leaf content excerpts, Hub branch colours, lighter labelled cross-links, root label no longer clipped; D3 screenshot viewed", "WP5")
put({8}, V, 4, 4, "Pyramid-principle layout: core message, numbered key points, stacked evidence, computed balance; screenshot viewed (gallery/message_hierarchy.html)", "WP5")
put({9}, V, 4, 4, "No-overlap layout by default, Hub palette; D3 screenshot viewed (gallery/kg_d3.html)", "WP6")
put({10}, V, 4, 4, "Label-aware layout in the container's shape, no start-up chain, Hub palette, larger labels; Cytoscape screenshot viewed (gallery/kg_cy.html)", "WP6")
put({11}, V, 4, 4, "Hub colours per column; computed totals, largest flows, destinations and conservation check; screenshot viewed (gallery/sankey.html)", "WP6")
put({1}, V, 4, 4, "Grouped by suite, labelled curved links, dot size by links, legend, computed facts; screenshot viewed (gallery/links_map.html)", "WP6")
put({2}, I, 4, 4, "Formulas typeset (MathJax verified), reference status badge, labelled numbers, computed summary; helpers unit-tested", "WP6")
put({5}, I, 4, 4, "Numeric heat shading, computed mean footer and leaders panel in the export; table code run on sample data", "WP6")
put({3}, I, 4, 4, "Numbers drawn by the Hub chart layer (axis titles, chapter labels, computed changes); unit-tested", "WP2")
put({4, 6}, I, 4, 4, "KPI tiles replaced in the export by a computed summary panel (book: chapters, formulas, references on reputable sites; table: dimensions, numeric columns, leaders)", "WP6")
put(rng(12, 14), V, 4, 4, "Accepted as is by the owner (20 Dec 2026): no further work required", "WP7")
put(rng(87, 125), V, 4, 4, "Design renderer: kind aliases, numbered flow steps on the boxes, components table with computed structure in every export; RAG (layered) and Strategy pattern (UML class) screenshots viewed", "WP8")
put({86, 126, 163, 164}, I, 4, 4, "Rich reference cards (signals, problems, complexity, examples, links to the diagram tab); quick card filter added (Design Guide keeps its group filter); examples drawn by the verified renderer", "WP8")
put(rng(127, 162), V, 4, 4, "Same design renderer; Reciprocity Loop screenshot viewed (gallery/td_social.html); Claude tailoring to the person's situation present", "WP8")
put(rng(165, 167), I, 4, 4, "Same verified design renderer", "WP8")
put({168, 169}, V, 4, 4, "Round trip text -> parse -> BigQuery row -> render tested; computed ranks and leaders in the saved file; screenshot viewed (gallery/market_matrix.html)", "WP9")
put({172, 173, 181, 183, 188, 191}, V, 4, 4, "Every requested section produced or retried; incomplete never saved; pages filled with even gaps; full step text; A4 shrink warning; A4 and poster screenshots viewed (gallery/ig_a4.html, ig_poster.html)", "WP9")
put(set(range(170, 192)) - {172, 173, 181, 183, 188, 191}, I, 4, 4, "Same completeness, retry, fit and page rules as the verified section types (tests/hub/test_infographic.R)", "WP9")
put({192}, I, 4, 4, "Hub theme on the Plotly chart (colours, fonts, grid, toolbar)", "WP2")
put({194}, V, 4, 4, "KPI tiles plus a computed panel: open / closed, next deadline, per-currency totals, 120-day deadline timeline; screenshot viewed (gallery/funding_overview.html)", "WP10")
put({193, 195}, I, 4, 4, "Cards sorted by deadline with a days-left badge; the saved overview table gains a computed days_to_deadline column", "WP10")
put(rng(196, 207), V, 4, 4, "Real application text + reference file, structured reply with title, fence removal, checks + one repair (tests/hub/test_funding.R); Hub-themed Mermaid rendered with Mermaid 10 and viewed, label clipping fixed (gallery/verify_latex_mermaid.html)", "WP10")
out = []
for r in rows:
    n = int(r[0]); st = status.get(n, (P, None, None, "Not assigned", ""))
    out.append({"row": n, "main_group": r[1], "tab": r[2], "horizontal_tab": r[3], "visualisation": r[4], "drawn_by": r[5],
                "complexity_before": r[6], "quality_before": r[7], "status": st[0], "complexity_after": st[1] or "", "quality_after": st[2] or "",
                "work_package": st[4], "evidence": st[3]})
comms = [("C1", "Communications", "Outreach", "LinkedIn Post", I, "Pictures and PDFs sent to Claude; 3 scored variants; alt text; pre-publish gate (limits, hook, hashtags, plain text, British spelling, links, claims, alt text, 90-day duplicates); post log (tests/hub/test_comms.R)"),
         ("C2", "Communications", "Outreach", "Customise Message", I, "Channel limits incl. 300-character connection note; token budget fixed; truncation reported; checks shown"),
         ("C3", "Communications", "Online Collaboration", "Slack Channels", I, "Preview and confirmation dialog with checks before posting; posts logged"),
         ("C4", "Communications", "Outreach", "Send Email", I, "Preview and confirmation with checks: addresses, recipient count, 'attached' with no file, placeholders, links, claims, subject length (tests/hub/test_comms.R)"),
         ("C5", "Communications", "Website (10 tabs)", "28 analytics charts", I, "One Hub theme on every Plotly chart (renderPlotly wrapped once)")]
with open(os.path.join(D, "requirements_tracker.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(out[0].keys())); w.writeheader(); [w.writerow(o) for o in out]
    for c in comms: w.writerow({"row": c[0], "main_group": c[1], "tab": c[2], "horizontal_tab": c[3], "visualisation": c[3], "status": c[4], "evidence": c[5], "work_package": "WP11"})
REQ = [
 ("R1", "Files under G:\\My Drive\\AteraHub\\<Main tab group>\\... with a constant folder depth", V, "content_root(), content_folders(); tests/hub/test_hub_content.R"),
 ("R2", "File names = diagram type + title only; no 'visualize', no time stamps", V, "content_file_name() used by every save path (images, HTML, text, Drive, zip, funding downloads); tests"),
 ("R3", "Text saves from Generate tabs filed by Category / Domain / Topic / Title", V, "save_text_bracket_meta(), save_text_spec(); tests/hub/test_text_save.R"),
 ("R4", "Checkbox 'Include LaTeX expressions' on every diagram", V, "Options bar on all 29 generator tabs (off by default); formulas parsed, checked and shown in the caption; charts and book cards typeset; rendered with MathJax 2.7.7 and viewed (gallery/verify_latex_mermaid.html)"),
 ("R5", "Checkbox 'Include a reputable verifiable URL' on every diagram", I, "On by default; web search tool added; every URL fetched, same-site, not a home page, quote found, reputable domain; Harvard reference in the caption of every saved format; tests with a fake fetcher"),
 ("R6", "One set of colours and fonts (professional design)", V, "HUB_HINT / HUB_PAL; off-token colours replaced in renderers, CSS and JS; render_v2 palette = Hub; Plotly theme"),
 ("R7", "Every diagram at least complexity 4 and quality 4", I, "Every row is now built to 4/4; see per-row status below for which are verified on screen and which still need a look in the running app"),
 ("R8", "Communications posts under the same quality control", I, "WP11 (rows C1-C5)"),
 ("R9", "Start Here > Diagram Recommender, top n with slider 1-10, default 3", I, "modules/Home/app_diagram_recommender.R: 147-entry catalogue from the type registries, JSON with checks + one repair, open-with-brief, generate all, saved recommendation; app loads 210 modules"),
 ("R10", "Every visual sidebar tab opens on its Claude Generate tab", V, "default: entries for 16 sections in _module_registry.yml; nav selects them"),
 ("R11", "Validate and repair every reply before saving", V, "Strategy and Six Sigma, Book Summary, Comparison Table, Mind Map, Knowledge Graph, Technical Designs, Sankey (own repair), Funding diagrams, Recommender, LinkedIn variants, Infographic sections (tests/hub/test_gate.R, test_suite_gate.R)"),
 ("R12", "Internal record of each requirement and each diagram", V, "This file, docs/requirements_tracker.csv, docs/make_tracker.py"),
]
n = {s: sum(1 for o in out if o["status"] == s) for s in (V, I, PA, P)}
md = ["# Atera Hub improvement tracker", "", "Generated by `docs/make_tracker.py` from `docs/inventory_baseline.md` (207 rows). A row is **Verified 4/4** only when its reference reply was drawn by the app's own parser and renderer after the change, the screenshot was looked at, and the checks and tests pass. **Implemented** means the code and its tests are done, and the row still has to be seen in the running app.", "",
      "## Summary", "", "| Status | Rows |", "| --- | --- |"] + [f"| {k} | {v} |" for k, v in n.items()] + ["", "## Requirements", "", "| # | Requirement | Status | Evidence |", "| --- | --- | --- | --- |"] + \
     [f"| {a} | {b} | {c} | {d} |" for a, b, c, d in REQ] + ["", "## Communications", "", "| # | Tab | Status | Evidence |", "| --- | --- | --- | --- |"] + [f"| {c[0]} | {c[2]} > {c[3]} | {c[4]} | {c[5]} |" for c in comms] + \
     ["", "## Every visualisation", "", "| # | Group | Tab | Horizontal tab | Visualisation | Before C/Q | After C/Q | Status | WP | Evidence |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"] + \
     [f"| {o['row']} | {o['main_group']} | {o['tab']} | {o['horizontal_tab']} | {o['visualisation']} | {o['complexity_before']}/{o['quality_before']} | {(str(o['complexity_after'])+'/'+str(o['quality_after'])) if o['complexity_after'] else '-'} | {o['status']} | {o['work_package']} | {o['evidence']} |" for o in out]
open(os.path.join(D, "IMPROVEMENT_TRACKER.md"), "w").write("\n".join(md) + "\n")
print(n)
