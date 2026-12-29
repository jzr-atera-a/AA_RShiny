# R/utils_corex.R
# ===============================================================================
# Shared content + helper layer for the CoreX Pilot Intelligence App.
# Single source of truth for: the plotly theme, small UI helpers, the public
# site context, the pilot timeline, the four CoreX question tables
# (acceptance criteria, attribution rules, net-effect metrics, after-pilot
# support / licences / ownership), the "do not commit" flags, the draft reply
# to Mila, and the Harvard reference list shown at the foot of every subtab.
#
# Operating data elsewhere in the app is SIMULATED (R/utils_sim.R) until the
# PI export arrives. Every public figure below carries a reference.
# ===============================================================================

`%||%` <- function(x, y) if (is.null(x)) y else x

# -- Palette (navy / bright-blue / purple from the reference app + an energy amber)
COL <- list(navy = "#0a1128", blue = "#2a5298", bright = "#4a90e2", light = "#7ec8e3",
            purple = "#667eea", purple_dk = "#764ba2", amber = "#f39c12", red = "#e74c3c",
            green = "#27ae60", grey = "#95a5a6", text = "#e0e7ff")

STANCE_COL <- c("Commit" = "#27ae60", "Commit with conditions" = "#f39c12", "Do not commit" = "#e74c3c")
CONTROL_COL <- c("Within our control" = "#27ae60", "Shared" = "#f39c12", "CoreX-dependent" = "#e74c3c")

# -- Shared plotly styling (dark glass cards, light text) ----------------------
apply_plotly_theme <- function(p, title = NULL, x_title = NULL, y_title = NULL,
                               legend = TRUE, hovermode = "closest",
                               x_range = NULL, y_range = NULL, barmode = NULL) {
  ax <- function(t) list(title = t, gridcolor = "rgba(255,255,255,0.12)", zerolinecolor = "rgba(255,255,255,0.25)",
                         showline = TRUE, linecolor = "rgba(255,255,255,0.25)", tickfont = list(color = "#e0e7ff"),
                         titlefont = list(color = "#c7d2fe"))
  xaxis <- ax(x_title); yaxis <- ax(y_title)
  if (!is.null(x_range)) xaxis$range <- x_range
  if (!is.null(y_range)) yaxis$range <- y_range
  p %>% plotly::layout(
    title = if (!is.null(title)) list(text = title, font = list(size = 14, color = "#ffffff")) else NULL,
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
    font = list(family = "Helvetica Neue, Arial, sans-serif", size = 12, color = "#e0e7ff"),
    hovermode = hovermode,
    hoverlabel = list(bgcolor = "#0a1128", font = list(color = "#ffffff", size = 12), bordercolor = "#4a90e2"),
    xaxis = xaxis, yaxis = yaxis, barmode = barmode,
    legend = if (legend) list(orientation = "h", y = -0.22, font = list(size = 11, color = "#e0e7ff")) else list(),
    showlegend = legend,
    margin = list(t = if (!is.null(title)) 40 else 10, b = 40, l = 60, r = 20)
  ) %>% plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = c("select2d", "lasso2d", "autoScale2d"))
}

# -- Small UI helpers ------------------------------------------------------------
concept_note <- function(...) div(class = "concept-note", icon("info-circle"), " ", ...)

stat_block <- function(value, label, width = 3) {
  column(width, div(style = "text-align:center;",
    div(class = "stat-number", value), div(class = "stat-label", label)))
}

flag_badge <- function(stance) {
  col <- STANCE_COL[[stance]] %||% COL$grey
  tags$span(class = "risk-badge", style = paste0("background:", col, ";"), stance)
}

no_commit_box <- function(...) {
  div(class = "flag-box", tags$span(class = "flag-title", icon("flag"), " Do not commit"), tags$ul(...))
}

page_header <- function(icon_name, title, subtitle) {
  fluidRow(column(12, div(class = "book-header",
    tags$h2(icon(icon_name), " ", title), tags$p(class = "author", subtitle))))
}

fmt_usd_m <- function(x, d = 2) paste0(ifelse(x < 0, "-", ""), "US$", formatC(abs(x) / 1e6, format = "f", digits = d), "m")
fmt_int <- function(x) formatC(round(x), format = "d", big.mark = ",")
fmt_pct <- function(x, d = 1) paste0(formatC(100 * x, format = "f", digits = d), "%")

dt_dark <- function(df, page = 10, ...) {
  DT::datatable(df, rownames = FALSE, escape = FALSE,
                options = list(pageLength = page, dom = if (nrow(df) > page) "ftip" else "t",
                               autoWidth = FALSE, ordering = TRUE), class = "compact stripe", ...)
}

