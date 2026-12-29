# JBS MBA Course App

The Cambridge MBA 2024-2025 is organised here term by term and course by course. It uses the look of the JBS MBA Works app and the architecture of the Atera Operations Hub.

## Run

```r
install.packages(c("shiny", "shinydashboard", "plotly", "DT", "yaml", "jsonlite", "htmltools", "commonmark",
                   "pdftools", "xml2", "readxl", "callr", "processx", "shinyFiles"))
shiny::runApp(".", launch.browser = TRUE)
```

To update from an earlier version, delete the old folder and unzip this one in its place (the zip has no outer folder). Your progress is kept outside the app folder, in `tools::R_user_dir("JBS_MBA_Course_App", "data")`.

## How it is organised

```
Start Here                      cards per term; one row per course listing its tabs
Michaelmas  > MBA108, MBA7, MBA8, MBA117, MBA9 (CVP)
Lent        > MBA10, MBA12, MBA33, MBA116, MBA34 (GCP), MBA58 (elective), MBA83 (elective)
Easter      > MBA98, MBA54, MBA132 (elective), MBA130 (elective), MBA35 (Finance concentration)
Summer      > MBA36 Individual Project (CCAF), MBA36 Lean Six Sigma (CEAM)
Tools       > Analytics, Programme & rules, About
```

From Lent onwards, only the electives that were actually taken are listed.

Each course page shows its units as horizontal tabs:

| Tab | Content |
|---|---|
| Course & guidelines | Code, credits, lecturers, assessment, the brief and guidelines, and the Handbook rules that apply |
| One tab per written work | Pills: **Summary** (argument, 5W1H profile, frameworks), **Analysis** (discussion blocks, facts table, critique, links), **Insights** (charts of what the text states) and, for presentations, a **Deck storyboard**: the deck's content redrawn as diagrams and charts |
| Frameworks | SVG framework diagrams, each with *Reading the diagram* and *How the work uses it* |
| Weekly units | One tab per week or unit. Until the content is added, a single placeholder tab shows the template |

## Files

```
app.R, global.R                 entry point; packages; data loading; UI and server
R/utils_nav.R                   sidebar groups (terms) > courses > horizontal tabs; nav_goto()
R/views.R                       course page, work tabs, frameworks, weekly units
R/insights.R                    chart engine (bar, grouped, donut, waterfall, diverging, gantt, milestones, range; cards, steps, versus, table)
R/diagrams.R                    SVG diagrams (layers, chevrons, hub, grid, cycle, funnel, horizons, tree, matrix, flow, fishbone, timeline)
R/data_load.R, R/search.R       loaders; search (Ctrl+K or the magnifier)
modules/_module_registry.yml    non-course sidebar groups (Start Here, Tools)
modules/home, modules/tools     Start Here, Analytics, Programme, About
data/courses.yml                SINGLE SOURCE OF TRUTH: terms > courses > guidelines, works, diagrams, weeks
data/works.yml                  one entry per written work
data/analysis/<ID>.txt          analysis text (@OVERVIEW, @BLOCK heading|label, @CRITIQUE, @LINKS)
data/insights/<ID>.json         profile, headline figures, facts (with page) and charts
data/diagrams.yml               framework diagrams
data/storyboards.yml            the six presentations redrawn frame by frame (no slide images)
data/weeks/<course>/            weekly unit files (Markdown)
www/pdf (optional, not bundled) put your submitted PDFs here to show an 'Open the submitted PDF' button
```

## Adding weekly content (no code changes)

1. Write the unit as Markdown in `data/weeks/<course id>/w1.md`. The header between the `---` lines is optional:

```markdown
---
date: "21 Jan 2025"
lecturer: "Prof. ..."
topics: [Culture, Change]
key_ideas: ["Culture has three levels", "Change needs a shared need first"]
readings: ["Schein (2010) Organizational Culture and Leadership"]
links_to_work: [MBA7]
diagrams: [schein_levels]
---
## Session notes
...
```

2. List the unit under the course in `data/courses.yml`:

```yaml
      - id: MBA7
        ...
        weeks:
          - {id: w1, tab: "Week 1", title: "Week 1: Culture", file: w1.md}
          - {id: w2, tab: "Week 2", title: "Week 2: Leading change", file: w2.md}
```

