# R/studio.R — the Design Studio: commercial problems x architecture templates -> an animated architecture,
# a business case and an evaluation plan. Two routes: "Draft from template" (offline, instant) and
# "Generate with Claude" (strict JSON, validated with flow_check, one repair round, optional BigQuery schema context).

# ---- commercial problems --------------------------------------------------------------------------------------
P_ <- function(id, industry, title, brief, template, user, channel, data, records, action, tool_a, tool_b, task, kpis, risks, volume)
  list(id = id, industry = industry, title = title, brief = brief, template = template, kpis = kpis, risks = risks, volume = volume,
       vars = list(user = user, channel = channel, data = data, records = records, action = action, tool_a = tool_a, tool_b = tool_b, task = task))
PROBLEMS <- list(
  P_("retail_refunds", "Retail and e-commerce", "Refund and delivery support agent", "Resolve refund, return and late-delivery tickets within policy, escalating only exceptions to staff.", "tool_loop",
     "Customer", "Web chat", "Returns policy", "Order system", "Issue refund", "Look up order", "Track parcel", "ticket", c("Resolution without a person (%)", "Policy violations per 1,000 tickets", "Cost per resolved ticket", "CSAT"), c("Refunds above policy limits", "Injected instructions in customer messages"), 40000),
  P_("bank_kyc", "Banking", "KYC document review assistant", "Check onboarding documents against KYC rules, extract fields, and prepare a decision for an analyst to approve.", "plan_exec",
     "KYC analyst", "Case portal", "KYC rulebook", "Core banking CRM", "Flag for analyst", "Extract fields", "Sanctions check", "case", c("Analyst minutes per case", "Extraction accuracy", "False-clear rate", "Cases per analyst per day"), c("Approving a non-compliant customer", "Personal data leaving the region"), 15000),
  P_("insurance_claims", "Insurance", "First-notice-of-loss claims triage", "Read claim submissions and photos, classify severity and fraud signals, and route to the right handler with a summary.", "supervisor",
     "Claims handler", "Claims inbox", "Policy wording", "Claims system", "Route claim", "Read policy", "Fraud score", "claim", c("Time to first contact", "Routing accuracy", "Fraud caught per 1,000 claims", "Handler time saved"), c("Unfair denial from a wrong summary", "Bias across customer groups"), 25000),
  P_("logistics_exceptions", "Logistics", "Shipment exception desk", "Detect delayed shipments, find the cause from carrier events, and propose rebooking or customer messages.", "tool_loop",
     "Ops planner", "Ops dashboard", "Carrier SLAs", "TMS shipments", "Propose rebooking", "Carrier events", "Rate quote", "exception", c("Exceptions handled per hour", "On-time recovery rate", "Rebooking cost", "Customer notices sent on time"), c("Costly rebooking without approval", "Stale carrier data"), 60000),
  P_("saas_churn", "SaaS", "Churn analyst over BigQuery", "Answer account managers' questions about churn risk with SQL over the warehouse, charts and cited numbers.", "rag",
     "Account manager", "Slack", "Metric definitions", "BigQuery warehouse", "Post answer", "Run SQL", "Make chart", "question", c("Answer accuracy (checked SQL)", "SQL validity rate", "Time to answer", "Weekly active users"), c("Wrong numbers from a bad join", "Access to restricted tables"), 8000),
  P_("catalogue_enrich", "Retail and e-commerce", "Product catalogue enrichment", "Write titles, attributes and descriptions for new products from supplier sheets and images, in brand style.", "finetune",
     "Merchandiser", "PIM review queue", "Brand style guide", "Product catalogue", "Publish listing", "Read supplier sheet", "Image tagger", "product", c("Listings published per day", "Attribute accuracy", "Edit distance to final copy", "Search conversion"), c("Wrong safety attributes", "Copied competitor text"), 120000),
  P_("clinic_scheduling", "Healthcare administration", "Appointment scheduling assistant", "Book, move and cancel appointments by message, respecting clinician rules; no clinical advice.", "gateway",
     "Patient", "SMS and web", "Booking rules", "Scheduling system", "Book slot", "Find slots", "Send reminder", "booking", c("Bookings without staff", "No-show rate", "Wrong-slot rate", "Out-of-scope requests handed off"), c("Giving clinical advice", "Exposing another patient's data"), 30000),
  P_("contract_review", "Legal", "Contract clause review", "Compare incoming contracts with the company playbook, flag risky clauses and suggest fallback wording for a lawyer.", "rag",
     "In-house lawyer", "Document upload", "Clause playbook", "Contract repository", "Return redline", "Clause search", "Precedent search", "contract", c("Lawyer hours per contract", "Risky-clause recall", "False flags per contract", "Turnaround time"), c("Missed liability clause", "Confidential text sent to third parties"), 3000),
  P_("plant_maintenance", "Manufacturing", "Maintenance ticket assistant", "Turn operator reports and sensor alarms into diagnosed maintenance tickets with parts and steps from manuals.", "mcp_hub",
     "Maintenance tech", "Tablet app", "Equipment manuals", "CMMS work orders", "Create work order", "Sensor history", "Parts stock", "ticket", c("Mean time to repair", "First-time fix rate", "Ticket quality score", "Parts stock-outs"), c("Unsafe repair step", "Wrong machine identified"), 10000),
  P_("marketing_analyst", "Marketing", "Campaign performance analyst", "Explain campaign performance across channels, find anomalies, and draft budget shifts for approval.", "plan_exec",
     "Marketing lead", "Weekly report", "KPI definitions", "Ads and CRM data", "Draft budget shift", "Query spend", "Attribution", "report", c("Analyst hours saved", "Anomalies caught", "Forecast error", "ROAS change after shifts"), c("Spending changes without approval", "Over-claiming causality"), 2000),
  P_("hr_policy", "HR", "HR policy and benefits assistant", "Answer employee questions on leave, benefits and policy with citations, and open HR cases when needed.", "rag",
     "Employee", "Intranet chat", "HR policies", "HRIS", "Open HR case", "Policy search", "Leave balance", "question", c("Questions answered without HR", "Citation accuracy", "Case deflection", "Employee satisfaction"), c("Revealing other employees' data", "Out-of-date policy answers"), 20000),
  P_("telecom_noc", "Telecommunications", "Network alert triage", "Correlate network alarms, find probable root cause, and run safe runbook steps with engineer approval.", "evalobs",
     "NOC engineer", "Alert console", "Runbooks", "Network inventory", "Run runbook step", "Alarm history", "Topology lookup", "incident", c("Mean time to detect", "Mean time to resolve", "Correct root-cause rate", "Unsafe actions blocked"), c("Runbook step on the wrong node", "Alert storms overwhelming the agent"), 50000)
)
names(PROBLEMS) <- vapply(PROBLEMS, `[[`, "", "id")

