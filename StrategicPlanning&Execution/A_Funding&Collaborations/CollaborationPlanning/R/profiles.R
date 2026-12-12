# R/profiles.R - collaborator profiles (Team up > My profile, Profiles directory, Partner match)
#
# Each person keeps one profile: an overview, skills with a level, and areas of interest for upcoming collaborations.
# Saved to the profiles table (a new row per save, latest per email wins) and copied to Google Drive as
# Profiles/<email>.json (read back by the app) and Profiles/<email>.html (to open and read).
# visibility: "team" = members and the owner can see it in the directory; "owner" = only the owner.

PROFILE_AREAS <- list(
  startup   = list(label = "Startup initiatives", hint = "Founding, co-founding, advising or joining a startup",
                   choices = c("Co-founding", "Advising startups", "Building an MVP", "Fundraising for a startup", "Pitching", "Accelerator programmes", "Spin-outs from research")),
  funding   = list(label = "Funding and grants", hint = "Bids and programmes you would like to work on",
                   choices = c("Innovate UK grants", "Horizon Europe", "UKRI research grants", "KTPs (Knowledge Transfer Partnerships)", "Competitions and prizes", "Angel and venture investment", "Writing bids")),
  learning  = list(label = "Learning", hint = "What you want to learn or teach",
                   choices = c("Machine learning", "Data engineering", "Product management", "Bid writing", "Public speaking", "Leadership", "Teaching a course")),
  work      = list(label = "Work development", hint = "How you want your work or career to grow",
                   choices = c("Leading a project", "Managing a team", "Moving into consulting", "Building a portfolio", "Mentoring others", "Being mentored", "Getting a certification")),
  research  = list(label = "Research", hint = "Research topics and partnerships",
                   choices = c("Applied AI research", "Energy systems", "Health and life sciences", "Mobility and transport", "Climate and sustainability", "Publishing papers")),
  commercial = list(label = "Commercial work with clients", hint = "Paid projects and services",
                   choices = c("Client pilots", "Consulting", "Software products", "Data and analytics services", "Training for clients", "Partnerships with companies")))
SKILL_LEVELS <- c("Learning", "Working knowledge", "Strong", "Expert")
COLLAB_TYPES <- c("Paid project", "Grant bid partner", "Startup co-founder", "Advisor or mentor", "Research partner", "Volunteer or community", "Learning together")
MENTORING    <- c("Not now" = "none", "I can mentor others" = "offer", "I would like a mentor" = "seek", "Both" = "both")

latest_profiles <- function(df = store_read("profiles")) latest_by(df, "email")

profile_skills <- function(p) {
  s <- tryCatch(jsonlite::fromJSON(p$skills_json %||% "", simplifyVector = TRUE), error = function(e) NULL)
  if (is.null(s) || !length(s) || !is.data.frame(s)) return(data.frame(name = character(0), level = character(0), stringsAsFactors = FALSE))
  s[nzchar(trimws(s$name)), c("name", "level"), drop = FALSE]
}
profile_interests <- function(p, field = "interests_json") {
  x <- tryCatch(jsonlite::fromJSON(p[[field]] %||% "", simplifyVector = TRUE), error = function(e) list())
  setNames(lapply(names(PROFILE_AREAS), function(k) if (field == "interests_json") as.character(unlist(x[[k]] %||% character(0))) else as.character(x[[k]] %||% "")), names(PROFILE_AREAS))
}

# all the words of a profile, for Partner match
profile_text <- function(p) {
  if (!nrow(p)) return("")
  sk <- profile_skills(p); it <- profile_interests(p); nt <- profile_interests(p, "interest_notes_json")
  paste(p$headline, p$role_title, p$bio, p$sectors, paste(sk$name, collapse = " "), paste(unlist(it), collapse = " "), paste(unlist(nt), collapse = " "))
}

