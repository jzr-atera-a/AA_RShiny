# R/interview.R — Group 7 custom page: the Interview Studio.
# Integrates the "AI Engineering Prep" app (role mapping of a VP of Research, ML job description onto Huyen, 2025, and
# its mock interview) and the "MTS Frontier AI Prep" app (four focus stations, the Frame-Evidence-Mechanism-Tradeoffs-
# Decision structure and its scenario bank). Answers are scored offline for structure; Claude grading is optional.

IV_STEPS <- c(frame = "Frame", evidence = "Evidence", mechanism = "Mechanism", tradeoffs = "Trade-offs", decision = "Decision")
IV_CUES <- list(
  frame = c("the question", "what is being", "claim", "at stake", "goal", "restate", "in other words", "the real question", "is asking", "objective", "success means", "the risk is"),
  evidence = c("sample", "data", "baseline", "logs", "transcripts", "n =", "n=", "items", "measure", "metric", "eval", "held-out", "held out", "examples", "rate", "%", "interval", "variance"),
  mechanism = c("because", "cause", "mechanism", "root cause", "which means", "leads to", "so that", "step", "first", "then", "why", "drives", "explains"),
  tradeoffs = c("trade-off", "tradeoff", "risk", "limitation", "however", "but ", "alternative", "cost", "downside", "caveat", "uncertain", "might not", "could also"),
  decision = c("recommend", "i would", "i'd", "next step", "by friday", "by thursday", "this week", "decision", "ship", "hold", "propose", "plan", "by end of", "deadline", "timeline"))

IV_ROLES <- list(
  aieng = list(title = "VP of Research, Machine Learning at A1 (AI engineering)", short = "AI engineering role",
    blurb = "From the 'AI Engineering Prep' app: as that app describes it, A1 is an independent AI startup building a proactive assistant on top of everyday tools (email, notes, tasks). The job description asks for reliability of long-running, multi-step workflows despite non-deterministic models, evaluation of real-world usefulness rather than benchmark vanity, build-versus-adapt judgment, and guardrails as first-class concerns.",
    map = data.frame(`Job requirement` = c("Context, memory, reasoning, planning, orchestration", "Design new architectures vs adapt frontier models", "Evaluation of real-world usefulness, robustness, safety", "Alignment, safety and guardrails", "Frontier techniques: RAG, MoE, distillation, multi-agent", "Reliability and cost at scale", "Builder's mindset; set the technical bar"),
      `Huyen (2025)` = c("Ch. 6 RAG and agents", "Ch. 2, 4, 7", "Ch. 3\u20134", "Ch. 5, 10", "Ch. 2, 6, 8", "Ch. 9\u201310", "Ch. 1, 10"),
      `Study here` = c("g3_rag", "g5_select", "g5_metrics", "g6_threat", "g1_aieng", "g6_infer", "g1_aieng"), check.names = FALSE, stringsAsFactors = FALSE)),
  mts = list(title = "Member of Technical Staff, Frontier AI (research and evaluation)", short = "Frontier AI research role",
    blurb = "From the 'MTS Frontier AI Prep' app: end-to-end ownership of research and evaluation, from problem framing and data design to quality calibration and validating that a signal is real; translating messy production behaviour into structured research; acting as a quality gate; and communicating evidence-based narratives with trade-offs and limitations.",
    map = data.frame(`Job requirement` = c("Validate that a signal is real; act as a quality gate", "Task definitions, annotation schemas, rubrics, incentives", "Diagnose failures; find root causes and edge cases", "Translate production behaviour into evaluation frameworks", "Communicate evidence, trade-offs and limitations", "Improve model performance through evaluation and iteration"),
      Station = c("Research signal judgment", "ML-oriented data design", "Ops \u2192 research translation", "Ops \u2192 research translation", "Stakeholder judgment", "All four stations"),
      `Study here` = c("g5_signal", "g5_datadesign", "g5_failures", "g5_failures", "g5_signal", "g5_bench"), check.names = FALSE, stringsAsFactors = FALSE)))

