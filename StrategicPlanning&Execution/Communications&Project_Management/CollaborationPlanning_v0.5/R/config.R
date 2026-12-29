# R/config.R - central configuration for Collaboration Planning
# Everything here can be overridden with environment variables (.Renviron locally,
# Settings > Environment Variables on shinyapps.io). See README.md.

APP_NAME    <- "Collaboration Planning"
APP_TAGLINE <- "Choose the right funding, team up, and deliver."
APP_VERSION <- "0.5.0 (invitations, deals, documents)"

env_or <- function(name, default = "") {
  v <- Sys.getenv(name, "")
  if (nzchar(v)) v else default
}

cfg <- list(
  # Google service account (one key serves both Google Sheets and BigQuery)
  sa_key_path   = env_or("GOOGLE_SA_KEY_PATH", "auth/google_service_account.json"),
  # Google Sheet: approved users, sign-in log, team tables
  sheet_id      = env_or("GOOGLE_SHEETS_ID", ""),
  # BigQuery: full history and programme data
  bq_project    = env_or("CP_BQ_PROJECT", ""),
  bq_dataset    = env_or("CP_BQ_DATASET", "business_strategy"),
  bq_prefix     = env_or("CP_BQ_PREFIX", "cp_"),
  # local CSV store, used when neither Google service is set up (testing)
  data_dir      = env_or("CP_DATA_DIR", "data"),
  # people who are always admins, even before the Sheet is set up
  admin_emails  = tolower(trimws(strsplit(env_or("ADMIN_EMAILS", "joseph.zr@atera-analytics.co.uk"), ",")[[1]])),
  # code that unlocks the Admin settings when the app does NOT run on Windows
  admin_code    = env_or("CP_ADMIN_CODE", "7818"),
  # AI and task board keys (admins can also paste them for the running session)
  anthropic_key = env_or("ANTHROPIC_API_KEY", ""),
  trello_key    = env_or("TRELLO_KEY", ""),
  trello_token  = env_or("TRELLO_TOKEN", ""),
  # email (one-time sign-in codes, digest, reminders) and Slack posts
  smtp_host     = env_or("SMTP_HOST", ""),
  smtp_port     = env_or("SMTP_PORT", "465"),
  smtp_user     = env_or("SMTP_USER", ""),
  smtp_password = env_or("SMTP_PASSWORD", ""),
  smtp_from     = env_or("SMTP_FROM", ""),
  slack_webhook = env_or("SLACK_WEBHOOK_URL", ""),
  app_url       = env_or("CP_APP_URL", ""),
  cache_secs    = as.numeric(env_or("CP_CACHE_SECS", "30")),
  max_attempts  = 5,
  lockout_secs  = 300
)

# Running on Windows = the app is on your own computer, so Admin needs no code.
# shinyapps.io runs on Linux, so the code is always asked for there.
IS_WINDOWS <- identical(.Platform$OS.type, "windows")

CLAUDE_MODELS <- c("claude-sonnet-5-5", "claude-opus-5-5", "claude-haiku-5-5")