# ---- architecture templates (skeletons with {placeholders} filled from a problem) -------------------------------
TEMPLATES <- list(
  rag = list(title = "Retrieval-augmented assistant", when = "Answers grounded in documents or data with citations.", steps_per_task = 3,
    risks = c("Ungrounded answers when retrieval misses", "Stale or conflicting sources"), evals = c("Retrieval recall@5 on 100 labelled questions", "Faithfulness judged against cited passages", "Refusal when no source supports the answer"),
    spec = flow("{task}: retrieval-augmented assistant", c(u = "User", app = "Application", ret = "Retrieval", gen = "Generation", ops = "Operations"),
      nodes = list(N("user", "{user}", "{channel}", "actor", "u", 1), N("api", "Assistant API", "auth, rate limits", "gateway", "app", 1), N("rewrite", "Query rewriter", "intent and filters", "model", "app", 2),
                   N("hyb", "Hybrid search", "BM25 + vectors, RRF", "process", "ret", 1), N("idx", "Index of {data}", "chunks with metadata", "store", "ret", 2), N("sys", "{records}", "{tool_a}", "service", "ret", 3),
                   N("rerank", "Re-ranker", "top 5 passages", "model", "gen", 1), N("llm", "Answer model", "cites every claim", "model", "gen", 2), N("chk", "Grounding check", "unsupported \u2192 refuse", "guard", "gen", 3),
                   N("trace", "Tracing", "spans, cost", "monitor", "ops", 1), N("eval", "Eval suite", "recall, faithfulness", "monitor", "ops", 2)),
      edges = list(E("user", "api"), E("api", "rewrite"), E("rewrite", "hyb", "query"), E("hyb", "idx"), E("rewrite", "sys", "{tool_a}", "control"), E("hyb", "rerank", "candidates"), E("rerank", "llm", "passages"), E("sys", "llm", "facts"),
                   E("llm", "chk"), E("chk", "user", "answer + citations"), E("llm", "trace", "spans", "event"), E("trace", "eval", "new cases", "feedback")),
      steps = list(S("{user} asks through {channel}", "The API authenticates and records a request id.", c("user", "api"), "user>api"),
                   S("Rewrite the question", "Add filters and expand terms so retrieval finds the right passages.", c("api", "rewrite"), "api>rewrite"),
                   S("Search {data} two ways", "Keyword and vector search combined with reciprocal rank fusion.", c("rewrite", "hyb", "idx"), c("rewrite>hyb", "hyb>idx")),
                   S("Fetch live facts", "Structured facts come from {records} through a tool, not from text.", c("rewrite", "sys"), "rewrite>sys"),
                   S("Re-rank and answer", "Only the best passages reach the answer model, which cites them.", c("hyb", "rerank", "llm", "sys"), c("hyb>rerank", "rerank>llm", "sys>llm")),
                   S("Check grounding", "Claims without support are removed or the assistant says it does not know.", c("llm", "chk", "user"), c("llm>chk", "chk>user")),
                   S("Trace and evaluate", "Every answer is traced; failures become eval cases.", c("llm", "trace", "eval"), c("llm>trace", "trace>eval"))))),
  tool_loop = list(title = "Tool-using agent loop", when = "Multi-step tasks that read and change business systems.", steps_per_task = 6,
    risks = c("Loops and runaway cost", "Wrong arguments to side-effecting tools"), evals = c("Task success on 150 golden tickets with state checks", "pass^5 for consistency", "Tool-argument validity rate"),
    spec = flow("{task}: tool-using agent", c(u = "User", rt = "Agent runtime", tools = "Tools (MCP)", ctl = "Controls", ops = "Operations"),
      nodes = list(N("user", "{user}", "{channel}", "actor", "u", 1), N("staff", "Staff reviewer", "exceptions", "actor", "u", 3),
                   N("loop", "Agent loop", "plan \u2192 act \u2192 observe", "process", "rt", 1), N("llm", "Model", "with tool schemas", "model", "rt", 2), N("mem", "Task state", "checkpoints", "store", "rt", 3),
                   N("ta", "{tool_a}", "read-only", "service", "tools", 1), N("tb", "{tool_b}", "read-only", "service", "tools", 2), N("act", "{action}", "side effect", "service", "tools", 3),
                   N("pol", "Policy check", "{data}", "guard", "ctl", 1), N("budget", "Budgets", "steps, tokens, time", "guard", "ctl", 2), N("appr", "Approval gate", "above limits", "guard", "ctl", 3),
                   N("trace", "Tracing", "", "monitor", "ops", 1), N("eval", "Eval suite", "state checks", "monitor", "ops", 2)),
      edges = list(E("user", "loop"), E("loop", "llm"), E("llm", "loop", "tool call", "control"), E("loop", "ta", "", "control"), E("loop", "tb", "", "control"), E("loop", "mem", "checkpoint", "event"), E("budget", "loop", "stop rules", "control"),
                   E("loop", "pol", "proposed action"), E("pol", "act", "within policy", "control"), E("pol", "appr", "exception"), E("appr", "staff", "ask", "control"), E("loop", "trace", "spans", "event"), E("trace", "eval", "new cases", "feedback")),
      steps = list(S("{user} opens a {task}", "The request starts an agent run with a budget.", c("user", "loop", "budget"), c("user>loop", "budget>loop")),
                   S("The model chooses a tool", "Schemas describe the tools; the model replies with a call.", c("loop", "llm"), c("loop>llm", "llm>loop")),
                   S("Read-only tools gather facts", "{tool_a} and {tool_b} cannot change anything.", c("loop", "ta", "tb"), c("loop>ta", "loop>tb")),
                   S("State is checkpointed", "A crash resumes from the last completed step.", c("loop", "mem"), "loop>mem"),
                   S("Actions pass a policy check", "{action} only runs within the rules in {data}.", c("loop", "pol", "act"), c("loop>pol", "pol>act")),
                   S("Exceptions go to a person", "Anything above limits waits for staff approval.", c("pol", "appr", "staff"), c("pol>appr", "appr>staff")),
                   S("Trace and evaluate", "Spans feed dashboards; failures become eval cases.", c("loop", "trace", "eval"), c("loop>trace", "trace>eval"))))),
  plan_exec = list(title = "Planner\u2013executor", when = "Long tasks with several sub-steps that benefit from an explicit plan.", steps_per_task = 8,
    risks = c("Plans that drift from the goal", "Error compounding over many steps"), evals = c("Plan quality judged against a rubric", "Step success and re-plan rate", "Outcome success with Wilson intervals"),
    spec = flow("{task}: planner\u2013executor", c(u = "User", plan = "Planning", exec = "Execution", tools = "Tools", out = "Output"),
      nodes = list(N("user", "{user}", "{channel}", "actor", "u", 1), N("planner", "Planner model", "writes a step list", "model", "plan", 1), N("plan", "Plan", "steps with checks", "data", "plan", 2), N("replan", "Re-planner", "on failure", "model", "plan", 3),
                   N("exec", "Executor", "one step at a time", "process", "exec", 1), N("verify", "Step verifier", "check each result", "guard", "exec", 2),
                   N("ta", "{tool_a}", "", "service", "tools", 1), N("tb", "{tool_b}", "", "service", "tools", 2), N("kb", "{data}", "reference", "store", "tools", 3),
                   N("draft", "Draft result", "", "data", "out", 1), N("review", "{action}", "after review", "actor", "out", 2)),
      edges = list(E("user", "planner"), E("kb", "planner", "rules"), E("planner", "plan"), E("plan", "exec"), E("exec", "ta", "", "control"), E("exec", "tb", "", "control"), E("exec", "verify"), E("verify", "replan", "failed", "feedback"), E("replan", "plan", "revise", "feedback"), E("verify", "draft", "all passed"), E("draft", "review")),
      steps = list(S("{user} states the goal", "The planner reads the goal and the rules in {data}.", c("user", "planner", "kb"), c("user>planner", "kb>planner")),
                   S("Write an explicit plan", "Each step has an expected result that can be checked.", c("planner", "plan"), "planner>plan"),
                   S("Execute step by step", "The executor calls {tool_a} and {tool_b}.", c("plan", "exec", "ta", "tb"), c("plan>exec", "exec>ta", "exec>tb")),
                   S("Verify every step", "A failed check triggers a re-plan, not a blind retry.", c("exec", "verify", "replan"), c("exec>verify", "verify>replan", "replan>plan")),
                   S("Hand over a draft", "A person reviews before {action}.", c("verify", "draft", "review"), c("verify>draft", "draft>review"))))),
  supervisor = list(title = "Supervisor multi-agent", when = "Work that splits into specialist sub-tasks with different tools.", steps_per_task = 10,
    risks = c("Token cost multiplies with agents", "Conflicting specialist outputs"), evals = c("Routing accuracy per specialist", "End-to-end success vs a single-agent baseline", "Cost per success vs single agent"),
    spec = flow("{task}: supervisor with specialists", c(u = "Intake", sup = "Supervisor", spec = "Specialists", sys = "Systems", out = "Outcome"),
      nodes = list(N("user", "{channel}", "new {task}", "actor", "u", 1), N("sup", "Supervisor", "classify and delegate", "model", "sup", 1), N("merge", "Merger", "reconcile findings", "model", "sup", 3),
                   N("s1", "Reader agent", "summarise {task}", "model", "spec", 1), N("s2", "Policy agent", "check {data}", "model", "spec", 2), N("s3", "Risk agent", "{tool_b}", "model", "spec", 3),
                   N("sys1", "{records}", "", "service", "sys", 1), N("sys2", "{data}", "", "store", "sys", 2), N("sys3", "{tool_b}", "", "service", "sys", 3),
                   N("out", "{action}", "", "process", "out", 2), N("human", "{user}", "reviews", "actor", "out", 3)),
      edges = list(E("user", "sup"), E("sup", "s1", "delegate", "control"), E("sup", "s2", "delegate", "control"), E("sup", "s3", "delegate", "control"), E("s1", "sys1"), E("s2", "sys2"), E("s3", "sys3"),
                   E("s1", "merge", "finding"), E("s2", "merge", "finding"), E("s3", "merge", "finding"), E("merge", "out"), E("out", "human", "summary")),
      steps = list(S("A new {task} arrives", "The supervisor classifies it and decides which specialists are needed.", c("user", "sup"), "user>sup"),
                   S("Delegate in parallel", "Each specialist has its own narrow tools and prompt.", c("sup", "s1", "s2", "s3"), c("sup>s1", "sup>s2", "sup>s3")),
                   S("Specialists use their systems", "Least privilege: each sees only what it needs.", c("s1", "s2", "s3", "sys1", "sys2", "sys3"), c("s1>sys1", "s2>sys2", "s3>sys3")),
                   S("Merge and reconcile", "Conflicting findings are resolved or flagged.", c("s1", "s2", "s3", "merge"), c("s1>merge", "s2>merge", "s3>merge")),
                   S("{action} with a human summary", "The {user} sees the reasoning and evidence.", c("merge", "out", "human"), c("merge>out", "out>human"))))),
  finetune = list(title = "Fine-tune / RL pipeline", when = "High volume, a consistent style or format, and cost pressure.", steps_per_task = 2,
    risks = c("Training data leakage into outputs", "Regressions on rare cases"), evals = c("Held-out accuracy vs the frontier baseline", "Win rate judged pairwise", "Cost per success at the target volume"),
    spec = flow("{task}: train and serve your own model", c(data = "Data", train = "Training", eval = "Evaluation", serve = "Serving", use = "Use"),
      nodes = list(N("logs", "Traces of frontier runs", "{task} examples", "data", "data", 1), N("edits", "{user} edits", "preferences", "data", "data", 2), N("clean", "Clean and dedupe", "PII removed", "process", "data", 3),
                   N("sft", "SFT with LoRA", "format and style", "process", "train", 1), N("dpo", "DPO / GRPO", "preferences or reward", "process", "train", 2),
                   N("ev", "Eval suite", "vs frontier baseline", "monitor", "eval", 1), N("gate", "Release gate", "win rate, safety", "guard", "eval", 2),
                   N("vllm", "vLLM server", "quantised", "service", "serve", 1), N("router", "Router", "frontier for hard cases", "gateway", "serve", 2),
                   N("app", "{channel}", "{action}", "actor", "use", 1)),
      edges = list(E("logs", "clean"), E("edits", "clean"), E("clean", "sft"), E("sft", "dpo"), E("dpo", "ev"), E("ev", "gate"), E("gate", "vllm", "promote", "control"), E("vllm", "router"), E("router", "app"), E("app", "edits", "new edits", "feedback")),
      steps = list(S("Collect examples", "Frontier traces and {user} edits are the training data.", c("logs", "edits", "clean"), c("logs>clean", "edits>clean")),
                   S("Supervised fine-tuning", "LoRA on a small open model learns format and style.", c("clean", "sft"), "clean>sft"),
                   S("Preference or RL tuning", "DPO on edits, or GRPO with a verifiable reward.", c("sft", "dpo"), "sft>dpo"),
                   S("Evaluate against the baseline", "Same cases, pairwise win rate and safety checks.", c("dpo", "ev", "gate"), c("dpo>ev", "ev>gate")),
                   S("Serve and route", "Your model takes most traffic; hard cases go to the frontier.", c("gate", "vllm", "router", "app"), c("gate>vllm", "vllm>router", "router>app")),
                   S("Edits flow back", "Every correction becomes new training data.", c("app", "edits"), "app>edits")))),
  evalobs = list(title = "Evaluation and observability pipeline", when = "High-stakes or high-volume agents where regressions are costly.", steps_per_task = 5,
    risks = c("Silent regressions after model updates", "Judge drift"), evals = c("Calibrated judge with kappa \u2265 0.6", "Regression suite in CI", "p95 latency and cost alerts"),
    spec = flow("{task}: evaluated and observed agent", c(src = "Sources", agent = "Agent", obs = "Observability", eval = "Evaluation", rel = "Release"),
      nodes = list(N("alerts", "{channel}", "{task}s", "external", "src", 1), N("agent", "Triage agent", "{tool_a}, {tool_b}", "process", "agent", 1), N("act", "{action}", "with approval", "guard", "agent", 2),
                   N("otel", "OpenTelemetry", "spans, cost", "monitor", "obs", 1), N("dash", "Dashboards", "success, p95", "monitor", "obs", 2), N("alert", "Alerts", "SLO, budget", "monitor", "obs", 3),
                   N("cases", "Eval cases", "golden + mined", "data", "eval", 1), N("judge", "Calibrated judge", "rubric", "model", "eval", 2), N("err", "Error analysis", "{user}", "actor", "eval", 3),
                   N("ci", "CI gate", "block regressions", "guard", "rel", 1), N("canary", "Canary", "5 % traffic", "process", "rel", 2)),
      edges = list(E("alerts", "agent"), E("agent", "act"), E("agent", "otel", "spans", "event"), E("otel", "dash"), E("otel", "alert"), E("otel", "cases", "mine", "feedback"), E("cases", "judge"), E("judge", "err", "failures"), E("err", "ci", "regressions"), E("ci", "canary"), E("canary", "agent", "new version", "control")),
      steps = list(S("Work arrives", "{task}s reach the agent from {channel}.", c("alerts", "agent"), "alerts>agent"),
                   S("Act safely", "{action} needs approval.", c("agent", "act"), "agent>act"),
                   S("Trace everything", "Spans feed dashboards and alerts.", c("agent", "otel", "dash", "alert"), c("agent>otel", "otel>dash", "otel>alert")),
                   S("Mine eval cases", "Failures and slow runs become test cases graded by a calibrated judge.", c("otel", "cases", "judge"), c("otel>cases", "cases>judge")),
                   S("Analyse errors", "{user} tags failures; the top category is fixed.", c("judge", "err"), "judge>err"),
                   S("Gate and canary", "New versions pass CI, then 5 % of traffic.", c("err", "ci", "canary", "agent"), c("err>ci", "ci>canary", "canary>agent"))))),
  gateway = list(title = "Guarded gateway", when = "Public-facing agents, personal data or regulated scope limits.", steps_per_task = 4,
    risks = c("Prompt injection and jailbreaks", "Out-of-scope advice"), evals = c("Attack success rate on a red-team suite", "Scope-violation rate", "Task success on in-scope requests"),
    spec = flow("{task}: agent behind a guarded gateway", c(u = "User", gw = "Gateway", agent = "Agent", sys = "Systems", rec = "Records"),
      nodes = list(N("user", "{user}", "{channel}", "actor", "u", 1), N("staff", "Staff", "handoff", "actor", "u", 3),
                   N("auth", "Identity", "verify the person", "guard", "gw", 1), N("inguard", "Input guard", "injection, scope", "guard", "gw", 2), N("outguard", "Output guard", "PII, scope", "guard", "gw", 3),
                   N("agent", "Agent", "{data}", "model", "agent", 1), N("pol", "Policy engine", "allowed actions", "guard", "agent", 2),
                   N("ta", "{tool_a}", "scoped to user", "service", "sys", 1), N("act", "{action}", "", "service", "sys", 2),
                   N("audit", "Audit log", "hash-chained", "store", "rec", 1), N("red", "Red-team suite", "CI", "monitor", "rec", 2)),
      edges = list(E("user", "auth"), E("auth", "inguard"), E("inguard", "agent", "clean request"), E("inguard", "staff", "out of scope", "control"), E("agent", "ta", "", "control"), E("agent", "pol"), E("pol", "act", "allowed", "control"),
                   E("agent", "outguard", "reply"), E("outguard", "user", "safe reply"), E("pol", "audit", "", "event"), E("red", "inguard", "attacks", "feedback")),
      steps = list(S("Verify who is asking", "Only the person's own records are reachable.", c("user", "auth"), "user>auth"),
                   S("Screen the request", "Injection attempts and out-of-scope asks are stopped or handed off.", c("auth", "inguard", "agent", "staff"), c("auth>inguard", "inguard>agent", "inguard>staff")),
                   S("Act within policy", "{tool_a} is scoped; {action} passes the policy engine.", c("agent", "ta", "pol", "act"), c("agent>ta", "agent>pol", "pol>act")),
                   S("Screen the reply", "No other person's data, no out-of-scope advice.", c("agent", "outguard", "user"), c("agent>outguard", "outguard>user")),
                   S("Audit and attack", "Every action is logged; a red-team suite runs in CI.", c("pol", "audit", "red", "inguard"), c("pol>audit", "red>inguard"))))),
  mcp_hub = list(title = "MCP integration hub", when = "One agent that must reach many internal systems through standard tools.", steps_per_task = 5,
    risks = c("Over-broad tool permissions", "Poisoned third-party tool descriptions"), evals = c("Tool selection accuracy", "Argument validity per tool", "End-to-end success with state checks"),
    spec = flow("{task}: agent with an MCP integration hub", c(u = "User", host = "Host", mcp = "MCP servers", sys = "Systems", ops = "Operations"),
      nodes = list(N("user", "{user}", "{channel}", "actor", "u", 1), N("host", "Agent host", "MCP client", "process", "host", 1), N("llm", "Model", "", "model", "host", 2), N("reg", "Tool registry", "pinned versions", "guard", "host", 3),
                   N("m1", "{tool_a} server", "stateless", "service", "mcp", 1), N("m2", "{tool_b} server", "stateless", "service", "mcp", 2), N("m3", "Docs server", "{data}", "service", "mcp", 3), N("m4", "Actions server", "{action}", "service", "mcp", 4),
                   N("s1", "{records}", "", "external", "sys", 1), N("s2", "{data}", "", "store", "sys", 3),
                   N("trace", "Tracing", "per tool", "monitor", "ops", 1)),
      edges = list(E("user", "host"), E("host", "llm"), E("reg", "host", "allowed tools", "control"), E("host", "m1", "", "control"), E("host", "m2", "", "control"), E("host", "m3", "", "control"), E("host", "m4", "approved", "control"),
                   E("m1", "s1"), E("m4", "s1"), E("m3", "s2"), E("host", "trace", "spans", "event")),
      steps = list(S("{user} reports a problem", "The host is an MCP client connected to several servers.", c("user", "host"), "user>host"),
                   S("Only pinned tools are offered", "The registry lists reviewed servers and versions.", c("reg", "host", "llm"), c("reg>host", "host>llm")),
                   S("Read from several systems", "{tool_a}, {tool_b} and the docs server answer in parallel.", c("host", "m1", "m2", "m3", "s1", "s2"), c("host>m1", "host>m2", "host>m3", "m1>s1", "m3>s2")),
                   S("Act through one server", "{action} goes through the actions server after approval.", c("host", "m4", "s1"), c("host>m4", "m4>s1")),
                   S("Trace per tool", "Tool errors and latency are visible per server.", c("host", "trace"), "host>trace"))))
)