IV_BANK <- data.frame(track = c(rep("aieng", 12), rep("mts", 12)),
  topic = c("Ch. 1 AI engineering", "Ch. 2 Foundation models", "Ch. 3 Evaluation", "Ch. 4 Model selection", "Ch. 5 Prompting and defence", "Ch. 6 RAG and agents", "Ch. 6 Memory", "Ch. 7 Fine-tuning", "Ch. 8 Dataset engineering", "Ch. 9 Inference", "Ch. 10 Architecture", "Ch. 10 Feedback",
            "Research signal", "Research signal", "Research signal", "Data design", "Data design", "Data design", "Ops \u2192 research", "Ops \u2192 research", "Ops \u2192 research", "Stakeholder judgment", "Stakeholder judgment", "Stakeholder judgment"),
  q = c("Our CEO wants to train our own foundation model for a proactive email assistant. How do you respond?",
        "Tool-calling steps in our agent occasionally produce malformed JSON even at the same prompt. Explain why and what you would do.",
        "Define an evaluation framework for 'real-world usefulness' of a task-completion assistant, beyond benchmark scores.",
        "Walk me through choosing between a frontier API and a fine-tuned open-weight model for a high-volume routing step.",
        "Our assistant reads users' emails and can send messages. How would you defend it against prompt injection?",
        "A 12-step workflow succeeds 60% of the time. How do you find out why and raise it to 90%?",
        "Design persistent memory so the assistant remembers user preferences across weeks without contradictions.",
        "A team proposes fine-tuning to fix factual errors about our product catalogue. What do you advise?",
        "Build the dataset strategy for improving the assistant's scheduling skill over the next quarter.",
        "Interactive replies feel slow and background jobs are expensive. Plan the inference changes.",
        "Sketch the production architecture of a reliable agentic assistant and say where reliability is won.",
        "What user-feedback signals would you collect, and how would they change the model and evals?",
        "An eval shows the new model 8 points higher on a 100-item rubric set built last week. Do you report it?",
        "Your team reports a 12% jump on an internal eval after a prompt change; the eval was updated two weeks ago. First move?",
        "How would you tell the difference between 'the model got better' and 'the eval got easier'?",
        "Design a rubric for grading whether a chatbot answer is over-confident, and how you would calibrate raters.",
        "Agreement between raters on a new safety rubric is low. What do you do?",
        "You must build an annotation pipeline for agent traces with limited expert time. How do you design it?",
        "Users say the agent 'sometimes ignores instructions in long conversations'. You have 40 transcripts. Walk me through it.",
        "A client says the model feels 'less careful' since an update but has no examples. How do you investigate?",
        "Three unrelated bug reports might share a root cause. How do you confirm it before proposing a new eval category?",
        "A client wants to publish a case study based on 5 cherry-picked examples. What do you say in the meeting?",
        "A PM wants to ship based on a great 5-example demo. How do you handle the conversation?",
        "Explain to a non-technical executive why an apparent improvement might not be one, without sounding obstructive."),
  stringsAsFactors = FALSE)

iv_score <- function(txt) { t <- tolower(txt %||% ""); words <- length(strsplit(trimws(t), "\\s+")[[1]])
  s <- vapply(names(IV_STEPS), function(k) { h <- sum(vapply(IV_CUES[[k]], function(c) grepl(c, t, fixed = TRUE), TRUE)); min(2, h) }, 0)
  nums <- length(gregexpr("[0-9]+(\\.[0-9]+)?%?", t)[[1]][gregexpr("[0-9]+(\\.[0-9]+)?%?", t)[[1]] > 0])
  spec <- min(2, nums); len <- if (words < 60) 0 else if (words < 120) 1 else 2
  list(steps = s, specificity = spec, length = len, words = words, total = round(100 * (sum(s) + spec + len) / 14)) }

iv_tips <- function(sc) { t <- character(0)
  if (sc$steps[["frame"]] < 2) t <- c(t, "<b>Frame</b>: restate the claim or question and what is at stake if you get it wrong.")
  if (sc$steps[["evidence"]] < 2) t <- c(t, "<b>Evidence</b>: say what you would look at first, with sample sizes, baselines and who is affected.")
  if (sc$steps[["mechanism"]] < 2) t <- c(t, "<b>Mechanism</b>: walk through the reasoning step by step: why would this happen?")
  if (sc$steps[["tradeoffs"]] < 2) t <- c(t, "<b>Trade-offs</b>: name at least one limitation, risk or alternative reading.")
  if (sc$steps[["decision"]] < 2) t <- c(t, "<b>Decision</b>: end with a recommendation and a concrete next step with a timeline.")
  if (sc$specificity < 2) t <- c(t, "<b>Specificity</b>: use numbers, even hypothetical ones: 'is +8 outside the ~5-point noise band?' beats 'check variance'.")
  if (sc$length < 1) t <- c(t, "<b>Depth</b>: aim for 120\u2013300 words, about two minutes spoken.")
  t }

