# Runs every code lab's reference solution through the runner: all tests must pass with the solution as the learner's code.
suppressMessages({ library(shiny); library(jsonlite) })
`%||%` <- function(a, b) if (is.null(a)) b else a
md_inline <- function(x) x
source("R/learn.R")
bad <- 0; n <- 0
for (f in list.files("data/units", pattern = "[.]json$", full.names = TRUE)) {
  u <- read_json(f, simplifyVector = FALSE)
  for (t in u$tabs) if (identical(t$kind, "codelab")) for (l in t$labs) {
    n <- n + 1; r <- run_lab(l, l$solution)
    if (!identical(r$status, "ok") || r$passed != r$total) { bad <- bad + 1; cat("FAIL", u$course, l$id, r$status, r$error %||% "", "\n") }
    # the starter must not pass already
    s <- run_lab(l, l$starter); if (identical(s$status, "ok") && s$passed == s$total) cat("WARN starter passes", u$course, l$id, "\n")
  }
}
cat(sprintf("%d labs checked, %d failing\n", n, bad)); if (bad) quit(status = 1)
