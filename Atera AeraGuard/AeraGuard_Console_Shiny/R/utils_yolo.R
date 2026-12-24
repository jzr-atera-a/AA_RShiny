# R/utils_yolo.R
# Bridge to the Python detector lab (python_backend/aeraguard_yolo.py):
# finds Python, runs short commands and waits for their JSON answer, starts
# long ones (synthetic data, training, evaluation, inference) as background
# jobs with a log and a progress file the console polls, and keeps the
# registers of datasets, trained models and evaluations in data/ai/.
# Same pattern as the Atera AV Suite's Python backend, without reticulate.

AI_BACKEND <- file.path("python_backend", "aeraguard_yolo.py")
# 1.8.0: the detector we deliver is torchvision (BSD-3-Clause); Ultralytics (AGPL-3.0) stays for research comparisons.
AI_DETECTOR <- file.path("python_backend", "aeraguard_detector.py")
AI_TV_ARCHS <- c("Faster R-CNN MobileNetV3 320 (fast)" = "fasterrcnn_mobilenet_v3_large_320_fpn",
                 "Faster R-CNN MobileNetV3 (small, far drones)" = "fasterrcnn_mobilenet_v3_large_fpn",
                 "SSDlite MobileNetV3 (fastest)" = "ssdlite320_mobilenet_v3_large")
# Which backend made a weights file: torchvision runs keep best.pt next to aeraguard_run.json with backend "torchvision".
ai_backend_of <- function(weights) {
  meta <- file.path(dirname(weights), "aeraguard_run.json")
  if (file.exists(meta) && identical(jsonlite::fromJSON(meta)$backend, "torchvision")) "torchvision" else "ultralytics"
}
ai_script_for <- function(weights) if (identical(ai_backend_of(weights), "torchvision")) AI_DETECTOR else AI_BACKEND

ai_dir <- function(...) {
  d <- file.path(DATA_DIR, "ai", ...)
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
  normalizePath(d, mustWork = FALSE)
}

# Python: config ai.python_path, then $AERAGUARD_PYTHON, then a venv next to
# the app, then python3 / python on the PATH.
# 1.9.1: on Windows, "python" on the PATH is often the Microsoft Store alias in ...\WindowsApps, a stub that prints
# "Python was not found; run without arguments to install from the Microsoft Store" and exits 9009. It is skipped;
# the usual install folders and the py launcher are searched instead. The path set in Connections > Settings comes
# first. Found paths are kept for the session of R.
.py_cache <- new.env()
.is_store_alias <- function(p) grepl("WindowsApps", p, ignore.case = TRUE)

python_candidates <- function(cfg = NULL) {
  win <- .Platform$OS.type == "windows"
  set <- c(cfg$ai$python_path %||% "", Sys.getenv("AERAGUARD_PYTHON", ""),
           if (exists("CONSOLE_CONFIG", envir = .GlobalEnv)) get("CONSOLE_CONFIG", envir = .GlobalEnv)$ai$python_path %||% "" else "",
           file.path("python_backend", ".venv", if (win) "Scripts/python.exe" else "bin/python"))
  found <- character()
  if (win) {
    roots <- c(file.path(Sys.getenv("LOCALAPPDATA"), "Programs", "Python"), Sys.getenv("ProgramFiles"), Sys.getenv("ProgramFiles(x86)"), "C:/")
    for (r in roots[nzchar(roots)]) {
      d <- tryCatch(list.dirs(r, recursive = FALSE), error = function(e) character())
      d <- d[grepl("^Python3[0-9]+", basename(d), ignore.case = TRUE)]
      ver <- suppressWarnings(as.integer(sub("^Python3([0-9]+).*$", "\\1", basename(d), ignore.case = TRUE)))
      d <- d[order(-ver)]
      found <- c(found, file.path(d, "python.exe"))
    }
    if (is.null(.py_cache$launcher)) {
      py <- Sys.which("py")
      .py_cache$launcher <- if (nzchar(py) && !.is_store_alias(py)) tryCatch(
        trimws(suppressWarnings(system2(py, c("-3", "-c", shQuote("import sys; print(sys.executable)")), stdout = TRUE, stderr = FALSE, timeout = 15))[1]),
        error = function(e) "") else ""
    }
    found <- c(found, .py_cache$launcher %||% "")
  }
  path <- unname(Sys.which(c("python3", "python")))
  c(set, found, path[!.is_store_alias(path)])
}

