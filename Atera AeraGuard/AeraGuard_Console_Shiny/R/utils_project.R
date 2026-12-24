# R/utils_project.R -- project records for the Monitoring Officer (1.8.0)
# The plan (Q10) promises weekly sprint reviews against the Gantt with a live log of risks, actions, issues and
# decisions; a go / no-go gate on 12 February; and monthly evidence packs of timesheets, invoices and deliverables for
# the Monitoring Officer. Q11 / Q12 give the effort: 66 Atera days (33 a month) and 15 operator days.

PROJECT_START <- as.Date("2027-02-01"); PROJECT_END <- as.Date("2027-03-31")

PROJECT_ROLES <- data.frame(
  role = c("Project Lead and Fusion Architect", "GIS and Digital Twin Engineer", "Data Scientist and Edge Platform Engineer", "Drone operator (Nexus Nine)"),
  person = c("Joseph Zubizarreta", "Dr. Navid Vatani", "Dr. Victor Romero", "Nexus Nine Ltd"),
  rate_gbp = c(800, 425, 370, 650), plan_feb = c(20, 4, 9, 5), plan_mar = c(21, 10, 2, 10), kind = c("labour", "labour", "labour", "subcontract"),
  stringsAsFactors = FALSE)

WP_TASKS <- c("1.1 Build two camera nodes", "1.2 Retrain detector", "1.3 Integrate radar or acoustic sensor", "1.4 SAPIENT, Dstl test harness",
              "2.1 Track fusion, confidence, bird rejection", "2.2 Prison digital twin and siting planner", "2.3 Staff alerts and evidence log",
              "3.1 Data flights, two-drone tests", "3.2 EMC, electrical safety, IP pre-compliance", "3.3 Operating instructions and specifications",
              "4.1 Install and rehearsal at the range", "4.2 Support independent tests", "4.3 Fixes, final report, showcase", "Project management")

MILESTONES_PLAN <- data.frame(
  id = c("M1", "M2", "M3", "M4"),
  name = c("Sensor nodes built and SAPIENT integrated", "Working prototype: fusion hub and prison digital twin", "Self-verification and documentation",
           "Independent test and evaluation, and final report"),
  due = as.Date(c("2027-02-12", "2027-02-26", "2027-03-12", "2027-03-31")),
  month = c("2027-02", "2027-02", "2027-03", "2027-03"),
  payment_inc_vat = c(19200, 20400, 18000, 21600), payment_ex_vat = c(16000, 17000, 15000, 18000),
  success = c("Every sensor passes the Dstl test harness; drones detected in recorded day and night footage",
              "Two simultaneous tracks fused correctly; every detection logged; robust prototype ready by 26 Feb",
              "Detection rate, false alarms per hour and time to alert measured; all done before our test date",
              "Installed and alerting within one day; all test days supported; final report by 31 March"),
  stringsAsFactors = FALSE)

BUDGET_EX_VAT <- c(Labour = 42820, Materials = 7200, Overheads = 3000, Subcontracting = 9750, `Pre-compliance testing` = 1800, `Travel and subsistence` = 1430)

RAID_DEFAULT <- list(
  list(id = "R1", type = "Risk", title = "Bird and clutter false alarms", likelihood = "H", impact = "H", owner = "Data Scientist", status = "open",
       mitigation = "Two-sensor confirmation before high-priority alerts; bird and synthetic scenes in training (1.2, 2.1)", raised = "2027-02-01", due = ""),
  list(id = "R2", type = "Risk", title = "Sensor delivery delay", likelihood = "M", impact = "H", owner = "Project Lead", status = "open",
       mitigation = "Stock items only; acoustic alternative identified; replayed data lets fusion start early", raised = "2027-02-01", due = ""),
  list(id = "R3", type = "Risk", title = "SAPIENT integration effort", likelihood = "M", impact = "M", owner = "Data Scientist", status = "open",
       mitigation = "Dstl test harness used from week one and checked at the 12 February gate", raised = "2027-02-01", due = "2027-02-12"),
  list(id = "R4", type = "Risk", title = "Weather stops test flights", likelihood = "M", impact = "M", owner = "Project Lead", status = "open",
       mitigation = "Buffer days in early March; replayed flight data; thermal channel for poor light", raised = "2027-02-01", due = ""),
  list(id = "R5", type = "Risk", title = "Test-range dates or set-up", likelihood = "L", impact = "H", owner = "Project Lead", status = "open",
       mitigation = "Dates confirmed by 1 February; kit pre-packed and rehearsed for one-day set-up", raised = "2027-02-01", due = "2027-02-01"),
  list(id = "R6", type = "Risk", title = "Competing products", likelihood = "M", impact = "M", owner = "Project Lead", status = "open",
       mitigation = "Differentiate on prison intelligence and cost per site; accepts sensors from other vendors via SAPIENT", raised = "2027-02-01", due = ""),
  list(id = "R7", type = "Risk", title = "Cash flow, paid in arrears", likelihood = "M", impact = "M", owner = "Project Lead", status = "open",
       mitigation = "Even monthly milestones; February costs funded from reserves; equipment ordered 1 February", raised = "2027-02-01", due = ""),
  list(id = "R8", type = "Risk", title = "Data and security", likelihood = "L", impact = "H", owner = "Edge Platform Engineer", status = "open",
       mitigation = "Cameras aimed at the sky with privacy masks; evidence encrypted on site; secure-by-design links", raised = "2027-02-01", due = ""),
  list(id = "D1", type = "Decision", title = "Go / no-go gate, 12 February: fusion starts once every sensor passes SAPIENT checks", likelihood = "", impact = "",
       owner = "Project Lead", status = "open", mitigation = "Evidence: M1 SAPIENT check results and the Dstl harness log", raised = "2027-02-01", due = "2027-02-12"))

