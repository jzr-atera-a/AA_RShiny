# content/g8_api.R — Main group 8: API connections and the Design Studio

CONTENT$g8 <- list(
  id = "g8", title = "API & Design Studio", fa = "plug", icon = "\U0001F50C", phases_label = "Applies every phase",
  tagline = "Connect Claude and BigQuery, then generate agent architectures for specific commercial problems from the app's templates.",
  lead = "This group connects the app to two services. <b>Claude</b> reviews your lab code, gives feedback on exit checks and generates designs. <b>BigQuery</b> stores your progress and designs in <code>atera-2.business_strategy</code> (tables prefixed <code>aia_</code>) and gives the Studio your real table schemas. The <b>Design Studio</b> crosses twelve commercial problems with eight architecture templates. Draft offline from a template, or let Claude adapt it under your constraints. Every result is validated, animated like the architecture tabs, priced and saved.",
  outcomes = list(
    list(icon = "\U0001F511", title = "Connect safely", body = "Keys are read where you keep them (environment or keys folder) and never written by the app."),
    list(icon = "\U0001F5C4", title = "Keep everything", body = "Offline-first storage with automatic BigQuery sync across devices."),
    list(icon = "\U0001F3D7", title = "Design for a real business", body = "Problem \u00D7 template \u00D7 constraints \u2192 an animated architecture with KPIs, risks, eval plan and cost."),
    list(icon = "\U0001F9EA", title = "Trust but verify", body = "Generated designs pass the same validator as the course diagrams, with one automatic repair round.")),
  books = c("Huyen (2025), ch. 10 (AI engineering architecture)", "Koenigstein (2026), ch. 7 (deploying agents in products)", "Stratis (2026) for MCP integrations"),
  refs = c("anthropic_api", "bigquery_docs", "huyen2025", "koenig2026", "mcp2026"),
  how = list("Open <b>Claude Connection</b> and press <i>Test connection</i>.", "Open <b>BigQuery Connection</b> and press <i>Connect</i>; the app works offline until then.",
             "In the <b>Design Studio</b>, pick a problem, a template and constraints, then draft or generate.", "Save designs; find them in <b>Saved Designs</b>, synced to <code>aia_designs</code>."),
  overview = flow("API connections and the Design Studio", c(you = "You", app = "This app", svc = "Services", out = "Outputs"),
    nodes = list(N("you", "You", "learner and designer", "actor", "you", 1),
                 N("studio", "Design Studio", "problem \u00D7 template", "process", "app", 1), N("check", "Validator", "flow_check + repair", "guard", "app", 2), N("store", "Store", "offline first", "store", "app", 3),
                 N("claude", "Claude API", "feedback and designs", "external", "svc", 1), N("bq", "BigQuery", "aia_ tables, schemas", "external", "svc", 3),
                 N("design", "Animated architecture", "KPIs, risks, cost", "data", "out", 1), N("prog", "Progress everywhere", "synced", "monitor", "out", 3)),
    edges = list(E("you", "studio"), E("studio", "claude", "strict JSON", "control"), E("claude", "check", "draft"), E("check", "design"), E("bq", "studio", "schema", "control"), E("design", "store", "save"), E("store", "bq", "sync", "event"), E("store", "prog")),
    steps = list(S("Choose a problem and template", "Twelve commercial problems, eight architecture templates.", c("you", "studio"), "you>studio"),
                 S("Claude adapts the template", "A strict-JSON prompt with your constraints and, optionally, BigQuery schemas.", c("studio", "claude", "bq"), c("studio>claude", "bq>studio")),
                 S("Validate before showing", "The same checks as the course diagrams; one repair round if needed.", c("claude", "check", "design"), c("claude>check", "check>design")),
                 S("Save and sync", "Designs and progress go to BigQuery when connected.", c("design", "store", "bq", "prog"), c("design>store", "store>bq", "store>prog")))),
  topics = list(
    list(id = "g8_claude", short = "Claude Connection", title = "Claude Connection", icon = "\U0001F916", fa = "robot", phase = "Setup",
         summary = "Connect to the Claude Messages API, choose a model, test it, try prompts in the playground and see token usage.", custom = "claude_page", no_mastery = TRUE,
         reading = list(books = list(list(ref = "huyen2025", ch = "5 (Prompt Engineering)", why = "Writing system prompts and structured outputs.")), beyond = list("Anthropic API documentation: Messages, models, prompt caching and batch processing."), refs = c("anthropic_api"))),
    list(id = "g8_bigquery", short = "BigQuery Connection", title = "BigQuery Connection", icon = "\U0001F5C4", fa = "database", phase = "Setup",
         summary = "Connect with a service-account key, sync progress and designs to atera-2.business_strategy, explore table schemas and read the sync log.", custom = "bq_page", no_mastery = TRUE,
         reading = list(books = list(list(ref = "huyen2022", ch = "3 (Data Engineering Fundamentals)", why = "Storage formats, data models and pipelines.")), beyond = list("Google Cloud BigQuery documentation and the bigrquery R package."), refs = c("bigquery_docs"))),
    list(id = "g8_studio", short = "Design Studio", title = "Design Studio: Architectures for Commercial Problems", icon = "\U0001F3D7", fa = "compass-drafting", phase = "Applies every phase",
         summary = "Pick a commercial problem, an architecture template and constraints; draft offline or generate with Claude; get an animated architecture, business case, evaluation plan and cost.", custom = "studio_page", no_mastery = TRUE,
         reading = list(books = list(list(ref = "huyen2025", ch = "10 (AI Engineering Architecture)", why = "Building up an AI application step by step."), list(ref = "koenig2026", ch = "7 (Deploying Agents)", why = "Production concerns for each design."),
                                     list(ref = "albada2025", ch = "4\u20137 (tools, orchestration, multi-agent)", why = "Choosing between the templates.")), beyond = list("Use the Architecture tabs of groups 2\u20136 to understand each template's parts."), refs = c("anthropic2024", "mcp2026", "langgraph_docs"))),
    list(id = "g8_notebook", short = "Notebook Builder", title = "Notebook Builder: Writer and Verifier Agents", icon = "\U0001F4D3", fa = "book-open", phase = "Applies every phase",
         summary = "Run the writer \u2192 kernel \u2192 verifier system live: plan a notebook, watch each cell drafted, executed and reviewed, approve risky cells, and download the notebook. Demo mode needs no key.", custom = "nb_page", no_mastery = TRUE,
         reading = list(books = list(list(ref = "lanham2025", ch = "4", why = "Multi-agent systems that write and check code.")), beyond = list("Case study: Capstone & Roadmap \u2192 Case Study: Notebook Builder."), refs = c("jupyter_client", "anthropic_msgs"))),
    list(id = "g8_saved", short = "Saved Designs", title = "Saved Designs", icon = "\U0001F5BC", fa = "images", phase = "Applies every phase",
         summary = "Browse, reopen, present and export every design you saved, stored locally and in BigQuery table aia_designs.", custom = "saved_page", no_mastery = TRUE,
         reading = list(books = list(list(ref = "huyen2022", ch = "11 (the human side of ML)", why = "Presenting designs to stakeholders.")), beyond = character(0), refs = c("bigquery_docs")))
  )
)