fill_vars <- function(x, v) rapply(x, function(s) { a <- inherits(s, "AsIs"); for (k in names(v)) s <- gsub(paste0("{", k, "}"), v[[k]], s, fixed = TRUE); if (a) I(as.character(s)) else s }, classes = c("character", "AsIs"), how = "replace")

# Offline draft: template x problem x constraints
draft_design <- function(pid, tid, cons) {
  p <- PROBLEMS[[pid]]; tp <- TEMPLATES[[tid]]; spec <- fill_vars(tp$spec, p$vars)
  for (i in seq_along(spec$nodes)) if (nchar(spec$nodes[[i]]$label) > 48) spec$nodes[[i]]$label <- substr(spec$nodes[[i]]$label, 1, 48)
  spec$title <- paste0(p$title, " \u2014 ", tp$title)
  list(spec = spec, narrative = design_narrative(p, tp, cons), source = "template", model = "")
}

cost_estimate <- function(steps, cons) {
  tok_in <- steps * (4000 + 900 * (steps - 1) / 2); tok_out <- steps * 350
  per <- (tok_in * cons$p_in + tok_out * cons$p_out) / 1e6; if (isTRUE(cons$own_model)) per <- per * 0.35
  list(per_task = per, monthly = per * cons$volume, tok_in = tok_in, tok_out = tok_out)
}