iv_flow <- function() { f <- flow("One answer structure for every scenario", c(f = "Frame", e = "Evidence", m = "Mechanism", t = "Trade-offs", d = "Decision"),
  nodes = list(N("q", "Scenario", "", "actor", "f"), N("fr", "Restate + stakes", "what is claimed?", "data", "f"),
               N("ev", "What I'd look at first", "samples, baselines, n", "store", "e"), N("nm", "Numbers", "even hypothetical", "monitor", "e"),
               N("me", "Reasoning step by step", "systems thinking", "process", "m"),
               N("tr", "Limits + alternatives", "don't oversell", "guard", "t"),
               N("de", "Recommendation", "", "actor", "d"), N("nx", "Next step + timeline", "'by Thursday'", "service", "d")),
  edges = list(E("q", "fr"), E("fr", "ev"), E("ev", "nm"), E("nm", "me"), E("ev", "me"), E("me", "tr"), E("tr", "de"), E("de", "nx"), E("nx", "q", "what would change my mind", "feedback")),
  steps = list(S("Frame", "Restate the situation and what is at stake if you are wrong.", c("q", "fr"), "q>fr"),
               S("Evidence", "What you would look at first, concretely: sample sizes, baselines, who is affected.", c("fr", "ev", "nm"), c("fr>ev", "ev>nm")),
               S("Mechanism", "Walk through the reasoning; this is where systems thinking is judged.", c("ev", "nm", "me"), c("nm>me", "ev>me")),
               S("Trade-offs", "At least one limitation, risk or alternative reading.", c("me", "tr"), "me>tr"),
               S("Decision", "A recommendation and a next step with a timeline; say what would change your mind.", c("tr", "de", "nx", "q"), c("tr>de", "de>nx", "nx>q"))))
  f$ambient <- TRUE; f$autoplay <- TRUE; f }

iv_loop <- function() { f <- flow("The four stations of a frontier research and evaluation role", c(a = "Observe", b = "Design", c = "Validate", d = "Communicate"),
  nodes = list(N("ops", "Ops \u2192 research translation", "failures to eval dimensions", "process", "a"), N("dd", "ML-oriented data design", "tasks, rubrics, raters", "data", "b"),
               N("rs", "Research signal judgment", "is the result real?", "guard", "c"), N("sj", "Stakeholder judgment", "evidence-based narratives", "actor", "d"), N("prod", "Production behaviour", "", "store", "a")),
  edges = list(E("prod", "ops"), E("ops", "dd", "eval spec"), E("dd", "rs", "labelled data"), E("rs", "sj", "verdict"), E("sj", "prod", "decisions ship", "feedback")),
  steps = list(S("Observe production", "Messy behaviour becomes a measurable failure mechanism.", c("prod", "ops"), "prod>ops"),
               S("Design the data", "Tasks, rubrics and calibrated raters for the new eval.", c("ops", "dd"), "ops>dd"),
               S("Validate the signal", "Five checks before believing any gain.", c("dd", "rs"), "dd>rs"),
               S("Communicate and decide", "Recommendation first; the decision changes production.", c("rs", "sj", "prod"), c("rs>sj", "sj>prod"))))
  f$ambient <- TRUE; f$autoplay <- TRUE; f }