# Defaults for settings that admins change in the app (stored in the "settings" table)
SETTING_DEFAULTS <- list(
  claude_model     = env_or("CP_CLAUDE_MODEL", "claude-sonnet-5-5"),
  claude_web_search = "true",
  trello_board_id  = env_or("TRELLO_BOARD_ID", ""),
  w_alignment      = "1.5",
  w_interest       = "1",
  w_capability     = "1.5",
  decision_days    = "3",
  blind_input      = "true",
  silence_agrees   = "true",
  verify_days      = "30",
  company_profile  = "",
  claude_web_tool  = "web_search_20250305",   # Anthropic server tool name; check docs.claude.com for the latest
  otp_mode         = "off",                   # off | partners | everyone: email a one-time code at sign-in
  partner_access_days = "180",                # default length of a partner's access to one opportunity
  review_days      = "30",                    # how often partner access must be re-confirmed
  radar_segments   = "AI methods;Energy hardware;Data platforms;Mobility",
  slack_events     = "gate,funding,poc,request,assign",
  digest_days_ahead = "14",
  mail_route       = "auto",                  # auto (Titan when signed in, else SMTP) | titan | smtp
  titan_server     = "auto",                  # CalDAV server, or auto-detect
  titan_smtp_host  = "auto",
  titan_smtp_port  = "465",
  titan_calendar_url = "",                    # chosen Titan calendar (not a secret)
  titan_push       = "false",                 # also save assigned events to the Titan calendar
  reminder_days    = "14,7,2,0",              # days before an action is due (or the event date) to email the assignee
  chase_after_days = "3",                     # an assignment still "assigned" after this many days is flagged
  scan_months      = "6",                     # how far ahead the funding scan looks
  timezone         = "Europe/London",
  magic_link_days  = "7",                     # sign-in links in emails work for this many days
  org_name         = "Atera Analytics",       # shown on invitation pages
  privacy_contact  = "",                      # email for privacy questions (blank = first ADMIN_EMAILS)
  privacy_notice   = paste("We keep the details you give us (name, email, organisation and your message) only to talk with you",
                           "about this collaboration and, if you join, to run the bid and the project. Only the people working on it",
                           "see them. We do not sell or pass them on. You can ask us to see, correct or delete them at any time."),
  track_record     = "",                      # a few lines about past work, shown on invitation pages
  drive_folder_id  = "",                      # Google Drive (shared drive) folder for uploaded documents
  max_upload_mb    = "15"
)
DEFAULT_PAYMENT_TERMS <- "Grant paid quarterly in arrears after each claim is approved by the funder; we pass on each partner's share within 10 working days."
DOC_TYPES <- c("Letter of support" = "letter_of_support", "Finance form" = "finance_form", "Company accounts" = "accounts",
               "CV or team profile" = "cv", "Signed agreement" = "agreement", "Quote" = "quote", "Other" = "other")
UPLOAD_TYPES <- c("pdf", "doc", "docx", "odt", "rtf", "txt", "xls", "xlsx", "ods", "csv", "ppt", "pptx", "png", "jpg", "jpeg")
DEAL_STATUS <- c("Draft" = "draft", "Offered" = "offered", "Accepted" = "accepted", "Declined" = "declined",
                 "Question asked" = "question", "Withdrawn" = "withdrawn")

# ---- calendar and follow-up (0.4) ---------------------------------------------------------
EVENT_KINDS <- c("Deadline" = "deadline", "Opens" = "opens", "Briefing or webinar" = "briefing",
                 "Expression of interest" = "eoi", "Interview or pitch" = "interview", "Decision announced" = "decision",
                 "Internal milestone" = "internal", "Other" = "other")
ASSIGN_ROLES <- c("Lead (owns the action)" = "lead", "Support" = "support", "Reviewer" = "reviewer", "Kept informed" = "informed")
ASSIGN_STATUS <- c("Assigned" = "assigned", "Accepted" = "accepted", "In progress" = "in_progress",
                   "Blocked" = "blocked", "Done" = "done", "Declined" = "declined")
EVENT_KIND_COLOURS <- c(deadline = "#c0392b", opens = "#1a9aa8", briefing = "#7b5ea7", eoi = "#d68910",
                        interview = "#0f4a5c", decision = "#2e86c1", internal = "#5d6d7e", other = "#9aa8b2")

# ---- opportunities: one record for every bet the company makes --------------------------
OPP_TYPES <- c("Funding programme" = "programme", "Project" = "project", "Idea" = "idea",
               "Technology" = "technology", "Partner request" = "request")
SENSITIVITY <- c("Internal (team only)" = "internal", "Shared (invited partners)" = "shared",
                 "Confidential (named people, never sent to Claude)" = "confidential")
RADAR_RINGS <- c("Adopt", "Trial", "Assess", "Hold")
COST_CATEGORIES <- c("Labour", "Overheads", "Materials", "Capital usage", "Subcontracts", "Travel", "Other")
EXPLORE_EXPLOIT <- c("Explore (new, uncertain)" = "explore", "Exploit (improve what works)" = "exploit")