# -- Public site context ---------------------------------------------------------
CONTEXT <- list(
  gas_contracted = 16000,   # million BTU/day contracted (v17 brief; Forbes Colombia, 2026)
  gas_1dec = 4500,          # delivered 1 Dec 2026 (v17 brief)
  gas_3dec = 1641,          # delivered 3 Dec 2026 (v17 brief)
  fuel_need = 9500,         # million BTU/day needed per operating line
  gas_price = 25,           # US$/million BTU imported gas (Forbes Colombia, 2026)
  fuel_cost_line = 9500 * 25 * 365,
  saving_1pct = 9500 * 25 * 365 * 0.01,
  ni_t_day = 38,            # simulated line output, t Ni/day
  energy_eff = 0.533, exergy_eff = 0.157   # Rong et al. (2017)
)

# Energy per dry tonne (Kashani-Nejad et al., n.d.) and an illustrative useful/loss
# split calibrated so the overall energy efficiency matches 53.3% (Rong et al., 2017)
SANKEY_UNITS <- data.frame(
  unit = c("Dryer", "Kiln (calcining + pre-reduction)", "Electric furnace"),
  source = c("Gas / LPG", "Gas / LPG", "Electricity"),
  mj = c(520, 4000, 1656),
  useful_share = c(0.55, 0.441, 0.75),
  loss_label = c("Dryer stack + moisture vapour", "Kiln off-gas, dust + shell", "Slag, off-gas + cooling"),
  stringsAsFactors = FALSE)

# -- Pilot timeline (Technical Proposal v17) ---------------------------------------
TIMELINE <- data.frame(
  lane = c(rep("Pilot", 8), rep("Joseph (Atera)", 6), rep("Michael (Digital2win)", 4)),
  task = c("Prepare: order, hosting, tag list, retrofit info", "Phase 1 set up: Atelier, simulated plant, i3X",
           "Phase 1 workflow: twin, scenarios, Spanish sessions", "Phase 1 accept: IT + Operations sign-off",
           "Phase 2 calibrate: real data, baseline, twin", "Phase 2 advise: recommendations, measured savings",
           "Reserve (data access, site availability)", "Fuel-switching study (option)",
           "Unit map, ranges, data-quality log (1.5 d)", "Quick savings, baselines, measures, dry runs (4 d)",
           "Baseline plan, data pack, M&V plan (2.5 d)", "Verify data, post-retrofit baseline, calibration (4-5 d)",
           "Rank, measure savings, weekly reports (6-10 d)", "Final savings report (2-3 d)",
           "Install Atelier, simulated plant via i3X", "NVIDIA twin to post-retrofit design; gas-curtailment scenarios",
           "Acceptance tests; PI connection plan", "Real data via i3X; decision log; daily views"),
  start = as.Date(c("2026-12-15", "2027-01-18", "2027-02-08", "2027-03-08", "2027-04-05", "2027-04-19", "2027-05-31", "2027-07-01",
                    "2027-01-18", "2027-02-08", "2027-03-08", "2027-04-05", "2027-04-19", "2027-05-24",
                    "2027-01-18", "2027-02-08", "2027-03-08", "2027-04-05")),
  end = as.Date(c("2027-01-15", "2027-02-05", "2027-03-05", "2027-04-02", "2027-04-16", "2027-05-28", "2027-06-11", "2027-08-31",
                  "2027-02-05", "2027-03-05", "2027-04-02", "2027-04-16", "2027-05-28", "2027-05-28",
                  "2027-02-05", "2027-03-05", "2027-04-02", "2027-05-28")),
  kind = c("prep", "phase1", "phase1", "phase1", "phase2", "phase2", "reserve", "option",
           rep("atera", 6), rep("other", 4)),
  stringsAsFactors = FALSE)

PARTNERS <- data.frame(
  who = c("CoreX Holding / Cerro Matoso", "Vidina Solutions (Mila)", "Atera Analytics (Joseph Zubizarreta)",
          "Digital2win (Michael Setton)", "Gordon Lang"),
  role = c("Client and site owner: data and access, named approvers, operators, APC advisor, retrofit and change register, acceptance",
           "Client lead and single point of contact for CoreX: proposal, contract, steering, governance",
           "Analytics and M&V lead: pilot measures, baselines, quick savings, M&V plan and attribution, calibration tolerance, net value, measured savings, final savings report",
           "Platform: Atelier, hosting, i3X data path and PI connection, simulated plant, NVIDIA twin, gas-curtailment scenarios, decision log",
           "Optimisation that ranks combinations of changes; independent check of every baseline and of the measured savings"),
  icon = c("industry", "handshake", "chart-line", "cubes", "check-double"),
  stringsAsFactors = FALSE)

