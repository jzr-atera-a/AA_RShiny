# R/utils_simhw.R -- SIMULATED hardware data (1.9.0)
# Records that a test lab, a stopwatch on site, the trial days or a Jetson should produce. Until they exist, these
# functions make plausible stand-ins so every tab, report and check can be tried end to end. Every row carries
# source = "SIMULATED" and every tab that shows them carries the purple hw_note() legend. Replace them by entering
# the real records (the simulated rows are then deleted with one button where they appear).

SIM_SOURCE <- "SIMULATED"

# ---- pre-compliance test sheets ----------------------------------------------------------------------------------
sim_precompliance <- function(seed = 11) {
  set.seed(seed)
  emc <- data.frame(Test = c("Radiated emissions 30 MHz-1 GHz (EN 55032 class A)", "Radiated emissions 1-6 GHz (EN 55032 class A)",
                             "Conducted emissions, mains port (EN 55032)", "ESD immunity +/-4 kV contact, +/-8 kV air (EN 61000-4-2)",
                             "Radiated immunity 3 V/m 80 MHz-6 GHz (EN 61000-4-3)", "EFT/burst 1 kV mains (EN 61000-4-4)",
                             "Surge 1 kV line-line (EN 61000-4-5)"),
                    Standard = c("EN 55032", "EN 55032", "EN 55032", "EN 55035 / 61000-4-2", "EN 55035 / 61000-4-3", "EN 55035 / 61000-4-4", "EN 55035 / 61000-4-5"),
                    stringsAsFactors = FALSE)
  emc$Result <- c(sprintf("worst margin %.1f dB", runif(3, 2.5, 7.5)), "criterion B: node rebooted link, no data loss", "criterion A", "criterion A", "criterion B")
  emc$Pass <- TRUE
  ip <- data.frame(Test = c("IP6X dust (8 h, talcum chamber)", "IPX6 water jets 100 L/min, 3 min, all sides", "Gland and cable entry check after jets",
                            "Internal humidity after 24 h outdoors"),
                   Standard = c("EN 60529", "EN 60529", "EN 60529", "own check"),
                   Result = c("no ingress", "no ingress", "no water at glands", sprintf("%.0f%% RH, no condensation", runif(1, 38, 55))),
                   Pass = TRUE, stringsAsFactors = FALSE)
  safety <- data.frame(Test = c("Protective earth continuity (< 0.1 ohm)", "Insulation resistance 500 V DC (> 2 Mohm)", "Touch current (< 0.25 mA)",
                                "PoE PSE output (IEEE 802.3at, 30 W)", "Enclosure temperature rise, 25 C ambient, full load"),
                       Standard = c("IEC 62368-1", "IEC 62368-1", "IEC 62368-1", "IEEE 802.3at", "IEC 62368-1"),
                       Result = c(sprintf("%.3f ohm", runif(1, 0.02, 0.07)), sprintf("%.0f Mohm", runif(1, 80, 400)), sprintf("%.2f mA", runif(1, 0.05, 0.15)),
                                  sprintf("%.1f W at port", runif(1, 24, 28)), sprintf("+%.0f K (Jetson %.0f C)", runif(1, 14, 21), runif(1, 52, 64))),
                       Pass = TRUE, stringsAsFactors = FALSE)
  rows <- rbind(cbind(Area = "EMC pre-scan", emc), cbind(Area = "IP66", ip), cbind(Area = "Electrical safety", safety))
  rows$Source <- SIM_SOURCE; rows$Date <- "2027-01-20"
  rows
}

# ---- install rehearsal -------------------------------------------------------------------------------------------
SIM_INSTALL_STEPS <- c("Site walk and marking", "Poles and brackets (2 camera nodes)", "Cameras mounted and aimed", "Acoustic array mounted",
                       "Enclosures and Jetsons", "PoE cabling and switch", "Hub computer and router", "Power up and node registration",
                       "Camera calibration (survey points)", "Privacy masks drawn", "Test flight and first alert")

sim_install <- function(seed = 4) {
  set.seed(seed)
  plan <- c(30, 60, 45, 30, 40, 70, 25, 15, 45, 20, 30)
  act <- round(plan * runif(length(plan), 0.85, 1.35))
  data.frame(Step = SIM_INSTALL_STEPS, `Planned (min)` = plan, `Actual (min)` = act, `Cumulative (h)` = round(cumsum(act) / 60, 2),
             Source = SIM_SOURCE, check.names = FALSE, stringsAsFactors = FALSE)
}

