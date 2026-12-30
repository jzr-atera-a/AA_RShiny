# R/glance.R - the "At a glance" page of the thesis and of each paper: headline numbers, the argument in one
# paragraph, contributions, an animated pipeline (www/js/tec_flow.js), key equations (KaTeX) and charts redrawn from
# the values reported in each work. Every number here is taken from the text or the tables of the source app.

fl_node <- function(id, label, sub, kind, lane, row) list(id = id, label = label, sub = sub, kind = kind, lane = lane, row = row)
fl_edge <- function(from, to, label = "", style = "data") list(from = from, to = to, label = label, style = style)
fl_step <- function(title, why, nodes, edges) list(title = title, why = why, nodes = as.list(nodes), edges = as.list(edges))
fl_lanes <- function(...) { a <- list(...); lapply(seq(1, length(a), 2), function(i) list(id = a[[i]], label = a[[i + 1]])) }

GLANCE <- list(
thesis = list(
  kpis = list(c("6", "blimp experiments", "from 1-DOF to closed-loop 3D tracking"), c("5", "contributions", "modelling, multi-task, control, information gain, UAV"),
              c("O(N\u00b3)\u2192O(N\u00b2)", "cost of GP inference", "by selecting fewer, better observations"), c("Real time", "model updates", "while the robot flies")),
  lead = "A robot that must control a system it does not know well can learn the dynamics from data. The thesis models the dynamics with Gaussian processes (GPs), shares information between output dimensions with multi-output GPs, and chooses where to collect the next observations by maximising information gain, while a linear quadratic regulator keeps the system under control. The approach is validated on a robotic blimp whose dynamics change as helium leaks.",
  contrib = c("Dynamics modelling with Gaussian processes, without explicit differential equations.", "Multi-task learning: multiple-output GPs exploit the correlation between state dimensions.",
              "Adaptive predictive control that updates the learned model during operation.", "An information-gain strategy that selects the most informative state-action pairs.",
              "Adaptive navigation of an unmanned aerial vehicle (robotic blimp) validated in six real experiments."),
  flow = list(title = "Active Bayesian learning loop of the thesis", lanes = fl_lanes("w", "World", "l", "Bayesian learning", "d", "Decision", "c", "Control"),
    nodes = list(fl_node("robot", "Robotic blimp", "Unknown, time-varying dynamics", "plant", "w", 1), fl_node("obs", "Observations", "(s_t, u_t) \u2192 s_t+1", "sensor", "w", 2),
                 fl_node("gp", "GP / MOGP model", "Predictive mean and variance", "model", "l", 1), fl_node("hyp", "Hyperparameters", "Marginal likelihood", "process", "l", 2),
                 fl_node("ig", "Information gain", "Max entropy reduction", "controller", "d", 1), fl_node("tgt", "Target state-action", "Most informative point", "data", "d", 2),
                 fl_node("lqr", "LQR controller", "Drives the robot to the target", "actuator", "c", 1), fl_node("res", "Learned model", "Accurate with few points", "result", "c", 2)),
    edges = list(fl_edge("robot", "obs", "measure"), fl_edge("obs", "gp", "train"), fl_edge("hyp", "gp", "", "control"), fl_edge("gp", "ig", "uncertainty"),
                 fl_edge("ig", "tgt", ""), fl_edge("tgt", "lqr", "set-point", "control"), fl_edge("lqr", "robot", "u_t", "control"), fl_edge("gp", "res", "", "data"), fl_edge("res", "lqr", "model", "feedback")),
    steps = list(fl_step("Observe", "The blimp is flown and each transition (state, action, next state) is recorded.", c("robot", "obs"), c("robot>obs")),
                 fl_step("Learn", "A GP (or multi-output GP) is trained; its hyperparameters maximise the marginal likelihood.", c("obs", "gp", "hyp"), c("obs>gp", "hyp>gp")),
                 fl_step("Decide where to look", "The point whose observation reduces entropy the most is chosen as the next target.", c("gp", "ig", "tgt"), c("gp>ig", "ig>tgt")),
                 fl_step("Act", "The LQR drives the robot towards that state-action pair while keeping it stable.", c("tgt", "lqr", "robot"), c("tgt>lqr", "lqr>robot")),
                 fl_step("Repeat", "Each new observation updates the model; control uses the improved model.", c("gp", "res", "lqr"), c("gp>res", "res>lqr")))),
  eqs = list(c("Dynamics to learn", "s_{t+1} = f(s_t, u_t) + \\varepsilon"), c("GP predictive mean", "\\bar f_* = \\mathbf{k}_*^\\top (K + \\sigma_n^2 I)^{-1} \\mathbf{y}"),
             c("GP predictive variance", "\\mathbb{V}[f_*] = k(x_*, x_*) - \\mathbf{k}_*^\\top (K + \\sigma_n^2 I)^{-1} \\mathbf{k}_*"),
             c("Entropy of a Gaussian", "H = \\tfrac12 \\log\\left((2\\pi e)^d\\, |\\Sigma|\\right)"), c("LQR cost", "J = \\sum_t \\left(s_t^\\top Q\\, s_t + u_t^\\top R\\, u_t\\right)")),
  charts = list(list(type = "bar", horizontal = TRUE, title = "The six real experiments, in order of difficulty", labels = list("1. Vertical dynamics (constrained)", "2. Heading dynamics (constrained)",
      "3. 3D navigation, lifting buoyancy", "4. 3D navigation, dropping buoyancy", "5. Path tracking around a truck", "6. Closed-loop pattern"), values = list(1, 2, 3, 4, 5, 6), suffix = "",
      colors = list("#9DBFE4", "#6FA3D6", "#3E8CCA", "#5570B5", "#324CA0", "#1F2F6B"), takeaway = "Each experiment adds complexity: from one constrained degree of freedom to unconstrained 3D navigation and closed-loop tracking."))),
icra = list(
  kpis = list(c("3", "experiments", "simulated blimp, cart-pole, real blimp"), c("56", "training points", "simulated blimp, error at the noise level"),
              c("0.05 cm", "height error", "real blimp, about 100 points"), c("5 \u2192 4", "inputs \u2192 outputs", "cart-pole multi-output GP")),
  lead = "Learning the dynamics of a robot with several outputs one at a time ignores how the outputs depend on each other. The paper learns them jointly with a multiple-output Gaussian process (MOGP) and chooses the next training point where the information gain over all outputs is highest; an LQR drives the system to that state-action pair. In simulation and on a real blimp, the MOGP with information gain reaches a given accuracy with fewer points than random or equally spaced sampling.",
  contrib = c("A multi-task learning framework based on MOGPs that captures dependencies between output dimensions.", "A maximum-information-gain strategy that selects training points independently of the number of outputs.",
              "An integrated learning-control loop: information gain picks the target, LQR reaches it.", "Validation on a simulated blimp, a simulated cart-pole and a real 1.8 m robotic blimp."),
  flow = list(title = "Multi-task learning with maximum information gain", lanes = fl_lanes("s", "System", "m", "MOGP", "a", "Active selection", "c", "Control"),
    nodes = list(fl_node("sys", "Robot", "Blimp or cart-pole", "plant", "s", 1), fl_node("data", "Training set", "State-action \u2192 next state", "store", "s", 2),
                 fl_node("mogp", "Multi-output GP", "Joint model of all outputs", "model", "m", 1), fl_node("cov", "MOGP covariance", "Convolved kernels", "process", "m", 2),
                 fl_node("ig", "Information gain", "Entropy over all outputs", "controller", "a", 1), fl_node("pt", "Next point", "Highest gain", "data", "a", 2),
                 fl_node("lqr", "LQR", "Reaches the point", "actuator", "c", 1), fl_node("acc", "Accuracy", "Fewer points needed", "result", "c", 2)),
    edges = list(fl_edge("sys", "data", "sample"), fl_edge("data", "mogp", "train"), fl_edge("cov", "mogp", "", "control"), fl_edge("mogp", "ig", "variance"), fl_edge("ig", "pt"),
                 fl_edge("pt", "lqr", "target", "control"), fl_edge("lqr", "sys", "action", "control"), fl_edge("mogp", "acc", "", "data")),
    steps = list(fl_step("Start small", "The robot starts with a few training points.", c("sys", "data"), c("sys>data")),
                 fl_step("Model jointly", "One MOGP models every output and their correlations.", c("data", "mogp", "cov"), c("data>mogp", "cov>mogp")),
                 fl_step("Pick the most informative point", "The point that reduces the entropy of all outputs the most is selected.", c("mogp", "ig", "pt"), c("mogp>ig", "ig>pt")),
                 fl_step("Go there", "The LQR drives the robot to that state-action pair to observe it.", c("pt", "lqr", "sys"), c("pt>lqr", "lqr>sys")),
                 fl_step("Converge", "The error falls faster than with random sampling.", c("mogp", "acc"), c("mogp>acc")))),
  eqs = list(c("GP prior", "f(x) \\sim \\mathcal{GP}\\left(m(x),\\, k(x, x')\\right)"), c("Squared-exponential kernel", "k(x, x') = \\sigma_f^2 \\exp\\left(-\\tfrac12 (x - x')^\\top \\Lambda^{-1} (x - x')\\right)"),
             c("Predictive variance", "\\mathbb{V}[f_*] = k_{**} - \\mathbf{k}_*^\\top (K + \\sigma_n^2 I)^{-1} \\mathbf{k}_*"), c("Most informative point", "x^\\star = \\arg\\max_{x} \\; H\\left[\\,\\mathbf{f}(x) \\mid \\mathcal{D}\\,\\right]"),
             c("Cost of GP inference", "\\mathcal{O}(N^3) \\text{ training}, \\quad \\mathcal{O}(N^2) \\text{ prediction}")),
  charts = list(list(type = "bar", title = "Training points used in each experiment", labels = list("Simulated blimp", "Simulated cart-pole (up to)", "Real blimp (about)"),
      values = list(56, 56, 100), suffix = " points", colors = list("#3E8CCA", "#5570B5", "#324CA0"),
      takeaway = "With information gain, 56 points were enough for noise-level errors on the simulated blimp; the real blimp reached 0.05 cm with about 100."))),
montevideo = list(
  kpis = list(c("18", "measurement channels", "electrical, mechanical, acoustic, thermal"), c("5", "motors tested to failure", "one per experiment"),
              c("93.5 %", "best accuracy", "SVM, all 18 channels, 300 vectors"), c("54", "features per vector", "RMS, mean, kurtosis \u00d7 18")),
  lead = "Bearing faults are the most frequent cause of failure in brushless DC motors. The paper builds an 18-channel test platform, runs five motors to failure under a non-stationary condition (perpendicular force rising from 360 N to 464 N at 2000 RPM) and trains neural networks and support vector machines on RMS, mean and kurtosis features. Adding sensor channels raises the accuracy far more than adding training data.",
  contrib = c("A multi-sensor framework of 18 synchronised channels for BLDCM condition monitoring.", "A non-stationary test protocol with a progressively increasing bearing force.",
              "A public benchmark dataset with documented degradation parameters.", "A comparison of ANN and SVM classifiers on three channel configurations (T1, T2, T3)."),
  flow = list(title = "From the test platform to a fault decision", lanes = fl_lanes("p", "Platform", "s", "Signals", "f", "Features", "c", "Classification"),
    nodes = list(fl_node("motor", "BLDCM + bearing", "2000 RPM, 360 \u2192 464 N", "plant", "p", 1), fl_node("daq", "NI PXIe acquisition", "18 channels, 50 kS/s", "sensor", "p", 2),
                 fl_node("filt", "Butterworth filters", "Low-pass 10 kHz; band-pass 2-10 kHz", "process", "s", 1), fl_node("win", "8192-point windows", "Sliding", "data", "s", 2),
                 fl_node("feat", "RMS, mean, kurtosis", "54-D vector", "process", "f", 1), fl_node("tier", "T1 / T2 / T3", "11, 14, 18 channels", "store", "f", 2),
                 fl_node("cls", "ANN and SVM", "Binary classifiers", "controller", "c", 1), fl_node("out", "Normal or faulty", "Up to 93.5 %", "result", "c", 2)),
    edges = list(fl_edge("motor", "daq", "sense"), fl_edge("daq", "filt"), fl_edge("filt", "win"), fl_edge("win", "feat"), fl_edge("feat", "tier"), fl_edge("tier", "cls", "train"), fl_edge("cls", "out")),
    steps = list(fl_step("Stress the bearing", "Force rises over 4.5 hours at constant speed until the bearing fails.", c("motor", "daq"), c("motor>daq")),
                 fl_step("Clean the signals", "Driver switching and out-of-band noise are filtered out.", c("filt", "win"), c("filt>win")),
                 fl_step("Summarise each window", "Three statistics per channel make a 54-dimensional vector.", c("win", "feat", "tier"), c("win>feat", "feat>tier")),
                 fl_step("Classify", "ANN and SVM learn normal versus faulty behaviour.", c("tier", "cls", "out"), c("tier>cls", "cls>out")))),
  eqs = list(c("Root mean square", "\\mathrm{RMS} = \\sqrt{\\tfrac1N \\textstyle\\sum_{i=1}^{N} x_i^2}"), c("Kurtosis", "\\mathrm{Kurt} = \\dfrac{\\tfrac1N\\sum (x_i - \\mu)^4}{\\left(\\tfrac1N \\sum (x_i - \\mu)^2\\right)^2}"),
             c("SVM training problem", "\\min_{w, b, \\xi}\\; w^\\top w + C \\textstyle\\sum_i \\xi_i \\quad \\text{s.t. } y_i\\left(w^\\top \\phi(x_i) + b\\right) \\ge 1 - \\xi_i"),
             c("Logistic activation (ANN)", "c_m = \\dfrac{1}{1 + e^{-z}}, \\quad z = \\textstyle\\sum_i w_i a_i")),
  charts = list(
    list(type = "grouped", title = "Classification accuracy with 300 training vectors (%)", labels = list("T1 \u00b7 11 channels", "T2 \u00b7 14 channels", "T3 \u00b7 18 channels"),
         series = list(list(name = "ANN", values = list(62.9, 88.7, 91.5), color = "#5570B5"), list(name = "SVM", values = list(76.2, 91.3, 93.5), color = "#324CA0")),
         takeaway = "More channels raise the accuracy from 76.2 % to 93.5 % (SVM); the SVM is ahead of the ANN in every configuration."),
    list(type = "grouped", title = "Classification accuracy with 100 training vectors (%)", labels = list("T1 \u00b7 11 channels", "T2 \u00b7 14 channels", "T3 \u00b7 18 channels"),
         series = list(list(name = "ANN", values = list(56.1, 58.3, 82.1), color = "#9DBFE4"), list(name = "SVM", values = list(64.1, 72.3, 83.8), color = "#3E8CCA")),
         takeaway = "With fewer vectors the gap is larger; the number of channels matters more than the size of the training set."))),
besancon = list(
  kpis = list(c("180", "features per window", "10 features \u00d7 18 channels"), c("96.74 %", "best accuracy, selected features", "gear with 2 teeth missing"),
              c("99.35 %", "best accuracy with PCA", "30 features, \u03b6 = 0.97"), c("10 kHz", "sampling per channel", "8192-point windows")),
  lead = "With 18 channels and ten features each, choosing what to give the classifier is the real problem. The paper selects features adaptively with the minimum-redundancy maximum-relevance (mRMR) principle, reduces them with PCA guided by an information score, and classifies healthy versus faulty bearings and gears with an SVM. The best features and channels change with the fault and the operating condition.",
  contrib = c("A test platform extended to gears, with bearings and gearheads under controlled time-varying conditions.", "An adaptive feature selection algorithm: mRMR + information-score-guided PCA + SVM.",
              "A benchmark with documented faults: 0.3 mm outer-raceway hole; gearheads with one and two teeth removed.", "Evidence that the optimal features and channels depend on the fault scenario."),
  flow = list(title = "Adaptive feature selection pipeline", lanes = fl_lanes("r", "Raw data", "x", "Extraction", "s", "Selection", "k", "Classification"),
    nodes = list(fl_node("raw", "18 channels", "10 kHz each", "sensor", "r", 1), fl_node("norm", "Filter + normalise", "Channel-specific Butterworth", "process", "r", 2),
                 fl_node("stat", "Statistical features", "Mean, var, skew, kurt, m6, RMS, power", "process", "x", 1), fl_node("wav", "Wavelet features", "db02: mean, var, RMS", "process", "x", 2),
                 fl_node("mrmr", "mRMR", "Max relevance, min redundancy", "controller", "s", 1), fl_node("pca", "PCA", "Components set by \u03b6", "model", "s", 2),
                 fl_node("svm", "SVM (Gaussian kernel)", "Healthy vs faulty", "controller", "k", 1), fl_node("acc", "Accuracy", "83 to 99 %", "result", "k", 2)),
    edges = list(fl_edge("raw", "norm"), fl_edge("norm", "stat"), fl_edge("norm", "wav"), fl_edge("stat", "mrmr"), fl_edge("wav", "mrmr"), fl_edge("mrmr", "pca", "F*"), fl_edge("pca", "svm", "P"), fl_edge("svm", "acc")),
    steps = list(fl_step("Measure", "Bearings and gears run under varying load, force or speed.", c("raw", "norm"), c("raw>norm")),
                 fl_step("Extract", "Ten statistical and wavelet features per channel: 180 in total.", c("norm", "stat", "wav"), c("norm>stat", "norm>wav")),
                 fl_step("Select", "mRMR keeps relevant, non-redundant features; PCA compresses them.", c("stat", "wav", "mrmr", "pca"), c("stat>mrmr", "wav>mrmr", "mrmr>pca")),
                 fl_step("Classify", "An SVM separates healthy from faulty.", c("pca", "svm", "acc"), c("pca>svm", "svm>acc")))),
  eqs = list(c("Maximum relevance", "R_F = \\max_{F \\subseteq S} \\tfrac{1}{|F|} \\textstyle\\sum_{j \\in F} I(c, f_j)"), c("Minimum redundancy", "U_F = \\min_{F \\subseteq S} \\tfrac{1}{|F|^2} \\textstyle\\sum_{j,k \\in F} I(f_j, f_k)"),
             c("Information score", "\\Gamma = \\tfrac{1}{|F|}\\textstyle\\sum I(c, f_j) - \\tfrac{1}{|F|^2}\\sum I(f_j, f_k)"), c("PCA score", "\\zeta(F^*) = 1 - \\mu(F^*)^2"),
             c("Sixth central moment", "m_6 = \\tfrac1N \\textstyle\\sum_{i=1}^{N} (x_i - \\mu)^6")),
  charts = list(
    list(type = "grouped", title = "Accuracy by test: selected features vs selected channels (%)", labels = list("B-eLoad", "B-Speed", "B-Force", "G-1 tooth", "G-2 teeth"),
         series = list(list(name = "All channels, selected features", values = list(91.73, 83.02, 93.39, 86.87, 96.74), color = "#324CA0"),
                       list(name = "Fixed features, selected channels", values = list(96.34, 90.94, 92.29, 85.12, 96.42), color = "#3E8CCA")),
         takeaway = "Neither configuration wins everywhere: the best choice depends on the fault and the time-varying condition."),
    list(type = "line", title = "Mean accuracy with PCA as more features are kept (%)", x = list(10, 20, 30), xlab = "Selected features", ylab = "Mean accuracy (%)",
         series = list(list(name = "B-eLoad", values = list(73.37, 97.40, 99.35), color = "#324CA0", markers = TRUE), list(name = "B-Speed", values = list(95.45, 96.75, 97.40), color = "#3E8CCA", markers = TRUE),
                       list(name = "B-Force", values = list(91.16, 94.21, 99.35), color = "#5570B5", markers = TRUE), list(name = "G-1 tooth", values = list(77.27, 96.75, 99.35), color = "#9DBFE4", markers = TRUE),
                       list(name = "G-2 teeth", values = list(52.59, 91.16, 90.25), color = "#EE243C", markers = TRUE)),
         takeaway = "Accuracy grows with the number of features kept (\u03b6 = 0.94, 0.96, 0.97), at the cost of larger training data.")))
)
GLANCE_CHARTS <- list()