# -- Distribution of work (L = leads, C = contributes, K = checks) --------------------
WORK_SPLIT <- data.frame(
  area = c("Client contact, proposal, contract, steering", "Atelier install, hosting, sign-in, security, Nozomi",
           "Simulated plant, i3X data path, PI connection", "NVIDIA twin build and gas-curtailment scenarios",
           "Pilot measures and acceptance statistics", "Data verification and quality log", "Quick savings on unchanged units",
           "Baselines (unchanged and post-retrofit units)", "M&V plan and attribution rules", "Twin calibration against recorded shifts",
           "Ranking changes by net effect", "Net-value ledger and quality guardrails", "Fuel cost per tonne (daily view)",
           "Measured savings, advice-on/off analysis", "Weekly results report", "Spanish working sessions", "Final report",
           "Fuel-transition data pack"),
  joseph = c("", "", "C (unit map, ranges)", "C (data inputs)", "L", "L (analytics)", "L", "L", "L", "L (tolerance, test)",
             "L", "L", "L (calculation)", "L", "L", "L", "L (savings)", "L (demand data)"),
  michael = c("", "L", "L", "L", "C", "L (platform)", "C", "C", "C", "L (model)", "C", "", "L (display)", "C (decision log)",
              "C", "C", "L (platform)", "C"),
  gordon = c("", "", "", "", "K", "", "K", "K", "K", "K", "L (optimisation)", "C", "", "K", "", "", "K", ""),
  mila = c("L", "", "", "", "", "", "", "", "C", "", "", "", "", "", "C", "", "C", ""),
  stringsAsFactors = FALSE)

JOSEPH_PLAN <- data.frame(
  phase = c("Before kick-off", "Phase 1", "Phase 1", "Phase 1", "Phase 2", "Phase 2", "Phase 2", "Phase 2", "After pilot", "Option"),
  when = c("To 15 Jan 2027", "18 Jan\u20135 Feb (wk 1\u20133)", "8 Feb\u20135 Mar (wk 4\u20137)", "8 Mar\u20132 Apr (wk 8\u201310)",
           "5\u201316 Apr (wk 1\u20132)", "Wk 2\u20133", "19 Apr\u201328 May (wk 3\u20138)", "28 May (11 Jun latest)", "From Jun 2027", "From Jul 2027"),
  tasks = c("Review tag list, ranges, retrofit information; draft the M&V framework (rules) for signature",
            "Unit map (changed vs unchanged); review ranges and tag sample with Michael; data-quality checks and gap log",
            "Quick savings and baselines for unchanged units (PI option); measure definitions for the 5 Mar review; dry run of the savings method on simulated shifts; Spanish working sessions",
            "Post-retrofit baseline plan with Option D fallback; calibration tolerance and shifts to replay; hourly fuel-demand data pack; final M&V plan for the gate",
            "Verify real data with site engineers; agree post-retrofit baselines; calibrate the twin with Michael",
            "Fuel-cost-per-tonne calculation on real data for the daily view",
            "Rank changes by net effect with Gordon; measure savings daily; advice-on/off analysis; weekly results",
            "Annualise and value savings at site prices; complete the data pack; sign off the baseline for a fuel-switching study",
            "Model and M&V upkeep: drift checks, recalibration, savings reporting",
            "Measured demand data and comparison numbers for hydrogen and biomethane"),
  deliverables = c("M&V framework draft", "Unit map; gap log", "Quick-savings shortlist; baselines; measure definitions",
                   "Baseline plan; M&V plan; data pack", "Agreed baselines; calibrated twin", "Daily fuel-cost view",
                   "Weekly results; savings in use", "Final savings report", "Monthly model check", "Data pack; comparison"),
  days_lo = c(NA, 1.5, 4, 2.5, 4, 1, 5, 2, 3, NA), days_hi = c(NA, 1.5, 4, 2.5, 5, 1, 9, 3, 6, NA),
  stringsAsFactors = FALSE)

HANDOFFS <- data.frame(
  when = c("Phase 1, wk 1\u20133", "Phase 1, wk 4\u20137", "End of Phase 1", "Phase 2, wk 1\u20132", "Phase 2, wk 2", "Phase 2, wk 3\u20138", "Phase 2, daily"),
  from = c("Joseph", "Michael", "Joseph", "Michael", "Joseph", "Joseph + Gordon", "Michael"),
  to = c("Michael", "Joseph + Gordon", "Michael", "Joseph", "Michael", "Michael", "Joseph"),
  what = c("Unit map and realistic operating ranges for the simulated plant", "Scenario runs on simulated shifts to test the ranking",
           "Calibration tolerance and the real shifts to replay", "Real data through i3X and twin replays for calibration",
           "Fuel-cost-per-tonne calculation on real data", "Ranked, simulation-tested changes to send to operators",
           "Decision log (which changes were in place and when) for savings measurement"),
  stringsAsFactors = FALSE)