3. Restart the app. Each unit becomes a horizontal tab after the written work, and the "Weekly units" placeholder disappears.

To add a new framework diagram, add it to `data/diagrams.yml` and reference its id from a course (`diagrams:`) or a week (`diagrams:` in the header).

## Admin: extracting the course material (Tools > Admin)

The course folders are too large to share in a chat, so the app reads them on your own computer and writes
**one readable text file per term** (`data/extracted/JBS_MBA_<Term>_course_content.txt`), course by course and file by file.

1. Use **Browse...** (a folder explorer over your drives, OneDrive, Documents and Desktop) or type the main MBA folder (term folders are detected by name and filled in) or each term folder. Choose where the text files are saved the same way. Each term folder holds one
   sub-folder per course; sub-folders inside a course are read too. Folders containing "Works and Essays" are ignored.
2. Extraction is **free and offline**: only the text and structure stored inside the files is read. There are no API calls,
   no OCR and no internet connection, and nothing leaves the computer. Visual content (charts, diagrams, pictures, scanned
   pages) is located and labelled `[Visual content - page 4: ...]`, so you know where to look in the original.
3. **Scan folders**, then check the *Courses found* table. Double-click to fix a course code or set Include to No.
4. **Start / resume**. The run happens in a separate R process, so you can keep using the app (or close it).
   The tab shows the overall %, the % per course, the remaining time (learned from the actual speed) and the current file.

| Type | What is extracted (no OCR, no AI) |
|---|---|
| PDF | Text per page, document title/author, bookmarks (table of contents). Pages with charts, diagrams or pictures are flagged (detected from a small local render); scanned pages without a text layer are flagged |
| Word | Headings, lists, tables (pipe tables), equations (Office Math to linear notation such as `PV=(C)/(r-g)`), footnotes, chart data, text inside drawn shapes, every picture with its alt text and size |
| PowerPoint | Per slide: title, bullet levels, tables, chart data (series x categories), SmartArt items, **diagram connections between shapes (`A -> B`)**, speaker notes, pictures with alt text and size |
| Excel | Every sheet as a table (capped), every formula with its cell and value, named ranges, chart data |
| Images | Format, size in pixels and file name (images carry no readable text without OCR) |
| .doc/.ppt/.rtf/.odt | Converted with LibreOffice when installed (local and free), otherwise listed |

**Record index.** Everything is checkpointed in `data/extracted/_index/`: `files.csv` (every file found), `units.csv`
(each step, with status done/pending/failed and the time taken), `status.json` (state and heartbeat), `cache/` (the text of
each finished step) and `log.txt`. After a pause, crash or closed app, **Start / resume** continues from the first
pending step. Rescanning keeps finished work for files that have not changed. **Retry failed parts** re-queues the
failures, and the term files are rebuilt after each course finishes (or with *Rebuild text files now*).

Optional: LibreOffice (only for old .doc/.ppt files). R packages used: pdftools, xml2, readxl, callr, processx (magick optional, for image sizes).

## No stored images

The app stores no slide images or PDFs, so it stays small (well under 1 MB) and scales as content is added.
Every visual is drawn by the app from data: charts with plotly, diagrams as SVG.

Diagram types: `layers`, `chevrons`, `hub`, `grid`, `cycle`, `funnel`, `horizons`, `tree`, and for richer content
`matrix` (2x2 positioning with labelled points), `flow` (lanes, steps, AI steps, decisions, loop-backs), `fishbone`
(root causes) and `timeline` (phased roadmap with milestones). In YAML, quote ids and keys that YAML 1.1 reads as true/false
(`y`, `n`, `yes`, `no`, `on`, `off`).

## Animated diagrams (optional)

Every diagram has an **Animate this diagram** button. Nothing plays until it is clicked. The player shows a caption bar
(scene "3 / 7", the caption, a highlighted detail line), Play / Pause, Restart, a **speed slider (0.25x, 0.5x, 1x, 2x)**,
a legend of link types, a clickable scene list and notes on anything the app corrected.

It follows the guide for animated story diagrams:
- **Truth:** each diagram records its blocks and typed links while it is drawn (`R/diagrams.R`). Colour = link type:
  data #2C3E50, control #8E44AD, event #E67E22, feedback #C0392B, creates #1E8449.