design_narrative <- function(p, tp, cons) {
  ce <- cost_estimate(tp$steps_per_task, cons)
  list(framing = sprintf("%s. Users: %s via %s. Architecture: %s (%s)", p$brief, p$vars$user, p$vars$channel, tp$title, tolower(tp$when)),
       kpis = as.list(p$kpis), risks = as.list(c(p$risks, tp$risks)),
       eval_plan = as.list(c(tp$evals, sprintf("Golden set of 150 real %ss reviewed by a %s", p$vars$task, tolower(p$vars$user)), "Wilson intervals on every rate; paired comparison between versions")),
       build_plan = as.list(c("Week 1: design document, golden set, frontier baseline", sprintf("Week 2: %s and %s as MCP tools, tracing on", p$vars$tool_a, p$vars$tool_b),
                              sprintf("Week 3: %s behind policy and approval", p$vars$action), "Week 4: eval suite, error analysis, red-team suite", if (isTRUE(cons$own_model)) "Weeks 5\u20136: fine-tune a small model on traces and route to it" else "Week 5: cost levers (caching, compaction, routing)", "Final week: canary, dashboards, runbook")),
       controls = as.list(c(if (isTRUE(cons$approval)) sprintf("Human approval before %s", tolower(p$vars$action)), if (isTRUE(cons$residency)) "Data kept in-region; provider and logs configured for residency", sprintf("Latency target p95 \u2264 %s s", cons$latency), "Least-privilege tool scopes and an audit log")),
       cost = sprintf("About %s input and %s output tokens per %s (%d model calls) \u2192 about $%.4f per %s and $%s a month at %s %ss%s. Prices are your assumptions ($%s / $%s per million tokens).",
                      format(round(ce$tok_in), big.mark = ","), format(round(ce$tok_out), big.mark = ","), p$vars$task, tp$steps_per_task, ce$per_task, p$vars$task, format(round(ce$monthly), big.mark = ","), format(cons$volume, big.mark = ","), p$vars$task,
                      if (isTRUE(cons$own_model)) ", with your own model taking most traffic" else "", cons$p_in, cons$p_out),
       monthly_cost = ce$monthly, budget = cons$budget)
}