# ===============================================================================
# Q1 - ACCEPTANCE CRITERIA
# ===============================================================================
ACCEPT <- data.frame(
  phase = c(rep("Phase 1", 6), rep("Phase 2", 7)),
  area = c("Data availability", "Data quality", "Model accuracy", "Diagnostics", "M&V plan", "Delivery",
           "System reliability", "Advice cadence", "Model accuracy (live)", "Guardrails", "Adoption",
           "Savings", "Reporting"),
  criterion = c(
    "Priority PI tags delivered for the baseline window",
    "Data-quality report (gaps, stuck tags, unit mapping) issued",
    "Baseline model of fuel and power per tonne on held-out days",
    "Opportunity register with ranked, quantified savings ranges",
    "M&V plan incl. baseline, attribution rules and initiative register signed by CoreX",
    "Phase 1 report and working sessions delivered",
    "Platform available during the pilot's operating hours (single server, no failover)",
    "Recommendations issued each shift with reasons and expected effect",
    "Prediction error of fuel per tonne on live data",
    "No recommendation outside agreed process limits",
    "Share of recommendations reviewed / applied by operators",
    "Savings measured under the agreed M&V plan",
    "Weekly results pack and end-of-pilot report"),
  target = c(">= 90% of priority tags, >= 6 months history",
             "Within 10 working days of PI access",
             "CV(RMSE) <= 15%, NMBE within +/-5% (daily)",
             ">= 5 opportunities, each with range and confidence",
             "Signed before Phase 2 starts (gate)",
             "By 2 Apr 2027",
             ">= 98% proposed [confirm]; >= 95% safer",
             ">= 95% of shifts",
             "MAPE <= 8%",
             "100% of issued advice",
             "Tracked and reported (no target)",
             "Reported with uncertainty (target +/-50% at 68% confidence)",
             "Every week of Phase 2"),
  control = c("CoreX-dependent", "Within our control", "Shared", "Within our control", "Shared", "Within our control",
              "Shared", "Within our control", "Shared", "Within our control", "CoreX-dependent",
              "Shared", "Within our control"),
  stance = c("Do not commit", "Commit", "Commit with conditions", "Commit", "Commit with conditions", "Commit",
             "Commit with conditions", "Commit", "Commit with conditions", "Commit", "Do not commit",
             "Commit with conditions", "Commit"),
  note = c("A CoreX obligation and a precondition for our dates, not our commitment",
           "Fully within our control once access is given",
           "Conditional on data availability; ASHRAE Guideline 14 calibration practice",
           "We commit to the register, not to the size of the savings",
           "Needs CoreX sign-off; without it Phase 2 should not start",
           "Dates move day-for-day with late data access",
           "Digital2win's criterion; excludes PI, OT network and site IT",
           "Within our control once the live data feed works",
           "Depends on live data quality and process regime changes",
           "Limits must be supplied and signed off by site engineering",
           "Operator behaviour is outside our control; report it, never guarantee it",
           "We commit to the method and its transparency, never to a fixed % saving",
           "Fully within our control"),
  stringsAsFactors = FALSE)
ACCEPT$owner <- c("CoreX", "Joseph", "Joseph", "Joseph", "Joseph / CoreX", "All", "Michael", "Michael / Joseph", "Joseph / Michael",
                  "Joseph / site eng.", "CoreX", "Joseph / Gordon", "Joseph")

FALLBACK <- data.frame(
  step = 1:5,
  action = c("Flag within 2 working days", "Root-cause review within 5 working days",
             "Joint remediation plan", "Re-baseline or extend by mutual agreement", "Go / no-go decision at the gate"),
  detail = c("Any criterion trending off-target is raised at the weekly check-in, with the evidence.",
             "Classify the cause: data (access, gaps), model (accuracy, drift), adoption (advice not applied), or process (regime change, retrofit, curtailment).",
             "Agree owner, action and date. If the cause is CoreX-side (data, adoption), the dependent dates move.",
             "Extend the measurement window or re-baseline after a non-routine event, under the M&V plan rules.",
             "Continue, change scope or stop, with no automatic penalty. Fees for completed phases remain payable."),
  stringsAsFactors = FALSE)

# ===============================================================================
# Q2 - INCREMENTAL SAVINGS: BASELINE, ATTRIBUTION, VERIFICATION
# ===============================================================================
ATTRIB_RULES <- data.frame(
  source = c("Ore moisture, throughput, grade, fuel mix", "Existing APC system", "Ongoing retrofit",
             "CoreX internal improvements", "Previously planned initiatives", "Gas curtailment / LPG switching",
             "Recommendations from the pilot", "Anything unexplained"),
  treatment = c("Routine adjustment inside the baseline model",
                "Part of the baseline: APC runs in both periods; any independent APC retune is a non-routine adjustment",
                "Exclude affected units / periods, or non-routine adjustment from engineering estimate",
                "Listed in a register frozen before the start; non-routine adjustment",
                "Same register; adjusted when commissioned",
                "Non-routine event; fuel mix is also a model input",
                "Counted only if logged in the Atelier decision log, accepted by an operator, on the affected unit, with APC not recommending the same change at the same time",
                "Not credited to anyone; total savings tested against uncertainty over the whole period (ASHRAE G14: < 50% at 68%)"),
  evidence = c("PI tags, lab moisture and assays", "APC on/off and setpoint log", "Project schedule, commissioning dates",
               "CoreX initiative register", "CoreX initiative register", "Procurement and PI fuel flows",
               "Recommendation log + advice-on / advice-off periods", "M&V residual analysis"),
  provider = c("CoreX data, Atera model", "CoreX", "CoreX", "CoreX", "CoreX", "CoreX", "Atera / Vidina", "Atera"),
  stringsAsFactors = FALSE)