# ---- trial days and independent results --------------------------------------------------------------------------
sim_test_days <- function(seed = 9) {
  set.seed(seed)
  days <- format(seq(as.Date("2027-02-15"), as.Date("2027-03-26"), by = "week"), "%Y-%m-%d")
  runs <- c("Approach over the wall, 30 m", "Low pass behind trees", "Two drones, crossing", "Hover at 60 m", "Night pass, thermal",
            "Fixed-wing pass", "Payload drop line", "Bird flock control (no drone)")
  weather <- c("Dry, wind 3 m/s", "Overcast, wind 6 m/s", "Light rain, wind 4 m/s", "Clear night, 2 C", "Fog until 10:00", "Gusts 9 m/s")
  issues <- c("", "", "", "Camera 2 lost PoE for 40 s", "Acoustic false bearing near the road", "Late alert: hub clock 0.3 s off", "")
  actions <- c("", "", "", "Re-seated PoE injector", "Raised acoustic threshold", "chrony restarted on the hub", "")
  out <- list()
  for (d in days) for (k in 1:3) {
    i <- sample(length(issues), 1)
    out[[length(out) + 1]] <- list(id = sprintf("SIM-%s-%d", d, k), time = sprintf("%s %02d:%02d", d, 9 + 2 * k, sample(0:59, 1)),
                                   run = sample(runs, 1), weather = sample(weather, 1), issue = issues[i], action = actions[i], by = SIM_SOURCE)
  }
  out
}

sim_independent_results <- function(seed = 2) {
  set.seed(seed)
  list(pd_overall = round(runif(1, 86, 93)), false_alarms_h = round(runif(1, 0.2, 0.9), 1), median_alert_s = round(runif(1, 1.6, 2.8), 1),
       two_drone = 1, install_h = round(runif(1, 6, 8), 1), uptime = round(runif(1, 98.2, 99.7), 1), source = SIM_SOURCE)
}

# ---- Jetson speed ------------------------------------------------------------------------------------------------
# Estimates only: frames a second from the model's compute and each board's published INT8/FP16 compute, at an
# assumed share of the peak that a detector reaches. Shown as estimates until 'aeraguard_node benchmark' has run on
# the board (the node then reports measured_on_jetson = true in its health).
JETSON_BOARDS <- data.frame(
  Board = c("Jetson Nano 4GB (JetPack 4.6)", "Jetson Orin Nano 8GB", "Jetson Orin NX 16GB", "Jetson AGX Orin 64GB"),
  `Peak compute (TOPS)` = c(0.47, 40, 100, 275), Precision = c("FP16", "INT8", "INT8", "INT8"),
  `Assumed share of peak` = c(0.25, 0.08, 0.08, 0.06), check.names = FALSE, stringsAsFactors = FALSE)

MODEL_GFLOPS <- c("fasterrcnn_mobilenet_v3_large_320_fpn" = 0.72, "fasterrcnn_mobilenet_v3_large_fpn" = 4.49, "ssdlite320_mobilenet_v3_large" = 0.58,
                  "yolo11n" = 6.5, "yolov8n" = 8.7)

jetson_speed_estimates <- function(model = "fasterrcnn_mobilenet_v3_large_320_fpn", gflops = NULL) {
  g <- gflops %||% (MODEL_GFLOPS[[model]] %||% 4)
  b <- JETSON_BOARDS
  b$`Estimated fps` <- round(b$`Peak compute (TOPS)` * 1000 * b$`Assumed share of peak` / g, 0)
  b$`Estimated fps` <- pmin(b$`Estimated fps`, 120)
  b$Model <- model; b$`Model GFLOPs` <- g; b$Source <- "ESTIMATE"
  b
}

# ---- acoustic, metrics: nothing to make, the legend only ----------------------------------------------------------

# Which of the simulated record sets are present in the store (for the Needs revision register and the MO pack).
sim_records_in_store <- function() {
  td <- store_read("test_days", list())
  c(test_days = sum(vapply(td, function(x) identical(x$by, SIM_SOURCE), TRUE)),
    results = as.integer(identical(store_read("trial_results", list())$source, SIM_SOURCE)),
    install = as.integer(identical(store_read("install", list())$source, SIM_SOURCE)),
    precompliance = as.integer(!is.null(store_read("precompliance_records", NULL))))
}
