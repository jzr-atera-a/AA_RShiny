# Send the weekly digest to everyone. Run from the app folder, for example each Monday with
# Windows Task Scheduler:  Rscript scripts/send_digest.R   (needs the same .Renviron as the app)
setwd(dirname(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE))))))
source("global.R")
r <- send_all_digests()
cat(sprintf("Digest: sent %d, nothing to send %d, failed %d\n", r$sent, r$skipped, r$failed))
