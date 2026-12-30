# R/app_extras.R
# App-wide extras (same as the Android app's lib/ui/app_extras.dart + lib/core/version.dart): the version and its
# "What's new" note (shown once after an update), Search over every tab (magnifier in the top bar), the recent tabs of
# this session, and the plain-text Today summary (Today page "Save", weekly summary email).
# The Android app's App Lock is phone-only (the phone's screen lock); this app has only the Audit list.

APP_VERSION <- "1.4.86"
# 1.4.67: the app's own scripts are asked for as "js/x.js?v=<version>", so a browser never keeps running an older copy
# after an update (it did: a 1.4.66 save still took the 1.4.65 low-resolution picture).
hub_v <- function(src) if (grepl("^https?:", src)) src else paste0(src, "?v=", if (exists("APP_VERSION")) APP_VERSION else "0")

WHATS_NEW <- list(
  "1.4.86" = c("PDF quicker again: the drawing is taken once (page 1 is cut from the same picture as the PNG); only the text after it is laid out again, at a readable size.",
               "PDF page 1: the drawing whole, then the next section right under it after a small gap (no empty half page); the rest continues on the next pages.",
               "A drawing is no longer squeezed to A4 width before it is saved: it keeps its own width.",
               "LaTeX formulas: a tailored Social Dynamics design with your own title lost its formulas and sources (they were stored under Claude's title). Fixed.",
               "LaTeX formulas ticked and the visual has none (a built-in design): ONE quick call adds the formulas only, in seconds, without a web search. Save waits for it (at most 90 s)."),
  "1.4.85" = c("Saved PDFs never cut a drawing in half or into side-by-side parts. Page 1 holds the drawing whole (with its title and summary), shrunk to fit the page; the tables, explanation, formulas and sources follow on the next pages at a readable size (8 pt or more).",
               "LaTeX formulas ticked: a visual that has no formulas (a built-in design, or a reply without them) now gets them by itself, with checked sources and the explanation (one Claude call, once per visual). Save waits for them, so every saved file carries the formulas.",
               "Tables in saved files no longer split a word over two lines.",
               "The Android app 1.4.76 also puts a drawing whole on one PDF page."),
  "1.4.84" = c("Saved PDFs are readable again: a page with formulas (SIPOC and others) was saved about 2,200 px wide and shrunk onto one A4 page, with text at about 3 to 4 pt. Formulas no longer count as wide drawings.",
               "The page is now laid out at the width where its small text prints at 8 pt or more on A4 (about 775 px for 11.5 px text), and continues on the next pages. The PNG uses the same layout.",
               "The PDF's text size is worked out from the page itself, not from its explanation box."),
  "1.4.83" = c("CollaborationPlanning screens warn when your email is not set (API Settings > Google Data & Drive > Google Drive, 'Shared by', or a Titan sign-in), so nothing is saved under the default address.",
               "Collaborators > 'Let ... sign in as a partner' records when the access ends (180 days by default) in the notes, the same as the Android app.",
               "The Android app 1.4.75 has the same."),
  "1.4.82" = c("Go/no-go tree: 'Save on the opportunity' now saves the insight (it saved nothing before: its table was missing). The evidence score of Opportunities and the Portfolio map now reads learning cards, insights and POCs. New shared tables: cp_insights, cp_learning_cards, cp_pocs.",
               "Work packages, RACI, Risk register, Budget by partner and Milestones list only opportunities at stage Decide or later, as 1.4.76 said (only Work packages did).",
               "Business Execution > Grant Applications: changing the stage of an application keeps its amount requested.",
               "The Android app 1.4.74 has the same features (except the PC-only ones: Windows scheduled job, Debug Console)."),
  "1.4.81" = c("Every tab that makes pictures: Number of URLs, LaTeX formulas and Source URL moved into the box with Include animation and Default speed, right above the Generate buttons, on their own row ('Sources and formulas'). Mind Maps & Knowledge Graphs: the row follows the kind you pick.",
    "Fix: Goals, Monthly/Weekly Plans, Personal Development and a few other tabs could stop the page (grey screen) when opened before their lists reached the app. Made safe in 7 places.",
    "No more turning circle while a picture is generated (Strategy, Six Sigma, Mind Maps, Knowledge Graphs, Sankey, Technical Designs, Canvases, Recommenders ...): the progress bar 'Generating visualisation: <tab>' shows each step instead."),
  "1.4.80" = c("Technical Designs: one list per choice. Generate a new design shows only the Design list; the drawing layout is picked from the design and shown as 'Drawn as: ...' (no second list pulling another way). Reference design shows only the architecture forms; AI use case only the use cases.",
    "Saved PDFs: text is never smaller than 8 pt. A drawing too wide for that on one A4 width (architectures, wide strategy and Six Sigma drawings) is split into side-by-side parts ('Part 1 of 3, left to right'), each at full A4 width and continued down the pages. The PNG and HTML keep the whole drawing in one piece."),
  "1.4.79" = c("Technical Designs: one 'Start from' choice - generate a new design, open a ready-made AI use case, or open the reference design of an architecture form. Only that choice's controls are shown, there is one Open button, and the page moves to the drawn diagram so you can see it opened.",
    "Saved pictures and PDFs (Six Sigma, Strategy and every page saved as a picture) are laid out at an A4 page width instead of the screen width: the text prints at about 9 pt instead of 4 pt, and the PDF continues on the next A4 page instead of shrinking everything onto one."),
  "1.4.78" = c("Fix: after Goals was opened, every tab opened anywhere made Goals (and Personal Development, Monthly/Weekly plans, Business Execution) re-read all their BigQuery tables - 12 queries, about 13 s of a frozen app each time. That froze the Debug Console, the website charts and the sidebar lights. A tab now reacts only to its own opening.",
    "Fix: the Debug Console stayed empty when the app was started a second time in the same R session (stopping the first run left the log capture detached). It is now re-attached at start.",
    "API Connections box: a new 'Other connections' part (opens by itself when one needs attention): Google Analytics (live or DEMO), the Knowledge and Plans & Health BigQuery sign-ins, and CollaborationPlanning."),
  "1.4.77" = c("Fix: since 1.4.74 tabs showed but did nothing on the owner's PC (no tables loaded, Debug Console empty, Strategic Analysis lists empty, OpenAI/Titan never signed in). A tab's work started only when R heard the sidebar change, and on that PC the sidebar's signal does not reach R. The page now tells R which section is on screen, on every click and once a second, so tabs start however they are opened.",
    "BigQuery light: green only after a table has really been read (with the table, rows and time); amber when signed in but nothing read yet; red with BigQuery's own message when a read fails. Every read and every failure is written to the console and the Debug Console.",
    "Knowledge tabs: their table is loaded once their screens are running, so the lists fill. The console says which section opened and how many tabs run.",
    "Browse Planned Programmes: one tidy toolbar (actions left, filters right) and the save bar full width."),
  "1.4.76" = c("Funding & Projects now has the CollaborationPlanning screens (30), working on the same BigQuery tables (cp_...) as the external team's CollaborationPlanning app (0.8.0), so both apps see the same programmes, projects and work.",
    "Funding: Find & Add: Shared live search, add entry, bulk import, programmes list and charts. Funding: Review: eligibility, team scoring and ranking, go / no-go, opportunities, portfolio map, win rate.",
    "Business Execution: decisions, decision log, meet-by-exception, funding rounds, gate reviews, outcomes. Gantt Tasks: work packages (with a starter plan), RACI, risks, budget, milestones, weekly updates. Contacts & Email: organisations, collaborators, consortium, partner match, agreements, IP register.",
    "Work packages, RACI, risks, budget and milestones list only opportunities at stage Decide or later (a project starts once you decide to bid). Rows are stored by project, as CollaborationPlanning 0.8.0 does; new tables: cp_access, cp_view_log, cp_gate_reviews, cp_funding_rounds, cp_organisations, cp_agreements, cp_ip_register, cp_programme_extra.",
    "Not included: the partner-portal screens (invitations, requests, my deal, my documents, partner access); external partners keep using the CollaborationPlanning app."),
  "1.4.75" = c("Fix: in 1.4.74 every tab could stay on 'Opening ...'. A section's screens were made by the app when it was opened, and right after start-up the app is busy connecting Claude and BigQuery, so every tab waited. Now the screens of every tab are prepared once (kept on disk until the app is updated) and are already in the page: a tab shows at once, even while the app is busy, and its data and buttons start as soon as the app is free.",
    "The first start after an update takes a little longer while the screens are prepared; the next starts load them from the save folder (_hub_data/ui_cache.rds)."),
  "1.4.74" = c("Much faster start: the app opens in about a second. It used to build every screen of every tab group (229 tabs, a 3.8 MB page) before showing anything; now only Start Here is built, and each section builds the first time you open it, then stays built. Tables still load only when their tab group is opened; only Claude and BigQuery connect at start-up.",
    "Annual Goals: a matrix of the 12 official objectives against the 20 areas, grouped by category, with the objectives per area at the bottom (red = not covered yet, orange = over-used), and a statistics box: links, areas covered, over-used areas, balance, objectives per area by category and areas per objective.",
    "Monthly Plans: a month calendar (Monday to Sunday) with the month's plans on top, each week's plans over its week and the linked day plans, workouts, trips, events and commitments on their day, coloured by the annual objective they serve; and the month in numbers below.",
    "Weekly Plans: a week calendar, Monday to Sunday, with the same colours, and the week in numbers below.",
    "Not yet on the phone."),
  "1.4.73" = c("Personal Development: Intelligence is now Intelligence & Judgement, with research on judgement (debiasing training of under an hour improved forecasting accuracy by 6 to 11% in the Good Judgment Project), a decision journal and base rates among the practices, and decisions reviewed as a measure. Goals and subcategories already linked to Intelligence keep their link.",
    "Not yet on the phone (Android 1.4.73 has the 16 areas of PC 1.4.70)."),
  "1.4.72" = c("New: Funding & Projects > Business Execution, one place to run the business. Dashboard: targets against actual (paced by the days gone: green, amber, red), the website from GA4, LinkedIn and e-mail this month, what is waiting for you, the grant pipeline and deadlines, and the year's business objectives.",
    "Targets are set by hand: what, how much, per month, quarter or year, and where the actual comes from (GA4 sessions, users, key events or enquiries; LinkedIn posts; e-mails sent; grants submitted or won; or a number you enter). A target can serve one of the 12 objectives.",
    "Posts & E-mails: a weekly content calendar for LinkedIn posts and e-mails, drafted by hand or a week at a time with Claude. Each item has a time and a mode: Confirm waits on the Dashboard for you to press Send; Auto goes out by itself when due, in business hours only. Nothing is ever sent twice.",
    "E-mail Sequences: steps (day 0, 3, 7 ...) with {first_name} and {company}; enrol contacts and each step is scheduled in business hours; Stop cancels the rest when someone replies.",
    "Grant Applications: the pipeline (Found to Successful), each competition's questions and word limits from its brief, a live word count, an answer library to reuse your best answers, and a Claude assessor check against the brief.",
    "Automation: business hours (Mon-Fri 09:00-18:00 to start), the default mode, the in-app runner (every 5 minutes while the app is open) and the command for Windows Task Scheduler so auto items also go out with the app closed (tools/hub_jobs.R).",
    "Stored in BigQuery (business_strategy dataset) in six new tables: biz_targets, biz_actuals, biz_queue, biz_sequences, biz_grant_applications, biz_grant_answers. Existing tables are not changed.",
    "Not yet on the phone (Android 1.4.73)."),
  "1.4.71" = c("Personal Development now has 20 areas in 5 categories. Body & Health: Physical, Health, Rest & Nutrition, Appearance. Mind & Inner Life: Meditation, Self-worth, Spirituality, Character & values. Intellect & Growth: Intelligence, Learning, Creativity, Strategic travel. Relationships: Love, Family, Social, Communication. Work, Wealth & Impact: Professional, Economic, Leadership & Influence, Focus & Efficiency. The new areas come with research, practices, measures, an example goal and sources.",
    "Annual Goals has a new panel, Objectives and personal development: how many of the 12 official objectives are defined, whether each serves an area, and which of the 20 areas are covered, with a tick per objective and per area, a card per category and a clear 'Fully covered' when nothing is missing.",
    "The areas of an objective are picked from 5 coloured category cards; an objective can serve several areas and an area can be served by several objectives. After 31 January they change through an annex, as before.",
    "Removed areas keep your links: Mental now counts as Meditation and Intellectual as Learning (goals and subcategories).",
    "Not yet on the phone (Android 1.4.73 has the 16 areas of PC 1.4.70)."),
  "1.4.70" = c("New: Health Tracker > Personal Development. 16 areas to grow in: physical, health, mental, intellectual, intelligence, learning, communication, social, professional, economic, appearance, spirituality, creativity, influence, love and self-worth. Each area has what it covers, what the research shows (with the numbers and sources), practices that work, how to measure progress and an example annual goal.",
    "Annual goals and areas reinforce each other: tick the areas a goal serves in Annual Goals, or link goals to an area in Personal Development. A year has at most 12 official goals, each serving at least one area, and a coverage line shows which of the 16 areas no official goal serves yet. After 31 January the areas of an official goal change only through an annex.",
    "Your own subcategories under each area (e.g. Physical: Strength, Running). Only the areas map to annual goals; subcategories can be picked on monthly and weekly plans, and the goals tree shows them.",
    "Stored in BigQuery in the same dataset, in three new tables: goal_dev_areas, goal_dev_subareas and goal_plan_subareas. The goals tables you already have are not changed.",
    "Not yet on the phone (Android 1.4.72): Personal Development, the areas on goals and the subcategories."),
  "1.4.69" = c("New: Plans & Calendar > Goals, with three tabs: Annual Goals, Monthly Plans and Weekly Plans (2027 is shown first).",
    "Annual Goals: official goals can be added and changed until 31 January; after that their words are fixed and every change, and a new status, is added as a numbered annex. Unofficial goals can be added and changed at any time. A tree shows how every annual goal breaks down into monthly and weekly plans.",
    "Every monthly plan must serve at least one annual goal, and every weekly plan at least one monthly plan of a month the week touches, so each week builds the month and each month builds the year.",
    "Plan the Day (Generate Schedule, Add Entry), Workouts (Generate Workout, Add Entry), Travel Planning, Events (Scan Events, Bulk Import) and Commitments have an optional box 'Link ... to my goals'. Picking a weekly plan brings its monthly plans and annual goals. The Weekly Plans tab lists what is linked to the week.",
    "Stored in BigQuery next to the planning tables (same dataset): goals_annual, goal_annexes, goals_monthly, goals_weekly and goal_links. They are created the first time they are needed. Each save adds a new version, so the history of every goal is kept.",
    "Not yet on the phone (Android): the Goals tabs and the link boxes."),
  "1.4.68" = c("Technical Designs > ML / GenAI: 20 AI use-case architectures to open with no API call (16 popular AI use cases and 4 ML system case studies, each redrawn from public sources: coding agents, IT operations, customer support, sales, marketing, search, research, analytics, document processing, legal, clinical notes, forecasting, tutoring, creative, workflow, productivity; banking, social feed, quant trading, self-driving). Pick one under 'AI use-case architectures' and press 'Open use case'. Each has its boxes, every arrow, steps with why, layers, design decisions, risks and sources, and saves like any design (Save bar, Save to BigQuery, Save, draw & export).",
    "Arrows show what they carry, in the Advanced drawings too: data (solid, colour of its zone), control (dashed), event (dotted) and feedback (dash-dot). A key under the drawing lists the kinds that appear.",
    "Two new sections in a design: 'Data architecture by layer' (layer, components, data, why) and 'Design decisions'. Generate asks Claude for them in the same single call. An Advanced design without them gets the layer table built by the app from its zones and arrows, and says so.",
    "Animation: every scene has a second line saying why, and stays on screen long enough to read both lines. A reference design's steps now light the zone they talk about.",
    "Reference designs: boxes are listed under the zone they are drawn in (they sometimes named a neighbouring zone).",
    "Saving: the 'Picture (PNG, JPG, TIFF, GIF): W x H pixels.' note is now shown on the PC too, plus the GIF's own size when the 24-million-pixel limit made it smaller. The Website Analytics pages load their scripts with the version, like every other page.",
    "Not yet on the phone (Android 1.4.71): the arrow kinds and key, the corrected reference zones, the layer and decision sections, the why lines and the 20 use cases. The phone also needs to skip @layer and @decision blocks it does not know (today it joins them to the line before)."),
  "1.4.67" = c("Saved pictures are sharp at last (PNG, JPG, TIFF, GIF and the pages of the PDF and PowerPoint files) in every tab: 1.4.66 was not enough, and a browser could even keep using the older save code. The picture is now taken with 4 pixels for each unit of the drawing (5 at High quality), and the rest of the page at 4 x (5 x) instead of 3 x.",
    "A drawing shown smaller than its own size in a narrow card is laid out at its own size in the saved copy (up to 2,200 px wide), so the page gets shorter and the words larger. Example: a heap design saved from an 800 px card went from 2,370 to 4,967 px wide.",
    "The picture budget is 120 million pixels (160 at High); a computer that cannot hold that makes the files from a smaller copy instead of failing. GIFs are kept to 24 million pixels.",
    "After an update the browser always loads the new scripts (their addresses carry the version)."),
  "1.4.66" = c("Saved pictures are much sharper: PNG, JPG, TIFF, GIF and the pages of the PDF and PowerPoint files. A wide drawing (an advanced architecture, a long timeline, a wide chart) shown shrunk in its card is now captured with 3 pixels for each unit of its own size (4 at High quality) instead of 3 times the card, so its words stay crisp when you zoom in or print. Charts, single drawings, Cytoscape graphs and the Diet / Exercise charts are made at higher resolution too, and the footer strip is twice as sharp.",
    "If this computer cannot hold a picture that large in memory, the files are made from a smaller copy instead of failing, and the save message says so."),
  "1.4.65" = c("Advanced architectures: frames and shapes with no outline no longer carry a broken outline colour in the drawing and in the saved HTML, SVG, PDF and PNG files (a Play step number was written where the colour goes). Links with no label are read correctly too.",
    "Boxes that fill only after a button press now say what will appear in them (as on the phone): Parsed Data Preview and Validation Results in every Bulk Import tab, Rendered Diagram and Rendered Sankey in the Visualizations tabs, Chapter-by-Chapter Breakdown, and the Recommended Tools / Frameworks lists."),
  "1.4.64" = c("After a save, 'Open the folder' appears once, in the 'Files saved: <folder>' line just above the drawing, in every tab. The copy in the Save bar's message is gone."),
  "1.4.63" = c("Save, draw & export (and every PDF, PowerPoint and page cut in the app): pictures are no longer decoded with ImageMagick's raw export, which some Windows builds refuse ('Unsupported raw format: rgb / rgba'). When it is refused the app reads the picture through a PPM file instead, so the save never stops at step 3 for this reason.", "Technical Designs: the LaTeX formulas, verified sources and explanation of a generated design are kept with the title the design is shown and saved with (the Title box replaced Claude's title, so they were not found and the footer showed none)."),
  "1.4.62" = c("Technical Designs, advanced architectures: Play on the drawing tells the story in the order of its form (pipeline stage by stage, layer stack from the sources up, cycle round its ring, sequence message by message, decision tree level by level, timeline phase by phase), with a caption per step and dots running along the arrows; it works in the app and in the saved HTML file.", "Save: the PDF page cutting no longer stops the save with 'Unsupported raw format: rgb' (some ImageMagick builds); the picture is converted to 8-bit sRGB first, and the cut simply skips the gap search if that still fails."),
  "1.4.61" = c("Technical Designs: new choice 'Advanced architecture' in every Generate tab, next to the original drawing. 14 forms (pipeline, layer stack, cycle, hub and spoke, sequence, state machine, decision tree, timeline, two-party exchange, funnel, matrix, spatial scene, algorithm, detailed swimlane), 30-80 boxes each, plus a ready-made reference design for every form that opens without an API call. The original designs are unchanged and stay the default. Saved in the same BigQuery table (no new column) and in every file format; the SVG of an advanced design is a real vector file."),
  "1.4.60" = c("Play on the redrawn diagrams of 1.4.59 (BCG, GE-McKinsey, TOWS, Lean Canvas, House of Quality, Gage R&R, FMEA, 5S, Seven Wastes, Balanced Scorecard ...): Play now shows each drawing's own parts in its own order with a caption each. Before, it used the older recipe for that type, which found nothing to show in the new drawing."),
  "1.4.59" = c("Every diagram rated Q3 or below redrawn to look like the real one (Claude's instructions ask for the data the real diagram needs; the app draws it and works out every number). Strategy: BCG (bubbles on log share x growth), GE-McKinsey (3 x 3 with bubbles and share slices), TOWS (factor lists round the strategy cells), Lean Canvas (Maurya's layout), Frame-Diagnose-Choose-Act (a loop), Technology Adoption (Rogers' bell curve with the chasm), Trend to Commoditization (curve with stage bands), Economic Profit Mobility (power curve with mobility odds), Kano (real curves), Strategy Diamond, Pyramid Principle (Minto box hierarchy).",
               "Six Sigma: House of Quality (the full house: roof, importance, 9/3/1, competitors, targets, priority), Gage R&R (AIAG study from the raw readings, six charts, %GRR and ndc), FMEA (full worksheet with action priority), SMED (before / after changeover timelines), Chaku-Chaku (U-cell and operator loop), Spaghetti (path over a floor plan), Check Sheet (tally marks), 5S, Seven Wastes and Five Lean Principles (wheels and cycle), Poka-Yoke (Shingo's classification), Cost of Quality, Voice of the Customer (translation tree), Balanced Scorecard (Kaplan & Norton layout).",
               "Technical Designs: architecture lanes ordered to cut crossing lines, long flows routed round the boxes, larger text; class diagrams in UML order (client, interfaces, concrete classes); algorithm designs get a worked example drawn as the data itself (array cells and pointers, sliding window, tree, graph, grid, linked list, intervals), step by step.",
               "Infographic Studio: the region map is a real world map shaded by value; timelines are always in date order. Mind maps shown as a network keep their radial tree shape. Diagrams saved earlier still draw (with the earlier drawing when their rows are in the older format).",
               "Funding & Projects diagrams: Claude is told the standard form of each kind (flowchart symbols, a Gantt chart for timelines, C4-style architecture, governance chart ...).",
               "Quality index updated: every Strategy and Six Sigma type is now Q4 or Q5; Technical Designs ML, Data and Software patterns Q5."),
  "1.4.58" = c("Quality index in every diagram drop-down: each diagram type now ends with -Q1 to -Q5 (1 = poor resemblance to the real diagram, 5 = near-perfect), e.g. 'House of Quality (QFD) -Q1'. Shown in Generate, Add Single, Visualise/Browse lists, Recommender results, Technical Designs, Social Dynamics, Infographic block types, Funding diagram types, Canvases and Mind Maps & Knowledge Graphs. Display text only: prompts, file names, folders, BigQuery rows and saved selections are unchanged. Ratings come from an audit of a sample drawing of every type (R/hub_quality.R holds the rating and the reason of each)."),
  "1.4.57" = c("Infographic Studio: the save area has the standard look - the 'Look of the visual and of the saved files' and 'Save visualisation' bars of every other visual - and the infographic's own slide formats (PowerPoint per slide, 2 x A5 on A4, animated GIF ...) in a folded part 'Slide decks and other infographic formats' in the same style."),
  "1.4.56" = c("Every saved PDF page is A4 portrait by default (or the page size you pick, always portrait), in every tab: diagrams, tables, canvases, Word files. The diagram fills the page width, starts at the top, is centred, and what does not fit continues on the next page - nothing is shrunk onto one page.",
               "The saved picture is as wide as the drawing, not as wide as your screen: a fixed-size drawing (Market Matrix and others) is no longer saved with an empty right half, and empty margins around the content are cut off before the PNG and PDF are made."),
  "1.4.55" = c("Every setup box (Design group, File under, Content options and model) is open when the app loads.",
               "Footer of every saved page: the Atera Analytics logo, your stylised name and page numbers are ON unless you untick them, in every tab of every group. Your choice is now kept by the app (_hub_data/look_settings.json), so a new browser window or the external browser uses it too - before, opening the app in another browser started with no logo and no name.",
               "Buttons: row 1 = Generate with the 'API calls this request' count and Stop; row 2, right below = Re-Parse & Draw, Preview & Save to BigQuery and Save, draw & export (and the other buttons of that tab)."),
  "1.4.54" = c("Next to the Generate button of every tab that calls Claude or ChatGPT, in every main tab group: 'API calls this request: N' and a red Stop button. The count starts at 0 on every press and turns red above 1. Stop ends the running request within about a second; nothing is saved and the box says 'stopped by you'.",
               "Market Matrix and Infographic Studio: the 'Max web searches' control is gone. Searches and sources follow only the Number of URLs slider, for the whole matrix / infographic."),
  "1.4.53" = c("ONE API call per diagram, in every tab (Claude or ChatGPT). The app refuses a second call in the same button press, whatever asks for it (Debug Console: 'second API call in the same action refused'). A new call happens only when you press a button again (Generate, Continue generation, Name Branches Again, Find sources).",
               "No automatic follow-up calls any more: no second request for missing sources, explanation or formulas, no automatic repair, no automatic shortening of long texts, no automatic continuation. The app checks the reply itself and tells you what is missing or too long, so you decide.",
               "Number of URLs: 1 to 8, default 1, for the WHOLE diagram. Only that many sources are kept and checked. Web searches per call: at most Number of URLs + 1.",
               "Market Matrix and Infographic Studio: one request writes the whole matrix / infographic, with the Number of URLs sources for all of it (never per cell, column or section). Cells or items no source supports are marked judgment. Matrix branch names are made by the app (no call).",
               "Diagram Generator with ChatGPT: the sources and explanation come in the same ChatGPT reply; Claude is no longer called for them."),
  "1.4.52" = c("'Open the folder' opens the folder again: on Windows it is opened by the Windows shell, the same as double-clicking it (folder names with '&', spaces and the Google Drive letter work). The Debug Console shows \"'Open the folder' pressed\" and \"opened the folder\".",
               "After a save, 'Open the folder' and where the files went stay in the visual's own box, just above the drawing (never in the saved files). The completion message in the corner closes after 5 seconds; a message that a step stopped stays until closed.",
               "Every tab that makes visual content with Claude or ChatGPT shows a progress bar, 'Generating visualisation: <tab>', with the current step under it (sending, researching, streaming, sources, shortening). It replaces the turning circle of Strategy, Six Sigma, Mind Maps, Knowledge Graph, Sankey, Tables, Books and Consulting. Infographic Studio and Market Matrix keep their own bar."),
  "1.4.51" = c("Title field added where it was missing: Infographic Studio ('Infographic title'), Market Matrix ('Matrix title'), Diagram Generator and Claude Diagrams ('Diagram title'). The Editing Tool is told to use it word for word, and the app sets it as the title of the drawing, the saved row and the file names. Left empty, the Editing Tool writes one as before."),
  "1.4.50" = c("Save, draw & export: one message only, in the corner, with 'Open the folder'; it closes when you click that button. The box in the middle of the screen is gone.",
               "Mind map: a cross-link between two nodes on the same level is a curve on the left, not a straight vertical line through every node between them."),
  "1.4.49" = c("Mind Maps & Knowledge Graphs: the saved HTML, PDF and PNG go to Knowledge & Library / Mind Maps & Knowledge Graphs / Category / Domain / Topic again (1.4.46-1.4.48 put them in an 'Other' folder).",
               "No false 'The answer is still unfinished' message after the word-limit check: a complete answer stays complete when its texts are shortened.",
               "Save, draw & export: when it ends, a box in the middle of the screen says what was saved to BigQuery, where the files went, and has the 'Open the folder' button.",
               "Mind map Play: the whole map starts closed on its central idea; each node opens in order, branch by branch from top to bottom; a dot runs down each branch line and the node it reaches appears. Cross-links come last. The same in the saved HTML.",
               "Mind map View: the map uses the full width; the Selected Node box is below it, folded (click its header to open it)."),
  "1.4.48" = c("PDF, PNG, PowerPoint and every other picture never show the Play / Speed bar or 'Animation available' any more - only the HTML has them.",
               "Length limits are hard limits: the app counts every value Claude returns (words per node, cell, description ...) and sends anything too long back to be shortened, before it reaches the text box. Strategy and Six Sigma diagrams are also drawn once in memory: any text that would not fit its place goes back to Claude the same way.",
               "Mind maps: each leaf shows its whole text (no '...' cut); the tree makes room for it.",
               "Mind Maps & Knowledge Graphs: Include animation and Default speed are in each Generate box, above the buttons.",
               "Comparison Tables, Book Summaries and Business Consulting: the File-under drop-downs sit side by side in one row.",
               "Diagram Generator and Claude Diagrams: the Look and Save panels have the aligned label column; the Strategy Canvases' review boxes match the rest."),
  "1.4.47" = c("One layout for every tab that makes visual content (Knowledge & Library, Strategy & Analysis, Technical Designs, Funding & Projects, Start Here > Diagram Recommender): boxes you can fold away, always in the same order - Setup (group / type, File under, Content options and model), Generate (request, options, animation, buttons), Generated data, the visual (Look, Save visualisation, the visual, Save text folded), Saved items, and More (folded).",
               "Each box header shows what is chosen inside it, so a folded box still tells you its settings.",
               "New Saved items box in Strategic Analysis, Six Sigma, Sankey, Mind Maps, Knowledge Graphs, Comparison Tables and Book Summaries: pick a saved item and 'Show in Visualise' draws it there.",
               "Funding & Projects > Diagram Generator: choose ChatGPT or Claude. The Model list follows the choice (ChatGPT: GPT-6.2 Sol by default, also GPT-6.3 Astra, GPT-6.1 Terra, GPT-6 Luna; Claude: Sonnet 5.5 by default).",
               "Mind Maps & Knowledge Graphs: the Content options and animation shown on the page are now used by the tabs inside (they were ignored before).",
               "Technical Designs: files from the merged tabs are saved in their Technical Designs folders again (1.4.46 put them under 'Other').",
               "Market Matrix and Infographic Studio: the Evidence table and the Facts are open under the visual and can be folded."),
  "1.4.46" = c("Technical Designs > Architectures & Patterns: ML / GenAI, Data Processing and Software Patterns are now one tab, 'Select, Generate and Visualise'. Pick the Design Group first; the Design drop-down then lists that group's designs.",
               "Technical Designs > Social Dynamics: Influencing, Romantic, Business, Investors and Collaborators are now one tab, the same way (Design Group, then Algorithm).",
               "Technical Designs start on Sonnet 5.5 (was Opus 5.5). The Model drop-down still offers every model.",
               "Technical Designs: a Title box, as in Strategic Analysis. The title names the saved files, so several designs can sit in one topic folder, and it is stored in the table's title column.",
               "Saved HTML: the Play + Speed bar is written into the file itself, so it shows in every browser (Chrome, Edge, Firefox, Opera).",
               "Diagrams: no text runs past the bottom of a drawing any more (the feedback loop's bottom label was cut off and the block below overlapped it) - on screen, in HTML, PDF and PNG."),
  "1.4.45" = c("Record video in every visualisation: tick 'Record video' on the Play bar, choose the speed, press Play. The animation is recorded and saved as an MP4 in the same folder as the HTML, PDF and PNG, with an 'Open the folder' button.",
               "Technical Designs: one set of controls (Play, Speed, Record video, video shape). The Flow section now lists the steps only, without its own Play / Reset / Speed.",
               "Technical Designs: the PDF, PNG and other pictures are fully static - no Animation section and no 'Hover a box' hint. The saved HTML has only the Play + Speed bar on the diagram, like Strategy and Six Sigma.",
               "Saving to Google Drive: an 'Open the folder' button opens that Drive folder in the browser.",
               "PowerPoint: every slide starts at the top, centred left to right."),
  "1.4.44" = c("Saved HTML pages: a diagram with a scores table (such as the McKinsey 7S) is centred again and fits the screen. The page had been made as wide as all its cards in one row, so the drawing sat to the right and the cards ran off the page.",
               "Saved HTML pages: the Column width slider now goes from 5 to 400 characters.",
               "PDF of a table diagram (such as FMEA): the explanation, formulas and sources now follow the table. They were left out. PowerPoint of such a diagram is now the whole visual, so they are in it too.",
               "PDF of a table diagram: the 'Animation available / Play' line is no longer printed above the table, and page numbers run on to the formulas page.",
               "Number of URLs: a slider (1 to 10, default 2) next to the source box. Claude is asked for exactly that many sources; if fewer pass the app's check, the app asks again for the rest (up to twice).",
               "LaTeX: when 'Include LaTeX expressions' is ticked, formulas are now required. If the reply has none, the app asks Claude again for them. 'Find verified sources, formulas and explanation' under a diagram adds them to older diagrams.",
               "Charts and infographic pages are centred in their card (some sat to the left).",
               "PNG, PDF and PowerPoint: the right side of centred drawings (such as the McKinsey 7S and the Current Reality Tree) is no longer cut off.",
               "PDF and PowerPoint: the content always fills the full width of the page or slide; what does not fit continues on the next page, cut between blocks. Nothing is shrunk to squeeze onto one page.",
               "Diagrams saved before 1.4.43 are drawn without 'Title:' and without source marks such as (S1) on titles and column headings."),
  "1.4.43" = c("PDF and PowerPoint pages are cut between blocks, so a boxed block such as Formulas is no longer split.", "A saved HTML page carries its icons, so the icon before a heading is no longer blank.", "No source marks on titles, column headings or axis labels.", "A title typed as \"Title: My chart\" is read as \"My chart\"."),
  "1.4.42" = c("Fixed: the source URL, explanation and LaTeX options were silently left out of the request when the app thought you were still on the Start page. It now uses the tab that is making the request.", "Save, draw & export waits up to 2 minutes and saves a drawing that is on screen."),
  "1.4.41" = c("Sources: when the first reply had no readable content, the second request went out without the web search, the sources and the explanation, so a diagram could come out with figures from memory and no link. It now asks again with all of them, and content written before the last search is no longer lost.", "A diagram with no stored source now always says so under the drawing.", "Scatter plot: each item has one card, not two."),
  "1.4.40" = c("Open the folder: when a save to the folder has finished and the files are checked on disk, a button opens Windows File Explorer in the right folder with the saved file selected. It is under every Save bar (Visualise tabs, texts and tables) and in the message at the end of Save, draw & export.", "Strategy Canvases: Save, draw & export no longer says the files were saved when they were not."),
  "1.4.39" = c("Fixed: the app could stop at start with \"cannot change value of locked binding for 'debug_log_buffer'\" when it was run again in an R session that had already run it."),
  "1.4.38" = c("Sources: with the source box ticked, every diagram now carries verified links. The app opens each page and checks the quote; if none passes it asks Claude again, up to twice, and if there is still none it says so under the diagram and in a notice instead of saying nothing.", "Explanation: every new diagram carries what it shows, how to read it, key takeaways, what to do with it and its limits, on screen and in the saved files.", "Include animation and its speed are now directly above every Generate button.", "Diagrams made before this version: press 'Find verified sources and explanation' under the drawing.", "Start Here > Diagram Directory: all 182 diagrams, where each one is made, how it animates and its last quality check.", "Scatter plot redrawn: named points, readable axes, one point per item you ask for. Five Forces, McKinsey 7S, Chaku-Chaku and others no longer drop text.", "Success messages are green with black text; red is only for errors. 'Saved' is shown only after the files are checked on disk."),
  "1.4.37" = c("Every diagram now animates properly (no curtain): all 75 Strategy and Six Sigma diagrams, every Hub chart, all infographic layouts, the decision questions wheel, Sankey flows and mind map branches. Charts: bars grow, lines draw with their points, limits and zones appear, the deciding cells are marked. Tables: row by row in meaning order. Panels: in the framework's own order. Infographics: section by section, items one by one.", "Generate tab (Strategy and Six Sigma): Include animation and a default speed sit under Generate. The choice is saved with the diagram in BigQuery (new column anim_spec, added automatically) so the Visualise tab knows whether to offer Play and at what speed. Diagrams saved before keep Play available.", "The Play bar stays at the top of the screen while a long diagram plays and the page follows the current step."),
  "1.4.36" = c("Spider chart, Venn diagram, Experience curve and Marketing mix have a Play bar again: they animate step by step (profiles, sets, lines) with captions. They had lost their animation when the curtain effect was removed in 1.4.34."),
  "1.4.35" = c(
    "Strategic Analysis > Visualise and Sankey Graph > Visualise: changing Category, Domain or Topic now updates the dropdowns below it. Before, the Topic and Diagram lists stayed on the first domain's choices, so after the first diagram you kept getting the same one. (This bug was in these two tabs before the animation work; Six Sigma, Mind Map and Knowledge Graph were not affected.)"
  ),
  "1.4.34" = c(
    "The left-to-right 'curtain' is gone. Only diagrams with a real animation show a label ('Animation available: step by step' or 'arrow flow') and a Play button; the rest show nothing.",
    "Animations no longer run for ever: each plays once and ends with Replay, and an animation stops as soon as its diagram is replaced. Switching diagrams no longer leaves old animations running in the background.",
    "Less work in the browser: the page is no longer rescanned every time anything changes (for example the Debug Console updating every 2 seconds); only newly drawn diagrams are checked.",
    "BigQuery: the Knowledge tabs and Plans & Health now sign in with BigQuery's own sign-in function by its full name, like API Settings, so nothing else loaded in the R session can take its place. A failed Plans & Health sign-in is retried once a minute instead of every few seconds.",
    "The sidebar's API CONNECTIONS box no longer shows only the main BigQuery connection: if the Knowledge tabs or Plans & Health are not connected, each gets its own line."
  ),
  "1.4.33" = c(
    "Animate now covers 19 more diagrams, each played in the order that explains it, with a caption from your own content at every step: SIPOC (suppliers to customers, a packet passing column by column), Value Chain (primary activities in order, support across them, margin last), Five Whys (why by why down to the root cause), Frame-Diagnose-Choose-Act, Purpose of Strategy and Six Sigma Roles (top-down cascades), Cost of Quality (prevention to external failure, the packet growing and turning red as the cost rises).",
    "VRIO (row by row, the questions answered left to right and stopping at the first No, then the implication), SMED (the changeover step by step, then the internal steps that can move outside the stop are marked), Active Waiting (both lines drawn over time, then the crossover).",
    "Balanced Scorecard (learning, process, customer, financial), BCG (cash flows from the cows to the stars and question marks, then the product life-cycle path), Ansoff (risk rising from penetration to diversification), TOWS (each strategy cell built from its strength or weakness and its opportunity or threat), House of Quality, Five S, Blue Ocean ERRC, Business Model Canvas and Lean Canvas (blocks in the recommended build order).",
    "Same controls as before: press Animate, Pause / Stop, speed slider 0.25x / 0.5x / 1x / 2x. Tables, grids and checklists without a natural order stay still."
  ),
  "1.4.32" = c(
    "Animate (optional, on every diagram with a flow): press the small Animate button above the picture; Pause / Stop and a speed slider with four stops (0.25x, 0.5x, 1x, 2x). Nothing moves until you press it, and it plays in saved HTML pages too.",
    "Story-ordered animations with captions: Issue Tree (layer by layer), Pyramid (answer, arguments, evidence, top-down), Feedback Loop (link by link until the loop closes as R or B), Supply Chain (stage by stage with lead times), Customer Funnel (stage by stage with conversion and the biggest leak) and BSC Strategy Map (bottom-up, cause and effect).",
    "Every other diagram with arrows (Five Forces, Decision Tree, process maps, PDCA, CTQ tree, current reality tree, spaghetti diagram and more): drawn in reading order, then packets travel along the real arrows in their colours. Charts and process sequences without arrows (Pareto, control chart, histogram, lifecycles, DMAIC, fishbone, Venn, spider...) are drawn in reading order. Tables and matrices stay still.",
    "Technical Designs: the Flow step player and Story mode use the same four-stop speed slider; Story mode now also plays in saved HTML pages."),
  "1.4.31" = c(
    "Technical Designs > Story mode: every design can now play as an animated story - blocks appear in the order data reaches them, packets travel only along real links (coloured by link type, one constant speed, splitting where the design fans out), and moves for overload, scale-out, drill-in, swap and result, each with a caption. The camera frames the blocks each scene is about.",
    "Write story with Claude (Generate, Library): Claude writes the storyboard; the app checks it (unknown ids, hops without a link, missing details) and says what it changed. Designs without a story get one built from their flow steps. Stories are saved with the design.",
    "Play / Pause / Restart, speeds 0.25x-2x, Wide 16:9 or LinkedIn 4:5 frame, and Record video (MP4 where the browser can, otherwise WebM) with title band, captions, legend and footer."),
  "1.4.30" = c(
    "Website (GA4): the app now reads every event the website theme 6.0 sends - Interactive demos used (scenario lab, architecture tour, security scene; 'Set up in GA4' also registers demo_name), 'Book a 20-minute call' clicks as a conversion (Website Events and Contact Funnel), and Enquiries by topic (?about=call / scenario / security / ...) in the Contact Funnel.",
    "Outreach impact (Website: Audience > Acquisition): links to atera-analytics.co.uk sent from Send Email, Send Invites, LinkedIn Post and Slack get campaign tags (utm_campaign = <channel>-<yyyy-mm> or your own name), so you can see which message brought visits and enquiries.",
    "One communications backbone: every email, invite, LinkedIn post and Slack message is logged (BigQuery communications + local log), a 'Follow up by' date adds a Commitment, and Explore Contacts shows a Contact timeline (messages, last contacted, open and overdue follow-ups). SMTP Settings and API Settings > Email (SMTP) share one setting (no password on disk) and one open mailbox.",
    "Plans & Calendar: Generate Schedule includes the day's saved events, due or overdue commitments, follow-ups and saved Zoom / calendar / travel items automatically (tick boxes). Travel itineraries (new Save button), Zoom invites read and events put in the Titan calendar are kept in BigQuery plan_items.",
    "Plans & Calendar sidebar: 8 sections become 5 with every tab kept - Plan the Day (with Prep Steps and Checklist), Commitments, Events & Invites, Review (day plans and events), Travel Planning."),
  "1.4.29" = c(
    "Strategic Analysis > Competitive Positioning: new Spider / Radar Analysis with 3-16 axes (slider on Generate) and up to 5 profiles (you, rivals, a benchmark, a target). Each axis keeps its own scale and direction; the app works out the 0-100 scores, the weighted overall score, coverage, profile shape, strengths, weaknesses and the gaps to the best rival and to the target.",
    "Bigger diagrams on screen and in the saved HTML / PDF / PNG: the 1.4.28 diagrams and the Decision Tree were held to 520 px high. Now the Venn fills about 70% of the page width and the Issue Tree, Supply Chain, Strategy Map and Decision Tree about 90%; the others 75-85%.",
    "Issue Tree: long questions use up to 5 lines (no early cut-off). Venn: each member shows on up to 2 lines with a bullet, and cut text keeps every word that fits."),
  "1.4.28" = c(
    "Strategic Analysis: 9 new frameworks drawn by the app, in 3 new groups and 2 existing ones - Problem Solving & Synthesis (Issue Tree, Pyramid Principle for hypothesis / idea validation, Venn Diagram with 2-8 circles), Marketing & Customer (Customer Acquisition Funnel, Marketing Mix 4Ps / 7Ps), Systems & Operations (Systems Thinking Feedback Loop, Supply Chain Map with hexagons), Competitive Positioning (Experience Curve) and Organizational Alignment (Balanced Scorecard Strategy Map).",
    "Venn Diagram: a slider for the number of circles (2-8) and boxes for what each circle represents and the criteria for the overlaps.",
    "All derived figures (conversion and drop-off, learning rate, loop type, lead-time shares, % of target, verdicts) are worked out by the app, not by Claude. The Tool Guide and both recommenders include the new diagrams."),
  "1.4.27" = c(
    "Mind Maps & Knowledge Graphs has 5 tabs: Generate, Edit, View, Browse and About. View has 'Show as': 'Mind map - tree view' (the real mind map: central idea and branches), 'Network graph - D3' or 'Network graph - Cytoscape' (a knowledge graph, or a mind map drawn as a network). Save, draw & export and the Library open the right view by themselves."),
  "1.4.26" = c(
    "Mind Maps & Knowledge Graphs > Generate and Edit: the buttons work again (Generate, Parse & Preview, then Upload, and the orange 'Save, draw & export (HTML, PDF, PNG)'). In 1.4.25 the tabs inside the drop-down were started with the wrong ids."),
  "1.4.25" = c(
    "Mind Maps & Knowledge Graphs now has 7 tabs instead of 12: Generate and Edit (a drop-down picks Mind Map, Message Hierarchy or Knowledge Graph), Mind Map View, D3 Graph, Cytoscape Graph, Browse and About.",
    "Strategy Canvases view tabs (Business Model Canvas, DE Canvas, DE Roadmap): 'Save, draw & export (HTML, PDF, PNG)' and 'Save to BigQuery' under the canvas, like the other groups."),
  "1.4.24" = c(
    "Mind Maps and Knowledge Graphs are one sidebar item, 'Mind Maps & Knowledge Graphs', with tabs to generate, edit, view and browse both.",
    "The D3 Graph and Cytoscape Graph tabs show a Knowledge Graph OR a Mind Map (new Source switch); both can be saved as HTML, PDF and PNG from there. Mind maps stay stored in their own BigQuery table.",
    "Strategy Canvases Generate tab: Generate with Claude, Save, draw & export (HTML, PDF, PNG) and Save to BigQuery on one row, like the other groups. Saving reads the text by itself (no Parse needed).",
    "The 'Look of the visual and of the saved files' box has a solid light background and dark text again on every tab."),
  "1.4.23" = c(
    "Strategy Canvases: one sidebar item with tabs Generate, Business Model Canvas, DE Canvas and DE Roadmap. The Generate tab has a Canvas drop-down (with how many of each are saved) and Category / Domain / Topic drop-downs from BigQuery, or '+ Add New'.",
    "Every Generate tab now starts with its drop-downs (Category / Domain / Topic, type, format), then the text boxes and the options: Market Matrix, Infographic Studio, Social Dynamics, Business Consulting, Book Summary, Funding diagram tabs and LinkedIn Post were changed."),
  "1.4.22" = c(
    "Content options: choose the Model (Opus 5.5, Sonnet 5.5, Haiku 5.5 or the API-settings default) and the Effort (low to max) per tab, with credits and an estimated cost per typical call. Technical Designs start on Opus 5.5. The Debug Console shows the model, effort and cost of each call.",
    "Every Generate tab has the same layout: drop-downs, a larger 'Describe' box that scrolls, smaller optional boxes, buttons of one size.",
    "Technical Designs: Play speed 0.125x, 0.25x, 0.5x, 1x or 2x. The saved HTML fits the screen width (the components table wraps its text).",
    "Spaghetti diagram: places on a ring so no leg crosses a box, labels kept off the boxes, line thickness by distance; nothing cut off in the PDF / PNG.",
    "Pugh matrix: the baseline shows its real name; no red sliver at a zero count; a net score of 0 is grey.",
    "Bulk Import: Save, draw & export and Upload read the pasted text themselves - pressing Parse Components first is no longer needed.",
    "The Debug Console no longer reports the check run of Save, draw & export as a second insert."),
  "1.4.21" = c(
    "Technical Designs (all sections, Studio included) now use the stronger Claude model; other tabs keep the model set in API settings.",
    "Save folders follow your drop-down choices only: Group \\ Section \\ Category \\ Domain \\ Topic. No '_Unfiled' or title folders; the title is in the file name, so the HTML, PDF and PNG of one item sit together.",
    "Sources and formulas are stored in BigQuery with each item, so saved files show them on any PC.",
    "Repairs, retries and 'Continue generation' no longer repeat the web search or the content rules (faster, cheaper). Link checks stop after 25 seconds.",
    "Items are ranked by score only in lists where importance matters (SWOT, PESTEL, Five Forces...); steps, phases and fishbone causes keep their order.",
    "Bulk Import and Add Single show quality notes in Parse & Preview (they do not block the upload).",
    "Pugh matrix redesigned: datum column, coloured +/S/- with reasons, counts, net score, best concept and bars. Spaghetti diagram: legs ranked by distance, backtracks and the activity at each stop.",
    "Sankey: a note when both sliders are still at their starting values.",
    "Security: SVG and HTML written by the model are cleaned of scripts before they are shown or saved; Mermaid runs in strict mode."),
  "1.4.20" = c(
    "D3 knowledge graph floats again (the classic D3 behaviour: drag a node and its linked neighbours follow). New Layout choice: Floating (D3 force, default), Floating - no overlaps (spacing sized to the labels), Pinned (freeze nodes where you put them). Untangle spreads the nodes and keeps them floating; Re-run forces shakes the layout again. The Cytoscape tab is unchanged."),
  "1.4.19" = c(
    "Knowledge Graphs (D3 and Cytoscape): new 'Untangle (no overlaps)' and 'Fit to view' buttons; the graph also untangles itself once when it is drawn. Moved or untangled nodes stay where they are, and the saved PNG / PDF show that layout.",
    "The saved HTML of a knowledge graph is live: drag nodes, pan, zoom, Untangle and Fit, starting from the layout you had in the app (works offline).",
    "Saved PDFs of the redesigned diagrams (matrices, grids, quadrants, tables) are now the full picture, the same as the PNG, not a rebuilt plain table. Their saved HTML keeps the layout (the column-width control no longer stretches them).",
    "Vertical axis labels (Stakeholder POWER, quadrant axes, Value Chain margin) are now drawn correctly in PNG and PDF.",
    "Stray '</parameter>' text from Claude's replies is removed when replies are read, and when older saved diagrams are drawn.",
    "Sidebar: Six Sigma is back inside Strategy & Analysis; Technical Designs now comes before Funding & Projects."),
  "1.4.18" = c(
    "Knowledge Graphs draw again in the D3 and Cytoscape tabs (the 'missing value where TRUE/FALSE needed' error), so 'Save, draw & export' works for them too.",
    "'Save, draw & export' now saves HTML, PDF and PNG (was SVG). Saved PDFs and pictures are much sharper (3x, High quality 4x).",
    "The tab buttons sit in one even row (Save, draw & export last) with the Save text box full width below them.",
    "Sidebar order: Cloud & Data, Knowledge & Library, Strategy & Analysis, Six Sigma (now its own group), Funding & Projects.",
    "Redesigned diagrams: Weighted Decision Matrix (weights, coloured scores, computed totals and ranks, winner, stacked bars), Stakeholder grid (coloured quadrants on Power / Interest axes, actions, numbered stakeholders), BCG, Ansoff, Porter, SWOT, PESTEL, GE-McKinsey, ERRC, VRIO, TOWS, RACI, Balanced Scorecard, House of Quality, Check Sheet, DOE, SMED, Poka-Yoke, SIPOC, Seven Wastes, Andon, Cost of Quality. Five Whys now draws (it had no drawing)."),
  "1.4.17" = c(
    "New button 'Save, draw & export (HTML, PDF, SVG)' next to the Save / Upload to BigQuery button of every content tab in Strategy & Analysis, Knowledge & Library, Technical Designs and Funding & Projects. One press: (1) saves to the tab's BigQuery table (same Parse & Preview checks - the dialog only appears when there are warnings or errors), (2) draws the saved item (its Visualise tab opens by itself where the drawing lives there), (3) saves the drawing as HTML, PDF and SVG in your save folder under Group / Section / Category / Domain / Topic.",
    "Each step reports as it finishes. If a step stops, a message stays on screen saying which step (1, 2 or 3), why, and what to do by hand from there; anything already done (for example the BigQuery save) is kept.",
    "Covered: Strategic Analysis, Six Sigma, Sankey, Mind Map (and Message Hierarchy), Knowledge Graph, Comparison Tables, Book Summary (Generate, Bulk Import and Add Single tabs), Business Model / DE Canvas / DE Roadmap, all Technical Designs tabs including Market Matrix and Infographic Studio, and Claude Diagrams / Diagram Generator. The Infographic Studio also gets the standard Save bar, which this button uses."
  ),
  "1.4.16" = c(
    "Category, Domain and Topic drop-downs (each with + Add New) now file every generated visual: Market Matrix, Infographic Studio, the Technical Designs editor and design tabs, Claude Diagrams and Diagram Generator (Funding & Projects), as well as Strategy and Six Sigma. The saved lists use the same four drop-downs (Category, Domain, Topic, then the item), the row in BigQuery keeps all three, and the Save bar files the work in your Drive folder as Group / Section / Category / Domain / Topic. Strategy Canvases label their three levels the same way (Category - Business Area, Domain - Project, Topic - Business Focus). Older designs without a Category are listed under General.",
    "Claude Diagrams and Diagram Generator can now save a diagram to BigQuery and find it again (Show, Delete, Refresh), so Funding & Projects diagrams are no longer lost when you close the tab.",
    "The Infographic Studio draws again. A helper that checks for empty values crashed on non-text values, which stopped every infographic before it was drawn; the 'comparison (==) is possible only for atomic and list types' warning has gone with it.",
    "Six Sigma Process Map is now a real flowchart: boxes of the same size, text kept inside the boxes, arrows that start and end on the shapes, numbered steps, start and end steps marked, and Yes / No branches drawn as two lanes that leave the decision and rejoin the flow. Chaku Chaku uses the same layout. DMAIC, DMADV and the Five Lean Principles are drawn as chevrons with a description card under each.",
    "Fishbone: the effect is white text on red, cause colours are real colours (no more black boxes), long causes wrap instead of being clipped, and the last bone no longer runs into the head. Spaghetti Diagram is now a floor plan: each location is one room (a revisit uses the same room), each leg is a numbered arrow labelled with its distance, the longest leg is red, and the totals sit above.",
    "Strategy ring diagrams (Five Forces, McKinsey 7S, PDCA, planning wheel, strategy diamond and similar) are redrawn with readable cards and wrapped text; cycles have arrows from each stage to the next, Five Forces arrows point at the centre and 7S links every element. McKinsey 7S and any ring with 7 or more segments used to fail to draw at all; they now draw.",
    "Decision Tree: the picture is sized to its labels, so there is no empty strip on the left and the end nodes are no longer cut off on the right. Saving to PDF keeps the whole diagram as a picture (tree and table), as the PNG and HTML did.",
    "Every saved HTML page now has a Scroll left - right slider, and pages with a table or grid also have a Column width slider. Saving to a long Drive path no longer fails: folder and file names are shortened to stay inside the Windows 260-character limit, and the date stamp and extension are kept.",
    "Text on dark bars and cells is always light (it was dark grey on dark in some Six Sigma and Value Chain boxes), and the teal, red and dark colour hints now have colours."
  ),
  "1.4.15" = c(
    "The Scroll left - right slider in a saved HTML table now works when the table sits inside the viewer's own scrolling box. It was picking that inner box, which the saved page opens up so nothing is cut off - and an opened-up box cannot scroll, so the slider did nothing. It now uses the one that can actually scroll."
  ),
  "1.4.14" = c(
    "Drop-down lists work where they overlap the box below them. A box lifts slightly when the mouse is over it, and that lift was enough to trap the open list inside it, so the box underneath painted over the options: they flickered several times a second and would not take a click. Measured in Chrome before the fix, the pointer reached the option in 19 of 60 tries; now it is 60 of 60. This affects every drop-down in the app, not just the Table Title one.",
    "Links no longer run over the next column. A web address is one long unbreakable word, so it used to overflow the column width you set; it now wraps onto the next line, on screen and in the saved PDF, PowerPoint, HTML and PNG. Ordinary words are still never cut in half. In the PDF a link breaks after a / or . where it can, rather than at any letter.",
    "Saved HTML tables now carry their own controls: a Column width slider and a Scroll left - right slider, so a wide table can be read in the browser without zooming the whole page out. They are hidden when the page is printed."
  ),
  "1.4.13" = c(
    "Max Words per Cell now moves 10 at a time instead of 20, and starts at 40. Every other slider that sets how much Claude writes moves 10 at a time too: Max Words per Node (Mind Map, Edit Mind Map and Message Hierarchy), Max Words per Entity and per Relationship (Knowledge Graph), Max Words per Description, and Max Words per Cell in Business Consulting (which moved 5 at a time).",
    "Column Width in the Table Viewer moves 10 at a time and starts at 30 characters.",
    "Claude waits up to 600 seconds for an answer instead of 300. This also fixes the main suite, where every one of the 68 places that call Claude was using a 120-second limit that could not be changed from the settings tab - they now follow the Request Timeout you set."
  ),
  "1.4.12" = c(
    "The ChatGPT / OpenAI key is found in any file whose name starts with cg_api (cg_api_jul2025.txt), as well as ap_openai_1_line.txt. The key is taken from the file whether it is a bare line or written as key = \"sk-...\", so the shape of the file does not matter.",
    "LinkedIn is now loaded with the other keys. It reads linkedin_cred.txt (or any li_cred / linkedin_cred file) when you open Communications & Web, shows a LinkedIn light in the left-hand panel - ready, missing values, or no file - and says in the Debug Console which page it will post as. Before, the credential was only read inside the LinkedIn Post tab and a file named anything else looked like a broken tab.",
    "Posting goes to your company page: the post is authored as urn:li:organization:<your organization_id>, which needs a token with the w_organization_social scope and you as an admin of that page."
  ),
  "1.4.11" = c(
    "Titan signs in automatically - for real this time. 1.4.10 failed with 'could not find function \"titan_parse_auth_file\"'. The Plans & Calendar suite keeps its own functions in a private environment, and the automatic sign-in was calling them from outside it, where they do not exist. It now goes through the suite properly. Tested by running the whole sign-in, not by testing the pieces separately.",
    "The Debug Console really is readable now. The 1.4.10 clean-up only removed colour codes that still had their escape character, so it did nothing to the lines you were actually seeing (\"G2;H2;Warningh in matrix(...)\"). Checked against your own log line this time.",
    "New: the app checks its own files at start and says plainly if the unzip left any of them at their old contents - which is what makes a fix look like it did not work. Look for [Hub/SelfCheck] in the Debug Console.",
    "The \"data length [5] is not a sub-multiple\" warning is gone. It comes from inside the folder-picker library, not from our drive list, so tidying the list never silenced it; the call itself is now quiet."
  ),
  "1.4.10" = c(
    "Titan now signs in. 1.4.9 could not: the code set the status to \"connecting\" and then refused to connect because the status said \"connecting\" - so it sat there for ever. And the key file in your folder is named athenticateT.R, while the app only looked for authenticateT.R. Both are fixed: either spelling is accepted, and the log names the file it used.",
    "Loading the file in API Settings > Titan Calendar now signs you in straight away. Before, reading the file and signing in were two steps and the green \"File read\" message looked like success.",
    "Opening API Settings no longer connects anything. Titan connects when you open Plans & Calendar or Communications & Web, Slack with Communications & Web, OpenAI with Media Processing or Funding & Projects. A service with no key file says so instead of saying \"connecting\" for ever.",
    "The Debug Console is readable: R no longer colours its output, so warnings are not garbled (\"G2;H2;Warningh\"); BigQuery's four lines per query are off; moving between tabs no longer logs two lines per click; and every line this app writes is marked [Hub/...] so a second app in the same R session is obvious.",
    "Comparison Tables: picking Category and Topic no longer queries BigQuery for the titles. They come from the list already in memory - about 2.5 seconds and 10 MB saved per click.",
    "Fixed from your log: the folder pickers listed drives that do not exist and listed C: twice, which printed a warning on every start-up; clicking a place on the Travel map did nothing because the click event was never registered."
  ),
  "1.4.9" = c(
    "Titan now really does sign in by itself. In 1.4.8 it never could: the sign-in was asked of the wrong internal manager, so it failed on its first line and the reason was swallowed. Fixed, and every step is now written to the Debug Console.",
    "Connections happen when you need them. Only BigQuery and Claude connect when the app opens. Titan, OpenAI and Slack sign in the first time you open their tab group (Plans & Calendar, Communications & Web, Media Processing, Funding & Projects, API Settings) and stay connected. One that fails is tried again next time you open that group, so fixing the file in the keys folder is enough - no restart.",
    "The sidebar's API CONNECTIONS box now shows every connection: BigQuery, Claude, Titan, OpenAI, Slack and Google Drive, with what each is doing - waiting for its tab group, connecting, connected, or failed and why.",
    "The Debug Console now shows everything: the key loading and API sign-ins, the calendar (including what each Titan server answered), R's own messages, warnings and errors, and what the packages said while they loaded. Search it for ERROR or WARNING."
  ),
  "1.4.8" = c(
    "Every key now loads by itself from the keys folder, the way the Claude and BigQuery keys always have. Titan signs in at start-up from authenticateT.R - calendar AND email, since both use the mailbox sign-in - and the OpenAI and Slack keys load too. The Browse button on API Settings > Titan Calendar is only needed to sign in with a different mailbox.",
    "Comparison Tables: a table is now found by Category, Topic and Table Title, the same shape as every other viewer in the app. The Table Title is required when you make a table; the Rows and Columns Labels are optional and only describe the axes. Saved files still go to Category / Topic / Table Title.",
    "Saved tables keep their money: a cell reading \"$46,000 - $47,000\" was being read as a formula, which dropped the spaces and set the letters in a maths italic. Prices now stay prices on screen, in the PDF, in PowerPoint, in Excel and in the saved HTML, while real LaTeX still typesets. Saved HTML is also smaller: MathJax's two hidden copies of every formula are no longer written into it."
  ),
  "1.4.7" = c(
    "Saved HTML pages keep the full look of tables (teal header, banded rows, bold first column, the column width you set with the slider): the page's styles only apply inside the app's own sections, and the HTML file now keeps those sections around the copy, as the PNG already did. Wide tables get a card as wide as the table."
  ),
  "1.4.6" = c(
    "Tables are saved as real tables: the PDF has the table as text (searchable, readable size, 10 pt down to 7 pt for very wide tables) in the colours you see on the screen (your palette included), header repeated on every page, rows never cut, landscape when wide, a table too wide for the page continues on the next pages with its first column repeated. It used to be a small picture of the whole table on one page.",
    "PowerPoint: the table is a real PowerPoint table you can edit, in the same colours, over as many slides as needed. Excel: the same colours, bold, wrapped text, column widths and a frozen header. CSV data and Excel now show in the Save bar of a visual that holds a table (as on the phone).",
    "Footer name: choose \"Jose-F. Zubizarreta\" (default) or \"Joseph F. Zubizarreta\" (Look of the visual > Name shown). Same in the Android app."
  ),
  "1.4.5" = c(
    "Save folders follow the drop-downs: Group / Section / your choices (e.g. Strategy & Analysis / Business Model Canvas / Business Area / Project / Business Focus). A tab name such as \"View Canvas\" or \"Visualizations\" is never a folder.",
    "Google Drive never gets a second folder of the same name (Drive for desktop showed it as \"name (1)\"): if an older folder of that name turns up, the app uses it and removes the new empty one.",
    "New tick box in the Look bar: \"Overwrite a file of the same name\" (on by default). Off: the new file is saved as \"name (1)\". Only files get numbers, never folders."),
  "1.4.4" = c(
    "Saved HTML files no longer end with an \"Atera Operations Hub - date\" line; only the footer you choose.",
    "Quicker saves: Quality in the Look bar - Standard (default, quick) or High (large prints, slower).",
    "Sankey: labels never overlap - each beside its own bar, long names wrapped, crowded labels moved apart with a thin line to their bar.",
    "Technical Designs: the Design Library picks a design with Group > Genre > Topic > Title (no \"All groups\"); the Generate tabs ask for the Genre and Topic; Editor and Compare use the same drop-downs.",
    "Six Sigma: CTQ Tree, Voice of the Customer and Current Reality Tree are real left-to-right trees - no overlapping boxes, no cut text.",
    "Canvases: each View tab lists only its own canvases; the official layouts, text never cut, colours from the palette bar, saved on one page; the Roadmap is the book's 24-step snake with its six colours.",
    "Big visual boxes on a touch screen: three fingers scroll the page; a corner button narrows the boxes to 90 % to leave a scroll strip on the left."),
  "1.4.3" = c(
    "Look bar above every Save bar: 8 professional colour palettes (Okabe-Ito, Paul Tol, ColorBrewer, IBM Carbon, Tableau) recolour boxes, links, backgrounds and text at once on the screen, with readable text; the current look stays the default.",
    "Footer on every saved page: the Atera Analytics logo and / or Jose-F. Zubizarreta in cursive, and page numbers - each optional (PDF, PowerPoint, pictures, HTML).",
    "Send Email: by SMTP or the Titan mailbox; attach saved files and Google Drive files (20 MB); bigger files go as Google Drive links shared with the recipients.",
    "New Communications > LinkedIn Post: write the post (with Claude), add saved pictures or a PDF / PowerPoint, see how it will look, and publish it on the company page (linkedin_cred.txt in the keys folder)."),
  "1.4.2" = c(
    "Answers from the Editing Tool (Claude) are no longer cut short: no length limit is set by the app, and an answer that still stops early is continued automatically and joined. If it is still unfinished, a dialog offers \"Continue generation\" and the upload is blocked.",
    "Parse & Preview before every BigQuery upload: the upload buttons first show the rows exactly as they will be stored and every problem (errors block, warnings need \"Upload anyway\"); the upload runs from that dialog.",
    "Text pasted into the wrong Bulk Import (e.g. a Sankey in Comparison Tables) is recognised and the right tab is named.",
    "Sankey: better prompts, link checks with red errors, \"Ask the Editing Tool to add the missing links\", and a clear message instead of stacked labels when a Sankey has no links.",
    "Google Drive: the sign-in is read from gd_cred.txt in the keys folder (free Google account); \"Sign in with Google\" writes the refresh token back into it.",
    "Knowledge tables load when their tab is on screen; API Settings > Debug Console > Tables Check; one save folder for every Save bar; sharper saved pictures and PDFs."),
  "1.4.1" = c(
    "Fixed: comparison tables and other Knowledge visuals were cut off in PDF and pictures. The whole visual is now photographed inside its own page, at its full width and height.",
    "Save folders follow the saved item: e.g. Knowledge & Library / Book Summaries / <Genre> / <Topic> / <Book>; Category / Domain / Topic / Title for the other suites; the tab name when there is no such data.",
    "The connection lights at the bottom of the menu can be collapsed and opened (click \"Connections and tables\")."),
  "1.4.0" = c(
    "One standard Save bar on every tab that shows something: charts, diagrams, graphs, maps, tables, lists and texts.",
    "Visuals are saved WHOLE, not just the part on the screen: a wide table keeps all its columns and rows, a zoomed graph is saved whole.",
    "Visual formats: HTML, PDF, PowerPoint, PNG, JPG, GIF, TIFF, SVG (+ CSV / Excel of the data). PDF page size: A4, Letter, A3 or A5; long content continues on the next pages.",
    "Text, list and table formats: Word, Markdown, Text, and for tables CSV, Excel and an HTML table.",
    "You choose the folder on the first save (\"Change folder\" on any Save bar); files go in Group / Section / Tab folders inside it. Knowledge page saves go there too."),
  "1.3.0" = c(
    "Cloud & Data: a Cloud Control Centre for the whole Google Cloud project: resources, costs and forecast, savings, security checks and enabled APIs.",
    "Ask Your Data: questions in plain English answered from BigQuery, read-only, with a cost limit.",
    "Start Here > Today: one page with costs, alerts, Library items due, website visitors, scheduled tasks and recent tabs.",
    "Search (magnifier in the top bar): find any tab by name or purpose.",
    "API Settings > Keys Folder > Audit: a record of every change the app writes to BigQuery.",
    "Scheduled tasks (Cloud & Data > Automation): daily backup, daily cloud check with alerts, weekly summary email. They run while the app is open.",
    "Offline answers: when the network fails, business tabs show the last saved answer of a BigQuery read instead of an error.",
    "Debug Console > Session Logs: \"Diagnostics (zip)\" puts the latest logs and the app details in one zip."),
  "1.2.0" = c("API Settings > Google Data & Drive > Database Stats & Backup: BigQuery statistics and backups for PostgreSQL / MySQL."))

