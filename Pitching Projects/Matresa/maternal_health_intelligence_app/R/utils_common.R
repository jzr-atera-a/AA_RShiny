# R/utils_common.R
# Small shared helpers used across modules.

safe_sql_escape <- function(x) {
  gsub("'", "\\'", x, fixed = TRUE)
}

has_real_value <- function(x) {
  if (is.null(x) || length(x) == 0) return(FALSE)
  if (all(is.na(x))) return(FALSE)
  trimmed <- trimws(as.character(x))
  if (all(nchar(trimmed) == 0)) return(FALSE)
  if (all(tolower(trimmed) %in% c("n/a", "na"))) return(FALSE)
  TRUE
}

# Vectorised "is TRUE", NA-safe. isTRUE() only takes a length-one logical, and
# every logical column coming out of the simulated cohort can hold NA where a
# measurement was not completed.
isTRUE_vec <- function(x) {
  x <- as.logical(x)
  !is.na(x) & x
}

# Percentage formatter used in tables and tiles.
pct <- function(x, digits = 0) {
  paste0(formatC(100 * as.numeric(x), format = "f", digits = digits), "%")
}

# Thousands separator, NA-safe.
num_fmt <- function(x) {
  ifelse(is.na(x), "\u2013", formatC(as.numeric(x), format = "d", big.mark = ","))
}

`%||%` <- function(x, y) if (is.null(x)) y else x
