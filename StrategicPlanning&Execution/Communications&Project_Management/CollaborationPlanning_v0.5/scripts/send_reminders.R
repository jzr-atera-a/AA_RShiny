# Send the calendar reminders and chasers that are due today (Calendar > Follow-up does the same from the app).
# Run once a day from the app folder, e.g. Windows Task Scheduler:  Rscript scripts/send_reminders.R
# Email goes through Titan when TITAN_EMAIL / TITAN_PASSWORD (or authenticateT.R in the keys folder) are set,
# otherwise through the SMTP settings in .Renviron.
setwd(dirname(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE))))))
source("global.R")
if (!mail_ready()) stop("Email is not set up: set TITAN_EMAIL and TITAN_PASSWORD, or the SMTP_ variables.")
r <- send_event_reminders("scheduler")
cat(sprintf("Reminders: %d due, %d sent, %d failed\n", r$due, r$sent, r$failed))