# ------------------------------------------------------------------ What's new (once per version, per computer)

whats_new_file <- function() file.path(path.expand("~"), "AteraHub", "seen_version.txt")
whats_new_show <- function(session, force = FALSE) {
  seen <- if (file.exists(whats_new_file())) tryCatch(trimws(readLines(whats_new_file(), warn = FALSE)[1]), error = function(e) "") else ""
  if (!force && identical(seen, APP_VERSION)) return(invisible(FALSE))
  items <- WHATS_NEW[[APP_VERSION]] %||% character(0)
  if (!length(items)) return(invisible(FALSE))
  showModal(modalDialog(title = paste("What's new in", APP_VERSION), easyClose = TRUE, footer = modalButton("OK"),
                        tags$ul(lapply(items, tags$li))), session = session)
  try({ dir.create(dirname(whats_new_file()), recursive = TRUE, showWarnings = FALSE); writeLines(APP_VERSION, whats_new_file()) }, silent = TRUE)
  invisible(TRUE)
}

# ------------------------------------------------------------------ Search over every tab

hub_search_rows <- function(layout, registry) {
  rows <- list()
  for (g in layout$groups) for (s in g$sections) for (mid in s$modules) {
    tab <- s$tab_labels[[mid]] %||% registry$modules[[mid]]$label %||% mid
    rows[[length(rows) + 1]] <- data.frame(value = mid, label = if (identical(tab, s$label)) sprintf("%s  -  %s", tab, g$label) else sprintf("%s  -  %s  -  %s", tab, s$label, g$label),
                                           blurb = paste(s$blurb %||% "", g$blurb %||% ""), stringsAsFactors = FALSE)
  }
  do.call(rbind, rows)
}