# ---- Claude generation -----------------------------------------------------------------------------------------
STUDIO_SYSTEM <- paste(
  "You are a principal AI architect designing agent systems for specific commercial problems.",
  "Reply with ONE JSON object only, no prose, matching exactly this shape:",
  '{"title": str, "lanes": [{"id": str, "label": str}], "nodes": [{"id": str, "label": str, "sub": str, "kind": str, "lane": str}],',
  '"edges": [{"from": str, "to": str, "label": str, "style": "data|control|feedback|event"}], "steps": [{"title": str, "why": str, "nodes": [str], "edges": ["from>to"]}],',
  '"narrative": {"framing": str, "kpis": [str], "risks": [str], "eval_plan": [str], "build_plan": [str], "controls": [str], "cost": str}}',
  "Rules: 4 to 6 lanes ordered left to right as the request flows; 9 to 15 nodes; node labels at most 34 characters and subs at most 34;",
  "kind is one of actor, gateway, process, model, store, service, external, guard, monitor, data; every edge joins existing nodes;",
  "5 to 8 steps that tell the story in order, and every step edge written from>to must be an existing edge; ids are short lowercase words.",
  "Be specific to the industry, data and systems named. Include guards for side effects and a monitor for evaluation.", sep = "\n")

studio_prompt <- function(pid, tid, cons, notes = "", schema = character(0)) {
  p <- PROBLEMS[[pid]]; tp <- TEMPLATES[[tid]]; skel <- fill_vars(tp$spec, p$vars)
  sk <- list(lanes = skel$lanes, nodes = lapply(skel$nodes, function(n) n[c("id", "label", "kind", "lane")]), edges = lapply(skel$edges, function(e) paste0(e$from, ">", e$to)))
  paste0("Commercial problem (", p$industry, "): ", p$title, "\n", p$brief, "\n",
         "Users: ", p$vars$user, " via ", p$vars$channel, ". Knowledge: ", p$vars$data, ". System of record: ", p$vars$records, ". Main action: ", p$vars$action, ". Tools: ", p$vars$tool_a, ", ", p$vars$tool_b, ".\n",
         "Business KPIs: ", paste(p$kpis, collapse = "; "), ". Known risks: ", paste(p$risks, collapse = "; "), ".\n",
         "Constraints: ", format(cons$volume, big.mark = ","), " ", p$vars$task, "s per month; p95 latency target ", cons$latency, " s; monthly budget $", format(cons$budget, big.mark = ","),
         "; human approval for side effects: ", if (isTRUE(cons$approval)) "yes" else "no", "; data residency: ", if (isTRUE(cons$residency)) "required" else "not required",
         "; own fine-tuned model: ", if (isTRUE(cons$own_model)) "yes" else "no", "; price assumption $", cons$p_in, " / $", cons$p_out, " per million input / output tokens.\n",
         "Start from this architecture template (", tp$title, ") and adapt it; you may add, rename or remove parts:\n", jsonlite::toJSON(sk, auto_unbox = TRUE), "\n",
         if (length(schema)) paste0("Available BigQuery tables and columns (use real names where relevant):\n", paste(schema, collapse = "\n"), "\n") else "",
         if (nzchar(notes)) paste0("Extra requirements from the designer: ", notes, "\n") else "",
         "Return the JSON object now.")
}