ai_python <- function(cfg = NULL) {
  # No normalizePath: a venv python is a symlink, and resolving it loses the venv.
  for (p in python_candidates(cfg)) if (!is.na(p) && nzchar(p) && !.is_store_alias(p) && file.exists(p)) return(path.expand(p))
  ""
}

# 1.9.1: text from Python as valid UTF-8. On Windows a child process may still write the ANSI code page (CP1252) in
# error messages; R 4.4 then stops in trimws / grepl with "input string is invalid UTF-8" and the session dies.
.utf8 <- function(x) {
  if (!length(x)) return(character())
  x <- as.character(x)
  y <- iconv(x, "UTF-8", "UTF-8", sub = NA)
  bad <- is.na(y) & !is.na(x)
  if (any(bad)) y[bad] <- iconv(x[bad], "CP1252", "UTF-8", sub = "?")
  bad <- is.na(y) & !is.na(x)
  if (any(bad)) y[bad] <- iconv(x[bad], "latin1", "UTF-8", sub = "?")
  y[is.na(y)] <- ""
  Encoding(y) <- "UTF-8"
  y
}

.last_json <- function(lines) {
  lines <- .utf8(lines)
  for (l in rev(lines)) {
    l <- trimws(l)
    if (!startsWith(l, "{")) next
    j <- tryCatch(jsonlite::fromJSON(l, simplifyVector = TRUE), error = function(e) NULL)
    if (!is.null(j)) return(j)
    # 1.9.2: text from another thread or stderr can land on the same line after the answer; cut at a closing brace
    ends <- rev(gregexpr("}", l, fixed = TRUE)[[1]])
    for (e in utils::head(ends[ends > 0], 40)) {
      j <- tryCatch(jsonlite::fromJSON(substr(l, 1, e), simplifyVector = TRUE), error = function(x) NULL)
      if (!is.null(j)) return(j)
    }
    return(NULL)
  }
  NULL
}

# Short command: waits, returns the backend's JSON answer as a list.
# 1.9.1: Python errors in plain words (which package is missing, Python not found) with where to fix them.
py_friendly_error <- function(err, py = "") {
  err <- .utf8(err %||% "")
  m <- regmatches(err, regexec("No module named '([A-Za-z0-9_.]+)'", err))[[1]]
  if (length(m) == 2) {
    pkg <- sub("\\..*$", "", m[2])
    pip <- c(sklearn = "scikit-learn", cv2 = "opencv-python-headless", yaml = "pyyaml", google = "protobuf", grpc_tools = "grpcio-tools")[pkg]
    return(sprintf("The Python package '%s' is not installed in %s. Install the lab packages (Connections > Settings > Python shows the commands): pip install %s",
                   pkg, if (nzchar(py)) py else "the Python in use", if (is.na(pip)) pkg else pip))
  }
  if (grepl("9009|Microsoft Store|no se encontr|was not found|not recognized", err, ignore.case = TRUE))
    return("Python was not found (Windows ran its Microsoft Store shortcut). Set the path to python.exe in Connections > Settings > Python, or press Find Python there.")
  err
}