hub_search_button <- function() tags$li(class = "dropdown", tags$a(href = "#", id = "hub_search_btn", class = "action-button", title = "Search tabs (e.g. backup, costs, mind map)", icon("magnifying-glass")))

# Recent tabs (this browser session), the Search dialog, and What's new. Called once from the server.
app_extras_wire <- function(input, output, session, layout, registry) {
  session$userData$recent <- reactiveVal(character(0))
  rows <- hub_search_rows(layout, registry)
  observeEvent(input$hub_search_btn, {
    showModal(modalDialog(title = "Search tabs", easyClose = TRUE, footer = modalButton("Close"),
      selectizeInput("hub_search_pick", NULL, choices = NULL, width = "100%",
                     options = list(placeholder = "Type a tab name or what it is for (e.g. backup, costs, mind map)", searchField = c("label", "blurb"), maxOptions = 30))))
    updateSelectizeInput(session, "hub_search_pick", choices = rows, server = TRUE, selected = character(0))
  })
  observeEvent(input$hub_search_pick, {
    id <- input$hub_search_pick; req(nzchar(id %||% ""))
    removeModal(); nav_goto(session, id)
  })
  # recent tabs: the inner tab when a section has several, else the section's only module
  observe({
    sec <- input$sidebar_menu; req(sec)
    mods <- names(Filter(function(m) identical(m$section, sec), .nav_env$map))
    inner <- input[[paste0("tabs_", sec)]]
    mid <- if (!is.null(inner) && inner %in% mods) inner else if (length(mods)) mods[1] else sec
    r <- isolate(session$userData$recent())
    session$userData$recent(head(unique(c(mid, r)), 8))
  })
  # a moment after the page is open (app_boot.js sends `app_boot`), so nothing else's first messages replace the note
  observeEvent(input$app_boot, whats_new_show(session), once = TRUE)
}