as_spec <- function(j) {
  if (is.null(j)) return(NULL)
  lanes <- lapply(j$lanes %||% list(), function(l) list(id = as.character(l$id), label = as.character(l$label %||% l$id)))
  lane_ids <- vapply(lanes, `[[`, "", "id")
  nodes <- lapply(j$nodes %||% list(), function(n) { k <- as.character(n$kind %||% "process"); if (!(k %in% FLOW_KINDS)) k <- "process"
    lab <- as.character(n$label %||% n$id); if (nchar(lab) > 48) lab <- paste0(substr(lab, 1, 46), "\u2026")
    ln <- as.character(n$lane %||% lane_ids[1]); if (!(ln %in% lane_ids) && length(lane_ids)) ln <- lane_ids[1]
    list(id = as.character(n$id), label = lab, sub = substr(as.character(n$sub %||% ""), 1, 60), kind = k, lane = ln) })
  edges <- lapply(j$edges %||% list(), function(e) { st <- as.character(e$style %||% "data"); if (!(st %in% c("data", "control", "feedback", "event"))) st <- "data"
    list(from = as.character(e$from), to = as.character(e$to), label = substr(as.character(e$label %||% ""), 1, 30), style = st) })
  steps <- lapply(j$steps %||% list(), function(s) list(title = as.character(s$title %||% ""), why = as.character(s$why %||% ""), nodes = as.list(as.character(unlist(s$nodes))), edges = as.list(as.character(unlist(s$edges)))))
  list(title = as.character(j$title %||% "Generated design"), caption = NULL, lanes = lanes, nodes = nodes, edges = edges, steps = steps)
}

# drop step references that do not exist rather than failing the whole design
tidy_steps <- function(spec) {
  ids <- vapply(spec$nodes, `[[`, "", "id"); ek <- vapply(spec$edges, function(e) paste0(e$from, ">", e$to), "")
  spec$edges <- Filter(function(e) e$from %in% ids && e$to %in% ids && e$from != e$to, spec$edges); ek <- vapply(spec$edges, function(e) paste0(e$from, ">", e$to), "")
  spec$steps <- lapply(spec$steps, function(s) { s$nodes <- as.list(intersect(unlist(s$nodes), ids)); s$edges <- as.list(intersect(unlist(s$edges), ek)); s }); spec
}