# Never throws: any failure comes back as list(ok = FALSE, error = ...), so a button cannot end the session.
ai_run <- function(args, cfg = NULL, timeout = 120, script = AI_BACKEND) {
  tryCatch({
    py <- ai_python(cfg)
    if (!nzchar(py)) return(list(ok = FALSE, error = "Python not found. Set ai.python_path in config/console_config.yml or AERAGUARD_PYTHON."))
    res <- tryCatch(suppressWarnings(system2(py, c(shQuote(script), args), stdout = TRUE, stderr = TRUE, timeout = timeout)),
                    error = function(e) paste0('{"ok": false, "error": "', gsub('"', "'", conditionMessage(e)), '"}'))
    res <- .utf8(res)
    j <- .last_json(res)
    if (is.null(j)) {
      st <- attr(res, "status")
      msg <- paste(utils::tail(res[nzchar(trimws(res))], 6), collapse = "\n")
      list(ok = FALSE, error = py_friendly_error(if (nzchar(msg)) msg else sprintf("Python ended with no answer (exit %s, timeout %d s)", st %||% "?", timeout), py))
    } else { if (!isTRUE(j$ok) && !is.null(j$error)) j$error <- py_friendly_error(j$error, py); j }
  }, error = function(e) list(ok = FALSE, error = .utf8(conditionMessage(e))))
}

# 1.9.1: the Python check for the connection light runs in the background (importing torch can take tens of seconds
# on Windows, and a blocking call freezes every browser session). NULL while it runs; the answer is kept 30 minutes.
ai_check_cached <- function(cfg = NULL, max_age_s = 1800) {
  f <- file.path(ai_dir(), "python_check.json"); tmp <- paste0(f, ".out")
  if (file.exists(f) && difftime(Sys.time(), file.mtime(f), units = "secs") < max_age_s) {
    r <- tryCatch(jsonlite::fromJSON(f), error = function(e) NULL); if (!is.null(r)) return(r)
  }
  if (file.exists(tmp)) {
    j <- .last_json(tryCatch(suppressWarnings(readLines(tmp, warn = FALSE)), error = function(e) character()))
    if (!is.null(j)) { j$python_found <- TRUE; store_write_path(f, j); suppressWarnings(unlink(tmp)); return(j) }
    if (difftime(Sys.time(), file.mtime(tmp), units = "secs") < 180) return(NULL)      # still running
    unlink(tmp)
    return(list(python_found = TRUE, ok = FALSE, error = "The Python check did not answer in 3 minutes"))
  }
  py <- ai_python(cfg)
  if (!nzchar(py)) return(list(python_found = FALSE))
  writeLines("", tmp)
  system2(py, c(shQuote(AI_BACKEND), "check"), stdout = tmp, stderr = paste0(tmp, ".err"), wait = FALSE)
  NULL
}

ai_check <- function(cfg = NULL) {
  r <- ai_run("check", cfg, timeout = 90)
  r$python_found <- nzchar(ai_python(cfg))
  r
}

# ---- background jobs ------------------------------------------------------

jobs_path <- function() file.path(ai_dir(), "jobs.json")
ai_jobs <- function() store_read_path(jobs_path(), list())
store_read_path <- function(p, default) if (file.exists(p)) tryCatch(suppressWarnings(jsonlite::fromJSON(p, simplifyVector = FALSE)), error = function(e) default) else default
store_write_path <- function(p, v) { writeLines(jsonlite::toJSON(v, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA), p); invisible(v) }

