# R/mlcases.R — Group 11 custom page: four end-to-end ML system case studies, each walked through the same seven stages
# (Babushkin and Kravchenko, 2025), with an animated architecture, a decision table, trade-offs and a working tool.
# Integrates the four case-study modules of the "ML System Design Prep" app, with facts brought up to December 2026.

KB_STAGES <- c("Requirements & scoping", "Data pipeline", "Features & feature store", "Modelling & training", "Evaluation & testing", "Serving & deployment", "Monitoring & reliability")

mk_case_flow <- function(title, lanes, nodes, edges, stage_nodes, stage_edges, why) {
  steps <- lapply(seq_along(KB_STAGES), function(i) S(sprintf("%d. %s", i, KB_STAGES[i]), why[i], stage_nodes[[i]], stage_edges[[i]]))
  f <- flow(title, lanes, nodes, edges, steps); f$ambient <- TRUE; f$autoplay <- TRUE; f
}

MLCASES <- list(
  bank = list(title = "Banking: next-best-action across channels", short = "Banking NBA", icon = "\U0001F3E6", industry = "Retail banking",
    lead = "A UK retail bank wants to send the right message through the right channel at the right time across app, email, SMS, push, ATM and branch. The business goal is customer lifetime value, held back by contact-frequency caps and by conduct rules: since 31 July 2023 the FCA Consumer Duty requires firms to deliver good outcomes for retail customers (FCA, 2022). The design separates <b>prediction</b> (propensity, churn and channel models in the ML platform) from <b>decisioning</b> (eligibility, contact policy and arbitration in a decision hub such as Pega Customer Decision Hub).",
    kpis = c("6" = "channels", "1 per product" = "propensity models", "P \u00D7 C \u00D7 V \u00D7 L" = "arbitration", "Daily + real-time" = "scoring"),
    update = "Since the source app was written, Google renamed Vertex AI: on 22 April 2026 it became part of <b>Gemini Enterprise Agent Platform</b>, and Vertex AI services and roadmap now ship only through it (Google Cloud, 2026). The ML components below keep their function; only the product names changed. Conduct requirements are framed under the <b>Consumer Duty</b>, which raised the bar set by the older Treating Customers Fairly principles.",
    flow = mk_case_flow("Next-best-action: predict in the ML platform, decide in the decision hub",
      c(src = "Sources", wh = "Warehouse", ml = "ML platform", dec = "Decision hub", ch = "Channels"),
      list(N("core", "Core banking", "nightly batch", "store", "src"), N("dig", "Digital events", "streaming", "store", "src"), N("ext", "External data", "weekly refresh", "store", "src"),
           N("bq", "BigQuery warehouse", "point-in-time history", "store", "wh"), N("fs", "Feature store", "spend, recency, engagement", "store", "wh"),
           N("prop", "Propensity models", "XGBoost per product", "model", "ml"), N("churn", "Churn + channel models", "", "model", "ml"), N("ts", "Send-time optimiser", "Thompson sampling", "model", "ml"),
           N("elig", "Eligibility + contact policy", "caps, suitability", "guard", "dec"), N("arb", "Arbitration", "P \u00D7 C \u00D7 V \u00D7 L", "process", "dec"),
           N("chan", "App, email, SMS, push, ATM", "single best action", "service", "ch"), N("fb", "Responses", "click, convert, opt-out", "monitor", "ch")),
      list(E("core", "bq"), E("dig", "bq"), E("ext", "bq"), E("bq", "fs"), E("fs", "prop"), E("fs", "churn"), E("fs", "ts"), E("prop", "arb", "propensity"), E("churn", "elig"), E("elig", "arb"),
           E("ts", "chan", "when"), E("arb", "chan", "what"), E("chan", "fb", "", "event"), E("fb", "bq", "outcomes", "feedback")),
      list(c("chan", "arb", "elig"), c("core", "dig", "ext", "bq"), c("bq", "fs"), c("fs", "prop", "churn", "ts"), c("prop", "churn", "fb"), c("prop", "arb", "chan", "ts", "elig"), c("chan", "fb", "bq")),
      list(character(0), c("core>bq", "dig>bq", "ext>bq"), "bq>fs", c("fs>prop", "fs>churn", "fs>ts"), character(0), c("prop>arb", "churn>elig", "elig>arb", "arb>chan", "ts>chan"), c("chan>fb", "fb>bq")),
      c("Decompose 'right message, channel, time' into propensity, churn, channel and timing problems, with contact caps and the Consumer Duty as constraints.",
        "Nightly core-banking batches, streaming digital events and weekly external data land in the warehouse with timestamps.",
        "Temporal spend patterns, lifestyle segments, channel engagement and contact recency, joined point-in-time.",
        "One gradient-boosting propensity model per product, plus churn and channel models; Thompson sampling learns send times.",
        "PR-AUC for churn, AUC and lift@10% for propensity offline; online CTR and conversion with opt-out rate as a guardrail.",
        "Daily batch scores for push, email and SMS; real-time re-scoring for in-app and ATM events; arbitration picks one action.",
        "Monthly PSI drift checks, outcome monitoring by segment, and contact-fatigue alerts.")),
    stages = data.frame(Stage = KB_STAGES,
      Decision = c("Six problems (propensity per product, churn, channel, send time) under contact caps", "Batch + streaming into one warehouse", "Point-in-time features from one store", "Gradient boosting per product; Thompson sampling for timing", "Offline lift@10%; online conversion with opt-out guardrail", "Batch daily, real-time on events; arbitration in the decision hub", "PSI monthly; outcome and fairness by segment"),
      Why = c("A single 'engagement' model cannot be governed or explained", "Digital events need minutes, core banking can wait for the night", "Prevents leakage across contact history", "Tabular data, explainable with SHAP, fast to score", "Lift is what marketing budgets buy; opt-outs protect the relationship", "Most channels are scheduled; only a few need sub-second decisions", "Propensities drift with rates, seasons and campaigns"), stringsAsFactors = FALSE),
    tradeoffs = list(list(icon = "\u2696", title = "Prediction vs decisioning", body = "Models estimate propensity; business rules, values and levers decide. Keeping them apart lets marketing tune priorities without retraining."),
                     list(icon = "\U0001F4F5", title = "Contact fatigue", body = "More messages lift short-term conversion and raise opt-outs. Caps and a fatigue feature encode the trade-off."),
                     list(icon = "\U0001F50E", title = "Explainability", body = "Gradient boosting with SHAP gives reason codes that complaint handlers and regulators can read.")),
    tool = "pcvl", refs = c("kravchenko2025", "pega_arb", "fca_duty", "chen2016xgb", "chapelle2011", "gcp_agentplatform", "gcp_rename")),

  social = list(title = "Social media: a two-tower + DLRM recommender", short = "Social recommender", icon = "\U0001F4F1", industry = "Consumer internet",
    lead = "A social-media feed must pick about 20 items from billions within roughly 100 ms. A system that optimises only watch time drifts towards sensational content, collapses diversity and concentrates exposure on a few creators. Babushkin and Kravchenko (2025) use this as the canonical case for treating business\u2013ML alignment as a safety problem: maximise engagement <i>subject to</i> safety, fairness, freshness and diversity constraints. The architecture is the industry-standard funnel of two-tower retrieval (Covington, Adams and Sargin, 2016; Yi <i>et al.</i>, 2019), a DLRM-style multi-task ranker (Naumov <i>et al.</i>, 2019) and a constrained re-ranker.",
    kpis = c("~10\u2079" = "items", "1,000 \u2192 100 \u2192 20" = "funnel", "~100 ms" = "budget", "Hourly" = "embedding refresh"),
    update = "The numbers here are design targets for an interview-scale exercise, not figures published by any particular company.",
    flow = mk_case_flow("Feed ranking: retrieve, rank, then re-rank under constraints",
      c(req = "Request", ret = "Retrieval", rank = "Ranking", rr = "Re-ranking", loop = "Learning loop"),
      list(N("u", "User request", "context", "actor", "req"), N("fs", "Feature store", "user, item, creator", "store", "req"),
           N("tt", "Two-tower model", "user + item towers", "model", "ret"), N("ann", "ANN index", "10\u2079 \u2192 1,000 in ~10 ms", "store", "ret"),
           N("dlrm", "DLRM multi-task ranker", "engage + safety heads", "model", "rank"), N("cal", "Calibrated scores", "per objective", "process", "rank"),
           N("con", "Constrained re-ranker", "diversity, freshness, creator fairness", "guard", "rr"), N("safe", "Integrity filter", "policy classifiers", "guard", "rr"),
           N("log", "Impression logs", "shown + not shown", "store", "loop"), N("train", "Training pipelines", "hourly embeddings, daily ranker", "process", "loop")),
      list(E("u", "tt"), E("fs", "tt"), E("tt", "ann", "user vector"), E("ann", "dlrm", "1,000 candidates"), E("fs", "dlrm"), E("dlrm", "cal"), E("cal", "con", "100"), E("con", "safe"),
           E("safe", "u", "20 items", "control"), E("u", "log", "engagement", "event"), E("log", "train"), E("train", "tt", "", "feedback"), E("train", "dlrm", "", "feedback")),
      list(c("u", "con", "safe"), c("u", "log", "train"), c("fs", "tt", "dlrm"), c("tt", "ann", "dlrm", "cal"), c("log", "cal", "con"), c("u", "tt", "ann", "dlrm", "con", "safe"), c("log", "train", "tt", "dlrm")),
      list(character(0), c("u>log", "log>train"), c("fs>tt", "fs>dlrm"), c("tt>ann", "ann>dlrm", "dlrm>cal"), character(0), c("u>tt", "cal>con", "con>safe", "safe>u"), c("train>tt", "train>dlrm")),
      c("Maximise watch time and shares subject to a safety score above 0.95, creator Gini below 0.60, at least 15% fresh items and intra-list diversity above 0.40.",
        "Petabyte-scale impression and engagement logs, including items shown but not engaged with, so training data is not biased towards past rankings.",
        "User and item towers learn embeddings; dense and sparse features (DLRM) feed the ranker from one feature store.",
        "Two-tower retrieval trained with in-batch negatives and sampling-bias correction; a multi-task DLRM ranker with engagement and safety heads.",
        "Offline recall@k and calibration per head; A/B tests that account for network effects between users.",
        "ANN retrieval in about 10 ms, ranking 1,000 candidates, constrained re-ranking to 20 items in about 100 ms end to end.",
        "Embedding and score drift, creator-exposure fairness, integrity metrics and feedback-loop checks.")),
    stages = data.frame(Stage = KB_STAGES,
      Decision = c("Constrained optimisation with explicit guardrails", "Log impressions, not just clicks", "Separate user/item towers; shared feature store", "Two-tower retrieval + DLRM multi-task ranking", "Recall@k, calibration; network-aware A/B tests", "ANN index, GPU ranking, re-ranking with constraints", "Drift, fairness and integrity dashboards"),
      Why = c("Single-metric optimisation causes harm the business pays for later", "Clicks alone are biased by what was shown", "Item embeddings can be indexed offline; user vectors computed per request", "Retrieval must be cheap; ranking can be heavy on few items", "Users influence each other, which breaks naive A/B independence", "The latency budget forces the funnel", "A feed shapes its own future training data"), stringsAsFactors = FALSE),
    tradeoffs = list(list(icon = "\U0001F3AF", title = "Engagement vs wellbeing", body = "Guardrail metrics as hard constraints, not as terms with tiny weights."),
                     list(icon = "\U0001F501", title = "Feedback loops", body = "The model trains on what it showed; exploration slots and logged propensities keep data informative."),
                     list(icon = "\U0001F465", title = "Creator fairness", body = "Exposure concentration is measured (Gini) and capped in re-ranking.")),
    tool = "slate", refs = c("kravchenko2025", "covington2016", "yi2019", "naumov2019", "zhao2019mmoe", "carbonell1998", "johnson2019")),

  quant = list(title = "Quantitative trading: an alpha-signal pipeline", short = "Quant trading", icon = "\U0001F4C8", industry = "Asset management",
    lead = "A mid-frequency systematic equities fund predicts forward returns over one to five days across liquid US mid- and large-cap stocks, and needs a Sharpe ratio above 1 <i>after</i> transaction costs. Signal-to-noise is extremely low and the data is full of traps: look-ahead bias, survivorship bias, corporate actions and overlapping labels. Babushkin and Kravchenko's framework applies, but evaluation follows L\u00F3pez de Prado (2018): <b>purged, embargoed walk-forward validation</b>, because ordinary cross-validation leaks information between overlapping labels.",
    kpis = c("1\u20135 days" = "horizon", "> 1.0 net" = "target Sharpe", "Purged + embargoed" = "validation", "Daily" = "rebalance"),
    update = "Regulatory reporting depends on the jurisdiction (for example MiFID II in the EU and UK); the design treats it as an audit-trail requirement on every signal and order.",
    flow = mk_case_flow("From point-in-time data to execution-aware signals",
      c(src = "Data", feat = "Features", res = "Research", port = "Portfolio", exe = "Execution"),
      list(N("px", "Prices + volumes", "point-in-time, adjusted", "store", "src"), N("fund", "Fundamentals", "as-reported dates", "store", "src"), N("alt", "Alternative data", "news sentiment", "store", "src"),
           N("pit", "Point-in-time feature store", "no look-ahead", "store", "feat"), N("fac", "Factor library", "momentum, value, quality", "process", "feat"),
           N("wf", "Purged walk-forward training", "embargo between folds", "model", "res"), N("ens", "Signal ensemble", "regularised models", "model", "res"),
           N("risk", "Risk model", "factor exposures", "guard", "port"), N("opt", "Portfolio optimiser", "costs, constraints", "process", "port"),
           N("ex", "Execution algos", "slicing, cost model", "service", "exe"), N("pnl", "Live P&L + decay monitor", "", "monitor", "exe")),
      list(E("px", "pit"), E("fund", "pit"), E("alt", "pit"), E("pit", "fac"), E("fac", "wf"), E("wf", "ens"), E("ens", "opt", "alpha"), E("risk", "opt", "neutralise"), E("opt", "ex", "orders"),
           E("ex", "pnl", "fills", "event"), E("pnl", "wf", "decay \u2192 retire or retrain", "feedback")),
      list(c("ens", "opt", "pnl"), c("px", "fund", "alt", "pit"), c("pit", "fac"), c("fac", "wf", "ens"), c("wf", "pnl"), c("ens", "risk", "opt", "ex"), c("ex", "pnl", "wf")),
      list(character(0), c("px>pit", "fund>pit", "alt>pit"), "pit>fac", c("fac>wf", "wf>ens"), character(0), c("ens>opt", "risk>opt", "opt>ex"), c("ex>pnl", "pnl>wf")),
      c("Predict 1\u20135-day forward returns for a liquid universe; success is net-of-cost Sharpe above 1, with drawdown and capacity limits.",
        "Point-in-time prices adjusted for corporate actions, fundamentals keyed to their release dates, and alternative data with publication timestamps.",
        "Cross-sectionally normalised price, fundamental and sentiment factors; every value dated to when it was knowable.",
        "Heavily regularised models in a purged, embargoed walk-forward scheme; ensembles across horizons.",
        "Information coefficient, turnover-adjusted Sharpe, deflated Sharpe for multiple testing, and stress periods.",
        "Signals feed a risk-aware optimiser; execution algorithms model market impact.",
        "Signal decay, crowding, factor drift and live versus backtest P&amp;L.")),
    stages = data.frame(Stage = KB_STAGES,
      Decision = c("Net-of-cost Sharpe target with capacity and drawdown limits", "Point-in-time, survivorship-free data", "Cross-sectional normalisation per date", "Regularised models; purged + embargoed walk-forward", "IC, deflated Sharpe, stress tests", "Optimiser with costs; execution algorithms", "Decay and crowding monitors; kill switches"),
      Why = c("Gross returns that costs erase are worthless", "Look-ahead and survivorship bias create fake alpha", "Removes market-wide moves so the model learns relative value", "Overlapping labels leak across ordinary CV folds", "Hundreds of trials make some look good by chance", "Impact can exceed the predicted edge", "Signals decay as others find them"), stringsAsFactors = FALSE),
    tradeoffs = list(list(icon = "\U0001F4C9", title = "Signal vs noise", body = "Low R\u00B2 is normal; robustness across periods matters more than in-sample fit."),
                     list(icon = "\U0001F4B8", title = "Turnover vs edge", body = "Faster signals have more edge and higher costs; optimise net of costs."),
                     list(icon = "\U0001F9EA", title = "Multiple testing", body = "Record every backtest; deflate the Sharpe ratio by the number of trials.")),
    tool = "purged", refs = c("kravchenko2025", "lopezdeprado2018")),

  av = list(title = "Autonomous vehicles: road-segment readiness scoring", short = "AV readiness", icon = "\U0001F697", industry = "Transport infrastructure",
    lead = "A pilot in Cambridge, UK scores about 500 road segments for autonomous-vehicle readiness, so operators can declare an operational design domain and plan routes. Each segment gets a score from 0 to 1 and a class: GREEN above 0.65, AMBER from 0.35 to 0.65, RED below 0.35. The UK <b>Automated Vehicles Act 2024</b> (Royal Assent 20 May 2024) sets the regulatory scheme for authorising self-driving vehicles, so scores must be calibrated, explainable and auditable. The source app frames this as the Atera Analytics / CAM Pathfinder pilot; this page presents its architecture.",
    kpis = c("~500" = "segments", "50" = "features per segment", "0.65 / 0.35" = "class thresholds", "Batch" = "scoring"),
    update = "The Automated Vehicles Act 2024 is c. 10; many provisions are commenced by regulations, so check which are in force before relying on them (legislation.gov.uk).",
    flow = mk_case_flow("Road readiness: perception, physics and geometry into one explainable score",
      c(src = "Sources", fx = "Feature extraction", fs = "Feature store", mdl = "Scoring", use = "Use"),
      list(N("osm", "Road geometry", "OpenStreetMap", "store", "src"), N("img", "Street imagery", "", "store", "src"), N("sim", "Physics simulation", "Isaac Sim runs", "store", "src"), N("exp", "Expert risk labels", "rubric", "actor", "src"),
           N("geo", "Geometry features", "25: bearing, gradient, junctions", "process", "fx"), N("yolo", "Detection features", "12: YOLO on AV-critical classes", "model", "fx"), N("phy", "Physics features", "13: braking, lateral force", "process", "fx"),
           N("vec", "Segment feature vector", "50 features", "store", "fs"),
           N("xgb", "XGBoost readiness score", "calibrated, SHAP", "model", "mdl"), N("cls", "GREEN / AMBER / RED", "thresholds", "guard", "mdl"),
           N("map", "Risk map + routes", "Pareto routes", "service", "use"), N("rev", "Safety case review", "", "monitor", "use")),
      list(E("osm", "geo"), E("img", "yolo"), E("sim", "phy"), E("geo", "vec"), E("yolo", "vec"), E("phy", "vec"), E("exp", "xgb", "labels"), E("vec", "xgb"), E("xgb", "cls"), E("cls", "map"), E("cls", "rev"),
           E("rev", "exp", "disagreements", "feedback")),
      list(c("cls", "map", "rev"), c("osm", "img", "sim", "exp"), c("geo", "yolo", "phy", "vec"), c("vec", "xgb", "exp"), c("xgb", "cls", "rev"), c("cls", "map"), c("rev", "exp", "xgb")),
      list(character(0), character(0), c("osm>geo", "img>yolo", "sim>phy", "geo>vec", "yolo>vec", "phy>vec"), c("vec>xgb", "exp>xgb"), c("xgb>cls", "cls>rev"), "cls>map", "rev>exp"),
      c("Predict a calibrated readiness score per segment with three risk classes; explainability is a regulatory requirement for declaring an operational design domain.",
        "All batch: road geometry, street imagery, physics simulation outputs and expert labels for about 500 segments; no real-time need.",
        "Fifty features per segment: 25 from geometry, 12 from object detection and 13 from physics simulation, versioned together.",
        "YOLO-family detection feeds features; gradient boosting scores readiness because it handles mixed features and gives SHAP explanations.",
        "Spatial cross-validation by area (neighbouring segments are correlated), calibration, and agreement with expert labels on hard cases.",
        "A batch-scored risk map and multi-criteria route planning (safety, energy, time) with three to five Pareto-optimal routes.",
        "Re-score after road works or map changes; review disagreements between the model and experts in the safety case.")),
    stages = data.frame(Stage = KB_STAGES,
      Decision = c("Calibrated score + three classes per segment", "Batch ingestion of four sources", "One 50-feature vector per segment", "Detection model as feature extractor; XGBoost scorer", "Spatial CV; calibration; expert agreement", "Batch risk map; Pareto route planner", "Change-triggered re-scoring; safety-case review"),
      Why = c("Operators and regulators need classes they can act on", "Roads change slowly; batch is cheaper and auditable", "Keeps perception, physics and geometry aligned", "Mixed tabular features; reason codes per segment", "Random splits leak through spatial correlation", "Routes trade safety against energy and time", "Readiness changes when the road changes"), stringsAsFactors = FALSE),
    tradeoffs = list(list(icon = "\U0001F5FA", title = "Spatial leakage", body = "Neighbouring segments share conditions; split by area, not by row."),
                     list(icon = "\U0001F9FE", title = "Explainability", body = "A slightly less accurate but explainable model is the right choice when a safety case must be argued."),
                     list(icon = "\U0001F6A6", title = "Thresholds", body = "Class thresholds are policy decisions; the model supplies a calibrated score.")),
    tool = "avscore", refs = c("kravchenko2025", "avact2024", "chen2016xgb", "redmon2016", "lundberg2017"))
)