# ===============================================================================
# Q3 - NET OPERATIONAL EFFECT
# ===============================================================================
NET_METRICS <- data.frame(
  metric = c("Fuel and power per tonne", "Production volume (dry t, t Ni)", "Ni recovery", "Product quality (FeNi grade, S, P, C, Si)",
             "Electrode, reductant and refractory use", "Maintenance and unplanned stops", "Emissions (CO2 from fuel)"),
  source = c("PI fuel and power meters", "PI feed weigher, tap and shipment records", "Lab assays + weekly metal balance",
             "Lab assays per tap", "Stores / ERP, campaign records", "CMMS, downtime log", "Derived from fuel data"),
  frequency = c("Minutes", "Shift / day", "Day (assays), week (balance)", "Per tap", "Week / month", "Event", "Day"),
  reliability = c("High", "High", "Medium", "Medium", "Low", "Low", "High"),
  in_pilot = c("Measured", "Measured", "Measured, ~0.5-0.7 pp resolution", "Measured vs spec", "Indicators only",
               "Indicators only", "Measured"),
  guardrail = c("-", "No advice that cuts throughput > 1% vs plan", "No advice that lowers recovery vs baseline band",
                "Stay inside product spec limits", "Flag any advice that raises consumption", "Respect equipment limits", "-"),
  stringsAsFactors = FALSE)

DATA_NEEDS <- data.frame(
  data = c("Feed rate, ore moisture, Ni grade, Fe, MgO/SiO2", "Dryer and kiln fuel flows (gas, LPG, coal), burner settings",
           "Kiln temperatures, flue-gas O2 / CO, calcine temperature", "Furnace power, electrode position, tap temperatures",
           "Metal and slag assays, tap weights, shipments", "APC on/off status and setpoints", "Initiative and retrofit register",
           "Fuel, power, reductant and consumable prices", "Maintenance and downtime records"),
  system = c("PI + lab", "PI", "PI", "PI + furnace control", "Lab / LIMS + logistics", "APC system", "CoreX projects",
             "Procurement / finance", "CMMS"),
  resolution = c("1-5 min / shift", "1 min", "1 min", "1 min", "Per tap / day", "Event", "Once + updates", "Monthly", "Event"),
  history = c(">= 6 months", ">= 6 months", ">= 6 months", ">= 6 months", ">= 6 months", ">= 6 months", "Before start",
              "12 months", "12 months"),
  priority = c("High", "High", "High", "High", "High", "High", "High", "Medium", "Medium"),
  stringsAsFactors = FALSE)

# ===============================================================================
# Q4 - AFTER THE PILOT
# ===============================================================================
SUPPORT <- data.frame(
  activity = c("Model monitoring + drift checks (Atera)", "Recalibration / retraining (Atera)", "Data pipeline + tag changes (Atera)",
               "User support + monthly review (Atera)", "Savings reporting, M&V (Atera)", "Annual re-baseline, averaged (Atera)"),
  Light = c(0.5, 0.5, 0.5, 0.75, 0.5, 0.25),
  Standard = c(1, 1, 1, 1, 1, 0.5),
  Enhanced = c(2, 2, 1.5, 2, 1.5, 1),
  stringsAsFactors = FALSE)

LICENCES <- data.frame(
  component = c("Analytics, baselines, M&V (R / Python)", "Atelier platform", "PI historian, PI Web API", "Azure / on-premises GPU computing",
                "i3X data layer", "NVIDIA Omniverse / Isaac Sim twin", "HighByte or other DataOps layer", "Schneider, ABB / Rockwell, Nozomi"),
  licence = c("Open source, no licence fee", "Digital2win licence", "CoreX licence; check with AVEVA that it covers the connection",
              "CoreX subscription / servers", "Open specification (CESMII)", "Omniverse Enterprise may be needed for production",
              "Only if CoreX chooses one", "CoreX existing licences"),
  holder = c("-", "Digital2win", "CoreX", "CoreX", "-", "To confirm (Digital2win)", "CoreX", "CoreX"),
  note = c("No lock-in; code documented in the handover pack", "Licence to CoreX for as long as it uses it", "Read-only account, DisableWrites on",
           "Cost scales with simulation use", "Avoids vendor-specific connectors", "Digital2win to confirm NVIDIA's terms",
           "Optional", "No change needed"),
  stringsAsFactors = FALSE)