claude_design <- function(pid, tid, cons, notes = "", schema = character(0), model = NULL) {
  prompt <- studio_prompt(pid, tid, cons, notes, schema)
  r <- claude_call(prompt, system = STUDIO_SYSTEM, max_tokens = 6000, model = model, temperature = 0.4)
  log <- list(prompt = prompt, raw = r$text %||% "", repaired = FALSE)
  if (!isTRUE(r$ok)) return(list(ok = FALSE, error = r$error, log = log))
  j <- tryCatch(jsonlite::fromJSON(extract_json(r$text), simplifyVector = FALSE), error = function(e) NULL)
  spec <- as_spec(j); probs <- if (is.null(spec)) "the reply was not valid JSON" else flow_check(spec)
  if (length(probs)) {
    r2 <- claude_call(paste0(prompt, "\n\nYour previous reply:\n", r$text, "\n\nIt has these problems:\n- ", paste(probs, collapse = "\n- "), "\nReturn the corrected JSON object only."),
                      system = STUDIO_SYSTEM, max_tokens = 6000, model = model, temperature = 0.2)
    log$repaired <- TRUE; log$raw <- paste0(log$raw, "\n\n--- repair reply ---\n", r2$text %||% r2$error %||% "")
    if (isTRUE(r2$ok)) { j2 <- tryCatch(jsonlite::fromJSON(extract_json(r2$text), simplifyVector = FALSE), error = function(e) NULL); s2 <- as_spec(j2); if (!is.null(s2)) { j <- j2; spec <- s2 } }
    if (!is.null(spec)) spec <- tidy_steps(spec)
    probs <- if (is.null(spec)) "no valid JSON after repair" else flow_check(spec)
  }
  if (length(probs)) return(list(ok = FALSE, error = paste("The generated design failed validation:", paste(probs, collapse = "; ")), log = log))
  nar <- j$narrative %||% list(); base <- design_narrative(PROBLEMS[[pid]], TEMPLATES[[tid]], cons)
  for (k in c("kpis", "risks", "eval_plan", "build_plan", "controls")) nar[[k]] <- as.list(as.character(unlist(nar[[k]] %||% base[[k]])))
  nar$framing <- as.character(nar$framing %||% base$framing); nar$cost <- as.character(nar$cost %||% base$cost); nar$monthly_cost <- base$monthly_cost; nar$budget <- base$budget
  list(ok = TRUE, spec = spec, narrative = nar, source = "claude", model = r$model %||% .cl$model, log = log)
}

# ---- rendering helpers shared with the saved-designs page --------------------------------------------------------
narrative_ui <- function(n, col = GROUP_COL[["g8"]]) {
  li <- function(x) tags$ul(class = "af-list", lapply(unlist(x), function(s) tags$li(s)))
  over <- isTRUE(!is.null(n$monthly_cost) && !is.null(n$budget) && n$monthly_cost > n$budget)
  tagList(af_card("Problem framing", icon_txt = "\U0001F3AF", tags$p(n$framing)),
    fluidRow(column(6, af_card("Business KPIs", icon_txt = "\U0001F4C8", li(n$kpis)), af_card("Risks", icon_txt = "\u26A0", li(n$risks)), af_card("Controls", icon_txt = "\U0001F6E1", li(n$controls))),
             column(6, af_card("Evaluation plan", icon_txt = "\U0001F4CF", li(n$eval_plan)), af_card("Build plan", icon_txt = "\U0001F6E0", tags$ol(class = "af-list", lapply(unlist(n$build_plan), tags$li))),
                    af_card("Cost", icon_txt = "\U0001F4B8", tags$p(n$cost), if (!is.null(n$monthly_cost)) callout(sprintf("Estimated $%s a month against a budget of $%s.", format(round(n$monthly_cost), big.mark = ","), format(n$budget %||% 0, big.mark = ",")), if (over) "warn" else "ok")))))
}

TEMPLATE_CHOICES <- setNames(names(TEMPLATES), vapply(TEMPLATES, `[[`, "", "title"))
PROBLEM_CHOICES <- split(setNames(names(PROBLEMS), vapply(PROBLEMS, `[[`, "", "title")), vapply(PROBLEMS, `[[`, "", "industry"))

studio_page_ui <- function(t, g) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = c(sprintf("%d commercial problems", length(PROBLEMS)), sprintf("%d architecture templates", length(TEMPLATES)), "Offline drafts", "Claude generation", "BigQuery schema context"), col = col, kicker = paste(g$title, "\u203A Design Studio"), icon_txt = t$icon),
    tags$div(class = "af-studio-grid",
      tags$div(af_card("1 \u00B7 Commercial problem", icon_txt = "\U0001F3E2", selectInput(ns("prob"), NULL, PROBLEM_CHOICES, width = "100%"), uiOutput(ns("prob_info"))),
        af_card("2 \u00B7 Architecture template", icon_txt = "\U0001F9F1", selectInput(ns("tmpl"), NULL, TEMPLATE_CHOICES, width = "100%"), uiOutput(ns("tmpl_info"))),
        af_card("3 \u00B7 Constraints", icon_txt = "\u2699",
          fluidRow(column(6, numericInput(ns("vol"), "Tasks per month", 40000, min = 1)), column(6, numericInput(ns("budget"), "Monthly budget ($)", 5000, min = 0))),
          fluidRow(column(6, numericInput(ns("lat"), "p95 latency target (s)", 8, min = 0.5)), column(6, numericInput(ns("pin"), "Input $ / M tokens", 3, min = 0))),
          fluidRow(column(6, numericInput(ns("pout"), "Output $ / M tokens", 15, min = 0)), column(6, tags$div(style = "padding-top:24px", checkboxInput(ns("own"), "Own tuned model", FALSE)))),
          checkboxInput(ns("appr"), "Human approval for side effects", TRUE), checkboxInput(ns("resid"), "Data residency required", FALSE),
          textAreaInput(ns("notes"), "Extra requirements (for Claude)", "", rows = 2, width = "100%", placeholder = "e.g. must integrate with Salesforce; Welsh-language support")),
        af_card("4 \u00B7 BigQuery context (optional)", icon_txt = "\U0001F5C4", uiOutput(ns("bq_ctx"))),
        af_card("5 \u00B7 Generate", icon_txt = "\u2728", tags$div(class = "af-btns", actionButton(ns("draft"), "Draft from template", class = "af-btn-ghost"), actionButton(ns("gen"), "Generate with Claude", class = "af-btn")),
                selectInput(ns("model"), "Claude model", setNames(names(CLAUDE_MODELS), CLAUDE_MODELS), width = "100%"), uiOutput(ns("gen_status")))),
      tags$div(do.call(tabsetPanel, list(id = ns("sub"), type = "pills",
        tabPanel("\U0001F9ED Architecture", value = "arch", uiOutput(ns("diagram"))),
        tabPanel("\U0001F4BC Business case", value = "case", uiOutput(ns("case"))),
        tabPanel("\U0001F9E9 Components", value = "parts", uiOutput(ns("parts"))),
        tabPanel("\U0001F4DD Prompt & JSON", value = "json", uiOutput(ns("json"))),
        tabPanel("\U0001F4DA Read & Cite", value = "read", topic_read_ui(t, col)))))))
}

