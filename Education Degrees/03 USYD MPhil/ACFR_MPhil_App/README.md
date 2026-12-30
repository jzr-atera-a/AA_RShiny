# ACFR · MPhil in Bayesian Learning applied in Robotics

R Shiny app for the **Master of Philosophy in Bayesian Learning applied in Robotics** (School of Engineering and IT, The University of Sydney), in the palette of the Australian Centre for Field Robotics logo.

## Run it

1. Install R (4.1 or later) and, once, the packages:
   ```r
   install.packages(c("shiny", "shinydashboard", "jsonlite", "htmltools", "plotly", "DT", "ggplot2"))
   ```
2. Open `app.R` in RStudio and press **Run App**, or from this folder:
   ```r
   shiny::runApp(".")
   ```

The app works offline. Equations are typeset with KaTeX, which is bundled with the app.

**Extract material** also needs these packages: `pdftools`, `xml2`, `callr`, `processx` and `shinyFiles` (optional, for the Browse… buttons). LibreOffice is optional; it converts .doc and .ppt files.

## Sidebar

| Group | Contents |
|---|---|
| Home · Programme · My progress | The degree at a glance, how the research fits together, and your self-assessment results |
| **Modules** | 1 Algorithmic Foundations of Modern Robotics · 2 Articles-Papers · 3 Books · 4 Complementary Material, built from the text extracted from your folders |
| **Research Thesis** | *Active Bayesian Learning of Dynamic Systems*: an at-a-glance page plus one entry per chapter |
| **Research Publications** | *Multi-Task Learning with Maximum Information Gain* (ICRA): an at-a-glance tab and one horizontal tab per section |
| **PostDoc Research Publications** | *Condition Monitoring of Brushless DC Motors* (Montevideo, Uruguay) and *Bearing & Gear Fault Detection with Adaptive Features* (Besançon, France), one entry each with horizontal section tabs |
| Tools | **Extract material** (reads your folders and writes one text file per group: Modules, Thesis, Publications, Other) and About |

Each module page has these horizontal tabs: Overview, one tab per folder of your material, Animated diagram, Concepts & formulas, Simulator, Self-assessment and Bibliography.

| Module | Folder tabs |
|---|---|
| 1 Algorithmic Foundations of Modern Robotics | Probability and Information (formerly *Hugh*) · Kalman Filter · Machine Learning · SLAM |
| 2 Articles-Papers | Blimp · Collab Dec Making Group · FR · GP · Ind Perspect · Info Gain Entropy · Machine Learning Group · Mining · P Interest · Relevance · RL · Single GP project · Vision-Lasers |
| 3 Books | Sutton98 – RL · Bishop 2006 – PRML · Rasmussen 2006 – GPML · Russell & Norvig 2nd ed |
| 4 Complementary Material | My Maps · Research Methods in Engineering · RL and Gaussian Processes |

Every folder tab ends with **Source material**: the files of that folder and the text already extracted from them
(`data/sources/<module>/<tab>.json`). Your own work and the course material are shown in full; third-party papers by
their outline and first-page text; books by their structure only. MATLAB code, MindManager maps, PostScript and scanned
PDFs had no text layer, so they are listed by name.

## How the research apps are included

The four original single-file apps live unchanged in `papers/`. `R/papers.R` evaluates each one in its own environment and makes only three mechanical changes:

- every input and output id gets the paper's prefix, so two papers can both use an id such as `ref_table`;
- the teal palette is mapped to the ACFR palette;
- the MathJax pieces are typeset with KaTeX.

Every section, equation, table and chart is kept. The at-a-glance pages (`R/glance.R`) add headline numbers, contributions, an animated pipeline, the key equations and charts. Those charts are redrawn only from values stated in each work.

The original plots that redraw signals or curves are illustrative reconstructions; each research page says so in its banner.

## Adding content

- **A module:** add one entry to `data/plan.json`, one file `data/units/<id>.json` (see `AF.json` for the format) and, optionally, `data/sources/<id>/<tab>.json` for the source panels.
- **A paper:** put its single-file Shiny app in `papers/` and add one line to `PAPERS` in `R/papers.R`.

## Palette

| ACFR indigo | ACFR sky blue | ACFR periwinkle | ACFR red | White |
|---|---|---|---|---|
| `#324CA0` | `#3E8CCA` | `#5570B5` | `#EE243C` | `#FFFFFF` |

Red is used only for accents and for faulty classes.