interview_ui <- function(t, g) { ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  goto <- function(tid) if (!is.null(ALL_TOPICS[[tid]])) tags$a(href = "#", onclick = paste0(js_set("goto_tab", sprintf("'%s'", tid)), "; return false;"), ALL_TOPICS[[tid]]$short %||% tid) else tid
  role_tab <- function(k) { r <- IV_ROLES[[k]]; m <- r$map; m$`Study here` <- vapply(m$`Study here`, function(x) as.character(goto(x)), "")
    tagList(tags$div(class = "af-lead", style = sprintf("--lc:%s;", col), HTML(r$blurb)), af_card(paste("Job requirements \u2194 where to study them"), icon_txt = "\U0001F517", html_table(m))) }
  page_shell(t, g, c("2 role tracks", sprintf("%d scenario questions", nrow(IV_BANK)), "Timed mock interviews", "Instant structure scoring"), list(
    tabPanel("\U0001F3AF Roles", value = "roles", callout("Both source apps were written for specific job descriptions. The tables connect each requirement to the topics in this app where it is taught, so preparing for the interview and working through the course become the same activity.", "info"),
      tabsetPanel(type = "pills", tabPanel(IV_ROLES$aieng$short, role_tab("aieng")), tabPanel(IV_ROLES$mts$short, role_tab("mts"), af_card("The four stations are one loop", icon_txt = "\U0001F501", flow_ui(iv_loop(), id = paste0(t$id, "-loop")))))),
    tabPanel("\U0001F9F1 Answer structure", value = "frame",
      af_card("Frame \u2192 Evidence \u2192 Mechanism \u2192 Trade-offs \u2192 Decision", icon_txt = "\U0001F9ED", flow_ui(iv_flow(), id = paste0(t$id, "-femtd"))),
      fluidRow(column(6, af_card("Worked example: research signal", icon_txt = "\U0001F4D8", tags$pre("claim:     +8 points on the 100-item rubric set built last week\ncheck 1:   was the set used during model selection? if yes, contaminated\ncheck 2:   is +8 outside run-to-run noise (~5 points)?\ncheck 3:   the grader model also changed: re-run old model with new grader\ncheck 4:   re-test on a fresh 50-item held-out slice\ncheck 5:   compare per-category error rates, not only the total\nverdict:   hold the claim until checks 2-4 are re-run (by Thursday)"))),
               column(6, af_card("How the answers are judged", icon_txt = "\u2696", tags$ul(class = "af-list", tags$li("Lead with the recommendation, then the reasoning (Minto, 2009)."), tags$li("Use specific numbers; hypothetical figures are fine, vagueness is not."),
                 tags$li("Even a two-minute answer should hit Frame and Decision."), tags$li("Holding a claim back is good judgment; pair it with a path forward."), tags$li("Keep one concrete example ready per focus area.")))))),
    tabPanel("\U0001F3A4 Mock interview", value = "mock",
      fluidRow(column(4, af_card("Question", icon_txt = "\u2753", selectInput(ns("iv_track"), "Track", c("AI engineering role" = "aieng", "Frontier AI research role" = "mts", "Mixed" = "all"), "all"),
                                 uiOutput(ns("iv_topic_ui")), actionButton(ns("iv_rand"), "Random question", class = "af-btn-ghost"),
                                 selectInput(ns("iv_mins"), "Time limit", c("2 minutes" = 120, "3 minutes" = 180, "5 minutes" = 300), 180),
                                 tags$div(class = "af-timer", style = "font-size:30px;font-weight:800;margin:10px 0;", tags$span(id = ns("iv_clock"), "03:00")),
                                 tags$button(class = "btn af-btn", onclick = sprintf("afIvStart('%s', document.getElementById('%s').value)", ns("iv_clock"), ns("iv_mins")), "Start timer"))),
               column(8, uiOutput(ns("iv_q")), textAreaInput(ns("iv_ans"), NULL, "", width = "100%", height = "230px", placeholder = "Answer as you would speak it: Frame, Evidence, Mechanism, Trade-offs, Decision\u2026"),
                      actionButton(ns("iv_score"), "Score my answer", class = "af-btn"), actionButton(ns("iv_claude"), "Grade with Claude", class = "af-btn-ghost"), uiOutput(ns("iv_res")))),
tags$script(HTML("window.afIvStart=function(id,secs){var el=document.getElementById(id);if(!el)return;if(window.afIvT)clearInterval(window.afIvT);var s=parseInt(secs,10);var f=function(){var m=Math.floor(s/60),r=s%60;el.textContent=(m<10?'0':'')+m+':'+(r<10?'0':'')+r;el.style.color=s<=20?'#DC2626':'';if(s<=0){clearInterval(window.afIvT);el.textContent='Time!';}s--;};f();window.afIvT=setInterval(f,1000);};"),
    tabPanel("\U0001F4C8 History", value = "hist", uiOutput(ns("iv_hist")))))))
}