- **Story:** scenes, one move each: `build`, `flow`, `spotlight`, `overload`, `scale`, `drill`, `swap`, `result`.
  Written stories live in `data/stories.yml`, keyed by diagram id or `<work>_f<frame>`. Diagrams without one get a
  default story built from their own labels and reading points (no invented text or numbers).
- **Validation** (`R/diagram_story.R`): unknown ids and moves are dropped or shown as spotlight, hops without a link are
  re-routed (max 4 hops) or dropped, `scale` must follow an `overload`, `drill` needs 2-5 parts, at most 14 scenes. Every
  change appears in the notes under the player.
- **Motion** (`www/js/dg_story.js`, plain SVG + JS, no libraries): one clock drives everything, so pause and speed act on
  the same timeline; packets travel the drawn paths at a constant 160 px/s (at 1x); blocks pulse on arrival; fan-out
  splits packets along every outgoing link; state lives in SVG attributes on a clone of the diagram; it is
  deterministic (same story and clock, same frame) and respects `prefers-reduced-motion`.

## Conventions

- Page numbers in fact tables refer to the bound *MBA Works and Essays* volume. For presentations they are slide numbers (`page_basis: deck`).
- Where the official brief was not available, the guidelines tab says the task is described as addressed in the submission.
- R sources are ASCII. Plotly and DT are always called with `plotly::` / `DT::`.

## If something goes wrong: the app log

The app writes a record of what it does to `~/.jbs_mba_app/app_log.txt`
(on Windows usually `C:/Users/<you>/Documents/.jbs_mba_app/app_log.txt`).
It covers start-up, the drives found for Browse..., the folders picked, scans, and any error or warning.
Each line is written to disk at once, so if the app stops, the last line shows the last step.
The same lines appear in the RStudio console, and the latest 25 are shown in Admin > Log and failures.
Each extraction run also keeps its own log in `<output folder>/_index/log.txt` and `worker_output.txt`.
While the app is open, every line of that log is also printed live in the RStudio console (`[JBS extract] START [62/1019] ...`,
`DONE ... in 1.4 s, 12,345 characters`), with a warning every 30 s when one step takes long, and a message if the background run dies.

## Choosing which files to read

Admin > Extraction settings has a tick box per file format (PDF, Word, PowerPoint, Excel, text notes, data and code, web pages,
images, Google links, anything else) and an optional size limit. Unticked formats are skipped completely; the scan reports how many
files were skipped. Press Scan folders after changing them; finished work on the files you keep is not redone.

## When a run seems stuck

Admin > Run shows a "What is happening now" panel while a run is going: the file, the sub-step, how long the step has run,
the background process (alive, CPU %, memory, helper programs such as LibreOffice) and a verdict:
"working" (CPU busy), "working slowly" (slow disk / Google Drive) or "waiting: not using CPU" (a file Google Drive is
downloading, or a locked or unreachable file). The same is printed in the RStudio console every 30 s.

- Stop now: ends the run at once; the step in progress is redone on resume.
- Skip this file: ends the step, marks the file as failed (Retry failed parts tries it again) and carries on.
- Time limit per step (default 10 min): a step running longer is stopped, marked failed and the run carries on by itself.

## Unit tabs (course content)

Each course's units come from `data/units/<course id>.json` (rendered by `R/units.R`). Tabs appear in this order:
Course & guidelines | Introduction / Pre-reading | Unit 1..n | Master class | Practice & cases | Readings | Project | Assessment |
your written works | Exam preparation | Frameworks. "Unit" is used for both units and weeks.

A tab holds: title, tagline, topics, headline figures, lead, sections, key concepts, formulas, a worked example, cases,
visuals (any diagram type, animated, or chart type including `line` for curves), takeaways, self-test questions,
links to your works, and the list of source files from the extracted course material it is based on.
All four terms are written from the course extracts: 30 courses and 177 tabs. Courses that are not organised in units
(the Global Consulting Project, the Summer Individual Project) have tabs that follow the project's own stages instead.
Course codes come from the handbook and from the course files themselves (MBA132, MBA141, MFIN19, and from the case
licence lines MBA96 and MFIN16); Private Credit has no code in the documents provided. Personal documents (the property
check-out and inventory reports, a payment form, the internship agreement, CV books, consent forms) are left out.

