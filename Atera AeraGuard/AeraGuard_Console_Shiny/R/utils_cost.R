# R/utils_cost.R -- whole-life cost per site and across the estate (1.8.0)
# The application (Q10, Q12, Q13) promises "a whole-life cost model per site from the siting planner, validated with
# MoJ at the trials and showcase" and a per-site package: site survey and siting plan, sensors at cost or reused, and
# an annual software subscription. This model turns the siting planner's layout into that cost.
# Every input carries its basis: "assumption" (ours, to be replaced), "quote" (a supplier quote) or "agreed" (a
# decision). Anything still an assumption shows the Needs revision label.

COST_INPUTS_DEFAULT <- list(
  camera_node_gbp      = list(value = 2350, unit = "GBP per camera node", basis = "quote", source = "Q12 list prices: LWIR core 1,100 + daylight 300 + Jetson 600 + IP66 housing 350"),
  acoustic_node_gbp    = list(value = 1700, unit = "GBP per acoustic / radar sensor", basis = "quote", source = "Q12 list price"),
  hub_gbp              = list(value = 800,  unit = "GBP per site (hub computer, PoE switch, cabling)", basis = "quote", source = "Q12: hub 500 + cabling and PoE 300"),
  reuse_share          = list(value = 0,    unit = "share of sensors reused from what the prison owns (SAPIENT)", basis = "assumption", source = "0 until a site survey shows SAPIENT sensors to reuse"),
  survey_days          = list(value = 2,    unit = "days (site survey and siting plan)", basis = "assumption", source = "GIS engineer, from the digital twin"),
  survey_rate_gbp      = list(value = 425,  unit = "GBP per day", basis = "quote", source = "Q12 GIS and Digital Twin Engineer day rate"),
  install_days         = list(value = 1,    unit = "days per site, two people", basis = "assumption", source = "M4 target: installed and alerting within one day"),
  install_rate_gbp     = list(value = 425,  unit = "GBP per person-day", basis = "assumption", source = "Q12 day rates"),
  travel_gbp           = list(value = 400,  unit = "GBP per site visit", basis = "assumption", source = "Q12 travel: van, fuel, a night"),
  subscription_gbp     = list(value = 6000, unit = "GBP per site per year (fusion, alerts, evidence, model updates)", basis = "assumption", source = "Not priced yet: pricing decision before the MoJ showcase"),
  support_share        = list(value = 0.10, unit = "of hardware cost per year (spares, call-outs)", basis = "assumption", source = "Typical for outdoor electronics"),
  power_kwh_gbp        = list(value = 0.28, unit = "GBP per kWh", basis = "assumption", source = "Public-sector electricity tariff, to confirm with HMPPS"),
  node_power_w         = list(value = 25,   unit = "W per node, typical", basis = "assumption", source = "Jetson Orin Nano 10-15 W + cameras + heater"),
  network_gbp          = list(value = 0,    unit = "GBP per site per year (private network link)", basis = "assumption", source = "0 if the prison network carries it"),
  hardware_life_years  = list(value = 5,    unit = "years before nodes are replaced", basis = "assumption", source = "Outdoor electronics life"),
  years                = list(value = 7,    unit = "years of the whole-life cost", basis = "assumption", source = "Typical HMPPS contract with extension"),
  discount_rate        = list(value = 0.035, unit = "per year, real", basis = "agreed", source = "HM Treasury Green Book discount rate")
)

cost_inputs <- function(stored = NULL) {
  out <- COST_INPUTS_DEFAULT
  for (k in names(stored %||% list())) if (!is.null(out[[k]])) {
    s <- stored[[k]]; out[[k]]$value <- as.numeric(s$value %||% out[[k]]$value); out[[k]]$basis <- s$basis %||% out[[k]]$basis
    if (!is.null(s$source)) out[[k]]$source <- s$source
  }
  out
}
cost_v <- function(inp, k) as.numeric(inp[[k]]$value)

