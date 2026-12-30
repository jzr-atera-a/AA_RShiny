# 1.4.83: the "your email is not set" warning above every CollaborationPlanning screen (R/suite_cp5.R cp5_who_server).
# Run: Rscript tests/hub/test_cp5_who.R   (loads only shiny and that function, so it takes seconds)
library(shiny)
CP5_DEFAULT_OWNER <- "owner@atera-analytics.co.uk"
src <- readLines("R/suite_cp5.R"); i <- grep("^cp5_who_server <- function", src); j <- grep("^cp5_server <- function", src) - 1
eval(parse(text = src[i:j]))
shown <- function(u) { r <- NA; testServer(cp5_who_server, args = list(ctx = list(user = function() u)), {
  session$flushReact(); h <- output$cp5_who; r <<- !is.null(h) && grepl("Your email is not set", h$html) }); r }
stopifnot(isTRUE(shown(CP5_DEFAULT_OWNER)), isFALSE(shown("me@atera-analytics.co.uk")))
cat("test_cp5_who: passed (warning shown for the default address only)\n")