## Look and feel

`www/css/theme.css` is loaded after `global.css` and sets the visual language: a dark navy-to-teal gradient shell, gold
accents, heroes with a gold glow, dark stat cards with gold Playfair figures, panels with coloured gradient headers
(study notes in navy, key concepts in gold, formulas in dark, takeaways in green, cases in teal, check-yourself in blue),
gold-ruled tables, insight boxes and numbered strips. Change colours there without touching the R code.

## Full text of the written works
Each written work has a **Full text** pill (essays) or a **Slide by slide** pill (presentations) beside Summary. It shows:
- the whole submitted text, with a contents box that follows you as you scroll;
- numbered headings, tables and the reference list;
- word, section, reference and table counts.

How it is made:
- The text is pulled from the original PDFs with pdfplumber. There is no OCR and no paid API.
- It is stored as `data/fulltext/<work>.json`. Cover-sheet lines are dropped.
- Image-only slides (for example the Six Sigma deck) carry little text, because there is no OCR.

The Insights pill gains three charts made from this text:
- for essays, "Where the words go" (words per section) and a breakdown of the references by type;
- for decks, text density slide by slide.

The full text is included in Search: results are labelled "Full text", with a snippet around your term.

## Richer course tabs
Three things add to the content of each unit tab.
- **Extras:** `content/extra/<course>.py` adds extra study-note sections, concepts, cases, worked examples, formulas, questions and diagrams to the tabs of a course. They are added to the main content file, not substituted for it.
- **Automatic visuals:** every tab also gets these, built from its own content:
  - a roadmap of its sections;
  - a concept map;
  - a comparison table of its cases;
  - a "what to get right" list for project, assessment and exam tabs.
- **Totals:** 177 tabs carry 744 visuals and about 98,000 words of notes. The full texts of the works add about 68,000 words.

## Speed: tabs load when opened
Unit, written-work and Frameworks tabs are built the first time they are opened. The built tab is then cached for the rest of the session and for later visitors. So:
- the first page loads in a few seconds, instead of building all 744 visuals up front;
- a brief "Loading…" appears the first time a tab opens.

The helpers are `lazy_tab()` and `register_lazy_tabs()` in `R/views.R`.

## Version 2.0: study tools, compendium and explanations

- **Self-contained.** Fonts (Nunito, Playfair Display, JetBrains Mono, with their licences), KaTeX and the Ace editor are inside `www/`; the app makes no call to Google Fonts or a CDN and works offline. In RStudio's viewer, external links open in your browser.
- **Concepts & formulas** (15 courses): key ideas, every formula written in LaTeX with an explanation, step-by-step derivations (Back / Next step / Show all), a worked example, charts, common mistakes and takeaways.
- **Simulator** (23 courses): NPV/IRR, WACC and leverage, Black-Scholes, efficient frontier, VC method, FX parity, prospect theory, market equilibrium, Cournot, regression, newsvendor, queues, Six Sigma, inference, private credit, LBO, DuPont, customer lifetime value, Bass diffusion, ZOPA, Taylor rule, principal-agent and M&A accretion/dilution. Each has a guide: what to try and what to notice.
- **Code lab** (12 R exercises): edit the code and press Run; it runs in a separate R process and is checked against the expected answer. Hints and a solution are available.
- **Self-check** (all 30 courses): five questions and an exit question per course, with feedback. Results feed **Tools > My progress** (Not started, In progress, Competent, Mastered).
- **Explanations everywhere.** Every diagram and chart (757) opens with "What you will see"; all 197 study-note formulas have LaTeX and a description; concepts and formulas show the passage from the course material or from your own work where they are discussed.
- **Start Here > Works & Essays.** The numbered compendium (letter edition, v2, 201 pages): dedication and introduction (English and Spanish), the Lanvern Prize, the index of the 20 works with pages and hand-in dates linked to each work, and a word-by-word coverage review against the app. Page numbers on every work and in fact tables now refer to this edition. The MBA130 op-ed carries the prize badge.
- Tests: `Rscript tests/test_app.R` now also checks the study tabs, simulators, labs, compendium page ranges and that nothing is loaded from the internet.
