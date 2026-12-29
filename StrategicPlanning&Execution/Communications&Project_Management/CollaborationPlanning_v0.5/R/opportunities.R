# R/opportunities.R - the opportunity record and everything that reads across it
# One row in the "programmes" table = one opportunity: a funding programme, a project, an idea,
# a technology or a partner request (column opp_type; blank = programme, for phase 1 rows).

opp_type_of <- function(df) { t <- df$opp_type; t[!nzchar(t)] <- "programme"; t }
opp_type_label <- function(t) { lab <- names(OPP_TYPES)[match(t, OPP_TYPES)]; ifelse(is.na(lab), "Funding programme", lab) }
sens_of <- function(x) { x <- as.character(x); x[!x %in% SENSITIVITY] <- "internal"; x }
sens_label <- function(x) c(internal = "Internal", shared = "Shared", confidential = "Confidential")[sens_of(x)]

sens_badge <- function(x) {
  x <- sens_of(x)[1]
  span(class = paste("pill", paste0("pill-", x)), unname(sens_label(x)))
}

today_chr <- function() format(Sys.Date())

# Active, unexpired access rows
active_access <- function(acc = store_read("access")) {
  if (!nrow(acc)) return(acc)
  acc <- latest_by(acc, c("programme_id", "email"), "granted_at")
  acc[acc$status == "active" & (!nzchar(acc$expires_on) | acc$expires_on >= today_chr()), , drop = FALSE]
}

# Which opportunities this person may see.
#   admin   : everything
#   member  : everything except confidential ones they are not named on
#   partner : only those they have active access to, and never "internal" ones
visible_opps <- function(df, role, email, acc = active_access()) {
  if (!nrow(df)) return(df)
  email <- tolower(email %||% "")
  s <- sens_of(df$sensitivity)
  mine <- df$programme_id %in% acc$programme_id[tolower(acc$email) == email]
  named <- mine | tolower(df$owner) == email | tolower(df$added_by) == email
  keep <- switch(role %||% "member",
    admin = rep(TRUE, nrow(df)),
    partner = mine & s != "internal",
    s != "confidential" | named)
  df[keep, , drop = FALSE]
}

# Choices for an opportunity picker: "Name (type, stage)" -> id
opp_choices <- function(df, types = NULL, empty = "Choose...") {
  if (!is.null(types)) df <- df[opp_type_of(df) %in% types, , drop = FALSE]
  if (!nrow(df)) return(setNames("", empty))
  df <- df[order(df$programme_name), , drop = FALSE]
  c(setNames("", empty),
    setNames(df$programme_id, sprintf("%s (%s, %s)", df$programme_name, opp_type_label(opp_type_of(df)),
                                      ifelse(nzchar(df$stage), df$stage, "Discover"))))
}

opp_name <- function(id, df = store_read("programmes")) {
  n <- df$programme_name[match(id, df$programme_id)]
  ifelse(is.na(n), "(unknown)", n)
}

num0 <- function(x) { v <- suppressWarnings(as.numeric(x)); v[is.na(v)] <- 0; v }

# RICE = reach x impact x confidence% / effort (blank when any part is missing)
rice_score <- function(df) {
  r <- suppressWarnings(as.numeric(df$reach)); i <- suppressWarnings(as.numeric(df$impact))
  c <- suppressWarnings(as.numeric(df$confidence)); e <- suppressWarnings(as.numeric(df$effort))
  out <- round(r * i * (c / 100) / e, 1)
  out[!is.finite(out)] <- NA
  out
}

# Evidence score, 0 to 100: how much has been learned, whatever the result.
#   each learning card: strength (1-5) x 5 (inconclusive counts half)
#   each insight: |weight| x 2      each POC ended with a decision: 15      technology: TRL x 3
EVIDENCE_FORMULA <- "Learning cards: strength x 5 (inconclusive half). Insights: weight x 2. POC ended with a decision: 15. Technology: TRL x 3. Capped at 100."
evidence_scores <- function(ids, lc = store_read("learning_cards"), ins = store_read("insights"),
                            pocs = store_read("pocs"), opps = store_read("programmes")) {
  vapply(ids, function(id) {
    l <- lc[lc$programme_id == id, , drop = FALSE]
    s <- sum(num0(l$evidence_strength) * ifelse(l$result == "inconclusive", 2.5, 5))
    s <- s + sum(abs(num0(ins$weight[ins$programme_id == id])) * 2)
    s <- s + 15 * sum(pocs$programme_id == id & pocs$status == "ended" & nzchar(pocs$decision))
    o <- opps[opps$programme_id == id, , drop = FALSE]
    if (nrow(o) && identical(opp_type_of(o)[1], "technology")) s <- s + 3 * num0(o$trl_current[1])
    min(100, round(s))
  }, 0)
}

expected_value <- function(df) {
  v <- num0(df$expected_value_gbp)
  fall <- num0(df$max_gbp)
  ifelse(v > 0, v, fall)
}

# Update one opportunity row (whole-table replace on every service)
update_opp <- function(id, changes, user, detail = "") {
  all <- store_read("programmes", fresh = TRUE)
  hit <- which(all$programme_id == id)
  if (!length(hit)) stop("Opportunity not found")
  for (k in names(changes)) all[[k]][hit] <- as.character(changes[[k]])
  all$updated_at[hit] <- now_ts()
  store_replace("programmes", all, user = user, detail = detail)
}

