# Loads the whole app (global.R) without the packages this test machine lacks, then builds the UI.
library <- function(package, ...) { p <- as.character(substitute(package)); if (requireNamespace(p, quietly = TRUE)) base::library(p, character.only = TRUE) else message("(stub) no package ", p) }
Sys.setenv(ATERA_SAVE_ROOT = file.path(tempdir(), "AteraHub"))
src_global <- readLines("global.R")
eval(parse(text = src_global), envir = globalenv())
