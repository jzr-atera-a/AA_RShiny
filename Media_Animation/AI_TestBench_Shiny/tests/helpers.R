# tests/helpers.R - shared by all test scripts. Run tests from the project folder.
if (!file.exists("global.R") && file.exists("../global.R")) setwd("..")
suppressMessages(source("global.R"))
library(shiny)

.pass <- 0L; .fail <- 0L
check <- function(label, ok) {
  if (isTRUE(ok)) { .pass <<- .pass + 1L; cat("  pass:", label, "\n") }
  else { .fail <<- .fail + 1L; cat("  FAIL:", label, "\n") }
}
section <- function(x) cat("\n[", x, "]\n", sep = "")
finish <- function() {
  cat(sprintf("\nResult: %d passed, %d failed\n", .pass, .fail))
  if (.fail > 0) quit(status = 1)
}
errmsg <- function(expr) tryCatch({ force(expr); "" }, error = conditionMessage)

make_state <- function(budget = 5, keys = list(anthropic = "a", openai = "o", gemini = "g", fal = "f", elevenlabs = "e")) {
  st <- new_state()
  isolate({ st$keys <- keys; st$budget <- budget; st$confirm_over <- Inf })
  st
}

# Text of a rendered output (renderText gives a string, renderUI a list with $html)
otext <- function(x) if (is.list(x)) as.character(x$html) else as.character(x)
