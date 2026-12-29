# R/hub_quality.R  (1.4.58)
# Quality index shown in the drop-downs: "-QN" after a diagram type's name.
# N = 1..5, how closely the app's drawing resembles the real, published diagram
# (1 = poor resemblance, 5 = near-perfect). DISPLAY ONLY: values, prompts, file names,
# folders, BigQuery rows, Recommender matching and saved selections never see it.
# Each rating has a reason (shown in the audit table; ratings come from rendering a
# sample of every type and comparing it with the standard form of that diagram).

HUB_QUALITY <- list(
  # ---- Strategic Analysis (42) ----
  rules_table = c(4, "A rule / rationale / example table: matches the usual rules-table form."),
  swot = c(5, "2x2 grid in the standard order: Strengths, Weaknesses, Opportunities, Threats."),
  pestel = c(4, "Six labelled factor boxes; standard content, plain box layout."),
  five_forces = c(4, "Rivalry plus four forces around the industry; the centre holds the industry name instead of rivalry."),
  vrio = c(4, "Standard VRIO table with Yes/No per test and the competitive implication."),
  value_chain = c(5, "Support activities over primary chevrons with the margin arrow, as in Porter."),
  bcg_matrix = c(5, "Real bubble chart: log relative-share axis (high share on the left), growth threshold, bubble area = revenue; quadrants worked out by the app."),
  ge_mckinsey_matrix = c(4, "3 x 3 attractiveness x strength grid with zones, bubbles sized by market size and a market-share slice."),
  ansoff_matrix = c(4, "Correct 2x2 with markets and products axes."),
  porters_generic_strategies = c(4, "Correct 2x2: scope by source of advantage."),
  tows_matrix = c(5, "Weihrich's layout: S, W, O, T lists around the SO, WO, ST, WT strategy cells, each strategy showing its factor codes."),
  blue_ocean_errc = c(4, "Eliminate, Reduce, Raise, Create in four columns; the book draws a 2x2 grid."),
  value_curve = c(4, "Strategy canvas: offering level per competitive factor as lines."),
  business_model_canvas = c(4, "Nine blocks in the canvas order; block heights differ slightly from the official canvas."),
  lean_canvas = c(5, "Maurya's layout: product and market sides, the nine blocks numbered in fill-in order, existing alternatives, concept and early adopters."),
  frame_diagnose_choose_act = c(4, "Four stages with their key questions and outputs, and the learning loop back to Frame."),
  pdca_cycle = c(4, "Four stages on a circular cycle; the classic picture is a quartered wheel."),
  weighted_decision_matrix = c(5, "Criteria, weights, scores, weighted totals and rank, as standard."),
  decision_tree = c(5, "Square decision nodes, round chance nodes, probabilities, payoffs and expected values."),
  decision_questions_wheel = c(4, "A clear wheel of the 20 questions in four quadrants with answer status; checked by rendering."),
  mckinsey_7s = c(4, "Shared Values in the centre linked to the six other S's; the original links every S to every other."),
  raci_matrix = c(5, "Tasks by roles with R/A/C/I letters, as standard."),
  disruptive_innovation = c(4, "Performance lines over time with the crossover, as in Christensen."),
  product_lifecycle = c(4, "Phased line chart; shows introduction, growth, maturity and decline when the reply gives those phases."),
  technology_adoption_lifecycle = c(5, "Rogers' bell curve (2.5 / 13.5 / 34 / 34 / 16 %), Moore's chasm and a 'we are here' marker."),
  trend_to_commoditization = c(4, "The value curve over time with stage bands, total and yearly change worked out by the app."),
  active_waiting = c(4, "Opportunity and threat lines with the decision crossover, as in Sull."),
  economic_profit_mobility = c(4, "McKinsey power curve of economic profit by quintile with the odds of moving up or down and 'you are here'."),
  kano_model = c(4, "Kano's curves on centred axes (must-be, performance, attractive, indifferent), each feature placed on its own curve, planned moves as arrows."),
  purpose_of_strategy = c(4, "Purpose-vision-objectives-initiatives pyramid."),
  strategic_planning_wheel = c(4, "Planning stages on a cycle with the plan in the centre."),
  strategy_diamond = c(4, "Hambrick & Fredrickson's diamond: Arenas, Vehicles, Differentiators and Staging round the Economic logic."),
  experience_curve = c(5, "Log-log unit cost against cumulative volume with progress ratios."),
  spider_chart = c(5, "Standard radar chart with several series."),
  bsc_strategy_map = c(5, "Four perspective bands with cause-and-effect arrows, as Kaplan and Norton draw it."),
  issue_tree = c(4, "Left-to-right logic tree with branches and questions."),
  pyramid_principle = c(4, "Minto's box hierarchy: situation / complication / question, the governing thought, key lines with status, evidence."),
  venn_diagram = c(5, "Overlapping circles with labelled intersections."),
  customer_funnel = c(5, "Funnel stages with conversion and drop-off."),
  marketing_mix = c(4, "Ps as cards plus a radar of today versus target; the usual picture is boxes or a wheel."),
  feedback_loop = c(4, "Causal loop with polarity and the loop type marked; nodes carry icons where a textbook uses plain words."),
  supply_chain_map = c(4, "Stages in flow order with lead times and risks."),
  # ---- Six Sigma (33) ----
  dmaic_process = c(4, "Five phase chevrons with their content."),
  dmadv_process = c(4, "Five phase chevrons with their content."),
  six_sigma_roles_hierarchy = c(5, "Belt pyramid from Champions to Yellow Belts."),
  sipoc = c(4, "Five SIPOC columns in order; the classic form is a five-column table."),
  ctq_tree = c(4, "Need to drivers to measurable CTQs, as a tree."),
  stakeholder_analysis = c(5, "Power/interest grid with the four strategies."),
  voice_of_customer = c(4, "VOC translation tree: verbatim, key need and measurable CTQ with target and limits, plus the translation table."),
  cost_of_quality = c(4, "PAF model: prevention, appraisal, internal and external failure; good vs poor quality and share of revenue worked out by the app."),
  process_map = c(4, "Flowchart with start/end, steps and decision diamonds."),
  gage_rr = c(5, "AIAG average-and-range study from the raw readings: components of variation, R and X-bar charts, by part, by operator, interaction, %GRR, ndc."),
  house_of_quality = c(5, "The full House: roof correlations, importance, direction of improvement, 9/3/1 symbols, competitive assessment, targets, difficulty and priority."),
  check_sheet = c(4, "Tally marks per period with totals, shares and the most frequent defect."),
  histogram = c(5, "Standard histogram with fitted normal curve."),
  scatter_plot = c(5, "Scatter with fitted line and correlation."),
  fishbone = c(4, "Head and slanted category bones with causes."),
  five_whys = c(5, "Chained whys to the root cause."),
  pareto = c(5, "Sorted bars with the cumulative percentage line and 80% mark."),
  fmea_table = c(5, "Full PFMEA worksheet: step, mode, effect, S, cause, O, prevention / detection controls, D, RPN, action priority, actions and results; RPN chart."),
  current_reality_tree = c(4, "Layered causes to undesirable effects with arrows; the AND ellipses of the Goldratt form are missing."),
  spaghetti_diagram = c(4, "The walking path traced over a floor plan, repeated routes coloured, distance worked out by the app."),
  pugh_matrix = c(5, "Datum column with +/S/- per concept and net scores."),
  doe_table = c(4, "Factorial run table with factor levels and response."),
  five_s = c(4, "The 5S wheel with the Japanese names and audit scores, plus actions per S."),
  seven_wastes = c(4, "TIM WOOD(S) wheel with the impact of each waste and counter-measures."),
  five_lean_principles = c(4, "Womack & Jones cycle: Value, Value stream, Flow, Pull, Perfection and round again."),
  poka_yoke_devices = c(4, "Shingo's classification: contact / fixed-value / motion-step x control / warning, with mistake > device > result."),
  smed_analysis = c(5, "Changeover timelines before and after: internal vs external, converted, streamlined and eliminated steps, reduction worked out by the app."),
  chaku_chaku_flow = c(4, "U-shaped cell with the operator's loop, machine vs manual times and the takt check."),
  control_chart = c(5, "Centre line, control limits and out-of-control points."),
  balanced_scorecard = c(5, "Kaplan & Norton: vision and strategy in the centre, four perspectives each with objectives, measures, targets and initiatives."),
  andon_board = c(4, "Status tiles coloured by state."),
  normal_distribution = c(5, "Bell curve with sigma bands and percentages."),
  process_capability = c(5, "Distribution with LSL/USL and Cp/Cpk."),
  # ---- Infographic block types (19) ----
  ig_stat_row = c(5, "Big numbers with labels."), ig_donut = c(5, "Standard donut chart."), ig_bar_chart = c(5, "Standard bar chart."),
  ig_ranking = c(5, "Sorted ranking bars."), ig_pictogram = c(4, "People icons for a share."),
  ig_region_map = c(4, "A real choropleth of the world regions shaded by value, with labels and a legend."), ig_quote_cards = c(5, "Quote cards."),
  ig_icon_row = c(4, "Icons with captions."), ig_steps = c(5, "Numbered steps on a line."),
  ig_branch_tree = c(4, "Decision root with the two branches (for / against) and their points; checked by rendering."), ig_callout = c(5, "Highlighted message box."),
  ig_flow = c(4, "Boxes and arrows in a pipeline."), ig_layers = c(4, "Stacked architecture layers."),
  ig_radial_zones = c(4, "Layered protection zones with sensors, their fields of view and threats; checked by rendering."), ig_requirements = c(4, "Requirement to how-met table."),
  ig_compare_matrix = c(5, "Comparison with Harvey (rating) balls."), ig_readiness = c(4, "Scale with threshold marker."),
  ig_gauge_row = c(4, "Gauges with targets."),
  ig_timeline = c(4, "Dated events always in date order, state markers and progress line."),
  # ---- Funding & Projects diagram kinds (Claude draws the picture freely each time) ----
  fund_flowchart = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_timeline = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_org_chart = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_mindmap = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_architecture = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_data_viz = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_network = c(3, "Claude draws it freely each time, so quality varies by reply."),
  fund_bar = c(3, "Claude draws it freely each time, so quality varies by reply."),
  # ---- Strategy Canvases ----
  canvas_bm = c(4, "Nine-block Business Model Canvas."),
  canvas_de = c(3, "Disciplined Entrepreneurship content as a canvas; not compared box by box with the book's layout."),
  canvas_roadmap = c(3, "24 steps as a roadmap; not compared box by box with the book's layout."),
  # ---- Mind Maps & Knowledge Graphs ----
  maps_generate_mindmap = c(5, "Radial/branching tree from a central topic."), maps_edit_mindmap = c(5, "Radial/branching tree from a central topic."),
  maps_message_hierarchy = c(4, "Key message over supporting points; plain tree."),
  maps_generate_kg = c(4, "Labelled nodes and relations as a network."), maps_edit_kg = c(4, "Labelled nodes and relations as a network."),
  maps_visualize_mindmap = c(5, "Tree view: central idea, branches and sub-branches."),
  maps_visualize_kg_d3 = c(4, "Force-directed network of labelled nodes and links."),
  maps_visualize_kg_cytoscape = c(4, "Network of labelled nodes and links (Cytoscape layout)."),
  view_kg = c(4, "Labelled nodes and relations as a network."), view_mindmap = c(4, "A mind map shown as a network keeps its shape: central idea in the middle, each level on its own ring, no crossing lines.")
)
# Technical Designs: by family (every design in a family uses the same renderer)
HUB_QUALITY_TD <- list(
  ml_genai = c(5, "Reference-architecture lanes with typed components, ordered to cut crossings, long flows routed round the boxes, numbered flow; checked on all 4 designs."),
  data_processing = c(5, "Reference-architecture lanes (e.g. Bronze > Silver > Gold in order), long flows routed round the boxes, numbered flow; checked on all 4 designs."),
  software_patterns = c(5, "UML class diagrams in GoF order: client, then interfaces / abstract classes, then concrete classes, with implements / inherits arrows pointing up."),
  algorithms = c(4, "The design network plus a worked example drawn as the data itself (array cells and pointers, window, tree, graph, grid, list, intervals) step by step."),
  social_dynamics = c(4, "A procedure flowchart with decision gate and feedback loop, ordered to cut crossings; no single published standard exists.")
)

