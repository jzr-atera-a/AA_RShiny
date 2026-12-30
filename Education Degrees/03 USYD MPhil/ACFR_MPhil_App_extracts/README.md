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
| **Modules** | One entry per module. Module 1 is a generic template, ready to be populated |
| **Research Thesis** | *Active Bayesian Learning of Dynamic Systems*: an at-a-glance page plus one entry per chapter |
| **Research Publications** | *Multi-Task Learning with Maximum Information Gain* (ICRA): an at-a-glance tab and one horizontal tab per section |
| **PostDoc Research Publications** | *Condition Monitoring of Brushless DC Motors* (Montevideo, Uruguay) and *Bearing & Gear Fault Detection with Adaptive Features* (Besançon, France), one entry each with horizontal section tabs |
| Tools | **Extract material** (reads your folders and writes one text file per group: Modules, Thesis, Publications, Other) and About |

Each module page has these horizontal tabs: Overview, one tab per main topic, Animated diagram, Concepts & formulas, Simulator, Self-assessment and Bibliography.

## How the research apps are included

The four original single-file apps live unchanged in `papers/`. `R/papers.R` evaluates each one in its own environment and makes only three mechanical changes:

- every input and output id gets the paper's prefix, so two papers can both use an id such as `ref_table`;
- the teal palette is mapped to the ACFR palette;
- the MathJax pieces are typeset with KaTeX.

Every section, equation, table and chart is kept. The at-a-glance pages (`R/glance.R`) add headline numbers, contributions, an animated pipeline, the key equations and charts. Those charts are redrawn only from values stated in each work.

The original plots that redraw signals or curves are illustrative reconstructions; each research page says so in its banner.

## Adding content

- **A module:** add one entry to `data/plan.json` and one file `data/units/<id>.json`. The template `MOD01.json` shows the format.
- **A paper:** put its single-file Shiny app in `papers/` and add one line to `PAPERS` in `R/papers.R`.

## Palette

| ACFR indigo | ACFR sky blue | ACFR periwinkle | ACFR red | White |
|---|---|---|---|---|
| `#324CA0` | `#3E8CCA` | `#5570B5` | `#EE243C` | `#FFFFFF` |

Red is used only for accents and for faulty classes.