OWNERSHIP <- data.frame(
  item = c("CoreX operating data", "Baselines, measured results, savings figures", "Site-specific calibration of the twin and models",
           "Decision records and M&V records", "Atera analytics methods, code and templates",
           "Atelier platform, i3X bridge, simulation templates", "Improvements to partners' general tools made during the pilot"),
  owner = c("CoreX", "CoreX", "CoreX", "CoreX", "Atera Analytics", "Digital2win", "The partner who owns the tool"),
  corex_access = c("Full; stays in CoreX's tenant, export any time", "Full, perpetual", "Perpetual, for Cerro Matoso; handover pack",
                   "Full", "Licence to use as embedded in deliverables", "Licence while CoreX uses Atelier", "Licence to use as embedded"),
  stringsAsFactors = FALSE)

# ===============================================================================
# FLAGS - what we should not commit to
# ===============================================================================
FLAGS <- data.frame(
  topic = c("Q1", "Q1", "Q1", "Q2", "Q2", "Q3", "Q3", "Q4", "Q4", "Q4", "All"),
  flag = c("A guaranteed % energy saving, or fees at risk against it",
           "Uptime of PI, OT network, site IT or partner platforms we do not host",
           "Outcomes that depend on operators applying advice",
           "CoreX having sole discretion over attribution; disputes need a pre-agreed rule",
           "Start of advice before the M&V plan and initiative register are signed",
           "Proving Ni recovery changes smaller than ~0.5-0.7 pp within an eight-week pilot",
           "Measuring long-term refractory, electrode or maintenance effects within the pilot",
           "Free or open-ended support after the pilot",
           "Assigning pre-existing (background) IP, code or methods to CoreX",
           "Persistence of savings after handover, when the site runs the models itself",
           "Any answer to CoreX before IP, liability and fee terms are aligned between Vidina, Atera and Digital2win"),
  why = c("Savings depend on data, adoption and process conditions outside our control",
          "We can only be accountable for components we operate",
          "Adoption is CoreX's decision; we report it transparently",
          "Attribution must follow rules agreed in advance, otherwise any saving can be disallowed",
          "Without them, later savings cannot be separated from APC, retrofit and internal work",
          "Daily assay noise sets the detection limit (see Net operational effect)",
          "Wear effects play out over months to years",
          "Needs a priced support agreement",
          "Would stop Atera reusing its own tools elsewhere",
          "Depends on recalibration, data and operating changes after we leave",
          "Avoids conflicting commitments between partners"),
  stringsAsFactors = FALSE)

# ===============================================================================
# DRAFT REPLY TO MILA
# ===============================================================================
MILA_REPLY <- paste(
"Hi Mila,",
"",
"Thanks for passing on CoreX's questions. Short answers below; anything marked 'Do not commit' is something I would keep out of the agreement.",
"",
"1. Acceptance criteria",
"Phase 1 (data and baseline): data-quality report within 10 working days of PI access; baseline model accuracy on held-out days of CV(RMSE) <= 15% and bias (NMBE) within +/-5% at daily resolution; an opportunity register with ranked, quantified savings ranges; and an M&V plan signed by CoreX before Phase 2 starts.",
"Phase 2 (advisory pilot): advice service available >= 95% of agreed operating hours for the components we host; recommendations every shift with their reasons; savings measured under the agreed M&V plan and reported with their uncertainty.",
"Data availability (>= 90% of priority tags) is a CoreX-side condition for our dates, not our commitment. If a criterion is missed: root-cause review within 5 working days, a joint remediation plan, and a go/no-go decision at the end of Phase 1, with no automatic penalties.",
"Do not commit: a guaranteed % saving, uptime of PI/OT/site IT, or results that depend on operators following advice.",
"",
"2. Incremental savings",
"Yes, and they should be agreed in Phase 1 as part of the M&V plan, before any advice goes live. Baseline: a regression model of fuel and power per tonne on pre-pilot PI history, adjusted for throughput, ore moisture, grade and fuel mix (IPMVP Option B). The APC system is treated as part of the baseline (running in both periods). The retrofit, internal improvements and planned initiatives go into a register CoreX freezes before the start and are handled as non-routine adjustments or excluded units/periods. Only savings traceable to a logged recommendation count, verified by alternating advice-on and advice-off periods plus the baseline model, with review by CoreX engineering.",
"Do not commit: CoreX having sole discretion over attribution. Disputes should follow a pre-agreed rule.",
"",
"3. Net operational effect",
"Yes, through a net-value ledger: energy savings minus any change in throughput, Ni recovery, product quality and other costs, with guardrails built into every recommendation. Energy and production can be measured reliably every day. Ni recovery and quality depend on assays and a weekly metal balance, so over an eight-week pilot we can only detect changes of about 0.5-0.7 percentage points. Refractory, electrode and maintenance effects are too slow to measure in the pilot and should be tracked by indicators. Data needed: PI tags for feed, moisture, fuel, power, temperatures and O2; lab assays; tap and shipment records; APC status; the initiative register; prices; maintenance records.",
"Do not commit: proving small recovery or long-term cost effects within the pilot.",
"",
"4. After the pilot",
"Drift monitoring, periodic recalibration, data-pipeline upkeep, savings reporting and user support: about 3 days/month (light) to 5-6 days/month (standard), plus an annual re-baseline. Models run on open-source tools (R/Python), so no licence fees on our side; CoreX keeps its own PI, Azure and any NVIDIA Omniverse licences, which we should not hold on its behalf. Ownership: CoreX owns its data, results and the site-specific model instance, with a perpetual licence to use them at Cerro Matoso and a handover pack. Each partner keeps its pre-existing IP, code and methods.",
"Do not commit: free ongoing support, assignment of pre-existing IP, or persistence of savings after handover.",
"",
"One point for us first: IP, liability and fee terms should be aligned between Vidina, Atera Analytics and Digital2win before anything goes back to CoreX.",
"",
"Best regards,",
"Jos\u00e9",
sep = "\n")