raid_df <- function(items) {
  if (!length(items)) return(data.frame(id = character(), type = character(), title = character(), likelihood = character(), impact = character(),
                                        owner = character(), status = character(), mitigation = character(), raised = character(), due = character(), stringsAsFactors = FALSE))
  do.call(rbind, lapply(items, function(x) data.frame(id = x$id %||% "", type = x$type %||% "", title = x$title %||% "", likelihood = x$likelihood %||% "",
    impact = x$impact %||% "", owner = x$owner %||% "", status = x$status %||% "open", mitigation = x$mitigation %||% "", raised = x$raised %||% "",
    due = x$due %||% "", stringsAsFactors = FALSE)))
}
raid_load <- function() store_read("raid_log", RAID_DEFAULT)
raid_next_id <- function(items, type) {
  p <- substr(type, 1, 1); n <- suppressWarnings(as.integer(sub("^[A-Z]", "", vapply(Filter(function(x) startsWith(x$id %||% "", p), items), `[[`, "", "id"))))
  paste0(p, max(c(0L, n), na.rm = TRUE) + 1L)
}

ts_df <- function(rows) {
  if (!length(rows)) return(data.frame(date = as.Date(character()), person = character(), role = character(), task = character(), days = numeric(), note = character(), stringsAsFactors = FALSE))
  do.call(rbind, lapply(rows, function(r) data.frame(date = as.Date(r$date), person = r$person %||% "", role = r$role %||% "", task = r$task %||% "",
                                                      days = as.numeric(r$days), note = r$note %||% "", stringsAsFactors = FALSE)))
}

