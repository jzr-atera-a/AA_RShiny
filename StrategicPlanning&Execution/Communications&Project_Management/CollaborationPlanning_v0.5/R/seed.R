# R/seed.R - first-run data: the first admin user and the example question sets
# Seeding only happens when a table is empty, so it never overwrites your data.

EXAMPLE_NOTE <- "Example only. Check every question and word limit against the current competition brief before writing."

example_question_sets <- function() {
  mk <- function(set_id, set_name, funder, q, limits, guidance = "", note = "") {
    n <- length(q)
    data.frame(set_id = set_id, set_name = set_name, funder = funder,
               question_no = as.character(seq_len(n)), question = q,
               guidance = rep_len(guidance, n), word_limit = as.character(rep_len(limits, n)),
               is_example = "TRUE", source_note = trimws(paste(EXAMPLE_NOTE, note)),
               added_by = "seed", added_at = now_ts(), stringsAsFactors = FALSE)
  }
  smart <- mk("qs_innovate_uk_smart", "Innovate UK Smart (example)", "Innovate UK",
    c("Project summary", "Public description", "Scope",
      "Need or challenge", "Approach and innovation", "Team and resources", "Market awareness",
      "Outcomes and route to market", "Wider impacts", "Project management", "Risks",
      "Additionality", "Costs and value for money"),
    400,
    c("What the project does and why it matters", "Plain-English summary that may be published",
      "Why the project fits the competition scope", "The business need or challenge the project answers",
      "How the project will meet the need and what is new about it", "Who will do the work and why they can",
      "The market, its size and the competition", "What the project will produce and how it will reach customers",
      "Economic, social and environmental effects beyond your company", "How the work will be planned and managed",
      "Main risks and how they will be reduced", "What the funding makes possible that would not happen otherwise",
      "How the costs are justified"))
  cam <- mk("qs_cam_pathfinder", "CAM Pathfinder feasibility (example)", "Innovate UK / CCAV",
    c("1. Project Summary", "2. Public Description", "3. Scope",
      "9. Problem, Opportunity and Market Potential", "10. Proposed CAM Service",
      "11. Readiness, Stakeholders and Regulatory", "12. Feasibility Study Plan",
      "13. Commercialisation Roadmap", "14. Team and Capability", "15. Finance and Risk Management",
      "16. Impact on UK Economy and Society", "17. Costs and Value for Money"),
    c(400, 400, 400, 500, 500, 500, 500, 400, 400, 400, 500, 400),
    note = "Questions and limits taken from the Project Application tabs of Business Operations Suite.")
  frontier <- mk("qs_frontier_ai", "Frontier AI: SME Champions (example)", "Innovate UK",
    c("Project summary", "Public description", "Scope", "Need or challenge", "Approach and innovation",
      "Team and resources", "Market awareness", "Outcomes and route to market",
      "Intellectual property, licensing and freedom to operate", "Risks", "Wider impacts",
      "Costs and value for money"),
    400, note = "Structure used when drafting the Frontier AI bids.")
  rbind(smart, cam, frontier)
}

seed_defaults <- function() {
  # first admin, so someone can always sign in and add the others
  u <- store_read("allowed_emails", fresh = TRUE)
  if (!nrow(u)) {
    admins <- cfg$admin_emails[nzchar(cfg$admin_emails)]
    if (length(admins)) {
      store_append("allowed_emails", data.frame(email = admins, role = "admin", name = "", organisation = "",
                                                interests = "", active = "TRUE", added_by = "seed",
                                                added_date = format(Sys.Date()), notes = "First admin, from ADMIN_EMAILS",
                                                stringsAsFactors = FALSE), user = "seed")
      log_debug("[Seed] added first admin(s): ", paste(admins, collapse = ", "))
    }
  }
  q <- store_read("question_sets", fresh = TRUE)
  if (!nrow(q)) {
    store_append("question_sets", example_question_sets(), user = "seed")
    log_debug("[Seed] loaded 3 example question sets")
  }
}
