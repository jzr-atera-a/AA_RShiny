# R/utils_store.R
# Project records the console keeps on disk (data/ folder, JSON, one file per
# record set): the equipment plan, checklists, test-day log, report status,
# trial results, flight plans and the gate sign-off. Same shapes as the
# phone's records, so they can be compared or merged, and queued to BigQuery
# when Google is set up. data/ is in .gitignore.

DATA_DIR <- Sys.getenv("AERAGUARD_DATA_DIR", unset = "data")

MILESTONES <- data.frame(
  id = c("M1", "M2", "M3", "M4"),
  title = c("Sensor nodes built and SAPIENT integrated", "Working prototype: fusion hub and prison digital twin",
            "Self-verification and documentation", "Independent test and evaluation, final report"),
  due = as.Date(c("2027-02-12", "2027-02-26", "2027-03-12", "2027-03-31")),
  payment = c("GBP 19,200", "GBP 20,400", "GBP 18,000", "GBP 21,600"),
  module = c("sapient", "live_picture", "metrics", "install"),
  stringsAsFactors = FALSE)

DEFAULT_CHECKLISTS <- list(
  gate = c("Camera node 1 passes the Dstl SAPIENT test harness", "Camera node 2 passes the Dstl SAPIENT test harness",
           "Acoustic node passes the Dstl SAPIENT test harness", "Drones detected in recorded daylight footage",
           "Drones detected in recorded night (thermal) footage", "Acoustic node detects the test drone in recorded audio",
           "Retrained detector evaluated on held-out drone and bird images"),
  precompliance = c("EMC pre-scan at the test house (1 day)", "Electrical safety check, camera node power supply",
                    "Electrical safety check, acoustic node power supply", "IP66 ingress check, camera node housing",
                    "Acoustic membrane and windshield fitted and checked", "Tamper switch raises an alarm at the hub",
                    "No RF emission from the camera nodes (wired PoE only)", "Declarations of conformity filed for every bought item"),
  install = c("Mounts fitted, camera node 1", "Mounts fitted, camera node 2", "Acoustic node placed away from roads and generators",
              "Hub computer powered, PoE switch and cabling checked", "Every node registered on SAPIENT and healthy",
              "Site twin positions match the installed sensors", "Test flight crossing raises an alert on the console and phones"))

REPORT_SECTIONS <- c("Summary and recommendation", "System as tested", "Self-verification results (M3)", "Independent test results (M4)",
                     "Against the brief: must-haves", "Cost per site and estate roll-out", "Commercialisation plan and route to market",
                     "Risks, issues and next steps")
REPORT_STATUS <- c(notStarted = "Not started", drafting = "Drafting", review = "In review", done = "Done")

TRIAL_RESULT_FIELDS <- c(pd_overall = "Detection probability (all ranges, %)", false_alarms_h = "False alarms per hour",
                         median_alert_s = "Median crossing-to-alert time (s)", two_drone = "Two-drone tracking (1 = shown)",
                         install_h = "Install time at the range (h)", uptime = "System uptime during test days (%)")

store_path <- function(name) file.path(DATA_DIR, paste0(name, ".json"))

# ---- 1.9.0: records encrypted at rest when AERAGUARD_DATA_KEY is set ----------------------------------------------
# AERAGUARD_DATA_KEY: 64 hex characters (32 bytes), kept in the environment, never in a file in the zip.
# Format "AGENC1:" + base64(iv 16 | HMAC-SHA256 32 | AES-256-CBC ciphertext): encrypt-then-MAC, so a changed or
# truncated file is refused rather than read. Files written before the key was set are still read (plain JSON) and
# are encrypted the next time they are saved. Without the key an encrypted file cannot be read: keep a copy of the key.
STORE_MAGIC <- "AGENC1:"

store_key <- function() {
  k <- Sys.getenv("AERAGUARD_DATA_KEY", "")
  if (!nzchar(k)) return(NULL)
  if (!grepl("^[0-9a-fA-F]{64}$", k)) stop("AERAGUARD_DATA_KEY must be 64 hex characters (32 bytes)")
  if (!requireNamespace("openssl", quietly = TRUE)) stop("AERAGUARD_DATA_KEY is set but the R package openssl is not installed")
  raw <- as.raw(strtoi(substring(k, seq(1, 63, 2), seq(2, 64, 2)), 16L))
  list(enc = openssl::sha256(c(raw, charToRaw("enc"))), mac = openssl::sha256(c(raw, charToRaw("mac"))))
}

store_encrypted <- function() !is.null(tryCatch(store_key(), error = function(e) NULL))