# Generic "edit one row by id" for the smaller tables
update_row <- function(tab, id_col, id, changes, user, detail = "") {
  all <- store_read(tab, fresh = TRUE)
  hit <- which(all[[id_col]] == id)
  if (!length(hit)) stop("Row not found in ", tab)
  for (k in names(changes)) all[[k]][hit] <- as.character(changes[[k]])
  if ("updated_at" %in% names(all)) all$updated_at[hit] <- now_ts()
  if ("updated_by" %in% names(all)) all$updated_by[hit] <- user
  store_replace(tab, all, user = user, detail = detail)
}

# ---- audit of views -------------------------------------------------------------------------
# Views of shared and confidential items, and every download, go to view_log.
log_view <- function(email, entity, entity_id, action = "view", sensitivity = "internal") {
  if (identical(action, "view") && identical(sens_of(sensitivity), "internal")) return(invisible(FALSE))
  tryCatch(store_append("view_log", data.frame(timestamp = now_ts(), email = email, entity = entity,
                                               entity_id = entity_id, action = action, sensitivity = sens_of(sensitivity),
                                               stringsAsFactors = FALSE), user = email, log = FALSE),
           error = function(e) log_debug("[Audit] could not log view: ", safe_error_text(e)))
  invisible(TRUE)
}

# ---- stage gates ---------------------------------------------------------------------------
gate_needed <- function(from, to) {
  fi <- match(from, STAGES); ti <- match(to, STAGES)
  !is.na(fi) && !is.na(ti) && ti > fi
}
gate_criteria_for <- function(to) GATE_CRITERIA[[to]] %||% character(0)

# ---- calendar (.ics) -----------------------------------------------------------------------
ics_escape <- function(x) { x <- gsub("\\\\", "\\\\\\\\", x); x <- gsub("([,;])", "\\\\\\1", x); gsub("\n", "\\\\n", x) }

build_ics <- function(events) {
  # events: data.frame(date = "YYYY-MM-DD", title, detail, uid)
  stamp <- format(Sys.time(), "%Y%m%dT%H%M%SZ", tz = "UTC")
  body <- unlist(lapply(seq_len(nrow(events)), function(i) {
    d <- gsub("-", "", events$date[i])
    nd <- format(as.Date(events$date[i]) + 1, "%Y%m%d")
    c("BEGIN:VEVENT", paste0("UID:", events$uid[i], "@collaboration-planning"), paste0("DTSTAMP:", stamp),
      paste0("DTSTART;VALUE=DATE:", d), paste0("DTEND;VALUE=DATE:", nd),
      paste0("SUMMARY:", ics_escape(events$title[i])), paste0("DESCRIPTION:", ics_escape(events$detail[i])),
      "BEGIN:VALARM", "ACTION:DISPLAY", paste0("DESCRIPTION:", ics_escape(events$title[i])), "TRIGGER:-P7D", "END:VALARM",
      "END:VEVENT")
  }))
  paste(c("BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Collaboration Planning//EN", "CALSCALE:GREGORIAN",
          body, "END:VCALENDAR"), collapse = "\r\n")
}

# Every dated item a person can see: closing dates, POC ends, monitoring meetings, TRL targets
calendar_events <- function(opps) {
  ids <- opps$programme_id
  ev <- list()
  o <- opps[grepl("^\\d{4}-\\d{2}-\\d{2}$", opps$closes_date), , drop = FALSE]
  if (nrow(o)) ev$close <- data.frame(date = o$closes_date, title = paste("Closes:", o$programme_name),
                                      detail = paste(o$funder, o$amount_text), uid = paste0("close-", o$programme_id))
  t <- opps[grepl("^\\d{4}-\\d{2}-\\d{2}$", opps$trl_target_date), , drop = FALSE]
  if (nrow(t)) ev$trl <- data.frame(date = t$trl_target_date, title = paste0("TRL ", t$trl_target, " target: ", t$programme_name),
                                    detail = t$trl_evidence, uid = paste0("trl-", t$programme_id))
  p <- store_read("pocs"); p <- p[p$programme_id %in% ids & grepl("^\\d{4}-\\d{2}-\\d{2}$", p$end_date), , drop = FALSE]
  if (nrow(p)) ev$poc <- data.frame(date = p$end_date, title = paste("POC ends:", p$title),
                                    detail = paste("Success criteria:", p$success_criteria), uid = paste0("poc-", p$poc_id))
  m <- store_read("monitoring"); m <- m[m$programme_id %in% ids & grepl("^\\d{4}-\\d{2}-\\d{2}$", m$next_date), , drop = FALSE]
  if (nrow(m)) ev$mon <- data.frame(date = m$next_date, title = paste("Monitoring meeting:", opp_name(m$programme_id, opps)),
                                    detail = m$actions, uid = paste0("mon-", m$meeting_id))
  if (!length(ev)) return(data.frame(date = character(0), title = character(0), detail = character(0), uid = character(0)))
  out <- do.call(rbind, ev); out[order(out$date), , drop = FALSE]
}