# Actual against plan, by role and month (days and GBP).
timesheet_summary <- function(ts) {
  rows <- lapply(seq_len(nrow(PROJECT_ROLES)), function(i) {
    r <- PROJECT_ROLES[i, ]; mine <- ts[ts$role == r$role, , drop = FALSE]
    feb <- sum(mine$days[format(mine$date, "%Y-%m") == "2027-02"]); mar <- sum(mine$days[format(mine$date, "%Y-%m") == "2027-03"])
    data.frame(Role = r$role, `Plan Feb` = r$plan_feb, `Actual Feb` = feb, `Plan Mar` = r$plan_mar, `Actual Mar` = mar,
               `Plan days` = r$plan_feb + r$plan_mar, `Actual days` = feb + mar, `Plan GBP` = (r$plan_feb + r$plan_mar) * r$rate_gbp,
               `Actual GBP` = (feb + mar) * r$rate_gbp, check.names = FALSE, stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

costs_df <- function(rows) {
  if (!length(rows)) return(data.frame(date = as.Date(character()), supplier = character(), category = character(), amount_ex_vat = numeric(),
                                       reference = character(), milestone = character(), stringsAsFactors = FALSE))
  do.call(rbind, lapply(rows, function(r) data.frame(date = as.Date(r$date), supplier = r$supplier %||% "", category = r$category %||% "",
    amount_ex_vat = as.numeric(r$amount_ex_vat), reference = r$reference %||% "", milestone = r$milestone %||% "", stringsAsFactors = FALSE)))
}

# Budget against actual by Q12 category: labour from timesheets, the rest from the cost register.
budget_vs_actual <- function(ts, costs) {
  ts_sum <- timesheet_summary(ts)
  labour <- sum(ts_sum$`Actual GBP`[PROJECT_ROLES$kind == "labour"]); sub <- sum(ts_sum$`Actual GBP`[PROJECT_ROLES$kind == "subcontract"])
  other <- vapply(names(BUDGET_EX_VAT), function(k) sum(costs$amount_ex_vat[costs$category == k]), 0)
  actual <- other; actual[["Labour"]] <- actual[["Labour"]] + labour; actual[["Subcontracting"]] <- actual[["Subcontracting"]] + sub
  data.frame(Category = names(BUDGET_EX_VAT), Budget = unname(BUDGET_EX_VAT), Actual = unname(actual), Remaining = unname(BUDGET_EX_VAT - actual),
             `Used %` = round(100 * unname(actual) / unname(BUDGET_EX_VAT)), check.names = FALSE, stringsAsFactors = FALSE)
}

# The Monitoring Officer's monthly pack as files in a folder (zipped by the caller).
mo_pack_files <- function(dir, month, ts, costs, raid, milestones_status, deliverables, revision_status = list()) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  in_month <- function(d) format(d, "%Y-%m") == month
  tsm <- ts[in_month(ts$date), , drop = FALSE]; cm <- costs[in_month(costs$date), , drop = FALSE]
  utils::write.csv(tsm, file.path(dir, sprintf("timesheets_%s.csv", month)), row.names = FALSE)
  utils::write.csv(cm, file.path(dir, sprintf("costs_%s.csv", month)), row.names = FALSE)
  utils::write.csv(raid_df(raid), file.path(dir, "raid_log.csv"), row.names = FALSE)
  bva <- budget_vs_actual(ts[ts$date <= as.Date(paste0(month, "-28")) + 3, , drop = FALSE], costs[costs$date <= as.Date(paste0(month, "-28")) + 3, , drop = FALSE])
  utils::write.csv(bva, file.path(dir, "budget_vs_actual.csv"), row.names = FALSE)
  ms <- MILESTONES_PLAN[MILESTONES_PLAN$month == month, , drop = FALSE]
  tsum <- timesheet_summary(ts)
  rd <- raid_df(raid)
  md <- c(sprintf("# AeraGuard: Monitoring Officer evidence pack, %s", format(as.Date(paste0(month, "-01")), "%B %Y")),
          "", "Innovate UK, CfI: Counter UAS Demonstrations in Prison Environments. Atera Analytics Ltd (application 10219185).",
          sprintf("Prepared %s.", format(Sys.Date(), "%d %B %Y")),
          "", "## Milestones this month",
          vapply(seq_len(nrow(ms)), function(i) sprintf("- **%s %s** (due %s, GBP %s incl. VAT): %s. Success criteria: %s.", ms$id[i], ms$name[i],
                                                         format(ms$due[i], "%d %b"), format(ms$payment_inc_vat[i], big.mark = ","),
                                                         milestones_status[[ms$id[i]]]$status %||% "in progress", ms$success[i]), ""),
          "", "## Effort (days)",
          vapply(seq_len(nrow(tsum)), function(i) sprintf("- %s: %s actual against %s planned this month", tsum$Role[i],
                                                           if (month == "2027-02") tsum$`Actual Feb`[i] else tsum$`Actual Mar`[i],
                                                           if (month == "2027-02") tsum$`Plan Feb`[i] else tsum$`Plan Mar`[i]), ""),
          "", "## Budget against actual (excluding VAT, to the end of the month)",
          vapply(seq_len(nrow(bva)), function(i) sprintf("- %s: GBP %s of GBP %s (%s%%)", bva$Category[i], format(round(bva$Actual[i]), big.mark = ","),
                                                          format(bva$Budget[i], big.mark = ","), bva$`Used %`[i]), ""),
          "", "## Deliverables", if (length(deliverables)) paste0("- ", deliverables) else "- (none listed)",
          "", "## Open risks, actions, issues and decisions",
          if (nrow(rd)) vapply(which(rd$status != "closed"), function(i) sprintf("- %s %s (%s%s, owner %s): %s", rd$id[i], rd$title[i], rd$type[i],
                                                                               if (nzchar(rd$likelihood[i])) sprintf(", L %s / I %s", rd$likelihood[i], rd$impact[i]) else "", rd$owner[i], rd$mitigation[i]), "") else "- none",
          "", "## Items that still need revision",
          vapply(REVISION_ITEMS, function(x) sprintf("- [%s] %s: %s", if (isTRUE(revision_status[[x$id]])) "x" else " ", x$area, x$text), ""),
          "", "## Data that is still simulated (to be replaced with hardware data)",
          vapply(HW_ITEMS, function(x) sprintf("- [%s] %s: %s Replace with: %s", if (isTRUE(revision_status[[x$id]])) "x" else " ", x$area, x$simulated, x$replace_with), ""),
          "", "Files: timesheets, costs, RAID log and budget against actual as CSV. Supplier invoices and receipts are kept separately for audit.")
  writeLines(md, file.path(dir, sprintf("evidence_pack_%s.md", month)))
  list.files(dir, full.names = TRUE)
}
