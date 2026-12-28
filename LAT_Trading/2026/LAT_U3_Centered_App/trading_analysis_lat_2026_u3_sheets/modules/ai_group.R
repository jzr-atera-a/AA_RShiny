# modules/ai_group.R - 27 Dec 2026 (1.21.0): the AI main group - Machine Learning (was Trading Desk H), Reinforcement Learning
# (was H2) and AI Agents (new). Each page opens with its animated architecture diagrams (R/utils_ai_diagrams.R, drawn by
# www/js/ai_flow.js: Play, step, speed, tokens on the active links, SVG/PNG export) and keeps the full lab it had before.

ai_diagram_block <- function(d, id) tags$div(class = "ai-block",
  tags$p(style = "margin:14px 0 6px;color:#334155;font-size:14px;", HTML(d$intro)),
  ai_flow_ui(d$spec, id = id),
  if (length(d$decisions)) tags$div(class = "ai-grid", lapply(d$decisions, function(x) tags$div(class = "ai-card", x))),
  tags$details(style = "margin:-4px 0 18px;", tags$summary(style = "cursor:pointer;color:#008A82;font-weight:700;font-size:13px;", "Components of this diagram"), ai_flow_parts_table(d$spec)))

ai_diagrams_ui <- function(key, lead) { D <- AI_DIAGRAMS[[key]]
  tags$div(class = "ai-page", tags$div(class = "ai-hero", tags$h3(sprintf("%d animated architecture diagrams", length(D))), tags$p(lead)),
    tags$div(class = "ai-grid", lapply(seq_along(D), function(i) tags$a(class = "ai-card", href = paste0("#ai-", key, "-", i), style = "text-decoration:none;color:inherit;", tags$b(sprintf("%d. %s", i, D[[i]]$spec$title)), D[[i]]$intro))),
    lapply(seq_along(D), function(i) tags$div(id = paste0("ai-", key, "-", i), ai_diagram_block(D[[i]], paste0("aiflow_", key, "_", i))))) }

ai_ml_ui <- function() tabsetPanel(id = "ai_ml_tabs", type = "pills",
  tabPanel("Machine learning lab", tags$br(), ml_lab_ui("ml_lab"), qr_mlv_ui("qr_mlv")),
  tabPanel("Architecture diagrams", tags$br(), ai_diagrams_ui("ml", "How the machine learning page works, from candles to a forecast or a clear NO TRADE: data, features and labels, walk-forward testing, the eight models, Kalman and GARCH, tuning and explanations, monitoring, and the route to a DEMO deal. Press Play on any diagram, or click a step.")))

ai_rl_ui <- function() tabsetPanel(id = "ai_rl_tabs", type = "pills",
  tabPanel("Reinforcement learning lab", tags$br(), rl_lab_ui("rl_lab")),
  tabPanel("Architecture diagrams", tags$br(), ai_diagrams_ui("rl", "How the agents on the RL page learn and how they are judged: the learning loop, the markets they learn on, Q-learning, recurrent RL for the Sharpe ratio, the exit-rule bandit, the chain of statistical evidence, and how a policy could advise the desk safely.")))

ai_table <- function(df) tags$div(style = "overflow-x:auto;", tags$table(class = "ai-table", tags$thead(tags$tr(lapply(names(df), tags$th))), tags$tbody(lapply(seq_len(nrow(df)), function(i) tags$tr(lapply(df[i, ], function(x) tags$td(as.character(x))))))))

ai_agents_ui <- function() tags$div(class = "ai-page",
  tags$div(class = "ai-hero", tags$h3("AI Agents: three solid architectures for this app's processes"),
    tags$p("1. Automated technical analysis recognition. 2. Automated trading with technical, statistical and fundamental analysis. 3. Automated operations for investor offices and hedge funds. Each is drawn as an animated architecture, with a detailed view, then the platform they share, the guardrails and how agents are evaluated before they are trusted. These are designs for study: in this app agents prepare and you decide - DEMO account only, nothing is sent to a broker without your confirmation.")),
  tabsetPanel(id = "ai_ag_tabs", type = "pills",
    tabPanel("The three architectures", tags$br(), tags$div(class = "ai-sec", tags$div(class = "ai-h3", "The three architectures compared"), ai_table(AI_ARCH_TABLE)),
      lapply(1:6, function(i) tags$div(id = paste0("ai-ag-", i), ai_diagram_block(AI_DIAGRAMS$ag[[i]], paste0("aiflow_ag_", i))))),
    tabPanel("Shared platform, guardrails & evaluation", tags$br(), lapply(7:9, function(i) tags$div(id = paste0("ai-ag-", i), ai_diagram_block(AI_DIAGRAMS$ag[[i]], paste0("aiflow_ag_", i))))),
    tabPanel("Use cases in this app", tags$br(), tags$div(class = "ai-sec", tags$div(class = "ai-h3", "Where agents would automate or optimise the processes this app covers"),
      tags$p(style = "color:#334155;", "Every row is a process that already exists in the app. The last column is what stays with you."), ai_table(AI_USE_CASES)))))