# Starts a long command. kind: synth | train | evaluate | predict | import | export.
ai_start_job <- function(kind, args, cfg = NULL, label = kind, progress_file = NULL, meta = list(), script = AI_BACKEND, register = TRUE) {
  py <- ai_python(cfg)
  if (!nzchar(py)) return(list(ok = FALSE, error = "Python not found"))
  id <- paste0(kind, "_", format(Sys.time(), "%Y%m%d_%H%M%S"), "_", sprintf("%04d", sample.int(9999, 1)))
  log <- file.path(ai_dir("logs"), paste0(id, ".log"))
  # Wrap so the exit code lands in the log (portable: no shell tricks).
  wrapper <- file.path(ai_dir("logs"), paste0(id, ".R"))
  writeLines(c(sprintf("res <- system2(%s, %s, stdout = %s, stderr = %s)", deparse(py), paste(deparse(c(script, args)), collapse = ""),
                       deparse(log), deparse(log)),
               sprintf("cat(sprintf('\\n{\"exit_code\": %%d}\\n', res), file = %s, append = TRUE)", deparse(log))), wrapper)
  rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  system2(rscript, shQuote(wrapper), wait = FALSE, stdout = FALSE, stderr = FALSE)
  job <- c(list(id = id, kind = kind, label = label, started = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), log = log,
                progress = progress_file %||% "", args = as.list(args), state = "running"), meta)
  if (register) { jobs <- ai_jobs(); jobs[[length(jobs) + 1]] <- job; store_write_path(jobs_path(), jobs) }
  list(ok = TRUE, job = job)
}

# 1.9.1: runs a Python command in the background and calls done(result) when it answers, so the console keeps
# drawing for everyone meanwhile (a synchronous call froze every tab and every browser until Python finished).
# The result has the same form as ai_run(): the command's JSON answer, or list(ok = FALSE, error = ...).
py_run_async <- function(args, done, cfg = NULL, timeout = 300, script = AI_BACKEND, message = "Working",
                         session = shiny::getDefaultReactiveDomain()) {
  j <- tryCatch(ai_start_job("bg", args, cfg, label = message, script = script, register = FALSE), error = function(e) list(ok = FALSE, error = conditionMessage(e)))
  finish <- function(r) {
    if (!is.null(session)) try(shiny::removeNotification(nid, session = session), silent = TRUE)
    shiny::withReactiveDomain(session, tryCatch(shiny::isolate(done(r)), error = function(e) .ag_observer_error(e, message)))
  }
  nid <- paste0("pybg_", sample.int(1e8, 1))
  if (!isTRUE(j$ok)) { finish(list(ok = FALSE, error = j$error %||% "Could not start Python")); return(invisible(NULL)) }
  if (!is.null(session)) shiny::showNotification(tagList(icon("spinner", class = "fa-spin"), " ", message, "..."), id = nid,
                                                 duration = NULL, closeButton = FALSE, type = "message", session = session)
  t0 <- Sys.time()
  poll <- function() {
    if (!is.null(session) && isTRUE(session$isClosed())) return(invisible())
    st <- tryCatch(ai_job_status(j$job), error = function(e) list(state = "failed", tail = conditionMessage(e)))
    if (identical(st$state, "running")) {
      if (difftime(Sys.time(), t0, units = "secs") > timeout) return(finish(list(ok = FALSE, error = sprintf("No answer after %d s", timeout))))
      return(later::later(poll, 0.5))
    }
    r <- st$answer %||% list(ok = FALSE, error = paste(utils::tail(st$tail[nzchar(st$tail)], 6), collapse = "\n"))
    if (identical(st$state, "failed") && isTRUE(r$ok)) r$ok <- FALSE
    if (!isTRUE(r$ok)) r$error <- py_friendly_error(r$error %||% "", ai_python(cfg))
    finish(r)
  }
  later::later(poll, 0.5)
  invisible(j$job)
}

# Reads a job's state from its log and progress file.
ai_job_status <- function(job) {
  # 1.9.2: on Windows the log can be locked while Python writes to it ("cannot open file ... Permission denied"):
  # that read is skipped quietly and the job is still running; the next poll reads it.
  lines <- if (file.exists(job$log)) tryCatch(suppressWarnings(readLines(job$log, warn = FALSE)), error = function(e) NULL) else character()
  if (is.null(lines)) return(list(state = "running", exit = NULL, answer = NULL, progress = NULL, tail = character(), locked = TRUE))
  lines <- .utf8(lines)
  exit <- NULL
  for (l in rev(lines)) if (grepl('"exit_code"', l, fixed = TRUE)) { exit <- jsonlite::fromJSON(l)$exit_code; break }
  answer <- .last_json(Filter(function(l) !grepl('"exit_code"', l, fixed = TRUE), lines))
  prog <- if (nzchar(job$progress %||% "") && file.exists(job$progress)) tryCatch(suppressWarnings(jsonlite::fromJSON(job$progress)), error = function(e) NULL) else NULL
  state <- if (is.null(exit)) "running" else if (exit == 0 && isTRUE(answer$ok %||% TRUE)) "done" else "failed"
  list(state = state, exit = exit, answer = answer, progress = prog, tail = utils::tail(lines, 12))
}

