# AgentForge Academy (v1.2.0)

An R Shiny app built from the *AI agents and model building: 2027 study plan*. It covers 40 weeks, phases 0–10, and 14 main groups (78 topics) in two sidebar tracks: **AI agents** (10 groups in 6 collapsible families) and **Machine learning systems** (4 groups).

| # | Main group | Plan phases | Topics |
|---|---|---|---|
| 1 | Foundations | 0–1 | Prerequisites · Transformers · Post-training & sampling · Reasoning models |
| 2 | Agent Architectures | 2, 5 | Agent loop · Workflow patterns · Planning & reflection · Multi-agent |
| 3 | Tools, MCP & Memory | 3–4 | Tool design · MCP · RAG · Memory |
| 4 | Build Your Own Models | 6 | Data · SFT/LoRA · DPO · RL/GRPO · Serving & quantisation |
| 5 | Evaluation & Observability | 7 | Metrics & eval sets · LLM-as-judge · Benchmarks & error analysis · Tracing |
| 6 | Production & Security | 8–9 | Architecture & reliability · Cost engineering · Threat modelling · Governance & red teaming |
| 7 | Capstone & Roadmap | 10 | Capstone · 40-week calendar · 2027 watch list · Case study: Notebook Builder · My progress |
| 8 | API & Design Studio | all | Claude connection · BigQuery connection · Design Studio · Notebook Builder (live) · Saved designs |
| 9 | Top 16 AI Use Cases | applied | Ranking & evidence · Build & operate · Customer & revenue · Knowledge & insight · Documents & regulated industries · Plan, learn & create |
| 10 | Frameworks in Action | companion to 1–8 | Frameworks compared · Behavior trees · Prompting techniques · Pipelines & DAGs · Chat UIs & state · API change & migration |

Each group opens with an **Introduction** page. It has an animated overview diagram, outcomes, topic cards, where the group sits in the 40 weeks, your progress, and a **Harvard-style citation box** with a copy button.

Each learning topic has six horizontal subtabs:

1. **Learn**: concept cards, tables, formulas, pitfalls and takeaways.
2. **Architecture**: an animated diagram with Play, step and speed controls, tokens moving along the active edges, and SVG/PNG export. Below it are design decisions and a table of components.
3. **Interactive**: Plotly simulators and calculators.
4. **Code Lab**: Python and R exercises in the Ace editor, checked by hidden tests. Each test compares your result with the reference solution's. There are progressive hints and an optional review by Claude.
5. **Check & Feedback**: a quiz with explanations, an exit check (reveal the key points, then score yourself; Claude can also give feedback), and a mastery card that says what to do next.
6. **Read & Cite**: book chapters, further reading and Harvard references.

The course content includes 181 code labs, 311 quiz questions and 67 topic diagrams, plus group overviews, 16 use-case architectures and 4 industry case-study architectures.

## Top 16 AI Use Cases (group 9)

Each use case is ranked using global evidence and shown with a distinct, documented architecture from a different industry.

- **Statistics:** McKinsey Global Surveys (2025, 2026), Menlo Ventures (2024, 2025), LangChain (2024, 2026), OpenAI/NBER *How people use ChatGPT* (2025) and the Anthropic Economic Index (2025, 2026).
- **Architectures:**

  | Use case | Architecture source |
  |---|---|
  | Coding | GitHub Copilot coding agent |
  | IT operations | Azure SRE Agent |
  | Workflow automation | OpenAI Agents SDK on Temporal |
  | Customer service | Amazon Connect with Amazon Q in Connect |
  | Sales | Salesforce Agentforce (Atlas Reasoning Engine) |
  | Marketing | AWS generative AI marketing portal |
  | Enterprise search | Baseline Microsoft Foundry chat |
  | Deep research | Anthropic's multi-agent research system |
  | Data analytics | Uber QueryGPT |
  | Productivity | Microsoft 365 Copilot |
  | Document processing | AWS accelerated IDP |
  | Legal | Harvey agentic search |
  | Clinical documentation | AWS HealthScribe |
  | Demand forecasting | Google Cloud retail forecasting |
  | Tutoring | Khanmigo |
  | Creative generation | Adobe Firefly Services |

- **Layout:** the sidebar has an evidence overview and five clusters. Each cluster has one horizontal tab per use case, containing sourced statistics, an animated architecture (it plays and loops automatically, with dots showing data moving along each connection), a data-architecture table, design decisions, a components table and a Harvard source list with URLs.
- **Checks:** `tests/validate.R` confirms there are 16 unique ranks, that every architecture diagram is valid and distinct, and that every statistic's source exists and has a URL.

## Frameworks in Action (group 10) and the Notebook Builder

Group 10 integrates the *AI Agents in Action* study suite (Lanham, Manning, 2025). Every dated fact was re-checked on 27 December 2026:

- the OpenAI Assistants API shut down on 26 August 2026 (replaced by Responses and Conversations);
- AutoGen and Semantic Kernel are in maintenance mode, and Microsoft Agent Framework 1.0 (April 2026) is their successor;
- Prompt Flow retires on 20 April 2027;
- LangChain 1.0 and Gradio 6 are breaking releases;
- several of the book's model ids are shut down.

The group includes a behavior-tree simulator, a prompting-technique explorer, a DAG critical-path scheduler, a conversation-cost simulator and a verified deprecation timeline.

The **Notebook Builder** (adapted from the Notebook Builder Dashboard) appears in two places:

- **Case study** under Capstone & Roadmap: an animated architecture, a run simulator and four labs.
- **Live tool** under API & Design Studio: planner → writer → static risk guard → Jupyter kernel → verifier, with circuit breakers, human checkpoints, pause/stop and resume, a live diagram and `.ipynb` download.
  - Runs are stored in `data/nb_runs/`.
  - **Demo mode** runs scripted agents and needs no API key.
  - **Live mode** needs `pip install anthropic jupyter_client ipykernel`.
  - **Your key:** read in place and passed to the worker only through its environment. It is never written to any file.
  - Generated code runs on your machine, so use a dedicated virtual environment.

## Sidebar layout (v1.1)

Groups keep their ids (g1–g14), so saved progress is unaffected. The sidebar is defined by `SUPERS` and `TRACKS` in `global.R`:

| Track | Family | Groups |
|---|---|---|
| AI agents | Model Foundations | Foundations (g1), Build Your Own Models (g4) |
| | Agent Design & Frameworks | Agent Architectures (g2), Frameworks in Action (g10) |
| | Tools, MCP & Memory | g3 |
| | Evaluate, Ship & Secure | Evaluation & Observability (g5), Production & Security (g6) |
| | Top 16 AI Use Cases | g9 |
| | Build Studio & Capstone | API & Design Studio (g8), Capstone & Roadmap (g7) |
| Machine learning systems | — | ML System Design (g11), Recommender Systems (g12), ML Design Patterns (g13), MLOps & Production ML (g14) |

A family collapses as one item; inside it, each group collapses again.

## AI Engineering and Frontier AI research integration (v1.2)

Content from the AI Engineering Prep app (Huyen, 2025, ch. 1–10) and the MTS Frontier AI Prep app was placed in existing groups, some of them renamed. No new groups were added.

| Group (renamed) | New topic | Source |
|---|---|---|
| Foundations & AI Engineering (g1) | The AI Engineering Stack: scaling laws, MoE, planning | Huyen ch. 1–2 |
| Evaluation & Research (g5) | Model Selection & Comparative Evaluation (Bradley–Terry arena) | Huyen ch. 3–4 |
| | Research Signal Judgment (five checks, paired tests, power) | MTS research signal + stakeholder judgment |
| | Data Design, Rubrics & Raters (kappa, gold items, dedup) | MTS data design + Huyen ch. 8 |
| | From Failures to Evals, and feedback | MTS ops-to-research + Huyen ch. 10 |
| Production, Inference & Security (g6) | LLM Inference Optimisation (KV cache, batching, speculative decoding, routing) | Huyen ch. 9–10 |
| Capstone, Career & Interviews (g7) | Interview Studio: role maps, answer structure, 24-question bank, timed mock with structure scoring and optional Claude grading | Both apps |

Facts checked on 27 December 2026: Chatbot Arena (2023) uses a Bradley–Terry fit (since December 2023), and LMArena was renamed Arena on 28 January 2026.

## Machine learning systems track (groups 11–14)

Built from five apps: ML Design Prep (Huyen, 2022), ML System Design Prep (Babushkin and Kravchenko, 2025), Recommender Systems Code Lab (Falk, 2019), ML Design Patterns (Lakshmanan, Robinson and Munn, 2020) and ML Decision Engine v2. Agent-specific material from those apps was left out, because the agent groups already cover it.

