# JBS MBA - R code-lab runner (ported from the TEC IMT app) (from AgentForge Academy).  Usage: Rscript runner_r.R <job.json>
# Same job format as runner.py: each test expression is evaluated with the reference solution (expected) and with the
# learner's code (got) and compared with all.equal(tolerance). Prints one line "@@RESULT <json>".
args <- commandArgs(TRUE)
`%||%` <- function(a, b) if (is.null(a)) b else a
job <- jsonlite::fromJSON(args[1], simplifyVector = FALSE)
out <- list(status = "ok", tests = list(), stdout = "", passed = 0L, total = length(job$tests))
show <- function(v) { s <- tryCatch(paste(utils::capture.output(dput(v)), collapse = " "), error = function(e) "<value>"); if (nchar(s) > 300) paste0(substr(s, 1, 300), "...") else s }
emit <- function() { cat("@@RESULT ", jsonlite::toJSON(out, auto_unbox = TRUE, null = "null", digits = NA), "\n", sep = ""); quit(save = "no", status = 0) }
ref <- new.env(parent = globalenv()); usr <- new.env(parent = globalenv())
r <- tryCatch({ eval(parse(text = paste(job$setup %||% "", job$reference, sep = "\n")), envir = ref); NULL }, error = function(e) conditionMessage(e))
if (!is.null(r)) { out$status <- "internal_error"; out$error <- paste("The reference solution failed:", r); emit() }
parsed <- tryCatch(parse(text = job$code %||% ""), error = function(e) e)
if (inherits(parsed, "error")) { out$status <- "compile_error"; out$error <- conditionMessage(parsed); emit() }
lim <- as.numeric(job$timeout %||% 5)
capt <- character(0)
r <- tryCatch({ capt <- utils::capture.output({ eval(parse(text = job$setup %||% ""), envir = usr); setTimeLimit(elapsed = lim); eval(parsed, envir = usr); setTimeLimit(elapsed = Inf) }); NULL },
              error = function(e) { setTimeLimit(elapsed = Inf); conditionMessage(e) })
if (!is.null(r)) { out$status <- "runtime_error"; out$error <- r; out$stdout <- paste(capt, collapse = "\n"); emit() }
for (t in job$tests) {
  tol <- as.numeric(t$tol %||% 1e-6); kind <- t$kind %||% "eq"; rec <- list(name = t$name, expr = t$expr)
  ex <- if (kind == "true") TRUE else tryCatch(eval(parse(text = t$expr), envir = ref), error = function(e) structure(conditionMessage(e), class = "ref_error"))
  if (inherits(ex, "ref_error")) { rec$passed <- FALSE; rec$error <- paste("reference failed:", ex); out$tests[[length(out$tests) + 1]] <- rec; next }
  t0 <- proc.time()[["elapsed"]]
  got <- tryCatch({ setTimeLimit(elapsed = lim); v <- NULL; capt <- c(capt, utils::capture.output(v <- eval(parse(text = t$expr), envir = usr))); setTimeLimit(elapsed = Inf); list(v = v) },
                  error = function(e) { setTimeLimit(elapsed = Inf); structure(conditionMessage(e), class = "usr_error") })
  rec$ms <- round(1000 * (proc.time()[["elapsed"]] - t0), 2)
  if (inherits(got, "usr_error")) { rec$passed <- FALSE; rec$error <- as.character(got); rec$expected <- show(ex) }
  else {
    g <- got$v
    ok <- if (kind == "true") isTRUE(g) else isTRUE(all.equal(g, ex, tolerance = tol, check.attributes = FALSE)) || identical(g, ex)
    rec$passed <- ok; rec$got <- show(g); rec$expected <- show(ex)
  }
  if (isTRUE(rec$passed)) out$passed <- out$passed + 1L
  out$tests[[length(out$tests) + 1]] <- rec
}
out$stdout <- paste(utils::tail(capt, 60), collapse = "\n")
emit()