hub_tab_label <- function(mid) {
  reg <- if (exists("loader")) loader$registry else NULL
  m <- .nav_env$map[[mid]]; if (is.null(reg) || is.null(m)) return(mid)
  for (g in reg$groups) for (s in g$sections) if (mid %in% unlist(s$modules))
    return(sprintf("%s - %s", s$tab_labels[[mid]] %||% reg$modules[[mid]]$label %||% mid, s$label))
  reg$modules[[mid]]$label %||% mid
}

# ------------------------------------------------------------------ Today numbers + the plain-text summary

session_error_count <- function() tryCatch({
  f <- session_log_env$path; if (is.null(f) || !file.exists(f)) return(0L)
  session_log_sync()
  l <- readLines(f, warn = FALSE, encoding = "UTF-8")
  sum(grepl("\u274c", l, fixed = TRUE, useBytes = TRUE) | grepl("[Error]", l, fixed = TRUE) | grepl("^Error|Error in |FAIL|Exception", l, useBytes = TRUE))
}, error = function(e) 0L)

library_due <- function() tryCatch({
  E <- BNS_ENV; items <- E$lib_local_read()
  decks <- Filter(function(o) identical(o$kind, "deck"), items); dec <- Filter(function(o) identical(o$kind, "decision"), items)
  list(cards = E$lib_due_count(decks), decisions = sum(vapply(dec, function(o) !nzchar(E$lib_chr(o$outcome_rating)) && E$lib_chr(o$review_date, "9999") <= E$lib_today(), TRUE)))
}, error = function(e) list(cards = 0L, decisions = 0L))