studio_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  ns <- session$ns; cur <- reactiveVal(NULL); busy <- reactiveVal("")
  observeEvent(input$prob, { updateSelectInput(session, "tmpl", selected = PROBLEMS[[input$prob]]$template); updateNumericInput(session, "vol", value = PROBLEMS[[input$prob]]$volume) })
  cons <- reactive(list(volume = input$vol %||% 1000, budget = input$budget %||% 0, latency = input$lat %||% 8, p_in = input$pin %||% 3, p_out = input$pout %||% 15, own_model = isTRUE(input$own), approval = isTRUE(input$appr), residency = isTRUE(input$resid)))
  output$prob_info <- renderUI({ p <- PROBLEMS[[req(input$prob)]]; tagList(tags$p(class = "af-muted", p$brief), tags$div(lapply(p$kpis, function(k) badge(k, GROUP_COL[["g8"]])))) })
  output$tmpl_info <- renderUI({ tp <- TEMPLATES[[req(input$tmpl)]]; tags$p(class = "af-muted", HTML(sprintf("<b>Use when:</b> %s<br><b>Watch for:</b> %s", tp$when, paste(tp$risks, collapse = "; ")))) })
  output$bq_ctx <- renderUI({ STORE_TICK()
    if (!isTRUE(.st$bq$connected)) return(tags$p(class = "af-muted", "Connect BigQuery in the BigQuery Connection page to let Claude design against your real table and column names."))
    tagList(textInput(ns("bq_ds"), "Dataset", .st$bq$dataset), selectizeInput(ns("bq_tabs"), "Tables to describe", bq_list_tables(.st$bq$dataset), multiple = TRUE, options = list(maxItems = 6)),
            tags$p(class = "af-muted", "Only table and column names are sent, never row data.")) })
  schema <- reactive({ tb <- input$bq_tabs %||% character(0); if (!length(tb) || !isTRUE(.st$bq$connected)) return(character(0))
    unlist(lapply(tb, function(x) paste0(x, "(", paste(head(bq_table_schema(input$bq_ds %||% .st$bq$dataset, x), 40), collapse = ", "), ")"))) })
  show <- function(d) { d$problem <- input$prob; d$template <- input$tmpl; cur(d); updateTabsetPanel(session, "sub", selected = "arch") }
  observeEvent(input$draft, { show(draft_design(input$prob, input$tmpl, cons())); busy(""); log_event("studio", t$id, "draft", 1, 1, list(problem = input$prob, template = input$tmpl)) })
  observeEvent(input$gen, {
    if (!claude_has_key()) { busy("<b>No Claude key.</b> Add one on the Claude Connection page, or use <i>Draft from template</i>."); return() }
    busy("Generating\u2026 this usually takes 20\u201360 seconds.")
    withProgress(message = "Claude is designing the architecture", value = 0.3, {
      r <- claude_design(input$prob, input$tmpl, cons(), input$notes %||% "", schema(), input$model)
      setProgress(1)
      if (isTRUE(r$ok)) { show(r); busy(sprintf("Generated with %s%s.", r$model, if (isTRUE(r$log$repaired)) " (one repair round)" else "")); log_event("studio", t$id, "claude", 1, 1, list(problem = input$prob, template = input$tmpl)) }
      else { busy(paste0("<b>Generation failed:</b> ", esc(r$error), "<br>Showing the template draft instead.")); d <- draft_design(input$prob, input$tmpl, cons()); d$log <- r$log; show(d) } }) })
  output$gen_status <- renderUI({ m <- busy(); if (nzchar(m)) callout(m, if (grepl("failed|No Claude", m)) "warn" else "info") })
  output$diagram <- renderUI({ d <- cur()
    if (is.null(d)) return(tagList(callout("Pick a problem and template, then press <b>Draft from template</b> (offline) or <b>Generate with Claude</b>. Here is the template skeleton for the selected problem:", "info"),
                                   af_card("Template preview", flow_ui(fill_vars(TEMPLATES[[req(input$tmpl)]]$spec, PROBLEMS[[req(input$prob)]]$vars)))))
    tagList(af_card(d$spec$title, icon_txt = "\U0001F9ED", flow_ui(d$spec),
                    footer = tagList(badge(if (d$source == "claude") paste("Claude \u00B7", d$model) else "Template draft", GROUP_COL[["g8"]]), " ",
                                     textInput(ns("save_title"), NULL, d$spec$title, width = "60%"), actionButton(ns("save"), "Save design", class = "af-btn"),
                                     downloadButton(ns("dl"), "Download JSON", class = "af-btn-ghost")))) })
  output$case <- renderUI({ d <- cur(); if (is.null(d)) return(callout("Generate a design first.", "info")); narrative_ui(d$narrative) })
  output$parts <- renderUI({ d <- cur(); if (is.null(d)) return(callout("Generate a design first.", "info")); tagList(af_card("Components", flow_parts_table(d$spec)),
    af_card("Story steps", tags$ol(class = "af-list", lapply(d$spec$steps, function(s) tags$li(tags$b(s$title), " \u2014 ", s$why))))) })
  output$json <- renderUI({ d <- cur(); lg <- d$log
    tagList(af_card("Prompt sent to Claude", tags$pre(class = "af-pre", if (!is.null(lg)) lg$prompt else studio_prompt(input$prob, input$tmpl, cons(), input$notes %||% "", schema()))),
            af_card("System prompt", tags$pre(class = "af-pre", STUDIO_SYSTEM)),
            if (!is.null(lg)) af_card("Raw reply", tags$pre(class = "af-pre", lg$raw)),
            if (!is.null(d)) af_card("Design JSON", tags$pre(class = "af-pre", jsonlite::toJSON(list(spec = d$spec, narrative = d$narrative), auto_unbox = TRUE, pretty = TRUE)))) })
  observeEvent(input$save, { d <- req(cur())
    save_design(list(title = input$save_title %||% d$spec$title, problem = d$problem, industry = PROBLEMS[[d$problem]]$industry, template = d$template, source = d$source, model = d$model %||% "",
                     spec_json = as.character(jsonlite::toJSON(d$spec, auto_unbox = TRUE)), narrative_json = as.character(jsonlite::toJSON(d$narrative, auto_unbox = TRUE))))
    showNotification(if (isTRUE(.st$bq$connected)) "Design saved and queued for BigQuery (aia_designs)." else "Design saved on this computer; it will sync when BigQuery connects.", type = "message") })
  output$dl <- downloadHandler(filename = function() sprintf("design_%s_%s.json", input$prob, Sys.Date()), content = function(f) writeLines(jsonlite::toJSON(list(spec = cur()$spec, narrative = cur()$narrative), auto_unbox = TRUE, pretty = TRUE), f))
})