case_tool_ui <- function(k, ns) switch(MLCASES[[k]]$tool,
  pcvl = tagList(tags$p(class = "af-muted", "Pega-style arbitration ranks eligible actions by Propensity \u00D7 Context weight \u00D7 business Value \u00D7 Lever (Pega Academy, 2024). Change the inputs; contact caps remove actions before arbitration."),
    fluidRow(lapply(1:4, function(i) column(3, tags$b(c("Credit card", "Savings top-up", "Mortgage review", "Retention offer")[i]),
      sliderInput(ns(paste0("pc_p", i)), "Propensity", 0, 0.5, c(0.06, 0.18, 0.03, 0.12)[i], step = 0.01), sliderInput(ns(paste0("pc_v", i)), "Value (\u00A3)", 0, 500, c(120, 25, 400, 60)[i], step = 5),
      sliderInput(ns(paste0("pc_l", i)), "Business lever", 0.5, 2, 1, step = 0.1), checkboxInput(ns(paste0("pc_e", i)), "Eligible", TRUE)))),
    sliderInput(ns("pc_ctx"), "Context weight for the retention offer (churn risk)", 0.5, 3, 1, step = 0.1), plotlyOutput(ns("pc_plot"), height = "260px")),
  slate = tagList(tags$p(class = "af-muted", "Thirty candidates with predicted watch time, freshness, creator and topic. Re-rank to 10 items, maximising watch time subject to your guardrails."),
    fluidRow(column(4, sliderInput(ns("sl_fresh"), "Minimum fresh items in the top 10", 0, 6, 2), sliderInput(ns("sl_creator"), "Maximum items per creator", 1, 5, 2), sliderInput(ns("sl_topic"), "Maximum items per topic", 1, 10, 4)),
             column(8, uiOutput(ns("sl_kpi")), plotlyOutput(ns("sl_plot"), height = "250px")))),
  purged = tagList(tags$p(class = "af-muted", "Walk-forward folds on 1,000 trading days. Labels look h days ahead, so training samples whose label window overlaps the test fold are purged, and an embargo follows each test fold (L\u00F3pez de Prado, 2018)."),
    fluidRow(column(4, sliderInput(ns("pg_k"), "Folds", 3, 8, 5), sliderInput(ns("pg_h"), "Label horizon h (days)", 1, 20, 5), sliderInput(ns("pg_e"), "Embargo (days)", 0, 30, 10), checkboxInput(ns("pg_wf"), "Walk-forward (train only on the past)", TRUE)),
             column(8, plotlyOutput(ns("pg_plot"), height = "280px"), uiOutput(ns("pg_note"))))),
  avscore = tagList(tags$p(class = "af-muted", "A transparent stand-in for the readiness model: a logistic score over six of the fifty features, with contributions shown the way SHAP would show them. Thresholds follow the pilot's policy."),
    fluidRow(column(4, sliderInput(ns("av_grad"), "Gradient (%)", 0, 12, 3), sliderInput(ns("av_junc"), "Junctions per km", 0, 12, 4), sliderInput(ns("av_ped"), "Pedestrian detections per 100 m", 0, 30, 6),
                    sliderInput(ns("av_lat"), "Peak lateral acceleration (m/s\u00B2)", 0.5, 5, 1.8, step = 0.1), sliderInput(ns("av_mark"), "Lane-marking visibility (0\u20131)", 0, 1, 0.8, step = 0.05), checkboxInput(ns("av_tun"), "Tunnel or GNSS shadow", FALSE)),
             column(8, uiOutput(ns("av_kpi")), plotlyOutput(ns("av_plot"), height = "260px")))))