# ===============================================================================
# REFERENCES (Harvard)
# ===============================================================================
REFERENCES <- list(
  ashrae2014 = "ASHRAE (2014) <i>ASHRAE Guideline 14-2014: Measurement of energy, demand, and water savings</i>. Atlanta, GA: ASHRAE.",
  bojinov2023 = "Bojinov, I., Simchi-Levi, D. and Zhao, J. (2023) 'Design and analysis of switchback experiments', <i>Management Science</i>, 69(7), pp. 3759\u20133777.",
  cesmii2026 = "CESMII (2026) <i>CESMII releases i3X 1.0</i>. Los Angeles: CESMII, the Smart Manufacturing Institute. Available at: https://www.cesmii.org/cesmii-releases-i3x-1-0/ (Accessed: 29 November 2026).",
  evo2020 = "EVO (2020) <i>IPMVP application guide on non-routine events and adjustments</i> (EVO 10400-1:2020). Washington, DC: Efficiency Valuation Organization.",
  evo2022 = "EVO (2022) <i>International Performance Measurement and Verification Protocol: core concepts</i>. Washington, DC: Efficiency Valuation Organization.",
  forbes2026 = "Forbes Colombia (2026) 'Crisis del gas en Cerro Matoso', <i>Forbes Colombia</i>, 18 November. Available at: https://forbes.co/2026/11/18/negocios/crisis-del-gas-en-cerro-matoso/ (Accessed: 29 November 2026).",
  grieves2017 = "Grieves, M. and Vickers, J. (2017) 'Digital twin: mitigating unpredictable, undesirable emergent behavior in complex systems', in Kahlen, F.-J., Flumerfelt, S. and Alves, A. (eds) <i>Transdisciplinary perspectives on complex systems</i>. Cham: Springer, pp. 85\u2013113.",
  hatch_nd = "Hatch (n.d.) <i>Dust insufflation project at the Cerro Matoso nickel smelter</i>. Mississauga: Hatch Ltd. Available at: https://www.hatch.com/projects/metals-and-minerals/dust-insufflation-project-at-the-cerro-matoso-nickel-smelter (Accessed: 29 November 2026).",
  kashani_nd = "Kashani-Nejad, S., Liu, S., Kozlowski, M. and Candy, I. (n.d.) <i>Energy recovery opportunities in pyroprocessing of nickel laterites</i>. Mississauga: Hatch Ltd. Available at: https://sln.eramet.com/wp-content/uploads/sites/5/2023/09/57_Hatch-Energy-Recov-in-RKEF.pdf (Accessed: 29 November 2026).",
  montgomery2019 = "Montgomery, D.C. (2019) <i>Introduction to statistical quality control</i>. 8th edn. Hoboken, NJ: Wiley.",
  norgate2011 = "Norgate, T. and Jahanshahi, S. (2011) 'Assessing the energy and greenhouse gas footprints of nickel laterite processing', <i>Minerals Engineering</i>, 24(7), pp. 698\u2013707.",
  portafolio2026 = "Portafolio (2026) '\u201cCanacol nos mand\u00f3 a cero con el gas y puso en riesgo la operaci\u00f3n\u201d: presidente de Cerro Matoso', <i>Portafolio</i>. Available at: https://www.portafolio.co/negocios/empresas/canacol-nos-mando-a-cero-con-el-gas-y-puso-en-riesgo-la-operacion-presidente-de-cerro-matoso-506594 (Accessed: 29 November 2026).",
  romero2022 = "Romero, J.M. et al. (2022) 'Improving the rotary kiln-electric furnace process for ferronickel production: data analytics-based assessment of dust insufflation into the rotary kiln flame', <i>Alexandria Engineering Journal</i>, 61(4), pp. 3215\u20133228.",
  rong2017 = "Rong, W., Li, B., Liu, P. and Qi, F. (2017) 'Exergy assessment of a rotary kiln-electric furnace smelting of ferronickel alloy', <i>Energy</i>, 138, pp. 942\u2013953.",
  south32_2024 = "South32 (2024) <i>Using artificial intelligence at Cerro Matoso to optimise energy usage</i>, 14 August. Perth: South32. Available at: https://www.south32.net/news-media/latest-news/using-artificial-intelligence-at-cerro-matoso-to-reduce-energy-consumption (Accessed: 29 November 2026).",
  south32_2025 = "South32 (2025) <i>Completion of Cerro Matoso divestment</i> [Market announcement], 1 December. Perth: South32.",
  agreement_d2 = "Vidina Solutions Ltd and Atera Analytics Ltd (2026) <i>Analytics Delivery Agreement: Cerro Matoso Energy Pilot</i>, Draft 2, 23 December. Unpublished draft under negotiation.",
  d2w2026 = "Digital2win (2026) <i>Cerro Matoso \u2013 Atelier Energy Pilot Proposal</i>, 25 November. Unpublished proposal.",
  huyen2022 = "Huyen, C. (2022) <i>Designing machine learning systems</i>. Sebastopol, CA: O'Reilly Media.",
  page1954 = "Page, E.S. (1954) 'Continuous inspection schemes', <i>Biometrika</i>, 41(1/2), pp. 100\u2013115.",
  yurdakul2018 = "Yurdakul, B. (2018) <i>Statistical properties of population stability index</i>. PhD dissertation. Western Michigan University.",
  touzani2019 = "Touzani, S., Granderson, J., Jump, D. and Rebello, D. (2019) 'Evaluation of methods to assess the uncertainty in estimated energy savings', <i>Energy and Buildings</i>, 193. doi:10.1016/j.enbuild.2019.03.041."
)

