# Check every watch-list item that is due, with Claude web search. Run weekly from the app folder:
#   Rscript scripts/check_watch_list.R      (needs ANTHROPIC_API_KEY in .Renviron)
setwd(dirname(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE))))))
source("global.R")
source("modules/Technology/watch_list.R")
w <- store_read("watch", fresh = TRUE); w <- w[toupper(w$active) == "TRUE", , drop = FALSE]
due <- w[!nzchar(w$last_checked) | as.Date(substr(w$last_checked, 1, 10)) + num0(w$frequency_days) <= Sys.Date(), , drop = FALSE]
for (i in seq_len(nrow(due))) tryCatch({ watch_check(due[i, ], "scheduled"); cat("checked:", due$item[i], "\n") },
                                       error = function(e) cat("failed:", due$item[i], conditionMessage(e), "\n"))