today_summary <- function(api_manager = NULL) {
  s <- cloud_settings(); sn <- s$snapshot; cur <- sn$currency %||% ""; due <- library_due()
  m <- function(v) cloud_money(v, cur)
  paste(c(
    sprintf("Atera Hub summary - %s", format(Sys.time(), "%Y-%m-%d %H:%M")), "",
    sprintf("GOOGLE CLOUD (%s, last refresh %s)", cloud_project(api_manager), sn$at %|g|% "never"),
    sprintf("  Cost this month: %s   forecast: %s   last month: %s%s", m(sn$month), m(sn$forecast), m(sn$last_month), if ((s$budget %||% 0) > 0) sprintf("   budget: %s", m(s$budget)) else ""),
    sprintf("  Resources: %s (%s without labels)   enabled APIs: %s", sn$resources %||% 0, sn$unlabelled %||% 0, sn$apis %||% 0),
    sprintf("  Security findings: %s (public: %s, keys older than %s days: %s, owners: %s)", sn$findings %||% 0, sn$public %||% 0, s$key_days %||% 90, sn$old_keys %||% 0, sn$owners %||% 0),
    sprintf("  Possible savings: %s recommendation(s), %s per month", sn$recs %||% 0, m(sn$savings)), "",
    sprintf("LIBRARY: %d card(s) to review, %d decision(s) to check today", as.integer(due$cards), as.integer(due$decisions)), "",
    "SCHEDULED TASKS",
    vapply(seq_len(nrow(AUTO_TASKS)), function(i) sprintf("  %s: %s", AUTO_TASKS$title[i], if (auto_on(AUTO_TASKS$id[i], s)) (auto_result(AUTO_TASKS$id[i], s) %|g|% "not run yet") else "off"), ""), "",
    sprintf("APP: %d error line(s) in this session's log", session_error_count())), collapse = "\n")
}