ai_stop_job <- function(job) {
  st <- ai_job_status(job)
  pid <- st$progress$pid %||% NULL
  if (!is.null(pid)) try(tools::pskill(as.integer(pid)), silent = TRUE)
  invisible(!is.null(pid))
}

# ---- datasets ---------------------------------------------------------------

ai_datasets <- function() {
  root <- ai_dir("datasets")
  ds <- list.dirs(root, recursive = FALSE)
  Filter(Negate(is.null), lapply(ds, function(d) {
    m <- file.path(d, "manifest.csv")
    if (!file.exists(m)) return(NULL)
    list(name = basename(d), root = d, manifest = m)
  }))
}

ai_manifest <- function(root) {
  f <- file.path(root, "manifest.csv")
  if (!file.exists(f)) return(data.frame())
  utils::read.csv(f, stringsAsFactors = FALSE, colClasses = "character")
}

ai_dataset_summary <- function(root) {
  m <- ai_manifest(root)
  if (nrow(m) == 0) return(list(images = 0))
  list(images = nrow(m), labelled = sum(m$object != "unlabelled"), drone = sum(grepl("drone|multirotor|fixed_wing|hybrid_vtol", m$object)), bird = sum(grepl("bird", m$object)),
       multirotor = sum(grepl("multirotor|drone", m$object)), fixed_wing = sum(grepl("fixed_wing", m$object)), hybrid_vtol = sum(grepl("hybrid_vtol", m$object)),
       payload = sum(grepl("payload", m$object)), legacy = ai_dataset_is_legacy(root), classes = ai_dataset_classes(root),
       by_modality = table(m$modality), by_lighting = table(m$lighting), by_source = table(sub(":.*$", "", m$source)),
       by_split = table(ifelse(m$split == "", "not split", m$split)), has_yaml = file.exists(file.path(root, "data.yaml")))
}

# YOLO label file <-> data.frame of boxes (pixels).
read_labels <- function(root, id, w, h) {
  f <- file.path(root, "labels", paste0(id, ".txt"))
  if (!file.exists(f) || file.info(f)$size == 0) return(data.frame(cls = integer(), x0 = numeric(), y0 = numeric(), x1 = numeric(), y1 = numeric()))
  d <- utils::read.table(f, col.names = c("cls", "cx", "cy", "bw", "bh"))
  data.frame(cls = as.integer(d$cls), x0 = (d$cx - d$bw / 2) * w, y0 = (d$cy - d$bh / 2) * h, x1 = (d$cx + d$bw / 2) * w, y1 = (d$cy + d$bh / 2) * h)
}

write_labels <- function(root, id, boxes, w, h) {
  f <- file.path(root, "labels", paste0(id, ".txt"))
  if (nrow(boxes) == 0) { writeLines(character(), f); return(invisible()) }
  cx <- (boxes$x0 + boxes$x1) / 2 / w; cy <- (boxes$y0 + boxes$y1) / 2 / h
  bw <- abs(boxes$x1 - boxes$x0) / w; bh <- abs(boxes$y1 - boxes$y0) / h
  writeLines(sprintf("%d %.6f %.6f %.6f %.6f", boxes$cls, cx, cy, bw, bh), f)
}

