# tools/make_share_build.R - builds the version of the app that can be sent to Michael, Vidina or CoreX.
# Run from the app folder:  Rscript tools/make_share_build.R  [output folder, default ../share_build]
# It copies the app, then removes everything internal to Atera:
#   - the modules/Atera Internal folder (commercial pages, reply to Mila, contract review) and its registry entries
#   - the draft reply to Mila in R/utils_corex.R
#   - internal lines in the README and the App guide
# and finally runs tests/validate.R on the copy. Nothing in the original folder is changed.

args <- commandArgs(trailingOnly = TRUE)
out_root <- if (length(args)) args[1] else file.path("..", "share_build")
src <- normalizePath(".")
dest <- file.path(out_root, basename(src))
if (dir.exists(dest)) unlink(dest, recursive = TRUE)
dir.create(out_root, showWarnings = FALSE, recursive = TRUE)
file.copy(src, out_root, recursive = TRUE)
unlink(file.path(dest, "tools"), recursive = TRUE)
unlink(file.path(dest, "modules", "Atera Internal"), recursive = TRUE)
unlink(file.path(dest, "modules", "API Configuration"), recursive = TRUE)   # switched off; only used by the internal reply page

edit <- function(f, fun) { p <- file.path(dest, f); x <- readLines(p, warn = FALSE, encoding = "UTF-8"); writeLines(fun(x), p, useBytes = TRUE) }

# registry: drop the internal group and module entries, and the header comment
edit("modules/_module_registry.yml", function(x) {
  x <- x[!grepl("atera_engagement|reply_to_mila|contract_review|claude_api_config", x)]
  for (gid in c("atera", "api_config")) {
    g <- grep(paste0("^  - id: ", gid, "$"), x)
    if (length(g)) { e <- g + 1; while (e <= length(x) && !grepl("^  - id:|^[a-z]", x[e])) e <- e + 1; x <- x[-(g:(e - 1))] }
  }
  x[!grepl("Atera Internal|DISABLED by default|Set enabled: true to see it|app can be shown to", x)]
})

# the draft reply to Mila
edit("R/utils_corex.R", function(x) {
  s <- grep("^MILA_REPLY <- paste\\(", x)
  if (length(s)) { e <- s; depth <- 0
    repeat { depth <- depth + lengths(regmatches(x[e], gregexpr("\\(", x[e]))) - lengths(regmatches(x[e], gregexpr("\\)", x[e]))); if (depth <= 0) break; e <- e + 1 }
    x <- c(x[seq_len(s - 1)], "MILA_REPLY <- \"\"", x[-seq_len(e)]) }
  x <- x[!grepl("DRAFT REPLY TO MILA", x)]
  sub("to Mila, and the Harvard", "and the Harvard", x, fixed = TRUE)
})

# README and App guide
edit("README.md", function(x) x[!grepl("Contract review \\(internal|^\\| Atera Internal|share\\*\\* build|full build keeps it", x)])
edit("modules/Resources/app_guide/ui.R", function(x) {
  i <- grep("The 'Atera Internal' group", x)
  if (length(i)) { x[i] <- '          p(style = "font-size:12.5px;", "Run ", tags$code("Rscript tests/validate.R"), " before sending the app: it checks every page, diagram and label.")),'
                   x <- x[-((i + 1):(i + 2))] }
  j <- grep("The CoreX app has no AI agent", x)
  if (length(j)) x[j] <- '          p(style = "font-size:12.5px;", "The CoreX app has no AI agent and needs no API key."))'
  sub('card("robot", "Claude API (off)",', 'card("robot", "No AI agent",', x, fixed = TRUE)
})

cat("Share build written to", normalizePath(dest), "\n")
owd <- setwd(dest); status <- system2("Rscript", "tests/validate.R"); setwd(owd)
if (status != 0) stop("tests/validate.R failed on the share build")
