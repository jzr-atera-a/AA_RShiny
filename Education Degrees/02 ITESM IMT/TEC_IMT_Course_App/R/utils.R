# R/utils.R - small helpers shared by every file.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.atomic(a) && is.na(a))) b else a
esc <- function(x) htmltools::htmlEscape(as.character(x %||% ""))
slug <- function(x) gsub("[^a-z0-9]+", "-", tolower(trimws(as.character(x %||% ""))))
fmt_int <- function(x) if (is.null(x) || is.na(x)) "\u2013" else formatC(as.numeric(x), format = "d", big.mark = ",")
na_if_null <- function(x) if (is.null(x)) NA else x

# Neural palette (blue and grey tones), read by the chart and diagram engines
JBS <- list(ink = "#0B1220", navy = "#111827", navy2 = "#1E40AF", teal = "#334155", gold = "#2563EB",
            gold2 = "#7FA2F7", red = "#64748B", green = "#2563EB", blue = "#2563EB", grey = "#8E99AB",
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