hub_q_get <- function(key) {
  k <- as.character(key %||% "")[1]
  if (!nzchar(k)) return(NULL)
  q <- HUB_QUALITY[[k]]; if (!is.null(q)) return(q)
  td <- get0("TD_CATALOG", envir = if (exists("BNS_ENV")) BNS_ENV else globalenv(), inherits = TRUE)
  if (is.list(td)) for (f in names(td)) if (k %in% names(td[[f]])) return(HUB_QUALITY_TD[[f]])
  NULL
}
hub_q_num <- function(key) { q <- hub_q_get(key); if (is.null(q)) NA_integer_ else as.integer(q[1]) }
# "House of Quality (QFD)" -> "House of Quality (QFD) -Q1"; unknown keys come back unchanged.
hub_q_label <- function(key, label) {
  label <- as.character(label)
  n <- unname(vapply(as.character(key), hub_q_num, integer(1)))
  ifelse(is.na(n), label, paste0(label, " -Q", n))
}
# For a choices vector c(label = value): only the names change, never the values.
hub_q_choices <- function(choices, prefix = "") {
  if (!length(choices) || is.null(names(choices))) return(choices)
  names(choices) <- hub_q_label(paste0(prefix, unname(choices)), names(choices)); choices
}
# Saved-instance labels show the type name (from BigQuery) - look it up by label or id.
hub_q_by_name <- function(name) {
  B <- if (exists("BNS_ENV")) BNS_ENV else globalenv()
  L <- c(get0("DIAGRAM_TYPE_LABELS", B) %||% c(), get0("SIXSIGMA_TYPE_LABELS", B) %||% c())
  vapply(as.character(name), function(nm) { id <- if (nm %in% names(L)) nm else names(L)[match(nm, L)]
    if (is.na(id)) nm else hub_q_label(id, nm) }, character(1), USE.NAMES = FALSE)
}
hub_q_strip <- function(x) sub(" -Q[1-5]$", "", as.character(x))