# Whole-life cost of one site with n_camera camera nodes and n_acoustic non-RF sensors.
site_whole_life <- function(n_camera, n_acoustic, inp = cost_inputs()) {
  v <- function(k) cost_v(inp, k)
  sensors_hw <- (n_camera * v("camera_node_gbp") + n_acoustic * v("acoustic_node_gbp")) * (1 - v("reuse_share"))
  hardware <- sensors_hw + v("hub_gbp")
  survey <- v("survey_days") * v("survey_rate_gbp") + v("travel_gbp")
  install <- v("install_days") * 2 * v("install_rate_gbp") + v("travel_gbp")
  upfront <- hardware + survey + install
  power <- (n_camera + n_acoustic + 1) * v("node_power_w") * 24 * 365 / 1000 * v("power_kwh_gbp")
  annual <- v("subscription_gbp") + v("support_share") * hardware + power + v("network_gbp")
  yrs <- max(1L, as.integer(v("years"))); life <- max(1L, as.integer(v("hardware_life_years")))
  flows <- data.frame(year = 0:yrs, upfront = c(upfront, rep(0, yrs)), recurring = c(0, rep(annual, yrs)),
                      replacement = c(0, vapply(seq_len(yrs), function(y) if (y %% life == 0 && y < yrs) hardware + install else 0, 0)))
  flows$total <- flows$upfront + flows$recurring + flows$replacement
  flows$discounted <- flows$total / (1 + v("discount_rate"))^flows$year
  list(n_camera = n_camera, n_acoustic = n_acoustic, hardware = hardware, survey = survey, install = install, upfront = upfront,
       annual = annual, power = power, years = yrs, total = sum(flows$total), npv = sum(flows$discounted),
       per_year = sum(flows$discounted) / yrs, flows = flows)
}

# From the siting planner's layout (plan_siting()$layout with a type column).
site_whole_life_from_layout <- function(layout, inp = cost_inputs()) {
  n_cam <- sum(layout$type == "camera"); n_ac <- sum(layout$type != "camera")
  site_whole_life(n_cam, n_ac, inp)
}

# Estate roll-out: sites by size (sensor counts scale with the perimeter), a pilot, then so many sites a year.
ESTATE_SITE_TYPES <- data.frame(type = c("small (under 600 places)", "medium (600-1,200)", "large (over 1,200)"),
                                sites = c(45, 55, 25), perimeter_factor = c(0.7, 1.0, 1.5), stringsAsFactors = FALSE)

estate_rollout <- function(base, inp = cost_inputs(), types = ESTATE_SITE_TYPES, pilot = 3, per_year = 30, start_year = 2028) {
  per_type <- lapply(seq_len(nrow(types)), function(i) {
    f <- types$perimeter_factor[i]
    s <- site_whole_life(max(1, round(base$n_camera * f)), max(1, round(base$n_acoustic * f)), inp)
    data.frame(type = types$type[i], sites = types$sites[i], cameras = s$n_camera, acoustic = s$n_acoustic, upfront = s$upfront,
               annual = s$annual, npv = s$npv, stringsAsFactors = FALSE)
  })
  pt <- do.call(rbind, per_type)
  n <- sum(pt$sites)
  sched <- c(pilot, rep(per_year, ceiling((n - pilot) / per_year)))
  sched[length(sched)] <- n - sum(utils::head(sched, -1))
  avg_up <- sum(pt$upfront * pt$sites) / n; avg_an <- sum(pt$annual * pt$sites) / n
  live <- cumsum(sched)
  yrs <- data.frame(year = start_year + seq_along(sched) - 1, new_sites = sched, live_sites = live,
                    capital = sched * avg_up, recurring = live * avg_an)
  yrs$total <- yrs$capital + yrs$recurring
  list(by_type = pt, schedule = yrs, sites = n, npv_all = sum(pt$npv * pt$sites))
}

cost_assumptions <- function(inp) names(Filter(function(x) identical(x$basis, "assumption"), inp))

cost_inputs_df <- function(inp) data.frame(key = names(inp), Value = vapply(inp, function(x) as.numeric(x$value), 0),
  Unit = vapply(inp, `[[`, "", "unit"), Basis = vapply(inp, `[[`, "", "basis"), Source = vapply(inp, `[[`, "", "source"), stringsAsFactors = FALSE)

gbp0 <- function(x) paste0("GBP ", format(round(x), big.mark = ",", scientific = FALSE, trim = TRUE))