interview_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  col <- GROUP_COL[[g$id]]; hist <- reactiveVal(data.frame(time = character(0), question = character(0), score = numeric(0), words = integer(0), grader = character(0), stringsAsFactors = FALSE))
  observeEvent(input$sub, log_event("visit", t$id, input$sub), ignoreInit = FALSE, once = TRUE)
  bank <- reactive({ if (identical(input$iv_track, "all")) IV_BANK else IV_BANK[IV_BANK$track == input$iv_track, ] })
  output$iv_topic_ui <- renderUI({ b <- bank(); selectInput(session$ns("iv_qi"), "Scenario", setNames(rownames(b), sprintf("%s: %s", b$topic, substr(b$q, 1, 60))), rownames(b)[1]) })
  observeEvent(input$iv_rand, { b <- bank(); updateSelectInput(session, "iv_qi", selected = sample(rownames(b), 1)) })
  cur <- reactive({ req(input$iv_qi); IV_BANK[as.integer(input$iv_qi), ] })
  output$iv_q <- renderUI({ q <- cur(); tags$div(class = "af-lead", style = sprintf("--lc:%s;", col), tags$div(class = "af-muted", q$topic), tags$b(q$q)) })
  record <- function(score, grader) { h <- hist(); hist(rbind(h, data.frame(time = format(Sys.time(), "%H:%M"), question = substr(cur()$q, 1, 70), score = score, words = iv_score(input$iv_ans)$words, grader = grader)))
    log_event("interview", t$id, cur()$topic, score, 100, list(grader = grader)) }
  observeEvent(input$iv_score, { sc <- iv_score(input$iv_ans); record(sc$total, "structure check")
    output$iv_res <- renderUI({ v <- c(sc$steps, Specificity = sc$specificity, Depth = sc$length); names(v)[1:5] <- IV_STEPS
      tagList(kpi_row(kpi(paste0(sc$total, "%"), "structure score", col), kpi(sc$words, "words", PAL$info)),
        plotlyOutput(session$ns("iv_radar"), height = "260px"),
        if (length(iv_tips(sc))) callout(paste(iv_tips(sc), collapse = "<br>"), "tip") else callout("All five steps are present, with numbers and enough depth.", "ok"),
        tags$p(class = "af-muted", "This is a heuristic check of structure and specificity, not a judgment of whether the content is right. Use 'Grade with Claude' for a content review.")) })
    output$iv_radar <- renderPlotly({ v <- c(sc$steps, sc$specificity, sc$length); th <- c(unname(IV_STEPS), "Specificity", "Depth")
      plot_ly(type = "scatterpolar", r = c(v, v[1]), theta = c(th, th[1]), fill = "toself", line = list(color = col)) %>% layout(polar = list(radialaxis = list(range = c(0, 2), dtick = 1)), showlegend = FALSE, paper_bgcolor = "rgba(0,0,0,0)", margin = list(l = 40, r = 40, t = 20, b = 20)) }) })
  observeEvent(input$iv_claude, {
    if (!claude_has_key()) { output$iv_res <- renderUI(callout("Connect Claude first (API &amp; Design Studio \u2192 Claude Connection). The structure check works without a key.", "warn")); return() }
    if (nchar(trimws(input$iv_ans %||% "")) < 40) { output$iv_res <- renderUI(callout("Write a fuller answer first.", "warn")); return() }
    sys <- "You are a rigorous interviewer for senior AI research and engineering roles. Grade the candidate's answer. Reply with JSON only: {\"scores\": {\"frame\": 0-4, \"evidence\": 0-4, \"mechanism\": 0-4, \"tradeoffs\": 0-4, \"decision\": 0-4}, \"overall\": 0-100, \"strengths\": [\"...\"], \"gaps\": [\"...\"], \"model_answer_outline\": [\"...\"]}"
    r <- claude_call(sprintf("Question: %s\n\nCandidate answer:\n%s", cur()$q, input$iv_ans), system = sys, max_tokens = 1200, temperature = 0.2)
    j <- if (isTRUE(r$ok)) extract_json(r$text) else NULL
    if (is.null(j)) { output$iv_res <- renderUI(callout(paste("Claude grading failed:", esc(r$error %||% "the reply was not valid JSON")), "warn")); return() }
    record(as.numeric(j$overall %||% NA), "Claude")
    output$iv_res <- renderUI(tagList(kpi_row(kpi(paste0(j$overall, "%"), "Claude's overall grade", col), lapply(names(IV_STEPS), function(k) kpi(paste0(j$scores[[k]] %||% "-", "/4"), IV_STEPS[[k]], PAL$info))),
      fluidRow(column(4, af_card("Strengths", icon_txt = "\u2705", tags$ul(lapply(unlist(j$strengths), tags$li)))), column(4, af_card("Gaps", icon_txt = "\U0001F527", tags$ul(lapply(unlist(j$gaps), tags$li)))),
               column(4, af_card("A strong answer would cover", icon_txt = "\U0001F4DD", tags$ol(lapply(unlist(j$model_answer_outline), tags$li))))))) })
  output$iv_hist <- renderUI({ h <- hist(); if (!nrow(h)) return(callout("No attempts yet in this session. Scores are also saved to your progress log.", "info"))
    tagList(plotlyOutput(session$ns("iv_hplot"), height = "240px"), html_table(h)) })
  output$iv_hplot <- renderPlotly({ h <- hist(); req(nrow(h)); plot_ly(x = seq_len(nrow(h)), y = h$score, type = "scatter", mode = "lines+markers", color = h$grader, colors = c(col, PAL$warn)) %>% af_layout(xt = "attempt", yt = "score") %>% layout(yaxis = list(range = c(0, 100))) })
})