# Updates manifest fields for one image (object after labelling, conditions).
update_manifest_row <- function(root, id, fields) {
  m <- ai_manifest(root); i <- match(id, m$id)
  if (is.na(i)) return(invisible(FALSE))
  for (k in names(fields)) m[i, k] <- as.character(fields[[k]])
  utils::write.csv(m, file.path(root, "manifest.csv"), row.names = FALSE, quote = TRUE)
  invisible(TRUE)
}

# ---- models and evaluations ----------------------------------------------------

ai_models <- function() {
  runs <- list.dirs(ai_dir("runs"), recursive = FALSE)
  out <- lapply(runs, function(r) {
    meta <- store_read_path(file.path(r, "aeraguard_run.json"), list())
    tv <- identical(meta$backend, "torchvision")
    best <- if (tv) file.path(r, "best.pt") else file.path(r, "weights", "best.pt")
    res <- file.path(r, "results.csv")
    last <- if (file.exists(res)) { x <- utils::read.csv(res, check.names = FALSE); x[nrow(x), , drop = FALSE] } else NULL
    data.frame(name = basename(r), weights = if (file.exists(best)) best else NA_character_, dataset = meta$dataset %||% "",
               base = meta$base %||% "", epochs = if (is.null(last)) NA else last$epoch,
               map50 = if (is.null(last)) NA else (if (tv) last[["map50"]] else last[["metrics/mAP50(B)"]]) %||% NA,
               created = format(file.info(r)$mtime, "%Y-%m-%d %H:%M"),
               licence = if (tv) "BSD-3-Clause (torchvision): can ship" else "AGPL-3.0 (Ultralytics): research only", stringsAsFactors = FALSE)
  })
  if (length(out) == 0) return(data.frame(name = character(), weights = character(), dataset = character(), base = character(),
                                          epochs = numeric(), map50 = numeric(), created = character(), licence = character()))
  do.call(rbind, out)
}

ai_results_curve <- function(run_name) {
  f <- file.path(ai_dir("runs"), run_name, "results.csv")
  if (!file.exists(f)) return(NULL)
  d <- utils::read.csv(f, check.names = FALSE)
  names(d) <- trimws(names(d))
  d
}

# Every evaluation CSV written by the backend, as model_evaluations rows.
ai_evaluations <- function() {
  files <- list.files(ai_dir("evaluations"), pattern = "\\.csv$", full.names = TRUE)
  if (length(files) == 0) return(data.frame())
  do.call(rbind, lapply(files, function(f) {
    d <- utils::read.csv(f, stringsAsFactors = FALSE)
    if (nrow(d) == 0) return(NULL)
    meta <- sub("\\.csv$", "", basename(f)); parts <- strsplit(meta, "__", fixed = TRUE)[[1]]
    data.frame(evaluated_at = format(file.info(f)$mtime, "%Y-%m-%d %H:%M"), model_version = parts[1], dataset = parts[2] %||% "",
               split = d$split, condition = d$condition, value = d$value, condition_label = ifelse(d$condition == "all", "all", paste0(d$condition, ": ", d$value)),
               precision = d$precision, recall = d$recall, map50 = d$map50, map50_95 = d$map50_95, images = d$images, stringsAsFactors = FALSE)
  }))
}

# Rows for BigQuery model_evaluations (schema in config/bigquery_schema.json).
bq_rows_model_evaluations <- function(ev) {
  if (nrow(ev) == 0) return(data.frame())
  data.frame(evaluated_at = as.POSIXct(ev$evaluated_at, tz = "UTC"), model_version = ev$model_version, dataset = ev$dataset,
             condition = ev$condition_label, precision = ev$precision, recall = ev$recall, map50 = ev$map50, images = as.integer(ev$images),
             notes = paste("split", ev$split, "mAP50-95", ev$map50_95))
}