REF_USE <- c(
  ashrae2014 = "Baseline accuracy targets and the +/-50% at 68% confidence savings-uncertainty test",
  bojinov2023 = "Advice-on / advice-off (switchback) design used to attribute savings to recommendations",
  cesmii2026 = "Open, vendor-neutral data layer for reading site data",
  evo2020 = "Non-routine events and adjustments: retrofit, APC retune, internal initiatives",
  evo2022 = "IPMVP Option B (retrofit isolation) and Option D (calibrated simulation)",
  forbes2026 = "Gas deliveries vs contract and imported gas price",
  grieves2017 = "Digital twin definition used by the platform partner",
  hatch_nd = "History of kiln combustion optimisation at Cerro Matoso",
  kashani_nd = "RKEF unit energy: drying ~520, calcining ~4,000 MJ/dry t; furnace ~460 kWh/dry t",
  montgomery2019 = "Control charts and shift comparison behind the quick-savings shortlist",
  norgate2011 = "Energy and GHG footprint of ferronickel routes",
  portafolio2026 = "Gas cut and line stoppage reported by the site president",
  romero2022 = "Bootstrapped before/after comparison on industrial RKEF data",
  rong2017 = "RKEF energy efficiency 53.3% vs exergy efficiency 15.7%",
  south32_2024 = "Existing APC/AI advisory system at Cerro Matoso",
  south32_2025 = "Change of ownership to CoreX",
  agreement_d2 = "Schedules 3 to 5: exchanges, acceptance and measurement rules behind the architecture",
  d2w2026 = "Atelier platform, i3X read layer and digital twin components",
  huyen2022 = "Data distribution shifts, monitoring and the ML system lifecycle",
  page1954 = "CUSUM test for a shift in the baseline residual",
  yurdakul2018 = "Population stability index thresholds for input drift",
  touzani2019 = "Standard uncertainty methods tend to underestimate savings uncertainty"
)

SOURCE_NOTE <- "SIMULATED DATA \u2013 generated to mirror the site's data sources and public RKEF figures; replace with the PI export and site records."

sim_badge <- function() tags$span(class = "risk-badge", style = "background:#f39c12; color:#2b1a00;", "SIMULATED")

reference_panel_ui <- function(ids) {
  div(class = "reference-panel",
    tags$span(class = "reference-panel-title", icon("book"), " References"),
    tags$ol(style = "margin:6px 0 0 0; padding-left:18px; font-size:11.5px; color:rgba(255,255,255,0.85);",
      lapply(ids, function(id) tags$li(style = "margin-bottom:4px;", HTML(REFERENCES[[id]])))))
}