case_tool_server <- function(k, input, output, session) {
  pfx <- function(id) paste0(k, "_", id); I <- function(id) input[[pfx(id)]]; col <- GROUP_COL[["g11"]]
  switch(MLCASES[[k]]$tool,
    pcvl = { output[[pfx("pc_plot")]] <- renderPlotly({ nm <- c("Credit card", "Savings top-up", "Mortgage review", "Retention offer")
      pr <- vapply(1:4, function(i) { if (!isTRUE(I(paste0("pc_e", i)))) return(0); ctx <- if (i == 4) I("pc_ctx") %||% 1 else 1; (I(paste0("pc_p", i)) %||% 0) * ctx * (I(paste0("pc_v", i)) %||% 0) * (I(paste0("pc_l", i)) %||% 1) }, 0)
      o <- order(pr); cl <- rep("#CBD5E1", 4); cl[which.max(pr)] <- col
      plot_ly(x = pr[o], y = factor(nm[o], levels = nm[o]), type = "bar", orientation = "h", marker = list(color = cl[o]), text = sprintf("%.2f", pr[o]), textposition = "outside") %>%
        af_layout(xt = "priority = P \u00D7 C \u00D7 V \u00D7 L (ineligible actions score 0)", legend = FALSE) }) },
    slate = { cands <- local({ set.seed(5); data.frame(id = 1:30, watch = round(sort(rlnorm(30, 3, 0.5), TRUE), 1), fresh = runif(30) < 0.25, creator = sample(LETTERS[1:6], 30, TRUE, prob = c(.35, .2, .15, .1, .1, .1)), topic = sample(c("sport", "music", "news", "comedy", "tech"), 30, TRUE, prob = c(.4, .2, .15, .15, .1)), stringsAsFactors = FALSE) })
      pick <- reactive({ fr <- I("sl_fresh") %||% 0; mc <- I("sl_creator") %||% 10; mt <- I("sl_topic") %||% 10; sel <- integer(0)
        for (j in seq_len(nrow(cands))) { if (length(sel) == 10) break; c1 <- cands[j, ]; s <- cands[sel, ]
          need_fresh <- fr - sum(s$fresh); slots <- 10 - length(sel)
          if (sum(s$creator == c1$creator) >= mc || sum(s$topic == c1$topic) >= mt) next
          if (!c1$fresh && need_fresh >= slots) next
          sel <- c(sel, j) }
        sel })
      output[[pfx("sl_kpi")]] <- renderUI({ s <- cands[pick(), ]; g <- cands[1:10, ]
        gini <- function(x) { x <- sort(as.numeric(table(factor(x, levels = LETTERS[1:6])))); n <- length(x); sum((2 * seq_len(n) - n - 1) * x) / (n * sum(x)) }
        kpi_row(kpi(sprintf("%.0f%%", 100 * sum(s$watch) / sum(g$watch)), "watch time vs greedy top 10", col), kpi(sum(s$fresh), "fresh items", PAL$ok), kpi(length(unique(s$topic)), "topics", PAL$info), kpi(sprintf("%.2f", gini(s$creator)), "creator Gini (lower is fairer)", PAL$warn)) })
      output[[pfx("sl_plot")]] <- renderPlotly({ s <- pick(); d <- cands; d$chosen <- d$id %in% s
        plot_ly(d, x = ~id, y = ~watch, type = "bar", color = ~ifelse(chosen, "in slate", "not chosen"), colors = c("in slate" = col, "not chosen" = "#E2E8F0"),
                hovertext = ~sprintf("#%d creator %s, %s%s, %.1f min", id, creator, topic, ifelse(fresh, ", fresh", ""), watch), hoverinfo = "text") %>% af_layout(xt = "candidate (sorted by predicted watch time)", yt = "minutes") }) },
    purged = { output[[pfx("pg_plot")]] <- renderPlotly({ k <- I("pg_k") %||% 5; h <- I("pg_h") %||% 5; e <- I("pg_e") %||% 0; n <- 1000; edges <- round(seq(0, n, length.out = k + 2)); segs <- list()
      for (f in 1:k) { t0 <- edges[f + 1]; t1 <- edges[f + 2]
        tr <- if (isTRUE(I("pg_wf"))) list(c(0, max(0, t0 - h))) else list(c(0, max(0, t0 - h)), c(min(n, t1 + e), n))
        segs <- c(segs, lapply(tr, function(r) data.frame(fold = f, a = r[1], b = r[2], kind = "train")), list(data.frame(fold = f, a = max(0, t0 - h), b = t0, kind = "purged")),
                  list(data.frame(fold = f, a = t0, b = t1, kind = "test")), if (e > 0 && t1 < n) list(data.frame(fold = f, a = t1, b = min(n, t1 + e), kind = "embargo"))) }
      d <- do.call(rbind, segs); d <- d[d$b > d$a, ]; cl <- c(train = col, purged = PAL$err, test = PAL$warn, embargo = "#94A3B8"); p <- plot_ly()
      for (kk in names(cl)) { s <- d[d$kind == kk, ]; if (nrow(s)) p <- p %>% add_bars(x = s$b - s$a, base = s$a, y = paste("Fold", s$fold), orientation = "h", name = kk, marker = list(color = cl[[kk]])) }
      p %>% af_layout(xt = "trading day") %>% layout(barmode = "overlay", yaxis = list(autorange = "reversed")) })
      output[[pfx("pg_note")]] <- renderUI(callout(sprintf("Each test fold loses %d training days to purging, because their %d-day labels overlap it. %s", I("pg_h") %||% 5, I("pg_h") %||% 5,
        if (isTRUE(I("pg_wf"))) "Walk-forward never trains on the future, so the embargo matters only if you also train after the test period." else "Training after a test fold needs the embargo, or serial correlation leaks the test period back into training."), "info")) },
    avscore = { contrib <- reactive({ c(Gradient = -0.18 * (I("av_grad") %||% 0), Junctions = -0.16 * (I("av_junc") %||% 0), Pedestrians = -0.05 * (I("av_ped") %||% 0),
                                          `Lateral accel.` = -0.45 * ((I("av_lat") %||% 1) - 1), `Lane markings` = 2.2 * ((I("av_mark") %||% 0.5) - 0.5), Tunnel = if (isTRUE(I("av_tun"))) -1.2 else 0) })
      output[[pfx("av_kpi")]] <- renderUI({ s <- plogis(1.6 + sum(contrib())); cls <- if (s > 0.65) "GREEN" else if (s >= 0.35) "AMBER" else "RED"
        kpi_row(kpi(sprintf("%.2f", s), "readiness score", col), kpi(cls, "class", switch(cls, GREEN = PAL$ok, AMBER = PAL$warn, RED = PAL$err)), kpi("0.65 / 0.35", "policy thresholds", PAL$mute)) })
      output[[pfx("av_plot")]] <- renderPlotly({ c1 <- sort(contrib())
        plot_ly(x = c1, y = factor(names(c1), levels = names(c1)), type = "bar", orientation = "h", marker = list(color = ifelse(c1 >= 0, PAL$ok, PAL$err)), text = sprintf("%+.2f", c1), textposition = "outside") %>%
          af_layout(xt = "contribution to log-odds (base 1.6)", legend = FALSE) }) })
}

