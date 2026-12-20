# =============================================================================
# R/utils_math_safe.R - keep money out of MathJax (18 Dec 2026)
#
# The Knowledge pages load MathJax with "$" as an inline-maths delimiter (see
# R/suite_bns.R), because a cell may legitimately hold LaTeX. The side effect:
# a cell that reads
#     BTC was about $46,000-$47,000 around approval, then fell to about $39,000
# had everything between the first and the third "$" turned into a formula. In
# maths mode spaces are dropped and letters are set in a maths italic, so the
# cell showed "46,000-47,000aroundapproval,thenfelltoabout" - wrong on screen,
# in the PDF, in PowerPoint, in Excel and in the saved HTML. MathJax also keeps
# two hidden copies of every formula (MathJax_Preview and the data-mathml
# attribute), which is why one saved table came to about 700 kB.
#
# math_safe_html() escapes the "$" signs that are money and leaves real LaTeX
# alone. MathJax is configured with processEscapes: true, so "\$" reaches the
# reader as a plain dollar sign and is never treated as a delimiter.
#
# What counts as maths: a "$...$" pair is left for MathJax only when the text
# between the two "$" signs holds a backslash command (\alpha, \frac), a
# superscript (^), a subscript (_) or a brace ({). So $E = mc^2$, $\alpha$ and
# $x_1$ still typeset, while "$46,000 - $" (none of those) is money and both
# "$" signs are escaped. A "$" with no partner is money too. Display maths
# ($$...$$) is always left alone.
#
# The only case this gets wrong is a formula written with none of those marks
# and a number first, such as $2x$. Write it as \(2x\) (also an inline-maths
# delimiter here) or as $2 x^1$ and it typesets as before.
# =============================================================================

# TRUE when the "$" at position p is already escaped (an odd run of backslashes
# before it), in which case MathJax ignores it and so do we.
.math_is_escaped <- function(s, p) {
  k <- 0L
  while (p - 1L - k >= 1L && substr(s, p - 1L - k, p - 1L - k) == "\\") k <- k + 1L
  k %% 2L == 1L
}

.math_safe_one <- function(s) {
  pos <- gregexpr("$", s, fixed = TRUE)[[1]]
  if (pos[1] == -1L) return(s)
  pos <- pos[!vapply(pos, function(p) .math_is_escaped(s, p), logical(1))]
  if (!length(pos)) return(s)

  keep <- rep(FALSE, length(pos))   # TRUE = a maths delimiter, left exactly as it is
  i <- 1L
  while (i <= length(pos)) {
    if (i < length(pos) && pos[i + 1L] == pos[i] + 1L) {        # "$$": display maths
      j <- i + 2L; close <- 0L
      while (j < length(pos)) {
        if (pos[j + 1L] == pos[j] + 1L) { close <- j; break }
        j <- j + 1L
      }
      if (close > 0L) { keep[i:(close + 1L)] <- TRUE; i <- close + 2L; next }
      i <- i + 1L; next                                          # no closing "$$": money
    }
    if (i == length(pos)) break                                  # a "$" with no partner: money
    body <- substr(s, pos[i] + 1L, pos[i + 1L] - 1L)
    if (grepl("[\\\\^_{]", body)) { keep[c(i, i + 1L)] <- TRUE; i <- i + 2L } else i <- i + 1L
  }

  out <- character(0); last <- 1L
  for (k in seq_along(pos)) {
    if (keep[k]) next
    out <- c(out, substr(s, last, pos[k] - 1L), "\\$")
    last <- pos[k] + 1L
  }
  paste0(paste(out, collapse = ""), substr(s, last, nchar(s)))
}

# Escapes the money "$" in text that is about to be put into the page as HTML.
# Vectorised; anything without a "$" is returned untouched.
math_safe_html <- function(x) {
  v <- as.character(x)
  take <- !is.na(v) & grepl("$", v, fixed = TRUE)
  if (!any(take)) return(v)
  v[take] <- vapply(v[take], .math_safe_one, character(1), USE.NAMES = FALSE)
  v
}

# TRUE when text still holds money that MathJax would eat: used by the checks.
math_has_loose_money <- function(x) {
  v <- as.character(x)
  any(!is.na(v) & !identical(v, math_safe_html(v)))
}
