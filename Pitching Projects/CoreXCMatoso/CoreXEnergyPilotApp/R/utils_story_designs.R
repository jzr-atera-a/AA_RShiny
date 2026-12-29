# R/utils_story_designs.R
# ===============================================================================
# Storyboards for every diagram in the app, in the @design / @component /
# @connection / @scene text format. Figures in captions come from the app's own
# calculations (simulated data) or from referenced public sources - never typed in.
# ===============================================================================

story_value <- function(expr) tryCatch(expr, error = function(e) "")

STORIES <- list()

# 1. Pilot data architecture -------------------------------------------------------
STORIES$arch <- '
@design
title: One read-only path from PI tag to measured saving
subtitle: Pilot architecture: platform by Digital2win, analytics and M&V by Atera Analytics

@component
id: C1
name: PI historian
tech: OSIsoft / AVEVA PI
@component
id: C2
name: Schneider power
tech: Electricity by area
@component
id: C3
name: ABB / Rockwell
tech: DCS and PLC tags, read-only
@component
id: C4
name: i3X interface
tech: CESMII i3X, fixed read calls
@component
id: C5
name: Atelier
tech: Azure tenant or on-premises
@component
id: C6
name: NVIDIA twin
tech: Omniverse, Isaac Sim
@component
id: C7
name: Analytics and M&V
tech: Baselines, M&V, savings (Atera)
@component
id: C8
name: Decision path
tech: Named approvers, logged
@component
id: C9
name: Operators
tech: Control room, Spanish screens
@component
id: C10
name: APC advisor
tech: Existing furnace setpoints
@component
id: C11
name: Nozomi
tech: OT traffic monitoring

@connection
from: C1
to: C4
type: data
label: tags
@connection
from: C2
to: C4
type: data
label: kWh by area
@connection
from: C3
to: C4
type: data
label: setpoints, states
@connection
from: C4
to: C5
type: data
label: verified values
@connection
from: C4
to: C11
type: event
label: traffic copy
@connection
from: C5
to: C6
type: sync
label: shifts to replay
@connection
from: C5
to: C7
type: data
label: unit data
@connection
from: C6
to: C7
type: event
label: scenario results
@connection
from: C7
to: C8
type: control
label: ranked changes
@connection
from: C8
to: C9
type: event
label: recommendation
@connection
from: C10
to: C9
type: event
label: APC setpoints
@connection
from: C9
to: C8
type: feedback
label: accept / decline
@connection
from: C8
to: C5
type: creates
label: decision log

@scene
order: 1
move: build
caption: Site systems stay as they are; the pilot only reads from them
components: N/A
@scene
order: 2
move: flow
caption: Every figure traces back to a PI tag
flow: C1>C4>C5>C7
packet: kiln 1 gas flow
@scene
order: 3
move: spotlight
caption: Nozomi watches every read call, so OT security stays in control
components: C4,C11
@scene
order: 4
move: flow
caption: Changes are tested in the twin before anyone sees them
flow: C5>C6>C7>C8>C9
packet: kiln O2 trim
@scene
order: 5
move: spotlight
caption: Recommendations sit beside the APC advisor, never over it
components: C8,C9,C10
@scene
order: 6
move: drill
caption: The analytics turn raw tags into savings CoreX can verify
components: C7
detail: Unit baselines; Quick savings; M&V plan; Net value; Measured savings
@scene
order: 7
move: flow
caption: Each operator decision is logged and replayable
flow: C9>C8>C5
packet: accepted
@scene
order: 8
move: result
caption: Read-only from tag to saving, with a person on every change
detail: No write path to any control system, in either phase
'

