# Atera Hub quality work: what changed (Dec 2026)

New files
- R/hub_content.R: design tokens, Content options (LaTeX, sources), source verification, formulas, captions, file names and folders, item scores and evidence, validate-and-repair gate.
- R/hub_charts.R: annotated SVG chart layer (lines, bars, Pareto, histogram, funnel, control chart, scatter + regression, normal, capability), layered multi-parent graph (CRT, CTQ, VoC), pyramid / hierarchy, Hub theme for every Plotly chart.
- R/hub_comms.R: LinkedIn / message quality (vision attachments, scored variants, pre-publish gate, post log).
- R/hub_funding.R: Funding Claude diagrams (real application context, reference file, checks, theme).
- modules/Home/app_diagram_recommender.R: Start Here > Diagram Recommender.
- www/js/hub_visual.js: MathJax typesetting of captions and formulas; form prefill for the recommender.
- tests/hub/*: unit tests, 64 reference replies (fixtures), the render gallery (render_gallery.R) and fixture maker.
- docs/IMPROVEMENT_TRACKER.md, docs/requirements_tracker.csv, docs/make_tracker.py: the record of every requirement and row.

Bugs found and fixed on the way
- DMAIC / DMADV / Five Lean Principles phase chart always failed (sprintf "%d" on a double).
- Decision tree failed when the root has no parent (row names from NA names).
- Six Sigma control chart limits used the overall standard deviation; now MR-bar / 1.128 (Individuals chart), with a run-of-8 check.
- Current Reality Tree kept one parent per node and hung orphans on the first effect; now every link is drawn.
- Histogram bins such as "0-2" were read as 0 and -2.
- Generate-tab text saves landed flat in the Section folder (bracket replies not read).
- Mind map root label was clipped on the left.

Settings to know
- Content options default: LaTeX off, sources on (per tab, above each Generate form).
- Brand voice for posts: <save folder>/_hub_data/brand_voice.txt (optional).
- Post log for the 90-day duplicate check: <save folder>/_hub_data/posts_log.json.

## Second round (20 Dec 2026): the remaining requirements
- Send Email: preview and confirmation with checks (addresses, recipient count, "attached" with nothing attached, leftover placeholders, links, claims, subject length).
- Message Hierarchy drawn as a pyramid-principle layout with computed balance.
- Links Map grouped by suite, with labelled links, a legend and computed facts.
- Knowledge Graph (D3 and Cytoscape): no overlapping labels by default, Hub palette. The Cytoscape start-up "untangle", which stretched graphs into a chain, is removed.
- Sankey: Hub colours per column; computed totals, largest flows, destinations and a conservation check.
- Book cards: formulas typeset, reference status, labelled numbers, computed summary. Comparison tables: heat shading, mean footer, leaders panel.
- Infographic: pages filled with even gaps instead of an empty band, step text no longer cut off, warning when a page is shrunk below 80%. Fixed the comparison-section completeness check.
- Market Matrix: save round trip tested; ranks and leaders in the saved file.
- Funding overview: days-left badges, soonest deadline first, computed summary with a 120-day deadline timeline, per-currency totals, a days-left column in the exported table.
- Card filter on the Algorithm handbook and the Top 36 overview.
- Quality gate (parse, check, one repair) on Book Summary, Comparison Table, Mind Map, Knowledge Graph and Technical Designs.
- Mermaid (funding diagrams): labels were clipped because the text sat in a monospace <pre>. Now SVG labels in Arial.
- Verified with local MathJax 2.7.7 and Mermaid 10: tests/hub/gallery/verify_latex_mermaid.html.
