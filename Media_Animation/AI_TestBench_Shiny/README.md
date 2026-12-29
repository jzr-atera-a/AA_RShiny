# AI Video Studio (AI Test Bench v4)

A professional R Shiny studio for making short AI films and vertical shorts from an ordinary Windows laptop. Every model runs in the cloud, while ffmpeg does assembly, captions and finishing on your computer. Free options are chosen by default, and every paid request shows its price, in dollars and in the provider's own units, before it runs.

## Quick start (Windows)

1. Install R (https://cran.r-project.org) and RStudio Desktop.
2. Unzip this folder anywhere, open it in RStudio, and run:
   ```r
   source("install_packages.R")
   ```
3. Install ffmpeg for assembly and shorts. In PowerShell: `winget install Gyan.FFmpeg`. Then restart RStudio.
4. Add keys to `~/.Renviron` (copy `.Renviron.example`), or paste them into **Settings → Connections** for one session.
5. Open `app.R` and click **Run App**.

Optional tools:
- **Free word-timed captions:** Python 3, then `pip install faster-whisper`.
- **Shorts Studio skills:** Node.js 20+, Git and Claude Code.

## Pages

| Section | Page | What it does |
|---|---|---|
| Create | **Studio overview** | Spend, jobs and rendered shots at a glance; the production pipeline (click any step); recent outputs; readiness of every provider and tool. |
| | **Storyboard** | Plan → Character & look → Shots & render. Free Gemini or Claude planning, a Nano Banana character reference, start frames, an editable shot list, a visual frame and render strip, and background rendering with re-rolls. Projects save, load and autosave. |
| | **Shorts** | A Quick Short (script, built-in or ElevenLabs voice, word-by-word captions, 1080 × 1920 render in a phone preview), or the open-source Shorts Studio skill pack run through Claude Code. |
| Generate | **Image · Nano Banana** | Nano Banana 2, Pro, Lite or legacy at 512 to 4K, up to 14 references, editing by instruction, and a clickable version history. OpenAI is also available. |
| | **Video** | Single-shot tests with Kling 3.0, Wan 2.2 (open-source) or Gemini Omni Flash, from text or from a start frame. |
| | **Claude** | Chat with role presets and hand-off to the Image and Video pages. |
| Finish | **Assembly & finishing** | ffmpeg join with crossfades, fades, music and 720p to 4K export; Real-ESRGAN and RIFE on fal.ai, or free local equivalents. |
| Operate | **Jobs** | Background renders with live progress, details, errors and cancel. |
| | **Costs** | Budget calculator with a chart, a full price list with free alternatives, and spend by provider. |
| | **Usage & spend** | Charts and a ledger of every call, with CSV export. |
| | **Settings** | Connections and live model lists, the budget guard and when to ask before paying, prices, fal.ai endpoints, and ffmpeg. |

The header shows what is connected (Claude, Gemini, fal.ai, ffmpeg), how many jobs are rendering, and spend against the budget. Click a pill to jump to the page that manages it. The sidebar footer shows the session budget meter.

## Architecture

The app follows the same pattern as the DALL-E sample apps (a module registry, an R6 loader, and a `ui.R`/`server.R` pair per module), with a separate service layer and design system.

```
app.R                          dashboard shell built from the registry; header, sidebar, confirmation dialog, job poller
global.R                       packages, folders, service layer, then modules via the loader
install_packages.R             one-time setup
modules/
  _module_registry.yml         pages: id, name, section, icon, accent colour, order
  <id>/ui.R                    <id>_ui(id): the page layout
  <id>/server.R                <id>_server(id, st, ...): the page logic
R/
  module_loader.R              ModuleLoader (R6): reads the registry, sources modules, builds menu, pages, servers
  ui_kit.R                     design system: hero, cards, KPIs, cost chips, status, media frames, steps, tables, charts
  state.R                      shared session state and readiness
  providers.R, costs.R         model catalogue, prices, provider units, free-first rules, ask-before-paying
  http.R                       requests with safe retries
  api_claude.R, api_gemini.R, api_openai.R, api_fal.R     API clients
  ffmpeg.R, captions.R, voice.R                            local media tools
  jobs.R                       background jobs (callr): queue, limit, progress, cancel, results
  shorts_studio.R              Claude Code skill runner
  ledger.R, project.R          spend ledger, projects and autosave
  _disable_autoload.R          stops Shiny auto-sourcing R/ (global.R loads it in order)
www/css/app.css                the stylesheet (one accent colour per page via --gc)
www/js/app.js                  navigation, chart resizing, Ctrl+Enter to send
tools/whisper_words.py         faster-whisper word timings
tests/                         eight test scripts
```

**To add a page:** create `modules/<id>/ui.R` and `server.R`, then add an entry to the registry. The sidebar, page and server wiring follow automatically.

## Money: free first, and you see the price first

- **Free:** ffmpeg assembly and finishing, faster-whisper captions, the built-in voice, Shorts Studio rendering, and Gemini Flash planning (on a free-tier key).
- **Paid:** Nano Banana images, Kling, Wan and Omni video, fal.ai upscaling and RIFE, ElevenLabs beyond its free credits, and the Claude API.
- **Confirmation:** each paid request opens a confirmation showing its price. Change the threshold under Settings → Budget & behaviour.
- **Budget guard:** a job is refused if spend plus queued jobs plus the new job would pass the cap.

## Tests (no keys, no internet)

```
Rscript tests/test_offline.R      # architecture, costs, request bodies, parsers, retries, budget
Rscript tests/test_ffmpeg.R       # real ffmpeg assembly and finishing
Rscript tests/test_http.R         # API code against a local fake fal.ai, Gemini and ElevenLabs (needs Python)
Rscript tests/test_jobs.R         # real background processes; Storyboard, Image, Video and Shorts wiring
Rscript tests/test_tabs.R         # Assembly, Settings, Costs, Jobs and Usage pages
Rscript tests/test_app.R          # the whole app: modules, header, job poller, paid-request dialog
Rscript tests/test_shorts.R       # real voiceover and captioned 1080 × 1920 renders
Rscript tests/test_claude_code.R  # Shorts Studio runner with a stand-in claude command (macOS/Linux)
```

## Known limits

- Prices and model IDs change. Check them in Settings; the Omni Flash price is an assumption.
- The Gemini free tier is only free on a key without billing.
- Shorts Studio needs Claude Code 2.1.259+ for its "never stop for permission" option. Untick it under Advanced on older versions.