# 2. RKEF energy line ------------------------------------------------------------------
STORIES$line <- paste0('
@design
title: Where the energy goes in the ferronickel line
subtitle: Rotary kiln - electric furnace line at Cerro Matoso (one line in operation)

@component
id: C1
name: Ore stockpile
tech: Wet laterite ore
@component
id: C2
name: Gas and LPG
tech: Contracted, imported, LPG
@component
id: C3
name: Dryers 1-2
tech: ~520 MJ per dry tonne
@component
id: C4
name: Kilns 1-2
tech: ~4,000 MJ per dry tonne
@component
id: C5
name: Grid power
tech: Electricity supply
@component
id: C6
name: Furnaces 1-2
tech: ~460 kWh per dry tonne
@component
id: C7
name: Ferronickel
tech: Product, tapped by shift
@component
id: C8
name: PI meters
tech: Fuel, power, temperatures
@component
id: C9
name: Losses
tech: Off-gas, shell, slag

@connection
from: C1
to: C3
type: data
label: wet ore
@connection
from: C2
to: C3
type: event
label: gas MMBTU
@connection
from: C2
to: C4
type: event
label: gas MMBTU
@connection
from: C3
to: C4
type: data
label: dried ore
@connection
from: C4
to: C6
type: data
label: hot calcine
@connection
from: C5
to: C6
type: event
label: MWh
@connection
from: C6
to: C7
type: creates
label: FeNi taps
@connection
from: C3
to: C8
type: control
label: fuel tags
@connection
from: C4
to: C8
type: control
label: fuel, O2 tags
@connection
from: C6
to: C8
type: control
label: power tags
@connection
from: C4
to: C9
type: feedback
label: heat lost

@scene
order: 1
move: build
caption: Ore is dried, calcined, then smelted into ferronickel
@scene
order: 2
move: flow
caption: One tonne of ore passes through three energy-hungry steps
flow: C1>C3>C4>C6>C7
packet: 1 dry tonne
@scene
order: 3
move: flow
caption: Drying and calcining burn the gas the site is short of
components: C2,C3,C4
packet: gas
@scene
order: 4
move: overload
caption: Wet-season ore makes the dryers burn more fuel
flow: C1>C3
packet: wetter ore
detail: ', story_value(sprintf('%.1f%% more dryer fuel per point of moisture', driver_effects('DRY2')$effect_pct[driver_effects('DRY2')$driver == '+1 pp ore moisture'])), ' (simulated)
@scene
order: 5
move: swap
caption: A moisture-adjusted baseline keeps the comparison fair
components: C3
detail: Fuel per tonne adjusted for ore moisture
@scene
order: 6
move: drill
caption: Kiln fuel depends on four drivers the baseline models
components: C4
detail: Flue-gas O2; Throughput; Ore moisture; Fuel mix
@scene
order: 7
move: flow
caption: Every unit is metered, so savings are measured unit by unit
components: C3,C4,C6,C8
packet: tag value
@scene
order: 8
move: result
caption: Fuel and power per tonne, measured where they are used
detail: Kiln calcining is the largest energy use per tonne
')

# 3. Data-quality pipeline --------------------------------------------------------------
dq <- tag_quality()
STORIES$dq <- paste0('
@design
title: Clean data before any model
subtitle: Joseph\'s data-quality log on the 14-day tag sample (simulated)

@component
id: C1
name: PI tag sample
tech: 18 tags, hourly, 14 days
@component
id: C2
name: Lab results
tech: LIMS moisture, grade, slag Ni
@component
id: C3
name: Change register
tech: Retrofit, APC, initiatives
@component
id: C4
name: Quality checks
tech: Gaps, stuck, range, units
@component
id: C5
name: Gap log
tech: One line per problem
@component
id: C6
name: Site engineers
tech: Explain or fix each flag
@component
id: C7
name: Clean dataset
tech: Flagged and explained
@component
id: C8
name: Unit baselines
tech: Six regression models

@connection
from: C1
to: C4
type: data
label: raw values
@connection
from: C2
to: C4
type: data
label: samples
@connection
from: C4
to: C5
type: creates
label: flags
@connection
from: C5
to: C6
type: event
label: questions
@connection
from: C6
to: C4
type: feedback
label: explanations
@connection
from: C4
to: C7
type: data
label: checked data
@connection
from: C3
to: C7
type: control
label: periods to flag
@connection
from: C7
to: C8
type: data
label: normal days

@scene
order: 1
move: build
caption: Raw site data meets four automatic checks first
@scene
order: 2
move: flow
caption: Each tag is checked before it can reach a model
flow: C1>C4>C7>C8
packet: kiln 2 O2
@scene
order: 3
move: overload
caption: Problems pile up when nobody checks the tags
flow: C1>C4
packet: stuck value
detail: ', sum(dq$issue != "OK"), ' of ', nrow(dq), ' tags flagged in the sample
@scene
order: 4
move: scale
caption: Four checks run on every tag, automatically
components: C4
detail: 4
@scene
order: 5
move: drill
caption: What the checks look for
components: C4
detail: Gaps; Stuck values; Out of range; Unit steps
@scene
order: 6
move: flow
caption: Site engineers explain every flag before modelling starts
flow: C4>C5>C6>C4
packet: question
@scene
order: 7
move: flow
caption: Retrofit and stop periods are flagged from the change register
flow: C3>C7>C8
packet: retrofit dates
@scene
order: 8
move: result
caption: Only explained, flagged data reaches the baselines
detail: Tag-sample completeness ', fmt_pct(mean(dq$completeness)), '
')

# 4. Attribution (Q2) -------------------------------------------------------------------
STORIES$attrib <- paste0('
@design
title: Counting only the savings that are ours
subtitle: Baseline, attribution rules and verification (IPMVP Option B)

@component
id: C1
name: Metered fuel
tech: PI, per unit and day
@component
id: C2
name: Baseline model
tech: History or post-retrofit
@component
id: C3
name: Change register
tech: Retrofit, initiatives
@component
id: C4
name: APC advisor log
tech: Setpoints, applied
@component
id: C5
name: Decision log
tech: Atelier, accepted advice
@component
id: C6
name: Advice on/off days
tech: Alternating 2-day blocks
@component
id: C7
name: M&V calculation
tech: Adjusted baseline vs meters
@component
id: C8
name: Attributable saving
tech: Counted for the pilot
@component
id: C9
name: Excluded
tech: Retrofit, APC, CoreX work
@component
id: C10
name: Independent check
tech: Gordon Lang
@component
id: C11
name: Site engineers
tech: Co-sign results

@connection
from: C1
to: C7
type: data
label: actual
@connection
from: C2
to: C7
type: data
label: expected
@connection
from: C3
to: C7
type: control
label: non-routine
@connection
from: C4
to: C7
type: control
label: APC overlap
@connection
from: C5
to: C7
type: event
label: accepted changes
@connection
from: C6
to: C7
type: event
label: on vs off
@connection
from: C7
to: C8
type: creates
label: counted
@connection
from: C7
to: C9
type: creates
label: left out
@connection
from: C8
to: C10
type: data
label: figures
@connection
from: C10
to: C11
type: data
label: check note
@connection
from: C11
to: C7
type: feedback
label: queries

@scene
order: 1
move: build
caption: Six inputs decide which savings count
@scene
order: 2
move: flow
caption: Metered fuel is compared with what the baseline expects
components: C1,C2,C7
packet: day 23
@scene
order: 3
move: flow
caption: Retrofit, APC changes and CoreX initiatives are taken out first
components: C3,C4,C7,C9
packet: retrofit
@scene
order: 4
move: spotlight
caption: Only logged, accepted advice can earn credit
components: C5,C6,C7
@scene
order: 5
move: drill
caption: Four steps inside the calculation
components: C7
detail: Adjust baseline; Remove non-routine; Advice on vs off; Uncertainty test
@scene
order: 6
move: flow
caption: Calculated by Joseph, checked by Gordon, co-signed on site
flow: C7>C8>C10>C11
packet: weekly result
@scene
order: 7
move: result
caption: Agreed rules turn measured savings into accepted savings
detail: Fuel saving ', fmt_pct(FUELM$on_effect), ' on advice days, uncertainty ', fmt_pct(FUELM$fsu, 0), ' (simulated)
')

# 5. Phase 2 weekly loop ----------------------------------------------------------------
STORIES$loop <- paste0('
@design
title: The Phase 2 loop: test, advise, decide, measure
subtitle: Weeks 3 to 8 on real post-retrofit data (simulated rehearsal)

@component
id: C1
name: PI real data
tech: Read-only via i3X
@component
id: C2
name: Unit baselines
tech: History and post-retrofit
@component
id: C3
name: Calibrated twin
tech: Within tolerance, 6 units
@component
id: C4
name: Net-effect ranking
tech: Joseph and Gordon
@component
id: C5
name: Recommendation
tech: Atelier screen
@component
id: C6
name: Operator decision
tech: Accept or decline
@component
id: C7
name: Decision log
tech: Time applied, operator
@component
id: C8
name: Measured savings
tech: Baseline vs meters
@component
id: C9
name: Weekly review
tech: With the site, in Spanish

@connection
from: C1
to: C2
type: data
label: conditions
@connection
from: C1
to: C3
type: data
label: shifts
@connection
from: C3
to: C4
type: event
label: scenario results
@connection
from: C2
to: C4
type: data
label: expected use
@connection
from: C4
to: C5
type: control
label: top changes
@connection
from: C5
to: C6
type: event
label: shown
@connection
from: C6
to: C7
type: creates
label: decision
@connection
from: C7
to: C8
type: data
label: when applied
@connection
from: C1
to: C8
type: data
label: metered
@connection
from: C8
to: C9
type: event
label: weekly pack
@connection
from: C9
to: C4
type: feedback
label: lessons

@scene
order: 1
move: build
caption: Real data feeds the baselines and the twin
@scene
order: 2
move: flow
caption: Changes are tested in the twin before operators see them
flow: C1>C3>C4>C5>C6
packet: kiln O2 trim
@scene
order: 3
move: overload
caption: Too many changes per shift and operators stop reading them
flow: C5>C6
packet: change
detail: Uptake falls when screens are crowded
@scene
order: 4
move: swap
caption: Only the top changes by net effect go to the screen
components: C5
detail: Top changes per shift, ranked by net effect
@scene
order: 5
move: flow
caption: Every accepted change is logged, then measured
flow: C6>C7>C8>C9
packet: accepted
@scene
order: 6
move: drill
caption: How a saving is proven
components: C8
detail: Advice-on days; Advice-off days; Difference; Uncertainty
@scene
order: 7
move: flow
caption: The weekly review feeds the next ranking
flow: C9>C4
packet: lessons
@scene
order: 8
move: result
caption: A measured loop that improves every week
detail: ', fmt_pct(mean(P2$decisions$decision == "Accepted"), 0), ' of recommendations accepted; fuel ', fmt_pct(FUELM$on_effect), ' lower on advice days (simulated)
')

# 6. Delivery handoffs ------------------------------------------------------------------
STORIES$handoff <- '
@design
title: Who hands what to whom
subtitle: Platform by Michael, numbers by Joseph, checks by Gordon, client via Mila

@component
id: C1
name: Site via Mila
tech: Data, approvals, contacts
@component
id: C2
name: Joseph
tech: Analytics and M&V lead
@component
id: C3
name: Michael
tech: Platform and twin
@component
id: C4
name: Gordon
tech: Optimisation, checks
@component
id: C5
name: Operators
tech: Act on recommendations
@component
id: C6
name: CoreX
tech: Decision makers

@connection
from: C1
to: C2
type: data
label: history, lab data
@connection
from: C1
to: C3
type: data
label: tag list, hosting
@connection
from: C2
to: C3
type: sync
label: unit map, tolerance
@connection
from: C3
to: C4
type: event
label: scenario runs
@connection
from: C2
to: C4
type: data
label: baselines
@connection
from: C4
to: C2
type: feedback
label: check notes
@connection
from: C4
to: C3
type: control
label: ranked changes
@connection
from: C3
to: C5
type: event
label: recommendations
@connection
from: C5
to: C3
type: creates
label: decision log
@connection
from: C2
to: C6
type: event
label: weekly results, report

@scene
order: 1
move: build
caption: Four partners, one team in front of CoreX
@scene
order: 2
move: flow
caption: Phase 1: Joseph maps the units so the simulated plant is realistic
flow: C1>C2>C3
packet: unit map
@scene
order: 3
move: flow
caption: Phase 2: real data comes back through the platform for calibration
flow: C3>C2
packet: replayed shifts
@scene
order: 4
move: flow
caption: Gordon checks every baseline independently
flow: C2>C4>C2
packet: baseline
@scene
order: 5
move: flow
caption: Ranked changes reach operators through Michael\'s platform
flow: C4>C3>C5
packet: top change
@scene
order: 6
move: drill
caption: What Joseph owns from start to finish
components: C2
detail: Baselines; M&V plan; Calibration tolerance; Measured savings; Final report
@scene
order: 7
move: flow
caption: Results go to CoreX every week and in the final report
flow: C2>C6
packet: weekly pack
@scene
order: 8
move: result
caption: Clear handoffs, no gaps and no overlaps
detail: Every figure: calculated by Joseph, checked by Gordon
'

# 7. Gas curtailment ------------------------------------------------------------------
cs <- curtailment_scenario(seq(0, 12000, 100), 2600, 9000, 0.55)
cs2 <- curtailment_scenario(seq(0, 12000, 100), 2600, 9000 * 0.98, 0.55)
floor1 <- min(cs$gas[cs$ni_t_day > 0]); floor2 <- min(cs2$gas[cs2$ni_t_day > 0])
STORIES$curtail <- paste0('
@design
title: Running the line on less gas
subtitle: Fuel supply, allocation and cost per tonne of nickel (simulated planning scenario)

@component
id: C1
name: Contracted gas
tech: 16,000 MMBTU/day contract
@component
id: C2
name: Imported gas
tech: About US$25 per MMBTU
@component
id: C3
name: LPG
tech: Bridge fuel since October
@component
id: C4
name: Fuel allocation
tech: Shared across units
@component
id: C5
name: Dryers
tech: Drying fuel
@component
id: C6
name: Kilns
tech: Calcining fuel
@component
id: C7
name: Nickel output
tech: Tonnes per day
@component
id: C8
name: Fuel cost per t Ni
tech: Daily view in Atelier

@connection
from: C1
to: C4
type: data
label: delivered
@connection
from: C2
to: C4
type: data
label: delivered
@connection
from: C3
to: C4
type: data
label: delivered
@connection
from: C4
to: C5
type: control
label: allocation
@connection
from: C4
to: C6
type: control
label: allocation
@connection
from: C5
to: C6
type: data
label: dry ore
@connection
from: C6
to: C7
type: creates
label: calcine to FeNi
@connection
from: C4
to: C8
type: event
label: cost
@connection
from: C7
to: C8
type: event
label: tonnes

@scene
order: 1
move: build
caption: Three fuel sources feed one allocation decision
@scene
order: 2
move: flow
caption: Contracted gas used to cover most of the line
flow: C1>C4>C5>C6>C7
packet: MMBTU
@scene
order: 3
move: overload
caption: Contracted deliveries fell far below the contract
flow: C1>C4
packet: shortfall
detail: 1,641 MMBTU delivered on 3 December
@scene
order: 4
move: flow
caption: Imported gas and LPG fill the gap at a premium
components: C2,C3,C4
packet: premium fuel
@scene
order: 5
move: swap
caption: Allocate fuel where it yields the most nickel
components: C4
detail: Nickel per MMBTU, within quality limits
@scene
order: 6
move: flow
caption: The cost of the shortage shows up every day, per tonne
components: C4,C7,C8
packet: US$/t Ni
@scene
order: 7
move: result
caption: Every 1% saved is gas the site does not have
detail: A 2% saving lowers the gas needed to keep running from ', fmt_int(floor1), ' to ', fmt_int(floor2), ' MMBTU/day (simulated)
')

# 8. Twin calibration ------------------------------------------------------------------
tws <- TWIN$stats; worst <- tws[which.max(abs(tws$nmbe_before)), ]
STORIES$calib <- paste0('
@design
title: Calibrating the twin before it ranks anything
subtitle: Phase 2 weeks 1-2: replay recorded shifts, compare, correct, sign off

@component
id: C1
name: Recorded shifts
tech: PI, post-retrofit
@component
id: C2
name: Twin replay
tech: NVIDIA twin (Michael)
@component
id: C3
name: Comparison
tech: Bias and CV(RMSE) per unit
@component
id: C4
name: Tolerance
tech: Set by Joseph in week 1
@component
id: C5
name: Corrections
tech: Model parameters
@component
id: C6
name: Signed-off twin
tech: Used for ranking
@component
id: C7
name: Metered only
tech: IPMVP Option B fallback

@connection
from: C1
to: C2
type: data
label: shift inputs
@connection
from: C1
to: C3
type: data
label: recorded energy
@connection
from: C2
to: C3
type: data
label: modelled energy
@connection
from: C4
to: C3
type: control
label: limits
@connection
from: C3
to: C5
type: feedback
label: bias found
@connection
from: C5
to: C2
type: feedback
label: re-run
@connection
from: C3
to: C6
type: creates
label: within tolerance
@connection
from: C3
to: C7
type: creates
label: still outside

@scene
order: 1
move: build
caption: Recorded shifts are the test the twin must pass
@scene
order: 2
move: spotlight
caption: Joseph sets the tolerance before the test, not after
components: C3,C4
@scene
order: 3
move: flow
caption: Real shifts are replayed through the twin and compared
flow: C1>C2>C3
packet: shift 14
@scene
order: 4
move: overload
caption: Before calibration some units miss the tolerance
flow: C2>C3
packet: modelled
detail: ', UNITS$name[UNITS$unit == worst$unit], ' bias ', fmt_pct(worst$nmbe_before), ' before calibration
@scene
order: 5
move: flow
caption: Biases are corrected and the shifts replayed
flow: C3>C5>C2>C3
packet: correction
@scene
order: 6
move: spotlight
caption: A unit that still misses is measured on meters only
components: C3,C7
@scene
order: 7
move: flow
caption: Only a signed-off twin may rank changes for operators
flow: C3>C6
packet: unit sign-off
@scene
order: 8
move: result
caption: A twin trusted because it was tested against the meters
detail: ', sum(tws$pass), ' of ', nrow(tws), ' units within tolerance after calibration (simulated)
')

# 9. After the pilot (Q4) ---------------------------------------------------------------
STORIES$after <- '
@design
title: After the pilot: who keeps what running
subtitle: Data stays with CoreX; each partner keeps its own tools

@component
id: C1
name: CoreX data
tech: Stays in CoreX tenant
@component
id: C2
name: Atelier platform
tech: Digital2win licence
@component
id: C3
name: Site models
tech: Baselines, calibration
@component
id: C4
name: Model upkeep
tech: Atera, 3-6 days a month
@component
id: C5
name: Savings reports
tech: Monthly M&V
@component
id: C6
name: Site engineers
tech: Few hours a month
@component
id: C7
name: Handover pack
tech: Models, docs, run book

@connection
from: C1
to: C2
type: data
label: read-only
@connection
from: C2
to: C3
type: data
label: unit data
@connection
from: C3
to: C5
type: creates
label: monthly results
@connection
from: C4
to: C3
type: control
label: drift checks, recalibration
@connection
from: C5
to: C6
type: event
label: review
@connection
from: C6
to: C4
type: feedback
label: plant changes
@connection
from: C3
to: C7
type: creates
label: export any time

@scene
order: 1
move: build
caption: After the pilot the data stays in CoreX\'s own tenant
@scene
order: 2
move: flow
caption: Site models keep producing monthly savings reports
flow: C1>C2>C3>C5>C6
packet: May results
@scene
order: 3
move: overload
caption: Ore, equipment and practice change, and models drift
flow: C2>C3
packet: new ore blend
detail: Without upkeep, baselines stop matching the plant
@scene
order: 4
move: flow
caption: Monthly checks and recalibration keep the models honest
flow: C6>C4>C3
packet: recalibration
@scene
order: 5
move: spotlight
caption: CoreX can export its models and data at any time
components: C3,C7
@scene
order: 6
move: result
caption: CoreX owns its data and results; partners keep their tools
detail: Support is a separate, priced agreement
'

STORY_TITLES <- c(arch = "Pilot data architecture", line = "RKEF energy line", dq = "Data-quality pipeline",
                  attrib = "Savings attribution (Q2)", loop = "Phase 2 weekly loop", handoff = "Delivery handoffs",
                  curtail = "Gas curtailment and fuel cost", calib = "Twin calibration", after = "After the pilot (Q4)")

# ===============================================================================
# Contract stories (Analytics Delivery Agreement, Draft 2)
# ===============================================================================
CR <- contract_result()

# 10. Savings path: from 1% committed to 5% target ---------------------------------
STORIES$path <- paste0('
@design
title: From 1% committed to 5% targeted
subtitle: How a change becomes Verified Net Savings (Schedule 5, Draft 2 contract)

@component
id: C1
name: Twin scenarios
tech: Digital2win, weekly
@component
id: C2
name: Ranking by net effect
tech: Atera with modelling lead
@component
id: C3
name: Recommendations
tech: Atelier, Wednesdays 17:00
@component
id: C4
name: Operators
tech: Accept or decline
@component
id: C5
name: Decision Log
tech: Start, end, approver
@component
id: C6
name: Baselines
tech: Six Units, G14 tested
@component
id: C7
name: Net Savings
tech: Energy saved less losses
@component
id: C8
name: Uncertainty test
tech: Total, under 50% at 68%
@component
id: C9
name: Sign-off
tech: Site engineers or independent
@component
id: C10
name: Result vs 1% and 5%
tech: Weekly, then Final Report

@connection
from: C1
to: C2
type: event
label: scenario results
@connection
from: C2
to: C3
type: control
label: top changes
@connection
from: C3
to: C4
type: event
label: shown
@connection
from: C4
to: C5
type: creates
label: accepted
@connection
from: C5
to: C7
type: data
label: days in use
@connection
from: C6
to: C7
type: data
label: expected use
@connection
from: C7
to: C8
type: data
label: total saving
@connection
from: C8
to: C9
type: data
label: passed
@connection
from: C9
to: C10
type: creates
label: verified
@connection
from: C10
to: C2
type: feedback
label: gap to 5%

@scene
order: 1
move: build
caption: Ten steps turn a scenario into a verified saving
@scene
order: 2
move: flow
caption: Changes are ranked by net effect before operators see them
flow: C1>C2>C3>C4
packet: kiln O2 trim
@scene
order: 3
move: overload
caption: Declined changes slow the path to 1%
flow: C3>C4
packet: change
detail: ', fmt_pct(1 - mean(P2$decisions$decision == "Accepted"), 0), ' of recommendations declined (simulated)
@scene
order: 4
move: swap
caption: Rank by net effect and by what operators will accept
components: C2
detail: Net effect and likely uptake
@scene
order: 5
move: flow
caption: Only accepted changes in the Decision Log can count
flow: C4>C5>C7
packet: accepted change
@scene
order: 6
move: drill
caption: Net Savings deduct every loss a change causes
components: C7
detail: Energy saved; Less output loss; Less Ni recovery loss; Less quality and other costs
@scene
order: 7
move: flow
caption: The total is tested for uncertainty, then signed off
flow: C7>C8>C9>C10
packet: weekly total
@scene
order: 8
move: flow
caption: The gap to 5% drives the next week\'s ranking
flow: C10>C2
packet: gap
@scene
order: 9
move: result
caption: 1% is the committed milestone; 5% is the working target
detail: Simulated result ', formatC(CR$result_pct, format = "f", digits = 2), '% on ', CR$n_days, ' counted days; uncertainty ', fmt_pct(CR$fsu, 0), '
')

# 11. The 20 data exchanges ------------------------------------------------------------
STORIES$exchanges <- '
@design
title: Twenty dated exchanges between the partners
subtitle: Schedule 3 of the Draft 2 contract: who sends what, and what the receiver checks

@component
id: C1
name: Site via Supplier
tech: Tag list, Retrofit info (X1)
@component
id: C2
name: Digital2win
tech: Platform, data path, Twin
@component
id: C3
name: Atera
tech: Analytics and measurement
@component
id: C4
name: Modelling lead
tech: Optimisation, checks
@component
id: C5
name: Project workspace
tech: Client environment, versioned
@component
id: C6
name: Supplier
tech: Exchange record, reports

@connection
from: C1
to: C2
type: data
label: X1
@connection
from: C2
to: C3
type: sync
label: X3, X12 data
@connection
from: C3
to: C2
type: control
label: X9, X18 changes
@connection
from: C2
to: C4
type: event
label: X6, X17
@connection
from: C4
to: C3
type: feedback
label: checks
@connection
from: C2
to: C5
type: creates
label: versioned files
@connection
from: C3
to: C6
type: event
label: X20 weekly

@scene
order: 1
move: build
caption: One delivery team, twenty dated handovers
@scene
order: 2
move: flow
caption: Phase 1 starts with the tag list from the Site, shared with both partners
flow: C1>C2>C3
packet: X1 tag list
@scene
order: 3
move: flow
caption: Real data reaches the analytics through the platform
flow: C2>C3
packet: X12 real data
@scene
order: 4
move: flow
caption: Ranked changes go back every Wednesday at 17:00
flow: C3>C2
packet: X18 changes
@scene
order: 5
move: overload
caption: A late item holds up the other partner
flow: C2>C3
packet: late file
detail: Dependent dates move day for day (clause 4.5)
@scene
order: 6
move: spotlight
caption: Every file is versioned in the workspace, nothing overwritten
components: C2,C5
@scene
order: 7
move: flow
caption: Gordon checks scenarios and results independently
flow: C2>C4>C3
packet: X17 scenarios
@scene
order: 8
move: flow
caption: Friday at noon, the weekly result goes to the Supplier
flow: C3>C6
packet: X20 result
@scene
order: 9
move: result
caption: Each item checked within one working day, fixed within two
detail: 20 exchanges: 11 in Phase 1, 9 in Phase 2
'

# 12. Deliverable to acceptance -------------------------------------------------------
STORIES$acceptance <- '
@design
title: From deliverable to acceptance
subtitle: Clause 5, clause 7 and Schedule 4 of the Draft 2 contract

@component
id: C1
name: Atera deliverable
tech: J1 to J14
@component
id: C2
name: Evidence
tech: In the project workspace
@component
id: C3
name: Schedule 4 criterion
tech: Written test per item
@component
id: C4
name: Supplier review
tech: Within 3 working days
@component
id: C5
name: Site confirmation
tech: Where Schedule 4 names it
@component
id: C6
name: Accepted
tech: Goes to the Site
@component
id: C7
name: Cause review
tech: Data, model, plant or use
@component
id: C8
name: Correction
tech: Within two weeks

@connection
from: C1
to: C2
type: creates
label: files
@connection
from: C2
to: C3
type: data
label: tested
@connection
from: C3
to: C4
type: data
label: met
@connection
from: C4
to: C5
type: event
label: Site items
@connection
from: C5
to: C6
type: creates
label: confirmed
@connection
from: C4
to: C6
type: creates
label: accepted
@connection
from: C3
to: C7
type: feedback
label: missed
@connection
from: C7
to: C8
type: control
label: Atera cause
@connection
from: C8
to: C1
type: feedback
label: corrected

@scene
order: 1
move: build
caption: Every deliverable is tested against a written criterion
@scene
order: 2
move: flow
caption: A demonstration is not enough: the evidence must be in the workspace
flow: C1>C2>C3>C4>C6
packet: J4 Baseline
@scene
order: 3
move: flow
caption: Where Schedule 4 names the Site, Site engineers confirm too
flow: C4>C5>C6
packet: J9 Baseline
@scene
order: 4
move: overload
caption: A missed criterion starts a cause review
flow: C2>C3
packet: accuracy test
detail: Review within three working days (clause 7.1)
@scene
order: 5
move: flow
caption: If the cause is in the analytics, Atera corrects it
flow: C3>C7>C8>C1
packet: fix
@scene
order: 6
move: drill
caption: What Atera corrects at its own cost
components: C8
detail: Measures; Baselines; Measurement method; Choice of changes; Calculations
@scene
order: 7
move: result
caption: Clear tests, clear owners, no open-ended rework
detail: A Baseline that still misses on a Unit narrows the scope; no saving claimed there
'

STORY_TITLES <- c(STORY_TITLES, path = "1% committed, 5% target (contract)", exchanges = "20 data exchanges (contract)",
                  acceptance = "Deliverable to acceptance (contract)")