PUBLIC_DATASETS <- NULL
public_datasets <- function() {
  if (is.null(PUBLIC_DATASETS)) PUBLIC_DATASETS <<- yaml::yaml.load(paste(readLines(file.path("config", "datasets_public.yml"), encoding = "UTF-8", warn = FALSE), collapse = "\n"))$datasets
  PUBLIC_DATASETS
}

# ---- shared UI helpers for the AI tabs --------------------------------------

dataset_choices <- function() { d <- ai_datasets(); if (length(d) == 0) c("(none yet)" = "") else setNames(vapply(d, `[[`, "", "root"), vapply(d, `[[`, "", "name")) }
model_choices <- function(cfg = NULL) {
  m <- ai_models(); m <- m[!is.na(m$weights), ]
  base <- cfg$ai$base_model %||% "yolo11n.pt"
  trained <- if (nrow(m) == 0) character() else setNames(m$weights, paste0(m$name, " (", ifelse(grepl("^BSD", m$licence), "torchvision", "Ultralytics, research only"),
                                                                            ", mAP50 ", ifelse(is.na(m$map50), "-", sprintf("%.2f", as.numeric(m$map50))), ")"))
  c(trained, setNames(base, paste(base, "(pretrained COCO, downloads on first use)")))
}

# A polled view of a job: returns a reactive with its status.
job_watcher <- function(job_rv, interval_ms = 1500) {
  reactive({
    j <- job_rv(); if (is.null(j)) return(NULL)
    st <- ai_job_status(j)
    if (st$state == "running") invalidateLater(interval_ms)
    st
  })
}

job_status_ui <- function(st, label, show_answer = TRUE) {
  if (is.null(st)) return(NULL)
  tone <- switch(st$state, running = "warn", done = "ok", "error")
  p0 <- st$progress
  pct <- if (!is.null(p0$epoch) && !is.null(p0$epochs) && p0$epochs > 0) round(100 * p0$epoch / p0$epochs)
         else if (!is.null(p0$done) && !is.null(p0$total) && p0$total > 0) round(100 * p0$done / p0$total) else NA
  tagList(div(status_pill(paste(label, st$state), tone), if (!is.na(pct)) span(sprintf(" %d%%", pct))),
          if (!is.na(pct)) div(class = "ag-bar", div(style = sprintf("width:%d%%", pct))),
          if (st$state == "failed") {
            raw <- paste(st$tail, collapse = "\n"); nice <- py_friendly_error(raw)
            tagList(if (!identical(nice, raw)) div(class = "ag-item-sub", style = "color:#C0392B;font-weight:600;margin:6px 0;", nice),
                    tags$pre(style = "max-height:180px;overflow:auto;font-size:11px;", raw)) },
          if (show_answer && st$state == "done" && !is.null(st$answer)) tags$pre(style = "font-size:11px;", jsonlite::toJSON(st$answer, auto_unbox = TRUE, pretty = TRUE)))
}


# 1.8.0 detector classes (python_backend/aeraguard_classes.py). A dataset without classes.json is a pre-1.8.0 one.
AI_CLASSES <- c("multirotor", "fixed_wing", "hybrid_vtol", "bird", "payload")
AI_CLASSES_LEGACY <- c("drone", "bird")
AI_CLASS_LABELS <- c(multirotor = "Multirotor", fixed_wing = "Fixed-wing", hybrid_vtol = "Hybrid VTOL", bird = "Bird", payload = "Payload", drone = "Drone")
AI_CLASS_COLOURS <- c(multirotor = "#C0392B", fixed_wing = "#1F618D", hybrid_vtol = "#D68910", bird = "#1E9E62", payload = "#8E44AD", drone = "#C0392B")
ai_dataset_classes <- function(root) {
  f <- file.path(root, "classes.json")
  if (file.exists(f)) unlist(jsonlite::fromJSON(f)$names) else AI_CLASSES_LEGACY
}
ai_dataset_is_legacy <- function(root) dir.exists(root) && file.exists(file.path(root, "manifest.csv")) && !file.exists(file.path(root, "classes.json"))