- **g11 ML System Design**: framing and SLOs, data/leakage/feature stores, experiments (with a working run tracker), offline evaluation, the design interview, and a custom page with four case studies (banking NBA, social recommender, quant trading, AV readiness). Each case has a seven-stage animated architecture and its own tool: PCVL arbitration, a constrained slate, purged walk-forward folds and a readiness score.
- **g12 Recommender Systems**: implicit ratings, popularity and cold start, similarity and CF, content-based filtering and FunkSVD, evaluation, hybrids (FWLS) and BPR, and large-scale two-tower/ANN/multi-task/MMR.
- **g13 ML Design Patterns**: one topic per family of the 30 patterns, plus the **Decision Engine** (`R/ml_engine.R`). It scores the 48 methods in 12 families (the source app's header said 52; its data holds 48) and the 30 patterns, and includes a method atlas and a pattern relationship map. Company names in the source data's use-case examples were removed because they were unsourced.
- **g14 MLOps & Production ML**: deployment and compression, testing in production (canary, A/B, bandits), drift monitoring (PSI, KS, BBSE), continual learning, platform and maturity levels 0–2, and the ML test score.

Facts updated on 27 December 2026: Vertex AI is now part of Gemini Enterprise Agent Platform (22 April 2026); the FCA Consumer Duty has been in force since 31 July 2023; and the MLflow 3 and Feast documentation are cited.

## Run

```r
install.packages(c("shiny", "shinydashboard", "plotly", "jsonlite", "httr", "later"))
install.packages("bigrquery")      # optional, for BigQuery sync
shiny::runApp("AgentForge")
```

- **Python labs** need Python 3 on the PATH (or set `AF_PYTHON`). R labs use the running R session's `Rscript`.
- **Self-test:** run `Rscript tests/validate.R` from the app folder. It checks every diagram, runs each lab's solution (which must pass) and starter (which must fail), and validates all 96 Studio problem × template drafts.

## Feedback as you learn

- **Mastery per topic:** best quiz score 40 %, labs passed 40 %, exit self-assessment 20 % (checklists count where a topic has one).
- **Levels:** Not started, Learning, Proficient, Mastered.
- **Home page:** compares your mastery with the 40-week calendar (default start Monday 4 January 2027; change it under *Capstone & Roadmap → My Progress → Plan settings*). It lists overdue topics and suggests the next three things to do.

## Keys and storage

The app reads keys where you keep them and never writes them to disk or BigQuery.

- **Claude:** the app looks in this order:
  1. the `ANTHROPIC_API_KEY` environment variable;
  2. a `claude*.txt` / `anthropic*.txt` file containing a key that starts `sk-ant-`, in `LAT_CRED_DIR`, `C:/111_SecA/_q_api` or `C:/111_SecA`;
  3. a `claude*.json` / `anthropic*.json` file with an `api_key` field, in the same folders;
  4. a key pasted for the current session only.
- **Claude model:** the default is `claude-sonnet-5-6`. You can change it on the Claude page or with `AIA_CLAUDE_MODEL`.
- **BigQuery:** the app looks for a key in `AIA_BQ_KEY_FILE`, then `GOOGLE_APPLICATION_CREDENTIALS`, then any service-account JSON in the same keys folders.
  - It writes to `atera-2.business_strategy`, in tables `aia_events`, `aia_designs` and `aia_settings`, creating them if they are missing.
  - Override the targets with `AIA_BQ_PROJECT`, `AIA_BQ_DATASET` and `AIA_BQ_PREFIX`.
- **Offline first:** everything is saved to `data/aia_store.rds` (or `AIA_DATA_DIR`) and queued. When BigQuery connects, the queue is uploaded and remote rows are merged back in.

## Design Studio

The Studio crosses **12 commercial problems** with **8 architecture templates**.

- **Problems:** retail refunds, bank KYC, insurance claims, logistics exceptions, a SaaS churn analyst on BigQuery, catalogue enrichment, clinic scheduling, contract review, plant maintenance, a marketing analyst, an HR policy assistant, and telecom network operations (NOC).
- **Templates:** RAG assistant, tool-using agent loop, planner–executor, supervisor multi-agent, fine-tune/RL pipeline, evaluation and observability pipeline, guarded gateway, MCP integration hub.
- **Constraints you set:** volume, budget, p95 latency, prices, approval, data residency, and whether you use your own model.

There are two ways to get a design:

- **Draft from template** works offline and instantly.
- **Generate with Claude** sends a strict-JSON prompt. It can include your BigQuery table and column names (never row data).
  - The reply is checked with the same validator as the course diagrams, with one automatic repair round.
  - If generation fails, the app falls back to the template draft.

Every design comes with an animated architecture, a business case (KPIs, risks, controls, evaluation plan, build plan, cost against budget), a components table, and the prompt and JSON. Saved designs appear in **Saved Designs** and sync to `aia_designs`.

## Layout

```
app.R, global.R          entry point; global.R loads R/ and content/ into one environment
R/                       ui_kit, refs (Harvard), flow (diagram specs and validator), runner, store, claude,
                         feedback (mastery and pacing), topic, intro, viz_g1..g7, studio, api_pages, progress_page
content/g1..g8_*.R       all course content as data
practice/runner.py, runner_r.R   sandboxed lab runners (timeouts)
www/js/flow.js           diagram engine (lanes, orthogonal routing, steps, export); www/js/app.js; www/css/app.css
www/ace/                 bundled Ace editor (BSD licence), so labs work offline
tests/validate.R         content and lab self-test
```
