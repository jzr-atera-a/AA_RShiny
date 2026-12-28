# R/runner.R — runs a learner's Python or R code against a lab's tests (practice/runner.py, practice/runner_r.R).
# Lab spec: list(id, lang = "python" | "r", title, prompt, starter, solution, setup, tests = list(list(name, expr, tol, kind)), hints)

if (!nzchar(Sys.getenv("PYTHONIOENCODING"))) Sys.setenv(PYTHONIOENCODING = "utf-8")
if (!nzchar(Sys.getenv("PYTHONUTF8"))) Sys.setenv(PYTHONUTF8 = "1")

fix_utf8 <- function(x) {
  if (!length(x)) return(character(0))
  x <- as.character(x); bad <- !is.na(x) & !validUTF8(x)
  if (any(bad)) { y <- iconv(x[bad], if (.Platform$OS.type == "windows") "CP1252" else "latin1", "UTF-8", sub = ""); y[is.na(y)] <- ""; x[bad] <- y }
  x
}

.py <- new.env()
python_info <- function() {
  if (!is.null(.py$info)) return(.py$info)
  cands <- list(); env <- Sys.getenv("AF_PYTHON", Sys.getenv("DSA_PYTHON", ""))
  if (nzchar(env)) cands[[length(cands) + 1]] <- list(cmd = env, pre = character(0))
  for (nm in c("python3", "python")) { p <- Sys.which(nm); if (nzchar(p)) cands[[length(cands) + 1]] <- list(cmd = unname(p), pre = character(0)) }
  if (.Platform$OS.type == "windows" && nzchar(Sys.which("py"))) cands[[length(cands) + 1]] <- list(cmd = unname(Sys.which("py")), pre = "-3")
  info <- list(ok = FALSE, cmd = NA, pre = character(0), version = NA)
  for (c in cands) {
    out <- tryCatch(suppressWarnings(system2(c$cmd, c(c$pre, "-c", shQuote("import sys; print('%d.%d.%d' % sys.version_info[:3])")),
                                             stdout = TRUE, stderr = TRUE, timeout = 10)), error = function(e) NULL)
    v <- tryCatch(trimws(tail(fix_utf8(out), 1)), error = function(e) "")
    if (length(v) && isTRUE(grepl("^3\\.([89]|1[0-9])\\.", v))) { info <- list(ok = TRUE, cmd = c$cmd, pre = c$pre, version = v); break }
  }
  .py$info <- info; info
}
rscript_cmd <- function() file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")

run_lab <- function(lab, code, timeout_total = 25) {
  lang <- tolower(lab$lang %||% "python")
  job <- list(code = code, reference = lab$solution, setup = lab$setup %||% "", timeout = lab$timeout %||% 5,
              tests = lapply(lab$tests, function(t) list(name = t$name, expr = t$expr, tol = t$tol %||% 1e-6, kind = t$kind %||% "eq")))
  f <- tempfile(fileext = ".json"); on.exit(unlink(f), add = TRUE)
  writeLines(enc2utf8(as.character(jsonlite::toJSON(job, auto_unbox = TRUE, null = "null"))), f, useBytes = TRUE)
  t0 <- Sys.time()
  if (lang == "python") {
    info <- python_info()
    if (!info$ok) return(list(status = "setup_error", error = "Python 3.8 or newer was not found. Install it from python.org (tick 'Add to PATH' on Windows), or set AF_PYTHON to its full path, then restart the app."))
    out <- tryCatch(suppressWarnings(system2(info$cmd, c(info$pre, shQuote(file.path(APP_DIR, "practice", "runner.py")), shQuote(f)), stdout = TRUE, stderr = TRUE, timeout = timeout_total)),
                    error = function(e) structure(conditionMessage(e), status = 1))
  } else {
    out <- tryCatch(suppressWarnings(system2(rscript_cmd(), c("--vanilla", shQuote(file.path(APP_DIR, "practice", "runner_r.R")), shQuote(f)), stdout = TRUE, stderr = TRUE, timeout = timeout_total)),
                    error = function(e) structure(conditionMessage(e), status = 1))
  }
  out <- fix_utf8(out); wall <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  line <- grep("^@@RESULT ", out, value = TRUE)
  if (length(line)) { res <- jsonlite::fromJSON(sub("^@@RESULT ", "", line[length(line)]), simplifyVector = FALSE); res$wall <- wall; return(res) }
  if (wall >= timeout_total - 0.5) return(list(status = "timeout", error = sprintf("Stopped after %.0f seconds. Look for an infinite loop.", wall), wall = wall))
  list(status = "internal_error", error = paste(tail(out, 12), collapse = "\n"), wall = wall)
}

# Result panel: verdict, per-test cards, hint after a failure
lab_result_ui <- function(res, lab, attempts = 1) {
  if (is.null(res)) return(tags$div(class = "af-res-empty", "Run the tests to see the result here. Ctrl/Cmd + Enter runs them."))
  if (!identical(res$status, "ok")) {
    return(tags$div(class = "af-res af-res-bad",
      tags$div(class = "af-res-v", switch(res$status, compile_error = "Syntax error", runtime_error = "Your code stopped with an error",
                                          timeout = "Time limit exceeded", setup_error = "Set-up needed", "Internal error")),
      tags$pre(class = "af-res-err", paste0(res$error %||% "", if (!is.null(res$text)) paste0("\n  ", res$text) else "", if (!is.null(res$trace)) paste0("\n\n", res$trace) else "")),
      if (length(lab$hints)) callout(lab$hints[[1]], "tip")))
  }
  ok <- res$passed == res$total
  fails <- Filter(function(t) !isTRUE(t$passed), res$tests)
  hint_i <- min(length(lab$hints), max(1, attempts))
  tags$div(class = paste("af-res", if (ok) "af-res-ok" else "af-res-bad"),
    tags$div(class = "af-res-v", if (ok) sprintf("All %d tests passed", res$total) else sprintf("%d of %d tests passed", res$passed, res$total),
             tags$span(class = "af-res-t", sprintf("  \u00B7 %.1f s", res$wall %||% 0))),
    if (ok) callout(lab$takeaway %||% "Well done. Read the reference solution to compare approaches.", "ok"),
    tags$div(class = "af-tests", lapply(res$tests, function(t)
      tags$div(class = paste("af-test", if (isTRUE(t$passed)) "pass" else "fail"),
        tags$div(class = "af-test-h", if (isTRUE(t$passed)) "\u2713" else "\u2717", " ", t$name, if (!is.null(t$ms)) tags$span(class = "af-test-ms", sprintf("%.1f ms", t$ms))),
        tags$code(t$expr),
        if (!isTRUE(t$passed)) tags$div(class = "af-test-d",
          if (!is.null(t$error)) tags$div(tags$b("Error: "), t$error),
          if (!is.null(t$got)) tags$div(tags$b("Got: "), tags$code(t$got)),
          if (!is.null(t$expected)) tags$div(tags$b("Expected: "), tags$code(t$expected)))))),
    if (!ok && length(lab$hints)) callout(paste0("<b>Hint ", hint_i, " of ", length(lab$hints), ":</b> ", lab$hints[[hint_i]]), "tip"),
    if (nzchar(res$stdout %||% "")) tags$details(tags$summary("Printed output"), tags$pre(res$stdout)))
}
