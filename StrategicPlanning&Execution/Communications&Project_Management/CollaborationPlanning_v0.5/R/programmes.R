# R/programmes.R - one programme record, built from any of the older apps' columns
#
#   Funding Programmes (BigQuery funding_programmes)   ->  programmes
#     amount_of_money -> amount_text, areas_of_application -> themes,
#     start_date_for_applying -> opens_date (when a date), deadline -> closes_date (when a date)
#     or deadline_text, recommendations_for_applying -> recommendations, key_sponsors -> funder
#   Grant Compass (Grants tab)                         ->  programmes
#     title -> programme_name, closes -> closes_date, url -> source_url and verified_urls,
#     min_gbp / max_gbp kept, amount_text built from them

iso_date_or_blank <- function(x) {
  x <- trimws(as.character(x))
  ok <- grepl("^\\d{4}-\\d{2}-\\d{2}", x)
  out <- ifelse(ok, substr(x, 1, 10), "")
  out[is.na(out)] <- ""
  out
}

col_or <- function(df, ..., default = "") {
  for (n in c(...)) if (n %in% names(df)) { v <- as.character(df[[n]]); v[is.na(v)] <- ""; return(v) }
  rep(default, nrow(df))
}

map_programme_columns <- function(raw, source = "import") {
  names(raw) <- tolower(trimws(names(raw)))
  n <- nrow(raw)
  if (!n) return(empty_table("programmes"))
  deadline_raw <- col_or(raw, "deadline", "deadline_text", "closes")
  closes <- col_or(raw, "closes_date")
  closes[!nzchar(closes)] <- iso_date_or_blank(deadline_raw)[!nzchar(closes)]
  opens <- col_or(raw, "opens_date")
  opens[!nzchar(opens)] <- iso_date_or_blank(col_or(raw, "start_date_for_applying"))[!nzchar(opens)]
  min_g <- col_or(raw, "min_gbp"); max_g <- col_or(raw, "max_gbp")
  amount <- col_or(raw, "amount_text", "amount_of_money", "amount")
  built <- ifelse(nzchar(max_g), paste0("GBP ", ifelse(nzchar(min_g), paste0(min_g, " to "), "up to "), max_g), "")
  amount[!nzchar(amount)] <- built[!nzchar(amount)]
  url <- col_or(raw, "verified_urls", "url", "source_url")
  funder <- col_or(raw, "funder")
  sponsors <- col_or(raw, "key_sponsors")
  funder[!nzchar(funder)] <- sponsors[!nzchar(funder)]
  stage <- col_or(raw, "stage")
  stage[!stage %in% STAGES] <- "Discover"
  deadline_text <- ifelse(nzchar(iso_date_or_blank(deadline_raw)), "", deadline_raw)
  df <- data.frame(
    programme_id = vapply(seq_len(n), function(i) new_id("prog"), ""),
    programme_name = col_or(raw, "programme_name", "title", "name"),
    funder = funder,
    category = col_or(raw, "category", default = "Grant"),
    country = col_or(raw, "country"),
    city_region = col_or(raw, "city_region", default = "All"),
    summary = col_or(raw, "summary"),
    themes = col_or(raw, "themes", "areas_of_application"),
    conditions = col_or(raw, "conditions"),
    key_sponsors = sponsors,
    key_organiser_profiles = col_or(raw, "key_organiser_profiles"),
    amount_text = amount, min_gbp = min_g, max_gbp = max_g,
    funding_rate_pct = col_or(raw, "funding_rate_pct"),
    opens_date = opens, closes_date = closes, deadline_text = deadline_text,
    rolling = ifelse(grepl("rolling", tolower(deadline_raw)), "TRUE", col_or(raw, "rolling", default = "FALSE")),
    recommendations = col_or(raw, "recommendations", "recommendations_for_applying"),
    verified_urls = url, source_url = col_or(raw, "source_url", "url"),
    verified_at = col_or(raw, "verified_at"), verified_by = col_or(raw, "verified_by"),
    stage = stage, owner = col_or(raw, "owner"),
    source = source, is_example = col_or(raw, "is_example", default = "FALSE"),
    added_by = col_or(raw, "added_by"), added_at = col_or(raw, "added_at", "created_at", default = now_ts()),
    updated_at = now_ts(), stringsAsFactors = FALSE)
  df[nzchar(trimws(df$programme_name)), , drop = FALSE]
}

programme_key <- function(df) tolower(gsub("[^a-z0-9]+", "", tolower(paste(df$funder, df$programme_name))))

# Add programmes, skipping any whose funder + name is already in the list
add_programmes <- function(df, user) {
  if (!nrow(df)) return(list(added = 0, skipped = 0))
  have <- programme_key(store_read("programmes", fresh = TRUE))
  k <- programme_key(df)
  new <- df[!(k %in% have) & !duplicated(k), , drop = FALSE]
  if (nrow(new)) {
    new$added_by[!nzchar(new$added_by)] <- user
    store_append("programmes", new, user = user)
  }
  list(added = nrow(new), skipped = nrow(df) - nrow(new))
}
