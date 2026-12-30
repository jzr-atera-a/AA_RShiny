# tools/extract_worker.R - runs the extraction outside the app, so it keeps going while you use other tabs.
# Started by Herramientas > Extraer material; can also be run by hand from the app folder:
#   Rscript tools/extract_worker.R data/extracted/_index
# Free and offline: it reads only what is stored in the files (no OCR, no API, no internet).
args <- commandArgs(trailingOnly = TRUE)
dir <- if (length(args)) args[1] else "data/extracted/_index"
source("R/extract_engine.R")
res <- tryCatch(ext_run(dir), error = function(e) {
  ext_write_status(dir, state = "error", message = conditionMessage(e)); ext_log(dir, "ERROR ", conditionMessage(e)); "error" })
cat("extraction:", res, "\n")