# What a stage gate checks before an opportunity moves forward (edit to suit)
GATE_CRITERIA <- list(
  "Qualify"  = c("Source page checked", "Deadline or end date confirmed", "Amount or budget confirmed"),
  "Team up"  = c("Eligibility checked, nothing 'not met'", "Team fit score or RICE score added", "Owner named"),
  "Decide"   = c("Partners identified", "Rough budget known", "Evidence so far recorded (insights, tests or POC)"),
  "Plan"     = c("Go decision recorded", "Partners committed", "NDA in place with each partner"),
  "Write"    = c("Work packages and owners set", "Budget agreed by partners", "Heads of terms or collaboration agreement started"),
  "Deliver"  = c("Application submitted or project approved", "Offer or go-ahead received",
                 "Collaboration agreement signed (if collaborative)", "Exploitation plan started"),
  "Learn"    = c("Outcome recorded")
)

# Experiment types (based on common lean-startup practice; Strategyzer's Experiment Library has the full set)
EXPERIMENT_LIBRARY <- data.frame(
  type = c("Customer interviews", "Expert interviews", "Desk research", "Survey", "Landing page (smoke test)",
           "Explainer video", "Paper prototype", "Clickable prototype", "Concierge (do it by hand)",
           "Wizard of Oz (manual behind the scenes)", "Single-feature product", "Lab or bench test",
           "Field pilot with a partner", "Letter of intent", "Pre-sale or paid pilot"),
  shows = c("What people say", "What experts say", "What is already known", "What people say, at scale",
            "What people do (sign up)", "What people do (watch, sign up)", "Reactions to a design",
            "How people use a design", "Whether people value the result", "Whether people value the result",
            "Whether people use it", "Whether it works technically", "Whether it works in real conditions",
            "Written commitment", "Money committed"),
  cost = c("Low", "Low", "Low", "Low", "Low", "Low", "Low", "Medium", "Medium", "Medium", "High", "Medium", "High", "Low", "Medium"),
  setup = c("Days", "Days", "Hours", "Days", "Days", "Days", "Hours", "Weeks", "Days", "Weeks", "Months", "Weeks", "Months", "Days", "Weeks"),
  run = c("Weeks", "Weeks", "Days", "Weeks", "Weeks", "Weeks", "Days", "Weeks", "Weeks", "Weeks", "Months", "Weeks", "Months", "Weeks", "Weeks"),
  evidence = c(2, 2, 1, 2, 3, 3, 2, 3, 4, 4, 4, 4, 5, 4, 5),
  stringsAsFactors = FALSE)

# The eight stages a programme moves through (see the design doc)
STAGES <- c("Discover", "Qualify", "Team up", "Decide", "Plan", "Write", "Deliver", "Learn")

