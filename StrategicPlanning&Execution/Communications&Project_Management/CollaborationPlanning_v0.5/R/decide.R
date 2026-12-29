# R/decide.R - written decisions (from Grant Compass's Collaboration Lab), projects created by a "go"

decision_status <- function(d, inputs, s = get_settings()) {
  # open -> needs a meeting (any objection) / ready (deadline passed, no objection and silence agrees)
  if (d$status %in% c("decided", "withdrawn")) return(d$status)
  i <- latest_by(inputs[inputs$decision_id == d$decision_id, , drop = FALSE], "email")
  if (any(i$stance == "object")) return("needs meeting")
  if (nzchar(d$deadline) && d$deadline < today_chr() && is_true(s$silence_agrees)) return("ready to record")
  "open"
}

new_decision <- function(programme_id, title, context, options, recommended = 1, driver, approver = "", days = num0(get_settings()$decision_days)) {
  id <- new_id("dec")
  opt_ids <- paste0(id, "_o", seq_along(options))
  store_append("decision_options", data.frame(decision_id = id, option_id = opt_ids, label = names(options) %||% options,
                                              detail = unname(options), created_at = now_ts(), stringsAsFactors = FALSE), user = driver)
  store_append("decisions", conform(data.frame(decision_id = id, programme_id = programme_id, title = title, context = context,
    recommended_option = opt_ids[recommended], driver = driver, approver = approver, contributors = "",
    deadline = format(Sys.Date() + days), status = "open", created_by = driver, created_at = now_ts(), updated_at = now_ts(),
    stringsAsFactors = FALSE), "decisions"), user = driver)
  id
}

# "Decide whether to bid": options Go / No go, pre-filled with fit, eligibility and expected value
create_bid_decision <- function(opp, user) {
  f <- fit_summary(); fit <- f$fit[match(opp$programme_id, f$programme_id)]
  el <- eligibility_status(opp$programme_id)
  ctx_txt <- paste0("Team fit: ", if (is.na(fit)) "not scored" else fit, ". Eligibility: ", if (nzchar(el)) el else "not checked",
                    ". Expected value: GBP ", format(expected_value(opp), big.mark = ","),
                    if (nzchar(opp$closes_date)) paste0(". Closes ", opp$closes_date) else "", ".")
  new_decision(opp$programme_id, paste("Bid for", opp$programme_name, "?"), ctx_txt,
               c("Go" = "Bid: create the project and plan", "No go" = "Do not bid this time"), 1, user)
}

# Record the outcome. "Go" on a bid decision moves the opportunity to Plan and opens a project.
record_decision <- function(d, option_id, rationale, revisit, user) {
  update_row("decisions", "decision_id", d$decision_id, list(status = "decided", outcome_option = option_id, outcome_rationale = rationale,
             revisit_if = revisit, decided_by = user, decided_at = now_ts()), user, "decision recorded")
  o <- store_read("decision_options", fresh = TRUE); label <- o$label[o$option_id == option_id][1]
  if (nzchar(d$programme_id) && grepl("^Bid for", d$title)) {
    opp <- store_read("programmes", fresh = TRUE); opp <- opp[opp$programme_id == d$programme_id, ][1, ]
    if (identical(label, "Go")) {
      update_opp(d$programme_id, list(stage = "Plan"), user, paste("go decision:", opp$programme_name))
      if (!d$programme_id %in% store_read("projects", fresh = TRUE)$programme_id)
        store_append("projects", conform(data.frame(project_id = new_id("proj"), programme_id = d$programme_id, title = opp$programme_name,
          budget_gbp = opp$max_gbp, status = "drafting", created_by = user, created_at = now_ts(), updated_at = now_ts()), "projects"), user = user)
    } else if (identical(label, "No go")) {
      update_opp(d$programme_id, list(stage = "Learn"), user, paste("no go:", opp$programme_name))
      store_append("outcomes", conform(data.frame(programme_id = d$programme_id, result = "not pursued", lessons = rationale,
        recorded_by = user, recorded_at = now_ts()), "outcomes"), user = user)
    }
  }
  notify_event("gate", sprintf("Decision recorded: %s -> %s", d$title, label))
  label
}
