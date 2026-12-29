# R/qualify.R - programme text format (from Funding Programmes), fit scores (from Grant Compass), eligibility

PROGRAMME_FIELDS <- c("programme_name", "funder", "category", "country", "city_region", "amount_of_money",
                      "min_gbp", "max_gbp", "conditions", "key_sponsors", "key_organiser_profiles",
                      "areas_of_application", "start_date_for_applying", "deadline",
                      "recommendations_for_applying", "verified_urls", "source_url")

# Parse the bracket-tag format: one "[field]: value" per line; a new [programme_name] starts a new entry;
# lines without a tag continue the previous field.
parse_programme_text <- function(text) {
  lines <- strsplit(text %||% "", "\n")[[1]]
  entries <- list(); cur <- list(); last <- NULL
  flush <- function() if (!is.null(cur$programme_name)) entries[[length(entries) + 1]] <<- cur
  for (line in trimws(lines)) {
    if (!nzchar(line)) next
    m <- regmatches(line, regexec("^\\[([A-Za-z_ ]+)\\]:\\s*(.*)$", line))[[1]]
    if (length(m) == 3) {
      f <- gsub(" ", "_", tolower(trimws(m[2])))
      if (f %in% PROGRAMME_FIELDS) {
        if (f == "programme_name") { flush(); cur <- list() }
        cur[[f]] <- trimws(m[3]); last <- f; next
      }
    }
    if (!is.null(last) && length(cur)) cur[[last]] <- paste(cur[[last]], line)
  }
  flush()
  if (!length(entries)) return(data.frame())
  cols <- unique(unlist(lapply(entries, names)))
  as.data.frame(lapply(setNames(cols, cols), function(c) vapply(entries, function(e) e[[c]] %||% "", "")), stringsAsFactors = FALSE)
}

programme_format_help <- paste(
  "[programme_name]: ...", "[funder]: ...", "[category]: Grant | Incubator | Accelerator | Competition",
  "[country]: ...", "[city_region]: All", "[amount_of_money]: ...", "[conditions]: ...",
  "[areas_of_application]: ...", "[start_date_for_applying]: YYYY-MM-DD or text", "[deadline]: YYYY-MM-DD or text",
  "[recommendations_for_applying]: ...", "[verified_urls]: https://..., https://...", sep = "\n")

# ---- fit scores (Grant Compass) ---------------------------------------------------------
calc_fit <- function(a, i, c, s = get_settings()) {
  w <- c(num0(s$w_alignment), num0(s$w_interest), num0(s$w_capability)); if (sum(w) == 0) w <- c(1, 1, 1)
  round((w[1] * num0(a) + w[2] * num0(i) + w[3] * num0(c)) / sum(w) * 20)
}

# Team fit per opportunity: mean score, number of scorers, stance counts
fit_summary <- function(pri = store_read("priorities"), s = get_settings()) {
  pri <- latest_by(pri, c("email", "programme_id"))
  if (!nrow(pri)) return(data.frame(programme_id = character(0), fit = numeric(0), scorers = integer(0),
                                    lead = integer(0), partner = integer(0), watch = integer(0), pass = integer(0)))
  pri$fit <- calc_fit(pri$alignment, pri$interest, pri$capability, s)
  ids <- unique(pri$programme_id)
  data.frame(programme_id = ids,
             fit = vapply(ids, function(i) round(mean(pri$fit[pri$programme_id == i])), 0),
             scorers = vapply(ids, function(i) sum(pri$programme_id == i), 0L),
             lead = vapply(ids, function(i) sum(pri$programme_id == i & pri$stance == "lead"), 0L),
             partner = vapply(ids, function(i) sum(pri$programme_id == i & pri$stance == "partner"), 0L),
             watch = vapply(ids, function(i) sum(pri$programme_id == i & pri$stance == "watch"), 0L),
             pass = vapply(ids, function(i) sum(pri$programme_id == i & pri$stance == "pass"), 0L),
             stringsAsFactors = FALSE)
}

# ---- eligibility --------------------------------------------------------------------------
# status per opportunity: "eligible" (all met), "ineligible" (any not met), "unclear", or "" (not checked)
eligibility_status <- function(ids, el = store_read("eligibility")) {
  el <- latest_by(el, c("programme_id", "condition"), "checked_at")
  vapply(ids, function(i) {
    r <- el$result[el$programme_id == i]
    if (!length(r)) "" else if (any(r == "not met")) "ineligible" else if (any(r == "unclear")) "unclear" else "eligible"
  }, "")
}

elig_badge <- function(status) switch(status %||% "",
  eligible = span(class = "pill pill-ok", "Eligible"),
  ineligible = span(class = "pill pill-confidential", "Not eligible"),
  unclear = span(class = "pill pill-example", "Eligibility unclear"), NULL)

split_conditions <- function(x) {
  p <- trimws(unlist(strsplit(x %||% "", "\n|;|\u2022|(?<=\\.)\\s+(?=[A-Z])", perl = TRUE)))
  p <- sub("^[-*0-9.)\\s]+", "", p)
  unique(p[nchar(p) > 3])
}
