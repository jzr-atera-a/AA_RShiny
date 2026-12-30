# R/utils.R - small helpers shared by every file.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.atomic(a) && is.na(a))) b else a
esc <- function(x) htmltools::htmlEscape(as.character(x %||% ""))
slug <- function(x) gsub("[^a-z0-9]+", "-", tolower(trimws(as.character(x %||% ""))))
fmt_int <- function(x) if (is.null(x) || is.na(x)) "\u2013" else formatC(as.numeric(x), format = "d", big.mark = ",")
na_if_null <- function(x) if (is.null(x)) NA else x

# Neural palette (blue and grey tones), read by the chart and diagram engines
JBS <- list(ink = "#0B3A63", navy = "#0F4C81", navy2 = "#0F4C81", teal = "#2A6CB0", gold = "#3E93EF",
            gold2 = "#8CC0F6", red = "#64748B", green = "#3E93EF", blue = "#3E93EF", grey = "#8E99AB",
            line = "#E2E6EC", panel = "#F1F3F6", muted = "#64748B")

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

# text normalisation for search (accents removed, lower case, punctuation to spaces)
ext_norm <- function(x) {
  x <- as.character(x); u <- !is.na(x) & Encoding(x) == "unknown" & validUTF8(x); Encoding(x)[u] <- "UTF-8"
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00e0\u00e8\u00ec\u00f2\u00f9\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1", "aeiouunaeiouAEIOUUN", x)
  x <- tolower(x); x <- gsub("&", " y ", x, fixed = TRUE); gsub("[^a-z0-9]+", " ", x) }