store_seal <- function(txt, key) {
  iv <- openssl::rand_bytes(16)
  ct <- openssl::aes_cbc_encrypt(charToRaw(enc2utf8(txt)), as.raw(key$enc), iv)
  mac <- as.raw(openssl::sha256(c(iv, ct), key = as.raw(key$mac)))
  paste0(STORE_MAGIC, openssl::base64_encode(c(iv, mac, ct)))
}

store_open <- function(txt, key) {
  if (is.null(key)) stop("this record is encrypted: set AERAGUARD_DATA_KEY")
  b <- openssl::base64_decode(substring(txt, nchar(STORE_MAGIC) + 1))
  if (length(b) < 64) stop("encrypted record is truncated")
  iv <- b[1:16]; mac <- b[17:48]; ct <- b[49:length(b)]
  if (!identical(as.raw(openssl::sha256(c(iv, ct), key = as.raw(key$mac))), mac)) stop("encrypted record failed its integrity check (wrong key or changed file)")
  rawToChar(openssl::aes_cbc_decrypt(ct, as.raw(key$enc), iv))
}

store_text <- function(f) {
  txt <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  if (startsWith(txt, STORE_MAGIC)) store_open(txt, store_key()) else txt
}

store_read <- function(name, default = NULL, simplify = FALSE) {
  f <- store_path(name)
  if (!file.exists(f)) return(default)
  tryCatch(jsonlite::fromJSON(store_text(f), simplifyVector = simplify), error = function(e) {
    if (grepl("encrypted|AERAGUARD_DATA_KEY", conditionMessage(e))) warning(sprintf("store %s: %s", name, conditionMessage(e)))
    default })
}

store_write <- function(name, value) {
  dir.create(DATA_DIR, showWarnings = FALSE, recursive = TRUE)
  tmp <- paste0(store_path(name), ".tmp")
  txt <- jsonlite::toJSON(value, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
  key <- store_key()
  writeLines(if (is.null(key)) txt else store_seal(txt, key), tmp, useBytes = TRUE)
  file.rename(tmp, store_path(name))
  invisible(value)
}

load_plan <- function() normalise_plan(store_read("equipment_plan", default_plan()))
save_plan <- function(plan) store_write("equipment_plan", plan)

load_checklists <- function() {
  saved <- store_read("checklists", list())
  out <- list()
  for (id in names(DEFAULT_CHECKLISTS)) {
    out[[id]] <- saved[[id]] %||% lapply(seq_along(DEFAULT_CHECKLISTS[[id]]), function(i)
      list(id = paste0(id, "_", i), text = DEFAULT_CHECKLISTS[[id]][[i]], result = "open", by = "", at = "", note = ""))
  }
  out
}

checklist_df <- function(items) {
  if (length(items) == 0) return(data.frame())
  data.frame(id = vapply(items, `[[`, "", "id"), text = vapply(items, `[[`, "", "text"),
             result = vapply(items, `[[`, "", "result"), by = vapply(items, function(i) i$by %||% "", ""),
             at = vapply(items, function(i) i$at %||% "", ""), note = vapply(items, function(i) i$note %||% "", ""),
             stringsAsFactors = FALSE)
}

checklist_export_md <- function(title, items) {
  lines <- c(paste("#", title), "", paste("Exported", format(Sys.time(), "%Y-%m-%d %H:%M")), "")
  for (i in items) lines <- c(lines, sprintf("- [%s] %s%s%s", if (i$result == "pass") "x" else if (i$result == "fail") "!" else " ",
    i$text, if (nzchar(i$by %||% "")) paste0(" (", i$by, ", ", i$at, ")") else "", if (nzchar(i$note %||% "")) paste0(": ", i$note) else ""))
  paste(lines, collapse = "\n")
}

FLIGHT_PATTERNS <- data.frame(
  id = c("cross", "cross_high", "loiter", "drop", "cross_turn", "pair"),
  name = c("Wall crossing", "Wall crossing, high", "Loiter outside", "Crossing with drop", "Cross then turn", "Two drones crossing"),
  description = c("Climb to 1 m, fly 3 m forward over the wall line, hover, return, land.", "Same crossing at about 2 m.",
                  "A 1.5 m square before the wall line, twice.", "Cross, descend 50 cm over the target, wait 5 s, climb, return.",
                  "Cross, turn 45 degrees towards a \"wing\", continue, land there.", "Both drones fly the wall crossing, the second 2 s later."),
  stringsAsFactors = FALSE)

# Imported operator flight log -> truth rows. 1.8.0: AirData, Litchi, DatCon / CsvView and plain CSV
# (R/utils_flightlogs.R); the result carries attr "format" and "notes".
read_flight_log <- function(path, site, object_id = "flight") read_flight_log_any(path, site, object_id)