# Table layouts: one Google Sheet tab and one BigQuery table per entry, header = these columns.
# Phase 1 uses the CORE tables; the rest are created on first use by later phases.
SCHEMAS <- list(
  login_log      = c("timestamp", "email", "success", "session_id", "detail"),
  settings       = c("key", "value", "updated_by", "updated_at"),
  changelog      = c("timestamp", "user", "action", "entity", "detail"),
  allowed_emails = c("email", "role", "name", "organisation", "interests", "active",
                     "added_by", "added_date", "notes", "expires_on", "reviewed_at", "reviewed_by"),
  # one row per opportunity (funding programme, project, idea, technology, partner request).
  # The table keeps its phase 1 name; new columns are added at the END only.
  programmes     = c("programme_id", "programme_name", "funder", "category", "country", "city_region",
                     "summary", "themes", "conditions", "key_sponsors", "key_organiser_profiles",
                     "amount_text", "min_gbp", "max_gbp", "funding_rate_pct",
                     "opens_date", "closes_date", "deadline_text", "rolling",
                     "recommendations", "verified_urls", "source_url", "verified_at", "verified_by",
                     "stage", "owner", "source", "is_example", "added_by", "added_at", "updated_at",
                     "opp_type", "sensitivity", "explore_exploit", "expected_value_gbp",
                     "reach", "impact", "confidence", "effort",
                     "trl_current", "trl_target", "trl_target_date", "trl_evidence",
                     "radar_ring", "radar_segment", "linked_id"),
  question_sets  = c("set_id", "set_name", "funder", "question_no", "question", "guidance",
                     "word_limit", "is_example", "source_note", "added_by", "added_at"),
  # ---- later phases (created when first used) ----
  priorities     = c("email", "programme_id", "alignment", "interest", "capability", "stance", "note", "updated_at"),
  eligibility    = c("programme_id", "condition", "result", "evidence", "checked_by", "checked_at"),
  consortium     = c("programme_id", "email", "role", "status", "budget_share_pct", "documents_owed", "updated_at"),
  messages       = c("message_id", "email", "programme_id", "channel", "purpose", "content", "created_by", "created_at",
                     "event_id", "subject", "cc", "status", "detail", "direction"),
  fund_events    = c("event_id", "programme_id", "title", "kind", "date", "time", "timezone", "description",
                     "source_url", "found_by", "status", "created_by", "created_at", "updated_at", "titan_status"),
  assignments    = c("assign_id", "event_id", "email", "role", "action", "due_date", "status", "note",
                     "assigned_by", "assigned_at", "updated_by", "updated_at", "last_reminder", "reminders_sent"),
  login_links    = c("link_id", "email", "token_hash", "go", "created_by", "created_at", "expires_at", "status"),
  invitations    = c("invite_id", "programme_id", "code", "headline", "pitch", "role_offered", "budget_share_pct",
                     "grant_estimate_gbp", "time_commitment", "what_we_bring", "what_we_need", "show_programme",
                     "expires_on", "status", "created_by", "created_at", "updated_at"),
  invite_responses = c("response_id", "invite_id", "programme_id", "name", "email", "organisation", "org_type", "country",
                     "skills", "message", "consent", "consent_version", "status", "reviewed_by", "reviewed_at", "created_at"),
  deals          = c("deal_id", "programme_id", "email", "organisation", "role", "budget_share_pct", "partner_cost_gbp",
                     "funding_rate_pct", "grant_gbp", "time_commitment", "obligations", "ip_summary", "payment_terms",
                     "status", "offered_by", "offered_at", "responded_at", "response_note", "updated_by", "updated_at"),
  doc_requests   = c("request_id", "programme_id", "email", "doc_type", "title", "detail", "due_date", "status",
                     "file_name", "file_ref", "file_where", "file_size", "uploaded_at", "reviewed_by", "reviewed_at",
                     "review_note", "requested_by", "requested_at", "updated_at"),
  scan_log       = c("scan_id", "query", "model", "found", "saved_programmes", "saved_events", "run_by", "run_at"),
  decisions      = c("decision_id", "programme_id", "title", "context", "recommended_option", "driver", "approver",
                     "contributors", "deadline", "status", "outcome_option", "outcome_rationale", "revisit_if",
                     "decided_by", "decided_at", "created_by", "created_at", "updated_at"),
  projects       = c("project_id", "programme_id", "title", "start_date", "end_date", "budget_gbp", "status",
                     "created_by", "created_at", "updated_at"),
  tasks          = c("task_id", "project_id", "work_package", "task", "start_date", "end_date", "owner_email",
                     "partner", "status", "trello_card_id", "updated_at"),
  weekly         = c("email", "project_id", "week", "done", "next", "blockers", "shoutout", "updated_at"),
  outcomes       = c("programme_id", "result", "score", "feedback", "lessons", "recorded_by", "recorded_at"),
  # ---- research additions (0.2) ----
  access         = c("access_id", "programme_id", "email", "level", "granted_by", "granted_at", "expires_on",
                     "status", "reviewed_at", "reviewed_by", "note"),
  view_log       = c("timestamp", "email", "entity", "entity_id", "action", "sensitivity"),
  gate_reviews   = c("review_id", "programme_id", "from_stage", "to_stage", "ticked", "missing", "requested_by",
                     "requested_at", "decision", "approver", "comment", "decided_at"),
  funding_rounds = c("round_id", "programme_id", "round_no", "amount_gbp", "days", "evidence_required", "status",
                     "requested_by", "requested_at", "decided_by", "decided_at", "note"),
  insights       = c("insight_id", "programme_id", "text", "source", "weight", "sensitivity", "added_by", "added_at"),
  test_cards     = c("test_id", "programme_id", "hypothesis", "test", "metric", "criteria", "experiment_type",
                     "cost_gbp", "start_date", "end_date", "owner", "status", "created_by", "created_at", "updated_at"),
  learning_cards = c("learning_id", "test_id", "programme_id", "observation", "learning", "result", "decision",
                     "evidence_strength", "created_by", "created_at"),
  pocs           = c("poc_id", "programme_id", "title", "scope_in", "scope_out", "success_criteria", "start_date",
                     "end_date", "owner", "partner", "cost_gbp", "status", "result", "decision", "created_by",
                     "created_at", "updated_at"),
  watch          = c("watch_id", "item", "kind", "query", "frequency_days", "last_checked", "last_summary",
                     "active", "added_by", "added_at"),
  organisations  = c("org_id", "name", "kind", "website", "contact_email", "last_contact_date", "documents_owed",
                     "notes", "sensitivity", "updated_by", "updated_at"),
  agreements     = c("agreement_id", "programme_id", "org_id", "type", "lambert_model", "status", "signed_date",
                     "end_date", "link", "sensitivity", "notes", "updated_by", "updated_at"),
  ip_register    = c("ip_id", "programme_id", "org_id", "kind", "title", "description", "owner", "licence_terms",
                     "sensitivity", "added_by", "added_at"),
  requests       = c("request_id", "kind", "title", "need", "criteria", "audience", "deadline", "status",
                     "programme_id", "sensitivity", "created_by", "created_at"),
  responses      = c("response_id", "request_id", "email", "proposal", "score", "reviewer_note", "created_at", "updated_at"),
  exploitation   = c("programme_id", "version", "text", "review_note", "updated_by", "updated_at"),
  monitoring     = c("meeting_id", "programme_id", "meeting_date", "attendees", "notes", "actions", "next_date",
                     "created_by", "created_at"),
  spend          = c("spend_id", "programme_id", "period", "category", "planned_gbp", "actual_gbp", "note",
                     "updated_by", "updated_at"),
  notifications_log = c("timestamp", "channel", "recipient", "subject", "status", "detail"),
  # ---- phases 2 to 5 (0.3) ----
  people         = c("person_id", "email", "name", "organisation", "role_title", "type", "interests", "past_projects",
                     "phone", "linkedin", "notes", "source", "added_by", "added_at", "updated_at"),
  decision_options = c("decision_id", "option_id", "label", "detail", "created_at"),
  decision_inputs  = c("decision_id", "email", "option_id", "stance", "comment", "updated_at"),
  raci           = c("programme_id", "task_id", "email", "letter", "updated_at"),
  risks          = c("risk_id", "programme_id", "risk", "cause", "effect", "likelihood", "impact", "owner_email",
                     "mitigation", "status", "updated_at"),
  budget         = c("budget_id", "programme_id", "partner", "category", "amount_gbp", "funded_pct", "note", "updated_at"),
  answers        = c("programme_id", "set_id", "question_no", "version", "text", "words", "updated_by", "updated_at"),
  milestones     = c("milestone_id", "programme_id", "title", "kind", "due_date", "status", "amount_gbp", "note",
                     "updated_by", "updated_at")
)
CORE_TABLES <- c("allowed_emails", "login_log", "settings", "changelog", "programmes", "question_sets", "access", "view_log")