# ---- display and Drive copy ----------------------------------------------------------------------
profile_view <- function(p) {
  sk <- profile_skills(p); it <- profile_interests(p); nt <- profile_interests(p, "interest_notes_json")
  row <- function(l, v) if (length(v) && !is.na(v) && nzchar(v)) tags$tr(tags$th(l), tags$td(v))
  tagList(
    div(class = "prof-head", div(class = "prof-av", toupper(substr(p$display_name %|% p$email, 1, 1))),
        div(div(class = "prof-name", p$display_name %|% p$email), div(class = "prof-hl", p$headline),
            div(class = "small muted", paste(c(p$role_title, p$organisation, p$location)[nzchar(c(p$role_title, p$organisation, p$location))], collapse = " | ")))),
    if (nzchar(p$bio)) p(style = "white-space:pre-wrap", p$bio),
    if (nrow(sk)) div(h6("Skills"), div(class = "chips", lapply(seq_len(nrow(sk)), function(i) span(class = paste("chip", paste0("lv", match(sk$level[i], SKILL_LEVELS))), sk$name[i], span(class = "lv", sk$level[i]))))),
    h6("Interested in"),
    tags$table(class = "kv", lapply(names(PROFILE_AREAS), function(k) if (length(it[[k]]) || nzchar(nt[[k]]))
      tags$tr(tags$th(PROFILE_AREAS[[k]]$label), tags$td(paste(it[[k]], collapse = ", "), if (nzchar(nt[[k]])) div(class = "small muted", nt[[k]]))))),
    tags$table(class = "kv",
      row("Ways to collaborate", p$collaboration_types), row("Sectors", p$sectors), row("Languages", p$languages),
      row("Time available", if (nzchar(p$availability_hours)) paste(p$availability_hours, "hours a month", if (nzchar(p$available_from)) paste("from", p$available_from))),
      row("Mentoring", names(MENTORING)[match(p$mentoring, MENTORING)] %|% ""),
      if (nzchar(p$linkedin)) tags$tr(tags$th("LinkedIn"), tags$td(tags$a(href = p$linkedin, target = "_blank", rel = "noopener", p$linkedin))),
      if (nzchar(p$website)) tags$tr(tags$th("Website"), tags$td(tags$a(href = p$website, target = "_blank", rel = "noopener", p$website))),
      row("Email", p$email), row("Last updated", substr(p$updated_at, 1, 16))))
}

profile_html <- function(p) {
  body <- htmltools::renderTags(profile_view(p))
  paste0('<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>', htmltools::htmlEscape(p$display_name %|% p$email), ' - profile</title>',
         '<style>body{font-family:Arial,sans-serif;max-width:860px;margin:24px auto;color:#1d2b36}th{text-align:left;color:#0f4a5c;width:190px;vertical-align:top;padding:4px 8px}',
         'td{padding:4px 8px}.prof-head{display:flex;gap:14px;align-items:center}.prof-av{width:54px;height:54px;border-radius:50%;background:#1a9aa8;color:#fff;',
         'display:flex;align-items:center;justify-content:center;font-size:24px;font-weight:bold}.prof-name{font-size:22px;font-weight:bold;color:#0b2a3c}',
         '.chip{display:inline-block;border:1px solid #cfdde3;border-radius:999px;padding:3px 10px;margin:3px;font-size:13px}.lv{color:#5b6b78;margin-left:6px;font-size:11px}',
         '.small{font-size:12px}.muted{color:#5b6b78}h6{color:#0f4a5c;font-size:14px;margin:14px 0 4px}</style></head><body>', body$html,
         '<p class="small muted">Saved from ', APP_NAME, ' on ', now_ts(), '</p></body></html>')
}

profile_payload <- function(p) {
  rec <- as.list(p[1, SCHEMAS$profiles]); rec$cp_type <- "profile"; rec$saved_at <- now_ts()
  as.character(jsonlite::toJSON(rec, auto_unbox = TRUE, pretty = TRUE))
}

# Copy to Drive (Profiles/<email>.json and .html); returns the path, or "" when Drive is not set up
profile_to_drive <- function(p, s = get_settings()) {
  if (!drive_ready(s)) return("")
  stem <- gsub("[^a-z0-9._@-]", "_", tolower(p$email))
  drive_save_file("Profiles", paste0(stem, ".json"), profile_payload(p), "application/json", s)
  drive_save_file("Profiles", paste0(stem, ".html"), profile_html(p), "text/html", s)$path
}