mlcases_ui <- function(t, g) { ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  ov <- data.frame(Case = vapply(MLCASES, function(c) sprintf("%s <b>%s</b>", c$icon, c$title), ""), Industry = vapply(MLCASES, `[[`, "", "industry"),
    `Core model` = c("Gradient boosting per product + Thompson sampling", "Two-tower retrieval + DLRM multi-task ranker", "Regularised ensembles, purged walk-forward", "Detection features + XGBoost scorer"),
    Serving = c("Batch daily + real-time on events", "Online, ~100 ms", "Daily batch to optimiser", "Batch risk map"),
    `Hardest problem` = c("Contact fatigue and conduct rules", "Feedback loops and harmful optimisation", "Look-ahead bias and overfitting to noise", "Spatial leakage and explainability"), check.names = FALSE, stringsAsFactors = FALSE)
  tabs <- c(list(tabPanel("\U0001F5C2 Compare all four", value = "all",
      callout("Every case follows the same seven stages from Babushkin and Kravchenko (2025): requirements, data pipeline, features, modelling, evaluation, serving and monitoring. Press <b>Play</b> on any architecture: each animation step is one of those stages.", "info"),
      html_table(ov), tags$h3(class = "af-h3", "The seven stages side by side"),
      html_table(cbind(data.frame(Stage = KB_STAGES), as.data.frame(setNames(lapply(MLCASES, function(c) c$stages$Decision), vapply(MLCASES, `[[`, "", "short")), check.names = FALSE))))),
    lapply(names(MLCASES), function(k) { c <- MLCASES[[k]]
      tabPanel(paste(c$icon, c$short), value = k,
        tags$div(class = "af-lead", style = sprintf("--lc:%s;", col), HTML(c$lead)),
        kpi_row(lapply(names(c$kpis), function(v) kpi(v, c$kpis[[v]], col))),
        af_card("Architecture: play it to walk the seven stages", icon_txt = "\U0001F9ED", flow_ui(c$flow, id = paste0(t$id, "-", k))),
        fluidRow(column(7, af_card("Stage by stage: decision and reason", icon_txt = "\U0001F4CB", html_table(c$stages))),
                 column(5, af_card("Trade-offs", icon_txt = "\u2696", concept_cards(c$tradeoffs, col, cols = 1)), callout(c$update, "info"))),
        af_card("Try it", icon_txt = "\U0001F39B", case_tool_ui(k, function(id) ns(paste0(k, "_", id)))),
        refs_box(c$refs, id = paste0(t$id, "-", k, "-refs"), title = paste(c$short, "\u00B7 references")))
    }))
  page_shell(t, g, c("4 industries", "7 stages each", "Animated architectures", "A working tool per case"), tabs)
}
mlcases_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  observeEvent(input$sub, log_event("visit", t$id, input$sub), ignoreInit = FALSE, once = TRUE)
  for (k in names(MLCASES)) case_tool_server(k, input, output, session)
})
