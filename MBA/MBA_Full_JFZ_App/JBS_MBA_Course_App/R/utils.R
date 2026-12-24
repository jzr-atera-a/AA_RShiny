# R/utils.R - small helpers shared by every file.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.atomic(a) && is.na(a))) b else a
esc <- function(x) htmltools::htmlEscape(as.character(x %||% ""))
slug <- function(x) gsub("[^a-z0-9]+", "-", tolower(trimws(as.character(x %||% ""))))
fmt_int <- function(x) if (is.null(x) || is.na(x)) "\u2013" else formatC(as.numeric(x), format = "d", big.mark = ",")
na_if_null <- function(x) if (is.null(x)) NA else x

# Colours of the JBS Works look
JBS <- list(ink = "#0D1117", navy = "#1a3a6a", navy2 = "#2c5282", teal = "#1e5a5a", gold = "#E8A020",
            gold2 = "#F5C842", red = "#C0392B", green = "#2E9D6A", blue = "#2A6FB5", grey = "#7f8c8d",
            line = "#dfe4ea", panel = "#f5f7fa", muted = "#5b6675")
TERM_COL <- c(michaelmas = "#E8A020", lent = "#2A6FB5", easter = "#2E9D6A", summer = "#C0392B")
TYPE_COL <- c(Core = "#1a3a6a", Elective = "#E8A020", Project = "#2E9D6A", Concentration = "#8e44ad", Summer = "#C0392B")

# Shiny gives each tabsetPanel a random 4-digit id; with dozens of tabsets two can collide (seen: two tabsets
# both 'tab-1500-*'), and then clicking a tab opens a pane in the other tabset. unique_tabset() renumbers a
# tabset's own ids with a counter, so every tabset in the app is unique.
.tabset_counter <- new.env(parent = emptyenv()); .tabset_counter$n <- 0L
unique_tabset <- function(ts) {
  old <- NULL
  find <- function(x) {
    if (!is.null(old)) return(invisible())
    if (inherits(x, "shiny.tag")) { v <- x$attribs[["data-tabsetid"]]; if (!is.null(v)) { old <<- as.character(v); return(invisible()) }; for (ch in x$children) find(ch) }
    else if (is.list(x) && !inherits(x, "html_dependency")) for (ch in x) find(ch)
  }
  find(ts); if (is.null(old)) return(ts)
  .tabset_counter$n <- .tabset_counter$n + 1L; new <- as.character(20000L + .tabset_counter$n)
  pat <- paste0("tab-", old, "-"); to <- paste0("tab-", new, "-")
  rep <- function(x) {
    if (inherits(x, "shiny.tag")) {
      for (i in seq_along(x$attribs)) { a <- x$attribs[[i]]
        if (is.character(a)) { a <- gsub(pat, to, a, fixed = TRUE); if (identical(names(x$attribs)[i], "data-tabsetid") && identical(a, old)) a <- new; x$attribs[[i]] <- a } }
      x$children <- lapply(x$children, rep); x
    } else if (is.list(x) && !inherits(x, "html_dependency")) { x[] <- lapply(x, rep); x } else x
  }
  rep(ts)
}
