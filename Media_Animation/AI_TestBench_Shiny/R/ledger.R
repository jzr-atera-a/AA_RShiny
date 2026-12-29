# R/ledger.R
# ------------------------------------------------------------------
# Every paid call is logged here (time, provider, cost estimate, latency, status).
# The budget guard refuses a call before it is sent if spend plus money reserved by
# queued background jobs plus this call would exceed the session cap.
# ------------------------------------------------------------------

ledger_empty <- function() {
  data.frame(time = as.POSIXct(character()), provider = character(), model = character(),
             kind = character(), units = numeric(), cost_usd = numeric(),
             latency_s = numeric(), status = character(), credits = numeric(),
             credit_unit = character(), stringsAsFactors = FALSE)
}

ledger_add <- function(ledger, provider, model, kind, units, cost_usd, latency_s, status,
                       credits = 0, credit_unit = "") {
  row <- data.frame(time = Sys.time(), provider = provider, model = model, kind = kind,
                    units = as.numeric(units), cost_usd = as.numeric(cost_usd),
                    latency_s = as.numeric(latency_s), status = status,
                    credits = as.numeric(credits %||% 0), credit_unit = as.character(credit_unit %||% ""),
                    stringsAsFactors = FALSE)
  for (col in setdiff(names(row), names(ledger))) ledger[[col]] <- if (is.numeric(row[[col]])) numeric(nrow(ledger)) else character(nrow(ledger))
  rbind(ledger, row[, names(ledger)])
}

spent_total <- function(ledger) sum(ledger$cost_usd, na.rm = TRUE)

budget_problem <- function(st, est_usd) {
  spent <- spent_total(isolate(st$ledger))
  reserved <- reserved_total(isolate(st$jobs %||% list()))
  cap <- isolate(st$budget)
  if (spent + reserved + est_usd > cap + 1e-9) {
    sprintf("Budget cap reached: spent $%.3f, reserved $%.3f, this call is about $%.3f, cap is $%.2f. Raise the cap in Settings to continue.",
            spent, reserved, est_usd, cap)
  } else NULL
}

# Synchronous guarded call (used for Claude chat, which is quick).
# fn() returns list(value = <result>, cost = <optional actual cost in USD>).
run_paid_call <- function(st, provider, model, kind, units, est_usd, fn, credit_unit = "tokens") {
  problem <- budget_problem(st, est_usd)
  if (!is.null(problem)) return(list(ok = FALSE, value = NULL, msg = problem))
  t0 <- Sys.time()
  out <- tryCatch({
    res <- fn()
    list(ok = TRUE, value = res$value, cost = res$cost %||% est_usd, credits = res$credits %||% 0, msg = "")
  }, error = function(e) list(ok = FALSE, value = NULL, cost = 0, credits = 0, msg = conditionMessage(e)))
  latency <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  st$ledger <- ledger_add(isolate(st$ledger), provider, model, kind, units,
                          if (out$ok) out$cost else 0, latency, if (out$ok) "ok" else "error",
                          credits = out$credits, credit_unit = credit_unit)
  out
}

save_output <- function(bytes, prefix, ext) {
  path <- new_output_path(prefix, ext)
  writeBin(bytes, path)
  path
}