glance_ui <- function(key) {
  g <- GLANCE[[key]]; p <- PAPERS[[key]]; pd <- PAPER_DATA[[key]]; pfx <- paste0("gl_", key)
  GLANCE_CHARTS[[pfx]] <<- g$charts
  goto <- function(s) if (key == "thesis") sprintf("Shiny.setInputValue('nav_go','th_%s',{priority:'event'}); return false;", s$name)
                      else sprintf("tecPill('ptabs_%s','%s_%s'); return false;", p$prefix, p$prefix, s$name)
  tagList(
    if (key == "thesis") paper_banner(p),
    hero(kicker = p$kicker, num = "/ AT A GLANCE", title = p$title, subtitle = p$where,
         badges = c(paste(length(pd$sections), "sections"), "Animated pipeline", paste(length(g$eqs), "key equations"), paste(length(g$charts), if (length(g$charts) == 1) "chart from reported values" else "charts from reported values"))),
    tags$div(class = "kpi-row", lapply(g$kpis, function(k) stat_tile(k[1], k[2], k[3]))),
    fluidRow(
      column(7, pbox("The work in one paragraph", icon_name = "compass", status = "primary",
        tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " The central idea"), tags$p(g$lead)))),
      column(5, pbox("Contributions", icon_name = "bullseye", status = "success", tags$ol(class = "take-list", lapply(g$contrib, tags$li))))),
    pbox("Animated pipeline", icon_name = "project-diagram", status = "dark", sub = "press Play",
      tags$div(class = "tip-box", icon("info-circle"), " Each step lights up the blocks involved; dots travel along the active links. Hover over a block when the player is stopped."),
      aflow_ui(g$flow, paste0("flow-", pfx))),
    pbox("Key equations", icon_name = "square-root-alt", status = "info", sub = length(g$eqs),
      tags$div(class = "cx-fgrid", lapply(g$eqs, function(e) tags$div(class = "cx-f", tags$div(class = "cx-fn", e[1]), tags$div(class = "tex tex-d", paste0("$$", e[2], "$$")))))),
    tags$div(class = "vis-grid", lapply(seq_along(g$charts), function(k) chart_box(pfx, k, g$charts[[k]]))),
    pbox("Sections of this work", icon_name = "layer-group", status = "teal", sub = paste(length(pd$sections), "sections"),
      tags$div(class = "chapter-grid", lapply(seq_along(pd$sections), function(i) { s <- pd$sections[[i]]
        tags$a(href = "#", class = "go-link", onclick = goto(s), tags$div(class = "chapter-card",
          tags$div(class = "ch-num", if (!is.null(s$icon)) s$icon, sprintf(" %02d", i)), tags$div(class = "ch-title", s$label))) }))))
}

register_glance_charts <- function(output) for (pfx in names(GLANCE_CHARTS)) for (k in seq_along(GLANCE_CHARTS[[pfx]])) local({
  ch <- GLANCE_CHARTS[[pfx]][[k]]; id <- paste0("ich_", pfx, "_", k)
  if (ch$type %in% PLOTLY_TYPES) output[[id]] <- plotly::renderPlotly(build_chart(ch)) })
