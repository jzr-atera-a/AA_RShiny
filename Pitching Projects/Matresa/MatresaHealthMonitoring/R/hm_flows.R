# R/hm_flows.R
# ===============================================================================
# Animated architecture diagrams added to the existing Maternal Health Monitor
# subtabs (v2.0). Same engine as the content groups (R/flow.R + www/js/flow.js).
# ===============================================================================

hm_flow_block <- function(spec, id, title, note = NULL) {
  div(class = "mx-embed", style = "--gc:#224B4D;margin-top:14px;",
    tags$h4(class = "mx-embed-h", icon("project-diagram"), " ", title),
    if (!is.null(note)) p(class = "mx-muted", note),
    flow_ui(spec, id = id))
}

HM_FLOWS <- list(
  continuity = flow("Touchpoints across the maternal journey: standard care against continuous support",
    lanes = c(preg = "Pregnancy", birth = "Birth", post = "Postnatal", rtw = "Return to work"),
    nodes = list(
      N("ante", "Antenatal appointments", "frequent, baby-focused", "service", "preg", 1),
      N("base", "App baseline capture", "mood, sleep, support", "process", "preg", 2),
      N("b", "Birth (week 0)", "anchor for every timeline", "actor", "birth", 1),
      N("hv", "Health visitor contacts", "mainly baby checks", "service", "post", 1),
      N("six", "6-8 week check", "the one structured mental health check", "guard", "post", 2),
      N("cont", "Continuous check-ins", "every week, compared to her own baseline", "monitor", "post", 3),
      N("gap", "Little structured contact", "where symptoms often emerge", "external", "rtw", 1),
      N("rtwc", "Return-to-work support", "anonymised employer insights only", "process", "rtw", 3)),
    edges = list(E("ante", "b"), E("b", "hv"), E("hv", "six"), E("six", "gap", "then"), E("base", "cont", "baseline", "feedback"), E("b", "cont"), E("cont", "rtwc")),
    steps = list(
      S("Pregnancy is well served", "Antenatal care has frequent contact, but it is mostly about the baby.", c("ante", "b"), c("ante>b")),
      S("After birth, contact thins out", "Health visitor contact focuses on the baby; the 6-8 week check is the one structured mental health check.", c("b", "hv", "six"), c("b>hv", "hv>six")),
      S("Then the gap", "After that check there is little structured contact, through the return to work.", c("six", "gap"), c("six>gap")),
      S("Continuous support closes the gap", "A baseline captured in pregnancy lets weekly check-ins compare each mother to herself.", c("base", "cont", "b"), c("base>cont", "b>cont")),
      S("Through the return to work", "Support continues across the transition, with only anonymised, aggregate insight shared with employers.", c("cont", "rtwc"), c("cont>rtwc"))),
    autoplay = TRUE),

  twin = flow("The maternal digital twin: inputs, one longitudinal record, four outputs",
    lanes = c(inp = "Input signals", twin = "Intelligence layer", out = "Outputs"),
    nodes = list(
      N("mood", "Mood check-ins", "", "data", "inp", 1), N("bp", "Blood pressure", "zeros treated as missing", "data", "inp", 2),
      N("sleep", "Sleep", "not yet captured reliably", "data", "inp", 3), N("sym", "Symptoms", "", "data", "inp", 4),
      N("care", "Care history", "", "data", "inp", 5), N("work", "Work and support context", "", "data", "inp", 6),
      N("tw", "Maternal digital twin", "one longitudinal record per mother", "model", "twin", 3),
      N("base", "Own-baseline comparison", "not a population average", "process", "twin", 5),
      N("guid", "Personalised guidance", "", "service", "out", 1), N("scr", "Clinical screening", "EPDS / PHQ-9, RAG-scored", "guard", "out", 2),
      N("ew", "Early detection", "divergence from baseline", "monitor", "out", 4), N("emp", "Anonymised employer insights", "aggregate only", "external", "out", 6)),
    edges = list(E("mood", "tw"), E("bp", "tw"), E("sleep", "tw"), E("sym", "tw"), E("care", "tw"), E("work", "tw"), E("tw", "base", "history", "feedback"),
                 E("tw", "guid"), E("tw", "scr"), E("base", "ew"), E("tw", "emp", "aggregate", "event")),
    steps = list(
      S("Six input streams", "Mood, blood pressure, sleep, symptoms, care history and work context arrive continuously.", c("mood", "bp", "sleep", "sym", "care", "work"), character(0)),
      S("Everything passes through the twin", "No input feeds an output directly; the twin keeps one longitudinal record per mother.", c("mood", "bp", "sleep", "sym", "care", "work", "tw"), c("mood>tw", "bp>tw", "sleep>tw", "sym>tw", "care>tw", "work>tw")),
      S("Compare each mother to herself", "The twin's history is the baseline, so change is measured against her own normal.", c("tw", "base"), c("tw>base")),
      S("Guidance and screening", "Personalised guidance and scored screening at scheduled checks.", c("tw", "guid", "scr"), c("tw>guid", "tw>scr")),
      S("Early detection", "Divergence from the baseline raises a flag before a clinical threshold is crossed.", c("base", "ew"), c("base>ew")),
      S("Employer insight is aggregate only", "Never individual data; only anonymised, aggregate signals.", c("tw", "emp"), c("tw>emp")))),

  trajectory = flow("Monitoring logic: change against her own baseline, and the separate safety trigger",
    lanes = c(sig = "Signals", score = "Scoring", rule = "Rules", act = "Action"),
    nodes = list(
      N("s", "Daily mood and check-ins", "the richest real-user source (D1)", "data", "sig", 1),
      N("e", "Scheduled questionnaire", "EPDS or PHQ-9, item by item", "data", "sig", 3),
      N("c", "Scored totals over time", "per woman, dated", "model", "score", 1),
      N("b", "Versus her own baseline", "trajectory, not a snapshot", "process", "score", 2),
      N("f", "Sustained change", "monitoring, not prediction", "monitor", "rule", 2),
      N("i10", "Self-harm item positive", "EPDS Q10 or PHQ-9 Q9; never blended", "guard", "rule", 3),
      N("cl", "Offer support via midwife or GP", "a conversation, not a diagnosis", "actor", "act", 2),
      N("urg", "Same-day route", "named responder", "actor", "act", 3)),
    edges = list(E("s", "c"), E("c", "b"), E("b", "f"), E("f", "cl", "recommend"), E("e", "c", "totals"), E("e", "i10"), E("i10", "urg", "same day", "event")),
    steps = list(
      S("Signals become scored totals", "Check-ins and scheduled questionnaires are stored item by item and dated.", c("s", "e", "c"), c("s>c", "e>c")),
      S("Read as a trajectory", "Each woman is compared with her own baseline over weeks, which is monitoring (D3 keeps it apart from prediction).", c("c", "b"), c("c>b")),
      S("Only a sustained change counts", "One bad day does not raise a flag.", c("b", "f"), c("b>f")),
      S("A flag means an offer of support", "Routed to her midwife or GP; it does not diagnose.", c("f", "cl"), c("f>cl")),
      S("The self-harm item is separate", "Any positive answer bypasses every score and goes to the named responder the same day.", c("e", "i10", "urg"), c("e>i10", "i10>urg")))),

  pathway = flow("Layered intervention pathway from 8 weeks before birth to 24 months",
    lanes = c(pre = "Prenatal", early = "Early postnatal", est = "Established", rtw = "Return to work", ext = "Extended"),
    nodes = list(
      N("p1", "Psychoeducation and baseline", "week -8", "process", "pre", 1), N("p2", "Support network mapping", "week -4", "process", "pre", 2),
      N("e1", "First continuous check-in review", "week 2", "monitor", "early", 1), N("e2", "EPDS screening, RAG-scored", "week 7", "guard", "early", 2),
      N("s1", "Peer support / health visitor", "week 12", "service", "est", 1), N("s2", "Trajectory flag window", "week 26", "monitor", "est", 2),
      N("r1", "Return-to-work planning", "week 39", "process", "rtw", 1), N("r2", "Transition support", "week 52", "service", "rtw", 2),
      N("x1", "Matrescence review", "18 months", "monitor", "ext", 1), N("x2", "Handoff to standard care", "24 months", "store", "ext", 2)),
    edges = list(E("p1", "p2"), E("p2", "e1"), E("e1", "e2"), E("e2", "s1"), E("s1", "s2"), E("s2", "r1"), E("r1", "r2"), E("r2", "x1"), E("x1", "x2")),
    steps = list(
      S("Start before birth", "A baseline and the support network are mapped before the baby arrives.", c("p1", "p2"), c("p1>p2")),
      S("Close the early gap", "The first continuous review and a validated screen in the first weeks.", c("p2", "e1", "e2"), c("p2>e1", "e1>e2")),
      S("Evidence-based support", "Peer and health visitor support, then the trajectory flag window once enough data exists.", c("e2", "s1", "s2"), c("e2>s1", "s1>s2")),
      S("Plan the return to work", "A known high-risk transition gets its own support.", c("s2", "r1", "r2"), c("s2>r1", "r1>r2")),
      S("Extended review and handoff", "A matrescence review at 18 months, then handoff to standard care at 24 months.", c("r2", "x1", "x2"), c("r2>x1", "x1>x2"))))
)
