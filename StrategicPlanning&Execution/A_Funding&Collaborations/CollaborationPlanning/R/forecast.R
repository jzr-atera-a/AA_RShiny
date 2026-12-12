# R/forecast.R - pipeline forecast: expected income from bids and commercial ideas, by quarter
#
# Grants: programmes at Qualify to Write (not ineligible). Value = go/no-go "value if we win", else the programme
# maximum. Chance = go/no-go chance, else a default by stage. Expected in the quarter of closing date + 2 months.
# Won bids (stage Deliver) count as secured at 100%.
# Commercial ideas: estimated value x a chance by status; won ideas are secured.
# A snapshot is kept each month (forecast_snapshots) so the trend can be drawn.

STAGE_CHANCE  <- c(Qualify = 10, `Team up` = 15, Decide = 20, Plan = 30, Write = 35, Deliver = 100)
STATUS_CHANCE <- c(idea = 5, exploring = 15, `talking to client` = 30, `proposal sent` = 50, won = 100, parked = 0)

quarter_of <- function(d) ifelse(is.na(d), "No date", paste0(format(d, "%Y"), " Q", (as.integer(format(d, "%m")) - 1) %/% 3 + 1))

forecast_items <- function(today = Sys.Date()) {
  p <- store_read("programmes"); es <- eligibility_summary()
  p <- p[p$stage %in% names(STAGE_CHANCE) & vapply(p$programme_id, elig_status_of, "", es = es) != "ineligible", , drop = FALSE]
  g <- latest_by(store_read("gonogo"), "programme_id")
  gi <- match(p$programme_id, g$programme_id)
  val <- ifelse(!is.na(gi) & num(g$win_value_gbp[gi]) > 0, num(g$win_value_gbp[gi]), num(p$max_gbp))
  chance <- ifelse(p$stage == "Deliver", 100, ifelse(!is.na(gi) & nzchar(g$win_prob_pct[gi]), num(g$win_prob_pct[gi]), STAGE_CHANCE[p$stage]))
  close <- suppressWarnings(as.Date(p$closes_date))
  when <- ifelse(p$stage == "Deliver", format(today), format(close + 61))
  grants <- data.frame(kind = rep("Grant", nrow(p)), ref_id = p$programme_id, title = p$programme_name, stage_status = p$stage, value_gbp = val,
                       probability_pct = as.numeric(chance), quarter = quarter_of(suppressWarnings(as.Date(when))), stringsAsFactors = FALSE)
  ci <- latest_by(store_read("collab_ideas"), "idea_id"); ci <- ci[!is_true_vec(ci$deleted) & ci$status != "parked" & num(ci$est_value_gbp) > 0, , drop = FALSE]
  ideas <- data.frame(kind = rep("Commercial", nrow(ci)), ref_id = ci$idea_id, title = ci$title, stage_status = ci$status,
                      value_gbp = num(ci$est_value_gbp), probability_pct = as.numeric(STATUS_CHANCE[ci$status] %|% 5),
                      quarter = quarter_of(rep(today + 90, nrow(ci))), stringsAsFactors = FALSE)
  out <- rbind(grants, ideas)
  out$probability_pct[is.na(out$probability_pct)] <- 5
  out$expected_gbp <- round(out$value_gbp * out$probability_pct / 100)
  out
}

forecast_snapshot <- function(user = "system") {
  f <- forecast_items()
  if (nrow(f)) store_append("forecast_snapshots", cbind(snapshot_date = format(Sys.Date()), f[, c("kind", "ref_id", "title", "stage_status", "value_gbp",
                            "probability_pct", "expected_gbp", "quarter")], created_by = user, stringsAsFactors = FALSE), user = user, log = FALSE)
  set_setting("forecast_last_snapshot", format(Sys.Date()), user)
  nrow(f)
}

forecast_snapshot_if_due <- function(user, s = get_settings()) {
  if (identical(substr(s$forecast_last_snapshot %||% "", 1, 7), format(Sys.Date(), "%Y-%m"))) return(invisible(NULL))
  tryCatch(forecast_snapshot(user), error = function(e) log_debug("[Forecast] snapshot failed: ", safe_error_text(e)))
}
